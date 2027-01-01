const std = @import("std");

const Allocator = std.mem.Allocator;

pub const width = 100;
pub const height = 40;

pub fn line(arena: Allocator, values: []const i64) []const u8 {
    if (values.len < 2) return "";
    return writeLine(arena, values) catch "";
}

fn writeLine(arena: Allocator, values: []const i64) ![]const u8 {
    const top = largest(values);
    const step = width / @as(f64, @floatFromInt(values.len - 1));
    var points: std.Io.Writer.Allocating = .init(arena);
    for (values, 0..) |value, i| {
        const x = step * @as(f64, @floatFromInt(i));
        try points.writer.print("{d:.2},{d:.2} ", .{ x, height - 2 - 26 * ratio(value, top) });
    }
    return arena.print(
        \\<polygon class="area" points="0,40 {s}100,40"/><polyline class="line" points="{s}"/>
    , .{ points.written(), points.written() });
}

pub fn bars(arena: Allocator, values: []const i64, errors: []const i64) []const u8 {
    return writeBars(arena, values, errors) catch "";
}

fn writeBars(arena: Allocator, values: []const i64, errors: []const i64) ![]const u8 {
    if (values.len == 0) return "";
    const top = largest(values);
    const slot = width / @as(f64, @floatFromInt(values.len));
    var out: std.Io.Writer.Allocating = .init(arena);
    for (values, 0..) |value, i| {
        const x = slot * (@as(f64, @floatFromInt(i)) + 0.18);
        try writeBar(&out.writer, "bar", x, slot * 0.64, ratio(value, top));
        if (i < errors.len) try writeBar(&out.writer, "bar is-err", x, slot * 0.64, ratio(errors[i], top));
    }
    return out.written();
}

fn writeBar(w: *std.Io.Writer, class: []const u8, x: f64, bar_width: f64, share: f64) !void {
    if (share <= 0) return;
    const bar_height = 36 * share;
    try w.print(
        \\<rect class="{s}" x="{d:.2}" y="{d:.2}" width="{d:.2}" height="{d:.2}" rx="0.6"/>
    , .{ class, x, height - bar_height, bar_width, bar_height });
}

fn largest(values: []const i64) i64 {
    return @max(1, std.mem.max(i64, values));
}

fn ratio(value: i64, top: i64) f64 {
    return @as(f64, @floatFromInt(value)) / @as(f64, @floatFromInt(top));
}

test bars {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const svg = bars(arena.allocator(), &.{ 0, 4 }, &.{ 0, 1 });
    try std.testing.expectEqual(2, std.mem.count(u8, svg, "<rect"));
}
