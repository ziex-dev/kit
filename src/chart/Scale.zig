/// Where an axis starts and ends, and the round steps between.
const Scale = @This();

const std = @import("std");

low: f64 = 0,
high: f64 = 1,
step: f64 = 1,

pub const Limits = struct { min: ?f64 = null, max: ?f64 = null };

pub fn init(low: f64, high: f64, limits: Limits) Scale {
    const from = limits.min orelse low;
    const to = limits.max orelse high;
    const range = to - from;
    if (!std.math.isFinite(range) or range <= 1e-12 * @max(@abs(from), @abs(to), 1e-200)) return .{};
    const step = roundStep(range / 5);
    return .{
        .low = limits.min orelse (@floor(from / step + slack) * step),
        .high = limits.max orelse (@ceil(to / step - slack) * step),
        .step = step,
    };
}

// How far along the axis a value is, from 0 to 100.
pub fn percent(scale: Scale, value: f64) f64 {
    const share = std.math.clamp((value - scale.low) / (scale.high - scale.low), 0, 1);
    return @round(share * 10_000) / 100;
}

pub fn ticks(scale: Scale) usize {
    return @as(usize, @intFromFloat(@max(0, @floor((scale.high - scale.tick(0)) / scale.step + slack)))) + 1;
}

pub fn tick(scale: Scale, i: usize) f64 {
    return (@ceil(scale.low / scale.step - slack) + @as(f64, @floatFromInt(i))) * scale.step;
}

// 1, 2 or 5 times a power of ten.
fn roundStep(rough: f64) f64 {
    const power = std.math.pow(f64, 10, @floor(@log10(rough)));
    for ([_]f64{ 1, 2, 5 }) |times| if (rough <= times * power * (1 + slack)) return times * power;
    return 10 * power;
}

const slack = 1e-6;

test init {
    try std.testing.expectEqualDeep(Scale{ .low = 0, .high = 100, .step = 20 }, init(0, 83, .{}));
    try std.testing.expectEqualDeep(Scale{ .low = -20, .high = 40, .step = 10 }, init(-12, 38, .{}));
    try std.testing.expectEqualDeep(Scale{}, init(0, 0, .{}));
    try std.testing.expectEqualDeep(Scale{}, init(0, std.math.nan(f64), .{}));
    try std.testing.expectEqualDeep(Scale{}, init(0, 10, .{ .min = 50 }));
}

test ticks {
    try std.testing.expectEqual(6, init(0, 83, .{}).ticks());
    const cut = init(0, 0, .{ .min = 15, .max = 65 });
    try std.testing.expectEqual(20, cut.tick(0));
    try std.testing.expectEqual(5, cut.ticks());
}

test percent {
    const scale = init(-50, 50, .{});
    try std.testing.expectEqual(50, scale.percent(0));
    try std.testing.expectEqual(100, scale.percent(900));
}
