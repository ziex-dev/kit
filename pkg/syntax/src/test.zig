const std = @import("std");
const service = @import("service");
const Document = @import("Document.zig");
const Grammar = @import("Language.zig");
const SyntaxKind = @import("Kind.zig").Kind;
const core = service.core;
const Token = core.tokens.Token;
const Kind = core.tokens.Kind;
const Change = core.change.Change;
const Service = service.Service(Native);
const t = std.testing;

// The languages without WebAssembly around them.
const Native = struct {
    grammars: std.EnumArray(Language, ?Grammar) = .initFill(null),
    documents: std.AutoHashMapUnmanaged(u32, *Document) = .empty,
    missing: []const u8 = "",

    pub const Language = enum { zig, html, css, json, javascript, sql };

    fn deinit(native: *Native) void {
        var all = native.documents.valueIterator();
        while (all.next()) |document| {
            document.*.deinit();
            t.allocator.destroy(document.*);
        }
        native.documents.deinit(t.allocator);
        for (&native.grammars.values) |*grammar| if (grammar.*) |*one| one.deinit();
    }

    pub fn find(_: *Native, name: []const u8) ?Language {
        return std.meta.stringToEnum(Language, name);
    }

    pub fn isReady(native: *Native, language: Language) bool {
        return native.grammars.get(language) != null;
    }

    pub fn load(native: *Native, language: Language) !void {
        if (std.mem.eql(u8, @tagName(language), native.missing)) return error.NotLoaded;
        native.grammars.set(language, try .init(t.allocator, switch (language) {
            inline .zig, .html => |tag| .of(@tagName(tag), true),
            inline .css, .json, .javascript, .sql => |tag| .of(@tagName(tag), false),
        }));
    }

    pub fn open(native: *Native, language: Language, id: u32, text: []const u8) !void {
        const document = try t.allocator.create(Document);
        document.* = try .init(t.allocator, &native.grammars.getPtr(language).*.?, text);
        try native.documents.putNoClobber(t.allocator, id, document);
    }

    pub fn close(native: *Native, _: Language, id: u32) void {
        const document = native.documents.fetchRemove(id).?.value;
        document.deinit();
        t.allocator.destroy(document);
    }

    pub fn edit(native: *Native, _: Language, id: u32, change: Change) !void {
        try native.documents.get(id).?.edit(change.from, change.to, change.insert);
    }

    pub fn include(native: *Native, _: Language, id: u32, ranges: []const [2]u32) !void {
        try native.documents.get(id).?.include(ranges);
    }

    pub fn paint(native: *Native, _: Language, arena: std.mem.Allocator, id: u32, from: u32, to: u32) ![]const Token {
        const kinds = try arena.alloc(SyntaxKind, to - from);
        @memset(kinds, .plain);
        try native.documents.get(id).?.paint(from, kinds);
        var out: std.ArrayList(Token) = .empty;
        var i: u32 = 0;
        while (i < kinds.len) {
            const start = i;
            while (i < kinds.len and kinds[i] == kinds[start]) i += 1;
            if (kinds[start] != .plain) try out.append(arena, .{ .from = from + start, .to = from + i, .kind = @fromBackingInt(@backingInt(kinds[start])) });
        }
        return out.items;
    }

    pub fn folds(native: *Native, _: Language, arena: std.mem.Allocator, id: u32) ![]const core.Model.FoldRange {
        var list: std.ArrayList(Document.Fold) = .empty;
        try native.documents.get(id).?.folds(arena, &list);
        const out = try arena.alloc(core.Model.FoldRange, list.items.len);
        for (out, list.items) |*fold, one| fold.* = .{ .start = one.first, .end = one.last };
        return out;
    }

    pub fn pieces(native: *Native, _: Language, arena: std.mem.Allocator, id: u32) ![]const service.Piece {
        var list: std.ArrayList(Document.Piece) = .empty;
        try native.documents.get(id).?.pieces(arena, &list);
        var out: std.ArrayList(service.Piece) = .empty;
        var i: usize = 0;
        while (i < list.items.len) {
            const language = list.items[i].language;
            var ranges: std.ArrayList([2]u32) = .empty;
            while (true) {
                try ranges.append(arena, .{ list.items[i].start, list.items[i].end });
                i += 1;
                if (i == list.items.len or list.items[i].language.len > 0) break;
            }
            try out.append(arena, .{ .language = language, .ranges = ranges.items });
        }
        return out.items;
    }
};

