/// One file of a diff: its names, what happened to it, and its lines.
const File = @This();

const std = @import("std");
const Allocator = std.mem.Allocator;
const myers = @import("myers.zig");

name: []const u8,
// Before a rename or copy.
old_name: []const u8 = "",
status: Status = .modified,
body: Body = .text,
old_mode: []const u8 = "",
new_mode: []const u8 = "",
hunks: []const Hunk = &.{},
added: usize = 0,
removed: usize = 0,
// Part of its patch is missing or can't be read.
is_damaged: bool = false,

pub const Status = enum { modified, added, deleted, renamed, copied };

// Merges have more than two sides, so only their name is known.
pub const Body = enum { text, binary, merge };

pub const Hunk = struct {
    // From 1.
    old_start: usize = 1,
    new_start: usize = 1,
    // The function around it, as git found it.
    heading: []const u8 = "",
    lines: []const Line,
};

pub const Line = struct {
    kind: Kind = .same,
    // Without its line ending.
    text: []const u8,
    ending: Ending = .lf,

    pub const Kind = enum { same, added, removed };
    // None for the last line of a file that doesn't end in a newline.
    pub const Ending = enum { lf, crlf, none };
};

pub const Texts = struct { name: []const u8, old_name: []const u8 = "", old: []const u8, new: []const u8 };

// The diff of two texts. Its lines point into them.
pub fn compare(arena: Allocator, texts: Texts) Allocator.Error!File {
    var file: File = .{ .name = texts.name, .old_name = texts.old_name };
    if (texts.old_name.len > 0 and !std.mem.eql(u8, texts.old_name, texts.name)) file.status = .renamed;
    if (isBinary(texts.old) or isBinary(texts.new)) {
        file.body = .binary;
        return file;
    }
    if (std.mem.eql(u8, texts.old, texts.new)) return file;

    const old = try split(arena, texts.old);
    const new = try split(arena, texts.new);
    var ids: std.StringHashMapUnmanaged(u32) = .empty;
    try ids.ensureTotalCapacity(arena, @intCast(old.len + new.len));
    const a = try number(arena, &ids, old);
    const b = try number(arena, &ids, new);
    const found = try myers.changes(arena, a, b);
    slide(old, a, found.old);
    slide(new, b, found.new);

    var lines: std.ArrayList(Line) = try .initCapacity(arena, old.len + new.len);
    var i: usize = 0;
    var j: usize = 0;
    while (i < old.len or j < new.len) {
        if (i < old.len and found.old[i]) {
            lines.appendAssumeCapacity(lineOf(.removed, old[i]));
            file.removed += 1;
            i += 1;
        } else if (j < new.len and found.new[j]) {
            lines.appendAssumeCapacity(lineOf(.added, new[j]));
            file.added += 1;
            j += 1;
        } else {
            lines.appendAssumeCapacity(lineOf(.same, new[j]));
            i += 1;
            j += 1;
        }
    }
    if (texts.old.len == 0) file.status = .added;
    if (texts.new.len == 0) file.status = .deleted;
    file.hunks = try arena.dupe(Hunk, &.{.{ .lines = lines.items }});
    return file;
}

fn isBinary(text: []const u8) bool {
    return std.mem.findScalar(u8, text[0..@min(text.len, 8000)], 0) != null;
}

// Each with its ending, as a missing newline is a change too.
fn split(arena: Allocator, text: []const u8) Allocator.Error![]const []const u8 {
    var out: std.ArrayList([]const u8) = try .initCapacity(arena, std.mem.countScalar(u8, text, '\n') + 1);
    var start: usize = 0;
    while (start < text.len) {
        const end = if (std.mem.findScalarPos(u8, text, start, '\n')) |at| at + 1 else text.len;
        out.appendAssumeCapacity(text[start..end]);
        start = end;
    }
    return out.items;
}

fn number(arena: Allocator, ids: *std.StringHashMapUnmanaged(u32), lines: []const []const u8) Allocator.Error![]const u32 {
    const out = try arena.alloc(u32, lines.len);
    for (lines, out) |line, *id| {
        const entry = ids.getOrPutAssumeCapacity(line);
        if (!entry.found_existing) entry.value_ptr.* = ids.count() - 1;
        id.* = entry.value_ptr.*;
    }
    return out;
}

fn lineOf(kind: Line.Kind, line: []const u8) Line {
    const text = std.mem.cutSuffix(u8, line, "\n") orelse return .{ .kind = kind, .text = line, .ending = .none };
    const before = std.mem.cutSuffix(u8, text, "\r") orelse return .{ .kind = kind, .text = text };
    return .{ .kind = kind, .text = before, .ending = .crlf };
}

const most_slide = 100;

