/// What the toolbar, the menu and the boxes around the text need to know of it.
const Shown = @This();

is_ready: bool = false,
is_source: bool = false,
is_apple: bool = false,
status: edit.Status = .{},
can_undo: bool = false,
can_redo: bool = false,
menu: ?Menu = null,
box: Box = .none,
box_at: Place = .{},
// Where the language of the code goes, or the name of the callout.
name_at: ?Place = null,
// The button of the toolbar that Tab goes to.
tool: usize = 0,
note: []const u8 = "",

pub const Menu = struct { query: []const u8, active: usize = 0, at: Place };

// Pixels from the corner of the editor. `is_above` when there is no room below.
pub const Place = struct { left: i32 = 0, top: i32 = 0, is_above: bool = false };

pub const Box = enum {
    none,
    // Buttons for the selected text.
    text,
    // The link around the caret, then its address to edit.
    link,
    link_edit,
    // The selected picture.
    image,
    // The address of a new one, where there is no upload.
    image_add,

    pub fn isEdit(box: Box) bool {
        return box == .link_edit or box == .image_add;
    }
};

pub fn dupe(shown: Shown, arena: std.mem.Allocator) !Shown {
    var out = shown;
    out.status.link = try arena.dupe(u8, shown.status.link);
    out.status.name = try arena.dupe(u8, shown.status.name);
    if (out.menu) |*menu| menu.query = try arena.dupe(u8, menu.query);
    return out;
}

pub fn isSame(a: Shown, b: Shown) bool {
    return isAlike(Shown, a, b);
}

fn isAlike(comptime T: type, a: T, b: T) bool {
    if (T == []const u8) return std.mem.eql(u8, a, b);
    return switch (@typeInfo(T)) {
        .optional => |optional| if (a) |one| (if (b) |other| isAlike(optional.child, one, other) else false) else b == null,
        .@"struct" => |info| if (info.layout == .@"bitpack") a == b else inline for (info.field_names, info.field_types) |name, F| {
            if (!isAlike(F, @field(a, name), @field(b, name))) break false;
        } else true,
        else => a == b,
    };
}

const std = @import("std");
const edit = @import("edit.zig");

test isSame {
    var query = "co".*;
    const a: Shown = .{ .menu = .{ .query = "co", .at = .{} }, .status = .{ .link = "x" } };
    var b = a;
    b.menu.?.query = &query;
    try std.testing.expect(a.isSame(b));
    b.menu.?.at.top = 2;
    try std.testing.expect(!a.isSame(b));
    b.menu = null;
    try std.testing.expect(!a.isSame(b));
}
