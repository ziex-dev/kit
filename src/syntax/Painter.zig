/// Colors the code in every `[data-syntax]` element with the CSS Custom Highlight API, which adds
/// no elements. Browsers without it show plain code.
const Painter = @This();

const std = @import("std");
const zx = @import("zx");
const css = @import("../css.zig");
const languages = @import("languages.zig");
const Text = @import("Text.zig");
const js = zx.client.js;

// What languages report, in this order after `plain`. `syntax/src/Kind.zig` has the same list.
pub const kinds: []const []const u8 = &.{
    "comment",  "keyword", "string",    "number",      "constant", "type",    "function",
    "property", "tag",     "attribute", "punctuation", "inserted", "deleted",
};

// Longer code would keep the page waiting.
const max_size = 256 * 1024;

var registry: js.Object = undefined;
var highlights: [kinds.len]js.Object = undefined;
var static_range: js.Object = undefined;
var intersection: js.Object = undefined;
var loaded: [languages.all.len]Language = @splat(.{});
var blocks: std.AutoArrayHashMapUnmanaged(u32, *Block) = .empty;
var last_id: u32 = 0;
var is_started = false;
var is_waiting = false;
// Between two rounds, longer when they take long.
var pause: f64 = 40;

pub fn start() void {
    if (is_started) return;
    is_started = true;
    if (languages.all.len > 0) setUp() catch |err| std.log.err("code stays plain: {t}", .{err});
}

fn setUp() !void {
    const css_object = try js.global.get(js.Object, "CSS");
    defer css_object.deinit();
    registry = try css_object.get(?js.Object, "highlights") orelse return;

    const highlight = try js.global.get(js.Object, "Highlight");
    defer highlight.deinit();
    for (&highlights) |*one| one.* = try highlight.new(.{});
    try register();
    static_range = try js.global.get(js.Object, "StaticRange");

    const intersections = try js.global.get(js.Object, "IntersectionObserver");
    defer intersections.deinit();
    intersection = try intersections.new(.{ js.Callback.fromFn(onSeen, .{}), .{ .rootMargin = js.string("300px") } });

    const mutations = try js.global.get(js.Object, "MutationObserver");
    defer mutations.deinit();
    const mutation = try mutations.new(.{js.Callback.fromFn(onChange, .{})});
    const document = try js.global.get(js.Object, "document");
    defer document.deinit();
    try mutation.call(void, "observe", .{ document, .{
        .childList = true,
        .subtree = true,
        .characterData = true,
        .attributeFilter = .{ js.string("data-syntax"), js.string("data-line"), js.string("data-side") },
    } });
    try find();
}

fn register() !void {
    inline for (kinds, highlights) |kind, one| try registry.call(void, "set", .{ js.string(css.prefix ++ "syntax-" ++ kind), one });
}

// Observing an element again does nothing.
fn find() !void {
    const document = try js.global.get(js.Object, "document");
    defer document.deinit();
    const found = try document.call(js.Object, "querySelectorAll", .{js.string("[data-syntax]")});
    defer found.deinit();
    for (0..found.value.len()) |i| {
        const element = found.value.at(i);
        defer element.deinit();
        try intersection.call(void, "observe", .{element});
    }
}

fn onSeen(args: []const js.Value) void {
    for (0..args[0].len()) |i| {
        const entry: js.Object = .{ .value = args[0].at(i) };
        defer entry.deinit();
        seen(entry) catch |err| std.log.err("couldn't color code: {t}", .{err});
    }
}

fn seen(entry: js.Object) !void {
    const is_visible = try entry.get(bool, "isIntersecting");
    const element = try entry.get(js.Object, "target");
    defer element.deinit();
    const block = blockOf(element) orelse block: {
        if (!is_visible) return;
        break :block try Block.create(element);
    };
    block.is_visible = is_visible;
    block.paint();
}

const id_property = "_kitSyntax";

fn blockOf(element: js.Object) ?*Block {
    const id = element.get(u32, id_property) catch return null;
    return blocks.get(id);
}

