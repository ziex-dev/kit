/// A tree-sitter language and its queries.
const Grammar = @This();

const std = @import("std");
const c = @import("c.zig");
const Query = @import("Query.zig");

arena: std.heap.ArenaAllocator,
parser: *c.Parser,
cursor: *c.QueryCursor,
highlights: Query,
injections: ?Query,

const Language = *const fn () callconv(.c) *const c.Language;
const Raw = *const fn () callconv(.c) *const c.Query;

pub const Source = struct {
    language: Language,
    highlights: Raw,
    injections: ?Raw,

    pub fn of(comptime symbol: []const u8, comptime has_injections: bool) Source {
        return .{
            .language = @extern(Language, .{ .name = "tree_sitter_" ++ symbol }),
            .highlights = @extern(Raw, .{ .name = "kit_query_" ++ symbol ++ "_highlights" }),
            .injections = if (has_injections) @extern(Raw, .{ .name = "kit_query_" ++ symbol ++ "_injections" }) else null,
        };
    }
};

pub fn init(gpa: std.mem.Allocator, source: Source) !Grammar {
    var arena: std.heap.ArenaAllocator = .init(gpa);
    errdefer arena.deinit();
    const parser = c.ts_parser_new() orelse return error.OutOfMemory;
    errdefer c.ts_parser_delete(parser);
    if (!c.ts_parser_set_language(parser, source.language())) return error.IncompatibleGrammar;
    const highlights: Query = try .init(arena.allocator(), source.highlights());
    const injections: ?Query = if (source.injections) |raw| try .init(arena.allocator(), raw()) else null;
    const cursor = c.ts_query_cursor_new() orelse return error.OutOfMemory;
    return .{ .arena = arena, .parser = parser, .cursor = cursor, .highlights = highlights, .injections = injections };
}

pub fn deinit(grammar: *Grammar) void {
    c.ts_query_cursor_delete(grammar.cursor);
    c.ts_parser_delete(grammar.parser);
    grammar.arena.deinit();
}
