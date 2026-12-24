const std = @import("std");

pub const Change = struct { []const u8, ?[]const u8 };

pub fn with(arena: std.mem.Allocator, pathname: []const u8, search: []const u8, changes: []const Change) ![]const u8 {
    var out: std.Io.Writer.Allocating = .init(arena);
    const w = &out.writer;
    try w.writeAll(pathname);
    var separator: u8 = '?';
    var pairs = std.mem.tokenizeScalar(u8, std.mem.trimStart(u8, search, "?"), '&');
    while (pairs.next()) |pair| {
        const key = pair[0 .. std.mem.findScalar(u8, pair, '=') orelse pair.len];
        if (isChanged(changes, key)) continue;
        try w.print("{c}{s}", .{ separator, pair });
        separator = '&';
    }
    for (changes) |change| {
        const value = change[1] orelse continue;
        try w.print("{c}{s}=", .{ separator, change[0] });
        try std.Uri.Component.percentEncode(w, value, isPlain);
        separator = '&';
    }
    return out.written();
}

fn isChanged(changes: []const Change, key: []const u8) bool {
    for (changes) |change| if (std.mem.eql(u8, change[0], key)) return true;
    return false;
}

fn isPlain(c: u8) bool {
    return std.ascii.isAlphanumeric(c) or std.mem.findScalar(u8, "-_.~", c) != null;
}

test with {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const href = try with(arena.allocator(), "/people", "?q=a&sort=name&page=2", &.{ .{ "sort", "-age" }, .{ "page", null }, .{ "team", "R&D" } });
    try std.testing.expectEqualStrings("/people?q=a&sort=-age&team=R%26D", href);
}
