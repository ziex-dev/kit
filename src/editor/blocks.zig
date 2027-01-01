const std = @import("std");
const inlines = @import("inlines.zig");
const model = @import("model.zig");

const Allocator = std.mem.Allocator;
const Block = model.Block;
const Kind = model.Kind;
const Marks = model.Marks;
const Span = model.Span;

/// Markdown in blocks, each with the lines it was written in.
/// What the editor has no form for is one `raw` block: tables, HTML, front matter, lists and quotes with blocks inside.
pub const Parsed = struct {
    blocks: []Block,
    /// Of each block in the text, without the end of its last line.
    ranges: []const Range,

    pub const Range = struct { start: usize, end: usize };
};

pub fn parse(arena: Allocator, text: []const u8) Allocator.Error!Parsed {
    var parser: Parser = .{ .arena = arena, .text = text };
    var start: usize = 0;
    while (start < text.len) {
        const end = std.mem.findScalarPos(u8, text, start, '\n') orelse text.len;
        const has_return = end > start and text[end - 1] == '\r';
        try parser.lines.append(arena, .{ .start = start, .end = if (has_return) end - 1 else end });
        start = end + 1;
    }
    var i = try parser.frontMatter();
    while (i < parser.lines.items.len) i = try parser.block(i);
    return .{ .blocks = parser.blocks.items, .ranges = parser.ranges.items };
}

