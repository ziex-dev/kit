/// One page of a longer list, chosen by a query parameter.
const Pager = @This();

const std = @import("std");
const url = @import("url.zig");

total: usize,
page: usize,
per_page: usize,
param: []const u8 = "page",
pathname: []const u8 = "",
search: []const u8 = "",

pub const Options = struct {
    param: []const u8 = "page",
    per_page: usize = 20,
};

pub fn init(request: anytype, total: usize, options: Options) Pager {
    const asked = std.fmt.parseInt(usize, request.query.get(options.param) orelse "", 10) catch 1;
    return .{
        .total = total,
        .page = std.math.clamp(asked, 1, pageCount(total, options.per_page)),
        .per_page = options.per_page,
        .param = options.param,
        .pathname = request.pathname,
        .search = request.search,
    };
}

pub fn of(comptime T: type, request: anytype, items: []const T, options: Options) struct { []const T, Pager } {
    const pager: Pager = .init(request, items.len, options);
    return .{ pager.slice(T, items), pager };
}

pub fn pages(pager: Pager) usize {
    return pageCount(pager.total, pager.per_page);
}

pub fn offset(pager: Pager) usize {
    return (pager.page -| 1) *| pager.per_page;
}

pub fn end(pager: Pager) usize {
    return @min(pager.offset() +| pager.per_page, pager.total);
}

pub fn slice(pager: Pager, comptime T: type, items: []const T) []const T {
    const start = @min(pager.offset(), items.len);
    return items[start..@min(start +| pager.per_page, items.len)];
}

pub fn href(pager: Pager, arena: std.mem.Allocator, page: usize) ![]const u8 {
    const value: ?[]const u8 = if (page > 1) try std.fmt.allocPrint(arena, "{d}", .{page}) else null;
    return url.with(arena, pager.pathname, pager.search, &.{.{ pager.param, value }});
}

fn pageCount(total: usize, per_page: usize) usize {
    return @max(1, std.math.divCeil(usize, total, per_page) catch 1);
}

test href {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const pager: Pager = .{ .total = 50, .page = 2, .per_page = 20, .param = "page", .pathname = "/people", .search = "?q=a&page=2" };
    try std.testing.expectEqual(3, pager.pages());
    try std.testing.expectEqualStrings("/people?q=a", try pager.href(arena.allocator(), 1));
    try std.testing.expectEqualStrings("/people?q=a&page=3", try pager.href(arena.allocator(), 3));
}
