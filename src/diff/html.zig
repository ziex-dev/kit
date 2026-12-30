// The lines of a file as HTML. Written as text, since a component for each line would take
// far longer. A line is one row with its numbers as attributes, so they aren't copied.
pub const Options = struct {
    // Unchanged lines around each change. The rest is folded.
    context: usize = 3,
    // With both sides of unchanged lines, for the split view.
    split: bool = false,
};

// Rows drawn together. The browser skips groups that aren't in view.
const group_size = 100;
// Fewer lines aren't worth a fold.
const least_fold = 4;

pub fn write(arena: Allocator, w: *Writer, file: File, options: Options) !void {
    var rows: Rows = .{ .arena = arena, .w = w, .split = options.split };
    var old_end: usize = 1;
    for (file.hunks, 0..) |hunk, i| {
        // An empty side starts at 0.
        rows.old = @max(hunk.old_start, 1);
        rows.new = @max(hunk.new_start, 1);
        if (rows.old > old_end or hunk.heading.len > 0 or i > 0) try gap(w, rows.old -| old_end, hunk.heading);
        try writeHunk(&rows, hunk, options.context, i == 0 and rows.old == 1, i + 1 == file.hunks.len);
        old_end = rows.old;
    }
}

fn gap(w: *Writer, count: usize, heading: []const u8) !void {
    try w.writeAll("<p>");
    if (count > 0) try w.print("{d} {s} not shown", .{ count, if (count == 1) "line" else "lines" });
    if (count > 0 and heading.len > 0) try w.writeAll(" · ");
    if (heading.len > 0) try w.writeAll("<span>");
    try escape(w, heading);
    if (heading.len > 0) try w.writeAll("</span>");
    try w.writeAll("</p>");
}

fn writeHunk(rows: *Rows, hunk: File.Hunk, context: usize, is_first: bool, is_last: bool) !void {
    const lines = hunk.lines;
    var start: usize = 0;
    while (start < lines.len) {
        var end = start;
        if (lines[start].kind == .same) {
            while (end < lines.len and lines[end].kind == .same) end += 1;
            const before = if (start == 0 and is_first) 0 else context;
            const after = if (end == lines.len and is_last) 0 else context;
            if (end - start >= before + after + least_fold) {
                try rows.same(lines[start..][0..before]);
                try rows.flush();
                const count = end - start - before - after;
                try rows.w.print("<details><summary>{d} unchanged lines</summary>", .{count});
                try rows.same(lines[start + before ..][0..count]);
                try rows.flush();
                try rows.w.writeAll("</details>");
                try rows.same(lines[end - after .. end]);
            } else try rows.same(lines[start..end]);
        } else {
            while (end < lines.len and lines[end].kind != .same) end += 1;
            try rows.change(lines[start..end]);
        }
        start = end;
    }
    try rows.flush();
}

