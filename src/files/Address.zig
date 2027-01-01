/// The page that shows a path, which goes in its `path` parameter.
const Address = @This();

const std = @import("std");
const url = @import("../url.zig");

pathname: []const u8,
search: []const u8 = "",

pub fn to(address: Address, arena: std.mem.Allocator, path: []const u8) ![]const u8 {
    return url.with(arena, address.pathname, address.search, &.{ .{ "path", if (path.len > 0) path else null }, .{ "find", null } });
}
