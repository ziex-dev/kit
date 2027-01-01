/// Reads terminal output as runs of text that look the same.
const Ansi = @This();

const std = @import("std");

pub const Color = union(enum) {
    none,
    // 0 to 15: black, red, green, yellow, blue, magenta, cyan, white, then the bright ones.
    theme: u4,
    rgb: [3]u8,
};

pub const Look = struct {
    color: Color = .none,
    background: Color = .none,
    bold: bool = false,
    dim: bool = false,
    italic: bool = false,
    underline: bool = false,
    strike: bool = false,
    inverse: bool = false,
};

pub const Run = struct { text: []const u8, look: Look };

// The runs point into `text`, unless a carriage return rewrote a line.
pub fn parse(arena: std.mem.Allocator, text: []const u8) ![]const Run {
    var runs: std.ArrayList(Run) = .empty;
    var look: Look = .{};
    // Where the current line begins in `runs`.
    var line: usize = 0;
    var i: usize = 0;
    while (i < text.len) {
        const end = std.mem.findAnyPos(u8, text, i, "\x1b\r\n\x08\x07") orelse text.len;
        if (end > i) try runs.append(arena, .{ .text = text[i..end], .look = look });
        i = end;
        if (i == text.len) break;
        switch (text[i]) {
            '\n' => {
                try runs.append(arena, .{ .text = text[i..][0..1], .look = .{} });
                line = runs.items.len;
                i += 1;
            },
            // A progress bar starts its line over. Nothing after it yet: keep what is there.
            '\r' => {
                const next = std.mem.findNonePos(u8, text, i, "\r") orelse text.len;
                if (next < text.len and text[next] != '\n') runs.items.len = line;
                i = next;
            },
            0x1b => i = escape(text, i, &look),
            else => i += 1,
        }
    }
    return merge(arena, runs.items);
}

fn merge(arena: std.mem.Allocator, runs: []const Run) ![]const Run {
    var out: std.ArrayList(Run) = .empty;
    for (runs) |run| {
        if (out.items.len > 0) {
            const last = &out.items[out.items.len - 1];
            const is_break = std.mem.eql(u8, run.text, "\n");
            if (last.text.ptr + last.text.len == run.text.ptr and (is_break or std.meta.eql(last.look, run.look))) {
                last.text.len += run.text.len;
                continue;
            }
        }
        try out.append(arena, run);
    }
    return out.items;
}

// Applies the escape at `start` and returns where it ends. One that is cut off ends the text.
fn escape(text: []const u8, start: usize, look: *Look) usize {
    if (start + 1 >= text.len) return text.len;
    switch (text[start + 1]) {
        '[' => {
            var end = start + 2;
            while (end < text.len and (text[end] < 0x40 or text[end] > 0x7e)) end += 1;
            if (end == text.len) return end;
            if (text[end] == 'm') apply(look, text[start + 2 .. end]);
            return end + 1;
        },
        // Titles and links, up to a bell or `ESC \`.
        ']', 'P', '_', '^' => {
            const end = std.mem.findAnyPos(u8, text, start + 2, "\x07\x1b") orelse return text.len;
            return @min(end + @as(usize, if (text[end] == 0x07) 1 else 2), text.len);
        },
        '(', ')' => return @min(start + 3, text.len),
        else => return start + 2,
    }
}

fn apply(look: *Look, codes: []const u8) void {
    var it = std.mem.splitAny(u8, codes, ";:");
    while (it.next()) |code| {
        const n = if (code.len == 0) 0 else std.fmt.parseInt(u8, code, 10) catch return;
        switch (n) {
            0 => look.* = .{},
            1 => look.bold = true,
            2 => look.dim = true,
            3 => look.italic = true,
            4 => look.underline = true,
            7 => look.inverse = true,
            9 => look.strike = true,
            22 => {
                look.bold = false;
                look.dim = false;
            },
            23 => look.italic = false,
            24 => look.underline = false,
            27 => look.inverse = false,
            29 => look.strike = false,
            30...37 => look.color = .{ .theme = @intCast(n - 30) },
            38 => look.color = extended(&it) orelse return,
            39 => look.color = .none,
            40...47 => look.background = .{ .theme = @intCast(n - 40) },
            48 => look.background = extended(&it) orelse return,
            49 => look.background = .none,
            90...97 => look.color = .{ .theme = @intCast(n - 90 + 8) },
            100...107 => look.background = .{ .theme = @intCast(n - 100 + 8) },
            else => {},
        }
    }
}

