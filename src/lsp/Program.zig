/// A language server compiled to WASI, run in a worker. A program there can't wait for its input,
/// so it exports `createServer`, `allocMessage`, `call`, `outputMessageCount`, `outputMessagePtr`
/// and `outputMessageLen` instead of reading it.
const Program = @This();

const std = @import("std");
const zx = @import("zx");
const wasi = @import("../wasi.zig");

const Allocator = std.mem.Allocator;

session: wasi.Session,
settings: ?Settings,

/// Its settings as JSON, each time it asks for them.
pub const Settings = *const fn (Allocator) anyerror![]const u8;

pub const Options = struct {
    /// A `WebAssembly.Module`.
    module: zx.client.js.Value,
    /// These two have to outlive it.
    args: []const []const u8 = &.{"server"},
    env: []const []const u8 = &.{},
    preopens: []const wasi.Preopen = &.{},
    settings: ?Settings = null,
};

pub fn start(self: *Program, options: Options) !void {
    self.settings = options.settings;
    try self.session.start(options.args, options.env, options.preopens, options.module);
    self.session.enter();
    defer self.session.leave();
    errdefer self.session.deinit();
    try self.session.exports.call(void, "createServer", .{});
}

pub fn deinit(self: *Program) void {
    self.session.deinit();
}

/// What it says to one JSON-RPC message. After an error it can't go on: `deinit` it and start another.
pub fn send(self: *Program, arena: Allocator, message: []const u8) ![]const []const u8 {
    self.session.enter();
    defer self.session.leave();
    // Its output is of no use, and would pile up.
    defer for (&self.session.process.out) |*out| out.clearRetainingCapacity();
    var replies: std.ArrayList([]const u8) = .empty;
    try self.deliver(arena, message, &replies);
    return replies.items;
}

fn deliver(self: *Program, arena: Allocator, message: []const u8, replies: *std.ArrayList([]const u8)) !void {
    const exports = self.session.exports;
    const at = try exports.call(u32, "allocMessage", .{message.len});
    self.session.write(at, message);
    exports.call(void, "call", .{}) catch return error.LanguageServerCrashed;
    const said = try arena.alloc([]const u8, try exports.call(u32, "outputMessageCount", .{}));
    // The next `call` takes their place.
    for (said, 0..) |*reply, i| {
        const start_at = try exports.call(u32, "outputMessagePtr", .{i});
        reply.* = try wasi.readGuest(arena, start_at, try exports.call(u32, "outputMessageLen", .{i}));
    }
    for (said) |reply| {
        if (try self.answer(arena, reply)) |settings| try self.deliver(arena, settings, replies) else try replies.append(arena, reply);
    }
}

fn answer(self: *const Program, arena: Allocator, message: []const u8) !?[]const u8 {
    const settings = self.settings orelse return null;
    const count, const id = try asked(arena, message) orelse return null;
    var out: std.Io.Writer.Allocating = .init(arena);
    try out.writer.print("{{\"jsonrpc\":\"2.0\",\"id\":{f},\"result\":[", .{std.json.fmt(id, .{})});
    for (0..count) |i| {
        if (i > 0) try out.writer.writeByte(',');
        try out.writer.writeAll(try settings(arena));
    }
    try out.writer.writeAll("]}");
    return out.written();
}

/// How many settings a message asks for, and its id.
fn asked(arena: Allocator, message: []const u8) !?struct { usize, std.json.Value } {
    const method = "workspace/configuration";
    if (std.mem.find(u8, message, "\"" ++ method ++ "\"") == null) return null;
    const Request = struct {
        id: std.json.Value = .null,
        method: []const u8 = "",
        params: struct { items: []const std.json.Value = &.{} } = .{},
    };
    const request = std.json.parseFromSliceLeaky(Request, arena, message, .{ .ignore_unknown_fields = true }) catch return null;
    if (request.id == .null or !std.mem.eql(u8, request.method, method)) return null;
    return .{ request.params.items.len, request.id };
}

test asked {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const count, const id = (try asked(arena.allocator(),
        \\{"jsonrpc":"2.0","id":"i1","method":"workspace/configuration","params":{"items":[{"section":"a"},{"section":"b"}]}}
    )).?;
    try std.testing.expectEqual(2, count);
    try std.testing.expectEqualStrings("i1", id.string);
    try std.testing.expectEqual(null, try asked(arena.allocator(),
        \\{"jsonrpc":"2.0","method":"window/logMessage","params":{"message":"\"workspace/configuration\""}}
    ));
}
