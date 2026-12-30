/// Reads the parts of a reply from chunks cut anywhere. They are written as `zx.Ai.ui` and the AI SDK do.
const Parts = @This();

const std = @import("std");
const chat = @import("types.zig");

unread: std.ArrayList(u8) = .empty,
start: usize = 0,

pub const Part = union(enum) {
    text: []const u8,
    source: chat.Source,
    file: chat.File,
    // The reason, for the console.
    failed: []const u8,
    done,

    pub fn write(part: Part, w: *std.Io.Writer) !void {
        switch (part) {
            .text => |text| try event(w, .{ .type = "text-delta", .id = "text-0", .delta = text }),
            .source => |source| try event(w, .{ .type = "source-url", .sourceId = source.url, .url = source.url, .title = source.title }),
            .file => |file| try event(w, .{ .type = "file", .filename = file.name, .mediaType = file.type, .url = file.url }),
            .failed => |reason| try event(w, .{ .type = "error", .errorText = reason }),
            .done => try w.writeAll("data: [DONE]\n\n"),
        }
    }

    fn event(w: *std.Io.Writer, value: anytype) !void {
        try w.print("data: {f}\n\n", .{std.json.fmt(value, .{})});
    }
};

pub fn deinit(parts: *Parts, allocator: std.mem.Allocator) void {
    parts.unread.deinit(allocator);
}

pub fn push(parts: *Parts, allocator: std.mem.Allocator, bytes: []const u8) !void {
    const left = parts.unread.items.len - parts.start;
    @memmove(parts.unread.items[0..left], parts.unread.items[parts.start..]);
    parts.unread.items.len = left;
    parts.start = 0;
    try parts.unread.appendSlice(allocator, bytes);
}

// The next part that has arrived whole, copied to `arena`. Kinds not known here are skipped.
pub fn next(parts: *Parts, arena: std.mem.Allocator) ?Part {
    while (std.mem.findScalarPos(u8, parts.unread.items, parts.start, '\n')) |end| {
        const line = parts.unread.items[parts.start..end];
        parts.start = end + 1;
        if (read(arena, std.mem.trimEnd(u8, line, "\r"))) |part| return part;
    }
    return null;
}

fn read(arena: std.mem.Allocator, line: []const u8) ?Part {
    const data = std.mem.cutPrefix(u8, line, "data:") orelse return null;
    if (std.mem.eql(u8, std.mem.trim(u8, data, " "), "[DONE]")) return .done;
    const Kind = enum { @"text-delta", @"source-url", file, @"error" };
    const wire = std.json.parseFromSliceLeaky(struct {
        type: []const u8,
        delta: []const u8 = "",
        url: []const u8 = "",
        title: ?[]const u8 = null,
        filename: ?[]const u8 = null,
        mediaType: []const u8 = "",
        errorText: []const u8 = "",
    }, arena, data, .{ .ignore_unknown_fields = true, .allocate = .alloc_always }) catch return null;
    return switch (std.meta.stringToEnum(Kind, wire.type) orelse return null) {
        .@"text-delta" => .{ .text = wire.delta },
        .@"source-url" => .{ .source = .{ .url = wire.url, .title = wire.title orelse "" } },
        .file => .{ .file = .{ .name = wire.filename orelse "", .type = wire.mediaType, .url = wire.url } },
        .@"error" => .{ .failed = wire.errorText },
    };
}

test Parts {
    const text =
        "data: {\"type\":\"start\"}\n\ndata: {\"type\":\"source-url\",\"sourceId\":\"1\",\"url\":\"https://a.b\",\"title\":\"A\"}\r\n\r\n" ++
        "data: {\"type\":\"text-delta\",\"id\":\"0\",\"delta\":\"Hé\"}\n\ndata: {\"type\":\"text-delta\",\"id\":\"0\",\"delta\":\"llo\"}\n\n" ++
        "data: {\"type\":\"error\",\"errorText\":\"Busy\"}\n\ndata: [DONE]\n\n";
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    for (1..text.len + 1) |size| {
        var parts: Parts = .{};
        defer parts.deinit(std.testing.allocator);
        var said: std.ArrayList(u8) = .empty;
        var chunks = std.mem.window(u8, text, size, size);
        while (chunks.next()) |chunk| {
            try parts.push(std.testing.allocator, chunk);
            while (parts.next(arena.allocator())) |part| switch (part) {
                .text => |delta| try said.appendSlice(arena.allocator(), delta),
                .source => |source| try said.appendSlice(arena.allocator(), source.title),
                .failed => |reason| try said.appendSlice(arena.allocator(), reason),
                .done => try said.appendSlice(arena.allocator(), "!"),
                .file => unreachable,
            };
        }
        try std.testing.expectEqualStrings("AHélloBusy!", said.items);
    }
}

test Part {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const given: []const Part = &.{
        .{ .text = "a\n\"b\" é" },
        .{ .source = .{ .url = "https://a.b", .title = "A" } },
        .{ .file = .{ .name = "p", .type = "image/png", .url = "data:image/png;base64,/9g=" } },
        .{ .failed = "Busy" },
        .done,
    };
    var out: std.Io.Writer.Allocating = .init(arena.allocator());
    for (given) |part| try part.write(&out.writer);
    var parts: Parts = .{};
    try parts.push(arena.allocator(), out.written());
    for (given) |part| try std.testing.expectEqualDeep(part, parts.next(arena.allocator()).?);
    try std.testing.expectEqual(null, parts.next(arena.allocator()));
}
