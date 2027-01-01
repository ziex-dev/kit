/// A one-time message carried to the next page by a cookie or a query code.
const Flash = @This();

const std = @import("std");
const zx = @import("zx");

const codec = std.base64.url_safe_no_pad;

text: []const u8,
kind: Kind = .ok,

pub const Kind = enum { info, ok, warn, err };
pub const Message = struct { []const u8, []const u8 };

const cookie = "flash";
const max_len = 600;

pub fn set(response: zx.server.Response, arena: std.mem.Allocator, text: []const u8) void {
    put(.{ .text = text }, response, arena);
}

pub fn put(flash: Flash, response: zx.server.Response, arena: std.mem.Allocator) void {
    setCookie(response, flash.encode(arena) catch return, 60);
}

pub fn take(ctx: anytype) ?Flash {
    const raw = ctx.request.cookies.get(cookie) orelse return null;
    setCookie(ctx.response, "", 0);
    return decode(ctx.arena, raw) catch null;
}

fn encode(flash: Flash, arena: std.mem.Allocator) ![]const u8 {
    const clipped = flash.text[0..@min(flash.text.len, max_len)];
    const plain = try arena.print("{t}:{s}", .{ flash.kind, clipped });
    return codec.Encoder.encode(try arena.alloc(u8, codec.Encoder.calcSize(plain.len)), plain);
}

fn decode(arena: std.mem.Allocator, raw: []const u8) !?Flash {
    const plain = try arena.alloc(u8, try codec.Decoder.calcSizeForSlice(raw));
    try codec.Decoder.decode(plain, raw);
    const separator = std.mem.findScalar(u8, plain, ':') orelse return null;
    const text = plain[separator + 1 ..];
    if (text.len == 0 or !std.unicode.utf8ValidateSlice(text)) return null;
    return .{ .text = text, .kind = std.meta.stringToEnum(Kind, plain[0..separator]) orelse return null };
}

pub fn fromQuery(query: anytype, messages: []const Message) ?Flash {
    if (query.get("ok")) |code| if (find(messages, code)) |text| return .{ .text = text };
    if (query.get("err")) |code| if (find(messages, code)) |text| return .{ .text = text, .kind = .err };
    return null;
}

fn find(messages: []const Message, code: []const u8) ?[]const u8 {
    for (messages) |m| if (std.mem.eql(u8, m[0], code)) return m[1];
    return null;
}

fn setCookie(response: zx.server.Response, value: []const u8, max_age_s: i64) void {
    response.cookies.set(cookie, value, .{
        .path = "/",
        .http_only = true,
        .same_site = .lax,
        .max_age = .fromSeconds(max_age_s),
    });
}

test decode {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const flash: Flash = .{ .text = "Not saved: try again", .kind = .err };
    try std.testing.expectEqualDeep(flash, (try decode(arena.allocator(), try flash.encode(arena.allocator()))).?);
}
