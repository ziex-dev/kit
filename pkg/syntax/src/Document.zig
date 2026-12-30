/// A text and its syntax tree, kept up with edits.
const Document = @This();

const std = @import("std");
const c = @import("c.zig");
const Grammar = @import("Language.zig");
const Kind = @import("Kind.zig").Kind;
const Query = @import("Query.zig");

gpa: std.mem.Allocator,
grammar: *const Grammar,
text: std.ArrayList(u8),
tree: ?*c.Tree = null,
// The parts in this language, or none if all of it is.
ranges: []const c.Range = &.{},
// What the last `pieces` read from the text.
names: std.ArrayList([:0]const u8) = .empty,
is_stale: bool = true,

pub const Fold = struct { first: u32, last: u32 };

// Code in another language. A piece without a name goes on with the one before it.
pub const Piece = struct { start: u32, end: u32, language: []const u8 };

pub fn init(gpa: std.mem.Allocator, grammar: *const Grammar, source: []const u8) !Document {
    var text: std.ArrayList(u8) = .empty;
    try text.appendSlice(gpa, source);
    return .{ .gpa = gpa, .grammar = grammar, .text = text };
}

pub fn deinit(document: *Document) void {
    if (document.tree) |tree| c.ts_tree_delete(tree);
    document.gpa.free(document.ranges);
    document.clearNames();
    document.names.deinit(document.gpa);
    document.text.deinit(document.gpa);
}

pub fn edit(document: *Document, from: u32, to: u32, insert: []const u8) !void {
    const start = document.point(from);
    const old_end = document.point(to);
    try document.text.replaceRange(document.gpa, from, to - from, insert);
    document.is_stale = true;
    const end = from + @as(u32, @intCast(insert.len));
    if (document.tree) |tree| c.ts_tree_edit(tree, &.{
        .start_byte = from,
        .old_end_byte = to,
        .new_end_byte = end,
        .start_point = start,
        .old_end_point = old_end,
        .new_end_point = document.point(end),
    });
}

// Only these parts, each from and to a byte, are in this language.
pub fn include(document: *Document, parts: []const [2]u32) !void {
    const ranges = try document.gpa.alloc(c.Range, parts.len);
    for (ranges, parts) |*range, part| range.* = .{
        .start_byte = part[0],
        .end_byte = part[1],
        .start_point = document.point(part[0]),
        .end_point = document.point(part[1]),
    };
    document.gpa.free(document.ranges);
    document.ranges = ranges;
    document.is_stale = true;
}

fn point(document: *const Document, at: u32) c.Point {
    const before = document.text.items[0..at];
    return .{ .row = @intCast(std.mem.countScalar(u8, before, '\n')), .column = at - document.lineStart(at) };
}

fn lineStart(document: *const Document, at: usize) u32 {
    return @intCast(if (std.mem.findScalarLast(u8, document.text.items[0..at], '\n')) |i| i + 1 else 0);
}

fn lineEnd(document: *const Document, at: usize) u32 {
    return @intCast(std.mem.findScalarPos(u8, document.text.items, at, '\n') orelse document.text.items.len);
}

fn parse(document: *Document) !*const c.Tree {
    if (!document.is_stale) return document.tree.?;
    const parser = document.grammar.parser;
    if (!c.ts_parser_set_included_ranges(parser, document.ranges.ptr, @intCast(document.ranges.len))) return error.InvalidRanges;
    const tree = c.ts_parser_parse_string(parser, document.tree, document.text.items.ptr, @intCast(document.text.items.len)) orelse return error.ParseFailed;
    if (document.tree) |old| c.ts_tree_delete(old);
    document.tree = tree;
    document.is_stale = false;
    return tree;
}

