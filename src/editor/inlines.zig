// The Markdown inside a block, as spans and back.
// The kit's Markdown component reads text to show it; here nothing may get lost, so what has no
// visual form (inline HTML, footnotes, reference links) becomes a verbatim span.
pub fn parse(arena: Allocator, text: []const u8) Allocator.Error![]Span {
    var parser: Parser = .{ .arena = arena };
    try parser.spans(text, .{}, "", 0);
    return parser.out.items;
}

const max_depth = 12;

const Parser = struct {
    arena: Allocator,
    out: std.ArrayList(Span) = .empty,

    fn spans(p: *Parser, text: []const u8, marks: Marks, link: []const u8, depth: u8) Allocator.Error!void {
        if (depth >= max_depth) return p.plain(text, marks, link);
        var search: Search = .{ .text = text };
        var from: usize = 0;
        var i: usize = 0;
        while (i < text.len) {
            const c = text[i];
            const rest = text[i..];
            switch (c) {
                '\\' => if (rest.len > 1 and rest[1] == '\n') {
                    try p.plain(text[from..i], marks, link);
                    try p.out.append(p.arena, .{ .kind = .line_break, .marks = marks, .link = link });
                    i += 2;
                    from = i;
                    continue;
                } else if (rest.len > 1 and isPunctuation(rest[1])) {
                    try p.plain(text[from..i], marks, link);
                    from = i + 1;
                    i += 2;
                    continue;
                },
                '\n' => if (std.mem.endsWith(u8, text[from..i], "  ")) {
                    try p.plain(std.mem.trimEnd(u8, text[from..i], " "), marks, link);
                    try p.out.append(p.arena, .{ .kind = .line_break, .marks = marks, .link = link });
                    i += 1;
                    from = i;
                    continue;
                },
                '`' => {
                    const run = runAt(text, i);
                    const end = search.ticks(i + run, run) orelse {
                        i += run;
                        continue;
                    };
                    try p.plain(text[from..i], marks, link);
                    const code = try p.arena.dupe(u8, codeText(text[i + run .. end]));
                    std.mem.replaceScalar(u8, code, '\n', ' ');
                    try p.out.append(p.arena, .{ .text = code, .marks = model.with(marks, .code, true), .link = link });
                    i = end + run;
                    from = i;
                    continue;
                },
                '*', '_', '~' => {
                    const run = runAt(text, i);
                    const found = p.emphasis(&search, i, run) orelse {
                        // The whole run, so its tail isn't read as a shorter one.
                        i += run;
                        continue;
                    };
                    try p.plain(text[from..i], marks, link);
                    var inner = marks;
                    if (c == '~') inner.strike = true else {
                        if (found.len != 2) inner.em = true;
                        if (found.len != 1) inner.strong = true;
                    }
                    try p.spans(text[i + found.len .. found.close], inner, link, depth + 1);
                    i = found.close + found.len;
                    from = i;
                    continue;
                },
                '!', '[' => if (try p.bracketed(&search, i, from, marks, link, depth)) |end| {
                    i = end;
                    from = i;
                    continue;
                },
                '<' => if (angled(rest)) |found| {
                    try p.plain(text[from..i], marks, link);
                    try p.out.append(p.arena, switch (found.kind) {
                        .address => .{ .text = rest[1 .. found.len - 1], .marks = marks, .link = if (link.len > 0) link else rest[0..found.len] },
                        .line_break => .{ .kind = .line_break, .text = rest[0..found.len], .marks = marks, .link = link },
                        .tag => .{ .kind = .verbatim, .text = rest[0..found.len], .marks = marks, .link = link },
                    });
                    i += found.len;
                    from = i;
                    continue;
                },
                'h', 'H' => if (link.len == 0) if (urlAt(text, i)) |url| {
                    try p.plain(text[from..i], marks, link);
                    try p.out.append(p.arena, .{ .text = url, .marks = marks, .link = url });
                    i += url.len;
                    from = i;
                    continue;
                },
                else => {},
            }
            i += 1;
        }
        try p.plain(text[from..], marks, link);
    }

    fn plain(p: *Parser, text: []const u8, marks: Marks, link: []const u8) !void {
        if (text.len == 0) return;
        try append(p.arena, &p.out, .{ .text = text, .marks = marks, .link = link });
    }

    const Emphasis = struct { len: usize, close: usize };

    fn emphasis(p: *Parser, search: *Search, i: usize, run: usize) ?Emphasis {
        _ = p;
        const text = search.text;
        const c = text[i];
        if (c == '~' and run != 2) return null;
        if (run > 3 or i + run >= text.len or std.ascii.isWhitespace(text[i + run])) return null;
        if (c == '_' and i > 0 and isWord(text[i - 1])) return null;
        var len = run;
        while (len > 0) : (len -= 1) {
            if (c == '~' and len != 2) break;
            if (search.closer(i + len, c, len)) |close| return .{ .len = len, .close = close };
        }
        return null;
    }

    // Where a link, an image or a reference that begins at `i` ends.
    fn bracketed(p: *Parser, search: *Search, i: usize, from: usize, marks: Marks, link: []const u8, depth: u8) !?usize {
        const text = search.text;
        const is_image = text[i] == '!';
        const open = i + @intFromBool(is_image);
        if (open >= text.len or text[open] != '[') return null;
        const close = search.bracket(open) orelse return null;
        const label = text[open + 1 .. close];
        const next = if (close + 1 < text.len) text[close + 1] else 0;
        if (next == '(') if (parenEnd(text, close + 1)) |end| {
            const target = std.mem.trim(u8, text[close + 2 .. end], " \n");
            // A link in a link stays text, and `[]()` has nothing to show.
            if (is_image or (link.len == 0 and label.len > 0 and target.len > 0)) {
                try p.plain(text[from..i], marks, link);
                if (is_image) {
                    try p.out.append(p.arena, .{ .kind = .image, .text = label, .target = target, .marks = marks, .link = link });
                } else try p.spans(label, marks, target, depth + 1);
                return end + 1;
            }
        };
        const is_reference = (label.len > 1 and label[0] == '^') or next == '[';
        if (!is_reference) return null;
        const end = if (next == '[') (search.bracket(close + 1) orelse return null) + 1 else close + 1;
        try p.plain(text[from..i], marks, link);
        try p.out.append(p.arena, .{ .kind = .verbatim, .text = text[i..end], .marks = marks, .link = link });
        return end;
    }
};

