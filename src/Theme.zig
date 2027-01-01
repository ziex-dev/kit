/// Colors, radius and fonts for every kit component, named after shadcn/ui's tokens.
const Theme = @This();

const std = @import("std");
const zx = @import("zx");
const prefix = @import("css.zig").prefix;

const Writer = std.Io.Writer;

pub const Color = zx.style.Color;

light: Palette,
dark: ?Palette = null,
radius: []const u8 = "10px",
font_sans: []const u8 = "ui-sans-serif, system-ui, -apple-system, \"Segoe UI\", sans-serif",
font_mono: []const u8 = "ui-monospace, SFMono-Regular, Menlo, Consolas, monospace",

pub const Palette = struct {
    background: Color,
    foreground: Color,
    card: ?Color = null,
    card_foreground: ?Color = null,
    popover: ?Color = null,
    popover_foreground: ?Color = null,
    primary: Color,
    primary_foreground: Color,
    secondary: ?Color = null,
    secondary_foreground: ?Color = null,
    muted: Color,
    muted_foreground: Color,
    accent: ?Color = null,
    accent_foreground: ?Color = null,
    destructive: Color,
    destructive_foreground: Color = .hex(0xffffff),
    success: Color,
    warning: Color,
    border: Color,
    input: ?Color = null,
    ring: ?Color = null,
    chart: ?Color = null,
    sidebar: ?Color = null,
    sidebar_foreground: ?Color = null,
    sidebar_accent: ?Color = null,
    sidebar_accent_foreground: ?Color = null,

    fn write(palette: Palette, w: *Writer) Writer.Error!void {
        @setEvalBranchQuota(20_000);
        inline for (@typeInfo(Palette).@"struct".field_names) |name| {
            const color: ?Color = @field(palette, name);
            if (color) |c| {
                try w.print("--" ++ prefix ++ "{s}:{f};", .{ comptime cssName(name), c });
            } else {
                try w.print("--" ++ prefix ++ "{s}:var(--" ++ prefix ++ "{s});", .{ comptime cssName(name), comptime cssName(fallback(name)) });
            }
        }
    }
};

const fallbacks = .{
    .card = "background",
    .popover = "background",
    .sidebar = "background",
    .secondary = "muted",
    .accent = "muted",
    .sidebar_accent = "muted",
    .input = "border",
    .ring = "primary",
    .chart = "primary",
};

pub fn fallback(comptime name: []const u8) []const u8 {
    return if (@hasField(@TypeOf(fallbacks), name)) @field(fallbacks, name) else "foreground";
}

pub fn cssName(comptime name: []const u8) []const u8 {
    comptime {
        var out = name[0..name.len].*;
        std.mem.replaceScalar(u8, &out, '_', '-');
        const final = out;
        return &final;
    }
}

pub fn css(comptime theme: Theme) []const u8 {
    const text = comptime text: {
        @setEvalBranchQuota(1_000_000);
        var buffer: [8192]u8 = undefined;
        var w: Writer = .fixed(&buffer);
        theme.format(&w) catch @compileError("theme is too long");
        break :text buffer[0..w.end].*;
    };
    return &text;
}

pub fn format(theme: Theme, w: *Writer) Writer.Error!void {
    try w.print(":root{{color-scheme:{s};", .{if (theme.dark == null) "light" else "light dark"});
    try w.print("--" ++ prefix ++ "radius:{s};", .{theme.radius});
    try w.print("--" ++ prefix ++ "font-sans:{s};", .{theme.font_sans});
    try w.print("--" ++ prefix ++ "font-mono:{s};", .{theme.font_mono});
    try theme.light.write(w);
    try w.writeByte('}');
    const dark = theme.dark orelse return;
    try w.writeAll("@media (prefers-color-scheme:dark){:root{");
    try dark.write(w);
    try w.writeAll("}}");
}

const Gray = struct {
    ink: u24,
    strong: u24,
    subtle: u24,
    text: u24,
    line: u24,
    paper: u24,
    raised: u24,
    dim: u24,
    ring: u24,
};

fn gray(comptime g: Gray) Theme {
    return .{
        .light = .{
            .background = .hex(0xffffff),
            .foreground = .hex(g.ink),
            .primary = .hex(g.strong),
            .primary_foreground = .hex(g.paper),
            .muted = .hex(g.subtle),
            .muted_foreground = .hex(g.text),
            .destructive = .hex(0xe7000b),
            .success = .hex(0x15803d),
            .warning = .hex(0xb45309),
            .border = .hex(g.line),
            .ring = .hex(g.ring),
            .sidebar = .hex(g.paper),
        },
        .dark = .{
            .background = .hex(g.ink),
            .foreground = .hex(g.paper),
            .card = .hex(g.strong),
            .popover = .hex(g.strong),
            .primary = .hex(g.line),
            .primary_foreground = .hex(g.strong),
            .muted = .hex(g.raised),
            .muted_foreground = .hex(g.dim),
            .destructive = .hex(0xff6467),
            .destructive_foreground = .hex(g.ink),
            .success = .hex(0x4ade80),
            .warning = .hex(0xfbbf24),
            .border = .hex(0xffffff1a),
            .input = .hex(0xffffff26),
            .ring = .hex(g.text),
            .sidebar = .hex(g.strong),
        },
    };
}

pub const Tint = struct { color: Color, foreground: Color };

pub fn tinted(base: Theme, light: Tint, dark: Tint) Theme {
    var theme = base;
    theme.light.primary = light.color;
    theme.light.primary_foreground = light.foreground;
    if (theme.dark) |*palette| {
        palette.primary = dark.color;
        palette.primary_foreground = dark.foreground;
    }
    return theme;
}

