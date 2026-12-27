// Each is its file, its name and its other names, from `kit.init`.
pub const all: []const Language = all: {
    @setEvalBranchQuota(100_000);
    var out: []const Language = &.{};
    for (@import("kit_options").languages) |line| {
        var words = std.mem.tokenizeScalar(u8, line, ' ');
        const file = words.next().?;
        out = out ++ .{Language{ .file = file, .names = words.rest() }};
    }
    break :all out;
};

pub const Language = struct { file: []const u8, names: []const u8 };

// The place in `all` of a language as written after a code fence, such as `js` or `ts title=a.ts`.
pub fn find(text: []const u8) ?usize {
    var given = std.mem.tokenizeAny(u8, text, " \t,{");
    const wanted = given.next() orelse return null;
    for (all, 0..) |language, i| {
        var names = std.mem.tokenizeScalar(u8, language.names, ' ');
        while (names.next()) |name| if (std.ascii.eqlIgnoreCase(name, wanted)) return i;
    }
    return null;
}

const std = @import("std");

test find {
    try std.testing.expectEqual(null, find(""));
    try std.testing.expectEqual(null, find("klingon"));
    const js = find("js") orelse return error.SkipZigTest;
    try std.testing.expectEqualStrings("javascript.wasm.gz", all[js].file);
    try std.testing.expectEqual(js, find("JavaScript {1,3}"));
}
