/// The Markdown the editor was given, by its blocks. A block that reads the same as
/// when it was loaded is saved in its own words, so only what you change is rewritten.
const Document = @This();

arena: std.heap.ArenaAllocator,
sources: std.ArrayList(Source) = .empty,
// Before the first block and after the last.
lead: []const u8 = "",
tail: []const u8 = "\n",
first: u32 = 0,

const Source = struct {
    text: []const u8,
    // Up to the next block.
    gap: []const u8,
    tag: model.Tag,
    // How the editor would write it.
    tidy: []const u8,
    number: u32,
};

pub fn init(gpa: Allocator) Document {
    return .{ .arena = .init(gpa) };
}

pub fn deinit(document: *Document) void {
    document.arena.deinit();
}

// The blocks of `text`, in `arena`. What was loaded before stays known, for undo.
pub fn load(document: *Document, arena: Allocator, text: []const u8) !std.ArrayList(Block) {
    const kept = document.arena.allocator();
    const own = try kept.dupe(u8, text);
    const parsed = try blocks.parse(arena, own);
    // A block without a source, so what was loaded before and this don't look like neighbours.
    if (document.sources.items.len > 0) try document.sources.append(kept, .{ .text = "", .gap = "", .tag = .divider, .tidy = "", .number = 0 });
    const first = document.sources.items.len;
    document.first = @intCast(first);
    document.lead = if (parsed.ranges.len > 0) own[0..parsed.ranges[0].start] else "";
    document.tail = if (parsed.ranges.len > 0) own[parsed.ranges[parsed.ranges.len - 1].end..] else "\n";

    var numbers: Numbers = .{};
    for (parsed.blocks, parsed.ranges, 0..) |*block, range, i| {
        const source = own[range.start..range.end];
        if (!try isStable(arena, block)) {
            // The editor would change what it means, so it stays as it is written.
            block.kind = .raw;
            block.spans = .empty;
            try block.spans.append(arena, .{ .text = source });
        }
        block.source = @intCast(first + i);
        const end = if (i + 1 < parsed.ranges.len) parsed.ranges[i + 1].start else range.end;
        try document.sources.append(kept, .{
            .text = source,
            .gap = own[range.end..end],
            .tag = block.kind,
            .tidy = "",
            .number = numbers.next(block.kind),
        });
    }
    // The way through the page and back.
    const root = try view.write(arena, parsed.blocks, .{});
    const back = try view.read(arena, root, .own);
    for (back.items) |*block| if (block.source) |i| {
        document.sources.items[i].tidy = try kept.dupe(u8, try tidyOf(arena, block));
    };
    return .fromOwnedSlice(parsed.blocks);
}

fn isStable(arena: Allocator, block: *const Block) !bool {
    if (!block.hasText() or block.isEmpty()) return true;
    const is_item = block.kind == .item;
    const once = try std.mem.concat(arena, u8, &.{ if (is_item) "- " else "", try tidyOf(arena, block) });
    const again = (try blocks.parse(arena, once)).blocks;
    if (again.len != 1 or std.meta.activeTag(again[0].kind) != std.meta.activeTag(block.kind)) return false;
    const twice = try std.mem.concat(arena, u8, &.{ if (is_item) "- " else "", try tidyOf(arena, &again[0]) });
    return std.mem.eql(u8, once, twice) and std.mem.eql(u8, try block.plain(arena), try again[0].plain(arena));
}

fn tidyOf(arena: Allocator, block: *const Block) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    try blocks.write(arena, &out, block);
    return out.items;
}

// The number of each item in its list.
const Numbers = struct {
    items: [max_depth]Item = undefined,
    counts: [max_depth]u32 = undefined,
    depth: usize = 0,

    fn next(n: *Numbers, kind: Kind) u32 {
        if (kind != .item) {
            n.depth = 0;
            return 0;
        }
        const item = kind.item;
        const at = @min(item.depth, n.depth, max_depth - 1);
        const goes_on = n.depth > at and n.items[at].isSameList(item);
        n.counts[at] = if (goes_on) n.counts[at] +| 1 else item.start;
        n.items[at] = item;
        n.depth = at + 1;
        return n.counts[at];
    }
};