// Joined to the text before it when they look the same.
pub fn append(arena: Allocator, out: *std.ArrayList(Span), span: Span) !void {
    if (span.kind == .text and out.items.len > 0) {
        const last = &out.items[out.items.len - 1];
        // An address keeps to itself, or it would grow.
        if (last.kind == .text and last.isAlike(span) and (span.link.len == 0 or !isBare(last.*))) {
            last.text = try std.mem.concat(arena, u8, &.{ last.text, span.text });
            return;
        }
    }
    try out.append(arena, span);
}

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
                    (c != '_' or end >= s.text.len or !isWord(s.text[end]));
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

const Angled = struct { kind: enum { address, line_break, tag }, len: usize };

fn angled(text: []const u8) ?Angled {
    if (std.mem.startsWith(u8, text, "<!--")) {
        const end = std.mem.find(u8, text, "-->") orelse return null;
        return .{ .kind = .tag, .len = end + 3 };
    }
    const end = std.mem.findScalar(u8, text[0..@min(text.len, 2048)], '>') orelse return null;
    const inner = text[1..end];
    if (inner.len == 0) return null;
    const is_address = isWeb(inner) or (std.mem.findScalar(u8, inner, '@') != null and std.mem.findScalar(u8, inner, '=') == null);
    if (is_address and std.mem.findAny(u8, inner, " \n<\"") == null) return .{ .kind = .address, .len = end + 1 };
    const name = std.mem.trimStart(u8, inner, "/");
    if (name.len == 0 or !std.ascii.isAlphabetic(name[0]) or inner.len > name.len + 1) return null;
    for (name[0 .. std.mem.findAny(u8, name, " \n/") orelse name.len]) |c| if (!std.ascii.isAlphanumeric(c) and c != '-') return null;
    const is_break = std.ascii.eqlIgnoreCase(std.mem.trimEnd(u8, inner, " /"), "br");
    return .{ .kind = if (is_break) .line_break else .tag, .len = end + 1 };
}

// The Markdown for `spans`. The ends of the selection leave no trace.
pub fn write(arena: Allocator, out: *std.ArrayList(u8), spans: []const Span) Allocator.Error!void {
    var shown: std.ArrayList(Span) = .empty;
    for (spans) |span| if (!span.isEnd()) try append(arena, &shown, span);
    // A mark ends where its paragraph does.
    var rest = trimmed(shown.items);
    while (rest.len > 0) {
        const end = for (1..rest.len) |i| {
            if (rest[i - 1].kind == .line_break and rest[i].kind == .line_break) break i - 1;
        } else rest.len;
        try writeNested(arena, out, rest[0..end], .{}, "");
        rest = rest[end..];
        while (rest.len > 0 and rest[0].kind == .line_break) : (rest = rest[1..]) try writeLeaf(arena, out, rest, 0, false);
    }
}

