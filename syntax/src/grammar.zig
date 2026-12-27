// One tree-sitter grammar with its highlight query.
// A trap says as much as a message nobody reads, and keeps the file small.
pub const panic = std.debug.no_panic;

comptime {
    Module.install(paint);
}

const options = @import("options");
const query_source: []const u8 = @embedFile("query");
const language = @extern(*const fn () callconv(.c) *const c.Language, .{ .name = "tree_sitter_" ++ options.symbol });

const State = struct { parser: *c.Parser, query: *c.Query, cursor: *c.Cursor, capture_kinds: []?Kind };
var state: ?State = null;

// Why the query didn't compile, for the tests: the error and where it is.
var query_error: [2]u32 = .{ 0, 0 };

fn load() !State {
    if (state) |ready| return ready;
    const parser = c.ts_parser_new() orelse return error.OutOfMemory;
    if (!c.ts_parser_set_language(parser, language())) return error.IncompatibleGrammar;
    const query = c.ts_query_new(language(), query_source.ptr, query_source.len, &query_error[1], &query_error[0]) orelse return error.InvalidQuery;
    const cursor = c.ts_query_cursor_new() orelse return error.OutOfMemory;
    const capture_kinds = try Module.allocator.alloc(?Kind, c.ts_query_capture_count(query));
    for (capture_kinds, 0..) |*kind, i| {
        var len: u32 = 0;
        const name = c.ts_query_capture_name_for_id(query, @intCast(i), &len);
        kind.* = Kind.of(name[0..len]);
    }
    state = .{ .parser = parser, .query = query, .cursor = cursor, .capture_kinds = capture_kinds };
    return state.?;
}

fn paint(source: []const u8, kinds: []Kind) !void {
    const s = try load();
    const tree = c.ts_parser_parse_string(s.parser, null, source.ptr, @intCast(source.len)) orelse return error.ParseFailed;
    defer c.ts_tree_delete(tree);
    c.ts_query_cursor_exec(s.cursor, s.query, c.ts_tree_root_node(tree));

    var last: struct { start: u32 = 0, end: u32 = 0, kind: Kind = .plain } = .{};
    var match: c.Match = undefined;
    var index: u32 = 0;
    // Captures come outer before inner, and in the query's order on the same node.
    while (c.ts_query_cursor_next_capture(s.cursor, &match, &index)) {
        const capture = match.captures[index];
        const kind = s.capture_kinds[capture.index] orelse continue;
        const start = c.ts_node_start_byte(capture.node);
        const end = @min(c.ts_node_end_byte(capture.node), source.len);
        if (start >= end) continue;
        // Some queries end with a catch-all for identifiers.
        if (kind == .plain and last.kind != .plain and start == last.start and end == last.end) continue;
        if (!holds(s.query, match, source)) continue;
        @memset(kinds[start..end], kind);
        last = .{ .start = start, .end = end, .kind = kind };
    }
}

fn holds(query: *const c.Query, match: c.Match, source: []const u8) bool {
    var count: u32 = 0;
    const steps = (c.ts_query_predicates_for_pattern(query, match.pattern_index, &count) orelse return true)[0..count];
    var from: usize = 0;
    for (steps, 0..) |step, i| {
        if (step.type != .done) continue;
        defer from = i + 1;
        if (i > from and !passes(query, match, source, steps[from..i])) return false;
    }
    return true;
}

fn passes(query: *const c.Query, match: c.Match, source: []const u8, predicate: []const c.Step) bool {
    const Name = enum { @"eq?", @"not-eq?", @"match?", @"not-match?", @"any-of?", @"not-any-of?" };
    // `set!`, `is-not?` and others say nothing about the text.
    const name = std.meta.stringToEnum(Name, string(query, predicate[0].value_id)) orelse return true;
    if (predicate.len < 3 or predicate[1].type != .capture) return true;
    for (match.captures[0..match.capture_count]) |capture| {
        if (capture.index != predicate[1].value_id) continue;
        const text = textOf(capture.node, source);
        const found = switch (name) {
            .@"match?", .@"not-match?" => (Pattern{ .text = string(query, predicate[2].value_id) }).matches(text),
            else => for (predicate[2..]) |step| {
                if (std.mem.eql(u8, text, valueOf(query, match, source, step))) break true;
            } else false,
        };
        const wanted = switch (name) {
            .@"eq?", .@"match?", .@"any-of?" => true,
            .@"not-eq?", .@"not-match?", .@"not-any-of?" => false,
        };
        if (found != wanted) return false;
    }
    return true;
}

fn valueOf(query: *const c.Query, match: c.Match, source: []const u8, step: c.Step) []const u8 {
    if (step.type == .string) return string(query, step.value_id);
    for (match.captures[0..match.capture_count]) |capture| {
        if (capture.index == step.value_id) return textOf(capture.node, source);
    }
    return "";
}

fn textOf(node: c.Node, source: []const u8) []const u8 {
    const end = @min(c.ts_node_end_byte(node), source.len);
    return source[@min(c.ts_node_start_byte(node), end)..end];
}

fn string(query: *const c.Query, id: u32) []const u8 {
    var len: u32 = 0;
    return c.ts_query_string_value_for_id(query, id, &len)[0..len];
}

const c = struct {
    const Language = opaque {};
    const Parser = opaque {};
    const Tree = opaque {};
    const Query = opaque {};
    const Cursor = opaque {};
    const Node = extern struct { context: [4]u32, id: ?*const anyopaque, tree: ?*const Tree };
    const Capture = extern struct { node: Node, index: u32 };
    const Match = extern struct { id: u32, pattern_index: u16, capture_count: u16, captures: [*]const Capture };
    const Step = extern struct { type: enum(c_uint) { done, capture, string }, value_id: u32 };

    extern fn ts_parser_new() ?*Parser;
    extern fn ts_parser_set_language(*Parser, *const Language) bool;
    extern fn ts_parser_parse_string(*Parser, ?*const Tree, [*]const u8, u32) ?*Tree;
    extern fn ts_tree_delete(*Tree) void;
    extern fn ts_tree_root_node(*const Tree) Node;
    extern fn ts_node_start_byte(Node) u32;
    extern fn ts_node_end_byte(Node) u32;
    extern fn ts_query_new(*const Language, [*]const u8, u32, *u32, *u32) ?*Query;
    extern fn ts_query_capture_count(*const Query) u32;
    extern fn ts_query_capture_name_for_id(*const Query, u32, *u32) [*]const u8;
    extern fn ts_query_string_value_for_id(*const Query, u32, *u32) [*]const u8;
    extern fn ts_query_predicates_for_pattern(*const Query, u32, *u32) ?[*]const Step;
    extern fn ts_query_cursor_new() ?*Cursor;
    extern fn ts_query_cursor_exec(*Cursor, *const Query, Node) void;
    extern fn ts_query_cursor_next_capture(*Cursor, *Match, *u32) bool;
};

const std = @import("std");
const Module = @import("Module.zig");
const Pattern = @import("Pattern.zig");
const Kind = @import("Kind.zig").Kind;
