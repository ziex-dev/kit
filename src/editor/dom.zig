// Between a place in the page and one in `html.zig`'s tree, where texts next to each other are one.
pub fn selectionIn(arena: Allocator, root: web.Element) !?html.Selection {
    const selection = web.window().getSelection() orelse return null;
    defer selection.deinit();
    if (selection.rangeCount() == 0) return null;
    const anchor = selection.anchorNode() orelse return null;
    defer anchor.deinit();
    const focus = selection.focusNode() orelse return null;
    defer focus.deinit();
    if (!root.contains(anchor) or !root.contains(focus)) return null;
    return .{
        .anchor = try pointOf(arena, root, anchor, selection.anchorOffset()),
        .focus = try pointOf(arena, root, focus, selection.focusOffset()),
    };
}

pub fn select(root: web.Element, place: html.Selection) void {
    const anchor = placeOf(root, place.anchor);
    defer anchor.node.deinit();
    const focus = placeOf(root, place.focus);
    defer focus.node.deinit();
    const selection = web.window().getSelection() orelse return;
    defer selection.deinit();
    selection.setBaseAndExtent(anchor.node, anchor.offset, focus.node, focus.offset);
}

fn pointOf(arena: Allocator, root: web.Element, node: web.Node, offset: u32) !html.Point {
    var path: std.ArrayList(u32) = .empty;
    var units = offset;
    var at: web.Node = .{ .h = node.h.dup() };
    if (isText(node)) {
        var before = node.previousSibling();
        while (before) |sibling| {
            defer sibling.deinit();
            before = null;
            if (!isText(sibling)) break;
            units += sibling.as(web.Text).length();
            before = sibling.previousSibling();
        }
        if (node.as(web.Text).length() == 0) {
            // An empty text isn't in the tree, so its place is one between its siblings.
            units = countBefore(node, false);
            const parent = at.parentNode() orelse return error.Detached;
            at.deinit();
            at = parent;
        }
    } else {
        // Between children, counted as the tree has them.
        const children = node.childNodes();
        defer children.deinit();
        if (children.item(offset)) |child| {
            defer child.deinit();
            units = countBefore(child, false);
        } else if (node.lastChild()) |last| {
            defer last.deinit();
            const is_empty = isText(last) and last.as(web.Text).length() == 0;
            units = countBefore(last, false) + @intFromBool(!is_empty);
            if (isText(last) and !is_empty) units = countBefore(last, true) + 1;
        } else units = 0;
    }
    defer at.deinit();
    while (!at.isSameNode(root)) {
        try path.append(arena, countBefore(at, isText(at)));
        const parent = at.parentNode() orelse return error.Detached;
        at.deinit();
        at = parent;
    }
    std.mem.reverse(u32, path.items);
    return .{ .path = path.items, .offset = units };
}

// `in_text` when the text before `node` is one with it.
fn countBefore(node: web.Node, in_text: bool) u32 {
    var count: u32 = 0;
    var is_text = in_text;
    var before = node.previousSibling();
    while (before) |sibling| {
        defer sibling.deinit();
        before = sibling.previousSibling();
        if (!isText(sibling)) {
            count += 1;
            is_text = false;
        } else if (sibling.as(web.Text).length() > 0) {
            if (!is_text) count += 1;
            is_text = true;
        }
    }
    return count;
}

const Found = struct { node: web.Node, offset: u32 };

fn placeOf(root: web.Element, point: html.Point) Found {
    var at: web.Node = .{ .h = root.h.dup() };
    for (point.path) |index| {
        const child = childAt(at, index) orelse {
            // Not there any more.
            const children = at.childNodes();
            defer children.deinit();
            return .{ .node = at, .offset = children.length() };
        };
        at.deinit();
        at = child;
    }
    if (!isText(at)) {
        const children = at.childNodes();
        defer children.deinit();
        const next = childAt(at, point.offset) orelse return .{ .node = at, .offset = children.length() };
        defer next.deinit();
        for (0..children.length()) |i| {
            const child = children.item(@intCast(i)) orelse break;
            defer child.deinit();
            if (child.isSameNode(next)) return .{ .node = at, .offset = @intCast(i) };
        }
        return .{ .node = at, .offset = 0 };
    }
    var offset = point.offset;
    while (offset > at.as(web.Text).length()) {
        const next = at.nextSibling() orelse break;
        if (!isText(next)) {
            next.deinit();
            break;
        }
        offset -= at.as(web.Text).length();
        at.deinit();
        at = next;
    }
    return .{ .node = at, .offset = @min(offset, at.as(web.Text).length()) };
}

fn childAt(parent: web.Node, index: u32) ?web.Node {
    var count: u32 = 0;
    var is_text = false;
    var next = parent.firstChild();
    while (next) |child| {
        const is_empty = isText(child) and child.as(web.Text).length() == 0;
        const is_same = is_empty or (isText(child) and is_text);
        if (!is_same) {
            if (count == index) return child;
            count += 1;
            is_text = isText(child);
        }
        next = child.nextSibling();
        child.deinit();
    }
    return null;
}

fn isText(node: web.Node) bool {
    return node.nodeType() == 3;
}

// The element around the caret that matches, inside the text.
pub fn around(root: web.Element, comptime selector: []const u8) ?web.Element {
    const selection = web.window().getSelection() orelse return null;
    defer selection.deinit();
    const node = selection.focusNode() orelse return null;
    defer node.deinit();
    if (!root.contains(node) or node.isSameNode(root)) return null;
    const from = if (isText(node)) node.parentElement() orelse return null else web.Element{ .h = node.h.dup() };
    defer from.deinit();
    const found = from.closest(selector) orelse return null;
    if (root.contains(found) and !found.isSameNode(root)) return found;
    found.deinit();
    return null;
}

pub const Box = struct { x: f64, y: f64, width: f64, height: f64 };

pub fn boxOf(thing: anytype) Box {
    const rect = thing.getBoundingClientRect();
    defer rect.deinit();
    return .{ .x = rect.x(), .y = rect.y(), .width = rect.width(), .height = rect.height() };
}

pub fn selectedBox() ?Box {
    const selection = web.window().getSelection() orelse return null;
    defer selection.deinit();
    if (selection.rangeCount() == 0) return null;
    const range = selection.getRangeAt(0);
    defer range.deinit();
    const box = boxOf(range);
    return if (box.height > 0) box else null;
}

const std = @import("std");
const zx = @import("zx");
const html = @import("html.zig");
const web = zx.client.web;
const Allocator = std.mem.Allocator;