const Parser = struct {
    arena: Allocator,
    text: []const u8,
    lines: std.ArrayList(Parsed.Range) = .empty,
    blocks: std.ArrayList(Block) = .empty,
    ranges: std.ArrayList(Parsed.Range) = .empty,

    fn line(p: *const Parser, i: usize) []const u8 {
        const range = p.lines.items[i];
        return p.text[range.start..range.end];
    }

    fn count(p: *const Parser) usize {
        return p.lines.items.len;
    }

    /// Lines `from` up to `to` are this block.
    fn add(p: *Parser, from: usize, to: usize, kind: Kind, spans: []const Span) !void {
        try p.blocks.append(p.arena, .{ .kind = kind, .spans = .fromOwnedSlice(try p.arena.dupe(Span, spans)) });
        try p.ranges.append(p.arena, .{ .start = p.lines.items[from].start, .end = p.lines.items[to - 1].end });
    }

    fn raw(p: *Parser, from: usize, to: usize) !usize {
        const start = p.lines.items[from].start;
        const text = p.text[start..p.lines.items[to - 1].end];
        try p.add(from, to, .raw, &.{.{ .text = try std.mem.replaceOwned(u8, p.arena, text, "\r", "") }});
        return to;
    }

    fn frontMatter(p: *Parser) !usize {
        if (p.count() < 3 or !std.mem.eql(u8, p.line(0), "---") or std.mem.findScalar(u8, p.line(1), ':') == null) return 0;
        for (1..p.count()) |i| if (std.mem.eql(u8, p.line(i), "---")) return p.raw(0, i + 1);
        return 0;
    }

    fn block(p: *Parser, i: usize) !usize {
        const text = p.line(i);
        if (isBlank(text)) return i + 1;
        if (Fence.of(text)) |fence| return p.code(i, fence);
        if (headingOf(text)) |heading| {
            try p.add(i, i + 1, .{ .heading = heading.level }, try inlines.parse(p.arena, heading.text));
            return i + 1;
        }
        if (isRule(text)) {
            try p.add(i, i + 1, .divider, &.{});
            return i + 1;
        }
        if (quoted(text) != null) return p.quote(i);
        if (Marker.of(text) != null and indentOf(text) < 4) return p.list(i);
        if (p.rawEnd(i)) |end| return p.raw(i, end);
        return p.paragraph(i);
    }

    fn code(p: *Parser, from: usize, fence: Fence) !usize {
        var out: std.ArrayList(u8) = .empty;
        var i = from + 1;
        while (i < p.count() and !fence.closes(p.line(i))) : (i += 1) {
            if (i > from + 1) try out.append(p.arena, '\n');
            const text = p.line(i);
            try out.appendSlice(p.arena, text[@min(fence.indent, std.mem.findNone(u8, text, " ") orelse text.len)..]);
        }
        const to = @min(i + 1, p.count());
        try p.add(from, to, .{ .code = fence.info }, &.{.{ .text = out.items }});
        return to;
    }

    fn quote(p: *Parser, from: usize) !usize {
        var inner: std.ArrayList(u8) = .empty;
        var kind: Kind = .quote;
        var i = from;
        while (i < p.count()) : (i += 1) {
            const text = quoted(p.line(i)) orelse next: {
                // Text without its `>` still goes on with the paragraph above it.
                const goes_on = i > from and !isBlank(p.line(i)) and !p.isStart(i) and !isBlank(quoted(p.line(i - 1)) orelse p.line(i - 1));
                break :next if (goes_on) p.line(i) else break;
            };
            const name = std.mem.trim(u8, text, " \t");
            if (i == from and isAlert(name)) {
                kind = .{ .callout = name[2 .. name.len - 1] };
                continue;
            }
            if (inner.items.len > 0) try inner.append(p.arena, '\n');
            try inner.appendSlice(p.arena, text);
        }
        var spans: std.ArrayList(Span) = .empty;
        for ((try parse(p.arena, inner.items)).blocks) |one| {
            if (one.kind != .paragraph) return p.raw(from, i);
            if (spans.items.len > 0) try spans.appendNTimes(p.arena, .{ .kind = .line_break }, 2);
            try spans.appendSlice(p.arena, one.spans.items);
        }
        if (spans.items.len > 0 and std.mem.startsWith(u8, std.mem.trimStart(u8, inner.items, " \n"), "[!")) return p.raw(from, i);
        try p.add(from, i, kind, spans.items);
        return i;
    }

    /// One block for each item. Raw when an item holds more than text and items.
    fn list(p: *Parser, from: usize) !usize {
        const first_block = p.blocks.items.len;
        var parents: [max_depth]usize = undefined;
        var depth: usize = 0;
        var is_simple = true;
        var end = from;
        var i = from;
        while (i < p.count()) {
            const text = p.line(i);
            if (isBlank(text)) {
                const next = p.skipBlank(i) orelse break;
                const ahead = p.line(next);
                if (indentOf(ahead) < parents[0] + 2 and (Marker.of(ahead) == null or isRule(ahead) or indentOf(ahead) > parents[0] + 3)) break;
                if (Marker.of(ahead) == null) is_simple = false;
                i = next;
                continue;
            }
            const marker = (if (isRule(text)) null else Marker.of(text)) orelse {
                if (indentOf(text) < parents[0] + 2 and p.isStart(i)) break;
                is_simple = false;
                i = if (Fence.of(text)) |fence| p.fenceEnd(i, fence) else i + 1;
                end = i;
                continue;
            };
            while (depth > 0 and marker.indent < parents[depth - 1] + 2) depth -= 1;
            if (depth == max_depth) is_simple = false else {
                parents[depth] = marker.indent;
                depth += 1;
            }
            if (Fence.of(marker.text)) |fence| {
                is_simple = false;
                i = p.fenceEnd(i, fence);
                end = i;
                continue;
            }
            const checked = checkbox(marker.text);
            const own = if (checked != null) marker.text[@min(4, marker.text.len)..] else marker.text;
            if (startsBlock(own) or rawKind(own) != null) is_simple = false;
            var body: std.ArrayList(u8) = .empty;
            try body.appendSlice(p.arena, std.mem.trimStart(u8, own, " \t"));
            const start = i;
            i += 1;
            while (i < p.count() and !isBlank(p.line(i)) and !p.isStart(i) and Marker.of(p.line(i)) == null) : (i += 1) {
                try body.append(p.arena, '\n');
                try body.appendSlice(p.arena, std.mem.trimStart(u8, p.line(i), " \t"));
            }
            end = i;
            try p.add(start, i, .{ .item = .{
                .depth = @intCast(depth - 1),
                .ordered = marker.number != null,
                .marker = marker.sign,
                .start = marker.number orelse 1,
                .checked = checked,
            } }, try inlines.parse(p.arena, std.mem.trimEnd(u8, body.items, " \t")));
        }
        if (is_simple) return end;
        p.blocks.shrinkRetainingCapacity(first_block);
        p.ranges.shrinkRetainingCapacity(first_block);
        return p.raw(from, end);
    }

    fn skipBlank(p: *const Parser, from: usize) ?usize {
        for (from..p.count()) |i| if (!isBlank(p.line(i))) return i;
        return null;
    }

    fn fenceEnd(p: *const Parser, from: usize, fence: Fence) usize {
        for (from + 1..p.count()) |i| if (fence.closes(p.line(i))) return i + 1;
        return p.count();
    }

    fn paragraph(p: *Parser, from: usize) !usize {
        var out: std.ArrayList(u8) = .empty;
        var i = from;
        while (i < p.count() and (i == from or !isBlank(p.line(i)))) : (i += 1) {
            const text = p.line(i);
            if (i > from) {
                if (underlineOf(text)) |level| {
                    try p.add(from, i + 1, .{ .heading = level }, try inlines.parse(p.arena, std.mem.trimEnd(u8, out.items, " \t")));
                    return i + 1;
                }
                if (p.isStart(i)) break;
                try out.append(p.arena, '\n');
            }
            try out.appendSlice(p.arena, std.mem.trimStart(u8, text, " \t"));
        }
        const spans = try inlines.parse(p.arena, std.mem.trimEnd(u8, out.items, " \t"));
        if (spans.len == 1 and spans[0].kind == .image and spans[0].marks == Marks{}) {
            try p.add(from, i, .{ .image = .{ .alt = spans[0].text, .target = spans[0].target } }, &.{});
        } else try p.add(from, i, .paragraph, spans);
        return i;
    }

    /// Whether a line ends the paragraph above it.
    fn isStart(p: *const Parser, i: usize) bool {
        const text = p.line(i);
        if (indentOf(text) >= 4 and Marker.of(text) == null) return false;
        if (startsBlock(text)) return true;
        const kind = rawKind(text) orelse return p.isTable(i);
        return kind != .definition and kind != .tag;
    }

    fn isTable(p: *const Parser, i: usize) bool {
        return i + 1 < p.count() and std.mem.findScalar(u8, p.line(i), '|') != null and isDelimiter(p.line(i + 1));
    }

    /// Where the raw block that begins here ends.
    fn rawEnd(p: *const Parser, from: usize) ?usize {
        const text = std.mem.trimStart(u8, p.line(from), " \t");
        if (indentOf(p.line(from)) >= 4) {
            var end = from + 1;
            for (from + 1..p.count()) |i| {
                if (isBlank(p.line(i))) continue;
                if (indentOf(p.line(i)) < 4) break;
                end = i + 1;
            }
            return end;
        }
        const kind = rawKind(text) orelse {
            if (!p.isTable(from)) return null;
            return p.until(from + 2);
        };
        switch (kind) {
            .embed => return from + 1,
            .math => {
                if (text.len > 2 and std.mem.endsWith(u8, std.mem.trimEnd(u8, text, " \t"), "$$")) return from + 1;
                for (from + 1..p.count()) |i| if (std.mem.endsWith(u8, std.mem.trimEnd(u8, p.line(i), " \t"), "$$")) return i + 1;
                return p.count();
            },
            .comment => return p.through(from, "-->"),
            .verbatim => return p.through(from, "</"),
            .html, .tag, .definition => {
                var i = from + 1;
                while (i < p.count() and !isBlank(p.line(i))) i += 1;
                return i;
            },
        }
    }

    fn through(p: *const Parser, from: usize, mark: []const u8) usize {
        for (from..p.count()) |i| if (std.mem.find(u8, p.line(i), mark) != null) return i + 1;
        return p.count();
    }

    fn until(p: *const Parser, from: usize) usize {
        var i = from;
        while (i < p.count() and !isBlank(p.line(i)) and !startsBlock(p.line(i))) i += 1;
        return i;
    }
};