// Markdown drops the space around a block's text.
fn trimmed(spans: []Span) []Span {
    var out = spans;
    while (out.len > 0) {
        const last = &out[out.len - 1];
        if (last.kind == .text and !last.marks.code) last.text = std.mem.trimEnd(u8, last.text, " \t\n");
        if (last.kind == .line_break or (last.kind == .text and last.text.len == 0)) out.len -= 1 else break;
    }
    while (out.len > 0) {
        const first = &out[0];
        if (first.kind == .text and !first.marks.code) first.text = std.mem.trimStart(u8, first.text, " \t\n");
        if (first.kind == .line_break or (first.kind == .text and first.text.len == 0)) out = out[1..] else break;
    }
    return out;
}

const Wrap = union(enum) { link, mark: Mark };

fn writeNested(arena: Allocator, out: *std.ArrayList(u8), spans: []const Span, open: Marks, link: []const u8) Allocator.Error!void {
    var i: usize = 0;
    while (i < spans.len) {
        // The mark that goes on the longest goes around the others.
        var best: ?Wrap = null;
        var end = i;
        if (spans[i].link.len > 0 and link.len == 0) {
            best = .link;
            end = i + 1;
            while (end < spans.len and std.mem.eql(u8, spans[end].link, spans[i].link) and !isBare(spans[end - 1])) end += 1;
        }
        for ([_]Mark{ .strong, .em, .strike, .code }) |mark| if (model.has(spans[i].marks, mark) and !model.has(open, mark)) {
            var to = i + 1;
            while (to < spans.len and model.has(spans[to].marks, mark)) to += 1;
            if (to > end) {
                best = .{ .mark = mark };
                end = to;
            }
        };
        const wrap = best orelse {
            try writeLeaf(arena, out, spans, i, link.len > 0);
            i += 1;
            continue;
        };
        switch (wrap) {
            .link => try writeLink(arena, out, spans[i..end], open),
            .mark => |mark| if (mark == .code) try writeCode(arena, out, spans[i..end]) else try writeMarked(arena, out, spans[i..end], open, mark, link),
        }
        i = end;
    }
}

fn writeLeaf(arena: Allocator, out: *std.ArrayList(u8), spans: []const Span, i: usize, in_link: bool) !void {
    const span = spans[i];
    switch (span.kind) {
        .text => try writeLiteral(arena, out, span.text, in_link),
        .line_break => try out.appendSlice(arena, if (span.text.len > 0) span.text else "\\\n"),
        .verbatim => try out.appendSlice(arena, span.text),
        .image => for ([_][]const u8{ "![", span.text, "](", span.target, ")" }) |part| try out.appendSlice(arena, part),
        .anchor, .focus => {},
    }
}

fn writeLink(arena: Allocator, out: *std.ArrayList(u8), spans: []const Span, open: Marks) !void {
    const target = spans[0].link;
    if (spans.len == 1 and isBare(spans[0])) return out.appendSlice(arena, target);
    try out.append(arena, '[');
    try writeNested(arena, out, spans, open, target);
    for ([_][]const u8{ "](", target, ")" }) |part| try out.appendSlice(arena, part);
}

// An address that is its own text, written without brackets.
fn isBare(span: Span) bool {
    if (span.kind != .text or span.link.len == 0) return false;
    if (std.mem.eql(u8, span.text, span.link)) {
        const url = urlAt(span.text, 0) orelse return false;
        return url.len == span.text.len;
    }
    if (span.link.len != span.text.len + 2 or !std.mem.eql(u8, span.link[1 .. span.link.len - 1], span.text)) return false;
    const found = angled(span.link) orelse return false;
    return found.kind == .address and found.len == span.link.len;
}

fn writeCode(arena: Allocator, out: *std.ArrayList(u8), spans: []const Span) !void {
    const text = try arena.dupe(u8, try model.plainOf(arena, spans));
    std.mem.replaceScalar(u8, text, '\n', ' ');
    if (text.len == 0) return;
    var longest: usize = 0;
    var i: usize = 0;
    while (std.mem.findScalarPos(u8, text, i, '`')) |at| {
        const run = runAt(text, at);
        longest = @max(longest, run);
        i = at + run;
    }
    const has_space = text[0] == ' ' and text[text.len - 1] == ' ' and std.mem.trim(u8, text, " ").len > 0;
    const pad = if (text[0] == '`' or text[text.len - 1] == '`' or has_space) " " else "";
    try out.appendNTimes(arena, '`', longest + 1);
    for ([_][]const u8{ pad, text, pad }) |part| try out.appendSlice(arena, part);
    try out.appendNTimes(arena, '`', longest + 1);
}

