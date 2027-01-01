// The Markdown language models write: CommonMark's everyday parts, tables, task lists and strikethrough.
// HTML stays text. `streaming` closes what the end of the text leaves open.
pub fn parse(arena: Allocator, text: []const u8, options: Options) ![]const Block {
    var lines: std.ArrayList([]const u8) = .empty;
    var rest = std.mem.splitScalar(u8, text, '\n');
    while (rest.next()) |line| try lines.append(arena, std.mem.trimEnd(u8, line, "\r"));
    var parser: Parser = .{ .arena = arena, .streaming = options.streaming };
    return parser.blocks(lines.items, 0, true);
}

pub const Options = struct { streaming: bool = false };

pub const Block = union(enum) {
    heading: Heading,
    paragraph: []const Inline,
    code: Code,
    list: List,
    quote: []const Block,
    table: Table,
    rule,

    pub const Heading = struct { level: u8, text: []const Inline };
    pub const Code = struct { language: []const u8, text: []const u8 };
    pub const List = struct { start: ?u32, items: []const Item };
    pub const Item = struct { checked: ?bool = null, blocks: []const Block };
    pub const Table = struct { aligns: []const Align, head: []const Cell, rows: []const []const Cell };
    pub const Align = enum { left, center, right };
    pub const Cell = []const Inline;
};

pub const Inline = union(enum) {
    text: []const u8,
    code: []const u8,
    strong: []const Inline,
    em: []const Inline,
    strike: []const Inline,
    link: Link,
    line_break,

    pub const Link = struct { href: []const u8, text: []const Inline };
};

// Web, mail and phone links, and links within the site. Never `javascript:` or `data:`.
pub fn isSafe(href: []const u8) bool {
    if (href.len == 0) return false;
    for (href) |c| if (c <= ' ' or c == '\\' or c == 0x7f) return false;
    const end = std.mem.findAny(u8, href, ":/?#") orelse return true;
    if (href[end] != ':') return true;
    for ([_][]const u8{ "http", "https", "mailto", "tel" }) |scheme| {
        if (std.ascii.eqlIgnoreCase(href[0..end], scheme)) return true;
    }
    return false;
}

const max_depth = 12;