const Rows = struct {
    arena: Allocator,
    w: *Writer,
    split: bool,
    old: usize = 1,
    new: usize = 1,
    group: std.Io.Writer.Allocating = undefined,
    is_open: bool = false,
    count: usize = 0,

    fn same(rows: *Rows, lines: []const Line) !void {
        for (lines) |line| {
            if (rows.count >= group_size) try rows.flush();
            const w = try rows.next();
            try w.print("<div data-o={d} data-n={d}>", .{ rows.old, rows.new });
            if (rows.split) {
                try code(w, "old", line, &.{});
                try code(w, "new", line, &.{});
            } else try code(w, "both", line, &.{});
            try w.writeAll("</div>");
            rows.old += 1;
            rows.new += 1;
        }
    }

    // Removed lines, then added ones. Those at the same place in each are compared word by word.
    fn change(rows: *Rows, lines: []const Line) !void {
        var sides: [2]std.ArrayList(Line) = @splat(.empty);
        for (lines) |line| try sides[@intFromBool(line.kind == .added)].append(rows.arena, line);
        const old, const new = .{ sides[0].items, sides[1].items };
        const pairs = try rows.arena.alloc(words.Pair, @min(old.len, new.len));
        for (pairs, old[0..pairs.len], new[0..pairs.len]) |*pair, a, b| pair.* = try words.compare(rows.arena, a.text, b.text);

        // The split view pairs lines within a section, so there a long change is cut into several.
        const step = if (rows.split) group_size / 2 else @max(old.len, new.len);
        var start: usize = 0;
        while (start < @max(old.len, new.len)) : (start += step) {
            const a = old[@min(start, old.len)..@min(start + step, old.len)];
            const b = new[@min(start, new.len)..@min(start + step, new.len)];
            if (rows.split) {
                if (rows.count + a.len + b.len > group_size) try rows.flush();
                try (try rows.open()).writeAll("<section>");
            }
            for (a, start..) |line, i| {
                const w = try rows.next();
                try w.print("<div class=is-removed data-o={d}>", .{rows.old});
                try code(w, "old", line, if (i < pairs.len) pairs[i].old else &.{});
                if (i < pairs.len and endsOtherwise(line, new[i])) try ending(w, line);
                try w.writeAll("</div>");
                rows.old += 1;
            }
            for (b, start..) |line, i| {
                const w = try rows.next();
                try w.print("<div class=is-added data-n={d}>", .{rows.new});
                try code(w, "new", line, if (i < pairs.len) pairs[i].new else &.{});
                if (i < pairs.len and endsOtherwise(line, old[i])) try ending(w, line);
                try w.writeAll("</div>");
                rows.new += 1;
            }
            if (rows.split) try (try rows.open()).writeAll("</section>");
        }
    }

    fn open(rows: *Rows) !*Writer {
        if (!rows.is_open) {
            rows.group = .init(rows.arena);
            rows.is_open = true;
        }
        return &rows.group.writer;
    }

    fn next(rows: *Rows) !*Writer {
        // A section of the split view stays whole.
        if (!rows.split and rows.count >= group_size) try rows.flush();
        const w = try rows.open();
        rows.count += 1;
        return w;
    }

    fn flush(rows: *Rows) !void {
        if (!rows.is_open) return;
        try rows.w.print("<div class=\"{s}\" style=\"--rows:{d}\">{s}</div>", .{ comptime css.class("diff-lines"), rows.count, rows.group.written() });
        rows.group.deinit();
        rows.is_open = false;
        rows.count = 0;
    }
};

// Two lines that look the same.
fn endsOtherwise(line: Line, other: Line) bool {
    return line.ending != other.ending and line.ending != .none and other.ending != .none and std.mem.eql(u8, line.text, other.text);
}

// Drawn from an attribute, so it isn't copied.
fn ending(w: *Writer, line: Line) !void {
    try w.print("<i data-end={s}></i>", .{if (line.ending == .crlf) "CRLF" else "LF"});
}

fn code(w: *Writer, side: []const u8, line: Line, marks: []const words.Range) !void {
    try w.print("<code data-line data-side={s}{s}>", .{ side, if (line.ending == .none) " class=is-cut title=\"No newline at the end of the file\"" else "" });
    var end: usize = 0;
    for (marks) |mark| {
        try escape(w, line.text[end..mark.start]);
        try w.writeAll("<mark>");
        try escape(w, line.text[mark.start..mark.end]);
        try w.writeAll("</mark>");
        end = mark.end;
    }
    try escape(w, line.text[end..]);
    try w.writeAll("</code>");
}

fn escape(w: *Writer, text: []const u8) !void {
    var start: usize = 0;
    for (text, 0..) |c, i| {
        const out = switch (c) {
            '<' => "&lt;",
            '>' => "&gt;",
            '&' => "&amp;",
            // Browsers read a bare one as a new line, and a zero as a mistake.
            '\r' => "&#13;",
            0 => "\u{fffd}",
            else => continue,
        };
        try w.writeAll(text[start..i]);
        try w.writeAll(out);
        start = i + 1;
    }
    try w.writeAll(text[start..]);
}

pub const Size = struct { digits: usize, columns: usize };

// How wide the numbers and the longest line are, so the width stays as groups come into view.
pub fn sizeOf(file: File) Size {
    var last: usize = 1;
    var columns: usize = 1;
    for (file.hunks) |hunk| {
        last = @max(last, hunk.old_start + hunk.lines.len, hunk.new_start + hunk.lines.len);
        for (hunk.lines) |line| columns = @max(columns, columnsOf(line.text));
    }
    return .{ .digits = std.math.log10_int(last) + 1, .columns = @min(columns, 100_000) };
}

