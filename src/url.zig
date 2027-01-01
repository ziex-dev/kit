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
        const text = change[1] orelse continue;
        try w.print("{c}{s}=", .{ separator, change[0] });
        try std.Uri.Component.percentEncode(w, text, isPlain);
        separator = '&';
    }
    return out.written();
}

/// Every value a parameter has in the address, without the empty ones that forms send.
pub fn values(arena: std.mem.Allocator, search: []const u8, name: []const u8) ![]const []const u8 {
    var out: std.ArrayList([]const u8) = .empty;
    var pairs: Pairs = .of(search);
    while (try pairs.next(arena)) |pair| {
        if (pair.value.len > 0 and std.mem.eql(u8, pair.name, name)) try out.append(arena, pair.value);
    }
    return out.items;
}

pub fn value(arena: std.mem.Allocator, search: []const u8, name: []const u8) ![]const u8 {
    const found = try values(arena, search, name);
    return if (found.len > 0) found[0] else "";
}

pub const Pair = struct { name: []const u8, value: []const u8 };

pub const Pairs = struct {
    tokens: std.mem.TokenIterator(u8, .scalar),

    pub fn of(search: []const u8) Pairs {
        return .{ .tokens = std.mem.tokenizeScalar(u8, std.mem.trimStart(u8, search, "?"), '&') };
    }

    pub fn next(pairs: *Pairs, arena: std.mem.Allocator) !?Pair {
        const token = pairs.tokens.next() orelse return null;
        const name, const text = std.mem.cutScalar(u8, token, '=') orelse .{ token, "" };
        return .{ .name = try decode(arena, name), .value = try decode(arena, text) };
    }
};

fn decode(arena: std.mem.Allocator, text: []const u8) ![]const u8 {
    const out = try arena.dupe(u8, text);
    std.mem.replaceScalar(u8, out, '+', ' ');
    return std.Uri.percentDecodeInPlace(out);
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

test values {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const search = "?q=x&status=on&status=a+b&made_to=";
    const found = try values(arena.allocator(), search, "status");
    try std.testing.expectEqual(2, found.len);
    try std.testing.expectEqualStrings("a b", found[1]);
    try std.testing.expectEqual(0, (try values(arena.allocator(), search, "made_to")).len);
    try std.testing.expectEqualStrings("R&D 100%", try value(arena.allocator(), "team=R%26D+100%25", "team"));
}