const Parser = struct {
    arena: Allocator,
    streaming: bool,

    // `at_end`: these lines reach the end of the text, where a stream may still be writing.
    fn blocks(p: *Parser, lines: []const []const u8, depth: u8, at_end: bool) Allocator.Error![]const Block {
        var out: std.ArrayList(Block) = .empty;
        var i: usize = 0;
        while (i < lines.len) {
            const line = lines[i];
            if (isBlank(line)) {
                i += 1;
            } else if (Fence.open(line)) |fence| {
                i += 1;
                const start = i;
                while (i < lines.len and !fence.closes(lines[i])) i += 1;
                var text: std.ArrayList(u8) = .empty;
                for (lines[start..i], 0..) |code, n| {
                    if (n > 0) try text.append(p.arena, '\n');
                    try text.appendSlice(p.arena, dedent(code, fence.indent));
                }
                try out.append(p.arena, .{ .code = .{ .language = fence.language, .text = text.items } });
                i += 1;
            } else if (headingOf(line)) |heading| {
                i += 1;
                try out.append(p.arena, .{ .heading = .{ .level = heading.level, .text = try p.inlines(heading.text, at_end and i == lines.len) } });
            } else if (isRule(line)) {
                i += 1;
                try out.append(p.arena, .rule);
            } else if (depth < max_depth and quoted(line) != null) {
                var inner: std.ArrayList([]const u8) = .empty;
                while (i < lines.len) : (i += 1) try inner.append(p.arena, quoted(lines[i]) orelse break);
                try out.append(p.arena, .{ .quote = try p.blocks(inner.items, depth + 1, at_end and i == lines.len) });
            } else if (depth < max_depth and Marker.of(line) != null) {
                try out.append(p.arena, .{ .list = try p.list(lines, &i, depth, at_end) });
            } else if (i + 1 < lines.len and std.mem.findScalar(u8, line, '|') != null and isDelimiter(lines[i + 1])) {
                try out.append(p.arena, .{ .table = try p.table(lines, &i, at_end) });
            } else {
                const start = i;
                i += 1;
                while (i < lines.len and !isBlank(lines[i]) and !interrupts(lines[i])) i += 1;
                const last = at_end and i == lines.len;
                // A table's first row, until the row below it says so.
                if (p.streaming and last and std.mem.startsWith(u8, std.mem.trimStart(u8, line, " "), "|")) break;
                var text: std.ArrayList(u8) = .empty;
                for (lines[start..i], 0..) |part, n| {
                    if (n > 0) try text.append(p.arena, '\n');
                    try text.appendSlice(p.arena, std.mem.trimStart(u8, part, " \t"));
                }
                const inner = try p.inlines(std.mem.trimEnd(u8, text.items, " \t"), last);
                if (inner.len > 0) try out.append(p.arena, .{ .paragraph = inner });
            }
        }
        return out.items;
    }

    fn list(p: *Parser, lines: []const []const u8, i: *usize, depth: u8, at_end: bool) !Block.List {
        const first = Marker.of(lines[i.*]).?;
        var items: std.ArrayList(Block.Item) = .empty;
        while (i.* < lines.len) {
            const marker = Marker.of(lines[i.*]) orelse break;
            if (marker.kind != first.kind or marker.indent >= first.indent + 2 or isRule(lines[i.*])) break;
            var inner: std.ArrayList([]const u8) = .empty;
            const checked = checkbox(marker.text);
            try inner.append(p.arena, if (checked != null) marker.text[3..] else marker.text);
            i.* += 1;
            while (i.* < lines.len) : (i.* += 1) {
                const line = lines[i.*];
                if (isBlank(line)) {
                    // Belongs to the item only when more of it follows.
                    var next = i.*;
                    while (next < lines.len and isBlank(lines[next])) next += 1;
                    if (next == lines.len or indentOf(lines[next]) < marker.indent + 2) {
                        const goes_on = next < lines.len and if (Marker.of(lines[next])) |m| m.kind == first.kind else false;
                        if (goes_on) i.* = next;
                        break;
                    }
                } else if (indentOf(line) < marker.indent + 2) {
                    // Text without its indent still goes on with the item, right below it.
                    if (interrupts(line) or Marker.of(line) != null or isBlank(lines[i.* - 1])) break;
                }
                try inner.append(p.arena, dedent(line, marker.width));
            }
            try items.append(p.arena, .{ .checked = checked, .blocks = try p.blocks(inner.items, depth + 1, at_end and i.* == lines.len) });
        }
        return .{ .start = first.number, .items = items.items };
    }

    fn table(p: *Parser, lines: []const []const u8, i: *usize, at_end: bool) !Block.Table {
        var aligns: std.ArrayList(Block.Align) = .empty;
        for (try p.cells(lines[i.* + 1])) |cell| {
            const right = std.mem.endsWith(u8, cell, ":");
            const left = std.mem.startsWith(u8, cell, ":");
            try aligns.append(p.arena, if (left and right) .center else if (right) .right else .left);
        }
        const head = try p.row(lines[i.*], aligns.items.len, false);
        i.* += 2;
        var rows: std.ArrayList([]const Block.Cell) = .empty;
        while (i.* < lines.len and !isBlank(lines[i.*]) and !interrupts(lines[i.*])) {
            i.* += 1;
            try rows.append(p.arena, try p.row(lines[i.* - 1], aligns.items.len, at_end and i.* == lines.len));
        }
        return .{ .aligns = aligns.items, .head = head, .rows = rows.items };
    }

    // As many cells as the table has columns.
    fn row(p: *Parser, line: []const u8, columns: usize, last: bool) ![]const Block.Cell {
        const texts = try p.cells(line);
        const out = try p.arena.alloc(Block.Cell, columns);
        for (out, 0..) |*cell, n| cell.* = if (n < texts.len) try p.inlines(texts[n], last and n + 1 == texts.len) else &.{};
        return out;
    }

    fn cells(p: *Parser, line: []const u8) ![]const []const u8 {
        var text = std.mem.trim(u8, line, " \t");
        if (std.mem.startsWith(u8, text, "|")) text = text[1..];
        if (std.mem.endsWith(u8, text, "|") and !std.mem.endsWith(u8, text, "\\|")) text = text[0 .. text.len - 1];
        var out: std.ArrayList([]const u8) = .empty;
        var cell: std.ArrayList(u8) = .empty;
        var in_code = false;
        for (text, 0..) |c, n| {
            if (c == '`') in_code = !in_code;
            if (c == '\\' and n + 1 < text.len and text[n + 1] == '|') continue;
            if (c == '|' and !in_code and (n == 0 or text[n - 1] != '\\')) {
                try out.append(p.arena, std.mem.trim(u8, cell.items, " \t"));
                cell = .empty;
            } else try cell.append(p.arena, c);
        }
        try out.append(p.arena, std.mem.trim(u8, cell.items, " \t"));
        return out.items;
    }

    fn inlines(p: *Parser, text: []const u8, last: bool) Allocator.Error![]const Inline {
        return p.spans(text, 0, p.streaming and last);
    }

    fn spans(p: *Parser, text: []const u8, depth: u8, unfinished: bool) Allocator.Error![]const Inline {
        var out: std.ArrayList(Inline) = .empty;
        if (depth >= max_depth) {
            if (text.len > 0) try out.append(p.arena, .{ .text = text });
            return out.items;
        }
        var search: Search = .{ .text = text };
        var from: usize = 0;
        var i: usize = 0;
        while (i < text.len) {
            const found = try p.span(&search, i, depth, unfinished) orelse {
                // Skip a whole run, so its tail isn't read as a shorter one.
                i += if (std.mem.findScalar(u8, "*_~`", text[i]) != null) runAt(text, i) else 1;
                continue;
            };
            var plain = text[from..i];
            if (found.node) |node| if (node == .line_break) {
                plain = std.mem.trimEnd(u8, plain, " ");
            };
            if (plain.len > 0) try out.append(p.arena, .{ .text = plain });
            if (found.node) |node| try out.append(p.arena, node);
            i = found.end;
            from = i;
        }
        if (from < text.len) try out.append(p.arena, .{ .text = text[from..] });
        return out.items;
    }

    const Found = struct { node: ?Inline, end: usize };

    fn span(p: *Parser, search: *Search, i: usize, depth: u8, unfinished: bool) !?Found {
        const text = search.text;
        const rest = text[i..];
        switch (text[i]) {
            '\\' => {
                if (rest.len < 2) return if (unfinished) .{ .node = null, .end = text.len } else null;
                if (rest[1] == '\n') return .{ .node = .line_break, .end = i + 2 };
                if (!isPunctuation(rest[1])) return null;
                return .{ .node = .{ .text = rest[1..2] }, .end = i + 2 };
            },
            '\n' => {
                if (!std.mem.endsWith(u8, text[0..i], "  ")) return null;
                return .{ .node = .line_break, .end = i + 1 };
            },
            '`' => {
                const n = runAt(text, i);
                if (search.ticks(i + n, n)) |end| return .{ .node = .{ .code = codeText(text[i + n .. end]) }, .end = end + n };
                if (!unfinished) return null;
                return .{ .node = if (rest.len > n) .{ .code = rest[n..] } else null, .end = text.len };
            },
            '*', '_', '~' => {
                const c = text[i];
                const run = runAt(text, i);
                if (c == '~' and run != 2) return null;
                const word_before = i > 0 and std.ascii.isAlphanumeric(text[i - 1]);
                if (c == '_' and word_before) return null;
                if (i + run >= text.len) return if (unfinished and !word_before and run <= 3 and i > 0 and text[i - 1] == ' ') .{ .node = null, .end = text.len } else null;
                if (run > 3 or std.ascii.isWhitespace(text[i + run])) return null;
                var n = run;
                while (n > 0) : (n -= 1) {
                    const end = search.closer(i + n, c, n) orelse continue;
                    return .{ .node = try p.emphasis(text[i + n .. end], c, n, depth, false), .end = end + n };
                }
                if (!unfinished or word_before) return null;
                return .{ .node = try p.emphasis(rest[run..], c, run, depth, true), .end = text.len };
            },
            '!' => {
                // A picture's address can carry what was said to someone else's server, so nothing loads until it is clicked.
                if (rest.len < 2 or rest[1] != '[') return null;
                return p.link(search, i + 1, depth, unfinished);
            },
            '[' => return p.link(search, i, depth, unfinished),
            '<' => {
                for ([_][]const u8{ "<br>", "<br/>", "<br />" }) |tag| {
                    if (std.ascii.startsWithIgnoreCase(rest, tag)) return .{ .node = .line_break, .end = i + tag.len };
                }
                const end = std.mem.findScalar(u8, rest[0..@min(rest.len, 2048)], '>') orelse return null;
                if (!isWeb(rest[1..end]) or !isSafe(rest[1..end])) return null;
                return .{ .node = try p.bare(rest[1..end]), .end = i + end + 1 };
            },
            'h', 'H' => {
                if (!isWeb(rest) or (i > 0 and std.ascii.isAlphanumeric(text[i - 1]))) return null;
                const url = trimUrl(rest[0 .. std.mem.findAny(u8, rest, " \t\n<>\"`") orelse rest.len]);
                if (!isSafe(url) or (std.mem.endsWith(u8, url, "/") and url.len <= "https://".len)) return null;
                return .{ .node = try p.bare(url), .end = i + url.len };
            },
            else => return null,
        }
    }

    fn emphasis(p: *Parser, text: []const u8, c: u8, n: usize, depth: u8, unfinished: bool) !Inline {
        const inner = try p.spans(text, depth + 1, unfinished);
        if (c == '~') return .{ .strike = inner };
        return switch (n) {
            1 => .{ .em = inner },
            2 => .{ .strong = inner },
            else => .{ .strong = try p.arena.dupe(Inline, &.{.{ .em = inner }}) },
        };
    }

    fn link(p: *Parser, search: *Search, i: usize, depth: u8, unfinished: bool) !?Found {
        const text = search.text;
        const close = search.bracket(i) orelse {
            // Until its address arrives, a link shows as its text. A footnote or a list index stays as it is.
            if (!unfinished or i + 1 >= text.len or !std.ascii.isAlphabetic(text[i + 1])) return null;
            return .{ .node = .{ .strong = try p.spans(text[i + 1 ..], depth + 1, true) }, .end = text.len };
        };
        const label = text[i + 1 .. close];
        if (close + 1 >= text.len or text[close + 1] != '(') return null;
        const inner = try p.spans(label, depth + 1, false);
        const end = parenEnd(text, close + 1) orelse {
            if (!unfinished) return null;
            return .{ .node = .{ .strong = inner }, .end = text.len };
        };
        const target = std.mem.trim(u8, text[close + 2 .. end], " \n");
        // `[text](address "title")`
        const href = std.mem.trim(u8, target[0 .. std.mem.findAny(u8, target, " \n") orelse target.len], "<>");
        if (!isSafe(href)) return .{ .node = if (label.len > 0) .{ .text = label } else null, .end = end + 1 };
        const shown: []const Inline = if (inner.len > 0) inner else try p.arena.dupe(Inline, &.{.{ .text = href }});
        return .{ .node = .{ .link = .{ .href = href, .text = shown } }, .end = end + 1 };
    }

    fn bare(p: *Parser, url: []const u8) !Inline {
        return .{ .link = .{ .href = url, .text = try p.arena.dupe(Inline, &.{.{ .text = url }}) } };
    }
};