fn fresh(arena: std.mem.Allocator, language: []const u8, source: []const u8) !core.highlight.Response {
    var languages: Native = .{};
    defer languages.deinit();
    var s: Service = .init(t.allocator, &languages);
    defer s.deinit();
    return s.highlight(arena, .{ .id = 1, .language = language, .text = source, .from = 0, .to = @intCast(source.len) });
}

fn expectKinds(language: []const u8, source: []const u8, want: []const struct { []const u8, Kind }) !void {
    var arena: std.heap.ArenaAllocator = .init(t.allocator);
    defer arena.deinit();
    const tokens = (try fresh(arena.allocator(), language, source)).tokens;
    var at: usize = 0;
    for (want) |w| {
        const pos = std.mem.findPos(u8, source, at, w[0]) orelse return error.NotInSource;
        at = pos + w[0].len;
        const got: Kind = for (tokens) |token| {
            if (token.from <= pos and token.to >= at) break token.kind;
        } else .none;
        if (got == w[1]) continue;
        std.debug.print("{s}: expected {t}, found {t}\n", .{ w[0], w[1], got });
        for (tokens) |token| std.debug.print("  {t} {s}\n", .{ token.kind, source[token.from..token.to] });
        return error.WrongKind;
    }
}

test {
    _ = @import("Pattern.zig");
}

test "syntax > kinds have the editor's numbers" {
    for (@typeInfo(SyntaxKind).@"enum".field_names[1..], @typeInfo(Kind).@"enum".field_names[1..][0 .. @typeInfo(SyntaxKind).@"enum".field_names.len - 1]) |ours, theirs|
        try t.expectEqualStrings(ours, theirs);
}

test "syntax > zig" {
    try expectKinds("zig",
        \\/// Doc.
        \\const std = @import("std");
        \\pub fn add(a: u32, b: Foo) !void {
        \\    const s = "x\n";
        \\    const c = 'c';
        \\    if (a and true) return std.debug.print("hi", .{ .n = 1.5 });
        \\    const m =
        \\        \\one
        \\    ;
        \\}
    , &.{
        .{ "/// Doc.", .comment },
        .{ "const", .keyword },
        .{ "std", .module },
        .{ "@import", .keyword },
        .{ "\"std\"", .string },
        .{ "pub", .keyword },
        .{ "add", .function },
        .{ "(", .bracket },
        .{ "a", .parameter },
        .{ "u32", .type },
        .{ "Foo", .type },
        .{ "\"x", .string },
        .{ "\\n", .escape },
        .{ "'c'", .string },
        .{ "and", .keyword },
        .{ "true", .boolean },
        .{ "print", .function },
        .{ "1.5", .number },
        .{ "\\\\", .string_prefix },
        .{ "one", .string },
    });
}

test "syntax > the rest" {
    try expectKinds("css", "/* c */\n.card > a:hover { --gap: 4px; color: #fff; margin: var(--gap); }\n@media (min-width: 2em) {}", &.{
        .{ "/* c */", .comment },
        .{ "card", .property },
        .{ "a", .tag },
        .{ "hover", .attribute },
        .{ "--gap", .property },
        .{ "4", .number },
        .{ "px", .type },
        .{ "color", .property },
        .{ "#fff", .string },
        .{ "var", .function },
        .{ "--gap", .variable },
        .{ "@media", .keyword },
    });
    try expectKinds("json", "{\"a\\n\": [1, true, null, \"b\"]}", &.{
        .{ "{", .bracket },
        .{ "\"a", .property },
        .{ "\\n", .escape },
        .{ "1", .number },
        .{ "null", .constant },
        .{ "\"b\"", .string },
    });
    try expectKinds("javascript", "class A { m(x) { return `a${x + 1}b`; } }\nconst el = <div id=\"q\">{A.B}</div>;", &.{
        .{ "class", .keyword },
        .{ "A", .type },
        .{ "m", .function },
        .{ "x", .parameter },
        .{ "`a", .string },
        .{ "x", .variable },
        .{ "+", .operator },
        .{ "1", .number },
        .{ "b`", .string },
        .{ "div", .tag },
        .{ "id", .attribute },
    });
    try expectKinds("sql", "SELECT u.name, count(*) FROM users u WHERE id = 1 -- c", &.{
        .{ "SELECT", .keyword },
        .{ "name", .property },
        .{ "count", .function },
        .{ "users", .type },
        .{ "1", .number },
        .{ "-- c", .comment },
    });
}