// Lines added between equal ones can be marked in several places. A block after a blank
// line, or one that starts further left, reads best.
fn slide(lines: []const []const u8, ids: []const u32, changed: []bool) void {
    var start: usize = 0;
    while (start < lines.len) {
        if (!changed[start]) {
            start += 1;
            continue;
        }
        var end = start;
        while (end < lines.len and changed[end]) end += 1;
        const len = end - start;

        var first = start;
        while (first > 0 and start - first < most_slide and !changed[first - 1] and ids[first - 1] == ids[first - 1 + len]) first -= 1;
        // Not up against the block before, which would then grow.
        if (first > 0 and first < start and changed[first - 1]) first += 1;
        var last = start;
        while (last + len < lines.len and last - start < most_slide and !changed[last + len] and ids[last] == ids[last + len]) last += 1;
        if (last > start and last + len < lines.len and changed[last + len]) last -= 1;

        var best = last;
        var best_cost: usize = std.math.maxInt(usize);
        var place = last + 1;
        while (place > first) {
            place -= 1;
            const cost = startCost(lines, place);
            if (cost < best_cost) {
                best = place;
                best_cost = cost;
            }
        }
        @memset(changed[start..end], false);
        @memset(changed[best .. best + len], true);
        start = @max(end, best + len);
    }
}

fn startCost(lines: []const []const u8, place: usize) usize {
    const indent = indentOf(lines[place]) orelse return 1000;
    const after_blank = place == 0 or indentOf(lines[place - 1]) == null;
    return indent * 2 + @intFromBool(!after_blank);
}

fn indentOf(line: []const u8) ?usize {
    var width: usize = 0;
    for (line) |c| switch (c) {
        ' ' => width += 1,
        '\t' => width += 4,
        '\r', '\n' => return null,
        else => return @min(width, 400),
    };
    return null;
}

pub fn isEmpty(file: File) bool {
    return file.hunks.len == 0;
}

// Without the unchanged lines further than `context` from a change, for a smaller page.
pub fn trimmed(file: File, arena: Allocator, context: usize) Allocator.Error!File {
    var hunks: std.ArrayList(Hunk) = .empty;
    for (file.hunks) |hunk| {
        var old, var new = .{ hunk.old_start, hunk.new_start };
        var start: usize = 0;
        // Up to where lines are kept, moved on by each change.
        var keep: usize = 0;
        var first: Hunk = hunk;
        for (hunk.lines, 0..) |line, i| {
            if (line.kind != .same) {
                const from = @max(i -| context, keep);
                if (from > keep or keep == 0) {
                    if (keep > start) try hunks.append(arena, .{ .old_start = first.old_start, .new_start = first.new_start, .heading = first.heading, .lines = hunk.lines[start..keep] });
                    start = from;
                    first = .{ .old_start = old - (i - from), .new_start = new - (i - from), .lines = &.{}, .heading = if (from == 0) hunk.heading else "" };
                }
                keep = @min(i + 1 + context, hunk.lines.len);
            }
            old += @intFromBool(line.kind != .added);
            new += @intFromBool(line.kind != .removed);
        }
        if (keep > start) try hunks.append(arena, .{ .old_start = first.old_start, .new_start = first.new_start, .heading = first.heading, .lines = hunk.lines[start..keep] });
    }
    var out = file;
    out.hunks = hunks.items;
    return out;
}

// Changes with the contents, so a file viewed before can show again.
pub fn hash(file: File) u64 {
    var hasher: std.hash.Wyhash = .init(0);
    hasher.update(file.name);
    hasher.update(@tagName(file.status));
    hasher.update(file.new_mode);
    for (file.hunks) |hunk| for (hunk.lines) |line| {
        if (line.kind == .same) continue;
        hasher.update(@tagName(line.kind));
        hasher.update(line.text);
        hasher.update("\n");
    };
    return hasher.final();
}

// The language for syntax colors, by the file's name. Empty when it isn't known.
pub fn language(file: File) []const u8 {
    return languageOf(file.name);
}

pub fn languageOf(name: []const u8) []const u8 {
    const base = std.fs.path.basenamePosix(name);
    if (by_name.get(base)) |found| return found;
    const dot = std.mem.findScalarLast(u8, base, '.') orelse return "";
    var lower: [16]u8 = undefined;
    const extension = base[dot + 1 ..];
    if (extension.len > lower.len) return "";
    std.ascii.lowerString(lower[0..extension.len], extension);
    return by_extension.get(lower[0..extension.len]) orelse "";
}

const by_name: std.StaticStringMap([]const u8) = .initComptime(.{
    .{ "Dockerfile", "dockerfile" }, .{ "Makefile", "make" }, .{ ".bashrc", "bash" },  .{ ".zshrc", "bash" },
    .{ ".profile", "bash" },         .{ "Gemfile", "ruby" },  .{ "Rakefile", "ruby" }, .{ "Cargo.lock", "toml" },
    .{ ".prettierrc", "json" },
});

