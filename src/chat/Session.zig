/// A conversation in the browser: what was said, and the reply being read.
// It outlives its component, so a reply that arrives after the page changed has somewhere to go.
const Session = @This();

const std = @import("std");
const zx = @import("zx");
const chat = @import("types.zig");
const Parts = @import("Parts.zig");
const Request = @import("Request.zig");
const js = zx.client.js;
const web = zx.client.web;

id: []const u8,
// Never freed: the next diff reads what earlier renders showed.
arena: std.heap.ArenaAllocator,
messages: std.ArrayList(chat.Message) = .empty,
// Waiting in the prompt box.
files: std.ArrayList(chat.File) = .empty,
reading: usize = 0,
reading_size: usize = 0,
reply: ?*Reply = null,
ended: Ended = .well,
// Counts conversations, for files still being read when a new one begins.
round: usize = 0,
note: []const u8 = "",

pub const Ended = enum { well, failed, stopped };

pub fn create(id: []const u8, messages: []const chat.Message) !*Session {
    const session = try zx.allocator.create(Session);
    session.* = .{ .id = "", .arena = .init(zx.allocator) };
    const arena = session.arena.allocator();
    session.id = try arena.dupe(u8, id);
    for (messages) |message| try session.messages.append(arena, .{
        .role = message.role,
        .text = try arena.dupe(u8, message.text),
        .files = try copyAll(chat.File, arena, message.files),
        .sources = try copyAll(chat.Source, arena, message.sources),
    });
    return session;
}

pub fn send(session: *Session, to: chat.Route, text: []const u8) !void {
    if (!session.canSend(text)) return;
    const said = std.mem.trim(u8, text, " \t\r\n");
    const arena = session.arena.allocator();
    try session.messages.append(arena, .{ .role = .user, .text = try arena.dupe(u8, said), .files = session.files.items });
    session.files = .empty;
    try session.ask(to);
}

pub fn canSend(session: *const Session, text: []const u8) bool {
    if (session.reply != null or session.reading > 0) return false;
    return session.files.items.len > 0 or std.mem.trim(u8, text, " \t\r\n").len > 0;
}

pub fn retry(session: *Session, to: chat.Route) !void {
    if (session.reply != null) return;
    session.dropReply();
    if (session.messages.items.len > 0) try session.ask(to);
}

pub fn stop(session: *Session) void {
    const reply = session.reply orelse return;
    session.reply = null;
    reply.cancel();
    const message = session.last() orelse return;
    if (!isEmpty(message.*)) return;
    session.dropReply();
    session.ended = .stopped;
}

pub fn clear(session: *Session) void {
    session.stop();
    session.messages = .empty;
    session.files = .empty;
    session.ended = .well;
    session.note = "";
    session.round += 1;
}

fn ask(session: *Session, to: chat.Route) !void {
    session.ended = .well;
    session.note = "";
    const reply = try zx.allocator.create(Reply);
    reply.* = .{ .session = session };
    session.reply = reply;
    errdefer session.finish(reply, false);

    var body: std.Io.Writer.Allocating = .init(zx.allocator);
    defer body.deinit();
    try Request.write(&body.writer, session.id, session.messages.items);
    try session.messages.append(session.arena.allocator(), .{ .role = .assistant });
    try reply.open(to, body.written());
}

// The reply being written.
fn last(session: *Session) ?*chat.Message {
    const messages = session.messages.items;
    if (messages.len == 0 or messages[messages.len - 1].role != .assistant) return null;
    return &messages[messages.len - 1];
}

fn dropReply(session: *Session) void {
    if (session.last() != null) session.messages.items.len -= 1;
}

fn finish(session: *Session, reply: *Reply, ok: bool) void {
    defer reply.destroy();
    if (session.reply != reply) return;
    session.reply = null;
    const empty = if (session.last()) |message| isEmpty(message.*) else true;
    if (empty) session.dropReply();
    session.ended = if (ok and !empty) .well else .failed;
}

fn isEmpty(message: chat.Message) bool {
    return message.text.len == 0 and message.files.len == 0;
}

fn isOnPage(session: *const Session) bool {
    const document = web.document();
    defer document.deinit();
    const element = document.getElementById(session.id) orelse return false;
    element.deinit();
    return true;
}

fn copyAll(comptime T: type, arena: std.mem.Allocator, items: []const T) ![]const T {
    const out = try arena.dupe(T, items);
    for (out) |*item| inline for (@typeInfo(T).@"struct".field_names) |name| {
        @field(item, name) = try arena.dupe(u8, @field(item, name));
    };
    return out;
}