pub const max_depth = 8;

/// The Markdown of a block by itself: an item without its marker and indent.
pub fn write(arena: Allocator, out: *std.ArrayList(u8), block: *const Block) Allocator.Error!void {
    const spans = block.spans.items;
    switch (block.kind) {
        .paragraph => try writeText(arena, out, spans, "", false),
        .heading => |level| {
            try out.appendNTimes(arena, '#', level);
            var text: std.ArrayList(u8) = .empty;
            var flat: std.ArrayList(Span) = .empty;
            for (spans) |span| try flat.append(arena, if (span.kind == .line_break) .{ .text = " ", .marks = span.marks, .link = span.link } else span);
            try inlines.write(arena, &text, flat.items);
            if (text.items.len == 0) return;
            std.mem.replaceScalar(u8, text.items, '\n', ' ');
            try out.append(arena, ' ');
            const hashes = std.mem.trimEnd(u8, text.items, "#").len;
            const has_tail = hashes < text.items.len and (hashes == 0 or text.items[hashes - 1] == ' ');
            try out.appendSlice(arena, text.items[0..if (has_tail) hashes else text.items.len]);
            // A `#` at the end would be taken for decoration.
            if (has_tail) for ([_][]const u8{ "\\", text.items[hashes..] }) |part| try out.appendSlice(arena, part);
        },
        .quote => try writeText(arena, out, spans, "> ", true),
        .callout => |name| {
            for ([_][]const u8{ "> [!", name, "]" }) |part| try out.appendSlice(arena, part);
            if (block.isEmpty()) return;
            try out.append(arena, '\n');
            try writeText(arena, out, spans, "> ", true);
        },
        .item => |item| {
            if (item.checked) |checked| try out.appendSlice(arena, if (checked) "[x] " else "[ ] ");
            try writeText(arena, out, spans, "", false);
        },
        .code => |info| {
            const text = try block.plain(arena);
            var fence: usize = 3;
            var i: usize = 0;
            while (std.mem.findPos(u8, text, i, "```")) |at| {
                i = std.mem.findNonePos(u8, text, at, "`") orelse text.len;
                fence = @max(fence, i - at + 1);
            }
            try out.appendNTimes(arena, '`', fence);
            for ([_][]const u8{ info, "\n", text, if (text.len > 0) "\n" else "" }) |part| try out.appendSlice(arena, part);
            try out.appendNTimes(arena, '`', fence);
        },
        .image => |image| for ([_][]const u8{ "![", image.alt, "](", image.target, ")" }) |part| try out.appendSlice(arena, part),
        .divider => try out.appendSlice(arena, "---"),
        .raw => try out.appendSlice(arena, std.mem.trimEnd(u8, try block.plain(arena), " \t\n")),
    }
}