const by_extension: std.StaticStringMap([]const u8) = .initComptime(.{
    .{ "ts", "typescript" }, .{ "mts", "typescript" }, .{ "cts", "typescript" },        .{ "tsx", "tsx" },
    .{ "js", "javascript" }, .{ "mjs", "javascript" }, .{ "cjs", "javascript" },        .{ "jsx", "javascript" },
    .{ "json", "json" },     .{ "jsonc", "json" },     .{ "py", "python" },             .{ "pyi", "python" },
    .{ "sh", "bash" },       .{ "bash", "bash" },      .{ "zsh", "bash" },              .{ "html", "html" },
    .{ "htm", "html" },      .{ "css", "css" },        .{ "scss", "scss" },             .{ "go", "go" },
    .{ "rs", "rust" },       .{ "c", "c" },            .{ "h", "c" },                   .{ "cc", "cpp" },
    .{ "cpp", "cpp" },       .{ "hpp", "cpp" },        .{ "cxx", "cpp" },               .{ "sql", "sql" },
    .{ "yaml", "yaml" },     .{ "yml", "yaml" },       .{ "zig", "zig" },               .{ "zon", "zig" },
    .{ "zx", "zx" },         .{ "mdzx", "mdzx" },      .{ "md", "markdown" },           .{ "markdown", "markdown" },
    .{ "toml", "toml" },     .{ "rb", "ruby" },        .{ "php", "php" },               .{ "java", "java" },
    .{ "kt", "kotlin" },     .{ "swift", "swift" },    .{ "cs", "csharp" },             .{ "lua", "lua" },
    .{ "xml", "xml" },       .{ "svg", "xml" },        .{ "dockerfile", "dockerfile" }, .{ "mk", "make" },
});

fn textOf(arena: Allocator, file: File, side: Line.Kind) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    for (file.hunks) |hunk| for (hunk.lines) |line| {
        if (line.kind != .same and line.kind != side) continue;
        try out.appendSlice(arena, line.text);
        try out.appendSlice(arena, switch (line.ending) {
            .lf => "\n",
            .crlf => "\r\n",
            .none => "",
        });
    };
    return out.items;
}

test compare {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var random: std.Random.DefaultPrng = .init(3);
    const r = random.random();
    const words = [_][]const u8{ "a", "  b", "}", "", "\tc", "    d", "e f", "}\r" };
    for (0..3000) |_| {
        var texts: [2][]const u8 = undefined;
        for (&texts) |*text| {
            var out: std.ArrayList(u8) = .empty;
            const count = r.uintLessThan(usize, 25);
            for (0..count) |i| {
                try out.appendSlice(arena.allocator(), words[r.uintLessThan(usize, words.len)]);
                if (i + 1 < count or r.boolean()) try out.append(arena.allocator(), '\n');
            }
            text.* = out.items;
        }
        const file: File = try .compare(arena.allocator(), .{ .name = "x", .old = texts[0], .new = texts[1] });
        if (std.mem.eql(u8, texts[0], texts[1])) {
            try std.testing.expect(file.isEmpty());
        } else {
            try std.testing.expectEqualStrings(texts[0], try textOf(arena.allocator(), file, .removed));
            try std.testing.expectEqualStrings(texts[1], try textOf(arena.allocator(), file, .added));
        }
        _ = arena.reset(.retain_capacity);
    }
}

test "a new function is marked whole" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const file: File = try .compare(arena.allocator(), .{
        .name = "x.zig",
        .old = "fn a() void {\n    x();\n}\n\nfn c() void {\n    x();\n}\n",
        .new = "fn a() void {\n    x();\n}\n\nfn b() void {\n    x();\n}\n\nfn c() void {\n    x();\n}\n",
    });
    const lines = file.hunks[0].lines;
    try std.testing.expectEqual(4, file.added);
    try std.testing.expectEqual(0, file.removed);
    try std.testing.expectEqual(.same, lines[3].kind);
    try std.testing.expectEqual(.added, lines[4].kind);
    try std.testing.expectEqualStrings("fn b() void {", lines[4].text);
}

test trimmed {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var old: std.Io.Writer.Allocating = .init(arena.allocator());
    var new: std.Io.Writer.Allocating = .init(arena.allocator());
    for (1..101) |i| {
        try old.writer.print("{d}\n", .{i});
        if (i == 10 or i == 15 or i == 60) try new.writer.writeAll("new\n") else try new.writer.print("{d}\n", .{i});
    }
    const file: File = try .compare(arena.allocator(), .{ .name = "x", .old = old.written(), .new = new.written() });
    const short = try file.trimmed(arena.allocator(), 3);
    try std.testing.expectEqual(2, short.hunks.len);
    try std.testing.expectEqual(7, short.hunks[0].old_start);
    try std.testing.expectEqualStrings("7", short.hunks[0].lines[0].text);
    try std.testing.expectEqualStrings("18", short.hunks[0].lines[short.hunks[0].lines.len - 1].text);
    try std.testing.expectEqual(57, short.hunks[1].new_start);
    try std.testing.expectEqualStrings("57", short.hunks[1].lines[0].text);
    try std.testing.expectEqual(file.hash(), short.hash());
}

test languageOf {
    try std.testing.expectEqualStrings("tsx", languageOf("src/App.TSX"));
    try std.testing.expectEqualStrings("dockerfile", languageOf("deploy/Dockerfile"));
    try std.testing.expectEqualStrings("", languageOf("LICENSE"));
}