// One request. Callbacks rather than waiting, which not every browser's WebAssembly can do.
const Reply = struct {
    session: *Session,
    parts: Parts = .{},
    text: std.ArrayList(u8) = .empty,
    sources: std.ArrayList(chat.Source) = .empty,
    files: std.ArrayList(chat.File) = .empty,
    // Over a socket, sent once it opens.
    socket: ?zx.websocket.Client = null,
    body: []const u8 = "",
    // Over fetch.
    controller: ?web.AbortController = null,
    reader: ?js.Object = null,
    opened: ?js.Callback = null,
    arrived: ?js.Callback = null,
    broke: ?js.Callback = null,
    // At most one render per frame, however fast the text comes.
    paint: ?js.Callback = null,
    frame: ?u32 = null,

    fn open(reply: *Reply, to: chat.Route, body: []const u8) !void {
        return switch (to.transport) {
            .socket => reply.connect(to.url, body),
            .fetch => reply.fetch(to.url, body),
        };
    }

    fn connect(reply: *Reply, url: []const u8, body: []const u8) !void {
        reply.body = try zx.allocator.dupe(u8, body);
        reply.socket = .{ .io = zx.io.Web.io(), .allocator = zx.allocator, .onopen = onConnect, .onmessage = onMessage, .onclose = onClose };
        try reply.socket.?.connect(.{ .url = try reply.session.arena.allocator().dupe(u8, url), .userdata = reply });
    }

    fn onConnect(socket: *zx.websocket.Client) void {
        const reply = socket.userData(Reply) orelse return;
        socket.send(.{ .text = reply.body }) catch |err| reply.end(err);
    }

    fn onMessage(socket: *zx.websocket.Client, event: zx.websocket.MessageEvent) void {
        const reply = socket.userData(Reply) orelse return;
        const done = reply.take(event.data.bytes()) catch |err| return reply.end(err);
        if (done) return reply.end(null);
        _ = reply.show();
    }

    fn onClose(socket: *zx.websocket.Client, _: zx.websocket.CloseEvent) void {
        const reply = socket.userData(Reply) orelse return;
        reply.end(error.ConnectionClosed);
    }

    fn fetch(reply: *Reply, url: []const u8, body: []const u8) !void {
        const controller = web.AbortController.new();
        reply.controller = controller;
        reply.opened = .bind(reply, onOpen, .{});
        reply.arrived = .bind(reply, onChunk, .{});
        reply.broke = .bind(reply, onError, .{});
        const signal = controller.signal();
        defer signal.deinit();
        const response = try js.global.call(js.Object, "fetch", .{ js.string(url), .{
            .method = js.string("POST"),
            .headers = .{ .@"content-type" = js.string("application/json") },
            .body = js.string(body),
            .signal = signal,
        } });
        defer response.deinit();
        try response.call(void, "then", .{ reply.opened.?, reply.broke.? });
    }

    fn onOpen(reply: *Reply, args: []const js.Value) void {
        reply.start(.{ .value = args[0] }) catch |err| reply.end(err);
    }

    fn start(reply: *Reply, response: js.Object) !void {
        if (!try response.get(bool, "ok")) return error.BadStatus;
        const body = try response.get(js.Object, "body");
        defer body.deinit();
        reply.reader = try body.call(js.Object, "getReader", .{});
        try reply.readOn();
    }

    fn readOn(reply: *Reply) !void {
        const chunk = try reply.reader.?.call(js.Object, "read", .{});
        defer chunk.deinit();
        try chunk.call(void, "then", .{ reply.arrived.?, reply.broke.? });
    }

    fn onChunk(reply: *Reply, args: []const js.Value) void {
        const done = reply.takeChunk(.{ .value = args[0] }) catch |err| return reply.end(err);
        if (done) return reply.end(null);
        if (reply.show()) reply.readOn() catch |err| reply.end(err);
    }

    fn takeChunk(reply: *Reply, result: js.Object) !bool {
        // Stopped, or a new conversation began.
        if (reply.session.reply != reply) return true;
        // The body ended before the reply did.
        if (try result.get(bool, "done")) return error.ConnectionClosed;
        const chunk = try result.get(js.Value, "value");
        defer chunk.deinit();
        const bytes = try chunk.bytesAlloc(zx.allocator);
        defer zx.allocator.free(bytes);
        return reply.take(bytes);
    }

    fn onError(reply: *Reply, _: []const js.Value) void {
        reply.end(error.NetworkError);
    }

    // Adds what arrived to the message. True once the reply is whole.
    fn take(reply: *Reply, bytes: []const u8) !bool {
        try reply.parts.push(zx.allocator, bytes);
        var scratch: std.heap.ArenaAllocator = .init(zx.allocator);
        defer scratch.deinit();
        const arena = reply.session.arena.allocator();
        const message = reply.session.last() orelse return true;
        defer {
            message.text = reply.text.items;
            message.sources = reply.sources.items;
            message.files = reply.files.items;
        }
        while (reply.parts.next(scratch.allocator())) |part| switch (part) {
            .text => |delta| try reply.text.appendSlice(arena, delta),
            .source => |source| try reply.sources.appendSlice(arena, try copyAll(chat.Source, arena, &.{source})),
            .file => |file| try reply.files.appendSlice(arena, try copyAll(chat.File, arena, &.{file})),
            .failed => |reason| {
                std.log.err("the chat's reply failed: {s}", .{reason});
                return error.ReplyFailed;
            },
            .done => return true,
        };
        return false;
    }

    // False when the chat has left the page, which ends the reply.
    fn show(reply: *Reply) bool {
        if (!reply.session.isOnPage()) {
            reply.end(error.LeftPage);
            return false;
        }
        if (reply.frame != null) return true;
        if (reply.paint == null) reply.paint = .bind(reply, onFrame, .{});
        const window = web.window();
        defer window.deinit();
        reply.frame = window.requestAnimationFrame(reply.paint.?);
        return true;
    }

    fn onFrame(reply: *Reply, _: []const js.Value) void {
        reply.frame = null;
        zx.client.rerender();
    }

    fn end(reply: *Reply, err: ?anyerror) void {
        if (reply.controller) |controller| if (err != null) controller.abort(null);
        reply.session.finish(reply, err == null);
        zx.client.rerender();
    }

    // For a reply the session has let go of.
    fn cancel(reply: *Reply) void {
        // A fetch still answers, which destroys it. A closed socket says nothing more.
        if (reply.controller) |controller| controller.abort(null) else reply.destroy();
    }

    fn destroy(reply: *Reply) void {
        if (reply.frame) |frame| {
            const window = web.window();
            defer window.deinit();
            window.cancelAnimationFrame(frame);
        }
        for ([_]?js.Callback{ reply.opened, reply.arrived, reply.broke, reply.paint }) |callback| if (callback) |one| one.release();
        if (reply.socket) |*socket| socket.deinit();
        if (reply.reader) |reader| reader.deinit();
        if (reply.controller) |controller| controller.deinit();
        zx.allocator.free(reply.body);
        reply.parts.deinit(zx.allocator);
        zx.allocator.destroy(reply);
    }
};

