const std = @import("std");
const lines = @import("kit_options").languages;

/// One of `languages` in `kit.init`.
pub const Language = if (lines.len == 0) enum {} else @Enum(u8, .exhaustive, &names, &std.simd.iota(u8, lines.len));

const names: [lines.len][]const u8 = names: {
    @setEvalBranchQuota(100_000);
    var out: [lines.len][]const u8 = undefined;
    for (lines, &out) |line, *name| {
        var words = std.mem.tokenizeScalar(u8, line, ' ');
        _ = words.next();
        name.* = words.next().?;
    }
    break :names out;
};

pub fn fileOf(language: Language) []const u8 {
    return std.mem.cutScalar(u8, lines[@backingInt(language)], ' ').?[0];
}

/// By any of its names, as after a code fence: `js`, or `ts title=a.ts`.
pub fn find(text: []const u8) ?Language {
    if (comptime lines.len == 0) return null;
    var given = std.mem.tokenizeAny(u8, text, " \t,{");
    const wanted = given.next() orelse return null;
    for (lines, 0..) |line, i| {
        var words = std.mem.tokenizeScalar(u8, line, ' ');
        _ = words.next();
        while (words.next()) |name| if (std.ascii.eqlIgnoreCase(name, wanted)) return @fromBackingInt(@intCast(i));
    }
    return null;
}

test find {
    try std.testing.expectEqual(null, find(""));
    try std.testing.expectEqual(null, find("klingon"));
    const js = find("js") orelse return error.SkipZigTest;
    try std.testing.expectEqualStrings("javascript", @tagName(js));
    try std.testing.expectEqualStrings("javascript.wasm.gz", fileOf(js));
    try std.testing.expectEqual(js, find("JavaScript {1,3}"));
}