fn extended(it: *std.mem.SplitIterator(u8, .any)) ?Color {
    switch (number(it) orelse return null) {
        5 => return indexed(number(it) orelse return null),
        2 => return .{ .rgb = .{ number(it) orelse return null, number(it) orelse return null, number(it) orelse return null } },
        else => return null,
    }
}

fn number(it: *std.mem.SplitIterator(u8, .any)) ?u8 {
    return std.fmt.parseInt(u8, it.next() orelse return null, 10) catch null;
}

fn indexed(n: u8) Color {
    if (n < 16) return .{ .theme = @intCast(n) };
    if (n >= 232) return .{ .rgb = @splat(8 + (n - 232) * 10) };
    const cube = n - 16;
    return .{ .rgb = .{ level(cube / 36), level((cube / 6) % 6), level(cube % 6) } };
}

fn level(n: u8) u8 {
    return if (n == 0) 0 else 55 + n * 40;
}

test parse {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const cases = [_]struct { []const u8, []const Run }{
        .{ "plain\ntext", &.{.{ .text = "plain\ntext", .look = .{} }} },
        .{ "\x1b[1;32mok\x1b[0m done", &.{ .{ .text = "ok", .look = .{ .bold = true, .color = .{ .theme = 2 } } }, .{ .text = " done", .look = .{} } } },
        .{ "\x1b[91;44mx\x1b[39;49my", &.{ .{ .text = "x", .look = .{ .color = .{ .theme = 9 }, .background = .{ .theme = 4 } } }, .{ .text = "y", .look = .{} } } },
        .{ "\x1b[38;5;196ma\x1b[38;2;1;2;3mb\x1b[38;5;3mc", &.{
            .{ .text = "a", .look = .{ .color = .{ .rgb = .{ 255, 0, 0 } } } },
            .{ .text = "b", .look = .{ .color = .{ .rgb = .{ 1, 2, 3 } } } },
            .{ .text = "c", .look = .{ .color = .{ .theme = 3 } } },
        } },
        // Starts the line over, but a Windows line break doesn't.
        .{ "log\n10%\r50%\r100%", &.{ .{ .text = "log\n", .look = .{} }, .{ .text = "100%", .look = .{} } } },
        .{ "a\r\nb", &.{ .{ .text = "a", .look = .{} }, .{ .text = "\nb", .look = .{} } } },
        .{ "50%\r", &.{.{ .text = "50%", .look = .{} }} },
        // Moves, titles and links leave nothing behind.
        .{ "\x1b[2K\x1b]0;title\x07\x1b]8;;https://a.b\x1b\\x\x1b[?25l", &.{.{ .text = "x", .look = .{} }} },
        // Cut while it streams.
        .{ "x\x1b[3", &.{.{ .text = "x", .look = .{} }} },
    };
    for (cases) |case| try std.testing.expectEqualDeep(case[1], try parse(arena.allocator(), case[0]));
}

test "Ansi cut anywhere" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const text = "\x1b[1;38;5;300mx\x1b[38;2;1m\x1b[999m\x1b[;m\r\r\n\x1b(B\x1bP1\x1b\\\x1b]x\x07\x08";
    for (0..text.len + 1) |end| {
        _ = try parse(arena.allocator(), text[0..end]);
        _ = try parse(arena.allocator(), text[end..]);
    }
}
