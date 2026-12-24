const std = @import("std");

const Markup = std.StringArrayHashMapUnmanaged([]const u8);
const Meta = struct { aliases: []const struct { name: []const u8 } = &.{} };

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);

    var dir = try std.Io.Dir.cwd().openDir(init.io, args[1], .{ .iterate = true });
    defer dir.close(init.io);

    var icons: Markup = .empty;
    var it = dir.iterate();
    while (try it.next(init.io)) |entry| {
        const name = std.mem.cutSuffix(u8, entry.name, ".svg") orelse continue;
        const svg = try dir.readFileAlloc(init.io, entry.name, arena, .unlimited);
        try icons.put(arena, try identifier(arena, name), try markup(arena, svg));
    }

    var aliases: Markup = .empty;
    for (icons.keys(), icons.values()) |name, body| {
        const path = try std.fmt.allocPrint(arena, "{s}.json", .{name});
        std.mem.replaceScalar(u8, path, '_', '-');
        const json = try dir.readFileAlloc(init.io, path, arena, .unlimited);
        const meta = try std.json.parseFromSliceLeaky(Meta, arena, json, .{ .ignore_unknown_fields = true });
        for (meta.aliases) |alias| {
            const id = try identifier(arena, alias.name);
            if (!icons.contains(id)) try aliases.put(arena, id, body);
        }
    }
    for (aliases.keys(), aliases.values()) |name, body| try icons.put(arena, name, body);
    icons.sort(ByName{ .names = icons.keys() });

    var out: std.Io.Writer.Allocating = .init(arena);
    for (icons.keys(), icons.values()) |name, body| {
        try out.writer.print("pub const {f} = \"{f}\";\n", .{ std.zig.fmtId(name), std.zig.fmtString(body) });
    }
    try std.Io.Dir.cwd().writeFile(init.io, .{ .sub_path = args[2], .data = out.written() });
}

const ByName = struct {
    names: []const []const u8,

    pub fn lessThan(by: ByName, a: usize, b: usize) bool {
        return std.mem.lessThan(u8, by.names[a], by.names[b]);
    }
};

fn identifier(arena: std.mem.Allocator, name: []const u8) ![]const u8 {
    const id = try arena.dupe(u8, name);
    std.mem.replaceScalar(u8, id, '-', '_');
    return id;
}

fn markup(arena: std.mem.Allocator, svg: []const u8) ![]const u8 {
    const start = (std.mem.indexOfScalar(u8, svg, '>') orelse return error.InvalidSvg) + 1;
    const end = std.mem.lastIndexOf(u8, svg, "</svg>") orelse return error.InvalidSvg;
    var body: std.ArrayList(u8) = .empty;
    var lines = std.mem.tokenizeScalar(u8, svg[start..end], '\n');
    while (lines.next()) |line| try body.appendSlice(arena, std.mem.trim(u8, line, " \r"));
    return body.items;
}
