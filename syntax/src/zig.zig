// Zig and ZX, by Ziex's own parser instead of tree-sitter.
// A trap says as much as a message nobody reads, and keeps the file small.
pub const panic = std.debug.no_panic;
pub const std_options: std.Options = .{ .logFn = log };
pub const std_options_debug_io: std.Io = .failing;

fn log(comptime _: std.log.Level, comptime _: @EnumLiteral(), comptime _: []const u8, _: anytype) void {}

comptime {
    Module.install(paint);
}

fn paint(source: []const u8, kinds: []Kind) !void {
    var arena: std.heap.ArenaAllocator = .init(Module.allocator);
    defer arena.deinit();
    for (try lang.Highlight.tokens(arena.allocator(), source)) |token| @memset(kinds[token.start..token.end], kindOf(token.kind));
}

fn kindOf(kind: lang.Highlight.Kind) Kind {
    return switch (kind) {
        .comment => .comment,
        .keyword => .keyword,
        .literal, .constant, .escape => .constant,
        .number => .number,
        .string, .delimiter => .string,
        .type, .component => .type,
        .function, .builtin => .function,
        .variable, .parameter => .plain,
        .property => .property,
        .label, .attribute => .attribute,
        .operator, .punctuation => .punctuation,
        .tag => .tag,
    };
}

const std = @import("std");
const lang = @import("lang");
const Module = @import("Module.zig");
const Kind = @import("Kind.zig").Kind;
