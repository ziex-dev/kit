/// The ways a sign-in page offers to sign in.
const Methods = @This();

const std = @import("std");
const zx = @import("zx");
const store = @import("store.zig");

providers: []const Provider = &.{},
passkey: ?Passkey = null,

pub const Provider = struct { id: []const u8, name: []const u8, href: []const u8 };
pub const Passkey = struct { options: []const u8, verify: []const u8, failed: []const u8 };

pub fn of(auth: zx.Auth, arena: std.mem.Allocator, next: []const u8) !Methods {
    return .{
        .providers = try providersOf(auth, arena, next),
        .passkey = if (store.hasPasskeys(arena)) try passkeyOf(auth, arena, next) else null,
    };
}

pub fn providersOf(auth: zx.Auth, arena: std.mem.Allocator, next: []const u8) ![]const Provider {
    const available = try auth.availableProviders(arena);
    const providers = try arena.alloc(Provider, available.len);
    for (available, providers) |provider, *out| out.* = .{
        .id = provider.id,
        .name = provider.name,
        .href = try auth.startUrl(arena, provider.id, next),
    };
    return providers;
}

pub fn passkeyOf(auth: zx.Auth, arena: std.mem.Allocator, next: []const u8) !Passkey {
    return .{
        .options = try auth.url(arena, .@"passkey/login/options"),
        .verify = try zx.Auth.withNext(arena, try auth.url(arena, .@"passkey/login"), next),
        .failed = try arena.print("{s}?err=passkey", .{auth.options.login_path}),
    };
}

pub fn isEmpty(methods: Methods) bool {
    return methods.providers.len == 0 and methods.passkey == null;
}
