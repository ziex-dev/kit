/// A language's own WebAssembly file. It is fetched when first needed, and then colors code for
/// `Painter.zig` and the code editor. `pkg/syntax/README.md` describes what it exports.
const Language = @This();

const std = @import("std");
const zx = @import("zx");
const languages = @import("languages.zig");
const Text = @import("Text.zig");
const js = zx.client.js;

pub const Token = Text.Token;

state: enum { idle, loading, ready, failed } = .idle,
step: enum { response, bytes, unpacked, instance } = .response,
arrived: js.Callback = .{ .id = 0 },
broke: js.Callback = .{ .id = 0 },
exports: js.Object = .{ .value = .undefined },
// What `wait` waits for, once something does.
end: ?js.Object = null,

var all: [count]Language = @splat(.{});
const count = @typeInfo(languages.Language).@"enum".field_names.len;
// After any of them has loaded.
pub var on_ready: ?*const fn () void = null;

pub fn find(name: []const u8) ?*Language {
    if (comptime count == 0) return null;
    return &all[@backingInt(languages.find(name) orelse return null)];
}

fn file(language: *const Language) []const u8 {
    return languages.fileOf(@fromBackingInt(@intCast(language - &all[0])));
}

pub fn load(language: *Language) void {
    language.state = .loading;
    language.arrived = .bind(language, onStep, .{});
    language.broke = .bind(language, onError, .{});
    language.fetch() catch |err| language.fail(err);
}

// Suspends until it has loaded.
pub fn wait(language: *Language) !void {
    if (language.state == .idle) language.load();
    if (language.state == .loading) {
        if (language.end == null) {
            const promises = try js.global.get(js.Object, "Promise");
            defer promises.deinit();
            language.end = try promises.call(js.Object, "withResolvers", .{});
        }
        const promise = try language.end.?.get(js.Object, "promise");
        defer promise.deinit();
        const result = try js.awaitValue(promise.value);
        result.deinit();
    }
    if (language.state != .ready) return error.NotLoaded;
}

fn fetch(language: *Language) !void {
    const base = std.mem.trimEnd(u8, zx.App.base_path orelse "", "/");
    const url = try zx.allocator.print("{s}/assets/syntax/{s}", .{ base, language.file() });
    defer zx.allocator.free(url);
    try language.follow(try js.global.call(js.Object, "fetch", .{js.string(url)}));
}

fn follow(language: *Language, promise: js.Object) !void {
    defer promise.deinit();
    try promise.call(void, "then", .{ language.arrived, language.broke });
}

fn onError(language: *Language, _: []const js.Value) void {
    language.fail(error.NotLoaded);
}

fn onStep(language: *Language, args: []const js.Value) void {
    language.take(.{ .value = args[0] }) catch |err| language.fail(err);
}

fn take(language: *Language, result: js.Object) !void {
    switch (language.step) {
        .response => {
            if (!try result.get(bool, "ok")) return error.NotFound;
            language.step = .bytes;
            try language.follow(try result.call(js.Object, "arrayBuffer", .{}));
        },
        .bytes => {
            // Servers may have unpacked it already.
            if (!try isPacked(result)) return language.start(result);
            language.step = .unpacked;
            try language.follow(try unpack(result));
        },
        .unpacked => try language.start(result),
        .instance => {
            const instance = try result.get(js.Object, "instance");
            defer instance.deinit();
            language.exports = try instance.get(js.Object, "exports");
            if (try language.exports.get(?js.Object, "_initialize")) |initialize| {
                defer initialize.deinit();
                try language.exports.call(void, "_initialize", .{});
            }
            language.finish(.ready);
            if (on_ready) |call| call();
        },
    }
}

fn start(language: *Language, bytes: js.Object) !void {
    const web_assembly = try js.global.get(js.Object, "WebAssembly");
    defer web_assembly.deinit();
    language.step = .instance;
    try language.follow(try web_assembly.call(js.Object, "instantiate", .{ bytes, .{} }));
}

fn finish(language: *Language, state: @FieldType(Language, "state")) void {
    if (language.state == .loading) {
        language.arrived.release();
        language.broke.release();
    }
    language.state = state;
    const end = language.end orelse return;
    language.end = null;
    defer end.deinit();
    end.call(void, "resolve", .{}) catch {};
}

pub fn fail(language: *Language, err: anyerror) void {
    if (language.state == .failed) return;
    std.log.err("no colors from {s}: {t}", .{ language.file(), err });
    language.finish(.failed);
}

// In UTF-16 units, with the kinds of `Painter.zig`.
pub fn highlight(language: *Language, gpa: std.mem.Allocator, source: []const u8) ![]const Token {
    try language.send(source);
    return language.read(gpa, try language.countOf("highlight", .{source.len}));
}

