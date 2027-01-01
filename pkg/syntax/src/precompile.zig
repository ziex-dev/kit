//! Writes a grammar's queries as C: precompile <out.c> <query.c> <highlights.scm>... [--injections <injections.scm>...]

const std = @import("std");

const symbol: [:0]const u8 = @import("options").symbol ++ "";

const Language = opaque {};
const language = @extern(*const fn () callconv(.c) *const Language, .{ .name = "tree_sitter_" ++ symbol });

extern fn precompile_open(path: [*:0]const u8) void;
extern fn precompile_text(text: [*]const u8, len: usize) void;
extern fn precompile_query(grammar: [*:0]const u8, kind: [*:0]const u8, language: *const Language, source: [*]const u8, len: u32) void;
extern fn precompile_close() void;

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const cwd: std.Io.Dir = .cwd();
    precompile_open(args[1].ptr);
    const types = structs(try cwd.readFileAlloc(init.io, args[2], arena, .unlimited)) orelse return error.NoTSQuery;
    precompile_text(types.ptr, types.len);
    const queries = args[3..];
    const end = for (queries, 0..) |arg, i| {
        if (std.mem.eql(u8, arg, "--injections")) break i;
    } else queries.len;
    try write(init.io, arena, "highlights", queries[0..end]);
    if (end < queries.len) try write(init.io, arena, "injections", queries[end + 1 ..]);
    precompile_close();
}

fn write(io: std.Io, arena: std.mem.Allocator, kind: [:0]const u8, paths: []const [:0]const u8) !void {
    var source: std.ArrayList(u8) = .empty;
    for (paths) |path| try source.appendSlice(arena, try std.Io.Dir.cwd().readFileAlloc(io, path, arena, .unlimited));
    precompile_query(symbol, kind, language(), source.items.ptr, @intCast(source.items.len));
}

/// `query.c` up to the end of `struct TSQuery`: includes and types only.
fn structs(source: []const u8) ?[]const u8 {
    const start = std.mem.find(u8, source, "\nstruct TSQuery {") orelse return null;
    const end = "\n};\n";
    return source[0 .. (std.mem.findPos(u8, source, start, end) orelse return null) + end.len];
}
