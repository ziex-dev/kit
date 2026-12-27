/// The exports every language has. The page writes UTF-8 at `alloc(len)`, calls `highlight(len)`,
/// and reads that many `Token`s at `tokens()`.
const Module = @This();

const std = @import("std");
const Kind = @import("Kind.zig").Kind;

// Offsets in UTF-16 units, as the DOM counts.
pub const Token = extern struct { start: u32, end: u32, kind: u32 };

pub const allocator = if (@import("builtin").link_libc) std.heap.c_allocator else std.heap.wasm_allocator;

var source: []u8 = &.{};
var kinds: []Kind = &.{};
var found: std.ArrayList(Token) = .empty;

// `paint` writes the kind of each byte of its source, the later over the earlier.
pub fn install(comptime paint: fn (source: []const u8, kinds: []Kind) anyerror!void) void {
    const exports = struct {
        fn alloc(len: usize) callconv(.c) ?[*]u8 {
            if (source.len < len) {
                allocator.free(source);
                allocator.free(kinds);
                source = &.{};
                kinds = &.{};
                const size = @max(len, 4096) * 2;
                source = allocator.alloc(u8, size) catch return null;
                kinds = allocator.alloc(Kind, size) catch return null;
            }
            return source.ptr;
        }

        fn highlight(len: usize) callconv(.c) usize {
            found.clearRetainingCapacity();
            if (len > source.len or len > kinds.len) return 0;
            @memset(kinds[0..len], .plain);
            paint(source[0..len], kinds[0..len]) catch return 0;
            collect(source[0..len], kinds[0..len]) catch return 0;
            return found.items.len;
        }

        fn tokens() callconv(.c) [*]const Token {
            return found.items.ptr;
        }
    };
    @export(&exports.alloc, .{ .name = "alloc" });
    @export(&exports.highlight, .{ .name = "highlight" });
    @export(&exports.tokens, .{ .name = "tokens" });
}

fn collect(text: []const u8, of: []const Kind) !void {
    var kind: Kind = .plain;
    var start: u32 = 0;
    var at: u32 = 0;
    // Past the last character that isn't a space.
    var end: u32 = 0;
    for (text, of) |byte, next| {
        const is_continued = byte & 0xc0 == 0x80;
        if (is_continued) continue;
        const is_space = std.ascii.isWhitespace(byte);
        // Spaces take no color, so a token isn't cut at them.
        if (next != kind and !is_space) {
            try add(start, end, kind);
            kind = next;
            start = at;
        }
        at += if (byte >= 0xf0) 2 else 1;
        if (!is_space) end = at;
    }
    try add(start, end, kind);
}

fn add(start: u32, end: u32, kind: Kind) !void {
    if (kind != .plain and end > start) try found.append(allocator, .{ .start = start, .end = end, .kind = @backingInt(kind) });
}
