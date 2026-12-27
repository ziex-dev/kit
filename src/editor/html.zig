// The part of HTML the browser's `innerHTML` writes, as a tree. Text is compared and moved here rather than in the page.
pub const Node = struct {
    // Lowercase. Empty for text.
    tag: []const u8 = "",
    text: []const u8 = "",
    attrs: std.ArrayList(Attr) = .empty,
    children: std.ArrayList(*Node) = .empty,

    pub const Attr = struct { name: []const u8, value: []const u8 };

    pub fn is(node: *const Node, tag: []const u8) bool {
        return std.mem.eql(u8, node.tag, tag);
    }

    pub fn isAny(node: *const Node, comptime tags: []const []const u8) bool {
        inline for (tags) |tag| if (node.is(tag)) return true;
        return false;
    }

    pub fn attr(node: *const Node, name: []const u8) ?[]const u8 {
        for (node.attrs.items) |one| if (std.mem.eql(u8, one.name, name)) return one.value;
        return null;
    }

    pub fn number(node: *const Node, name: []const u8) ?u32 {
        return std.fmt.parseInt(u32, node.attr(name) orelse return null, 10) catch null;
    }

    pub fn set(node: *Node, arena: Allocator, name: []const u8, value: []const u8) !void {
        try node.attrs.append(arena, .{ .name = name, .value = value });
    }

    fn isMarker(node: *const Node) bool {
        return node.is(anchor) or node.is(focus);
    }
};

// Stand for the ends of the selection inside a tree.
pub const anchor = "#anchor";
pub const focus = "#focus";

pub fn element(arena: Allocator, tag: []const u8) !*Node {
    const node = try arena.create(Node);
    node.* = .{ .tag = tag };
    return node;
}

pub fn textNode(arena: Allocator, text: []const u8) !*Node {
    const node = try arena.create(Node);
    node.* = .{ .text = text };
    return node;
}

const void_tags = [_][]const u8{ "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr" };
const text_tags = [_][]const u8{ "script", "style" };

// The root of the tree, a node without a tag of its own.
pub fn parse(arena: Allocator, source: []const u8) Allocator.Error!*Node {
    const root = try element(arena, "#root");
    var open: std.ArrayList(*Node) = .empty;
    try open.append(arena, root);
    var i: usize = 0;
    while (i < source.len) {
        const parent = open.items[open.items.len - 1];
        if (source[i] != '<') {
            const end = std.mem.findScalarPos(u8, source, i, '<') orelse source.len;
            try parent.children.append(arena, try textNode(arena, try unescape(arena, source[i..end])));
            i = end;
        } else if (std.mem.startsWith(u8, source[i..], "<!--")) {
            try parent.children.append(arena, try element(arena, "#comment"));
            i = if (std.mem.findPos(u8, source, i + 4, "-->")) |end| end + 3 else source.len;
        } else if (std.mem.startsWith(u8, source[i..], "</")) {
            const end = std.mem.findScalarPos(u8, source, i, '>') orelse source.len;
            const tag = source[@min(i + 2, end)..end];
            var n = open.items.len;
            while (n > 1) : (n -= 1) if (std.ascii.eqlIgnoreCase(open.items[n - 1].tag, tag)) {
                open.shrinkRetainingCapacity(n - 1);
                break;
            };
            i = @min(end + 1, source.len);
        } else {
            const node, i = try startTag(arena, source, i);
            try parent.children.append(arena, node);
            if (node.isAny(&void_tags)) continue;
            if (node.isAny(&text_tags)) {
                i = std.mem.findPos(u8, source, i, "</") orelse source.len;
            }
            try open.append(arena, node);
        }
    }
    return root;
}

fn startTag(arena: Allocator, source: []const u8, start: usize) !struct { *Node, usize } {
    var i = start + 1;
    while (i < source.len and !isSpace(source[i]) and source[i] != '>' and source[i] != '/') i += 1;
    const node = try element(arena, try std.ascii.allocLowerString(arena, source[start + 1 .. i]));
    while (i < source.len and source[i] != '>') {
        if (isSpace(source[i]) or source[i] == '/') {
            i += 1;
            continue;
        }
        const name_start = i;
        while (i < source.len and !isSpace(source[i]) and source[i] != '=' and source[i] != '>') i += 1;
        const name = source[name_start..i];
        var value: []const u8 = "";
        if (i < source.len and source[i] == '=') {
            i += 1;
            if (i < source.len and (source[i] == '"' or source[i] == '\'')) {
                const end = std.mem.findScalarPos(u8, source, i + 1, source[i]) orelse source.len;
                value = source[@min(i + 1, end)..end];
                i = @min(end + 1, source.len);
            } else {
                const value_start = i;
                while (i < source.len and !isSpace(source[i]) and source[i] != '>') i += 1;
                value = source[value_start..i];
            }
        }
        try node.set(arena, try std.ascii.allocLowerString(arena, name), try unescape(arena, value));
        if (i == name_start) i += 1;
    }
    return .{ node, @min(i + 1, source.len) };
}

