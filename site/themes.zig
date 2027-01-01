const std = @import("std");
const kit = @import("kit");

const Theme = kit.Theme;

pub const default = "zsf";

pub const options: []const kit.Option = options: {
    var out: []const kit.Option = &.{};
    for (Theme.names) |name| out = out ++ .{kit.Option{ .value = name, .label = if (std.mem.eql(u8, name, "zsf")) "ZSF" else kit.Option.labelOf(name) }};
    break :options out;
};

pub const css: []const u8 = css: {
    @setEvalBranchQuota(1_000_000);
    var out: []const u8 = "";
    for (Theme.names) |name| {
        const theme = @field(Theme, name).css();
        const selector = ":root[data-theme=\"" ++ name ++ "\"]";
        var scoped: [std.mem.replacementSize(u8, theme, ":root", selector)]u8 = undefined;
        _ = std.mem.replace(u8, theme, ":root", selector, &scoped);
        const final = scoped;
        out = out ++ &final;
    }
    break :css out;
};

pub const storage_key = "theme";

/// Runs before the first paint, so a saved theme doesn't flash.
pub const restore = "document.documentElement.dataset.theme = localStorage.getItem(\"" ++ storage_key ++ "\") ?? \"\"";