fn onChange(args: []const js.Value) void {
    for (0..args[0].len()) |i| {
        const record: js.Object = .{ .value = args[0].at(i) };
        defer record.deinit();
        note(record) catch continue;
    }
    if (is_waiting) return;
    is_waiting = true;
    js.global.call(void, "setTimeout", .{ js.Callback.fromFn(onRound, .{ .once = true }), pause }) catch {
        is_waiting = false;
    };
}

fn note(record: js.Object) !void {
    if (blocks.count() == 0) return;
    const target = try record.get(js.Object, "target");
    defer target.deinit();
    const is_element = try target.get(u32, "nodeType") == 1;
    const nearest: js.Object = if (is_element) .{ .value = target.value.dup() } else try target.get(?js.Object, "parentElement") orelse return;
    defer nearest.deinit();
    const element = try nearest.call(?js.Object, "closest", .{js.string("[data-syntax]")}) orelse return;
    defer element.deinit();
    if (blockOf(element)) |block| block.is_changed = true;
}

fn onRound(_: []const js.Value) void {
    is_waiting = false;
    const began = now();
    find() catch {};
    var i = blocks.count();
    while (i > 0) {
        i -= 1;
        const block = blocks.values()[i];
        if (block.element.get(bool, "isConnected") catch false) block.paint() else {
            blocks.swapRemoveAt(i);
            block.destroy();
        }
    }
    pause = std.math.clamp((now() - began) * 4, 40, 1000);
}

fn now() f64 {
    const performance = js.global.get(js.Object, "performance") catch return 0;
    defer performance.deinit();
    return performance.call(f64, "now", .{}) catch 0;
}