// `limit` is for all files of the conversation, in KB, as each question sends them again.
pub fn attach(session: *Session, input: web.HtmlInputElement, limit: u32) void {
    session.note = "";
    const files = input.files() orelse return;
    defer files.deinit();
    for (0..files.length()) |i| {
        const file = files.item(@intCast(i)) orelse continue;
        defer file.deinit();
        Reading.start(session, file, limit) catch continue;
    }
}

fn attached(session: *const Session) usize {
    var total: usize = session.reading_size;
    for (session.files.items) |file| total += file.url.len / 4 * 3;
    for (session.messages.items) |message| for (message.files) |file| {
        total += file.url.len / 4 * 3;
    };
    return total;
}

pub fn detach(session: *Session, i: usize) void {
    session.note = "";
    if (i < session.files.items.len) _ = session.files.orderedRemove(i);
}

const Reading = struct {
    session: *Session,
    round: usize,
    reader: web.FileReader,
    name: []const u8,
    type: []const u8,
    size: usize,
    callback: js.Callback,

    fn start(session: *Session, file: web.File, limit: u32) !void {
        const arena = session.arena.allocator();
        const object: js.Object = .{ .value = file.h };
        const name = try object.getAlloc(js.String, arena, "name");
        const size = try object.get(usize, "size");
        if (size + session.attached() > @as(usize, limit) * 1024) {
            session.note = try arena.print("{s} is too large. A conversation can have {d} KB of files.", .{ name, limit });
            return;
        }
        const reading = try zx.allocator.create(Reading);
        errdefer zx.allocator.destroy(reading);
        reading.* = .{
            .session = session,
            .round = session.round,
            .reader = .new(),
            .name = name,
            .type = try object.getAlloc(js.String, arena, "type"),
            .size = size,
            .callback = .bind(reading, onEnd, .{}),
        };
        const reader: js.Object = .{ .value = reading.reader.h };
        try reader.set("onloadend", reading.callback);
        session.reading += 1;
        session.reading_size += size;
        reading.reader.readAsDataUrl(file);
    }

    fn onEnd(reading: *Reading, _: []const js.Value) void {
        const session = reading.session;
        reading.keep() catch {
            session.note = session.arena.allocator().print("{s} couldn't be read.", .{reading.name}) catch "";
        };
        session.reading -= 1;
        session.reading_size -= reading.size;
        reading.callback.release();
        reading.reader.deinit();
        zx.allocator.destroy(reading);
        zx.client.rerender();
    }

    fn keep(reading: *Reading) !void {
        if (reading.round != reading.session.round) return;
        const arena = reading.session.arena.allocator();
        const reader: js.Object = .{ .value = reading.reader.h };
        const url = try reader.getAlloc(js.String, arena, "result");
        try reading.session.files.append(arena, .{ .name = reading.name, .type = reading.type, .url = url });
    }
};