pub fn writeAll(w: *Writer, nodes: []const *Node) Writer.Error!void {
    for (nodes) |node| try write(w, node);
}

pub fn write(w: *Writer, node: *const Node) Writer.Error!void {
    if (node.tag.len == 0) return escape(w, node.text);
    if (node.tag[0] == '#') return if (node.is("#comment")) w.writeAll("<!---->");
    try w.print("<{s}", .{node.tag});
    for (node.attrs.items) |one| {
        try w.print(" {s}=\"", .{one.name});
        try escape(w, one.value);
        try w.writeByte('"');
    }
    try w.writeByte('>');
    if (node.isAny(&void_tags)) return;
    try writeAll(w, node.children.items);
    try w.print("</{s}>", .{node.tag});
}

pub fn escape(w: *Writer, text: []const u8) Writer.Error!void {
    var from: usize = 0;
    for (text, 0..) |c, i| {
        const entity = switch (c) {
            '&' => "&amp;",
            '<' => "&lt;",
            '>' => "&gt;",
            '"' => "&quot;",
            else => continue,
        };
        try w.writeAll(text[from..i]);
        try w.writeAll(entity);
        from = i + 1;
    }
    try w.writeAll(text[from..]);
}

fn unescape(arena: Allocator, text: []const u8) ![]const u8 {
    if (std.mem.findScalar(u8, text, '&') == null) return text;
    var out: std.ArrayList(u8) = .empty;
    var i: usize = 0;
    while (i < text.len) {
        if (text[i] == '&') if (std.mem.findScalarPos(u8, text, i, ';')) |end| if (entityOf(text[i + 1 .. end])) |code| {
            var bytes: [4]u8 = undefined;
            const len = std.unicode.utf8Encode(code, &bytes) catch 0;
            try out.appendSlice(arena, bytes[0..len]);
            i = end + 1;
            continue;
        };
        try out.append(arena, text[i]);
        i += 1;
    }
    return out.items;
}

fn entityOf(name: []const u8) ?u21 {
    const names = [_]struct { []const u8, u21 }{ .{ "amp", '&' }, .{ "lt", '<' }, .{ "gt", '>' }, .{ "quot", '"' }, .{ "apos", '\'' }, .{ "nbsp", 0xa0 } };
    for (names) |one| if (std.mem.eql(u8, one[0], name)) return one[1];
    if (name.len < 2 or name[0] != '#') return null;
    if (name[1] == 'x' or name[1] == 'X') return std.fmt.parseInt(u21, name[2..], 16) catch null;
    return std.fmt.parseInt(u21, name[1..], 10) catch null;
}

fn isSpace(c: u8) bool {
    return std.ascii.isWhitespace(c);
}

// A place in the page: child indexes from the root, where text nodes side by side count as one,
// then UTF-16 units into a text, or an index into an element's children.
pub const Point = struct {
    path: []const u32,
    offset: u32,

    pub fn order(a: Point, b: Point) std.math.Order {
        const shared = @min(a.path.len, b.path.len);
        for (a.path[0..shared], b.path[0..shared]) |x, y| if (x != y) return std.math.order(x, y);
        if (a.path.len == b.path.len) return std.math.order(a.offset, b.offset);
        // One of them is an element around the other.
        if (a.path.len < b.path.len) return if (a.offset <= b.path[shared]) .lt else .gt;
        return if (b.offset <= a.path[shared]) .gt else .lt;
    }

    pub fn dupe(point: Point, gpa: Allocator) !Point {
        return .{ .path = try gpa.dupe(u32, point.path), .offset = point.offset };
    }
};

pub const Selection = struct {
    anchor: Point,
    focus: Point,

    pub fn isCollapsed(s: Selection) bool {
        return s.anchor.order(s.focus) == .eq;
    }

    pub fn dupe(s: Selection, gpa: Allocator) !Selection {
        return .{ .anchor = try s.anchor.dupe(gpa), .focus = try s.focus.dupe(gpa) };
    }

    pub fn free(s: Selection, gpa: Allocator) void {
        gpa.free(s.anchor.path);
        gpa.free(s.focus.path);
    }
};

// Puts markers where the selection is. A caret gets only a focus.
pub fn mark(arena: Allocator, root: *Node, selection: Selection) !void {
    if (selection.isCollapsed()) return insertMarker(arena, root, selection.focus, focus);
    // The later one first, so it doesn't move the other.
    if (selection.anchor.order(selection.focus) == .lt) {
        try insertMarker(arena, root, selection.focus, focus);
        try insertMarker(arena, root, selection.anchor, anchor);
    } else {
        try insertMarker(arena, root, selection.anchor, anchor);
        try insertMarker(arena, root, selection.focus, focus);
    }
}