const Block = struct {
    element: js.Object,
    is_visible: bool = false,
    is_changed: bool = true,
    // Text nodes, and the colored ranges in them.
    nodes: std.ArrayList(js.Object) = .empty,
    pieces: std.ArrayList(Text.Piece) = .empty,
    ranges: std.ArrayList(js.Object) = .empty,

    fn create(element: js.Object) !*Block {
        const block = try zx.allocator.create(Block);
        errdefer zx.allocator.destroy(block);
        last_id += 1;
        try element.set(id_property, last_id);
        try blocks.put(zx.allocator, last_id, block);
        block.* = .{ .element = .{ .value = element.value.dup() } };
        return block;
    }

    fn destroy(block: *Block) void {
        block.clear(0);
        for (block.nodes.items) |node| node.deinit();
        block.nodes.deinit(zx.allocator);
        block.pieces.deinit(zx.allocator);
        block.ranges.deinit(zx.allocator);
        block.element.deinit();
        zx.allocator.destroy(block);
    }

    fn paint(block: *Block) void {
        if (!block.is_visible or !block.is_changed) return;
        block.repaint() catch |err| {
            std.log.err("couldn't color code: {t}", .{err});
            block.clear(0);
            block.is_changed = false;
        };
    }

    fn repaint(block: *Block) !void {
        var arena: std.heap.ArenaAllocator = .init(zx.allocator);
        defer arena.deinit();
        const gpa = arena.allocator();

        const name = try block.element.callAlloc(js.String, gpa, "getAttribute", .{js.string("data-syntax")});
        const language: ?*Language = if (languages.find(name)) |i| &loaded[i] else null;
        if (language) |one| switch (one.state) {
            .ready, .failed => {},
            // It paints once it has loaded.
            .idle => return one.load(),
            .loading => return,
        };
        block.is_changed = false;

        var nodes: std.ArrayList(js.Object) = .empty;
        defer for (nodes.items) |node| node.deinit();
        var pieces: std.ArrayList(Text.Piece) = .empty;
        if (language) |one| if (one.state == .ready) {
            const texts = try read(block.element, gpa, &nodes);
            for (texts) |text| {
                if (text.source.items.len == 0 or text.source.items.len > max_size) continue;
                const tokens = one.highlight(gpa, text.source.items) catch |err| {
                    one.fail(err);
                    break;
                };
                try text.split(gpa, tokens, &pieces);
            }
        };
        try block.show(&nodes, pieces.items);
    }

    // Keeps the ranges that are still right, so code that is being written only gets the new ones.
    fn show(block: *Block, nodes: *std.ArrayList(js.Object), pieces: []const Text.Piece) !void {
        var kept: usize = 0;
        var node: ?u32 = null;
        for (pieces, 0..) |piece, i| {
            if (i >= block.pieces.items.len or !std.meta.eql(piece, block.pieces.items[i])) break;
            if (piece.node != node) {
                if (piece.node >= block.nodes.items.len) break;
                if (!try nodes.items[piece.node].call(bool, "isSameNode", .{block.nodes.items[piece.node]})) break;
                node = piece.node;
            }
            kept += 1;
        }
        const is_same = kept == pieces.len and kept == block.pieces.items.len;
        block.clear(kept);
        for (pieces[kept..]) |piece| {
            const container = nodes.items[piece.node];
            const range = try static_range.new(.{.{ .startContainer = container, .startOffset = piece.start, .endContainer = container, .endOffset = piece.end }});
            errdefer range.deinit();
            try block.pieces.ensureUnusedCapacity(zx.allocator, 1);
            try block.ranges.ensureUnusedCapacity(zx.allocator, 1);
            try highlights[piece.kind - 1].call(void, "add", .{range});
            block.pieces.appendAssumeCapacity(piece);
            block.ranges.appendAssumeCapacity(range);
        }
        try block.nodes.ensureTotalCapacity(zx.allocator, nodes.items.len);
        for (block.nodes.items) |old| old.deinit();
        block.nodes.clearRetainingCapacity();
        block.nodes.appendSliceAssumeCapacity(nodes.items);
        nodes.clearRetainingCapacity();
        // Chrome doesn't draw new ranges until something else changes.
        if (!is_same) try register();
    }

    fn clear(block: *Block, from: usize) void {
        for (block.pieces.items[from..], block.ranges.items[from..]) |piece, range| {
            highlights[piece.kind - 1].call(void, "delete", .{range}) catch {};
            range.deinit();
        }
        block.pieces.shrinkRetainingCapacity(from);
        block.ranges.shrinkRetainingCapacity(from);
    }
};

// A diff has two texts: the new code, and the old code, of which only its own lines are colored.
fn read(element: js.Object, gpa: std.mem.Allocator, nodes: *std.ArrayList(js.Object)) ![]Text {
    const lines = try element.call(js.Object, "querySelectorAll", .{js.string("[data-line]")});
    defer lines.deinit();
    const count = lines.value.len();
    const texts = try gpa.alloc(Text, if (count == 0) 1 else 2);
    @memset(texts, .{});
    if (count == 0) try readNodes(element, gpa, nodes, texts, &.{true});
    for (0..count) |i| {
        const line: js.Object = .{ .value = lines.value.at(i) };
        defer line.deinit();
        const name = try line.callAlloc(?js.String, gpa, "getAttribute", .{js.string("data-side")});
        const side = std.meta.stringToEnum(Side, name orelse "") orelse .both;
        switch (side) {
            .new => try readNodes(line, gpa, nodes, texts[0..1], &.{true}),
            .old => try readNodes(line, gpa, nodes, texts[1..2], &.{true}),
            .both => try readNodes(line, gpa, nodes, texts, &.{ true, false }),
        }
        if (side != .old) try texts[0].endLine(gpa);
        if (side != .new) try texts[1].endLine(gpa);
    }
    // Without old lines there is nothing to color in it.
    for (texts[texts.len - 1].parts.items) |part| if (part.paints) return texts;
    return texts[0..1];
}

const Side = enum { old, new, both };