// Space at the edges goes outside, where the marks still count.
fn writeMarked(arena: Allocator, out: *std.ArrayList(u8), spans: []const Span, open: Marks, mark: Mark, link: []const u8) !void {
    const start = out.items.len;
    const after_star = start > 0 and out.items[start - 1] == '*' and (start < 2 or out.items[start - 2] != '\\');
    const sign: []const u8 = switch (mark) {
        .strong => if (after_star) "__" else "**",
        .em => if (after_star) "_" else "*",
        .strike => "~~",
        .code => unreachable,
    };
    try out.appendSlice(arena, sign);
    try writeNested(arena, out, spans, model.with(open, mark, true), link);
    const inner = try arena.dupe(u8, out.items[start + sign.len ..]);
    const text = std.mem.trim(u8, inner, " \n");
    out.shrinkRetainingCapacity(start);
    if (text.len == 0) return out.appendSlice(arena, inner);
    const lead = std.mem.findNone(u8, inner, " \n").?;
    for ([_][]const u8{ inner[0..lead], sign, text, sign, inner[lead + text.len ..] }) |part| try out.appendSlice(arena, part);
}

// Escapes only what would read as Markdown.
fn writeLiteral(arena: Allocator, out: *std.ArrayList(u8), text: []const u8, in_link: bool) !void {
    var i: usize = 0;
    while (i < text.len) {
        if (!in_link) if (urlAt(text, i)) |url| {
            try out.appendSlice(arena, url);
            i += url.len;
            continue;
        };
        const c = text[i];
        const before = if (i > 0) text[i - 1] else 0;
        const after = if (i + 1 < text.len) text[i + 1] else 0;
        const special = switch (c) {
            '\\' => after == 0 or after == '\n' or isPunctuation(after),
            '`' => true,
            '*' => !(before == ' ' and after == ' '),
            '_' => !(isWord(before) and isWord(after)),
            '~' => before == '~' or after == '~' or after == 0 or before == 0,
            '<' => after == 0 or std.ascii.isAlphabetic(after) or after == '/' or after == '!',
            '[' => in_link or after == '^' or after == 0,
            ']' => in_link or after == '(' or after == '[' or after == 0,
            else => false,
        };
        if (special) try out.append(arena, '\\');
        // Two spaces before the end of a line would break it.
        if (c != ' ' or !endsLine(text[i..])) try out.append(arena, c);
        i += 1;
    }
}

fn endsLine(text: []const u8) bool {
    const end = std.mem.findNone(u8, text, " ") orelse return false;
    return text[end] == '\n';
}

fn urlAt(text: []const u8, i: usize) ?[]const u8 {
    const rest = text[i..];
    if (rest.len == 0 or (rest[0] | 0x20) != 'h' or !isWeb(rest) or (i > 0 and isWord(text[i - 1]))) return null;
    var url = rest[0 .. std.mem.findAny(u8, rest, " \t\n<>\"`*\\[]") orelse rest.len];
    while (url.len > 0) {
        const c = url[url.len - 1];
        const closes = c == ')' and std.mem.countScalar(u8, url, ')') > std.mem.countScalar(u8, url, '(');
        if (!closes and std.mem.findScalar(u8, ".,:;!?'_~", c) == null) break;
        url.len -= 1;
    }
    return if (url.len > "https://".len) url else null;
}

fn isWeb(text: []const u8) bool {
    return std.ascii.startsWithIgnoreCase(text, "https://") or std.ascii.startsWithIgnoreCase(text, "http://");
}

fn codeText(text: []const u8) []const u8 {
    if (text.len < 3 or std.mem.trim(u8, text, " \n").len == 0) return text;
    if (!std.ascii.isWhitespace(text[0]) or !std.ascii.isWhitespace(text[text.len - 1])) return text;
    return text[1 .. text.len - 1];
}

fn parenEnd(text: []const u8, open: usize) ?usize {
    var depth: usize = 0;
    var in_angles = false;
    var i = open;
    while (i < text.len) : (i += 1) switch (text[i]) {
        '\\' => i += 1,
        '<' => in_angles = i == open + 1 or in_angles,
        '>' => in_angles = false,
        '(' => if (!in_angles) {
            depth += 1;
        },
        ')' => if (!in_angles) {
            depth -= 1;
            if (depth == 0) return i;
        },
        else => {},
    };
    return null;
}