/// Two breaks in a row are a new paragraph, where `prefix` allows for one.
fn writeText(arena: Allocator, out: *std.ArrayList(u8), spans: []const Span, prefix: []const u8, has_paragraphs: bool) !void {
    var text: std.ArrayList(u8) = .empty;
    try inlines.write(arena, &text, spans);
    var joined: []const u8 = text.items;
    if (has_paragraphs) joined = try std.mem.replaceOwned(u8, arena, joined, "\\\n\\\n", "\n\n");
    var lines = std.mem.splitScalar(u8, joined, '\n');
    var is_first = true;
    while (lines.next()) |line| : (is_first = false) {
        if (!is_first) try out.append(arena, '\n');
        try out.appendSlice(arena, if (line.len == 0) std.mem.trimEnd(u8, prefix, " ") else prefix);
        const at = guardAt(line, is_first) orelse {
            try out.appendSlice(arena, line);
            continue;
        };
        for ([_][]const u8{ line[0..at], "\\", line[at..] }) |part| try out.appendSlice(arena, part);
    }
}

/// Where a line of text needs a `\` to not begin a block.
fn guardAt(line: []const u8, is_first: bool) ?usize {
    if (line.len == 0) return null;
    const indent = std.mem.findNone(u8, line, " \t") orelse return null;
    const text = line[indent..];
    if (Marker.of(text)) |marker| return indent + if (marker.number != null) std.mem.findAny(u8, text, ".)").? else 0;
    if (startsBlock(text) or checkbox(text) != null) return indent;
    if (!is_first and (underlineOf(text) != null or isDelimiter(text))) return indent;
    const kind = rawKind(text) orelse return null;
    return if (kind == .embed or kind == .math or kind == .definition) indent else null;
}