pub const neutral = gray(.{ .ink = 0x0a0a0a, .strong = 0x171717, .subtle = 0xf5f5f5, .text = 0x737373, .line = 0xe5e5e5, .paper = 0xfafafa, .raised = 0x262626, .dim = 0xa1a1a1, .ring = 0xa1a1a1 });
pub const zinc = gray(.{ .ink = 0x09090b, .strong = 0x18181b, .subtle = 0xf4f4f5, .text = 0x71717b, .line = 0xe4e4e7, .paper = 0xfafafa, .raised = 0x27272a, .dim = 0x9f9fa9, .ring = 0x9f9fa9 });
pub const slate = gray(.{ .ink = 0x020618, .strong = 0x0f172b, .subtle = 0xf1f5f9, .text = 0x62748e, .line = 0xe2e8f0, .paper = 0xf8fafc, .raised = 0x1d293d, .dim = 0x90a1b9, .ring = 0x90a1b9 });
pub const stone = gray(.{ .ink = 0x0c0a09, .strong = 0x1c1917, .subtle = 0xf5f5f4, .text = 0x79716b, .line = 0xe7e5e4, .paper = 0xfafaf9, .raised = 0x292524, .dim = 0xa6a09b, .ring = 0xa6a09b });

pub const red = tinted(neutral, .{ .color = .hex(0xc10007), .foreground = .hex(0xfef2f2) }, .{ .color = .hex(0xef4444), .foreground = .hex(0x450a0a) });
pub const rose = tinted(zinc, .{ .color = .hex(0xc70036), .foreground = .hex(0xfff1f2) }, .{ .color = .hex(0xfb7185), .foreground = .hex(0x4c0519) });
pub const orange = tinted(stone, .{ .color = .hex(0xca3500), .foreground = .hex(0xfff7ed) }, .{ .color = .hex(0xf97316), .foreground = .hex(0x0c0a09) });
pub const amber = tinted(stone, .{ .color = .hex(0xbb4d00), .foreground = .hex(0xfffbeb) }, .{ .color = .hex(0xfbbf24), .foreground = .hex(0x451a03) });
pub const green = tinted(zinc, .{ .color = .hex(0x008236), .foreground = .hex(0xf0fdf4) }, .{ .color = .hex(0x22c55e), .foreground = .hex(0x052e16) });
pub const blue = tinted(slate, .{ .color = .hex(0x1447e6), .foreground = .hex(0xeff6ff) }, .{ .color = .hex(0x60a5fa), .foreground = .hex(0x172554) });
pub const violet = tinted(zinc, .{ .color = .hex(0x7008e7), .foreground = .hex(0xf5f3ff) }, .{ .color = .hex(0xa78bfa), .foreground = .hex(0x2e1065) });

pub const zsf: Theme = .{
    .light = .{
        .background = .hex(0xffffff),
        .foreground = .hex(0x000000),
        .primary = .hex(0x2a6286),
        .primary_foreground = .hex(0xffffff),
        .muted = .hex(0xefefef),
        .muted_foreground = .hex(0x666666),
        .destructive = .hex(0xb40000),
        .success = .hex(0x008000),
        .warning = .hex(0x876e00),
        .border = .hex(0xd1d7db),
        .chart = .hex(0xf7a41d),
        .sidebar = .hex(0xefefef),
        .sidebar_accent = .hex(0xfcdba5),
        .sidebar_accent_foreground = .hex(0x000000),
    },
    .dark = .{
        .background = .hex(0x111111),
        .foreground = .hex(0xbbbbbb),
        .card = .hex(0x1e1e1e),
        .popover = .hex(0x1e1e1e),
        .primary = .hex(0x8888ff),
        .primary_foreground = .hex(0x111111),
        .muted = .hex(0x292929),
        .muted_foreground = .hex(0x949494),
        .destructive = .hex(0xff8080),
        .destructive_foreground = .hex(0x111111),
        .success = .hex(0x00b800),
        .warning = .hex(0xf7a41d),
        .border = .hex(0x333333),
        .chart = .hex(0xf7a41d),
        .sidebar = .hex(0x1e1e1e),
        .sidebar_accent = .hex(0x333333),
        .sidebar_accent_foreground = .hex(0xeeeeee),
    },
    .radius = "5px",
    .font_sans = "-apple-system, BlinkMacSystemFont, \"Segoe UI\", \"Liberation Sans\", \"Helvetica Neue\", Helvetica, Arial, sans-serif",
};

pub const names: []const []const u8 = names: {
    var out: []const []const u8 = &.{};
    for (@typeInfo(Theme).@"struct".decl_names) |name| {
        if (std.mem.eql(u8, name, "names")) continue;
        if (@TypeOf(@field(Theme, name)) == Theme) out = out ++ .{name};
    }
    break :names out;
};

pub fn cssOf(name: []const u8) ?[]const u8 {
    inline for (names) |known| if (std.mem.eql(u8, known, name)) return @field(Theme, known).css();
    return null;
}

test cssOf {
    try std.testing.expectEqualStrings(comptime zsf.css(), cssOf("zsf").?);
    try std.testing.expectEqual(null, cssOf("none"));
}

test "a missing token falls back to another one" {
    try std.testing.expect(std.mem.find(u8, comptime zinc.css(), "--" ++ prefix ++ "foreground:#09090b;") != null);
    try std.testing.expect(std.mem.find(u8, comptime zinc.css(), "--" ++ prefix ++ "card:var(--" ++ prefix ++ "background);") != null);
    try std.testing.expect(std.mem.find(u8, comptime zsf.css(), "--" ++ prefix ++ "ring:var(--" ++ prefix ++ "primary);") != null);
}
