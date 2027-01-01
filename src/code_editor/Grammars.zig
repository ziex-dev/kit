/// The languages for `service.zig` in a browser, each fetched when a text first needs it.
const Grammars = @This();

const std = @import("std");
const service = @import("service.zig");

const Change = service.core.change.Change;
const FoldRange = service.core.Model.FoldRange;
const Token = service.core.tokens.Token;
const Kind = service.core.tokens.Kind;
const Allocator = std.mem.Allocator;

pub const Language = *@import("../syntax/Language.zig");

pub fn find(_: *Grammars, name: []const u8) ?Language {
    return @typeInfo(Language).pointer.child.find(name);
}

pub fn isReady(_: *Grammars, language: Language) bool {
    return language.state == .ready;
}

pub fn load(_: *Grammars, language: Language) !void {
    return language.wait();
}

pub fn open(_: *Grammars, language: Language, id: u32, text: []const u8) !void {
    return language.track(id, text);
}

pub fn close(_: *Grammars, language: Language, id: u32) void {
    language.forget(id);
}

pub fn edit(_: *Grammars, language: Language, id: u32, change: Change) !void {
    return language.edit(id, change.from, change.to, change.insert);
}

pub fn include(_: *Grammars, language: Language, id: u32, ranges: []const [2]u32) !void {
    return language.include(id, ranges);
}

pub fn paint(_: *Grammars, language: Language, arena: Allocator, id: u32, from: u32, to: u32) ![]const Token {
    const found = try language.paint(arena, id, from, to);
    const out = try arena.alloc(Token, found.len);
    for (found, out) |token, *one| one.* = .{
        .from = token.start,
        .to = token.end,
        .kind = std.enums.fromInt(Kind, token.kind) orelse return error.InvalidTokens,
    };
    return out;
}

pub fn folds(_: *Grammars, language: Language, arena: Allocator, id: u32) ![]const FoldRange {
    const found = try language.folds(arena, id);
    const out = try arena.alloc(FoldRange, found.len);
    for (found, out) |fold, *one| one.* = .{ .start = fold.start, .end = fold.end };
    return out;
}

pub fn pieces(_: *Grammars, language: Language, arena: Allocator, id: u32) ![]const service.Piece {
    const found = try language.pieces(arena, id);
    const ranges = try arena.alloc([2]u32, found.len);
    for (found, ranges) |row, *range| range.* = .{ row.start, row.end };
    var out: std.ArrayList(service.Piece) = .empty;
    var i: usize = 0;
    while (i < found.len) {
        const start = i;
        i += 1;
        // Without a name of its own, it goes on with the one before.
        while (i < found.len and found[i].kind == 0) i += 1;
        try out.append(arena, .{ .language = try language.nameAt(arena, found[start].kind), .ranges = ranges[start..i] });
    }
    return out.items;
}