test "syntax > languages inside others" {
    try expectKinds("html",
        \\<!DOCTYPE html>
        \\<style>.a { color: red }</style>
        \\<script>const x = 1;</script>
        \\<script type="application/json">{"k": 2}</script>
        \\<p class="b">&amp; text</p>
    , &.{
        .{ "style", .tag },
        .{ "color", .property },
        .{ "const", .keyword },
        .{ "\"k\"", .property },
        .{ "class", .attribute },
        .{ "\"b\"", .string },
        .{ "&amp;", .escape },
        .{ "text", .none },
    });
    try expectKinds("zig",
        \\fn f() void {
        \\    db.run("SELECT id FROM users", .{"SELECT"});
        \\    db.run(
        \\        \\SELECT id
        \\        \\FROM users
        \\    , .{});
        \\}
    , &.{
        .{ "SELECT", .keyword },
        .{ "id", .property },
        .{ "\"SELECT\"", .string },
        .{ "\\\\", .string_prefix },
        .{ "SELECT", .keyword },
        .{ "\\\\", .string_prefix },
        .{ "FROM", .keyword },
        .{ "users", .type },
    });
}

fn expectFolds(language: []const u8, source: []const u8, want: []const [2]u32) !void {
    var arena: std.heap.ArenaAllocator = .init(t.allocator);
    defer arena.deinit();
    const got = (try fresh(arena.allocator(), language, source)).folds.?;
    errdefer for (got) |fold| std.debug.print("{d}-{d}\n", .{ fold.start, fold.end });
    try t.expectEqual(want.len, got.len);
    for (want, got) |w, g| try t.expectEqual(w, [2]u32{ g.start, g.end });
}

test "syntax > folds" {
    try expectFolds("zig",
        \\// one
        \\// two
        \\const a = 1; // x
        \\const b = 1; // y
        \\fn f() void {
        \\    g(.{
        \\        1,
        \\    });
        \\    const s =
        \\        \\a
        \\        \\b
        \\    ;
        \\    return g(
        \\        1,
        \\    );
        \\}
    , &.{ .{ 0, 1 }, .{ 4, 14 }, .{ 5, 6 }, .{ 9, 10 }, .{ 12, 13 } });
    try expectFolds("html", "<style>\n.a {\n  color: red\n}\n</style>\n<!--\nx\n-->", &.{ .{ 0, 3 }, .{ 1, 2 }, .{ 5, 7 } });
    try expectFolds("json", "{\n  \"a\": [\n    1\n  ]\n}", &.{ .{ 0, 3 }, .{ 1, 2 } });
    // The bracket left open doesn't hide the one around it.
    try expectFolds("javascript", "f({\n  a: [1,\n  b: 2\n});", &.{.{ 0, 2 }});
}