// Writes the kind of each byte from `from` on, the later over the earlier.
pub fn paint(document: *Document, from: u32, kinds: []Kind) !void {
    const tree = try document.parse();
    const source = document.text.items;
    const to = from + @as(u32, @intCast(kinds.len));
    const query = &document.grammar.highlights;
    const cursor = document.grammar.cursor;
    if (!c.ts_query_cursor_set_byte_range(cursor, from, to)) return error.InvalidRange;
    c.ts_query_cursor_exec(cursor, query.raw, c.ts_tree_root_node(tree));

    var last: struct { start: u32 = 0, end: u32 = 0 } = .{};
    var match: c.Match = undefined;
    var index: u32 = 0;
    // Captures come outer before inner, and in the query's order on the same node.
    while (c.ts_query_cursor_next_capture(cursor, &match, &index)) {
        const capture = match.captures[index];
        const style = query.styles[capture.index];
        const start = c.ts_node_start_byte(capture.node);
        const end = @min(c.ts_node_end_byte(capture.node), source.len);
        if (style == .ignore or start >= end or start >= to or end <= from) continue;
        if (!query.accepts(match, source)) continue;
        switch (style) {
            .paint => |kind| {
                // Some queries end with a catch-all for identifiers.
                const is_catch_all = (kind == .variable or kind == .plain) and query.rules[match.pattern_index].predicates.len == 0;
                if (is_catch_all and start == last.start and end == last.end) continue;
                @memset(kinds[@max(start, from) - from .. @min(end, to) - from], kind);
                if (!is_catch_all) last = .{ .start = start, .end = end };
            },
            .line_prefix => {
                var lines = document.prefixes(start, end);
                while (lines.next()) |at| for (at..at + 2) |i| {
                    if (i >= from and i < to) kinds[i - from] = .string_prefix;
                };
            },
            .ignore => unreachable,
        }
    }
}

// Where the `\\` of each line of a multiline string is.
const Prefixes = struct {
    document: *const Document,
    at: u32,
    end: u32,

    fn next(it: *Prefixes) ?u32 {
        const source = it.document.text.items;
        while (it.at < it.end) {
            const line = source[it.at..it.end];
            const found = it.at + @as(u32, @intCast(line.len - std.mem.trimStart(u8, line, " \t").len));
            it.at = it.document.lineEnd(it.at) + 1;
            if (std.mem.startsWith(u8, source[found..], "\\\\")) return found;
        }
        return null;
    }
};

fn prefixes(document: *const Document, start: u32, end: u32) Prefixes {
    return .{ .document = document, .at = start, .end = end };
}

fn clearNames(document: *Document) void {
    for (document.names.items) |name| document.gpa.free(name);
    document.names.clearRetainingCapacity();
}

fn languageOf(document: *Document, query: *const Query, match: c.Match) ![]const u8 {
    const fixed = query.rules[match.pattern_index].language;
    if (fixed.len > 0) return fixed;
    for (match.all()) |capture| {
        if (capture.index != query.language) continue;
        try document.names.ensureUnusedCapacity(document.gpa, 1);
        const name = try document.gpa.dupeSentinel(u8, Query.textOf(capture.node, document.text.items), 0);
        document.names.appendAssumeCapacity(name);
        return name;
    }
    return "";
}

// The languages' names are good until the next call.
pub fn pieces(document: *Document, gpa: std.mem.Allocator, out: *std.ArrayList(Piece)) !void {
    const tree = try document.parse();
    const query = &(document.grammar.injections orelse return);
    const cursor = document.grammar.cursor;
    if (!c.ts_query_cursor_set_byte_range(cursor, 0, std.math.maxInt(u32))) return error.InvalidRange;
    c.ts_query_cursor_exec(cursor, query.raw, c.ts_tree_root_node(tree));
    document.clearNames();
    var match: c.Match = undefined;
    while (c.ts_query_cursor_next_match(cursor, &match)) {
        if (!query.accepts(match, document.text.items)) continue;
        const language = try document.languageOf(query, match);
        if (language.len == 0) continue;
        for (match.all()) |capture| {
            if (capture.index == query.content) try document.addPiece(gpa, capture.node, language, out);
        }
    }
}

