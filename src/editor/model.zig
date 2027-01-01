// What is being edited: a flat list of blocks, whose text is a flat list of spans.
// Flat, so that a change is a change to a list. Lists nest by their items' depth.
pub const Doc = struct {
    arena: Allocator,
    blocks: std.ArrayList(Block) = .empty,

    pub const Place = struct { block: usize, span: usize };
    pub const Range = struct { from: Place, to: Place };

    // The ends of the selection in the order of the text. The same place twice for a caret.
    pub fn selection(doc: *const Doc) ?Range {
        var from: ?Place = null;
        var to: Place = undefined;
        for (doc.blocks.items, 0..) |block, b| for (block.spans.items, 0..) |span, s| if (span.isEnd()) {
            to = .{ .block = b, .span = s };
            if (from == null) from = to;
        };
        return .{ .from = from orelse return null, .to = to };
    }
};

pub const Block = struct {
    kind: Kind = .paragraph,
    spans: std.ArrayList(Span) = .empty,
    // Where it came from in the Markdown that was loaded.
    source: ?u32 = null,

    // Without content, whether or not the selection is in it.
    pub fn isEmpty(block: *const Block) bool {
        for (block.spans.items) |span| if (span.kind != .text or span.text.len > 0) if (!span.isEnd()) return false;
        return true;
    }

    pub fn hasText(block: *const Block) bool {
        return switch (block.kind) {
            .paragraph, .heading, .quote, .callout, .item => true,
            .code, .raw, .image, .divider => false,
        };
    }

    pub fn isCode(block: *const Block) bool {
        return block.kind == .code or block.kind == .raw;
    }

    // What a reader sees, on several lines where it breaks.
    pub fn plain(block: *const Block, arena: Allocator) ![]const u8 {
        return plainOf(arena, block.spans.items);
    }
};

pub const Kind = union(enum) {
    paragraph,
    heading: u8,
    quote,
    // `> [!NOTE]`, by its name.
    callout: []const u8,
    item: Item,
    // What follows the fence: a language, and what some renderers read after it.
    code: []const u8,
    image: Image,
    divider,
    // Markdown without a visual form here, such as a table. It is edited as it is written.
    raw,
};

pub const Tag = std.meta.Tag(Kind);

pub const Item = struct {
    depth: u8 = 0,
    ordered: bool = false,
    // `-`, `*` or `+`, and `.` or `)` after a number.
    marker: u8 = '-',
    // The number of the first item of its list.
    start: u32 = 1,
    checked: ?bool = null,

    pub fn isSameList(a: Item, b: Item) bool {
        return a.ordered == b.ordered and a.marker == b.marker;
    }
};

pub const Image = struct {
    alt: []const u8 = "",
    // What stands in the parentheses: the address, and a title or attributes.
    target: []const u8 = "",
    // Still on its way.
    upload: ?u32 = null,
};

pub const Span = struct {
    kind: enum { text, line_break, image, verbatim, anchor, focus } = .text,
    // The alternative text of an image, and the `<br>` a line break was written as.
    text: []const u8 = "",
    marks: Marks = .{},
    // What stands in the parentheses of the link around it.
    link: []const u8 = "",
    // Of an image.
    target: []const u8 = "",

    // An end of the selection.
    pub fn isEnd(span: Span) bool {
        return span.kind == .anchor or span.kind == .focus;
    }

    pub fn isAlike(a: Span, b: Span) bool {
        return a.marks == b.marks and std.mem.eql(u8, a.link, b.link);
    }
};

pub const Marks = bitpack struct(u4) {
    strong: bool = false,
    em: bool = false,
    strike: bool = false,
    code: bool = false,
};

pub const Mark = std.meta.FieldEnum(Marks);

pub fn has(marks: Marks, mark: Mark) bool {
    return switch (mark) {
        inline else => |tag| @field(marks, @tagName(tag)),
    };
}

pub fn with(marks: Marks, mark: Mark, on: bool) Marks {
    var out = marks;
    switch (mark) {
        inline else => |tag| @field(out, @tagName(tag)) = on,
    }
    return out;
}

pub fn plainOf(arena: Allocator, spans: []const Span) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    for (spans) |span| switch (span.kind) {
        .text, .verbatim, .image => try out.appendSlice(arena, span.text),
        .line_break => try out.append(arena, '\n'),
        .anchor, .focus => {},
    };
    return out.items;
}

// The address in what stands in a link's parentheses.
pub fn addressOf(target: []const u8) []const u8 {
    const text = std.mem.trim(u8, target, " \t\n");
    if (std.mem.startsWith(u8, text, "<")) return text[1 .. std.mem.findScalar(u8, text, '>') orelse text.len];
    return text[0 .. std.mem.findAny(u8, text, " \t\n") orelse text.len];
}

// An address the way it has to be written in the parentheses.
pub fn targetOf(arena: Allocator, address: []const u8) ![]const u8 {
    const trimmed = std.mem.trim(u8, address, " \t\r\n");
    var depth: isize = 0;
    const plain = for (trimmed) |c| {
        if (c <= ' ' or c == '<' or c == '>') break false;
        if (c == '(') depth += 1;
        if (c == ')') depth -= 1;
        if (depth < 0) break false;
    } else depth == 0;
    if (plain) return trimmed;
    var out: std.ArrayList(u8) = .empty;
    try out.append(arena, '<');
    for (trimmed) |c| if (c != '<' and c != '>' and c != '\n' and c != '\r') try out.append(arena, c);
    try out.append(arena, '>');
    return out.items;
}

const std = @import("std");
const Allocator = std.mem.Allocator;

test targetOf {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    for ([_][]const u8{ "/a", "https://e.com/a_(b)", "a b", "a)", "(a" }) |address| {
        try std.testing.expectEqualStrings(address, addressOf(try targetOf(arena.allocator(), address)));
    }
    try std.testing.expectEqualStrings("/a", addressOf("/a \"A title\""));
}