fn readNodes(element: js.Object, gpa: std.mem.Allocator, nodes: *std.ArrayList(js.Object), texts: []Text, paints: []const bool) !void {
    const document = try js.global.get(js.Object, "document");
    defer document.deinit();
    const only_text = 4;
    const walker = try document.call(js.Object, "createTreeWalker", .{ element, only_text });
    defer walker.deinit();
    while (try walker.call(?js.Object, "nextNode", .{})) |node| {
        const code = node.getAlloc(js.String, gpa, "data") catch |err| {
            node.deinit();
            return err;
        };
        try nodes.append(gpa, node);
        for (texts, paints) |*text, paint| try text.append(gpa, @intCast(nodes.items.len - 1), code, paint);
    }
}

const Language = struct {
    state: enum { idle, loading, ready, failed } = .idle,
    step: enum { response, bytes, unpacked, instance } = .response,
    arrived: js.Callback = .{ .id = 0 },
    broke: js.Callback = .{ .id = 0 },
    exports: js.Object = .{ .value = .undefined },

    fn file(language: *const Language) []const u8 {
        return languages.all[language - &loaded[0]].file;
    }

    fn load(language: *Language) void {
        language.state = .loading;
        language.arrived = .bind(language, onStep, .{});
        language.broke = .bind(language, onError, .{});
        language.fetch() catch |err| language.fail(err);
    }

    fn fetch(language: *Language) !void {
        const base = std.mem.trimEnd(u8, zx.App.base_path orelse "", "/");
        const url = try zx.allocator.print("{s}/assets/syntax/{s}", .{ base, language.file() });
        defer zx.allocator.free(url);
        try language.wait(try js.global.call(js.Object, "fetch", .{js.string(url)}));
    }

    fn wait(language: *Language, promise: js.Object) !void {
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
                try language.wait(try result.call(js.Object, "arrayBuffer", .{}));
            },
            .bytes => {
                // Servers may have unpacked it already.
                if (!try isPacked(result)) return language.start(result);
                language.step = .unpacked;
                try language.wait(try unpack(result));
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
                language.end(.ready);
                for (blocks.values()) |block| block.paint();
            },
        }
    }

    fn start(language: *Language, bytes: js.Object) !void {
        const web_assembly = try js.global.get(js.Object, "WebAssembly");
        defer web_assembly.deinit();
        language.step = .instance;
        try language.wait(try web_assembly.call(js.Object, "instantiate", .{ bytes, .{} }));
    }

    fn end(language: *Language, state: @FieldType(Language, "state")) void {
        language.state = state;
        language.arrived.release();
        language.broke.release();
    }

    fn fail(language: *Language, err: anyerror) void {
        if (language.state == .failed) return;
        std.log.err("no colors from {s}: {t}", .{ language.file(), err });
        language.end(.failed);
    }

    fn highlight(language: *Language, gpa: std.mem.Allocator, source: []const u8) ![]const Text.Token {
        const at = try language.exports.call(u32, "alloc", .{source.len});
        if (at == 0) return error.OutOfMemory;
        {
            const view = try language.memory(at, source.len);
            defer view.deinit();
            try view.call(void, "set", .{js.bytes(source)});
        }
        const count = try language.exports.call(u32, "highlight", .{source.len});
        if (count > source.len) return error.InvalidTokens;
        const tokens = try gpa.alloc(Text.Token, count);
        const view = try language.memory(try language.exports.call(u32, "tokens", .{}), count * @sizeOf(Text.Token));
        defer view.deinit();
        _ = view.value.copyBytes(std.mem.sliceAsBytes(tokens));
        for (tokens) |token| if (token.kind == 0 or token.kind > kinds.len) return error.InvalidTokens;
        return tokens;
    }

    // Anew each time, as memory that grows moves.
    fn memory(language: *Language, at: u32, len: usize) !js.Object {
        const all = try language.exports.get(js.Object, "memory");
        defer all.deinit();
        const buffer = try all.get(js.Object, "buffer");
        defer buffer.deinit();
        const array = try js.global.get(js.Object, "Uint8Array");
        defer array.deinit();
        return array.new(.{ buffer, at, len });
    }
};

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