fn runAt(text: []const u8, i: usize) usize {
    var end = i;
    while (end < text.len and text[end] == text[i]) end += 1;
    return end - i;
}

// Letters of any script count, unlike in ASCII.
fn isWord(c: u8) bool {
    return std.ascii.isAlphanumeric(c) or c >= 0x80;
}

fn isPunctuation(c: u8) bool {
    return std.ascii.isPrint(c) and !std.ascii.isAlphanumeric(c) and c != ' ';
}

const std = @import("std");
const model = @import("model.zig");
const Allocator = std.mem.Allocator;
const Mark = model.Mark;
const Marks = model.Marks;
const Span = model.Span;

fn expectSame(arena: Allocator, text: []const u8) !void {
    var out: std.ArrayList(u8) = .empty;
    try write(arena, &out, try parse(arena, text));
    try std.testing.expectEqualStrings(text, out.items);
}

test "text that is already tidy comes back the same" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    for ([_][]const u8{
        "plain text, 2 * 3 = 6 and snake_case",
        "a **bold** and *slanted* and ~~gone~~ and `code` text",
        "**bold *and slanted* text**",
        "*slanted **and bold** text*",
        "**_both_**",
        "[a **bold** link](/docs \"A title\") and ![a picture](a.png)",
        "[![badge](b.svg)](https://e.com)",
        "https://e.com/a_b_c and <https://e.com/x> and <me@e.com>",
        "a\\\nb",
        "a<br>b <kbd>x</kbd> <!-- hidden --> [^1] [text][ref]",
        "``a`b`` and ` ` and a * star",
        "first\nsecond",
        "caf\u{e9}_au_lait \u{1F600}",
        "[a](<b c>)",
        "[a\\](b)",
        "&amp; &copy;",
    }) |text| try expectSame(arena.allocator(), text);
}

test "other ways to write the same become tidy" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    for ([_][2][]const u8{
        .{ "__bold__ _slanted_", "**bold** *slanted*" },
        .{ "***both***", "**_both_**" },
        .{ "a  \nb", "a\\\nb" },
        .{ "a \nb", "a\nb" },
        .{ "[]()", "[\\]()" },
    }) |pair| {
        var out: std.ArrayList(u8) = .empty;
        try write(arena.allocator(), &out, try parse(arena.allocator(), pair[0]));
        try std.testing.expectEqualStrings(pair[1], out.items);
    }
}

test "typed text stays text" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var random: std.Random.DefaultPrng = .init(7);
    const alphabet = "ab *_`~[]()<>!\\^/=h:.\"";
    for (0..20_000) |_| {
        var text: [12]u8 = undefined;
        for (&text) |*c| c.* = alphabet[random.random().uintLessThan(usize, alphabet.len)];
        const typed = std.mem.trim(u8, &text, " ");
        var out: std.ArrayList(u8) = .empty;
        try write(a, &out, &.{.{ .text = typed }});
        const back = try parse(a, out.items);
        errdefer std.debug.print("typed {s}, written {s}\n", .{ typed, out.items });
        if (typed.len == 0) continue;
        try std.testing.expectEqual(1, back.len);
        try std.testing.expectEqualStrings(typed, back[0].text);
        try std.testing.expectEqual(Marks{}, back[0].marks);
        _ = arena.reset(.retain_capacity);
    }
}

test "marks set on a selection" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_]struct { []const Span, []const u8 }{
        .{ &.{ .{ .text = "a" }, .{ .text = " b ", .marks = .{ .strong = true } }, .{ .text = "c" } }, "a **b** c" },
        .{ &.{ .{ .text = "a", .marks = .{ .strong = true } }, .{ .text = "b", .marks = .{ .em = true } } }, "**a**_b_" },
        .{ &.{.{ .text = "/a", .link = "/a" }}, "[/a](/a)" },
        .{ &.{ .{ .text = "a", .link = "/x" }, .{ .kind = .focus }, .{ .text = "b", .link = "/x" } }, "[ab](/x)" },
        .{ &.{.{ .text = " ", .marks = .{ .strong = true } }}, "" },
        .{ &.{ .{ .text = "a" }, .{ .kind = .line_break } }, "a" },
    }) |case| {
        var out: std.ArrayList(u8) = .empty;
        try write(a, &out, case[0]);
        try std.testing.expectEqualStrings(case[1], out.items);
    }
}
