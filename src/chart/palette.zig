const std = @import("std");
const zx = @import("zx");
const css = @import("../css.zig");

/// More series than colors share the last one, a gray.
pub const slots = 8;

pub fn slot(i: usize) []const u8 {
    return classes[@min(i, slots)];
}

const classes: [slots + 1][]const u8 = classes: {
    var out: [slots + 1][]const u8 = undefined;
    for (&out, 0..) |*name, i| name.* = std.fmt.comptimePrint("is-series-{d}", .{i});
    break :classes out;
};

pub fn paint(allocator: zx.Allocator, color: []const u8) ?[]const u8 {
    if (color.len == 0) return null;
    return allocator.print("--" ++ css.prefix ++ "series:{s}", .{color}) catch null;
}