// Whatever is typed, an updated tree says what a new one would.
test "syntax > edits match a fresh parse" {
    const cases = [_]struct { []const u8, []const u8, []const []const u8 }{
        .{ "zig", "const a = 1;\npub fn f(a: T) !void {\n    db.run(\"SELECT 1\", .{});\n    return g(.{ .a = a });\n}\n", &.{ "\"", "{", "}", "(", ")", "\n", "x", "//", "\\\\ é", "SELECT", "" } },
        .{ "html", "<style>a { b: c }</style>\n<script>let a = 1;</script>\n<p a=\"b\">x</p>\n", &.{ "<style>", "</style>", "<script>", "</script>", "{", "}", "\"", "x", "\n", "é", "" } },
        .{ "css", "a { b: c }\n@media x { .d { --e: 1px } }\n", &.{ "{", "}", "/*", "*/", ";", "x", "\n", "" } },
        .{ "javascript", "const f = (a) => `x${a}`;\n", &.{ "`", "${", "}", "/", "\n", "a", "(", "" } },
    };
    var languages: Native = .{};
    defer languages.deinit();
    var s: Service = .init(t.allocator, &languages);
    defer s.deinit();
    var prng: std.Random.DefaultPrng = .init(11);
    const r = prng.random();
    for (cases, 1..) |case, id| {
        var text: core.Text = try .init(t.allocator, case[1]);
        defer text.deinit();
        var is_known = false;
        var edits: std.ArrayList([]const Change) = .empty;
        defer edits.deinit(t.allocator);
        var arena_state: std.heap.ArenaAllocator = .init(t.allocator);
        defer arena_state.deinit();
        const arena = arena_state.allocator();
        for (0..400) |round| {
            const a = text.boundary(r.uintAtMost(u32, text.len()));
            const b = text.boundary(@min(text.len(), a + r.uintAtMost(u32, 4)));
            const c = text.boundary(b + r.uintAtMost(u32, text.len() - b));
            const pieces = case[2];
            const changes = try arena.dupe(Change, &.{
                .{ .from = @min(a, b), .to = @max(a, b), .insert = pieces[r.uintLessThan(usize, pieces.len)] },
                .{ .from = @max(b, c), .to = @max(b, c), .insert = if (round % 3 == 0) pieces[r.uintLessThan(usize, pieces.len)] else "" },
            });
            try text.replace(changes[1].from, changes[1].to, changes[1].insert);
            try text.replace(changes[0].from, changes[0].to, changes[0].insert);
            if (is_known) try edits.append(t.allocator, changes);
            if (round % 4 == 0) continue;
            const got = try s.highlight(arena, .{
                .id = @intCast(id),
                .language = case[0],
                .text = if (is_known) null else text.all(),
                .edits = edits.items,
                .from = 0,
                .to = text.len(),
            });
            is_known = true;
            edits.clearRetainingCapacity();
            const want = try fresh(arena, case[0], text.all());
            errdefer std.debug.print("round {d} of {s}:\n{s}\n", .{ round, case[0], text.all() });
            try t.expectEqualSlices(Token, want.tokens, got.tokens);
            try t.expectEqualSlices(core.Model.FoldRange, want.folds.?, got.folds.?);
            // A window says what the whole does there.
            const from = r.uintAtMost(u32, text.len());
            const window = try s.highlight(arena, .{ .id = @intCast(id), .language = case[0], .from = from, .to = from + 20 });
            for (window.tokens) |token| {
                const whole = for (want.tokens) |w| {
                    if (w.from <= token.from and w.to >= token.to) break w;
                } else return error.NotInWhole;
                try t.expectEqual(whole.kind, token.kind);
            }
        }
    }
    // Nothing is left open.
    for (1..cases.len + 1) |id| s.close(@intCast(id));
    try t.expectEqual(0, languages.documents.count());
}

test "syntax > a service keeps texts by id" {
    var languages: Native = .{};
    defer languages.deinit();
    var s: Service = .init(t.allocator, &languages);
    defer s.deinit();
    var arena_state: std.heap.ArenaAllocator = .init(t.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const edits: []const []const Change = &.{ &.{.{ .from = 0, .to = 1, .insert = "[" }}, &.{.{ .from = 2, .to = 3, .insert = ",\n2\n]" }} };
    try t.expect((try s.highlight(arena, .{ .id = 1, .language = "json", .edits = edits, .from = 0, .to = 9 })).unknown);
    _ = try s.highlight(arena, .{ .id = 1, .language = "json", .text = "{1}", .from = 0, .to = 9 });
    const got = try s.highlight(arena, .{ .id = 1, .language = "json", .edits = edits, .from = 0, .to = 9 });
    try t.expectEqualStrings("[1,\n2\n]", s.documents.get(1).?.text.items);
    try t.expectEqual(Kind.number, got.tokens[1].kind);
    try t.expectEqual(1, got.folds.?.len);
    try t.expectError(error.NoGrammar, s.highlight(arena, .{ .id = 2, .language = "cobol", .text = "x", .from = 0, .to = 1 }));
    s.close(1);
    try t.expect((try s.highlight(arena, .{ .id = 1, .language = "json", .from = 0, .to = 9 })).unknown);
}

test "syntax > a language inside another that can't be loaded" {
    var languages: Native = .{ .missing = "css" };
    defer languages.deinit();
    var s: Service = .init(t.allocator, &languages);
    defer s.deinit();
    var arena: std.heap.ArenaAllocator = .init(t.allocator);
    defer arena.deinit();
    const got = try s.highlight(arena.allocator(), .{ .id = 1, .language = "html", .text = "<style>a{}</style><script>let a</script>", .from = 0, .to = 99 });
    try t.expectEqual(1, s.documents.get(1).?.layers.items.len);
    for (got.tokens) |token| {
        if (token.kind == .keyword) break;
    } else return error.NoKeyword;
}
