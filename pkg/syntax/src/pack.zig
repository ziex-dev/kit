//! Packs a file with gzip: pack <in> <out>

const std = @import("std");

const flate = std.compress.flate;

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const cwd: std.Io.Dir = .cwd();
    var out: std.Io.Writer.Allocating = try .initCapacity(arena, 64 * 1024);
    var pack: flate.Compress = try .init(&out.writer, try arena.alloc(u8, flate.max_window_len), .gzip, .best);
    try pack.writer.writeAll(try cwd.readFileAlloc(init.io, args[1], arena, .unlimited));
    try pack.finish();
    try cwd.writeFile(init.io, .{ .sub_path = args[2], .data = out.written() });
}
