/// An error and the calls that led to it, read from the text JavaScript, Zig or Python prints.
const Stack = @This();

const std = @import("std");

message: []const u8,
frames: []const Frame,

pub const Frame = struct {
    function: []const u8 = "",
    file: []const u8,
    line: u32 = 0,
    column: u32 = 0,

    // Code of a runtime or a package rather than the app's own.
    pub fn isFramework(frame: Frame) bool {
        const parts = [_][]const u8{ "node:", "node_modules/", "webpack", "<anonymous>", "/lib/std/", "/.cache/zig/", "zig-pkg/", "site-packages/", "/lib/python", "<frozen" };
        for (parts) |part| if (std.mem.find(u8, frame.file, part) != null) return true;
        return false;
    }
};

pub fn parse(arena: std.mem.Allocator, text: []const u8) !Stack {
    var frames: std.ArrayList(Frame) = .empty;
    var message: std.ArrayList(u8) = .empty;
    // Zig and Python print the source line below its frame.
    var skips: usize = 0;
    var is_python = false;
    var lines = std.mem.splitScalar(u8, text, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        if (std.mem.startsWith(u8, line, "Traceback (most recent call last)")) {
            is_python = true;
            continue;
        }
        if (javascript(line) orelse zig(line) orelse python(line)) |frame| {
            try frames.append(arena, frame);
            skips = if (std.mem.startsWith(u8, line, "at ")) 0 else 2;
            continue;
        }
        const is_indented = raw.len > 0 and (raw[0] == ' ' or raw[0] == '\t');
        if (skips > 0 and is_indented) {
            skips -= 1;
            continue;
        }
        skips = 0;
        // Python ends with the error. The others begin with it, and what follows the frames is noise.
        if (frames.items.len > 0 and !is_python) continue;
        if (message.items.len > 0) try message.append(arena, '\n');
        try message.appendSlice(arena, line);
    }
    // The newest call first, as in the other languages.
    if (is_python) std.mem.reverse(Frame, frames.items);
    return .{ .message = message.items, .frames = frames.items };
}

// `at name (file:1:2)` or `at file:1:2`
fn javascript(line: []const u8) ?Frame {
    const rest = std.mem.cutPrefix(u8, line, "at ") orelse return null;
    if (std.mem.endsWith(u8, rest, ")")) if (std.mem.findLast(u8, rest, " (")) |open| {
        var frame = place(rest[open + 2 .. rest.len - 1]);
        frame.function = std.mem.cutPrefix(u8, rest[0..open], "async ") orelse rest[0..open];
        return frame;
    };
    return place(std.mem.cutPrefix(u8, rest, "async ") orelse rest);
}

// `file.zig:1:2: 0x10 in name (module)`
fn zig(line: []const u8) ?Frame {
    const at = std.mem.find(u8, line, ": 0x") orelse return null;
    var frame = place(line[0..at]);
    if (frame.line == 0) return null;
    const rest = line[at..];
    const start = (std.mem.find(u8, rest, " in ") orelse return frame) + " in ".len;
    const end = std.mem.findLast(u8, rest, " (") orelse rest.len;
    if (start < end) frame.function = rest[start..end];
    return frame;
}

// `File "name.py", line 1, in name`
fn python(line: []const u8) ?Frame {
    const rest = std.mem.cutPrefix(u8, line, "File \"") orelse return null;
    const quote = std.mem.findScalar(u8, rest, '"') orelse return null;
    const after = std.mem.cutPrefix(u8, rest[quote + 1 ..], ", line ") orelse return null;
    const comma = std.mem.findScalar(u8, after, ',') orelse after.len;
    return .{
        .file = rest[0..quote],
        .line = std.fmt.parseInt(u32, after[0..comma], 10) catch return null,
        .function = if (std.mem.find(u8, after, ", in ")) |in| after[in + ", in ".len ..] else "",
    };
}

fn place(text: []const u8) Frame {
    var frame: Frame = .{ .file = text };
    const second = cutNumber(frame.file) orelse return frame;
    frame.file = second.rest;
    frame.line = second.number;
    const first = cutNumber(frame.file) orelse return frame;
    return .{ .file = first.rest, .line = first.number, .column = second.number };
}

fn cutNumber(text: []const u8) ?struct { rest: []const u8, number: u32 } {
    const colon = std.mem.findScalarLast(u8, text, ':') orelse return null;
    if (colon == 0) return null;
    return .{ .rest = text[0..colon], .number = std.fmt.parseInt(u32, text[colon + 1 ..], 10) catch return null };
}

test parse {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const cases = [_]struct { []const u8, Stack }{
        .{
            "TypeError: x is undefined\n    at load (src/a.ts:27:9)\n    at async main (file:///app/b.ts:5:1)\n    at node:internal/run:1:2\n    at <anonymous>\n",
            .{ .message = "TypeError: x is undefined", .frames = &.{
                .{ .function = "load", .file = "src/a.ts", .line = 27, .column = 9 },
                .{ .function = "main", .file = "file:///app/b.ts", .line = 5, .column = 1 },
                .{ .file = "node:internal/run", .line = 1, .column = 2 },
                .{ .file = "<anonymous>" },
            } },
        },
        .{
            "thread 1 panic: index out of bounds\n/app/main.zig:12:14: 0x1003 in pick (app)\n    return list[i];\n           ^\n/zig/lib/std/start.zig:1:2: 0x1004 in main (app)\nerror: aborted\n",
            .{ .message = "thread 1 panic: index out of bounds", .frames = &.{
                .{ .function = "pick", .file = "/app/main.zig", .line = 12, .column = 14 },
                .{ .function = "main", .file = "/zig/lib/std/start.zig", .line = 1, .column = 2 },
            } },
        },
        .{
            "Traceback (most recent call last):\n  File \"app.py\", line 9, in <module>\n    run()\n  File \"app.py\", line 4, in run\n    return 1 / 0\n           ~~^~~\nZeroDivisionError: division by zero\n",
            .{ .message = "ZeroDivisionError: division by zero", .frames = &.{
                .{ .function = "run", .file = "app.py", .line = 4 },
                .{ .function = "<module>", .file = "app.py", .line = 9 },
            } },
        },
        .{ "just words: 12", .{ .message = "just words: 12", .frames = &.{} } },
        .{ "", .{ .message = "", .frames = &.{} } },
    };
    for (cases) |case| try std.testing.expectEqualDeep(case[1], try parse(arena.allocator(), case[0]));
}
