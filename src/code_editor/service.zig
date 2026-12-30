pub const core = @import("core.zig");

const Request = core.highlight.Request;
const Response = core.highlight.Response;
const Token = core.tokens.Token;
const Kind = core.tokens.Kind;
const Change = core.change.Change;
const FoldRange = core.Model.FoldRange;

// Code in another language, and where: each range from and to a byte.
pub const Piece = struct { language: []const u8, ranges: []const [2]u32 };

// Highlights any number of texts, each known by an id, and the languages inside them. `Languages` has
// the grammars: `grammars.zig` in a browser, and `pkg/syntax/src/test.zig` in tests.
pub fn Service(comptime Languages: type) type {
    return struct {
        const Self = @This();
        const Language = Languages.Language;

        gpa: std.mem.Allocator,
        languages: *Languages,
        documents: std.AutoHashMapUnmanaged(u32, *Document) = .empty,
        last_layer: u32 = 1 << 31,

        const Document = struct {
            language: Language,
            text: std.ArrayList(u8),
            layers: std.ArrayList(Layer) = .empty,
            is_open: bool = false,
            is_stale: bool = true,
        };

        const Layer = struct { language: Language, id: u32, from: u32, to: u32 };

        pub fn init(gpa: std.mem.Allocator, languages: *Languages) Self {
            return .{ .gpa = gpa, .languages = languages };
        }

        pub fn deinit(service: *Self) void {
            while (service.documents.count() > 0) {
                var ids = service.documents.keyIterator();
                service.close(ids.next().?.*);
            }
            service.documents.deinit(service.gpa);
        }

        // Waits for the languages it needs, during which the text may be closed.
        pub fn highlight(service: *Self, arena: std.mem.Allocator, request: Request) !Response {
            const root = service.languages.find(request.language) orelse return error.NoGrammar;
            if (request.text) |text| try service.add(request.id, root, text);
            // Half of the edits would leave another text than the editor's.
            errdefer service.close(request.id);
            for (request.edits) |changes| try service.edit(request.id, changes);
            var skipped: std.ArrayList(Language) = .empty;
            while (true) {
                const document = service.documents.get(request.id) orelse return .{ .unknown = true };
                const missing = try service.update(arena, request.id, document, skipped.items) orelse
                    return service.read(arena, request, document);
                service.languages.load(missing) catch |err| {
                    if (!document.is_open) return err;
                    try skipped.append(arena, missing);
                };
            }
        }

        pub fn close(service: *Self, id: u32) void {
            const entry = service.documents.fetchRemove(id) orelse return;
            const document = entry.value;
            if (document.is_open) service.languages.close(document.language, id);
            for (document.layers.items) |layer| service.languages.close(layer.language, layer.id);
            document.layers.deinit(service.gpa);
            document.text.deinit(service.gpa);
            service.gpa.destroy(document);
        }

        fn add(service: *Self, id: u32, language: Language, text: []const u8) !void {
            service.close(id);
            const document = try service.gpa.create(Document);
            errdefer service.gpa.destroy(document);
            document.* = .{ .language = language, .text = .empty };
            errdefer document.text.deinit(service.gpa);
            try document.text.appendSlice(service.gpa, text);
            try service.documents.put(service.gpa, id, document);
        }

        fn edit(service: *Self, id: u32, changes: []const Change) !void {
            const document = service.documents.get(id) orelse return;
            document.is_stale = true;
            var i = changes.len;
            while (i > 0) {
                i -= 1;
                const change = changes[i];
                if (change.from > change.to or change.to > document.text.items.len) return error.InvalidChange;
                try document.text.replaceRange(service.gpa, change.from, change.to - change.from, change.insert);
                if (document.is_open) try service.languages.edit(document.language, id, change);
                for (document.layers.items) |*layer| {
                    try service.languages.edit(layer.language, layer.id, change);
                    layer.from = core.change.mapPos(&.{change}, layer.from, .before);
                    layer.to = core.change.mapPos(&.{change}, layer.to, .after);
                }
            }
        }

        // Returns the language to load before it can go on, and otherwise null.
        fn update(service: *Self, arena: std.mem.Allocator, id: u32, document: *Document, skipped: []const Language) !?Language {
            if (!document.is_stale) return null;
            const languages = service.languages;
            if (!document.is_open) {
                if (!languages.isReady(document.language)) return document.language;
                try languages.open(document.language, id, document.text.items);
                document.is_open = true;
            }
            const Found = struct { language: Language, ranges: []const [2]u32 };
            var found: std.ArrayList(Found) = .empty;
            next: for (try languages.pieces(document.language, arena, id)) |piece| {
                const language = languages.find(piece.language) orelse continue;
                if (!languages.isReady(language)) if (contains(skipped, language)) continue else return language;
                const one: Found = .{ .language = language, .ranges = piece.ranges };
                // Two patterns for the same piece: the later one is the more specific.
                for (found.items) |*other| if (other.ranges[0][0] == piece.ranges[0][0]) {
                    other.* = one;
                    continue :next;
                };
                try found.append(arena, one);
            }

            var layers: std.ArrayList(Layer) = .empty;
            errdefer {
                for (layers.items) |layer| languages.close(layer.language, layer.id);
                layers.deinit(service.gpa);
            }
            try layers.ensureTotalCapacity(service.gpa, found.items.len);
            for (found.items) |one| {
                const from = one.ranges[0][0];
                const layer: Layer = .{
                    .language = one.language,
                    .id = reused(document, one.language, from) orelse try service.openLayer(one.language, document.text.items),
                    .from = from,
                    .to = one.ranges[one.ranges.len - 1][1],
                };
                layers.appendAssumeCapacity(layer);
                try languages.include(layer.language, layer.id, one.ranges);
            }
            for (document.layers.items) |layer| languages.close(layer.language, layer.id);
            document.layers.deinit(service.gpa);
            document.layers = layers;
            document.is_stale = skipped.len > 0;
            return null;
        }

        fn contains(list: []const Language, language: Language) bool {
            for (list) |one| if (std.meta.eql(one, language)) return true;
            return false;
        }

        fn reused(document: *Document, language: Language, from: u32) ?u32 {
            for (document.layers.items, 0..) |layer, i| {
                if (layer.from == from and std.meta.eql(layer.language, language)) return document.layers.swapRemove(i).id;
            }
            return null;
        }

        fn openLayer(service: *Self, language: Language, text: []const u8) !u32 {
            service.last_layer += 1;
            try service.languages.open(language, service.last_layer, text);
            return service.last_layer;
        }

        fn read(service: *Self, arena: std.mem.Allocator, request: Request, document: *Document) !Response {
            const languages = service.languages;
            const to: u32 = @min(request.to, @as(u32, @intCast(document.text.items.len)));
            const from = @min(request.from, to);
            const tokens = try languages.paint(document.language, arena, request.id, from, to);
            var folds: std.ArrayList(FoldRange) = .empty;
            try folds.appendSlice(arena, try languages.folds(document.language, arena, request.id));
            if (document.layers.items.len == 0) return .{ .tokens = tokens, .folds = outermost(folds.items) };

            const kinds = try arena.alloc(Kind, to - from);
            @memset(kinds, .none);
            for (tokens) |token| @memset(kinds[token.from - from .. token.to - from], token.kind);
            for (document.layers.items) |layer| {
                const start = @max(layer.from, from);
                const end = @min(layer.to, to);
                if (start < end) for (try languages.paint(layer.language, arena, layer.id, start, end)) |token| {
                    @memset(kinds[token.from - from .. token.to - from], token.kind);
                };
                try folds.appendSlice(arena, try languages.folds(layer.language, arena, layer.id));
            }
            return .{ .tokens = try runs(arena, from, kinds), .folds = outermost(folds.items) };
        }
    };
}

fn runs(arena: std.mem.Allocator, from: u32, kinds: []const Kind) ![]const Token {
    var out: std.ArrayList(Token) = .empty;
    var i: u32 = 0;
    while (i < kinds.len) {
        const start = i;
        while (i < kinds.len and kinds[i] == kinds[start]) i += 1;
        if (kinds[start] != .none) try out.append(arena, .{ .from = from + start, .to = from + i, .kind = kinds[start] });
    }
    return out.items;
}

// The longest of those that start on a line, in order.
fn outermost(folds: []FoldRange) []const FoldRange {
    std.mem.sort(FoldRange, folds, {}, struct {
        fn less(_: void, a: FoldRange, b: FoldRange) bool {
            return if (a.start == b.start) a.end > b.end else a.start < b.start;
        }
    }.less);
    var n: usize = 0;
    for (folds) |fold| {
        if (n > 0 and folds[n - 1].start == fold.start) continue;
        folds[n] = fold;
        n += 1;
    }
    return folds[0..n];
}

const std = @import("std");