// Finds what closes a span. A failed search isn't repeated, so a text full of openers stays fast.
const Search = struct {
    text: []const u8,
    no_closer: [3][4]bool = @splat(@splat(false)),
    no_ticks: [8]bool = @splat(false),
    no_bracket: bool = false,

    fn closer(s: *Search, from: usize, c: u8, n: usize) ?usize {
        const missing = &s.no_closer[std.mem.findScalar(u8, "*_~", c).?][n];
        if (missing.*) return null;
        var i = from;
        while (i < s.text.len) {
            if (s.text[i] == '\\') {
                i += 2;
            } else if (s.text[i] == '`') {
                const run = runAt(s.text, i);
                i = if (s.ticks(i + run, run)) |end| end + run else i + run;
            } else if (s.text[i] == c) {
                const run = runAt(s.text, i);
                const end = i + run;
                const closes = i > from and !std.ascii.isWhitespace(s.text[i - 1]) and
                    (c != '_' or end >= s.text.len or !std.ascii.isAlphanumeric(s.text[end]));
                if (closes and (run == n or (run == 3 and n < 3))) return end - n;
                i = end;
            } else i += 1;
        }
        missing.* = true;
        return null;
    }

    fn ticks(s: *Search, from: usize, n: usize) ?usize {
        if (n < s.no_ticks.len and s.no_ticks[n]) return null;
        var i = from;
        while (std.mem.findScalarPos(u8, s.text, i, '`')) |at| {
            const run = runAt(s.text, at);
            if (run == n) return at;
            i = at + run;
        }
        if (n < s.no_ticks.len) s.no_ticks[n] = true;
        return null;
    }

    fn bracket(s: *Search, open: usize) ?usize {
        if (s.no_bracket) return null;
        var nested: usize = 0;
        var i = open + 1;
        while (i < s.text.len) : (i += 1) switch (s.text[i]) {
            '\\' => i += 1,
            '[' => nested += 1,
            ']' => {
                if (nested == 0) return i;
                nested -= 1;
            },
            else => {},
        };
        s.no_bracket = nested == 0;
        return null;
    }
};

