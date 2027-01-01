const std = @import("std");
const zx = @import("zx");
const Part = @import("Parts.zig").Part;

/// Streams a model's reply to `kit.Chat`, and takes ownership of the stream. `to` is the
/// `zx.Route.Socket`, or a `zx.Route` with `.rendering = .streamed` for `transport={.fetch}`.
pub fn respond(to: anytype, opened: anyerror!*zx.Ai.Stream) !void {
    const stream = opened catch |err| return send(to, .{ .failed = @errorName(err) });
    defer stream.deinit();
    while (stream.next() catch |err| return send(to, .{ .failed = @errorName(err) })) |event| switch (event) {
        .text => |delta| try send(to, .{ .text = delta }),
        .image => |image| if (!image.partial) {
            const url = try to.allocator.print("data:{s};base64,{s}", .{ image.media_type, image.base64 });
            defer to.allocator.free(url);
            try send(to, .{ .file = .{ .name = "Picture", .type = image.media_type, .url = url } });
        },
    };
    try send(to, .done);
}

/// One piece of a reply. End it with `.done`, or with `.failed`.
pub fn send(to: anytype, part: Part) !void {
    var out: std.Io.Writer.Allocating = .init(to.allocator);
    defer out.deinit();
    try part.write(&out.writer);
    if (@TypeOf(to) == zx.Route.Socket) return to.send(.{ .text = out.written() });
    for (zx.Ai.ui.headers) |header| to.response.headers.set(header.name, header.value);
    try to.response.write(out.written());
}
