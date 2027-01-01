const std = @import("std");
const zx = @import("zx");

pub fn render(arena: std.mem.Allocator, component: zx.Component) ![]const u8 {
    var out: std.Io.Writer.Allocating = .init(arena);
    try out.writer.writeAll("<!doctype html>");
    try component.render(&out.writer, .{});
    return out.written();
}
