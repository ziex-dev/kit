/// A query that the build parsed, with what its captures and predicates mean.
const Query = @This();

const std = @import("std");
const c = @import("c.zig");
const Kind = @import("Kind.zig").Kind;
const Pattern = @import("Pattern.zig");

raw: *const c.Query,
// By capture.
styles: []const Style,
rules: []const Rule,
content: ?u32,
// The capture whose text names the language, as after a code fence.
language: ?u32,

pub const Style = union(enum) {
    paint: Kind,
    // The `\\` that starts each line of the node.
    line_prefix,
    ignore,

    fn of(capture: []const u8) Style {
        if (std.mem.eql(u8, capture, "lines.prefix")) return .line_prefix;
        return if (Kind.of(capture)) |kind| .{ .paint = kind } else .ignore;
    }
};

// What `(#…)` says of a pattern.
pub const Rule = struct {
    predicates: []const Predicate,
    language: []const u8,
};

pub fn init(arena: std.mem.Allocator, raw: *const c.Query) !Query {
    var content: ?u32 = null;
    var language: ?u32 = null;
    const styles = try arena.alloc(Style, c.ts_query_capture_count(raw));
    for (styles, 0..) |*style, i| {
        var len: u32 = 0;
        const name = c.ts_query_capture_name_for_id(raw, @intCast(i), &len)[0..len];
        if (std.mem.eql(u8, name, "injection.content")) content = @intCast(i);
        if (std.mem.eql(u8, name, "injection.language")) language = @intCast(i);
        style.* = .of(name);
    }
    const rules = try arena.alloc(Rule, c.ts_query_pattern_count(raw));
    for (rules, 0..) |*rule, i| rule.* = try ruleOf(arena, raw, @intCast(i));
    return .{ .raw = raw, .styles = styles, .rules = rules, .content = content, .language = language };
}

fn ruleOf(arena: std.mem.Allocator, raw: *const c.Query, pattern: u32) !Rule {
    var predicates: std.ArrayList(Predicate) = .empty;
    var language: []const u8 = "";
    var count: u32 = 0;
    const steps = if (c.ts_query_predicates_for_pattern(raw, pattern, &count)) |all| all[0..count] else &.{};
    var from: usize = 0;
    for (steps, 0..) |step, i| {
        if (step.type != .done) continue;
        defer from = i + 1;
        if (i - from < 3) continue;
        const name = string(raw, steps[from].value_id);
        const args = steps[from + 1 .. i];
        if (std.mem.eql(u8, name, "set!")) {
            if (std.mem.eql(u8, string(raw, args[0].value_id), "injection.language")) language = string(raw, args[1].value_id);
        } else if (try Predicate.init(arena, raw, name, args)) |predicate| try predicates.append(arena, predicate);
    }
    return .{ .predicates = predicates.items, .language = language };
}

pub fn accepts(query: *const Query, match: c.Match, source: []const u8) bool {
    for (query.rules[match.pattern_index].predicates) |predicate| if (!predicate.holds(match, source)) return false;
    return true;
}

fn string(raw: *const c.Query, id: u32) []const u8 {
    var len: u32 = 0;
    return c.ts_query_string_value_for_id(raw, id, &len)[0..len];
}

const Predicate = struct {
    capture: u32,
    wanted: bool,
    is: union(enum) {
        same: u32,
        one_of: []const []const u8,
        like: Pattern,
    },

    const Name = enum { @"eq?", @"not-eq?", @"match?", @"not-match?", @"lua-match?", @"not-lua-match?", @"any-of?", @"not-any-of?" };

    // Null for those that say nothing about the text, such as `is-not?`.
    fn init(arena: std.mem.Allocator, raw: *const c.Query, text: []const u8, args: []const c.Step) !?Predicate {
        const name = std.meta.stringToEnum(Name, text) orelse return null;
        if (args[0].type != .capture) return null;
        const wanted = !std.mem.startsWith(u8, text, "not-");
        switch (name) {
            .@"match?", .@"not-match?", .@"lua-match?", .@"not-lua-match?" => return .{
                .capture = args[0].value_id,
                .wanted = wanted,
                .is = .{ .like = .{ .text = string(raw, args[1].value_id) } },
            },
            .@"eq?", .@"not-eq?", .@"any-of?", .@"not-any-of?" => {},
        }
        if (args[1].type == .capture) return .{ .capture = args[0].value_id, .wanted = wanted, .is = .{ .same = args[1].value_id } };
        const strings = try arena.alloc([]const u8, args.len - 1);
        for (strings, args[1..]) |*one, arg| one.* = string(raw, arg.value_id);
        return .{ .capture = args[0].value_id, .wanted = wanted, .is = .{ .one_of = strings } };
    }

    fn holds(predicate: Predicate, match: c.Match, source: []const u8) bool {
        for (match.all()) |capture| {
            if (capture.index != predicate.capture) continue;
            const text = textOf(capture.node, source);
            const found = switch (predicate.is) {
                .same => |index| for (match.all()) |other| {
                    if (other.index == index and !std.mem.eql(u8, text, textOf(other.node, source))) break false;
                } else true,
                .one_of => |strings| for (strings) |one| {
                    if (std.mem.eql(u8, text, one)) break true;
                } else false,
                .like => |pattern| pattern.matches(text),
            };
            if (found != predicate.wanted) return false;
        }
        return true;
    }
};

pub fn textOf(node: c.Node, source: []const u8) []const u8 {
    const end = @min(c.ts_node_end_byte(node), source.len);
    return source[@min(c.ts_node_start_byte(node), end)..end];
}
