const std = @import("std");
const zx = @import("zx");
const style = @import("style.zig");

pub const prefix = @import("kit_options").prefix;

pub inline fn class(comptime names: []const u8) []const u8 {
    comptime {
        @setEvalBranchQuota(10_000);
        var out: []const u8 = "";
        var words = std.mem.tokenizeScalar(u8, names, ' ');
        while (words.next()) |word| {
            const is_state = std.mem.startsWith(u8, word, "is-");
            if (!is_state and !@hasDecl(style, declName(word))) @compileError("the kit has no class " ++ word);
            out = out ++ (if (out.len > 0) " " else "") ++ (if (is_state) "" else prefix) ++ word;
        }
        return out;
    }
}

pub const all: []const []const u8 = names: {
    @setEvalBranchQuota(100_000);
    var out: []const []const u8 = &.{};
    for (@typeInfo(style).@"struct".decl_names) |name| {
        if (@TypeOf(@field(style, name)) != zx.Style) continue;
        var class_name = name[0..name.len].*;
        std.mem.replaceScalar(u8, &class_name, '_', '-');
        const final = class_name;
        out = out ++ .{&final};
    }
    break :names out;
};

fn declName(comptime word: []const u8) []const u8 {
    comptime {
        var name = word[0..word.len].*;
        std.mem.replaceScalar(u8, &name, '-', '_');
        const final = name;
        return &final;
    }
}

test class {
    try std.testing.expectEqualStrings(prefix ++ "tab is-active", class("tab is-active"));
}