// The Markdown for `list`, in `arena`.
pub fn save(document: *const Document, arena: Allocator, list: []const Block) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    var numbers: Numbers = .{};
    var indents: [max_depth]Indent = undefined;
    var previous: ?*const Block = null;
    var has_moved = false;
    var item_gap: []const u8 = "\n";
    for (list) |*block| {
        if (isNothing(block)) continue;
        if (previous) |before| {
            try out.appendSlice(arena, document.gapBetween(before, block, &item_gap));
        } else {
            const is_first = block.source == document.first and document.sources.items.len > 0;
            if (is_first) try out.appendSlice(arena, document.lead);
        }
        const follows = if (previous) |before| !has_moved and document.areNeighbours(before, block) else block.source == document.first;
        previous = block;
        const depth_before = numbers.depth;
        const number = numbers.next(block.kind);
        const tidy = try tidyOf(arena, block);
        const source = document.sourceOf(block);
        const is_same = if (source) |one| one.number == number and std.mem.eql(u8, one.tidy, tidy) else false;
        if (block.kind != .item) {
            has_moved = false;
            try out.appendSlice(arena, if (is_same) source.?.text else tidy);
            continue;
        }
        const item = block.kind.item;
        const at = numbers.depth - 1;
        const marker = if (source) |one| blocks.Marker.of(one.text) else null;
        const above: usize = if (at > 0) indents[at - 1].own else 0;
        const wanted: usize = if (at < depth_before) indents[at].own else if (at > 0) indents[at - 1].text else 0;
        const indent = if (marker) |m| fits: {
            const low = if (at == 0) 0 else if (follows) above + 2 else indents[at - 1].text;
            const high = if (at < depth_before) indents[at].own + 2 else if (follows) std.math.maxInt(usize) else if (at == 0) 1 else low + 2;
            break :fits if (m.indent >= low and m.indent < high) m.indent else wanted;
        } else wanted;
        has_moved = marker == null or marker.?.indent != indent;
        const is_kept = is_same and marker.?.indent == indent and marker.?.sign == item.marker and (marker.?.number != null) == item.ordered;
        if (is_kept) {
            indents[at] = .{ .own = indent, .text = marker.?.width };
            try out.appendSlice(arena, source.?.text);
            continue;
        }
        const start = out.items.len;
        try out.appendNTimes(arena, ' ', indent);
        if (item.ordered) try out.print(arena, "{d}", .{number});
        try out.append(arena, item.marker);
        const width = out.items.len - start + 1;
        indents[at] = .{ .own = indent, .text = width };
        var lines = std.mem.splitScalar(u8, tidy, '\n');
        const first = lines.first();
        if (first.len > 0) for ([_][]const u8{ " ", first }) |part| try out.appendSlice(arena, part);
        while (lines.next()) |line| {
            try out.append(arena, '\n');
            try out.appendNTimes(arena, ' ', width);
            try out.appendSlice(arena, line);
        }
    }
    if (previous == null) return "";
    try out.appendSlice(arena, document.tail);
    return out.items;
}

const Indent = struct { own: usize, text: usize };

fn sourceOf(document: *const Document, block: *const Block) ?*const Source {
    const i = block.source orelse return null;
    if (i >= document.sources.items.len) return null;
    const source = &document.sources.items[i];
    return if (source.tag == std.meta.activeTag(block.kind)) source else null;
}

fn areNeighbours(document: *const Document, a: *const Block, b: *const Block) bool {
    return document.sourceOf(a) != null and document.sourceOf(b) != null and b.source.? == a.source.? + 1;
}

fn gapBetween(document: *const Document, a: *const Block, b: *const Block, item_gap: *[]const u8) []const u8 {
    const are_items = a.kind == .item and b.kind == .item;
    if (!are_items) item_gap.* = "\n";
    if (document.sourceOf(a)) |source| if (document.areNeighbours(a, b)) {
        if (are_items) item_gap.* = source.gap;
        return source.gap;
    };
    if (!are_items) return "\n\n";
    // Between new items, as between the ones around them.
    if (document.sourceOf(b)) |source| if (b.source.? > document.first) {
        const before = document.sources.items[b.source.? - 1];
        if (before.tag == .item and source.tag == .item) item_gap.* = before.gap;
    };
    return item_gap.*;
}

// Markdown has no empty paragraphs, and a picture on its way has no address yet.
fn isNothing(block: *const Block) bool {
    return switch (block.kind) {
        .paragraph, .raw => for (block.spans.items) |span| {
            if (span.kind == .image or span.kind == .verbatim or span.marks.code or std.mem.trim(u8, span.text, " \t\n").len > 0) break false;
        } else true,
        .image => |image| image.upload != null,
        else => false,
    };
}

// Words of prose, without code and pictures.
pub fn wordCount(list: []const Block) usize {
    var n: usize = 0;
    for (list) |block| {
        if (!block.hasText()) continue;
        var in_word = false;
        for (block.spans.items) |span| switch (span.kind) {
            .text => for (span.text) |c| {
                const is_space = std.ascii.isWhitespace(c);
                if (!in_word and (std.ascii.isAlphanumeric(c) or c >= 0x80)) {
                    n += 1;
                    in_word = true;
                }
                if (is_space) in_word = false;
            },
            .line_break, .image => in_word = false,
            else => {},
        };
    }
    return n;
}

const std = @import("std");
const blocks = @import("blocks.zig");
const model = @import("model.zig");
const view = @import("view.zig");
const max_depth = blocks.max_depth;
const Allocator = std.mem.Allocator;
const Block = model.Block;
const Item = model.Item;
const Kind = model.Kind;

