const std = @import("std");
const Allocator = std.mem.Allocator;
const Writer = std.Io.Writer;

pub const Curve = enum { linear, smooth, step };
pub const Point = struct { x: f64, y: f64 };

// SVG path data. A point that isn't finite leaves a gap.
pub fn line(arena: Allocator, points: []const Point, curve: Curve) ![]const u8 {
    var out: Writer.Allocating = .init(arena);
    var rest = points;
    while (nextRun(&rest)) |run| {
        try out.writer.print("M{d:.2} {d:.2}", .{ run[0].x, run[0].y });
        try follow(&out.writer, run, curve);
    }
    return out.toOwnedSlice();
}

// The space between two edges with the same x values.
pub fn area(arena: Allocator, upper: []const Point, lower: []const Point, curve: Curve) ![]const u8 {
    var out: Writer.Allocating = .init(arena);
    const w = &out.writer;
    var rest = upper;
    while (nextRun(&rest)) |run| {
        const start = upper.len - rest.len - run.len;
        const back = try arena.dupe(Point, lower[start..][0..run.len]);
        std.mem.reverse(Point, back);
        try w.print("M{d:.2} {d:.2}", .{ run[0].x, run[0].y });
        try follow(w, run, curve);
        try w.print("L{d:.2} {d:.2}", .{ back[0].x, back[0].y });
        try follow(w, back, curve);
        try w.writeByte('Z');
    }
    return out.toOwnedSlice();
}

fn nextRun(rest: *[]const Point) ?[]const Point {
    var start: usize = 0;
    while (start < rest.len and !std.math.isFinite(rest.*[start].y)) start += 1;
    if (start == rest.len) return null;
    var end = start;
    while (end < rest.len and std.math.isFinite(rest.*[end].y)) end += 1;
    defer rest.* = rest.*[end..];
    return rest.*[start..end];
}

fn follow(w: *Writer, points: []const Point, curve: Curve) !void {
    for (points[1..], points[0 .. points.len - 1], 1..) |to, from, i| switch (curve) {
        .linear => try w.print("L{d:.2} {d:.2}", .{ to.x, to.y }),
        .step => try w.print("H{d:.2}V{d:.2}H{d:.2}", .{ (from.x + to.x) / 2, to.y, to.x }),
        .smooth => {
            const third = (to.x - from.x) / 3;
            try w.print("C{d:.2} {d:.2} {d:.2} {d:.2} {d:.2} {d:.2}", .{
                from.x + third, from.y + third * tangent(points, i - 1),
                to.x - third,   to.y - third * tangent(points, i),
                to.x,           to.y,
            });
        },
    };
}

// Monotone cubic (Fritsch-Carlson): the curve never goes past its points.
fn tangent(points: []const Point, i: usize) f64 {
    if (points.len < 3) return slope(points[0], points[points.len - 1]);
    if (i == 0) return edge(points[0], points[1], tangent(points, 1));
    if (i == points.len - 1) return edge(points[i - 1], points[i], tangent(points, i - 1));
    const before = slope(points[i - 1], points[i]);
    const after = slope(points[i], points[i + 1]);
    if (before * after <= 0) return 0;
    const h0 = points[i].x - points[i - 1].x;
    const h1 = points[i + 1].x - points[i].x;
    const mean = (before * h1 + after * h0) / (h0 + h1);
    return std.math.sign(before) * @min(2 * @abs(before), 2 * @abs(after), @abs(mean));
}

fn edge(from: Point, to: Point, inner: f64) f64 {
    return (3 * slope(from, to) - inner) / 2;
}

fn slope(from: Point, to: Point) f64 {
    return if (to.x == from.x) 0 else (to.y - from.y) / (to.x - from.x);
}

test line {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const gap = std.math.nan(f64);
    const points: []const Point = &.{ .{ .x = 0, .y = 1 }, .{ .x = 10, .y = 2 }, .{ .x = 20, .y = gap }, .{ .x = 30, .y = 4 } };
    try std.testing.expectEqualStrings("M0.00 1.00L10.00 2.00M30.00 4.00", try line(a, points, .linear));
    try std.testing.expectEqualStrings("M0.00 1.00H5.00V2.00H10.00M30.00 4.00", try line(a, points, .step));
    try std.testing.expectEqualStrings("", try line(a, &.{}, .smooth));
}

test area {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const upper: []const Point = &.{ .{ .x = 0, .y = std.math.nan(f64) }, .{ .x = 10, .y = 2 }, .{ .x = 20, .y = 3 } };
    const lower: []const Point = &.{ .{ .x = 0, .y = 9 }, .{ .x = 10, .y = 8 }, .{ .x = 20, .y = 7 } };
    try std.testing.expectEqualStrings("M10.00 2.00L20.00 3.00L20.00 7.00L10.00 8.00Z", try area(arena.allocator(), upper, lower, .linear));
}

test tangent {
    const flat: []const Point = &.{ .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 5 }, .{ .x = 2, .y = 5 }, .{ .x = 3, .y = 0 } };
    try std.testing.expectEqual(0, tangent(flat, 1));
    try std.testing.expectEqual(0, tangent(flat, 2));
}