const Fence = struct {
    char: u8,
    len: usize,
    indent: usize,
    language: []const u8,

    fn open(line: []const u8) ?Fence {
        const text = std.mem.trimStart(u8, line, " \t");
        if (text.len < 3 or (text[0] != '`' and text[0] != '~')) return null;
        const len = runAt(text, 0);
        const info = std.mem.trim(u8, text[len..], " \t");
        if (len < 3 or (text[0] == '`' and std.mem.findScalar(u8, info, '`') != null)) return null;
        const end = std.mem.findAny(u8, info, " \t{") orelse info.len;
        return .{ .char = text[0], .len = len, .indent = indentOf(line), .language = info[0..end] };
    }

    fn closes(f: Fence, line: []const u8) bool {
        const text = std.mem.trim(u8, line, " \t");
        return text.len >= f.len and text[0] == f.char and runAt(text, 0) == text.len;
    }
};

const Marker = struct {
    // `-`, `*`, `+`, or the `.` or `)` after a number.
    kind: u8,
    number: ?u32,
    indent: usize,
    width: usize,
    text: []const u8,

    fn of(line: []const u8) ?Marker {
        const indent = indentOf(line);
        const text = std.mem.trimStart(u8, line, " \t");
        if (text.len == 0) return null;
        var digits: usize = 0;
        while (digits < text.len and digits < 9 and std.ascii.isDigit(text[digits])) digits += 1;
        if (digits == text.len) return null;
        const kind = text[digits];
        if (std.mem.findScalar(u8, if (digits > 0) ".)" else "-*+", kind) == null) return null;
        const after = text[digits + 1 ..];
        if (after.len > 0 and after[0] != ' ' and after[0] != '\t') return null;
        const inner = std.mem.trimStart(u8, after, " \t");
        const gap = if (inner.len == 0) 1 else after.len - inner.len;
        return .{
            .kind = kind,
            .number = if (digits > 0) std.fmt.parseInt(u32, text[0..digits], 10) catch return null else null,
            .indent = indent,
            .width = indent + digits + 1 + gap,
            .text = inner,
        };
    }
};

