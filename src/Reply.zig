/// What a server action answers its form with: a message, or a page to go to.
const Reply = @This();

const std = @import("std");
const zx = @import("zx");
const Flash = @import("Flash.zig");

const Action = zx.server.Action;

text: []const u8 = "",
success: bool = false,
url: []const u8 = "",

pub fn ok(ctx: *Action, reply: *zx.State(Reply), text: []const u8) void {
    answer(ctx, reply, .{ .text = text, .success = true });
}

pub fn fail(ctx: *Action, reply: *zx.State(Reply), text: []const u8) void {
    answer(ctx, reply, .{ .text = text });
}

pub fn reload(ctx: *Action, reply: *zx.State(Reply), text: []const u8) void {
    goTo(ctx, reply, here(ctx), text);
}

pub fn goTo(ctx: *Action, reply: *zx.State(Reply), url: []const u8, text: ?[]const u8) void {
    if (text) |t| Flash.set(ctx.response, ctx.arena, t);
    if (isProgressive(ctx)) return reply.set(.{ .url = url });
    ctx.response.redirect(url, .see_other);
}

fn answer(ctx: *Action, reply: *zx.State(Reply), value: Reply) void {
    if (isProgressive(ctx)) return reply.set(value);
    const flash: Flash = .{ .text = value.text, .kind = if (value.success) .ok else .err };
    flash.put(ctx.response, ctx.arena);
    ctx.response.redirect(here(ctx), .see_other);
}

fn isProgressive(ctx: *Action) bool {
    return ctx.request.headers.has(zx.EventHandler.Constants.handler_id);
}

fn here(ctx: *Action) []const u8 {
    const request = ctx.request;
    return ctx.arena.print("{s}{s}", .{ request.pathname, request.search }) catch request.pathname;
}

pub fn isLeaving(reply: Reply) bool {
    return reply.url.len > 0;
}

pub fn follow(reply: Reply) void {
    if (comptime zx.platform.role != .client) return;
    if (!reply.isLeaving()) return;
    const window = zx.client.web.window();
    defer window.deinit();
    const location = window.location();
    defer location.deinit();
    location.assign(reply.url);
}