fn columnsOf(text: []const u8) usize {
    var columns: usize = 0;
    for (text) |c| columns += switch (c) {
        '\t' => 4 - columns % 4,
        // Later bytes of a character.
        0x80...0xbf => 0,
        // From U+1000 on, most are twice as wide.
        0xe1...0xff => 2,
        else => 1,
    };
    return columns;
}

fn htmlOf(arena: Allocator, file: File, options: Options) ![]const u8 {
    var out: Writer.Allocating = .init(arena);
    try write(arena, &out.writer, file, options);
    return out.written();
}

test write {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const file: File = try .compare(arena.allocator(), .{ .name = "x", .old = "a\nb < 1\n", .new = "a\nb < 2" });
    const open = "<div class=\"" ++ comptime css.class("diff-lines") ++ "\" style=\"--rows:3\">";
    try std.testing.expectEqualStrings(open ++
        "<div data-o=1 data-n=1><code data-line data-side=both>a</code></div>" ++
        "<div class=is-removed data-o=2><code data-line data-side=old>b &lt; <mark>1</mark></code></div>" ++
        "<div class=is-added data-n=2><code data-line data-side=new class=is-cut title=\"No newline at the end of the file\">b &lt; <mark>2</mark></code></div></div>", try htmlOf(arena.allocator(), file, .{}));
    const split = try htmlOf(arena.allocator(), file, .{ .split = true });
    try std.testing.expect(std.mem.find(u8, split, "<code data-line data-side=old>a</code><code data-line data-side=new>a</code></div><section><div class=is-removed") != null);
}

test "line endings" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const file: File = try .compare(arena.allocator(), .{ .name = "x", .old = "a\r\nb\r\n", .new = "a\nc\n" });
    const html = try htmlOf(arena.allocator(), file, .{});
    try std.testing.expectEqual(1, std.mem.count(u8, html, "a</code><i data-end=CRLF></i>"));
    try std.testing.expectEqual(1, std.mem.count(u8, html, "a</code><i data-end=LF></i>"));
    try std.testing.expectEqual(2, std.mem.count(u8, html, "<i "));
}

// Every line is there once, whatever is folded or grouped.
test "long files" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var random: std.Random.DefaultPrng = .init(4);
    const r = random.random();
    for (0..60) |_| {
        var old: Writer.Allocating = .init(arena.allocator());
        var new: Writer.Allocating = .init(arena.allocator());
        const often = r.intRangeAtMost(u32, 1, 40);
        for (0..r.uintLessThan(usize, 900)) |i| {
            const kept = r.uintLessThan(u32, often) > 0;
            if (kept or r.boolean()) try old.writer.print("line {d}\n", .{i});
            if (kept or r.boolean()) try new.writer.print("line {d}{s}\n", .{ i, if (kept) "" else "!" });
        }
        const file: File = try .compare(arena.allocator(), .{ .name = "x", .old = old.written(), .new = new.written() });
        if (file.isEmpty()) continue;
        for ([_]bool{ false, true }) |split| {
            const html = try htmlOf(arena.allocator(), file, .{ .split = split, .context = r.uintLessThan(usize, 5) });
            const old_count = std.mem.countScalar(u8, old.written(), '\n');
            const new_count = std.mem.countScalar(u8, new.written(), '\n');
            try std.testing.expectEqual(old_count, std.mem.count(u8, html, "data-o="));
            try std.testing.expectEqual(new_count, std.mem.count(u8, html, "data-n="));
            var o: usize = 0;
            var rest = html;
            while (std.mem.cut(u8, rest, "data-o=")) |parts| {
                rest = parts[1];
                o += 1;
                try std.testing.expectEqual(o, try std.fmt.parseInt(usize, rest[0..std.mem.findAny(u8, rest, " >").?], 10));
            }
            try std.testing.expectEqual(std.mem.count(u8, html, "<div"), std.mem.count(u8, html, "</div>"));
        }
        _ = arena.reset(.retain_capacity);
    }
}

const std = @import("std");
const Allocator = std.mem.Allocator;
const Writer = std.Io.Writer;
const css = @import("../css.zig");
const File = @import("File.zig");
const Line = File.Line;
const words = @import("words.zig");