pub const Marker = struct {
    indent: usize,
    /// From the start of the line to the text.
    width: usize,
    number: ?u32,
    sign: u8,
    text: []const u8,

    pub fn of(line: []const u8) ?Marker {
        const indent = indentOf(line);
        const text = std.mem.trimStart(u8, line, " \t");
        if (text.len == 0) return null;
        const digits = std.mem.findNone(u8, text, "0123456789") orelse return null;
        const allowed: []const u8 = if (digits > 0) ".)" else "-*+";
        if (digits > 9 or std.mem.findScalar(u8, allowed, text[digits]) == null) return null;
        const rest = text[digits + 1 ..];
        if (rest.len > 0 and rest[0] != ' ' and rest[0] != '\t') return null;
        const body = std.mem.trimStart(u8, rest, " \t");
        const space = rest.len - body.len;
        return .{
            .indent = indent,
            .width = indent + digits + 1 + if (body.len == 0 or space > 4) 1 else space,
            .number = if (digits > 0) std.fmt.parseInt(u32, text[0..digits], 10) catch return null else null,
            .sign = text[digits],
            .text = body,
        };
    }
};

const Fence = struct {
    char: u8,
    len: usize,
    indent: usize,
    info: []const u8,

    fn of(line: []const u8) ?Fence {
        const text = std.mem.trimStart(u8, line, " ");
        if (text.len < 3 or text[0] != '`' and text[0] != '~') return null;
        const len = std.mem.findNone(u8, text, text[0..1]) orelse text.len;
        const info = std.mem.trim(u8, text[len..], " \t");
        if (len < 3 or text[0] == '`' and std.mem.findScalar(u8, info, '`') != null) return null;
        return .{ .char = text[0], .len = len, .indent = line.len - text.len, .info = info };
    }

    fn closes(fence: Fence, line: []const u8) bool {
        const text = std.mem.trim(u8, line, " \t");
        return text.len >= fence.len and std.mem.findNone(u8, text, &.{fence.char}) == null;
    }
};

/// Starts a block that ends the paragraph above it.
fn startsBlock(line: []const u8) bool {
    if (Fence.of(line) != null or headingOf(line) != null or isRule(line) or quoted(line) != null) return true;
    const marker = Marker.of(line) orelse return false;
    return marker.text.len > 0 and (marker.number orelse 1) == 1;
}

const Heading = struct { level: u8, text: []const u8 };

fn headingOf(line: []const u8) ?Heading {
    const text = std.mem.trim(u8, line, " \t");
    const level = std.mem.findNone(u8, text, "#") orelse text.len;
    if (level == 0 or level > 6 or level < text.len and text[level] != ' ' and text[level] != '\t') return null;
    var body = std.mem.trim(u8, text[level..], " \t");
    const without = std.mem.trimEnd(u8, body, "#");
    if (without.len == 0 or std.mem.endsWith(u8, without, " ")) body = std.mem.trimEnd(u8, without, " \t");
    return .{ .level = @intCast(level), .text = body };
}

