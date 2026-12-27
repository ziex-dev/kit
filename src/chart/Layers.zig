/// The series of a chart with their stacking worked out.
const Layers = @This();

const std = @import("std");
const Format = @import("Format.zig");
const Scale = @import("Scale.zig");

series: []const Series,
kind: Kind,
stack: Stack = .none,
count: usize,

pub const Kind = enum { bar, line, area };
pub const Stack = enum { none, sum, percent };

pub const Series = struct {
    name: []const u8,
    // NaN, or a list that ends early, leaves a gap.
    values: []const f64,
    // Where each bar or area starts, to draw a range. Not used when stacked.
    from: []const f64 = &.{},
    // Mixes lines, bars and areas in one chart.
    kind: ?Kind = null,
    // Any CSS color, in place of the palette's.
    color: []const u8 = "",
};

pub const Span = struct { from: f64, to: f64 };

pub fn kindOf(layers: Layers, i: usize) Kind {
    return layers.series[i].kind orelse layers.kind;
}

pub fn has(layers: Layers, kind: Kind) bool {
    for (0..layers.series.len) |i| if (layers.kindOf(i) == kind) return true;
    return false;
}

pub fn isStacked(layers: Layers, i: usize) bool {
    return layers.stack != .none and layers.kindOf(i) != .line;
}

pub fn value(layers: Layers, i: usize, at: usize) f64 {
    return valueOr(layers.series[i].values, at, std.math.nan(f64));
}

pub fn span(layers: Layers, i: usize, at: usize) Span {
    const own = layers.value(i, at);
    if (!layers.isStacked(i)) return .{ .from = valueOr(layers.series[i].from, at, 0), .to = own };
    var from: f64 = 0;
    for (0..i) |below| if (layers.isStacked(below)) {
        const other = layers.value(below, at);
        if (std.math.isFinite(other) and (other < 0) == (own < 0)) from += other;
    };
    const ratio = if (layers.stack == .percent) layers.toPercent(at) else 1;
    return .{ .from = from * ratio, .to = (from + own) * ratio };
}

// The last of its stack, or alone.
pub fn isEnd(layers: Layers, i: usize, at: usize) bool {
    if (!layers.isStacked(i)) return true;
    const own = layers.value(i, at);
    for (i + 1..layers.series.len) |above| if (layers.isStacked(above) and layers.kindOf(above) == layers.kindOf(i)) {
        const other = layers.value(above, at);
        if (std.math.isFinite(other) and other != 0 and (other < 0) == (own < 0)) return false;
    };
    return true;
}

pub fn total(layers: Layers, at: usize) f64 {
    var out: f64 = 0;
    for (0..layers.series.len) |i| if (layers.isStacked(i)) {
        const own = layers.value(i, at);
        if (std.math.isFinite(own)) out += own;
    };
    return out;
}

fn toPercent(layers: Layers, at: usize) f64 {
    var sum: f64 = 0;
    for (0..layers.series.len) |i| if (layers.isStacked(i)) {
        const own = layers.value(i, at);
        if (std.math.isFinite(own)) sum += @abs(own);
    };
    return if (sum > 0) 100 / sum else 0;
}

// Includes zero, so lengths can be compared.
pub fn scale(layers: Layers, limits: Scale.Limits) Scale {
    var low: f64 = 0;
    var high: f64 = 0;
    for (0..layers.series.len) |i| for (0..layers.count) |at| {
        const one = layers.span(i, at);
        for ([_]f64{ one.from, one.to }) |edge| if (std.math.isFinite(edge)) {
            low = @min(low, edge);
            high = @max(high, edge);
        };
    };
    return .init(low, high, limits);
}

// What a screen reader says for one label.
pub fn summary(layers: Layers, arena: std.mem.Allocator, label: []const u8, at: usize, format: Format) ![]const u8 {
    var out: std.Io.Writer.Allocating = .init(arena);
    try out.writer.print("{s}:", .{label});
    for (layers.series, 0..) |series, i| try out.writer.print("{s} {s} {s}", .{ if (i > 0) "," else "", series.name, format.text(arena, layers.value(i, at)) });
    return out.toOwnedSlice();
}

fn valueOr(values: []const f64, at: usize, missing: f64) f64 {
    return if (at < values.len) values[at] else missing;
}

const example: []const Series = &.{
    .{ .name = "a", .values = &.{ 1, 3 } },
    .{ .name = "b", .values = &.{ 3, -2 } },
    .{ .name = "goal", .values = &.{ 10, 10 }, .kind = .line },
};

test span {
    const sum: Layers = .{ .series = example, .kind = .bar, .stack = .sum, .count = 2 };
    try std.testing.expectEqualDeep(Span{ .from = 1, .to = 4 }, sum.span(1, 0));
    try std.testing.expectEqualDeep(Span{ .from = 0, .to = -2 }, sum.span(1, 1));
    try std.testing.expectEqualDeep(Span{ .from = 0, .to = 10 }, sum.span(2, 0));
    try std.testing.expectEqual(4, sum.total(0));

    const percent: Layers = .{ .series = example, .kind = .bar, .stack = .percent, .count = 2 };
    try std.testing.expectEqualDeep(Span{ .from = 25, .to = 100 }, percent.span(1, 0));
}

test isEnd {
    const layers: Layers = .{ .series = example, .kind = .bar, .stack = .sum, .count = 2 };
    try std.testing.expect(!layers.isEnd(0, 0));
    try std.testing.expect(layers.isEnd(0, 1));
    try std.testing.expect(layers.isEnd(1, 0));
}

test scale {
    const layers: Layers = .{ .series = example, .kind = .bar, .count = 3 };
    const axis = layers.scale(.{});
    try std.testing.expect(axis.low <= -2 and axis.high >= 10);
    try std.testing.expect(std.math.isNan(layers.value(0, 2)));
}
