const std = @import("std");
const Point = @import("curve.zig").Point;

const Allocator = std.mem.Allocator;

/// Angles are in turns, clockwise from the top. The box is 100 by 100.
pub fn point(turn: f64, radius: f64) Point {
    const angle = turn * std.math.tau;
    return .{ .x = 50 + radius * @sin(angle), .y = 50 - radius * @cos(angle) };
}

pub fn arc(arena: Allocator, from: f64, to: f64, radius: f64) ![]const u8 {
    const end = closed(from, to);
    const a = point(from, radius);
    const b = point(end, radius);
    return arena.print("M{d:.3} {d:.3}A{d:.3} {d:.3} 0 {d} 1 {d:.3} {d:.3}", .{ a.x, a.y, radius, radius, @intFromBool(end - from > 0.5), b.x, b.y });
}

pub fn slice(arena: Allocator, from: f64, to: f64, outer: f64, inner: f64) ![]const u8 {
    const end = closed(from, to);
    const a = point(end, inner);
    const b = point(from, inner);
    return arena.print("{s}L{d:.3} {d:.3}A{d:.3} {d:.3} 0 {d} 0 {d:.3} {d:.3}Z", .{
        try arc(arena, from, to, outer), a.x, a.y, inner, inner, @intFromBool(end - from > 0.5), b.x, b.y,
    });
}

/// An arc can't end where it starts, so a full turn stops just before.
fn closed(from: f64, to: f64) f64 {
    return @min(to, from + 0.9999);
}

test point {
    try std.testing.expectApproxEqAbs(90, point(0.25, 40).x, 1e-9);
    try std.testing.expectApproxEqAbs(50, point(0.25, 40).y, 1e-9);
}

test arc {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("M50.000 10.000A40.000 40.000 0 0 1 90.000 50.000", try arc(arena.allocator(), 0, 0.25, 40));
    try std.testing.expect(std.mem.find(u8, try arc(arena.allocator(), 0, 1, 40), " 0 1 1 ") != null);
}