/// The line below a paragraph that makes it a heading.
fn underlineOf(line: []const u8) ?u8 {
    const text = std.mem.trim(u8, line, " \t");
    if (text.len == 0 or indentOf(line) >= 4) return null;
    if (std.mem.findNone(u8, text, "=") == null) return 1;
    return if (std.mem.findNone(u8, text, "-") == null) 2 else null;
}

fn isRule(line: []const u8) bool {
    const text = std.mem.trim(u8, line, " \t");
    if (text.len < 3 or std.mem.findScalar(u8, "-*_", text[0]) == null) return false;
    return std.mem.findNone(u8, text, &.{ text[0], ' ', '\t' }) == null and std.mem.countScalar(u8, text, text[0]) >= 3;
}

fn quoted(line: []const u8) ?[]const u8 {
    const text = std.mem.trimStart(u8, line, " ");
    if (text.len == 0 or text[0] != '>' or line.len - text.len > 3) return null;
    return if (text.len > 1 and text[1] == ' ') text[2..] else text[1..];
}

fn isAlert(text: []const u8) bool {
    if (text.len < 4 or !std.mem.startsWith(u8, text, "[!") or text[text.len - 1] != ']') return false;
    for (text[2 .. text.len - 1]) |c| if (!std.ascii.isAlphanumeric(c) and c != '-') return false;
    return true;
}

fn checkbox(text: []const u8) ?bool {
    if (text.len < 3 or text[0] != '[' or text[2] != ']' or text.len > 3 and text[3] != ' ') return null;
    return switch (text[1]) {
        ' ' => false,
        'x', 'X' => true,
        else => null,
    };
}

fn isDelimiter(line: []const u8) bool {
    const text = std.mem.trim(u8, line, " \t");
    return std.mem.findScalar(u8, text, '-') != null and std.mem.findAny(u8, text, "|:") != null and std.mem.findNone(u8, text, "|:- \t") == null;
}

const RawKind = enum { html, tag, comment, verbatim, math, embed, definition };

fn rawKind(line: []const u8) ?RawKind {
    const text = std.mem.trim(u8, line, " \t");
    if (std.mem.startsWith(u8, text, "%[")) return .embed;
    if (std.mem.startsWith(u8, text, "$$")) return .math;
    if (std.mem.startsWith(u8, text, "[")) {
        const close = std.mem.findScalar(u8, text, ']') orelse return null;
        return if (close > 1 and close + 1 < text.len and text[close + 1] == ':') .definition else null;
    }
    if (text.len < 2 or text[0] != '<') return null;
    if (std.mem.startsWith(u8, text, "<!--")) return .comment;
    if (text[1] == '!' or text[1] == '?') return .html;
    const name_at: usize = if (text[1] == '/') 2 else 1;
    const name = text[name_at .. std.mem.findAnyPos(u8, text, name_at, " \t/>") orelse text.len];
    for ([_][]const u8{ "pre", "script", "style", "textarea" }) |one| if (std.ascii.eqlIgnoreCase(one, name)) return .verbatim;
    for (block_tags) |one| if (std.ascii.eqlIgnoreCase(one, name)) return .html;
    // Any other tag alone on its line.
    if (name.len == 0 or !std.ascii.isAlphabetic(name[0]) or std.mem.findAny(u8, name, ":@.") != null) return null;
    return if (std.mem.findScalar(u8, text, '>') == text.len - 1) .tag else null;
}