fn headingOf(line: []const u8) ?struct { level: u8, text: []const u8 } {
    const text = std.mem.trim(u8, line, " \t");
    if (text.len == 0 or text[0] != '#') return null;
    const level = runAt(text, 0);
    if (level > 6 or (text.len > level and text[level] != ' ')) return null;
    const inner = std.mem.trim(u8, text[level..], " ");
    const closed = std.mem.trimEnd(u8, inner, "#");
    const done = closed.len == 0 or closed[closed.len - 1] == ' ';
    return .{ .level = @intCast(level), .text = if (done) std.mem.trimEnd(u8, closed, " ") else inner };
}

fn isRule(line: []const u8) bool {
    var count: usize = 0;
    var char: u8 = 0;
    for (line) |c| switch (c) {
        ' ', '\t' => {},
        '-', '*', '_' => {
            if (count > 0 and c != char) return false;
            char = c;
            count += 1;
        },
        else => return false,
    };
    return count >= 3;
}

fn quoted(line: []const u8) ?[]const u8 {
    const text = std.mem.trimStart(u8, line, " ");
    if (text.len == 0 or text[0] != '>') return null;
    return if (text.len > 1 and text[1] == ' ') text[2..] else text[1..];
}

fn checkbox(text: []const u8) ?bool {
    if (text.len < 4 or text[0] != '[' or text[2] != ']' or text[3] != ' ') return null;
    return switch (text[1]) {
        ' ' => false,
        'x', 'X' => true,
        else => null,
    };
}