fn insertMarker(arena: Allocator, root: *Node, point: Point, tag: []const u8) !void {
    var parent = root;
    var node = root;
    var at: usize = 0;
    for (point.path) |index| {
        if (index >= node.children.items.len) break;
        parent = node;
        at = index;
        node = node.children.items[index];
    }
    const marker = try element(arena, tag);
    if (node.tag.len > 0) return node.children.insert(arena, @min(point.offset, node.children.items.len), marker);
    const cut = byteOffset(node.text, point.offset);
    const rest = node.text[cut..];
    node.text = node.text[0..cut];
    try parent.children.insert(arena, at + 1, marker);
    if (rest.len > 0) try parent.children.insert(arena, at + 2, try textNode(arena, rest));
}

// Where the markers are. They stay out of what `write` prints.
pub fn selectionOf(arena: Allocator, root: *Node) !?Selection {
    const to = try find(arena, root, focus) orelse return null;
    return .{ .anchor = try find(arena, root, anchor) orelse to, .focus = to };
}

fn find(arena: Allocator, node: *const Node, tag: []const u8) Allocator.Error!?Point {
    var index: u32 = 0;
    var units: u32 = 0;
    var in_text = false;
    for (node.children.items, 0..) |child, i| {
        if (child.is(tag)) {
            if (in_text) return .{ .path = try arena.dupe(u32, &.{index - 1}), .offset = units };
            const before_text = for (node.children.items[i..]) |next| {
                if (!next.isMarker()) break next.tag.len == 0 and next.text.len > 0;
            } else false;
            if (before_text) return .{ .path = try arena.dupe(u32, &.{index}), .offset = 0 };
            return .{ .path = &.{}, .offset = index };
        }
        if (child.isMarker()) continue;
        if (child.tag.len == 0) {
            if (child.text.len == 0) continue;
            if (!in_text) index += 1;
            units = if (in_text) units + unitsOf(child.text) else unitsOf(child.text);
            in_text = true;
            continue;
        }
        if (try find(arena, child, tag)) |inner| {
            return .{ .path = try std.mem.concat(arena, u32, &.{ &.{index}, inner.path }), .offset = inner.offset };
        }
        index += 1;
        in_text = false;
    }
    return null;
}

fn byteOffset(text: []const u8, units: u32) usize {
    var n: u32 = 0;
    var i: usize = 0;
    while (i < text.len and n < units) {
        const len = std.unicode.utf8ByteSequenceLength(text[i]) catch 1;
        n += if (len == 4) 2 else 1;
        i += len;
    }
    return @min(i, text.len);
}

fn unitsOf(text: []const u8) u32 {
    var n: u32 = 0;
    var i: usize = 0;
    while (i < text.len) {
        const len = std.unicode.utf8ByteSequenceLength(text[i]) catch 1;
        n += if (len == 4) 2 else 1;
        i += len;
    }
    return n;
}

const std = @import("std");
const Allocator = std.mem.Allocator;
const Writer = std.Io.Writer;

fn expectWritten(arena: Allocator, expected: []const u8, node: *const Node) !void {
    var out: Writer.Allocating = .init(arena);
    try writeAll(&out.writer, node.children.items);
    try std.testing.expectEqualStrings(expected, out.written());
}

test parse {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = "<p data-i=\"1\">a &amp; b<br><strong>c</strong></p><!----><ul><li>d</li></ul>";
    const root = try parse(a, source);
    try std.testing.expectEqualStrings("a & b", root.children.items[0].children.items[0].text);
    try expectWritten(a, source, root);
    // Broken markup ends somewhere, without an error.
    for ([_][]const u8{ "<", "</", "<p", "<p a", "<p a=", "<p a=\"", "<p =>", "<!--", "&", "&#xffffffff;", "</p>", "<script>a<b" }) |broken| _ = try parse(a, broken);
}

test mark {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = "<p>h\u{1F600}llo <b>you</b></p><p><br></p>";
    const places = [_]Selection{
        .{ .anchor = .{ .path = &.{ 0, 0 }, .offset = 3 }, .focus = .{ .path = &.{ 0, 1, 0 }, .offset = 1 } },
        .{ .anchor = .{ .path = &.{ 0, 1, 0 }, .offset = 1 }, .focus = .{ .path = &.{ 0, 0 }, .offset = 3 } },
        .{ .anchor = .{ .path = &.{ 0, 0 }, .offset = 1 }, .focus = .{ .path = &.{ 0, 0 }, .offset = 4 } },
        .{ .anchor = .{ .path = &.{ 0, 0 }, .offset = 4 }, .focus = .{ .path = &.{ 0, 0 }, .offset = 4 } },
        .{ .anchor = .{ .path = &.{1}, .offset = 0 }, .focus = .{ .path = &.{1}, .offset = 0 } },
    };
    for (places) |place| {
        const root = try parse(a, source);
        try mark(a, root, place);
        try expectWritten(a, source, root);
        try std.testing.expectEqualDeep(place, (try selectionOf(a, root)).?);
    }
    // A place that isn't there any more.
    const root = try parse(a, source);
    try mark(a, root, .{ .anchor = .{ .path = &.{ 9, 9 }, .offset = 9 }, .focus = .{ .path = &.{ 0, 0 }, .offset = 99 } });
    try std.testing.expect(try selectionOf(a, root) != null);
}
