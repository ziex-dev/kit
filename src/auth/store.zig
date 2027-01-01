const std = @import("std");
const zx = @import("zx");

const Auth = zx.Auth;
const Allocator = std.mem.Allocator;
const VTable = Auth.Store.VTable;

/// The kit never reads or writes a database: every function here is the app's own.
pub const Options = struct {
    config: @FieldType(VTable, "config") = noConfig,
    authorize: @FieldType(VTable, "authorize"),
    putSession: @FieldType(VTable, "putSession"),
    getSession: @FieldType(VTable, "getSession"),
    deleteSession: @FieldType(VTable, "deleteSession"),
    passkeys: Passkeys = .none,
};

pub const Passkeys = struct {
    put: @FieldType(VTable, "putPasskey"),
    get: @FieldType(VTable, "getPasskey"),
    list: @FieldType(VTable, "listPasskeys"),
    use: @FieldType(VTable, "usePasskey"),
    delete: @FieldType(VTable, "deletePasskey"),

    /// For an app without passkeys: there are never any, and adding one fails.
    pub const none: Passkeys = .{ .put = noPut, .get = noGet, .list = noList, .use = noUse, .delete = noDelete };
};

pub fn vtable(options: Options) VTable {
    return .{
        .config = options.config,
        .authorize = options.authorize,
        .putSession = options.putSession,
        .getSession = options.getSession,
        .deleteSession = options.deleteSession,
        .putPasskey = options.passkeys.put,
        .getPasskey = options.passkeys.get,
        .listPasskeys = options.passkeys.list,
        .usePasskey = options.passkeys.use,
        .deletePasskey = options.passkeys.delete,
    };
}

fn noConfig(_: ?*anyopaque, _: Allocator, _: []const u8) ?Auth.Oauth.Config {
    return null;
}

fn noPut(_: ?*anyopaque, _: Auth.Passkey) anyerror!void {
    return error.NotConfigured;
}

fn noGet(_: ?*anyopaque, _: Allocator, _: []const u8) anyerror!?Auth.Passkey {
    return null;
}

fn noList(_: ?*anyopaque, _: Allocator, _: Auth.Account) anyerror![]const Auth.Passkey {
    return &.{};
}

fn noUse(_: ?*anyopaque, _: []const u8, _: u32) anyerror!void {
    return error.NotConfigured;
}

fn noDelete(_: ?*anyopaque, _: []const u8, _: Auth.Account) anyerror!void {
    return error.NotConfigured;
}

test vtable {
    const App = struct {
        fn authorize(_: ?*anyopaque, _: Allocator, _: Auth.Account) anyerror!bool {
            return true;
        }
        fn put(_: ?*anyopaque, _: []const u8, _: Auth.Account, _: i64) anyerror!void {}
        fn get(_: ?*anyopaque, _: Allocator, _: []const u8) anyerror!?Auth.Account {
            return null;
        }
        fn delete(_: ?*anyopaque, _: []const u8) anyerror!void {}
    };
    const table = vtable(.{ .authorize = App.authorize, .putSession = App.put, .getSession = App.get, .deleteSession = App.delete });
    const owner: Auth.Account = .{ .provider = "github", .id = "1", .name = "Ada" };
    try std.testing.expectEqual(0, (try table.listPasskeys(null, std.testing.allocator, owner)).len);
    try std.testing.expectEqual(null, try table.getPasskey(null, std.testing.allocator, "id"));
    try std.testing.expectError(error.NotConfigured, table.usePasskey(null, "id", 1));
    try std.testing.expectEqual(null, table.config(null, std.testing.allocator, "github"));
}
