/// The code of one block as one text, and where each part of it is on the page.
const Text = @This();

const std = @import("std");

source: std.ArrayList(u8) = .empty,
parts: std.ArrayList(Part) = .empty,
/// In UTF-16 units, as the page counts.
len: u32 = 0,

pub const Part = struct { node: u32, start: u32, end: u32, paints: bool };
pub const Token = extern struct { start: u32, end: u32, kind: u32 };
/// `start` and `end` are in the node.
pub const Piece = struct { node: u32, start: u32, end: u32, kind: u32 };

pub fn append(text: *Text, gpa: std.mem.Allocator, node: u32, code: []const u8, paints: bool) !void {
    const units: u32 = @intCast(std.unicode.calcUtf16LeLen(code) catch return error.InvalidUtf8);
    try text.source.appendSlice(gpa, code);
    try text.parts.append(gpa, .{ .node = node, .start = text.len, .end = text.len + units, .paints = paints });
    text.len += units;
}

pub fn endLine(text: *Text, gpa: std.mem.Allocator) !void {
    try text.source.append(gpa, '\n');
    text.len += 1;
}

/// Tokens are in order. One over several lines becomes a piece in each.
pub fn split(text: Text, gpa: std.mem.Allocator, tokens: []const Token, out: *std.ArrayList(Piece)) !void {
    var first: usize = 0;
    for (tokens) |token| {
        while (first < text.parts.items.len and text.parts.items[first].end <= token.start) first += 1;
        for (text.parts.items[first..]) |part| {
            if (part.start >= token.end) break;
            const start = @max(part.start, token.start);
            const end = @min(part.end, token.end);
            if (part.paints and start < end) try out.append(gpa, .{ .node = part.node, .start = start - part.start, .end = end - part.start, .kind = token.kind });
        }
    }
}

test split {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const gpa = arena.allocator();
    var text: Text = .{};
    try text.append(gpa, 0, "/* é😀", true);
    try text.endLine(gpa);
    try text.append(gpa, 1, "gone */", false);
    try text.endLine(gpa);
    try text.append(gpa, 2, "", true);
    try text.append(gpa, 3, "b */ x", true);
    try std.testing.expectEqualStrings("/* é😀\ngone */\nb */ x", text.source.items);
    try std.testing.expectEqual(21, text.len);

    var pieces: std.ArrayList(Piece) = .empty;
    try text.split(gpa, &.{ .{ .start = 0, .end = 19, .kind = 1 }, .{ .start = 20, .end = 99, .kind = 2 } }, &pieces);
    try std.testing.expectEqualSlices(Piece, &.{
        .{ .node = 0, .start = 0, .end = 6, .kind = 1 },
        .{ .node = 3, .start = 0, .end = 4, .kind = 1 },
        .{ .node = 3, .start = 5, .end = 6, .kind = 2 },
    }, pieces.items);
}