fn addPiece(document: *const Document, gpa: std.mem.Allocator, node: c.Node, language: []const u8, out: *std.ArrayList(Piece)) !void {
    const start = c.ts_node_start_byte(node);
    const end = c.ts_node_end_byte(node);
    if (start >= end) return;
    if (!isType(node, "multiline_string")) return out.append(gpa, .{ .start = start, .end = end, .language = language });
    var lines = document.prefixes(start, end);
    var name = language;
    while (lines.next()) |at| {
        const until = @min(document.lineEnd(at) + 1, @as(u32, @intCast(document.text.items.len)));
        if (at + 2 >= until) continue;
        try out.append(gpa, .{ .start = at + 2, .end = until, .language = name });
        name = "";
    }
}

fn isType(node: c.Node, name: []const u8) bool {
    return std.mem.eql(u8, std.mem.span(c.ts_node_type(node)), name);
}

// From each line that opens a bracket or element to the one before its end, and runs of comments.
pub fn folds(document: *Document, gpa: std.mem.Allocator, out: *std.ArrayList(Fold)) !void {
    const tree = try document.parse();
    const Open = struct { closer: u8, line: u32 };
    var open: std.ArrayList(Open) = .empty;
    defer open.deinit(gpa);
    var comments: ?Fold = null;
    var cursor = c.ts_tree_cursor_new(c.ts_tree_root_node(tree));
    defer c.ts_tree_cursor_delete(&cursor);
    walk: while (true) {
        const node = c.ts_tree_cursor_current_node(&cursor);
        const start = c.ts_node_start_point(node);
        const end = c.ts_node_end_point(node);
        // A node that ends with its line's `\n` ends on the next line, before its first column.
        const last = if (end.column == 0 and end.row > start.row) end.row - 1 else end.row;
        const name = std.mem.span(c.ts_node_type(node));
        var has_inside = true;
        if (c.ts_node_is_named(node)) {
            if (isType(node, "comment") or isType(node, "marginalia")) {
                has_inside = false;
                if (document.startsLine(c.ts_node_start_byte(node))) {
                    if (comments) |*run| if (start.row == run.last + 1) {
                        run.last = last;
                    } else {
                        try addFold(gpa, out, run.*);
                        run.* = .{ .first = start.row, .last = last };
                    } else comments = .{ .first = start.row, .last = last };
                }
            } else if (isType(node, "multiline_string")) {
                has_inside = false;
                try addFold(gpa, out, .{ .first = start.row, .last = last });
            } else {
                const count = c.ts_node_child_count(node);
                if (count >= 2) {
                    const closing = c.ts_node_child(node, count - 1);
                    if (std.mem.endsWith(u8, std.mem.span(c.ts_node_type(closing)), "end_tag"))
                        try addFold(gpa, out, .{ .first = start.row, .last = c.ts_node_start_point(closing).row -| 1 });
                }
            }
        } else if (name.len > 0 and !c.ts_node_is_missing(node)) switch (name[name.len - 1]) {
            '{', '[' => |bracket| try open.append(gpa, .{ .closer = bracket + 2, .line = start.row }),
            '(' => try open.append(gpa, .{ .closer = ')', .line = start.row }),
            '}', ')', ']' => |bracket| {
                // Past those left open by an error.
                var i = open.items.len;
                while (i > 0) {
                    i -= 1;
                    if (open.items[i].closer != bracket) continue;
                    try addFold(gpa, out, .{ .first = open.items[i].line, .last = start.row -| 1 });
                    open.shrinkRetainingCapacity(i);
                    break;
                }
            },
            else => {},
        };
        if (has_inside and c.ts_tree_cursor_goto_first_child(&cursor)) continue;
        while (!c.ts_tree_cursor_goto_next_sibling(&cursor)) if (!c.ts_tree_cursor_goto_parent(&cursor)) break :walk;
    }
    if (comments) |run| try addFold(gpa, out, run);
}

fn startsLine(document: *const Document, at: u32) bool {
    return std.mem.trim(u8, document.text.items[document.lineStart(at)..at], " \t").len == 0;
}

fn addFold(gpa: std.mem.Allocator, out: *std.ArrayList(Fold), fold: Fold) !void {
    if (fold.last > fold.first) try out.append(gpa, fold);
}
