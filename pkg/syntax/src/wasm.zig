// The exports of a language, described in the README.
const std = @import("std");
const options = @import("options");
const Document = @import("Document.zig");
const Grammar = @import("Language.zig");
const Kind = @import("Kind.zig").Kind;

// A trap says as much as a message nobody reads, and keeps the file small.
pub const panic = std.debug.no_panic;

const gpa = std.heap.wasm_allocator;
const failed = std.math.maxInt(u32);

const Token = extern struct { start: u32, end: u32, kind: u32 };

var input: []align(4) u8 = &.{};
var found: std.ArrayList(Token) = .empty;
var kinds: std.ArrayList(Kind) = .empty;
var grammar: ?Grammar = null;
var documents: std.AutoHashMapUnmanaged(u32, *Document) = .empty;

export fn alloc(size: u32) ?[*]align(4) u8 {
    if (input.len < size or input.len == 0) {
        gpa.free(input);
        input = &.{};
        input = gpa.alignedAlloc(u8, .@"4", @max(size, 4096) * 2) catch return null;
    }
    return input.ptr;
}

export fn tokens() [*]const Token {
    return found.items.ptr;
}

export fn highlight(size: u32) u32 {
    return count(highlightAll(input[0..size]));
}

export fn track(id: u32, size: u32) bool {
    forget(id);
    openDocument(id, input[0..size]) catch return false;
    return true;
}

export fn forget(id: u32) void {
    const entry = documents.fetchRemove(id) orelse return;
    entry.value.deinit();
    gpa.destroy(entry.value);
}

export fn edit(id: u32, from: u32, to: u32, size: u32) bool {
    const document = documents.get(id) orelse return false;
    document.edit(from, to, input[0..size]) catch return false;
    return true;
}

export fn include(id: u32, parts: u32) bool {
    const document = documents.get(id) orelse return false;
    document.include(@as([*]const [2]u32, @ptrCast(input.ptr))[0..parts]) catch return false;
    return true;
}

export fn paint(id: u32, from: u32, to: u32) u32 {
    return count(paintDocument(id, from, to));
}

export fn folds(id: u32) u32 {
    return count(findFolds(id));
}

export fn pieces(id: u32) u32 {
    return count(findPieces(id));
}

fn count(result: anyerror!void) u32 {
    result catch return failed;
    return @intCast(found.items.len);
}

fn load() !*const Grammar {
    if (grammar == null) grammar = try .init(gpa, .of(options.symbol, options.has_injections));
    return &grammar.?;
}

fn openDocument(id: u32, source: []const u8) !void {
    const document = try gpa.create(Document);
    errdefer gpa.destroy(document);
    document.* = try .init(gpa, try load(), source);
    errdefer document.deinit();
    try documents.put(gpa, id, document);
}

fn highlightAll(source: []const u8) !void {
    var document: Document = try .init(gpa, try load(), source);
    defer document.deinit();
    try color(&document, 0, @intCast(source.len));
    try collectUnits(source);
}

fn paintDocument(id: u32, from: u32, to: u32) !void {
    const document = documents.get(id) orelse return error.NotOpen;
    try color(document, from, @min(to, document.text.items.len));
    found.clearRetainingCapacity();
    var i: u32 = 0;
    while (i < kinds.items.len) {
        const start = i;
        const kind = kinds.items[i];
        while (i < kinds.items.len and kinds.items[i] == kind) i += 1;
        try add(from + start, from + i, kind);
    }
}

fn color(document: *Document, from: u32, to: u32) !void {
    try kinds.resize(gpa, to -| from);
    @memset(kinds.items, .plain);
    if (kinds.items.len > 0) try document.paint(from, kinds.items);
}

// In UTF-16 units, as the DOM counts.
fn collectUnits(source: []const u8) !void {
    found.clearRetainingCapacity();
    var kind: Kind = .plain;
    var start: u32 = 0;
    var at: u32 = 0;
    // Past the last character that isn't a space.
    var end: u32 = 0;
    for (source, kinds.items) |byte, painted| {
        const is_continued = byte & 0xc0 == 0x80;
        if (is_continued) continue;
        const is_space = std.ascii.isWhitespace(byte);
        // Spaces take no color, so a token isn't cut at them.
        if (painted.basic() != kind and !is_space) {
            try add(start, end, kind);
            kind = painted.basic();
            start = at;
        }
        at += if (byte >= 0xf0) 2 else 1;
        if (!is_space) end = at;
    }
    try add(start, end, kind);
}

fn add(start: u32, end: u32, kind: Kind) !void {
    if (kind != .plain and end > start) try found.append(gpa, .{ .start = start, .end = end, .kind = @backingInt(kind) });
}

fn findFolds(id: u32) !void {
    const document = documents.get(id) orelse return error.NotOpen;
    var list: std.ArrayList(Document.Fold) = .empty;
    defer list.deinit(gpa);
    try document.folds(gpa, &list);
    found.clearRetainingCapacity();
    for (list.items) |fold| try found.append(gpa, .{ .start = fold.first, .end = fold.last, .kind = 0 });
}

// A name is where it is in memory, which has a zero after it.
fn findPieces(id: u32) !void {
    const document = documents.get(id) orelse return error.NotOpen;
    var list: std.ArrayList(Document.Piece) = .empty;
    defer list.deinit(gpa);
    try document.pieces(gpa, &list);
    found.clearRetainingCapacity();
    for (list.items) |piece| try found.append(gpa, .{
        .start = piece.start,
        .end = piece.end,
        .kind = if (piece.language.len > 0) @intCast(@intFromPtr(piece.language.ptr)) else 0,
    });
}
