/// Takes a server's messages one at a time to a language server that answers by call, and starts
/// it again when it crashes, unless that keeps happening.
const Calls = @This();

const std = @import("std");
const dom = @import("dom.zig");
const Server = @import("Server.zig");

const gpa = dom.gpa;

pub const Call = *const fn (arena: std.mem.Allocator, message: []const u8) anyerror![]const []const u8;

/// Null once it's gone, which may be during a call.
server: ?*Server,
call: Call,
messages: std.ArrayList([]const u8) = .empty,
timer: dom.Timer(Calls, run) = .{},
restarting: dom.Timer(Calls, restart) = .{},
is_calling: bool = false,
crashes: u32 = 0,
crashed_at: f64 = 0,

const most_crashes = 5;

pub fn create(server: *Server, call: Call) !*Calls {
    const self = try gpa.create(Calls);
    self.* = .{ .server = server, .call = call };
    return self;
}

pub fn destroy(self: *Calls) void {
    self.server = null;
    self.timer.stop();
    self.restarting.stop();
    self.clear();
    if (!self.is_calling) self.free();
}

fn free(self: *Calls) void {
    self.messages.deinit(gpa);
    gpa.destroy(self);
}

fn clear(self: *Calls) void {
    for (self.messages.items) |message| gpa.free(message);
    self.messages.clearRetainingCapacity();
}

pub fn add(self: *Calls, message: []const u8) !void {
    try self.messages.ensureUnusedCapacity(gpa, 1);
    self.messages.appendAssumeCapacity(try gpa.dupe(u8, message));
    // Away from what sent it, which may not suspend.
    if (!self.is_calling) self.timer.start(self, 0);
}

fn run(self: *Calls) void {
    if (self.is_calling) return;
    self.is_calling = true;
    while (self.server != null and self.messages.items.len > 0) self.next() catch |err| self.crashed(err);
    self.is_calling = false;
    if (self.server == null) self.free();
}

fn next(self: *Calls) !void {
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const message = self.messages.orderedRemove(0);
    defer gpa.free(message);
    for (try self.call(arena.allocator(), message)) |reply| if (self.server) |server| server.receive(reply);
}

fn crashed(self: *Calls, err: anyerror) void {
    std.log.warn("language server: {t}", .{err});
    self.clear();
    const server = self.server orelse return;
    server.client.disconnected();
    const now = dom.now();
    if (now - self.crashed_at > 60_000) self.crashes = 0;
    self.crashed_at = now;
    self.crashes += 1;
    if (self.crashes <= most_crashes) self.restarting.start(self, 1000);
}

fn restart(self: *Calls) void {
    const server = self.server orelse return;
    server.restart() catch |err| std.log.warn("language server: {t}", .{err});
}
