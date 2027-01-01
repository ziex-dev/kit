const std = @import("std");
const url = @import("url.zig");

pub const Address = @import("files/Address.zig");
pub const File = @import("files/File.zig");
pub const Change = File.Change;
pub const Node = File.Node;

pub const Folders = std.array_hash_map.String(void);

/// The path that is open in a `kit.FileExplorer`, "" for the top.
pub fn opened(arena: std.mem.Allocator, search: []const u8) ![]const u8 {
    return std.mem.trim(u8, try url.value(arena, search, "path"), "/");
}

test {
    _ = File;
}
