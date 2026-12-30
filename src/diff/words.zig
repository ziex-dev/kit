// The parts of a changed line that differ from the line it replaced.
pub const Range = struct { start: usize, end: usize };
pub const Pair = struct { old: []const Range = &.{}, new: []const Range = &.{} };

const most_bytes = 2000;

// Nothing for lines with little in common, where marks would cover most of both.
pub fn compare(arena: Allocator, old: []const u8, new: []const u8) Allocator.Error!Pair {
    if (old.len > most_bytes or new.len > most_bytes) return .{};
    const a = try split(arena, old);
    const b = try split(arena, new);
    var ids: std.StringHashMapUnmanaged(u32) = .empty;
    const found = try myers.changes(arena, try number(arena, &ids, old, a), try number(arena, &ids, new, b));

    var shared: usize = 0;
    for (a, found.old) |word, changed| if (!changed and !isBlank(old[word.start..word.end])) {
        shared += word.end - word.start;
    };
    if (shared * 10 < @max(std.mem.trim(u8, old, " \t").len, std.mem.trim(u8, new, " \t").len) * 3) return .{};
    return .{ .old = try join(arena, old, a, found.old), .new = try join(arena, new, b, found.new) };
}

fn split(arena: Allocator, text: []const u8) Allocator.Error![]const Range {
    var out: std.ArrayList(Range) = .empty;
    var start: usize = 0;
    while (start < text.len) {
        const kind = kindOf(text[start]);
        var end = start + 1;
        if (kind != .mark) while (end < text.len and kindOf(text[end]) == kind) : (end += 1) {};
        try out.append(arena, .{ .start = start, .end = end });
        start = end;
    }
    return out.items;
}

// Bytes above ASCII are part of words, which also keeps characters whole.
fn kindOf(c: u8) enum { word, blank, mark } {
    return switch (c) {
        'a'...'z', 'A'...'Z', '0'...'9', '_', 0x80...0xff => .word,
        ' ', '\t' => .blank,
        else => .mark,
    };
}

fn number(arena: Allocator, ids: *std.StringHashMapUnmanaged(u32), text: []const u8, words: []const Range) Allocator.Error![]const u32 {
    const out = try arena.alloc(u32, words.len);
    for (words, out) |word, *id| {
        const entry = try ids.getOrPut(arena, text[word.start..word.end]);
        if (!entry.found_existing) entry.value_ptr.* = ids.count() - 1;
        id.* = entry.value_ptr.*;
    }
    return out;
}

// Changes with only blanks between them read as one.
fn join(arena: Allocator, text: []const u8, words: []const Range, changed: []const bool) Allocator.Error![]const Range {
    var out: std.ArrayList(Range) = .empty;
    for (words, changed) |word, is_changed| {
        if (!is_changed) continue;
        if (out.items.len > 0) {
            const last = &out.items[out.items.len - 1];
            if (isBlank(text[last.end..word.start])) {
                last.end = word.end;
                continue;
            }
        }
        try out.append(arena, word);
    }
    return out.items;
}

fn isBlank(text: []const u8) bool {
    return std.mem.trim(u8, text, " \t").len == 0;
}

test compare {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const old = "const total = add(a, b);";
    const new = "const sum = add(a, b, c);";
    const pair = try compare(arena.allocator(), old, new);
    try std.testing.expectEqual(1, pair.old.len);
    try std.testing.expectEqualStrings("total", old[pair.old[0].start..pair.old[0].end]);
    try std.testing.expectEqual(2, pair.new.len);
    try std.testing.expectEqualStrings(", c", new[pair.new[1].start..pair.new[1].end]);
    try std.testing.expectEqual(0, (try compare(arena.allocator(), "one two", "return 3;")).old.len);
}

const std = @import("std");
const Allocator = std.mem.Allocator;
const myers = @import("myers.zig");