// `| --- | :-: |`
fn isDelimiter(line: []const u8) bool {
    const text = std.mem.trim(u8, line, " \t");
    var dashes = false;
    for (text) |c| switch (c) {
        '-' => dashes = true,
        '|', ':', ' ' => {},
        else => return false,
    };
    return dashes and std.mem.findScalar(u8, text, '|') != null;
}

// Starts something else, without a blank line in between.
fn interrupts(line: []const u8) bool {
    if (Fence.open(line) != null or headingOf(line) != null or isRule(line) or quoted(line) != null) return true;
    const marker = Marker.of(line) orelse return false;
    return marker.text.len > 0 and (marker.number orelse 1) == 1;
}

fn isBlank(line: []const u8) bool {
    return std.mem.trim(u8, line, " \t").len == 0;
}

fn indentOf(line: []const u8) usize {
    var width: usize = 0;
    for (line) |c| width += switch (c) {
        ' ' => 1,
        '\t' => 4,
        else => break,
    };
    return width;
}

fn dedent(line: []const u8, width: usize) []const u8 {
    var i: usize = 0;
    var seen: usize = 0;
    while (i < line.len and seen < width) : (i += 1) seen += switch (line[i]) {
        ' ' => 1,
        '\t' => 4,
        else => break,
    };
    return line[i..];
}

fn runAt(text: []const u8, i: usize) usize {
    var end = i;
    while (end < text.len and text[end] == text[i]) end += 1;
    return end - i;
}

fn codeText(text: []const u8) []const u8 {
    const padded = text.len > 2 and text[0] == ' ' and text[text.len - 1] == ' ';
    return if (padded) text[1 .. text.len - 1] else text;
}

fn parenEnd(text: []const u8, open: usize) ?usize {
    var nested: usize = 0;
    for (text[open..], open..) |c, i| switch (c) {
        '(' => nested += 1,
        ')' => {
            nested -= 1;
            if (nested == 0) return i;
        },
        '\n' => return null,
        else => {},
    };
    return null;
}

fn isWeb(text: []const u8) bool {
    return std.ascii.startsWithIgnoreCase(text, "http://") or std.ascii.startsWithIgnoreCase(text, "https://");
}

// The sentence's punctuation isn't the address's.
fn trimUrl(url: []const u8) []const u8 {
    var end = url.len;
    while (end > 0) : (end -= 1) switch (url[end - 1]) {
        '.', ',', ';', ':', '!', '?', '\'', '*', '_', '~', ']', '|' => {},
        ')' => if (std.mem.countScalar(u8, url[0..end], '(') >= std.mem.countScalar(u8, url[0..end], ')')) break,
        else => break,
    };
    return url[0..end];
}

fn isPunctuation(c: u8) bool {
    return std.ascii.isGraphical(c) and !std.ascii.isAlphanumeric(c);
}

test isSafe {
    for ([_][]const u8{ "https://ziex.dev", "HTTP://a.b", "mailto:a@b.c", "/docs?a=b:c", "#top", "page" }) |href| try std.testing.expect(isSafe(href));
    for ([_][]const u8{ "", "javascript:alert(1)", "JavaScript:x", "java\tscript:x", " javascript:x", "data:text/html,x", "vbscript:x", "/\\evil.com" }) |href| {
        try std.testing.expect(!isSafe(href));
    }
}

const std = @import("std");
const Allocator = std.mem.Allocator;
