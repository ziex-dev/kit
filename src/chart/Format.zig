const Format = @This();

const std = @import("std");

before: []const u8 = "",
unit: []const u8 = "",

pub fn text(format: Format, arena: std.mem.Allocator, value: f64) []const u8 {
    if (!std.math.isFinite(value)) return "–";
    const size = @abs(value);
    const divisor: f64, const suffix = if (size >= 1e9) .{ 1e9, "B" } else if (size >= 1e6) .{ 1e6, "M" } else if (size >= 1e4) .{ 1e3, "k" } else .{ 1, "" };
    const rounded = @round(size / divisor * 100) / 100;
    const sign = if (value < 0 and rounded > 0) "-" else "";
    return arena.print("{s}{s}{d}{s}{s}", .{ sign, format.before, rounded, suffix, format.unit }) catch "";
}

pub fn share(arena: std.mem.Allocator, part: f64, whole: f64) []const u8 {
    if (!(whole > 0)) return "0%";
    return arena.print("{d}%", .{@round(part / whole * 1000) / 10}) catch "";
}

pub fn positive(value: f64) f64 {
    return if (value > 0 and std.math.isFinite(value)) value else 0;
}

pub fn percentOf(value: f64, whole: f64) f64 {
    return if (whole > 0) @round(positive(value) / whole * 10_000) / 100 else 0;
}

test text {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("9999", text(.{}, a, 9999));
    try std.testing.expectEqualStrings("12.5k", text(.{}, a, 12_500));
    try std.testing.expectEqualStrings("0.2%", text(.{ .unit = "%" }, a, 0.1 + 0.1));
    try std.testing.expectEqualStrings("-$3.2M", text(.{ .before = "$" }, a, -3_200_000));
    try std.testing.expectEqualStrings("–", text(.{}, a, std.math.nan(f64)));
}