// The rest is for a text that stays open under an id, and counts bytes.
pub fn track(language: *Language, id: u32, source: []const u8) !void {
    try language.send(source);
    if (!try language.does("track", .{ id, source.len })) return error.NotTracked;
}

pub fn forget(language: *Language, id: u32) void {
    language.exports.call(void, "forget", .{id}) catch {};
}

pub fn edit(language: *Language, id: u32, from: u32, to: u32, insert: []const u8) !void {
    try language.send(insert);
    if (!try language.does("edit", .{ id, from, to, insert.len })) return error.NotEdited;
}

pub fn include(language: *Language, id: u32, ranges: []const [2]u32) !void {
    try language.send(std.mem.sliceAsBytes(ranges));
    if (!try language.does("include", .{ id, ranges.len })) return error.NotIncluded;
}

pub fn paint(language: *Language, gpa: std.mem.Allocator, id: u32, from: u32, to: u32) ![]const Token {
    return language.read(gpa, try language.countOf("paint", .{ id, from, to }));
}

pub fn folds(language: *Language, gpa: std.mem.Allocator, id: u32) ![]const Token {
    return language.read(gpa, try language.countOf("folds", .{id}));
}

pub fn pieces(language: *Language, gpa: std.mem.Allocator, id: u32) ![]const Token {
    return language.read(gpa, try language.countOf("pieces", .{id}));
}

// The zero-terminated text at `at`.
pub fn nameAt(language: *Language, gpa: std.mem.Allocator, at: u32) ![]const u8 {
    var buffer: [32]u8 = undefined;
    const view = try language.memory(at, buffer.len);
    defer view.deinit();
    _ = view.value.copyBytes(&buffer);
    return gpa.dupe(u8, std.mem.sliceTo(&buffer, 0));
}

fn does(language: *Language, function: []const u8, args: anytype) !bool {
    return try language.exports.call(i32, function, args) != 0;
}

fn countOf(language: *Language, function: []const u8, args: anytype) !u32 {
    return std.math.cast(u32, try language.exports.call(i32, function, args)) orelse error.InvalidTokens;
}

fn send(language: *Language, bytes: []const u8) !void {
    const at = try language.exports.call(u32, "alloc", .{bytes.len});
    if (at == 0) return error.OutOfMemory;
    if (bytes.len == 0) return;
    const view = try language.memory(at, bytes.len);
    defer view.deinit();
    try view.call(void, "set", .{js.bytes(bytes)});
}

fn read(language: *Language, gpa: std.mem.Allocator, len: u32) ![]const Token {
    if (len == 0) return &.{};
    const view = try language.memory(try language.exports.call(u32, "tokens", .{}), len * @sizeOf(Token));
    defer view.deinit();
    const tokens = try gpa.alloc(Token, len);
    _ = view.value.copyBytes(std.mem.sliceAsBytes(tokens));
    return tokens;
}

// Anew each time, as memory that grows moves.
fn memory(language: *Language, at: u32, len: usize) !js.Object {
    const own = try language.exports.get(js.Object, "memory");
    defer own.deinit();
    const buffer = try own.get(js.Object, "buffer");
    defer buffer.deinit();
    const array = try js.global.get(js.Object, "Uint8Array");
    defer array.deinit();
    return array.new(.{ buffer, at, len });
}

fn isPacked(bytes: js.Object) !bool {
    const array = try js.global.get(js.Object, "Uint8Array");
    defer array.deinit();
    if (try bytes.get(usize, "byteLength") < 2) return error.NotLoaded;
    const view = try array.new(.{ bytes, 0, 2 });
    defer view.deinit();
    var first: [2]u8 = undefined;
    _ = view.value.copyBytes(&first);
    return std.mem.eql(u8, &first, "\x1f\x8b");
}

fn unpack(bytes: js.Object) !js.Object {
    const blobs = try js.global.get(js.Object, "Blob");
    defer blobs.deinit();
    const blob = try blobs.new(.{.{bytes}});
    defer blob.deinit();
    const stream = try blob.call(js.Object, "stream", .{});
    defer stream.deinit();
    const unpackers = try js.global.get(js.Object, "DecompressionStream");
    defer unpackers.deinit();
    const unpacker = try unpackers.new(.{js.string("gzip")});
    defer unpacker.deinit();
    const out = try stream.call(js.Object, "pipeThrough", .{unpacker});
    defer out.deinit();
    const responses = try js.global.get(js.Object, "Response");
    defer responses.deinit();
    const response = try responses.new(.{out});
    defer response.deinit();
    return response.call(js.Object, "arrayBuffer", .{});
}