const block_tags = [_][]const u8{
    "address",  "article", "aside",  "base",  "basefont", "blockquote", "body",     "caption", "center",   "col",        "colgroup", "dd",    "details", "dialog",  "dir",     "div",   "dl",     "dt",
    "fieldset", "figure",  "footer", "form",  "frame",    "frameset",   "h1",       "h2",      "h3",       "h4",         "h5",       "h6",    "head",    "header",  "hr",      "html",  "iframe", "legend",
    "li",       "link",    "main",   "menu",  "menuitem", "nav",        "noframes", "ol",      "optgroup", "option",     "p",        "param", "search",  "section", "summary", "table", "tbody",  "td",
    "tfoot",    "th",      "thead",  "title", "tr",       "track",      "ul",       "video",   "audio",    "figcaption",
};

fn indentOf(line: []const u8) usize {
    var width: usize = 0;
    for (line) |c| switch (c) {
        ' ' => width += 1,
        '\t' => width += 4 - width % 4,
        else => break,
    };
    return width;
}

/// Also with only non-breaking spaces, which show nothing either.
fn isBlank(line: []const u8) bool {
    return std.mem.findNone(u8, line, " \t\xc2\xa0") == null;
}

fn expectKinds(arena: Allocator, text: []const u8, expected: []const model.Tag) !void {
    const parsed = try parse(arena, text);
    errdefer for (parsed.blocks, parsed.ranges) |block, range| std.debug.print("{t}: {s}\n", .{ block.kind, text[range.start..range.end] });
    try std.testing.expectEqual(expected.len, parsed.blocks.len);
    for (expected, parsed.blocks) |tag, block| try std.testing.expectEqual(tag, std.meta.activeTag(block.kind));
}

test parse {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try expectKinds(a, "# A\ntext\nmore\n***\n> q\n\n![x](y)\n", &.{ .heading, .paragraph, .divider, .quote, .image });
    try expectKinds(a, "Title\n=====\n\nSub\n---\n", &.{ .heading, .heading });
    try expectKinds(a, "- a\n  - b\n\n- c\n\ntext", &.{ .item, .item, .item, .paragraph });
    try expectKinds(a, "1. a\n\n   ```\n   code\n\n   ```\n2. b\n\nafter", &.{ .raw, .paragraph });
    try expectKinds(a, "- a\n\n  second\n- b\n# h", &.{ .raw, .heading });
    try expectKinds(a, "- ```\n  x\n  ```\n\ntext", &.{ .raw, .paragraph });
    try expectKinds(a, "> a\nlazy\n>\n> b\n\n> - list\n", &.{ .quote, .raw });
    try expectKinds(a, "> [!NOTE]\n> careful\n\n> [!TIP] with a title\n> x", &.{ .callout, .raw });
    try expectKinds(a, "a | b\n--|--\n1 | 2\n\n<div>\n\ntext\n\n</div>", &.{ .raw, .raw, .paragraph, .raw });
    try expectKinds(a, "---\ntitle: x\n---\n\ntext", &.{ .raw, .paragraph });
    try expectKinds(a, "<kbd>x</kbd> text\n\n[a]: /b\n[^1]: note\n\n%[https://e.com]\n\n$$\nx\n\ny\n$$", &.{ .paragraph, .raw, .raw, .raw });
    try expectKinds(a, "    code\n\n    more\n\ntext", &.{ .raw, .paragraph });
    try expectKinds(a, "The year was\n1984. Great\n\n1985. year", &.{ .paragraph, .item });
    try expectKinds(a, "```zig\nopen", &.{.code});
    try std.testing.expectEqual(2, (try parse(a, "- a\n  - b\n    - c")).blocks[2].kind.item.depth);
}

test guardAt {
    for ([_][]const u8{ "- a", "# a", "> a", "1. a", "---", "+ a", "[ ] a", "%[x]", "[a]: b", "$$" }) |text| try std.testing.expect(guardAt(text, true) != null);
    for ([_][]const u8{ "a", "-a", "#a", "2*", "1.a", "[a] b" }) |text| try std.testing.expectEqual(null, guardAt(text, true));
    try std.testing.expectEqual(1, guardAt("1. a", true).?);
    try std.testing.expect(guardAt("===", false) != null and guardAt("===", true) == null);
}
