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

/// The same from how many seconds ago it was.
pub fn elapsed(arena: Allocator, seconds: i64) []const u8 {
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

pub fn bytes(arena: Allocator, n: u64) []const u8 {
    if (n < 1000) return arena.print("{d} B", .{n}) catch "";
    const units = [_][]const u8{ "kB", "MB", "GB", "TB" };
    var value = @as(f64, @floatFromInt(n)) / 1000;
    var unit: usize = 0;
    // From 999.95 it would read "1000.0".
    while (value >= 999.95 and unit + 1 < units.len) : (unit += 1) value /= 1000;
    return arena.print("{d:.1} {s}", .{ value, units[unit] }) catch "";
}

pub fn micros(arena: Allocator, count: u64) []const u8 {
    const ms = @as(f64, @floatFromInt(count)) / std.time.us_per_ms;
    return (if (ms < 1) arena.print("{d:.2} ms", .{ms}) else if (ms < 1000) arena.print("{d:.0} ms", .{ms}) else arena.print("{d:.2} s", .{ms / 1000})) catch "";
}

test bytes {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("999 B", bytes(arena.allocator(), 999));
    try std.testing.expectEqualStrings("1.5 kB", bytes(arena.allocator(), 1_500));
    try std.testing.expectEqualStrings("1.0 MB", bytes(arena.allocator(), 999_999));
}

pub fn duration(arena: Allocator, seconds: i64) []const u8 {
    const total = @max(seconds, 0);
    if (total < std.time.s_per_min) return arena.print("{d}s", .{total}) catch "";
    return arena.print("{d}m {d}s", .{ @divTrunc(total, std.time.s_per_min), @mod(total, std.time.s_per_min) }) catch "";
}

pub fn initials(arena: Allocator, name: []const u8) []const u8 {
    var words = std.mem.tokenizeScalar(u8, name, ' ');
    const first = letterOf(words.next() orelse return "?") orelse return "?";
    var last: []const u8 = "";
    while (words.next()) |word| last = letterOf(word) orelse last;
    const out = std.mem.concat(arena, u8, &.{ first, last }) catch return "?";
    for (out) |*c| c.* = std.ascii.toUpper(c.*);
    return out;
}

/// The bytes of its first character, which may be of any script.
fn letterOf(word: []const u8) ?[]const u8 {
    const len = std.unicode.utf8ByteSequenceLength(word[0]) catch return null;
    return if (len <= word.len) word[0..len] else null;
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
    try std.testing.expectEqualStrings("নহ", initials(arena.allocator(), "নুরুল হুদা"));
}

test isUnder {
    try std.testing.expect(isUnder("/admin/posts/1", "/admin/posts"));
    try std.testing.expect(!isUnder("/admin/postscript", "/admin/posts"));
}
