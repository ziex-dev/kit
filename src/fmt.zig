const std = @import("std");
const Allocator = std.mem.Allocator;

pub fn compact(arena: Allocator, n: i64) []const u8 {
    const value: f64 = @floatFromInt(n);
    return switch (@abs(n)) {
        0...999 => arena.print("{d}", .{n}),
        1_000...999_999 => arena.print("{d:.1}k", .{value / 1e3}),
        else => arena.print("{d:.1}M", .{value / 1e6}),
    } catch "";
}

pub fn ago(arena: Allocator, io: std.Io, timestamp_s: i64) []const u8 {
    return elapsed(arena, std.Io.Timestamp.now(io, .real).toSeconds() - timestamp_s);
}

fn elapsed(arena: Allocator, seconds: i64) []const u8 {
    const minute = std.time.s_per_min;
    const hour = std.time.s_per_hour;
    const day = std.time.s_per_day;
    const month = 30 * day;
    if (seconds < minute) return "just now";
    const amount, const unit = if (seconds < hour)
        .{ @divTrunc(seconds, minute), "m" }
    else if (seconds < day)
        .{ @divTrunc(seconds, hour), "h" }
    else if (seconds < month)
        .{ @divTrunc(seconds, day), "d" }
    else
        .{ @divTrunc(seconds, month), "mo" };
    return arena.print("{d}{s} ago", .{ amount, unit }) catch "";
}

pub fn duration(arena: Allocator, seconds: i64) []const u8 {
    const total = @max(seconds, 0);
    if (total < std.time.s_per_min) return arena.print("{d}s", .{total}) catch "";
    return arena.print("{d}m {d}s", .{ @divTrunc(total, std.time.s_per_min), @mod(total, std.time.s_per_min) }) catch "";
}

pub fn initials(arena: Allocator, name: []const u8) []const u8 {
    var words = std.mem.tokenizeScalar(u8, name, ' ');
    const first = words.next() orelse return "?";
    var last: []const u8 = "";
    while (words.next()) |word| last = word;
    const out = arena.dupe(u8, &.{ first[0], if (last.len > 0) last[0] else 0 }) catch return "?";
    for (out) |*c| c.* = std.ascii.toUpper(c.*);
    return out[0..if (last.len > 0) 2 else 1];
}

pub fn isUnder(path: []const u8, prefix: []const u8) bool {
    if (!std.mem.startsWith(u8, path, prefix)) return false;
    return path.len == prefix.len or path[prefix.len] == '/';
}

test compact {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("999", compact(arena.allocator(), 999));
    try std.testing.expectEqualStrings("1.2k", compact(arena.allocator(), 1234));
}

test elapsed {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("just now", elapsed(arena.allocator(), 5));
    try std.testing.expectEqualStrings("3h ago", elapsed(arena.allocator(), 3 * std.time.s_per_hour));
}

test initials {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("AL", initials(arena.allocator(), "Ada King Lovelace"));
    try std.testing.expectEqualStrings("A", initials(arena.allocator(), "ada"));
    try std.testing.expectEqualStrings("?", initials(arena.allocator(), ""));
}

test isUnder {
    try std.testing.expect(isUnder("/admin/posts/1", "/admin/posts"));
    try std.testing.expect(!isUnder("/admin/postscript", "/admin/posts"));
}