fn expectRoundTrip(text: []const u8) !void {
    const gpa = std.testing.allocator;
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const a = arena.allocator();
    var document: Document = .init(gpa);
    defer document.deinit();
    const loaded = try document.load(a, text);
    // Through HTML text, as in the browser.
    var out: std.Io.Writer.Allocating = .init(a);
    try html.writeAll(&out.writer, (try view.write(a, loaded.items, .{})).children.items);
    const back = try view.read(a, try html.parse(a, out.written()), .own);
    try std.testing.expectEqualStrings(text, try document.save(a, back.items));
}

const html = @import("html.zig");

test "what isn't touched comes back byte for byte" {
    for ([_][]const u8{
        "one paragraph, no line at the end",
        "\n\n  # Loose *start* #\ntext right below\n\n\n\nthree lines apart  \nhard break\n",
        "Title\n=====\r\n\r\nSub\r\n---\r\n\r\n* star\r\n+ plus\r\n",
        "- a\n    - four spaces\n    - again\n\n- loose\n\n1. one\n1. one again\n7. seven\n",
        "3) three\n4) four\n   more of four\n\n- [ ] todo\n- [X] done\n- [ ]\n",
        "~~~js title=\"a.js\" {1,3}\nlet a = `b`\n\n\n~~~\n\n````md\n```\nnested\n```\n````\n\n``` zig\nopen",
        "> quote __with__ _marks_\n> second line\n>\n>  new paragraph\nlazy\n\n> [!WARNING]\n> careful\n\n> [!NOTE]\n\n> # heading in a quote\n",
        "| a | b |\n|:--|--:|\n| `x|y` | 2 |\n\na | b\n- | -\n1 | 2\n",
        "<details>\n<summary>More</summary>\n\nHidden **text**\n\n</details>\n\n<!-- a\n\ncomment -->\n\n<br>\n",
        "![](/a.webp align=\"center\")\n\n![alt *text*](b.png \"Title\") and text\n\n[![badge](b.svg)](https://e.com)\n",
        "%[https://youtu.be/x]\n\n$$\n\\sum_i x_i\n$$\n\n[ref]: https://e.com 'Title'\n[^1]: A note\n    goes on\n\nText[^1] with [ref] and [text][ref].\n",
        "---\ntitle: Post\ntags: [a, b]\n---\n\nBody &amp; more &copy; &nbsp; text\n\n***\n\n_ _ _\n",
        "    indented code\n\n    more\n\n- item\n\n      code in item\n- next\n",
        "a <kbd>Ctrl</kbd>+<kbd>C</kbd> b<br/>c <https://e.com/a_b> https://e.com/_x_\\\nnext \\*not em\\*\n",
        "**bold**text *a*b ***both*** **a *b** c* `` ` `` ~~x~~ ~y~ __init__ snake_case_name 2*3*4\n",
        "\u{421}\u{43b}\u{43e}\u{432}\u{430} \u{65e5}\u{672c}\u{8a9e} \u{1F469}\u{200D}\u{1F680} e\u{301}\u{a0}x\n",
        "[a](b (c) \"d\") [e](<f g>) [h]() [](i) ![]() [j](k\n[l](javascript:alert(1))\n",
        "* a\n\n  second paragraph\n\n* b\n\n  ```\n  x\n  ```\n\nafter\n",
        "",
        "\n\n",
    }) |text| {
        errdefer std.debug.print("in:\n{s}\n", .{text});
        if (std.mem.trim(u8, text, "\n").len > 0) try expectRoundTrip(text);
    }
}

test "any text comes back byte for byte" {
    var random: std.Random.DefaultPrng = .init(11);
    const pieces = [_][]const u8{
        "a",    "word ",    " ",      "\n",     "\n\n", "- ",   "  - ", "1. ", "# ",  "> ",   "**", "*",    "_",   "`",               "```",  "~~",  "[",  "](b)",  "![",
        "<b>",  "<div>",    "|",      "---",    "\\",   "[ ] ", "    ", "\t",  "===", "\r\n", "$$", "<!--", "-->", "https://e.com/a", "[^1]", "|-|", "+ ", "&amp;", "<br>",
        "  \n", "> [!A]\n", "\u{e9}", "[a]: b", "(",    ")",
    };
    for (0..4_000) |_| {
        var text: [160]u8 = undefined;
        var len: usize = 0;
        for (0..random.random().intRangeAtMost(usize, 1, 14)) |_| {
            const piece = pieces[random.random().uintLessThan(usize, pieces.len)];
            @memcpy(text[len..][0..piece.len], piece);
            len += piece.len;
        }
        if (std.mem.trim(u8, text[0..len], " \t\r\n\u{a0}").len == 0) continue;
        errdefer std.debug.print("in: {f}\n", .{std.zig.fmtString(text[0..len])});
        try expectRoundTrip(text[0..len]);
    }
}
