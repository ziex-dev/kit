const std = @import("std");
const zx = @import("zx");

const Allocator = std.mem.Allocator;
const Writer = std.Io.Writer;

/// Whether a value of this type can be written and read as text.
pub fn isData(comptime T: type) bool {
    return switch (@typeInfo(T)) {
        .bool, .int, .float, .@"enum" => true,
        .optional => |optional| isData(optional.child),
        .pointer => |pointer| pointer.size == .slice and isData(pointer.child),
        .@"struct" => |info| inline for (info.field_types) |Field| {
            if (!isData(Field)) break false;
        } else info.field_types.len > 0,
        else => false,
    };
}

/// The value as you would type it in Zig, without the fields that keep their default.
pub fn write(w: *Writer, value: anytype) Writer.Error!void {
    const T = @TypeOf(value);
    if (T == []const u8) return w.print("\"{f}\"", .{std.zig.fmtString(value)});
    switch (@typeInfo(T)) {
        .bool, .int => try w.print("{}", .{value}),
        .float => try w.print("{d}", .{value}),
        .@"enum" => try w.print(".{f}", .{std.zig.fmtId(@tagName(value))}),
        .optional => if (value) |inner| try write(w, inner) else try w.writeAll("null"),
        .pointer => {
            try w.writeAll("&.{");
            for (value, 0..) |item, i| {
                try w.writeAll(if (i > 0) ", " else " ");
                try write(w, item);
            }
            try w.writeAll(if (value.len > 0) " }" else "}");
        },
        .@"struct" => |info| {
            var first = true;
            try w.writeAll(".{");
            inline for (info.field_names, info.field_types, info.field_attrs) |name, Field, attr| {
                const field = @field(value, name);
                const is_default = if (comptime attr.defaultValue(Field)) |default| eql(Field, field, default) else false;
                if (!is_default) {
                    try w.print("{s}.{s} = ", .{ if (first) " " else ", ", name });
                    try write(w, field);
                    first = false;
                }
            }
            try w.writeAll(if (first) "}" else " }");
        },
        else => comptime unreachable,
    }
}

pub fn print(arena: Allocator, value: anytype) ![]const u8 {
    var out: Writer.Allocating = .init(arena);
    try write(&out.writer, value);
    return out.toOwnedSlice();
}

/// ZON has no `&`, so `&.{` is read as `.{`.
pub fn parse(comptime T: type, arena: Allocator, text: []const u8) !T {
    @setEvalBranchQuota(10_000);
    const plain = try std.mem.replaceOwned(u8, arena, text, "&.{", ".{");
    var diagnostics: std.zon.parse.Diagnostics = undefined;
    return std.zon.parse.fromSlice(T, .{
        .gpa = arena,
        .arena = arena,
        .source = try arena.dupeSentinel(u8, plain, 0),
        .diagnostics = &diagnostics,
    });
}

pub fn eql(comptime T: type, a: T, b: T) bool {
    switch (@typeInfo(T)) {
        .optional => |optional| {
            const left = a orelse return b == null;
            return eql(optional.child, left, b orelse return false);
        },
        .pointer => |pointer| {
            if (a.len != b.len) return false;
            for (a, b) |left, right| if (!eql(pointer.child, left, right)) return false;
            return true;
        },
        .@"struct" => |info| {
            inline for (info.field_names, info.field_types) |name, Field| if (!eql(Field, @field(a, name), @field(b, name))) return false;
            return true;
        },
        else => return a == b,
    }
}

const Example = struct { name: []const u8, values: []const f64 = &.{}, kind: ?enum { bar, line } = null };

test write {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const value: []const Example = &.{ .{ .name = "a \"b\"", .values = &.{ 1, 2.5 } }, .{ .name = "c", .kind = .line } };
    const text = try print(arena.allocator(), value);
    try std.testing.expectEqualStrings("&.{ .{ .name = \"a \\\"b\\\"\", .values = &.{ 1, 2.5 } }, .{ .name = \"c\", .kind = .line } }", text);
    try std.testing.expect(eql([]const Example, value, try parse([]const Example, arena.allocator(), text)));
}

test parse {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectError(error.ParseZon, parse([]const Example, arena.allocator(), ".{ .{ .nam"));
    try std.testing.expectEqual(7, try parse(u8, arena.allocator(), "7"));
    try std.testing.expectError(error.ParseZon, parse(u8, arena.allocator(), "700"));
}

test isData {
    try std.testing.expect(isData([]const Example));
    try std.testing.expect(!isData(?*const fn () void));
    try std.testing.expect(!isData(zx.Component));
}
