const std = @import("std");
const zx = @import("zx");

const Style = zx.Style;
const Nested = zx.style.Nested;

pub const prefix = @import("kit_options").prefix;

pub const base: []const Nested = &.{
    .{ if (prefix.len == 0) "*" else "[class^=\"" ++ prefix ++ "\"], [class*=\" " ++ prefix ++ "\"]", .{ .box_sizing = .border_box } },
    // Slim scrollbars. Browsers that can't style them get their own thin ones.
    .{ "@supports not selector(::-webkit-scrollbar)", .{ .nest = &.{.{ scrolls, .{
        .scrollbar_width = .thin,
        .extra = "scrollbar-color: " ++ mix(ref("foreground"), 22, "transparent") ++ " transparent; ",
    } }} } },
    .{ scrolls ++ "::-webkit-scrollbar", .{ .width = .px(8), .height = .px(8) } },
    .{ scrolls ++ "::-webkit-scrollbar-track", .{ .background = .transparent } },
    .{ scrolls ++ "::-webkit-scrollbar-corner", .{ .background = .transparent } },
    .{ scrolls ++ "::-webkit-scrollbar-thumb", .{
        .border = .raw("2px solid transparent"),
        .border_radius = .px(999),
        .background = .raw(mix(ref("foreground"), 22, "transparent") ++ " padding-box"),
    } },
    .{ scrolls ++ "::-webkit-scrollbar-thumb:hover", .{ .background = .raw(mix(ref("foreground"), 45, "transparent") ++ " padding-box") } },
};

const scrolls = if (prefix.len == 0) "*" else ":is([class^=\"" ++ prefix ++ "\"], [class*=\" " ++ prefix ++ "\"], [class*=\"" ++ prefix ++ "\"] pre)";

pub const body: Style = .{
    .margin = .px(0),
    .background = .variable(prefix ++ "background"),
    .color = .variable(prefix ++ "foreground"),
    .font = .join(&.{ .raw("14px/1.5"), .variable(prefix ++ "font-sans") }),
    .extra = "-webkit-font-smoothing: antialiased; ",
};

pub const muted: Style = .{
    .margin = .px(0),
    .color = .variable(prefix ++ "muted-foreground"),
};

pub const mono: Style = .{
    .font_family = .variable(prefix ++ "font-mono"),
    .font_size = .em(0.9),
};

pub const icon: Style = .{
    .flex = .none,
    .width = .px(16),
    .height = .px(16),
    .fill = .none,
    .stroke = .currentcolor,
    .stroke_width = .number(1.75),
    .stroke_linecap = .round,
    .stroke_linejoin = .round,
    .nest = &.{
        .{ "&.is-solid", .{
            .fill = .currentcolor,
            .stroke = .none,
        } },
    },
};

pub const btn: Style = .{
    .display = .inline_flex,
    .align_items = .center,
    .justify_content = .center,
    .gap = .px(6),
    .height = .px(36),
    .padding = .join(&.{ .px(0), .px(14) }),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "input") }),
    .border_radius = .raw(radius(-2)),
    .background = .variable(prefix ++ "card"),
    .box_shadow = .raw(shadow_xs),
    .color = .variable(prefix ++ "foreground"),
    .font = .join(&.{ .number(500), .raw("14px/1"), .variable(prefix ++ "font-sans") }),
    .text_decoration = .none,
    .white_space = .nowrap,
    .cursor = .pointer,
    .hover = &.{
        .background = .variable(prefix ++ "accent"),
        .color = .variable(prefix ++ "accent-foreground"),
    },
    .nest = &.{
        .{ "&:disabled, &.is-disabled", .{
            .opacity = .number(0.5),
            .pointer_events = .none,
        } },
    },
};

pub const focus: []const Nested = &.{
    .{ sel(".btn:focus-visible, .nav-link:focus-visible, .tab:focus-visible, .menu > summary:focus-visible, .rail:focus-within, .accordion > summary:focus-visible"), focused },
};

pub const btn_primary: Style = .{
    .border_color = .transparent,
    .background = .variable(prefix ++ "primary"),
    .color = .variable(prefix ++ "primary-foreground"),
    .hover = &.{
        .background = .raw(mix(ref("primary"), 88, ref("background"))),
        .color = .variable(prefix ++ "primary-foreground"),
    },
};

pub const btn_secondary: Style = .{
    .border_color = .transparent,
    .background = .variable(prefix ++ "secondary"),
    .color = .variable(prefix ++ "secondary-foreground"),
};

pub const btn_ghost: Style = .{
    .border_color = .transparent,
    .background = .transparent,
    .box_shadow = .none,
    .color = .variable(prefix ++ "muted-foreground"),
    .nest = &.{
        .{ "&.is-active", .{
            .background = .variable(prefix ++ "accent"),
            .color = .variable(prefix ++ "accent-foreground"),
        } },
    },
};

pub const btn_link: Style = .{
    .height = .auto,
    .padding = .px(0),
    .border = .px(0),
    .background = .none,
    .box_shadow = .none,
    .text_underline_offset = .px(3),
    .hover = &.{
        .background = .none,
        .text_decoration = .underline,
    },
};

pub const btn_danger: Style = .{
    .hover = &.{ .background = .raw(mix(ref("destructive"), 10, "transparent")) },
    .nest = &.{
        .{ "&, &:hover", .{ .color = .variable(prefix ++ "destructive") } },
        .{ sel("&.btn-primary"), .{
            .background = .variable(prefix ++ "destructive"),
            .color = .variable(prefix ++ "destructive-foreground"),
        } },
        .{ sel("&.btn-primary:hover"), .{ .background = .raw(mix(ref("destructive"), 88, ref("background"))) } },
    },
};

pub const btn_sm: Style = .{
    .height = .px(32),
    .padding = .join(&.{ .px(0), .px(10) }),
    .font_size = .px(13),
};

pub const btn_lg: Style = .{
    .height = .px(40),
    .padding = .join(&.{ .px(0), .px(18) }),
    .font_size = .px(14),
};

pub const btn_icon: Style = .{
    .width = .px(36),
    .padding = .px(0),
};

pub const btn_group: Style = .{
    .display = .inline_flex,
    .nest = &.{
        .{ "> *", .{ .position = .relative } },
        .{ "> :not(:first-child)", .{
            .margin_left = .px(-1),
            .border_top_left_radius = .px(0),
            .border_bottom_left_radius = .px(0),
        } },
        .{ "> :not(:last-child)", .{
            .border_top_right_radius = .px(0),
            .border_bottom_right_radius = .px(0),
        } },
        .{ "> :is(:hover, :focus-visible)", .{ .z_index = .number(1) } },
    },
};

pub const card: Style = .{
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .raw(radius(4)),
    .background = .variable(prefix ++ "card"),
    .box_shadow = .raw(shadow_xs),
    .color = .variable(prefix ++ "card-foreground"),
};

pub const card_head: Style = .{
    .display = .flex,
    .align_items = .center,
    .justify_content = .space_between,
    .gap = .px(12),
    .padding = .join(&.{ .px(12), .px(16) }),
    .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .font_weight = .number(500),
};

pub const card_title: Style = .{
    .margin = .px(0),
    .font_size = .px(15),
    .font_weight = .number(600),
};

pub const card_body: Style = .{ .padding = .px(16) };

pub const card_foot: Style = .{
    .display = .flex,
    .justify_content = .flex_end,
    .gap = .px(8),
    .padding = .join(&.{ .px(12), .px(16) }),
    .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
};

pub const alert: Style = .{
    .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "muted-foreground") }},
    .display = .flex,
    .align_items = .center,
    .gap = .px(8),
    .margin = .join(&.{ .px(0), .px(0), .px(16) }),
    .padding = .join(&.{ .px(10), .px(14) }),
    .border = .join(&.{ .px(1), .solid, .raw(mix(ref("tone"), 30, ref("border"))) }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .raw(mix(ref("tone"), 9, ref("card"))),
    .color = .variable(prefix ++ "tone"),
};

pub const tones: []const Nested = &.{
    .{ sel(".alert.is-ok, .badge.is-ok"), .{ .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "success") }} } },
    .{ sel(".alert.is-warn, .badge.is-warn"), .{ .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "warning") }} } },
    .{ sel(".alert.is-err, .badge.is-err"), .{ .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "destructive") }} } },
};

pub const badge: Style = .{
    .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "muted-foreground") }},
    .display = .inline_flex,
    .align_items = .center,
    .gap = .px(5),
    .padding = .join(&.{ .px(0), .px(8) }),
    .border_radius = .px(999),
    .background = .raw(mix(ref("tone"), 12, ref("card"))),
    .color = .variable(prefix ++ "tone"),
    .font_size = .px(12),
    .font_weight = .number(500),
    .line_height = .px(22),
    .white_space = .nowrap,
    .nest = &.{
        .{ "&.is-primary", .{ .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "primary") }} } },
    },
};

pub const badge_dot: Style = .{
    .width = .px(6),
    .height = .px(6),
    .border_radius = .px(999),
    .background = .currentcolor,
};

pub const avatar: Style = .{
    .position = .relative,
    .display = .inline_grid,
    .place_items = .center,
    .flex = .none,
    .width = .px(28),
    .height = .px(28),
    .border_radius = .px(999),
    .overflow = .hidden,
    .background = .raw(mix("var(" ++ "--" ++ prefix ++ "tint, " ++ ref("primary") ++ ")", 18, ref("card"))),
    .color = .raw(mix("var(" ++ "--" ++ prefix ++ "tint, " ++ ref("primary") ++ ")", 75, ref("foreground"))),
    .font_size = .px(12),
    .font_weight = .number(600),
    .line_height = .number(1),
    .nest = &.{
        .{ "> img", .{
            .position = .absolute,
            .inset = .px(0),
            .width = .percent(100),
            .height = .percent(100),
            .object_fit = .cover,
        } },
        .{ "&.is-square", .{ .border_radius = .raw(radius(-2)) } },
        .{ "&.is-xs", .{
            .width = .px(22),
            .height = .px(22),
            .font_size = .px(9.5),
        } },
        .{ "&.is-md", .{
            .width = .px(40),
            .height = .px(40),
            .font_size = .px(14),
        } },
        .{ "&.is-lg", .{
            .width = .px(72),
            .height = .px(72),
            .font_size = .px(24),
        } },
        .{ "&.is-tint-0", .{ .vars = &.{.{ prefix ++ "tint", .hex(0x2563eb) }} } },
        .{ "&.is-tint-1", .{ .vars = &.{.{ prefix ++ "tint", .hex(0x16a34a) }} } },
        .{ "&.is-tint-2", .{ .vars = &.{.{ prefix ++ "tint", .hex(0xd97706) }} } },
        .{ "&.is-tint-3", .{ .vars = &.{.{ prefix ++ "tint", .hex(0xdb2777) }} } },
        .{ "&.is-tint-4", .{ .vars = &.{.{ prefix ++ "tint", .hex(0x7c3aed) }} } },
        .{ "&.is-tint-5", .{ .vars = &.{.{ prefix ++ "tint", .hex(0x0284c7) }} } },
    },
};

pub const tabs: Style = .{
    .display = .flex,
    .gap = .px(24),
    .margin = .join(&.{ .px(0), .px(0), .px(16) }),
    .overflow_x = .auto,
    .box_shadow = .join(&.{ .inset, .px(0), .px(-1), .variable(prefix ++ "border") }),
    .scrollbar_width = .none,
};

pub const tab: Style = .{
    .display = .inline_flex,
    .align_items = .center,
    .gap = .px(8),
    .padding = .join(&.{ .px(10), .px(0) }),
    .border_bottom = .join(&.{ .px(2), .solid, .transparent }),
    .color = .variable(prefix ++ "muted-foreground"),
    .text_decoration = .none,
    .white_space = .nowrap,
    .hover = &.{ .color = .variable(prefix ++ "foreground") },
    .nest = &.{
        .{ "&.is-active", .{
            .border_bottom_color = .variable(prefix ++ "primary"),
            .color = .variable(prefix ++ "foreground"),
            .font_weight = .number(500),
        } },
    },
};

pub const tab_count: Style = .{
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12),
};

pub const page_head: Style = .{
    .display = .flex,
    .align_items = .flex_start,
    .justify_content = .space_between,
    .gap = .px(16),
    .margin_bottom = .px(20),
    .nest = &.{
        .{ sel(".crumbs"), .{ .margin_bottom = .px(6) } },
        .{ mobile, .{ .flex_direction = .column } },
    },
};

pub const page_title: Style = .{
    .margin = .px(0),
    .font_size = .px(24),
    .font_weight = .number(600),
    .line_height = .number(1.3),
    .letter_spacing = .em(-0.015),
};

pub const page_sub: Style = .{
    .margin = .join(&.{ .px(4), .px(0), .px(0) }),
    .color = .variable(prefix ++ "muted-foreground"),
};

pub const actions: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .align_items = .center,
    .gap = .px(8),
    .nest = &.{
        .{ "&:empty", .{ .display = .none } },
    },
};

pub const empty: Style = .{
    .padding = .join(&.{ .px(24), .px(20) }),
    .color = .variable(prefix ++ "muted-foreground"),
    .nest = &.{
        .{ "p", .{ .margin = .px(0) } },
        .{ "h3", .{
            .margin = .join(&.{ .px(0), .px(0), .px(6) }),
            .color = .variable(prefix ++ "foreground"),
            .font_size = .px(16),
        } },
    },
};

pub const table_wrap: Style = .{ .overflow_x = .auto };

pub const table: Style = .{
    .width = .percent(100),
    .border_collapse = .collapse,
    .nest = &.{
        .{ "th, td", .{
            .padding = .join(&.{ .px(11), .px(16) }),
            .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .text_align = .left,
            .vertical_align = .middle,
        } },
        .{ "th", .{
            .color = .variable(prefix ++ "muted-foreground"),
            .font_size = .px(12),
            .font_weight = .number(600),
            .white_space = .nowrap,
        } },
        .{ "tbody tr:hover td", .{ .background = .raw(mix(ref("muted"), 60, "transparent")) } },
        .{ "tr:last-child td", .{ .border_bottom = .px(0) } },
        .{ ".is-num", .{
            .text_align = .right,
            .font_variant_numeric = .tabular_nums,
            .white_space = .nowrap,
        } },
        .{ sel(".empty"), .{ .padding = .join(&.{ .px(24), .px(16) }) } },
    },
};

pub const editor: Style = .{
    .position = .relative,
    .min_width = .px(0),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "input") }),
    .border_radius = .raw(radius(-2)),
    .background = .variable(prefix ++ "background"),
    .box_shadow = .raw(shadow_xs),
    .nest = &.{
        .{ "&:has(> :is([data-part=text], textarea) :focus-visible, > textarea:focus-visible)", focused },
        .{ sel("&:not(.is-ready) > .editor-bar"), .{ .visibility = .hidden } },
        .{ "&& > [hidden]", .{ .display = .none } },
        .{ "@media (scripting: none)", .{ .nest = &.{.{ sel("> .editor-bar"), .{ .display = .none } }} } },
        .{ sel("> .textarea"), .{
            .display = .block,
            .min_height = .raw("calc(var(--rows, 8) * 1.65em + 24px)"),
            .padding = .join(&.{ .px(12), .px(16) }),
            .border = .px(0),
            .background = .none,
            .box_shadow = .none,
            .font_family = .variable(prefix ++ "font-mono"),
            .font_size = .px(13),
            .line_height = .number(1.65),
            .extra = "outline: none; field-sizing: content; ",
        } },
    },
};

pub const editor_bar: Style = .{
    .position = .sticky,
    .top = .px(0),
    .z_index = .number(2),
    .display = .flex,
    .flex_wrap = .wrap,
    .align_items = .center,
    .gap = .px(4),
    .padding = .px(4),
    .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .raw(radius(-2) ++ " " ++ radius(-2) ++ " 0 0"),
    .background = .variable(prefix ++ "background"),
    .nest = &.{
        .{ "> [role=group]", .{ .display = .flex, .gap = .px(2), .margin_right = .px(8) } },
        .{ "> button:last-child", .{ .margin_left = .auto } },
        .{ sel("> .select"), .{ .width = .auto, .height = .px(32), .border_color = .transparent, .box_shadow = .none, .font_size = .px(13) } },
        .{ "[aria-disabled=true]", .{ .opacity = .number(0.4), .cursor = .default } },
    },
};

pub const editor_text: Style = .{
    .min_height = .raw("calc(var(--rows, 8) * 1.65em + 24px)"),
    .padding = .join(&.{ .px(12), .px(16) }),
    .white_space = .raw("break-spaces"),
    .extra = "outline: none; ",
    .nest = &.{
        .{ "&.is-empty > p:first-child::before", .{
            .content = .raw("attr(data-placeholder)"),
            .float = .left,
            .height = .px(0),
            .color = .variable(prefix ++ "muted-foreground"),
            .pointer_events = .none,
        } },
        .{ "a", .{ .color = .variable(prefix ++ "primary"), .text_decoration = .underline, .text_underline_offset = .px(3) } },
        .{ "li[data-task]", .{ .position = .relative, .list_style = .none } },
        // Drawn, so that the caret can't go in it.
        .{ "li[data-task]::before", .{
            .content = .raw("\"\""),
            .position = .absolute,
            .top = .em(0.325),
            .left = .px(-20),
            .box_sizing = .border_box,
            .width = .px(14),
            .height = .px(14),
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "input") }),
            .border_radius = .px(4),
            .cursor = .pointer,
        } },
        .{ "li[data-task=true]::before", .{
            .border_color = .variable(prefix ++ "primary"),
            .background = .variable(prefix ++ "primary"),
            .box_shadow = .raw("inset 0 0 0 2px " ++ ref("background")),
        } },
        .{ "li[data-task=true]", .{ .color = .variable(prefix ++ "muted-foreground") } },
        .{ "blockquote[data-kind]", .{
            .padding = .join(&.{ .px(10), .px(14) }),
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .border_left = .join(&.{ .px(3), .solid, .variable(prefix ++ "primary") }),
            .border_radius = .variable(prefix ++ "radius"),
            .background = .raw(mix(ref("muted"), 50, "transparent")),
            .color = .inherit,
        } },
        .{ "blockquote[data-kind]::before", .{
            .content = .raw("attr(data-kind)"),
            .display = .block,
            .color = .variable(prefix ++ "muted-foreground"),
            .font_size = .px(11),
            .font_weight = .number(600),
        } },
        .{ "pre", .{
            .margin = .raw("0 0 12px"),
            .padding = .px(12),
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .border_radius = .variable(prefix ++ "radius"),
            .background = .variable(prefix ++ "muted"),
            .white_space = .pre,
            .overflow_x = .auto,
            .overflow_wrap = .normal,
            .font_family = .variable(prefix ++ "font-mono"),
            .font_size = .px(13),
            .extra = "tab-size: 4; ",
        } },
        .{ "pre[data-raw]", .{ .border_style = .dashed, .background = .none } },
        .{ "span[data-raw]", .{ .color = .variable(prefix ++ "muted-foreground"), .font_family = .variable(prefix ++ "font-mono"), .font_size = .em(0.88) } },
        .{ "figure", .{ .width = .raw("fit-content"), .max_width = .percent(100), .cursor = .pointer, .white_space = .normal } },
        .{ "img", .{ .display = .block, .max_width = .percent(100), .height = .auto, .border_radius = .variable(prefix ++ "radius") } },
        .{ ":not(figure) > img", .{ .display = .inline_block, .vertical_align = .middle } },
        .{ "figure.is-picked > img", .{ .outline = .join(&.{ .px(2), .solid, .variable(prefix ++ "ring") }), .outline_offset = .px(2) } },
        .{ "figure[data-upload]", .{
            .width = .auto,
            .padding = .px(24),
            .border = .join(&.{ .px(1), .dashed, .variable(prefix ++ "border") }),
            .border_radius = .variable(prefix ++ "radius"),
            .color = .variable(prefix ++ "muted-foreground"),
            .font_size = .px(13),
            .text_align = .center,
            .cursor = .default,
        } },
        .{ "hr", .{ .margin = .raw("20px 0"), .border = .px(0), .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }) } },
    },
};

pub const editor_menu: Style = .{
    .position = .absolute,
    .z_index = .number(20),
    .width = .px(260),
    .max_width = .percent(100),
    .max_height = .px(312),
    .padding = .px(6),
    .overflow_y = .auto,
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "popover"),
    .box_shadow = .raw(shadow_md),
    .color = .variable(prefix ++ "popover-foreground"),
    .font_size = .px(14),
    .nest = &.{
        .{ "&.is-above", .{ .transform = .raw("translateY(-100%)") } },
        .{ "> small", .{
            .display = .block,
            .padding = .raw("6px 10px 4px"),
            .color = .variable(prefix ++ "muted-foreground"),
            .font_size = .px(12),
        } },
        .{ "> [role=option]", .{
            .display = .flex,
            .align_items = .center,
            .gap = .px(10),
            .padding = .join(&.{ .px(7), .px(10) }),
            .border_radius = .raw(radius(-2)),
            .cursor = .pointer,
        } },
        .{ "> [role=option]:is(:hover, [aria-selected=true])", .{
            .background = .variable(prefix ++ "accent"),
            .color = .variable(prefix ++ "accent-foreground"),
        } },
        .{ "kbd", .{
            .margin_left = .auto,
            .color = .variable(prefix ++ "muted-foreground"),
            .font_family = .variable(prefix ++ "font-mono"),
            .font_size = .px(12),
        } },
    },
};

pub const editor_box: Style = .{
    .position = .absolute,
    .z_index = .number(10),
    .display = .flex,
    .align_items = .center,
    .gap = .px(2),
    .width = .raw("max-content"),
    .max_width = .raw("min(360px, 100%)"),
    .padding = .px(4),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "popover"),
    .box_shadow = .raw(shadow_md),
    .color = .variable(prefix ++ "popover-foreground"),
    .font_size = .px(13),
    .nest = &.{
        .{ "&.is-above", .{ .transform = .raw("translateY(-100%)") } },
        .{ sel("> .input"), .{ .width = .px(240), .height = .px(32), .font_size = .px(13) } },
        .{ sel("> .btn-link"), .{ .min_width = .px(0), .padding = .join(&.{ .px(0), .px(8) }), .font_size = .px(13) } },
        .{ sel("> .btn-link > span"), .{ .overflow = .hidden, .text_overflow = .ellipsis } },
    },
};

pub const editor_names: Style = .{
    .nest = &.{
        // More than `select` has on its own.
        .{ "&&", .{
            .position = .absolute,
            .z_index = .number(1),
            .width = .auto,
            .height = .px(26),
            .font_size = .px(12),
            .transform = .raw("translateX(-100%)"),
        } },
    },
};

const editor_shade = "0 0 0 9999px rgb(0 0 0 / 0.5)";

pub const editor_image: Style = .{
    .width = .raw("min(1040px, calc(100vw - 32px))"),
    .max_width = .none,
    .max_height = .raw("calc(100dvh - 32px)"),
    .margin = .auto,
    .padding = .px(0),
    .overflow = .auto,
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .raw(radius(4)),
    .background = .variable(prefix ++ "popover"),
    .box_shadow = .raw(shadow_md),
    .color = .variable(prefix ++ "popover-foreground"),
    .nest = &.{
        .{ "&[open]", .{ .display = .grid, .grid_template_columns = .raw("minmax(0, 1fr) 240px") } },
        .{ "&::backdrop", .{ .background = .raw("rgb(0 0 0 / 0.55)") } },
        .{
            "[data-part=stage]",
            .{
                .display = .flex,
                .align_items = .center,
                .justify_content = .center,
                .min_width = .px(0),
                .height = .raw("min(640px, calc(100dvh - 34px))"),
                .background = .raw("repeating-conic-gradient(" ++ ref("muted") ++ " 0 25%, transparent 0 50%) 0 0 / 16px 16px"),
            },
        },
        .{ "[data-part=frame]", .{ .position = .relative, .overflow = .hidden, .user_select = .none, .extra = "touch-action: none; " } },
        .{ "canvas", .{ .display = .block, .width = .percent(100), .height = .percent(100) } },
        .{ "[data-part=crop]", .{
            .position = .absolute,
            .box_shadow = .raw(editor_shade),
            .outline = .raw("1px solid rgb(255 255 255 / 0.9)"),
            .cursor = .move,
        } },
        .{ "[data-part=crop]:focus-visible", .{ .outline = .join(&.{ .px(2), .solid, .variable(prefix ++ "ring") }), .outline_offset = .px(-2) } },
        .{ "[data-corner]", .{
            .position = .absolute,
            .width = .px(14),
            .height = .px(14),
            .border = .raw("2px solid #fff"),
            .border_radius = .px(3),
            .background = .raw("rgb(0 0 0 / 0.35)"),
            .cursor = .raw("nwse-resize"),
        } },
        .{ "[data-corner^=n]", .{ .top = .px(-2) } },
        .{ "[data-corner^=s]", .{ .bottom = .px(-2) } },
        .{ "[data-corner$=w]", .{ .left = .px(-2) } },
        .{ "[data-corner$=e]", .{ .right = .px(-2) } },
        .{ ":is([data-corner=ne], [data-corner=sw])", .{ .cursor = .raw("nesw-resize") } },
        .{ "[data-part=panel]", .{
            .display = .flex,
            .flex_direction = .column,
            .gap = .px(16),
            .padding = .px(16),
            .border_left = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .font_size = .px(13),
        } },
        .{ "small", .{ .display = .block, .margin_bottom = .px(6), .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12), .font_weight = .number(500) } },
        .{ "output", .{ .float = .right, .font_variant_numeric = .tabular_nums } },
        .{ ":is(footer, [data-part=panel] > div:not([role]), [role=group] > div)", .{ .display = .flex, .flex_wrap = .wrap, .gap = .px(6) } },
        .{ "footer > button", .{ .flex = .number(1) } },
        .{ "[aria-pressed=true]", .{ .border_color = .variable(prefix ++ "ring"), .background = .variable(prefix ++ "accent") } },
        .{ "p", .{ .margin = .px(0), .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12), .font_variant_numeric = .tabular_nums } },
        .{ "[data-part=size]", .{ .margin_top = .auto } },
        .{ "@media (max-width: 720px)", .{ .nest = &.{
            .{ "&[open]", .{ .grid_template_columns = .raw("minmax(0, 1fr)") } },
            .{ "[data-part=stage]", .{ .height = .dvh(50) } },
            .{ "[data-part=panel]", .{ .border_left = .px(0), .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }) } },
        } } },
    },
};

pub const pager: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .align_items = .center,
    .justify_content = .space_between,
    .gap = .join(&.{ .px(8), .px(16) }),
    .padding = .join(&.{ .px(12), .px(16) }),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12.5),
};

pub const pager_links: Style = .{
    .display = .inline_flex,
    .align_items = .center,
    .gap = .px(8),
};

pub const progress: Style = .{
    .height = .px(6),
    .overflow = .hidden,
    .border_radius = .px(999),
    .background = .variable(prefix ++ "muted"),
    .nest = &.{
        .{ "> span", .{
            .display = .block,
            .height = .percent(100),
            .border_radius = .inherit,
            .background = .variable(prefix ++ "primary"),
        } },
    },
};

pub const metric: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .overflow = .hidden,
    .padding = .join(&.{ .px(14), .px(16) }),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "card"),
    .nest = &.{
        .{ sel("&:has(.spark)"), .{
            .min_height = .px(132),
            .padding_bottom = .px(0),
        } },
    },
};

pub const metric_label: Style = .{
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12.5),
    .font_weight = .number(500),
};

pub const metric_value: Style = .{
    .margin_top = .px(4),
    .font_size = .px(26),
    .font_weight = .number(600),
    .font_variant_numeric = .tabular_nums,
    .letter_spacing = .em(-0.02),
    .nest = &.{
        .{ "small", .{
            .margin_left = .px(6),
            .color = .variable(prefix ++ "muted-foreground"),
            .font_size = .px(12.5),
            .letter_spacing = .px(0),
        } },
        .{ "small.is-ok", .{ .color = .variable(prefix ++ "success") } },
        .{ "small.is-err", .{ .color = .variable(prefix ++ "destructive") } },
    },
};

pub const spark: Style = .{
    .display = .block,
    .width = .raw("calc(100% + 32px)"),
    .height = .px(56),
    .margin = .join(&.{ .auto, .px(-16), .px(0) }),
    .nest = &.{
        .{ ".line", .{
            .fill = .none,
            .stroke = .variable(prefix ++ "chart"),
            .stroke_width = .number(1.5),
            .vector_effect = .non_scaling_stroke,
        } },
        .{ ".area", .{ .fill = .raw(mix(ref("chart"), 13, "transparent")) } },
        .{ ".bar", .{
            .fill = .variable(prefix ++ "chart"),
            .opacity = .number(0.85),
        } },
        .{ ".bar.is-err", .{ .fill = .variable(prefix ++ "destructive") } },
    },
};

pub const form: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .gap = .px(14),
    .margin = .px(0),
    .nest = &.{
        .{ sel(".alert"), .{ .margin = .px(0) } },
    },
};

pub const field: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .gap = .px(6),
    .min_width = .px(0),
};

pub const label: Style = .{
    .font_size = .px(13),
    .font_weight = .number(500),
};

pub const hint: Style = .{
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12.5),
    .nest = &.{
        .{ "&.is-err", .{ .color = .variable(prefix ++ "destructive") } },
    },
};

pub const controls: []const Nested = &.{
    .{ sel(".input, .select, .textarea"), .{
        .width = .percent(100),
        .min_width = .px(0),
        .height = .px(36),
        .padding = .join(&.{ .px(0), .px(11) }),
        .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "input") }),
        .border_radius = .raw(radius(-2)),
        .background_color = .variable(prefix ++ "background"),
        .box_shadow = .raw(shadow_xs),
        .color = .variable(prefix ++ "foreground"),
        .font = .inherit,
    } },
    .{ sel(".input:focus-visible, .select:focus-visible, .textarea:focus-visible, .checkbox:focus-visible, .radio:focus-visible, .switch:focus-visible, .toggle-group label:has(:focus-visible)"), focused },
    .{ ":is(" ++ sel(".input, .select, .textarea, .checkbox") ++ ")[aria-invalid=true]", .{
        .border_color = .variable(prefix ++ "destructive"),
        .outline_color = .raw(mix(ref("destructive"), 30, "transparent")),
    } },
    .{ sel(".input:disabled, .select:disabled, .textarea:disabled"), .{
        .background_color = .variable(prefix ++ "muted"),
        .color = .variable(prefix ++ "muted-foreground"),
    } },
};

pub const textarea: Style = .{
    .height = .auto,
    .min_height = .px(72),
    .padding = .join(&.{ .px(8), .px(11) }),
    .resize = .vertical,
};

pub const select: Style = .{
    .appearance = .none,
    .padding_right = .px(32),
    .background_image = .raw("url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' fill='none'%3E%3Cpath d='M3 4.5 6 7.5l3-3' stroke='%236b7280' stroke-width='1.5' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/svg%3E\")"),
    .background_position = .join(&.{ .right, .px(10), .center }),
    .background_repeat = .no_repeat,
};

pub const input: Style = .{
    .nest = &.{
        .{ "&:read-only", .{
            .background_color = .variable(prefix ++ "muted"),
            .color = .variable(prefix ++ "muted-foreground"),
        } },
    },
};

pub const otp: Style = .{
    .height = .px(48),
    .font = .join(&.{ .number(600), .raw("22px/1"), .variable(prefix ++ "font-mono") }),
    .letter_spacing = .em(0.3),
    .text_align = .center,
};

pub const menu: Style = .{
    .position = .relative,
    .nest = &.{
        .{ "> summary", .{
            .display = .flex,
            .align_items = .center,
            .gap = .px(8),
            .border_radius = .variable(prefix ++ "radius"),
            .list_style = .none,
            .cursor = .pointer,
        } },
        .{ "> summary::-webkit-details-marker", .{ .display = .none } },
    },
};

pub const menu_panel: Style = .{
    .position = .absolute,
    .z_index = .number(20),
    .top = .raw("calc(100% + 6px)"),
    .right = .px(0),
    .min_width = .px(200),
    .padding = .px(6),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "popover"),
    .color = .variable(prefix ++ "popover-foreground"),
    .box_shadow = .raw(shadow_md),
    .nest = &.{
        .{ "form", .{ .margin = .px(0) } },
    },
};

pub const menu_head: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .margin_bottom = .px(4),
    .padding = .join(&.{ .px(6), .px(10), .px(8) }),
    .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
};

pub const menu_item: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(8),
    .width = .percent(100),
    .padding = .join(&.{ .px(7), .px(10) }),
    .border = .px(0),
    .border_radius = .raw(radius(-2)),
    .background = .none,
    .color = .inherit,
    .font = .inherit,
    .text_align = .left,
    .text_decoration = .none,
    .cursor = .pointer,
    .hover = &.{
        .background = .variable(prefix ++ "accent"),
        .color = .variable(prefix ++ "accent-foreground"),
    },
    .nest = &.{
        .{ "&.is-danger", .{ .color = .variable(prefix ++ "destructive") } },
    },
};

pub const shell: Style = .{
    .vars = &.{.{ "sidebar-width", .px(252) }},
    .display = .grid,
    .grid_template_columns = .join(&.{ .variable("sidebar-width"), .raw("minmax(0, 1fr)") }),
    .min_height = .dvh(100),
    .nest = &.{
        .{ desktop, .{
            .nest = &.{
                .{ sel("&:has(.rail > input:checked, [data-rail])"), .{ .vars = &.{.{ "sidebar-width", .px(60) }} } },
                .{ sel("&:has(.rail > input:checked, [data-rail]) :is(.nav-label, .nav-section, .sidebar-brand span)"), .{ .display = .none } },
                .{ sel("&:has(.rail > input:checked, [data-rail]) .nav-link"), .{
                    .position = .relative,
                    .justify_content = .center,
                } },
                .{ sel("&:has(.rail > input:checked, [data-rail]) .count"), .{
                    .position = .absolute,
                    .top = .px(6),
                    .right = .px(6),
                    .min_width = .px(0),
                    .width = .px(8),
                    .height = .px(8),
                    .padding = .px(0),
                    .font_size = .px(0),
                } },
                .{ sel("&:has(.rail > input:checked, [data-rail]) .sidebar-foot"), .{
                    .flex_direction = .column,
                    .align_items = .stretch,
                } },
            },
        } },
        .{ mobile, .{ .grid_template_columns = .raw("minmax(0, 1fr)") } },
        .{ "@media print", .{ .display = .block } },
    },
};

pub const hidden_inputs: []const Nested = &.{
    .{ sel(".shell-open, .rail > input"), .{
        .position = .absolute,
        .width = .px(1),
        .height = .px(1),
        .opacity = .number(0),
    } },
};

pub const shell_scrim: Style = .{ .display = .none };

pub const shell_menu: Style = .{
    .display = .none,
    .nest = &.{
        .{ mobile, .{ .display = .grid } },
    },
};

pub const sidebar: Style = .{
    .position = .sticky,
    .top = .px(0),
    .display = .flex,
    .flex_direction = .column,
    .height = .dvh(100),
    .overflow = .hidden,
    .border_right = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .background = .variable(prefix ++ "sidebar"),
    .color = .variable(prefix ++ "sidebar-foreground"),
    .nest = &.{
        .{ mobile, .{
            .position = .fixed,
            .z_index = .number(40),
            .left = .px(0),
            .width = .variable("sidebar-width"),
            .transform = .raw("translateX(-100%)"),
            .visibility = .hidden,
            .transition = .list(&.{ .join(&.{ .raw("transform"), .s(0.2), .ease }), .join(&.{ .raw("visibility"), .s(0.2) }) }),
        } },
    },
};

pub const sidebar_brand: Style = .{
    .display = .flex,
    .flex = .none,
    .align_items = .center,
    .height = .px(56),
    .padding = .join(&.{ .px(0), .px(18) }),
    .overflow = .hidden,
    .font_weight = .number(600),
    .white_space = .nowrap,
    .nest = &.{
        .{ "> a", .{
            .display = .flex,
            .align_items = .center,
            .gap = .px(10),
            .min_width = .px(0),
            .color = .inherit,
            .text_decoration = .none,
        } },
    },
};

pub const nav: Style = .{
    .display = .flex,
    .flex = .number(1),
    .flex_direction = .column,
    .gap = .px(2),
    .min_height = .px(0),
    .padding = .join(&.{ .px(4), .px(10), .px(12) }),
    .overflow_y = .auto,
    .scrollbar_width = .none,
};

pub const nav_section: Style = .{
    .margin = .join(&.{ .px(14), .px(10), .px(4) }),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12),
    .font_weight = .number(500),
    .white_space = .nowrap,
};

pub const nav_link: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(10),
    .min_width = .px(0),
    .padding = .join(&.{ .px(7), .px(10) }),
    .border_radius = .raw(radius(-1)),
    .color = .inherit,
    .text_decoration = .none,
    .white_space = .nowrap,
    .hover = &.{ .background = .raw(mix(ref("sidebar-accent"), 60, "transparent")) },
    .nest = &.{
        .{ sel("> .icon"), .{ .opacity = .number(0.7) } },
        .{ "&[aria-current]", .{
            .background = .variable(prefix ++ "sidebar-accent"),
            .color = .variable(prefix ++ "sidebar-accent-foreground"),
            .font_weight = .number(500),
        } },
    },
};

pub const nav_label: Style = .{
    .overflow = .hidden,
    .text_overflow = .ellipsis,
};

pub const count: Style = .{
    .display = .inline_grid,
    .place_items = .center,
    .min_width = .px(20),
    .height = .px(20),
    .margin_left = .auto,
    .padding = .join(&.{ .px(0), .px(6) }),
    .border_radius = .px(999),
    .background = .variable(prefix ++ "primary"),
    .color = .variable(prefix ++ "primary-foreground"),
    .font_size = .px(11),
    .font_weight = .number(600),
    .nest = &.{
        .{ "&.is-quiet", .{
            .background = .variable(prefix ++ "muted"),
            .color = .variable(prefix ++ "muted-foreground"),
        } },
        .{ "&[hidden]", .{ .display = .none } },
    },
};

pub const sidebar_foot: Style = .{
    .display = .flex,
    .flex = .none,
    .align_items = .center,
    .gap = .px(2),
    .padding = .px(10),
    .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .nest = &.{
        .{ sel("> .nav-link"), .{ .flex = .number(1) } },
    },
};

pub const main: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .min_width = .px(0),
};

pub const topbar: Style = .{
    .position = .sticky,
    .z_index = .number(10),
    .top = .px(0),
    .display = .flex,
    .flex = .none,
    .align_items = .center,
    .gap = .px(12),
    .height = .px(56),
    .padding = .join(&.{ .px(0), .px(24) }),
    .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .background = .raw(mix(ref("background"), 90, "transparent")),
    .backdrop_filter = .raw("blur(8px)"),
    .nest = &.{
        .{ mobile, .{ .padding = .join(&.{ .px(0), .px(16) }) } },
    },
};

pub const topbar_end: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(12),
    .margin_left = .auto,
};

pub const toggles: []const Nested = &.{
    .{ sel(".rail, .shell-menu"), .{
        .position = .relative,
        .place_items = .center,
        .width = .px(32),
        .height = .px(32),
        .margin_left = .px(-8),
        .border_radius = .raw(radius(-2)),
        .color = .variable(prefix ++ "muted-foreground"),
        .cursor = .pointer,
    } },
    .{ sel(".rail:hover, .shell-menu:hover"), .{
        .background = .variable(prefix ++ "accent"),
        .color = .variable(prefix ++ "accent-foreground"),
    } },
};

pub const rail: Style = .{
    .display = .grid,
    .nest = &.{
        .{ mobile, .{ .display = .none } },
    },
};

pub const content: Style = .{
    .width = .percent(100),
    .max_width = .px(1240),
    .margin = .join(&.{ .px(0), .auto }),
    .padding = .join(&.{ .px(28), .px(32), .px(56) }),
    .nest = &.{
        .{ mobile, .{ .padding = .join(&.{ .px(20), .px(16), .px(40) }) } },
    },
};

pub const crumbs: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(6),
    .min_width = .px(0),
    .color = .variable(prefix ++ "muted-foreground"),
    .nest = &.{
        .{ "> a", .{
            .color = .inherit,
            .text_decoration = .none,
        } },
        .{ "> a:hover, > :last-child", .{ .color = .variable(prefix ++ "foreground") } },
        .{ sel("> .icon"), .{
            .width = .px(14),
            .height = .px(14),
            .opacity = .number(0.6),
        } },
    },
};

pub const shell_open: Style = .{
    .nest = &.{
        .{ mobile, .{
            .nest = &.{
                .{ sel("&:checked ~ .sidebar"), .{
                    .transform = .none,
                    .visibility = .visible,
                } },
                .{ sel("&:checked ~ .shell-scrim"), .{
                    .position = .fixed,
                    .z_index = .number(30),
                    .inset = .px(0),
                    .display = .block,
                    .background = .raw("rgb(0 0 0 / 0.35)"),
                } },
            },
        } },
    },
};

pub const auth: Style = .{
    .display = .grid,
    .place_items = .center,
    .min_height = .dvh(100),
    .padding = .join(&.{ .px(24), .px(16) }),
};

pub const auth_card: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .gap = .px(14),
    .width = .raw("min(400px, 100%)"),
    .padding = .px(28),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .raw(radius(4)),
    .background = .variable(prefix ++ "card"),
    .color = .variable(prefix ++ "card-foreground"),
    .nest = &.{
        .{ sel(".alert"), .{ .margin = .px(0) } },
    },
};

pub const auth_brand: Style = .{
    .nest = &.{
        .{ "&, > a", .{
            .display = .flex,
            .align_items = .center,
            .gap = .px(10),
            .color = .inherit,
            .font_weight = .number(600),
            .text_decoration = .none,
        } },
    },
};

pub const auth_title: Style = .{
    .margin = .px(0),
    .font_size = .px(22),
    .font_weight = .number(600),
    .letter_spacing = .em(-0.015),
};

pub const auth_methods: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .gap = .px(10),
};

pub const auth_link: Style = .{
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(13),
    .text_align = .center,
};

pub const auth_or: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(12),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12.5),
    .nest = &.{
        .{ "&::before, &::after", .{
            .content = .raw("\"\""),
            .flex = .number(1),
            .height = .px(1),
            .background = .variable(prefix ++ "border"),
        } },
    },
};

pub const check: Style = .{
    .display = .flex,
    .align_items = .flex_start,
    .gap = .px(10),
    .cursor = .pointer,
    .nest = &.{
        .{ "> span", .{
            .display = .grid,
            .gap = .px(2),
            .font_weight = .number(500),
        } },
        .{ "small", .{ .font_weight = .number(400) } },
        .{ "&:has(:disabled)", .{
            .opacity = .number(0.5),
            .cursor = .not_allowed,
        } },
    },
};

pub const boxes: []const Nested = &.{
    .{ sel(".checkbox, .radio"), .{
        .appearance = .none,
        .display = .grid,
        .flex = .none,
        .place_content = .center,
        .width = .px(16),
        .height = .px(16),
        .margin = .join(&.{ .px(2), .px(0), .px(0) }),
        .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "input") }),
        .background = .variable(prefix ++ "background"),
        .box_shadow = .raw(shadow_xs),
        .color = .variable(prefix ++ "primary-foreground"),
        .cursor = .inherit,
    } },
    .{ sel(":is(.checkbox, .radio):is(:checked, :indeterminate)"), .{
        .border_color = .variable(prefix ++ "primary"),
        .background = .variable(prefix ++ "primary"),
    } },
    .{ sel(".radio:indeterminate:not(:checked)"), .{
        .border_color = .variable(prefix ++ "input"),
        .background = .variable(prefix ++ "background"),
    } },
};

pub const checkbox: Style = .{
    .border_radius = .px(4),
    .nest = &.{
        .{ "&:is(:checked, :indeterminate)::before", .{
            .content = .raw("\"\""),
            .width = .px(12),
            .height = .px(12),
            .background = .currentcolor,
            .extra = "clip-path: polygon(14% 44%, 0 65%, 50% 100%, 100% 16%, 80% 0%, 43% 62%); ",
        } },
        .{ "&:indeterminate::before", .{ .extra = "clip-path: inset(5px 1px); " } },
    },
};

pub const radio: Style = .{
    .border_radius = .px(999),
    .nest = &.{
        .{ "&:checked::before", .{
            .content = .raw("\"\""),
            .width = .px(8),
            .height = .px(8),
            .border_radius = .px(999),
            .background = .currentcolor,
        } },
    },
};

pub const @"switch": Style = .{
    .appearance = .none,
    .flex = .none,
    .width = .px(32),
    .height = .px(18),
    .margin = .join(&.{ .px(1), .px(0), .px(0) }),
    .padding = .px(1),
    .border = .join(&.{ .px(1), .solid, .transparent }),
    .border_radius = .px(999),
    .background = .variable(prefix ++ "input"),
    .box_shadow = .raw(shadow_xs),
    .cursor = .inherit,
    .transition = .raw("background 0.15s"),
    .nest = &.{
        .{ "&::before", .{
            .content = .raw("\"\""),
            .display = .block,
            .width = .px(14),
            .height = .px(14),
            .border_radius = .px(999),
            .background = .variable(prefix ++ "background"),
            .transition = .raw("transform 0.15s"),
        } },
        .{ "&:checked", .{ .background = .variable(prefix ++ "primary") } },
        .{ "&:checked::before", .{
            .background = .variable(prefix ++ "primary-foreground"),
            .transform = .raw("translateX(14px)"),
        } },
    },
};

pub const slider: Style = .{
    .width = .percent(100),
    .height = .px(16),
    .margin = .px(0),
    .accent_color = .variable(prefix ++ "primary"),
    .cursor = .pointer,
};

pub const choices: Style = .{
    .display = .grid,
    .gap = .px(12),
    .margin = .px(0),
    .padding = .px(0),
    .border = .px(0),
    .nest = &.{
        .{ "> legend", .{
            .margin_bottom = .px(10),
            .padding = .px(0),
            .font_size = .px(14),
            .font_weight = .number(500),
        } },
    },
};

pub const toggle_group: Style = .{
    .display = .inline_flex,
    .gap = .px(2),
    .margin = .px(0),
    .padding = .px(3),
    .border = .px(0),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "muted"),
    .nest = &.{
        .{ "label", .{
            .display = .inline_flex,
            .align_items = .center,
            .gap = .px(6),
            .height = .px(30),
            .padding = .join(&.{ .px(0), .px(12) }),
            .border = .join(&.{ .px(1), .solid, .transparent }),
            .border_radius = .raw(radius(-2)),
            .color = .variable(prefix ++ "muted-foreground"),
            .font_weight = .number(500),
            .white_space = .nowrap,
            .cursor = .pointer,
        } },
        .{ "label:hover, label:has(:checked)", .{ .color = .variable(prefix ++ "foreground") } },
        .{ "label:has(:checked)", .{
            .background = .variable(prefix ++ "background"),
            .box_shadow = .raw(shadow_xs),
        } },
        .{ "input", .{
            .position = .absolute,
            .opacity = .number(0),
            .pointer_events = .none,
        } },
    },
};

pub const accordion: Style = .{
    .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .nest = &.{
        .{ "> summary", .{
            .display = .flex,
            .align_items = .center,
            .justify_content = .space_between,
            .gap = .px(12),
            .padding = .join(&.{ .px(14), .px(2) }),
            .border_radius = .raw(radius(-2)),
            .font_weight = .number(500),
            .list_style = .none,
            .cursor = .pointer,
        } },
        .{ "> summary:hover", .{ .text_decoration = .underline } },
        .{ "> summary::-webkit-details-marker", .{ .display = .none } },
        .{ sel("> summary > .icon"), .{
            .color = .variable(prefix ++ "muted-foreground"),
            .transition = .raw("transform 0.15s"),
        } },
        .{ sel("&[open] > summary > .icon"), .{ .transform = .raw("rotate(90deg)") } },
        .{ "> div", .{ .padding = .join(&.{ .px(0), .px(2), .px(16) }) } },
    },
};

pub const dialog: Style = .{
    .width = .raw("min(480px, calc(100% - 32px))"),
    .max_height = .raw("calc(100dvh - 32px)"),
    .padding = .px(24),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .raw(radius(4)),
    .background = .variable(prefix ++ "popover"),
    .box_shadow = .raw(shadow_md),
    .color = .variable(prefix ++ "popover-foreground"),
    .overflow = .auto,
    .nest = &.{
        .{ "&::backdrop", .{
            .background = .raw("rgb(0 0 0 / 0.4)"),
            .extra = "backdrop-filter: blur(2px); ",
        } },
        .{ "&[open]", .{ .animation = .raw(prefix ++ "pop 0.15s ease-out") } },
        .{ ":is(&.is-left, &.is-right)", .{
            .width = .raw("min(380px, 88vw)"),
            .height = .dvh(100),
            .max_height = .none,
            .margin = .px(0),
            .border_width = .px(0),
            .border_radius = .px(0),
        } },
        .{ "&.is-left", .{ .border_right_width = .px(1) } },
        .{ "&.is-right", .{
            .margin_left = .auto,
            .border_left_width = .px(1),
        } },
        .{ "&.is-bottom", .{
            .width = .percent(100),
            .max_width = .none,
            .max_height = .dvh(80),
            .margin = .raw("auto 0 0"),
            .border_width = .raw("1px 0 0"),
            .border_radius = .raw(radius(4) ++ " " ++ radius(4) ++ " 0 0"),
        } },
        .{ "&.is-bottom[open]", .{ .animation = .raw(prefix ++ "from-bottom 0.2s ease-out") } },
        .{ "&.is-left[open]", .{ .animation = .raw(prefix ++ "from-left 0.2s ease-out") } },
        .{ "&.is-right[open]", .{ .animation = .raw(prefix ++ "from-right 0.2s ease-out") } },
    },
};

pub const dialog_head: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1fr) auto"),
    .align_items = .start,
    .gap = .px(12),
    .margin_bottom = .px(16),
    .nest = &.{
        .{ "h2", .{
            .margin = .px(0),
            .font_size = .px(18),
            .font_weight = .number(600),
            .line_height = .number(1.35),
        } },
        .{ "p", .{
            .margin = .join(&.{ .px(6), .px(0), .px(0) }),
            .color = .variable(prefix ++ "muted-foreground"),
        } },
        .{ sel(".btn"), .{ .margin = .join(&.{ .px(-6), .px(-8), .px(0), .px(0) }) } },
    },
};

pub const dialog_foot: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .justify_content = .flex_end,
    .gap = .px(8),
    .margin_top = .px(20),
};

pub const popover: Style = .{
    .width = .raw("max-content"),
    .max_width = .raw("min(320px, calc(100vw - 16px))"),
    .margin = .join(&.{ .px(6), .px(0) }),
    .padding = .px(16),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .raw(radius(-2)),
    .background = .variable(prefix ++ "popover"),
    .box_shadow = .raw(shadow_md),
    .color = .variable(prefix ++ "popover-foreground"),
    .extra = "inset: auto; position-area: bottom span-right; position-try-fallbacks: flip-block, flip-inline; ",
    .nest = &.{
        .{ "&:popover-open", .{ .animation = .raw(prefix ++ "pop 0.12s ease-out") } },
        .{ sel("&:has(> .menu-item)"), .{ .padding = .px(6) } },
    },
};

pub const tooltip: Style = .{
    .position = .relative,
    .display = .inline_flex,
    .nest = &.{
        .{ "> [role=tooltip]", .{
            .position = .absolute,
            .z_index = .number(50),
            .bottom = .raw("calc(100% + 6px)"),
            .left = .percent(50),
            .width = .raw("max-content"),
            .max_width = .px(240),
            .padding = .join(&.{ .px(5), .px(10) }),
            .border_radius = .raw(radius(-4)),
            .background = .variable(prefix ++ "foreground"),
            .color = .variable(prefix ++ "background"),
            .font_size = .px(12),
            .transform = .raw("translateX(-50%)"),
            .visibility = .hidden,
            .opacity = .number(0),
            .pointer_events = .none,
            .transition = .raw("opacity 0.12s"),
        } },
        .{ "&:is(:hover, :focus-within) > [role=tooltip]", .{
            .visibility = .visible,
            .opacity = .number(1),
            .extra = "transition-delay: 0.3s; ",
        } },
    },
};

pub const toast: Style = .{
    .position = .fixed,
    .z_index = .number(60),
    .right = .px(16),
    .bottom = .px(16),
    .display = .flex,
    .align_items = .center,
    .gap = .px(10),
    .max_width = .raw("min(380px, calc(100vw - 32px))"),
    .padding = .join(&.{ .px(12), .px(16) }),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "popover"),
    .box_shadow = .raw(shadow_md),
    .color = .variable(prefix ++ "popover-foreground"),
    .font_weight = .number(500),
    .animation = .raw(prefix ++ "toast 6s ease-out forwards"),
    .nest = &.{
        .{ "&:is(:hover, :focus-within)", .{ .extra = "animation-play-state: paused; " } },
        .{ sel("&.is-ok > .icon"), .{ .color = .variable(prefix ++ "success") } },
        .{ sel("&.is-warn > .icon"), .{ .color = .variable(prefix ++ "warning") } },
        .{ sel("&.is-err > .icon"), .{ .color = .variable(prefix ++ "destructive") } },
    },
};

pub const spinner: Style = .{
    .display = .inline_block,
    .flex = .none,
    .width = .px(16),
    .height = .px(16),
    .border = .raw("2px solid currentColor"),
    .border_right_color = .transparent,
    .border_radius = .px(999),
    .animation = .raw(prefix ++ "spin 0.7s linear infinite"),
    .nest = &.{
        .{ "&.is-filling", .{
            .border = .px(0),
            .background = .raw("conic-gradient(currentColor calc(var(--percent) * 1%), " ++ mix("currentColor", 22, "transparent") ++ " 0)"),
            .animation = .none,
            .extra = "mask: radial-gradient(farthest-side, transparent calc(100% - 3px), #000 calc(100% - 2.5px)); ",
        } },
    },
};

/// Keeps its size in a flex row, and never shrinks to nothing in a box without a width.
pub const skeleton: Style = .{
    .display = .block,
    .flex = .none,
    .min_width = .px(16),
    .max_width = .percent(100),
    .height = .px(16),
    .border_radius = .raw(radius(-2)),
    .background = .raw("linear-gradient(90deg, transparent 25%, " ++ mix(ref("foreground"), 8, "transparent") ++ " 50%, transparent 75%) 0 0 / 200% 100% " ++ mix(ref("foreground"), 9, ref("background"))),
    .animation = .raw(prefix ++ "shimmer 1.8s linear infinite"),
    .nest = &.{.{ "&.is-circle", .{ .border_radius = .px(999) } }},
};

pub const skeleton_text: Style = .{
    .display = .grid,
    .gap = .px(10),
    .min_width = .px(120),
    .max_width = .percent(100),
    .nest = &.{
        .{ sel("> .skeleton"), .{ .height = .px(12) } },
        .{ sel("> .skeleton:last-child:not(:first-child)"), .{ .width = .percent(60) } },
    },
};

pub const separator: Style = .{
    .width = .percent(100),
    .height = .px(1),
    .margin = .join(&.{ .px(16), .px(0) }),
    .border = .px(0),
    .background = .variable(prefix ++ "border"),
};

pub const kbd: Style = .{
    .display = .inline_grid,
    .place_items = .center,
    .min_width = .px(20),
    .height = .px(20),
    .padding = .join(&.{ .px(0), .px(5) }),
    .border_radius = .raw(radius(-4)),
    .background = .variable(prefix ++ "muted"),
    .color = .variable(prefix ++ "muted-foreground"),
    .font = .join(&.{ .number(500), .raw("12px/1"), .variable(prefix ++ "font-sans") }),
};

pub const combobox: Style = .{
    .position = .relative,
    .nest = &.{
        .{ "> ul", .{
            .position = .absolute,
            .z_index = .number(20),
            .top = .raw("calc(100% + 4px)"),
            .left = .px(0),
            .right = .px(0),
            .max_height = .px(260),
            .margin = .px(0),
            .padding = .px(4),
            .overflow_y = .auto,
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .border_radius = .raw(radius(-2)),
            .background = .variable(prefix ++ "popover"),
            .box_shadow = .raw(shadow_md),
            .color = .variable(prefix ++ "popover-foreground"),
            .list_style = .none,
        } },
        .{ "li", .{
            .padding = .join(&.{ .px(6), .px(8) }),
            .border_radius = .raw(radius(-4)),
            .cursor = .pointer,
        } },
        .{ "li:hover, li.is-active", .{
            .background = .variable(prefix ++ "accent"),
            .color = .variable(prefix ++ "accent-foreground"),
        } },
        .{ "li[aria-selected=true]", .{ .font_weight = .number(600) } },
        .{ "li:not([role=option])", .{
            .color = .variable(prefix ++ "muted-foreground"),
            .pointer_events = .none,
        } },
    },
};

pub const keys: Style = .{ .display = .inline_flex, .gap = .px(4) };

pub const avatar_group: Style = .{
    .display = .inline_flex,
    .nest = &.{
        .{ "> * + *", .{ .margin_left = .px(-8) } },
        .{ sel(".avatar"), .{ .box_shadow = .raw("0 0 0 2px " ++ ref("background")) } },
        .{ sel(".avatar.is-more"), .{
            .background = .variable(prefix ++ "muted"),
            .color = .variable(prefix ++ "muted-foreground"),
        } },
    },
};

pub const item_group: Style = .{
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .nest = &.{
        .{ "> * + *", .{ .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }) } },
        .{ "> form", .{ .margin = .px(0) } },
    },
};

pub const item: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(12),
    .padding = .join(&.{ .px(12), .px(16) }),
};

pub const item_text: Style = .{
    .display = .grid,
    .flex = .number(1),
    .gap = .px(2),
    .min_width = .px(0),
};

pub const item_title: Style = .{
    .overflow = .hidden,
    .color = .inherit,
    .font_weight = .number(500),
    .text_decoration = .none,
    .text_overflow = .ellipsis,
    .nest = &.{.{ "&[href]:hover", .{ .text_decoration = .underline } }},
};

pub const details: Style = .{
    .margin = .px(0),
    .nest = &.{
        .{ "> div", .{
            .display = .grid,
            .grid_template_columns = .raw("minmax(100px, 1fr) minmax(0, 2fr)"),
            .gap = .px(16),
            .padding = .join(&.{ .px(10), .px(0) }),
        } },
        .{ "> div + div", .{ .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }) } },
        .{ "dt", .{ .color = .variable(prefix ++ "muted-foreground") } },
        .{ "dd", .{ .margin = .px(0), .extra = "overflow-wrap: anywhere; " } },
    },
};

pub const timeline: Style = .{
    .margin = .px(0),
    .padding = .px(0),
    .list_style = .none,
    .nest = &.{
        .{ "> li", .{
            .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "muted-foreground") }},
            .position = .relative,
            .padding = .join(&.{ .px(0), .px(0), .px(20), .px(24) }),
        } },
        .{ "> li.is-ok", .{ .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "success") }} } },
        .{ "> li.is-warn", .{ .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "warning") }} } },
        .{ "> li.is-err", .{ .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "destructive") }} } },
        .{ "> li::before", .{
            .content = .raw("\"\""),
            .position = .absolute,
            .top = .px(6),
            .left = .px(2),
            .width = .px(9),
            .height = .px(9),
            .border_radius = .px(999),
            .background = .variable(prefix ++ "tone"),
        } },
        .{ "> li:not(:last-child)::after", .{
            .content = .raw("\"\""),
            .position = .absolute,
            .top = .px(20),
            .bottom = .px(-2),
            .left = .px(6),
            .width = .px(1),
            .background = .variable(prefix ++ "border"),
        } },
        .{ "strong", .{ .font_weight = .number(500) } },
        .{ "time", .{ .margin_left = .px(8) } },
        .{ "> li > div", .{ .color = .variable(prefix ++ "muted-foreground") } },
    },
};

pub const steps: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .gap = .join(&.{ .px(12), .px(24) }),
    .margin = .px(0),
    .padding = .px(0),
    .list_style = .none,
    .nest = &.{
        .{ "> li", .{
            .display = .flex,
            .align_items = .center,
            .gap = .px(8),
            .color = .variable(prefix ++ "muted-foreground"),
        } },
        .{ "> li:is(.is-done, [aria-current])", .{ .color = .variable(prefix ++ "foreground") } },
        .{ "> li[aria-current]", .{ .font_weight = .number(500) } },
        .{ "a", .{ .color = .inherit } },
        .{ "small", .{ .display = .block, .font_weight = .number(400) } },
        .{ sel("> li:is(.is-done, [aria-current]) .step-mark"), .{
            .border_color = .variable(prefix ++ "primary"),
            .background = .variable(prefix ++ "primary"),
            .color = .variable(prefix ++ "primary-foreground"),
        } },
    },
};

pub const step_mark: Style = .{
    .display = .grid,
    .flex = .none,
    .place_items = .center,
    .width = .px(24),
    .height = .px(24),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .px(999),
    .font_size = .px(12),
    .font_weight = .number(600),
};

pub const aspect: Style = .{
    .overflow = .hidden,
    .border_radius = .variable(prefix ++ "radius"),
    .nest = &.{.{ "> *", .{
        .display = .block,
        .width = .percent(100),
        .height = .percent(100),
        .object_fit = .cover,
    } }},
};

pub const gallery: Style = .{
    .display = .grid,
    .gap = .px(24),
    .nest = &.{
        .{ "> section > header", .{ .display = .flex, .align_items = .baseline, .gap = .px(8), .margin_bottom = .px(10) } },
        .{ "h2", .{ .margin = .px(0), .font_size = .px(15), .font_weight = .number(600) } },
        .{ "> section > header > span", .{ .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12.5) } },
        .{ ":is(ul, ul ul)", .{
            .display = .grid,
            .grid_template_columns = .raw("repeat(auto-fill, minmax(min(140px, 30%), 1fr))"),
            .gap = .px(6),
            .margin = .px(0),
            .padding = .px(0),
            .list_style = .none,
        } },
        .{ ":is(li, li + li)", .{ .margin = .px(0) } },
        .{ "li > a", .{
            .position = .relative,
            .display = .grid,
            .place_items = .center,
            .overflow = .hidden,
            .border_radius = .raw(radius(-4)),
            .background = .variable(prefix ++ "muted"),
            .color = .variable(prefix ++ "muted-foreground"),
            .extra = "aspect-ratio: 1; ",
        } },
        .{ "li > a:focus-visible", focused },
        .{ "li > a > :is(img, video)", .{ .position = .absolute, .inset = .px(0), .width = .percent(100), .height = .percent(100), .object_fit = .cover, .extra = "transition: transform 0.2s; " } },
        .{ "li > a:hover > :is(img, video)", .{ .transform = .raw("scale(1.04)") } },
        // Over the picture, to tell a video from a photo.
        .{ "li > a > i", .{
            .position = .absolute,
            .right = .px(6),
            .bottom = .px(6),
            .display = .grid,
            .place_items = .center,
            .width = .px(24),
            .height = .px(24),
            .border_radius = .px(999),
            .background = .raw("rgb(0 0 0 / 0.6)"),
            .color = .raw("#fff"),
        } },
        .{ sel("li > a > i > .icon"), .{ .width = .px(12), .height = .px(12) } },
    },
};

pub const lightbox: Style = .{
    .position = .fixed,
    .z_index = .number(50),
    .inset = .px(0),
    .display = .grid,
    .grid_template_rows = .raw("auto minmax(0, 1fr)"),
    .background = .raw("rgb(0 0 0 / 0.96)"),
    .color = .raw("#fff"),
    .nest = &.{
        .{ "> header", .{ .display = .flex, .align_items = .center, .gap = .px(12), .padding = .raw("10px 16px") } },
        .{ "> header > div:first-child", .{ .display = .grid, .flex = .number(1), .min_width = .px(0) } },
        .{ "> header > div:first-child > *", .{ .overflow = .hidden, .text_overflow = .ellipsis, .white_space = .nowrap } },
        .{ "> header small", .{ .font_size = .px(12.5), .color = .raw("rgb(255 255 255 / 0.65)") } },
        .{ "> figure", .{ .display = .grid, .place_items = .center, .min_width = .px(0), .min_height = .px(0), .margin = .px(0), .padding = .raw("0 64px 24px") } },
        .{ "> figure > :is(img, video)", .{ .max_width = .percent(100), .max_height = .percent(100), .min_height = .px(0), .object_fit = .contain, .border_radius = .variable(prefix ++ "radius") } },
        .{ sel(".btn"), .{ .color = .inherit } },
        .{ sel(".btn:hover"), .{ .background = .raw("rgb(255 255 255 / 0.15)"), .color = .inherit } },
        .{ sel("> .btn"), .{ .position = .absolute, .top = .percent(50) } },
        .{ "> [rel=prev]", .{ .left = .px(14) } },
        .{ "> [rel=next]", .{ .right = .px(14) } },
        .{ "@media (max-width: 900px)", .{ .nest = &.{.{ "> figure", .{ .padding = .raw("0 0 56px") } }} } },
    },
};

pub const carousel: Style = .{
    .display = .flex,
    .gap = .px(12),
    .width = .percent(100),
    .overflow_x = .auto,
    .extra = "scroll-snap-type: x mandatory; scroll-behavior: smooth; ",
    .nest = &.{
        .{ "> *", .{ .flex = .raw("0 0 min(85%, 320px)"), .extra = "scroll-snap-align: start; " } },
        .{ "&:focus-visible", focused },
    },
};

pub const hover_card: Style = .{
    .position = .relative,
    .display = .inline_flex,
    .nest = &.{
        .{ sel("&:is(:hover, :focus-within) > .hover-panel"), .{
            .visibility = .visible,
            .opacity = .number(1),
            .extra = "transition-delay: 0.3s; ",
        } },
    },
};

pub const hover_panel: Style = .{
    .position = .absolute,
    .z_index = .number(50),
    .top = .percent(100),
    .left = .px(0),
    .display = .block,
    .width = .raw("max-content"),
    .max_width = .raw("min(320px, calc(100vw - 32px))"),
    .padding = .px(16),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "popover"),
    .box_shadow = .raw(shadow_md),
    .color = .variable(prefix ++ "popover-foreground"),
    .visibility = .hidden,
    .opacity = .number(0),
    .transition = .raw("opacity 0.12s, visibility 0.12s"),
};

pub const file: Style = .{
    .padding = .px(4),
    .cursor = .pointer,
    .nest = &.{.{ "&::file-selector-button", .{
        .height = .px(26),
        .margin_right = .px(10),
        .padding = .join(&.{ .px(0), .px(10) }),
        .border = .px(0),
        .border_radius = .raw(radius(-4)),
        .background = .variable(prefix ++ "secondary"),
        .color = .variable(prefix ++ "secondary-foreground"),
        .font = .inherit,
        .font_size = .px(13),
        .cursor = .pointer,
    } }},
};

pub const input_group: Style = .{
    .display = .flex,
    .align_items = .center,
    .width = .percent(100),
    .min_height = .px(36),
    .overflow = .hidden,
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "input") }),
    .border_radius = .raw(radius(-2)),
    .background = .variable(prefix ++ "background"),
    .box_shadow = .raw(shadow_xs),
    .nest = &.{
        .{ "&:has(:focus-visible)", focused },
        .{ "&:has([aria-invalid=true])", .{ .border_color = .variable(prefix ++ "destructive") } },
        .{ sel("> :is(.input, .select)"), .{
            .flex = .number(1),
            .height = .px(34),
            .border = .px(0),
            .border_radius = .px(0),
            .box_shadow = .none,
            .extra = "outline: none; ",
        } },
        .{ "> span", .{
            .display = .inline_flex,
            .flex = .none,
            .align_items = .center,
            .padding = .join(&.{ .px(0), .px(10) }),
            .color = .variable(prefix ++ "muted-foreground"),
        } },
        .{ sel("> span:has(> .btn)"), .{ .padding = .px(2) } },
        .{ sel("> span > .btn"), .{ .height = .px(30) } },
        .{ "> button", .{
            .height = .px(34),
            .padding = .join(&.{ .px(0), .px(12) }),
            .border = .px(0),
            .background = .none,
            .color = .variable(prefix ++ "muted-foreground"),
            .font = .inherit,
            .font_size = .px(13),
            .cursor = .pointer,
        } },
    },
};

pub const banner: Style = .{
    .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "primary") }},
    .display = .flex,
    .flex_wrap = .wrap,
    .align_items = .center,
    .justify_content = .center,
    .gap = .join(&.{ .px(8), .px(16) }),
    .width = .percent(100),
    .padding = .join(&.{ .px(10), .px(16) }),
    .border_bottom = .join(&.{ .px(1), .solid, .raw(mix(ref("tone"), 30, ref("border"))) }),
    .background = .raw(mix(ref("tone"), 9, ref("background"))),
    .nest = &.{
        .{ "&.is-ok", .{ .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "success") }} } },
        .{ "&.is-warn", .{ .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "warning") }} } },
        .{ "&.is-err", .{ .vars = &.{.{ prefix ++ "tone", .variable(prefix ++ "destructive") }} } },
    },
};

pub const section: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1fr) minmax(0, 2fr)"),
    .gap = .join(&.{ .px(16), .px(32) }),
    .width = .percent(100),
    .padding = .join(&.{ .px(24), .px(0) }),
    .nest = &.{
        .{ sel("& + .section"), .{ .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }) } },
        .{ mobile, .{ .grid_template_columns = .raw("minmax(0, 1fr)") } },
    },
};

pub const section_title: Style = .{
    .margin = .raw("0 0 4px"),
    .font_size = .px(15),
    .font_weight = .number(600),
};

pub const section_body: Style = .{ .min_width = .px(0) };

pub const error_page: Style = .{
    .display = .grid,
    .align_content = .center,
    .justify_items = .center,
    .gap = .px(8),
    .min_height = .raw("min(100dvh, 560px)"),
    .padding = .px(24),
    .text_align = .center,
    .nest = &.{.{ sel("> .actions"), .{ .justify_content = .center, .margin_top = .px(16) } }},
};

pub const error_code: Style = .{
    .margin = .px(0),
    .color = .variable(prefix ++ "muted-foreground"),
    .font = .join(&.{ .number(600), .raw("14px/1"), .variable(prefix ++ "font-mono") }),
};

pub const navbar: Style = .{
    .position = .sticky,
    .z_index = .number(10),
    .top = .px(0),
    .width = .percent(100),
    .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .background = .raw(mix(ref("background"), 90, "transparent")),
    .backdrop_filter = .raw("blur(8px)"),
    .nest = &.{
        .{ "> div", .{
            .display = .flex,
            .align_items = .center,
            .gap = .px(24),
            .max_width = .px(1240),
            .min_height = .px(56),
            .margin = .join(&.{ .px(0), .auto }),
            .padding = .join(&.{ .px(0), .px(24) }),
        } },
        .{ "nav", .{
            .display = .flex,
            .flex = .number(1),
            .gap = .px(20),
            .min_width = .px(0),
            .overflow_x = .auto,
            .scrollbar_width = .none,
        } },
        .{ "nav a", .{
            .color = .variable(prefix ++ "muted-foreground"),
            .text_decoration = .none,
            .white_space = .nowrap,
        } },
        .{ "nav a:is(:hover, [aria-current])", .{ .color = .variable(prefix ++ "foreground") } },
        .{ mobile, .{ .nest = &.{.{ "> div", .{ .gap = .px(14), .padding = .join(&.{ .px(0), .px(16) }) } }} } },
    },
};

pub const navbar_brand: Style = .{
    .flex = .none,
    .font_weight = .number(600),
    .nest = &.{.{ "a", .{
        .display = .flex,
        .align_items = .center,
        .gap = .px(10),
        .color = .inherit,
        .text_decoration = .none,
    } }},
};

pub const calendar: Style = .{
    .width = .percent(100),
    .nest = &.{
        .{ "> header", .{
            .display = .flex,
            .align_items = .center,
            .gap = .px(4),
            .min_height = .px(36),
            .margin_bottom = .px(8),
        } },
        .{ "> header strong", .{ .flex = .number(1), .font_weight = .number(600) } },
        .{ "> ol", .{
            .display = .grid,
            .grid_template_columns = .raw("repeat(7, minmax(0, 1fr))"),
            .margin = .px(0),
            .padding = .px(0),
            .list_style = .none,
        } },
    },
};

pub const calendar_names: Style = .{
    .padding_bottom = .px(6),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12),
    .text_align = .center,
};

pub const calendar_days: Style = .{
    .gap = .px(2),
    .nest = &.{
        .{ "time", .{
            .display = .grid,
            .place_items = .center,
            .width = .px(32),
            .height = .px(32),
            .border_radius = .raw(radius(-2)),
            .font_variant_numeric = .tabular_nums,
        } },
        .{ "li", .{ .display = .grid, .min_width = .px(0), .justify_items = .center } },
        .{ "a", .{ .color = .inherit, .text_decoration = .none } },
        .{ "a:hover > time", .{ .background = .variable(prefix ++ "accent") } },
        .{ "li[aria-current] time", .{ .box_shadow = .raw("inset 0 0 0 1px " ++ ref("primary")), .font_weight = .number(600) } },
        .{ "li.is-selected time", .{
            .background = .variable(prefix ++ "primary"),
            .color = .variable(prefix ++ "primary-foreground"),
        } },
        .{ "&.is-full li", .{
            .align_content = .start,
            .justify_items = .stretch,
            .gap = .px(2),
            .min_height = .px(92),
            .padding = .px(4),
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .border_radius = .raw(radius(-4)),
        } },
    },
};

pub const calendar_event: Style = .{
    .display = .block,
    .overflow = .hidden,
    .padding = .join(&.{ .px(1), .px(6) }),
    .border_radius = .raw(radius(-6)),
    .background = .raw(mix(ref("primary"), 12, ref("card"))),
    .font_size = .px(12),
    .text_overflow = .ellipsis,
    .white_space = .nowrap,
};

pub const command_open: Style = .{
    .color = .variable(prefix ++ "muted-foreground"),
    .font_weight = .number(400),
    .nest = &.{
        .{ "> span", .{ .min_width = .px(80), .text_align = .left } },
        .{ mobile, .{ .nest = &.{.{ "> kbd", .{ .display = .none } }} } },
    },
};

pub const command: Style = .{
    .width = .raw("min(560px, calc(100% - 32px))"),
    .margin_top = .raw("min(12vh, 120px)"),
    .padding = .px(0),
    .overflow = .hidden,
};

pub const command_box: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(10),
    .padding = .join(&.{ .px(0), .px(16) }),
    .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .nest = &.{
        .{ "> input", .{
            .flex = .number(1),
            .min_width = .px(0),
            .height = .px(48),
            .border = .px(0),
            .background = .none,
            .color = .inherit,
            .font = .inherit,
            .extra = "outline: none; ",
        } },
    },
};

pub const command_list: Style = .{
    .max_height = .px(340),
    .padding = .px(6),
    .overflow_y = .auto,
    .nest = &.{
        .{ "> a", .{
            .display = .flex,
            .align_items = .center,
            .justify_content = .space_between,
            .gap = .px(12),
            .padding = .join(&.{ .px(8), .px(10) }),
            .border_radius = .raw(radius(-2)),
            .color = .inherit,
            .text_decoration = .none,
        } },
        .{ "> a:is(:hover, .is-active)", .{
            .background = .variable(prefix ++ "accent"),
            .color = .variable(prefix ++ "accent-foreground"),
        } },
        .{ "> p", .{ .padding = .px(16), .text_align = .center } },
    },
};

pub const drawer: Style = .{
    .width = .raw("min(420px, 88vw)"),
    .height = .dvh(100),
    .max_width = .none,
    .max_height = .none,
    .margin = .px(0),
    .padding = .px(0),
    .border = .raw("0 solid " ++ ref("border")),
    .background = .variable(prefix ++ "popover"),
    .box_shadow = .raw(shadow_md),
    .color = .variable(prefix ++ "popover-foreground"),
    .overflow = .hidden,
    .nest = &.{
        // Not on the closed one, which has to stay hidden.
        .{ "&[open]", .{ .display = .flex, .flex_direction = .column } },
        .{ "&::backdrop", .{ .background = .raw("rgb(0 0 0 / 0.4)"), .extra = "backdrop-filter: blur(2px); " } },
        .{ "&.is-sm", .{ .width = .raw("min(320px, 88vw)") } },
        .{ "&.is-lg", .{ .width = .raw("min(640px, 92vw)") } },
        .{ "&.is-right", .{ .margin_left = .auto, .border_left_width = .px(1) } },
        .{ "&.is-left", .{ .border_right_width = .px(1) } },
        .{ "&.is-right[open]", .{ .animation = .raw(prefix ++ "from-right 0.2s ease-out") } },
        .{ "&.is-left[open]", .{ .animation = .raw(prefix ++ "from-left 0.2s ease-out") } },
        .{ "&.is-bottom", drawer_sheet },
        .{ "&.is-bottom[open]", .{ .animation = .raw(prefix ++ "from-bottom 0.2s ease-out") } },
        .{ "@media (max-width: 640px)", .{ .nest = &.{
            .{ "&:is(.is-left, .is-right)", drawer_sheet },
            .{ "&:is(.is-left, .is-right)[open]", .{ .animation = .raw(prefix ++ "from-bottom 0.2s ease-out") } },
        } } },
        .{ sel("> .dialog-head"), .{ .margin = .px(0), .padding = .join(&.{ .px(20), .px(24), .px(16) }) } },
        .{ sel("> .dialog-foot"), .{ .margin = .px(0), .padding = .join(&.{ .px(16), .px(24) }), .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }) } },
    },
};

const drawer_sheet: Style = .{
    .width = .percent(100),
    .height = .auto,
    .max_height = .dvh(85),
    .margin = .raw("auto 0 0"),
    .border_width = .raw("1px 0 0"),
    .border_radius = .raw(radius(4) ++ " " ++ radius(4) ++ " 0 0"),
};

pub const drawer_body: Style = .{
    .flex = .raw("1 1 auto"),
    .min_height = .px(0),
    .padding = .join(&.{ .px(4), .px(24), .px(24) }),
    .overflow_y = .auto,
    .extra = "overscroll-behavior: contain; ",
};

pub const date_picker: Style = .{
    .display = .inline_block,
    .max_width = .percent(100),
    .nest = &.{
        .{ sel("> .btn"), .{ .justify_content = .flex_start, .min_width = .px(180), .font_weight = .number(400) } },
    },
};

pub const date_panel: Style = .{
    .max_width = .raw("calc(100vw - 16px)"),
    .padding = .px(12),
    .nest = &.{
        .{ "&:popover-open", .{ .display = .flex, .gap = .px(12) } },
        .{ "@media (max-width: 640px)", .{ .nest = &.{.{ "&:popover-open", .{ .flex_direction = .column } }} } },
    },
};

pub const date_presets: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .gap = .px(2),
    .min_width = .px(130),
    .nest = &.{
        .{ "@media (max-width: 640px)", .{ .flex_direction = .row, .flex_wrap = .wrap, .nest = &.{.{ sel("> .menu-item"), .{ .width = .auto } }} } },
    },
};

pub const date_month: Style = .{
    .nest = &.{
        .{ "> header", .{ .display = .flex, .align_items = .center, .gap = .px(4), .margin_bottom = .px(8) } },
        .{ sel("> header .select"), .{ .flex = .number(1), .width = .auto, .min_width = .px(0), .height = .px(32) } },
        .{ "> footer", .{ .display = .flex, .justify_content = .space_between, .margin_top = .px(8) } },
        .{ "table", .{ .border_collapse = .collapse, .border_radius = .raw(radius(-4)) } },
        .{ "th", .{ .padding = .join(&.{ .px(4), .px(0) }), .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12), .font_weight = .number(400) } },
        .{ "td", .{ .padding = .join(&.{ .px(1), .px(0) }), .text_align = .center } },
        .{ "td > span", .{
            .display = .grid,
            .place_items = .center,
            .width = .px(36),
            .height = .px(36),
            .border_radius = .raw(radius(-2)),
            .font_variant_numeric = .tabular_nums,
            .cursor = .pointer,
        } },
        .{ "td[role]:hover > span", .{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground") } },
        .{ "td[aria-current] > span", .{ .box_shadow = .raw("inset 0 0 0 1px " ++ ref("primary")), .font_weight = .number(600) } },
        .{ "td:is(.is-between, .is-from, .is-to)", .{ .background = .raw("linear-gradient(" ++ mix(ref("primary"), 14, ref("popover")) ++ " 0 0) center / 100% 36px no-repeat") } },
        .{ "td.is-from", .{ .border_radius = .raw(radius(-2) ++ " 0 0 " ++ radius(-2)) } },
        .{ "td.is-to", .{ .border_radius = .raw("0 " ++ radius(-2) ++ " " ++ radius(-2) ++ " 0") } },
        .{ "td.is-picked > span, td.is-picked:hover > span", .{ .background = .variable(prefix ++ "primary"), .color = .variable(prefix ++ "primary-foreground") } },
        .{ "td.is-off > span, td.is-off:hover > span", .{ .background = .none, .color = .variable(prefix ++ "muted-foreground"), .opacity = .number(0.5), .cursor = .not_allowed } },
        .{ "table:focus-visible", .{ .extra = "outline: none; " } },
        .{ "table:focus-visible td.is-active > span", .{ .extra = "outline: 2px solid " ++ ref("ring") ++ "; outline-offset: 1px; " } },
    },
};

pub const notifications: Style = .{ .position = .relative, .display = .inline_flex };

pub const notifications_count: Style = .{
    .position = .absolute,
    .top = .px(1),
    .right = .px(1),
    .min_width = .px(16),
    .padding = .join(&.{ .px(0), .px(4) }),
    .border_radius = .px(999),
    .background = .variable(prefix ++ "primary"),
    .color = .variable(prefix ++ "primary-foreground"),
    .font_size = .px(10),
    .font_weight = .number(600),
    .line_height = .px(16),
    .text_align = .center,
    .pointer_events = .none,
};

pub const notifications_panel: Style = .{
    .width = .raw("min(380px, calc(100vw - 16px))"),
    .max_width = .none,
    .padding = .px(0),
    .overflow = .hidden,
    .nest = &.{
        .{ "> header", .{
            .display = .flex,
            .align_items = .center,
            .justify_content = .space_between,
            .min_height = .px(48),
            .padding = .join(&.{ .px(0), .px(16) }),
            .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
        } },
        .{ "form", .{ .margin = .px(0) } },
        .{ "> ul", .{ .max_height = .raw("min(420px, 60dvh)"), .margin = .px(0), .padding = .px(0), .overflow_y = .auto, .list_style = .none } },
        .{ "li", .{ .position = .relative, .display = .flex, .gap = .px(12), .padding = .join(&.{ .px(12), .px(32), .px(12), .px(16) }) } },
        .{ "li + li", .{ .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }) } },
        .{ "li:has(a):hover", .{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground") } },
        .{ "li > div", .{ .min_width = .px(0) } },
        .{ "li :is(a, strong)", .{ .color = .inherit, .font_weight = .number(500), .text_decoration = .none } },
        // The whole row is the link.
        .{ "li a::after", .{ .content = .raw("\"\""), .position = .absolute, .extra = "inset: 0; " } },
        .{ "li p", .{ .margin = .join(&.{ .px(2), .px(0) }), .color = .variable(prefix ++ "muted-foreground") } },
        .{ "li small", .{ .display = .block } },
        .{ "li.is-unread::before", .{
            .content = .raw("\"\""),
            .position = .absolute,
            .top = .px(18),
            .right = .px(14),
            .width = .px(8),
            .height = .px(8),
            .border_radius = .percent(50),
            .background = .variable(prefix ++ "primary"),
        } },
        .{ "> p", .{ .padding = .join(&.{ .px(32), .px(16) }), .text_align = .center } },
        .{ "> footer", .{ .padding = .px(12), .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }), .text_align = .center } },
        .{ "> footer a", .{ .color = .inherit, .font_weight = .number(500) } },
    },
};

pub const filter_bar: Style = .{
    .width = .percent(100),
    .nest = &.{
        .{ "> form", .{ .display = .flex, .flex_wrap = .wrap, .align_items = .center, .gap = .px(8), .margin = .px(0) } },
        .{ sel("> form > .input"), .{ .flex = .raw("1 1 200px"), .max_width = .px(320) } },
        .{ "> ul", .{ .display = .flex, .flex_wrap = .wrap, .align_items = .center, .gap = .px(6), .margin = .join(&.{ .px(10), .px(0), .px(0) }), .padding = .px(0), .list_style = .none } },
    },
};

pub const filter_panel: Style = .{
    .min_width = .px(200),
    .max_height = .raw("min(360px, 60dvh)"),
    .overflow_y = .auto,
    .nest = &.{.{ "&:popover-open", .{ .display = .grid, .gap = .px(10) } }},
};

pub const filter_chip: Style = .{
    .display = .inline_flex,
    .align_items = .center,
    .gap = .px(4),
    .height = .px(26),
    .padding = .join(&.{ .px(0), .px(8), .px(0), .px(10) }),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .px(999),
    .color = .inherit,
    .font_size = .px(12.5),
    .text_decoration = .none,
    .hover = &.{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground") },
    .nest = &.{
        .{ "> span", .{ .color = .variable(prefix ++ "muted-foreground") } },
        .{ sel("> .icon"), .{ .width = .px(12), .height = .px(12) } },
    },
};

pub const filter_clear: Style = .{
    .padding = .join(&.{ .px(0), .px(6) }),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12.5),
};

pub const sr_only: Style = .{
    .position = .absolute,
    .width = .px(1),
    .height = .px(1),
    .margin = .px(-1),
    .overflow = .hidden,
    .white_space = .nowrap,
    .extra = "clip-path: inset(50%); ",
};

/// One series wears the theme's chart color. More take these, in an order that color-blind readers can tell apart.
/// Setting `--chart-1` to `--chart-8` replaces them.
const palette: [8]struct { []const u8, []const u8 } = .{
    .{ "#257de0", "#338ced" },
    .{ "#f47230", "#e76624" },
    .{ "#00b894", "#00a888" },
    .{ "#f2a600", "#d28e05" },
    .{ "#ee7fac", "#e24d8b" },
    .{ "#008a17", "#0aac23" },
    .{ "#6a4ce2", "#9887ef" },
    .{ "#ec4647", "#eb6263" },
};

const series_colors: []const Nested = colors: {
    var out: []const Nested = &.{.{ ".is-series-0", .{ .vars = &.{.{ prefix ++ "series", .variable(prefix ++ "chart") }} } }};
    for (palette, 0..) |pair, i| {
        const name = std.fmt.comptimePrint(".is-series-{d}", .{i});
        const color = std.fmt.comptimePrint("var(--{s}chart-{d}, light-dark({s}, {s}))", .{ prefix, i + 1, pair[0], pair[1] });
        out = out ++ .{Nested{ "&.is-multi " ++ name, .{ .vars = &.{.{ prefix ++ "series", .raw(color) }} } }};
    }
    break :colors out ++ .{Nested{ ".is-series-8", .{ .vars = &.{.{ prefix ++ "series", .variable(prefix ++ "muted-foreground") }} } }};
};

/// Unticking a name in the legend hides its series, and pointing at a slice shows its tip.
const series_states: []const Nested = states: {
    @setEvalBranchQuota(100_000);
    var out: []const Nested = &.{};
    for (0..palette.len) |i| {
        const name = std.fmt.comptimePrint(".is-series-{d}", .{i});
        out = out ++ .{
            Nested{ sel("&:has(.chart-legend " ++ name ++ " > label > input:not(:checked)) :is(.chart-body, .chart-ring) " ++ name), .{ .display = .none } },
            Nested{ sel("&:has(:is(.chart-slice, .chart-round li)" ++ name ++ ":is(:hover, :focus-visible)) .chart-tip" ++ name), .{ .display = .grid } },
            Nested{ sel("&:has(.chart-round li" ++ name ++ ":hover) .chart-slice:not(" ++ name ++ ")"), .{ .opacity = .number(0.35) } },
        };
    }
    break :states out;
};

pub const chart: Style = .{
    .width = .percent(100),
    .margin = .px(0),
    .nest = series_colors ++ series_states ++ .{
        Nested{ "> figcaption", .{
            .display = .flex,
            .flex_wrap = .wrap,
            .justify_content = .space_between,
            .gap = .join(&.{ .px(4), .px(16) }),
            .margin_bottom = .px(12),
            .nest = &.{
                .{ "strong", .{ .font_weight = .number(600) } },
                .{ "p", .{ .margin = .px(0), .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(13) } },
            },
        } },
        Nested{ "> details", .{ .margin_top = .px(8), .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12.5) } },
        Nested{ "> details > summary", .{ .cursor = .pointer } },
    },
};

const swatch: Style = .{
    .display = .inline_block,
    .flex = .none,
    .width = .px(8),
    .height = .px(8),
    .border_radius = .px(2),
    .background = .variable(prefix ++ "series"),
};

pub const chart_legend: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .gap = .join(&.{ .px(6), .px(14) }),
    .margin = .px(0),
    .padding = .px(0),
    .list_style = .none,
    .nest = &.{
        .{ "li, label", .{
            .display = .inline_flex,
            .align_items = .center,
            .gap = .px(6),
            .margin = .px(0),
            .color = .variable(prefix ++ "muted-foreground"),
            .font_size = .px(12.5),
        } },
        .{ "i", swatch },
        .{ "b", .{ .color = .variable(prefix ++ "foreground"), .font_weight = .number(600), .font_variant_numeric = .tabular_nums } },
        .{ "small", .{ .min_width = .px(40), .font_size = .inherit, .text_align = .right, .font_variant_numeric = .tabular_nums } },
        .{ "label", .{ .cursor = .pointer } },
        .{ "input", .{ .position = .absolute, .opacity = .number(0), .pointer_events = .none } },
        .{ "label:has(:focus-visible)", focused },
        .{ "label:has(> input:not(:checked))", .{ .text_decoration = .line_through, .opacity = .number(0.6) } },
    },
};

pub const chart_area: Style = .{ .position = .relative };

/// Bars and ticks only know how far along the value axis they are, so turning the chart is up to the styles.
pub const chart_body: Style = .{
    .position = .absolute,
    .inset = .raw("8px 0 24px 48px"),
    .display = .flex,
    .nest = &.{
        .{ "&.is-horizontal", .{ .flex_direction = .column, .inset = .raw("0 8px 24px 104px") } },
        .{ "&.is-bare", .{ .inset = .raw("8px 0 0") } },
        .{ sel("&.is-bare :is(.chart-label, .chart-tick > small)"), .{ .display = .none } },
        .{ sel("&.is-gridless > .chart-tick:not(.is-zero)"), .{ .border_color = .transparent } },
        .{ "> svg", .{
            .position = .absolute,
            .inset = .px(0),
            .width = .percent(100),
            .height = .percent(100),
            .overflow = .visible,
            .pointer_events = .none,
        } },
        .{ ".line", .{
            .fill = .none,
            .stroke = .variable(prefix ++ "series"),
            .stroke_width = .number(2),
            .stroke_linecap = .round,
            .stroke_linejoin = .round,
            .vector_effect = .non_scaling_stroke,
        } },
        .{ ".area", .{ .fill = .raw(mix(ref("series"), 14, "transparent")) } },
    },
};

pub const chart_tick: Style = .{
    .position = .absolute,
    .bottom = .raw("var(--at)"),
    .left = .px(0),
    .right = .px(0),
    .border_top = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .nest = &.{
        .{ "&.is-zero", .{ .border_color = .raw(mix(ref("muted-foreground"), 45, "transparent")) } },
        .{ "> small", .{
            .position = .absolute,
            .right = .raw("calc(100% + 8px)"),
            .color = .variable(prefix ++ "muted-foreground"),
            .font_size = .px(11.5),
            .line_height = .number(1),
            .white_space = .nowrap,
            .font_variant_numeric = .tabular_nums,
            .transform = .raw("translateY(-50%)"),
        } },
        .{ ":is(&.is-x, .is-horizontal > &)", .{
            .top = .px(0),
            .right = .auto,
            .bottom = .px(0),
            .left = .raw("var(--at)"),
            .border_top = .px(0),
            .border_left = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
        } },
        .{ ":is(&.is-x, .is-horizontal > &) > small", .{
            .top = .raw("calc(100% + 8px)"),
            .right = .auto,
            .left = .px(0),
            .transform = .raw("translateX(-50%)"),
        } },
    },
};

pub const chart_mark: Style = .{
    .position = .absolute,
    .bottom = .raw("var(--at)"),
    .left = .px(0),
    .right = .px(0),
    .z_index = .number(1),
    .border_top = .raw("1.5px dashed " ++ ref("foreground")),
    .pointer_events = .none,
    .nest = &.{
        .{ "> small", .{
            .position = .absolute,
            .right = .px(0),
            .bottom = .px(3),
            .padding = .join(&.{ .px(1), .px(5) }),
            .border_radius = .px(4),
            .background = .variable(prefix ++ "card"),
            .font_size = .px(11.5),
            .white_space = .nowrap,
        } },
        .{ ".is-horizontal > &", .{
            .top = .px(0),
            .right = .auto,
            .bottom = .px(0),
            .left = .raw("var(--at)"),
            .border_top = .px(0),
            .border_left = .raw("1.5px dashed " ++ ref("foreground")),
        } },
        .{ ".is-horizontal > & > small", .{ .top = .px(0), .right = .auto, .bottom = .auto, .left = .px(4) } },
    },
};

pub const chart_column: Style = .{
    .position = .relative,
    .display = .flex,
    .flex = .raw("1 1 0"),
    .justify_content = .center,
    .gap = .px(2),
    .min_width = .px(0),
    .min_height = .px(0),
    .padding = .join(&.{ .px(0), .percent(0.6) }),
    .extra = "outline: none; ",
    .nest = &.{
        .{ "&:is(:hover, :focus-visible)", .{ .z_index = .number(2), .background = .raw(mix(ref("muted-foreground"), 8, "transparent")) } },
        .{ ".is-horizontal > &", .{ .flex_direction = .column, .padding = .join(&.{ .percent(0.6), .px(0) }) } },
        .{ "> .is-dot", .{
            .position = .absolute,
            .bottom = .raw("var(--at)"),
            .left = .percent(50),
            .width = .px(8),
            .height = .px(8),
            .border_radius = .px(999),
            .background = .variable(prefix ++ "series"),
            .box_shadow = .raw("0 0 0 2px " ++ ref("card")),
            .transform = .raw("translate(-50%, 50%)"),
            .nest = &.{
                .{ "&:not(.is-shown)", .{ .background = .transparent, .box_shadow = .none } },
                .{ "> small", value_label },
            },
        } },
        .{ "&:is(:hover, :focus-visible) > .is-dot", .{ .background = .variable(prefix ++ "series"), .box_shadow = .raw("0 0 0 2px " ++ ref("card")) } },
        .{ sel("&:is(:hover, :focus-visible) > .chart-tip"), .{ .display = .grid } },
    },
};

const value_label: Style = .{
    .position = .absolute,
    .bottom = .raw("calc(100% + 4px)"),
    .left = .percent(50),
    .color = .variable(prefix ++ "foreground"),
    .font_size = .px(11.5),
    .font_style = .normal,
    .line_height = .number(1),
    .white_space = .nowrap,
    .transform = .raw("translateX(-50%)"),
};

pub const chart_bars: Style = .{
    .position = .relative,
    .flex = .raw("1 1 0"),
    .max_width = .px(28),
    .min_width = .px(0),
    .nest = &.{
        .{ ".is-horizontal &", .{ .max_width = .none, .max_height = .px(28) } },
        .{ "&.is-stacked", .{ .max_width = .px(40) } },
        .{ "> .is-bar", .{
            .position = .absolute,
            .bottom = .raw("var(--from)"),
            .left = .px(0),
            .width = .percent(100),
            .height = .raw("var(--size)"),
            .background = .variable(prefix ++ "series"),
            .nest = &.{
                .{ "&.is-end", .{ .border_radius = .raw("4px 4px 0 0") } },
                .{ "&.is-negative", .{ .border_radius = .raw("0 0 4px 4px") } },
                .{ "> small", value_label },
                .{ "&.is-negative > small", .{ .top = .raw("calc(100% + 4px)"), .bottom = .auto } },
            },
        } },
        .{ "&.is-stacked > .is-bar:not(.is-end)", .{ .border_top = .raw("2px solid " ++ ref("card")) } },
        .{ "&.is-stacked > .is-bar > small", .{ .top = .percent(50), .bottom = .auto, .color = .hex(0xffffff), .transform = .raw("translate(-50%, -50%)") } },
        .{ ".is-horizontal & > .is-bar", .{
            .bottom = .px(0),
            .left = .raw("var(--from)"),
            .width = .raw("var(--size)"),
            .height = .percent(100),
        } },
        .{ ".is-horizontal & > .is-end", .{ .border_radius = .raw("0 4px 4px 0") } },
        .{ ".is-horizontal & > .is-negative", .{ .border_radius = .raw("4px 0 0 4px") } },
        .{ ".is-horizontal &.is-stacked > .is-bar:not(.is-end)", .{ .border_top = .px(0), .border_right = .raw("2px solid " ++ ref("card")) } },
        .{ ".is-horizontal &:not(.is-stacked) > .is-bar > small", .{ .top = .percent(50), .bottom = .auto, .left = .raw("calc(100% + 5px)"), .transform = .raw("translateY(-50%)") } },
        .{ ".is-horizontal &:not(.is-stacked) > .is-negative > small", .{ .right = .raw("calc(100% + 5px)"), .left = .auto } },
    },
};

pub const chart_label: Style = .{
    .position = .absolute,
    .top = .raw("calc(100% + 8px)"),
    .left = .percent(50),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(11.5),
    .line_height = .number(1),
    .white_space = .nowrap,
    .transform = .raw("translateX(-50%)"),
    .nest = &.{
        .{ ".is-horizontal &", .{
            .top = .percent(50),
            .right = .raw("calc(100% + 10px)"),
            .left = .auto,
            .max_width = .px(94),
            .overflow = .hidden,
            .text_overflow = .ellipsis,
            .line_height = .number(1.3),
            .transform = .raw("translateY(-50%)"),
        } },
    },
};

pub const chart_tip: Style = .{
    .position = .absolute,
    .z_index = .number(3),
    .top = .px(0),
    .left = .raw("calc(100% + 6px)"),
    .display = .none,
    .gap = .px(4),
    .min_width = .px(120),
    .padding = .join(&.{ .px(8), .px(10) }),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .raw(radius(-2)),
    .background = .variable(prefix ++ "popover"),
    .box_shadow = .raw(shadow_md),
    .color = .variable(prefix ++ "popover-foreground"),
    .font_size = .px(12.5),
    .line_height = .number(1.4),
    .text_align = .left,
    .white_space = .nowrap,
    .pointer_events = .none,
    .nest = &.{
        .{ "&.is-end", .{ .right = .raw("calc(100% + 6px)"), .left = .auto } },
        .{ ".is-horizontal &", .{ .top = .raw("calc(100% + 2px)"), .right = .auto, .left = .percent(30) } },
        .{ ".is-horizontal &.is-end", .{ .top = .auto, .bottom = .raw("calc(100% + 2px)") } },
        .{ sel(".chart-ring > &"), .{ .transform = .raw("translate(-50%, calc(-100% - 8px))") } },
        .{ "> span", .{ .display = .flex, .align_items = .center, .gap = .px(6) } },
        .{ "b", .{
            .margin_left = .auto,
            .padding_left = .px(12),
            .font_weight = .number(600),
            .font_variant_numeric = .tabular_nums,
        } },
        .{ "i", swatch },
    },
};

pub const chart_dots: Style = .{ .display = .contents };

pub const chart_dot: Style = .{
    .position = .absolute,
    .width = .raw("var(--size)"),
    .height = .raw("var(--size)"),
    .border = .raw("1.5px solid " ++ ref("series")),
    .border_radius = .px(999),
    .background = .raw(mix(ref("series"), 45, "transparent")),
    .transform = .raw("translate(-50%, 50%)"),
    .extra = "outline: none; ",
    .nest = &.{
        // A larger target than the mark.
        .{ "&::before", .{ .position = .absolute, .inset = .px(-8), .content = .raw("\"\"") } },
        .{ "&:is(:hover, :focus-visible)", .{ .z_index = .number(2), .background = .variable(prefix ++ "series") } },
        .{ sel("&:is(:hover, :focus-visible) > .chart-tip"), .{ .display = .grid } },
    },
};

pub const chart_axis: Style = .{
    .margin = .raw("6px 0 0"),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12.5),
    .text_align = .center,
};

pub const chart_round: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .align_items = .center,
    .justify_content = .center,
    .gap = .join(&.{ .px(16), .px(32) }),
    .nest = &.{
        .{ sel("> .chart-legend"), .{ .display = .grid, .gap = .px(8) } },
        .{ sel("> .chart-legend b"), .{ .margin_left = .auto, .padding_left = .px(16) } },
    },
};

pub const chart_ring: Style = .{
    .position = .relative,
    .max_width = .percent(100),
    .nest = &.{
        .{ "> svg", .{ .display = .block, .width = .percent(100), .overflow = .visible } },
        .{ "> small", .{
            .position = .absolute,
            .color = .variable(prefix ++ "muted-foreground"),
            .font_size = .px(12),
            .line_height = .number(1),
            .white_space = .nowrap,
            .pointer_events = .none,
            .transform = .raw("translate(-50%, -50%)"),
        } },
        .{ "> small.is-left", .{ .transform = .raw("translate(-85%, -50%)") } },
        .{ "> small.is-right", .{ .transform = .raw("translate(-15%, -50%)") } },
        .{ ":is(.track, .fill)", .{ .fill = .none, .stroke = .variable(prefix ++ "series"), .stroke_linecap = .round } },
        .{ ".track", .{ .opacity = .number(0.14) } },
        .{ ".web", .{ .fill = .none, .stroke = .variable(prefix ++ "border"), .stroke_width = .number(1), .vector_effect = .non_scaling_stroke } },
        .{ ".shape", .{
            .fill = .none,
            .stroke = .variable(prefix ++ "series"),
            .stroke_width = .number(2),
            .stroke_linejoin = .round,
            .vector_effect = .non_scaling_stroke,
        } },
        .{ ".shape.is-filled", .{ .fill = .raw(mix(ref("series"), 18, "transparent")) } },
        .{ ".dot", .{ .fill = .variable(prefix ++ "series") } },
        .{ sel(":has(> .chart-slice:is(:hover, :focus-visible)) > .chart-slice:not(:hover, :focus-visible)"), .{ .opacity = .number(0.35) } },
    },
};

pub const chart_slice: Style = .{
    .fill = .variable(prefix ++ "series"),
    .stroke = .variable(prefix ++ "card"),
    .stroke_width = .number(2),
    .vector_effect = .non_scaling_stroke,
    .extra = "outline: none; transition: opacity 0.15s; ",
};

pub const chart_radar: Style = .{
    .nest = &.{
        .{ sel("> .chart-wedge:is(:hover, :focus-visible) + .chart-tip"), .{ .display = .grid } },
    },
};

pub const chart_wedge: Style = .{
    .position = .absolute,
    .inset = .px(0),
    .extra = "outline: none; ",
    .nest = &.{.{ "&:is(:hover, :focus-visible)", .{ .background = .raw(mix(ref("muted-foreground"), 8, "transparent")) } }},
};

pub const chart_center: Style = .{
    .position = .absolute,
    .inset = .px(0),
    .display = .grid,
    .align_content = .center,
    .justify_items = .center,
    .pointer_events = .none,
    .nest = &.{
        .{ sel(".is-half > &"), .{ .align_content = .end } },
        .{ "strong", .{ .font_size = .px(26), .font_weight = .number(650), .line_height = .number(1.15), .letter_spacing = .em(-0.02) } },
        .{ "small", .{ .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12.5) } },
    },
};

const level = "color-mix(in oklab, " ++ ref("series") ++ " var(--level), " ++ ref("muted") ++ ")";

pub const chart_heat: Style = .{
    .display = .grid,
    .gap = .px(3),
    .align_items = .center,
    .nest = &.{
        .{ "> small", .{
            .padding_right = .px(8),
            .color = .variable(prefix ++ "muted-foreground"),
            .font_size = .px(11.5),
            .white_space = .nowrap,
        } },
        .{ "> small.is-column", .{ .padding = .px(0), .overflow = .hidden, .text_align = .center } },
        .{ sel("> .chart-cell"), .{ .height = .px(32) } },
    },
};

pub const chart_cell: Style = .{
    .vars = &.{.{ prefix ++ "series", .variable(prefix ++ "chart") }},
    .position = .relative,
    .display = .grid,
    .place_items = .center,
    .border_radius = .px(4),
    .background = .raw(level),
    .font_size = .px(11.5),
    .font_variant_numeric = .tabular_nums,
    .extra = "outline: none; ",
    .nest = &.{
        .{ "&.is-strong", .{ .color = .variable(prefix ++ "background") } },
        .{ "&:is(:hover, :focus-visible)", .{ .z_index = .number(2), .box_shadow = .raw("0 0 0 2px " ++ ref("ring")) } },
        .{ "&:is(:hover, :focus-visible)::after", .{
            .position = .absolute,
            .bottom = .raw("calc(100% + 6px)"),
            .left = .percent(50),
            .padding = .join(&.{ .px(5), .px(8) }),
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .border_radius = .raw(radius(-4)),
            .background = .variable(prefix ++ "popover"),
            .box_shadow = .raw(shadow_md),
            .color = .variable(prefix ++ "popover-foreground"),
            .font_size = .px(12),
            .line_height = .number(1.3),
            .white_space = .nowrap,
            .pointer_events = .none,
            .transform = .raw("translateX(-50%)"),
            .content = .raw("attr(data-tip)"),
        } },
    },
};

/// Room above for the tips, which a scrolling box would cut off.
pub const chart_days: Style = .{
    .display = .grid,
    .grid_auto_flow = .column,
    .grid_auto_columns = .px(11),
    .grid_template_rows = .raw("repeat(7, 11px)"),
    .gap = .px(3),
    .margin_top = .px(-36),
    .padding = .raw("40px 4px 4px"),
    .overflow_x = .auto,
    .nest = &.{.{ sel("> .chart-cell"), .{ .border_radius = .px(2) } }},
};

pub const chart_ramp: Style = .{
    .vars = &.{.{ prefix ++ "series", .variable(prefix ++ "chart") }},
    .display = .flex,
    .align_items = .center,
    .justify_content = .flex_end,
    .gap = .px(3),
    .margin = .raw("10px 0 0"),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(11.5),
    .nest = &.{.{ "> i", .{
        .width = .px(11),
        .height = .px(11),
        .border_radius = .px(2),
        .background = .raw(level),
    } }},
};

const list_head: Nested = .{ "> header", .{
    .display = .flex,
    .justify_content = .space_between,
    .gap = .px(12),
    .margin_bottom = .px(10),
    .nest = &.{
        .{ "strong", .{ .font_weight = .number(600) } },
        .{ "span", .{ .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(13) } },
    },
} };

pub const tracker: Style = .{
    .width = .percent(100),
    .nest = &.{
        list_head,
        .{ "> ol", .{ .display = .flex, .gap = .px(2), .margin = .px(0), .padding = .px(0), .list_style = .none } },
        .{ "li", .{
            .flex = .raw("1 1 0"),
            .min_width = .px(2),
            .height = .px(32),
            .margin = .px(0),
            .border_radius = .px(3),
            .background = .variable(prefix ++ "muted"),
        } },
        .{ "li.is-ok", .{ .background = .variable(prefix ++ "success") } },
        // Shorter too, so it isn't only the color.
        .{ "li.is-warn", .{ .height = .px(22), .margin_top = .px(10), .background = .variable(prefix ++ "warning") } },
        .{ "li.is-err", .{ .height = .px(12), .margin_top = .px(20), .background = .variable(prefix ++ "destructive") } },
    },
};

pub const bar_list: Style = .{
    .width = .percent(100),
    .nest = &.{
        list_head,
        .{ "> ol", .{ .display = .grid, .gap = .px(4), .margin = .px(0), .padding = .px(0), .list_style = .none } },
        .{ "li", .{ .display = .flex, .align_items = .center, .gap = .px(12), .margin = .px(0) } },
        .{ "li > span", .{
            .flex = .raw("1 1 0"),
            .min_width = .px(0),
            .padding = .join(&.{ .px(6), .px(10) }),
            .border_radius = .px(4),
            .background = .raw("linear-gradient(" ++ mix(ref("chart"), 16, "transparent") ++ " 0 0) no-repeat 0 / var(--size) 100%"),
            .overflow = .hidden,
            .text_overflow = .ellipsis,
            .white_space = .nowrap,
        } },
        .{ "a", .{ .color = .inherit, .text_decoration = .none } },
        .{ "a:hover", .{ .text_decoration = .underline } },
        .{ "b", .{ .font_weight = .number(500), .font_variant_numeric = .tabular_nums } },
    },
};

pub const funnel: Style = .{
    .display = .grid,
    .gap = .px(4),
    .margin = .px(0),
    .padding = .px(0),
    .list_style = .none,
    .nest = &.{
        .{ "li", .{
            .vars = &.{.{ prefix ++ "series", .variable(prefix ++ "chart") }},
            .display = .grid,
            .grid_template_columns = .raw("minmax(72px, 1fr) 3fr auto 48px"),
            .align_items = .center,
            .gap = .px(12),
            .margin = .px(0),
        } },
        .{ "i", .{
            .width = .raw("var(--size)"),
            .height = .px(32),
            .margin = .join(&.{ .px(0), .auto }),
            .border_radius = .px(4),
            .background = .variable(prefix ++ "series"),
        } },
        .{ "b", .{ .font_weight = .number(600), .font_variant_numeric = .tabular_nums } },
        .{ "small", .{ .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12.5), .text_align = .right } },
    },
};

pub const segments: Style = .{
    .display = .flex,
    .gap = .px(2),
    .height = .px(12),
    .margin_bottom = .px(12),
    .border_radius = .px(999),
    .background = .variable(prefix ++ "muted"),
    .overflow = .hidden,
    .nest = &.{.{ "> i", .{ .background = .variable(prefix ++ "series") } }},
};

pub const table_tools: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .align_items = .center,
    .gap = .px(8),
    .margin = .px(0),
    .padding = .join(&.{ .px(12), .px(16) }),
    .nest = &.{
        .{ sel("> .input"), .{ .flex = .raw("1 1 200px"), .max_width = .px(320) } },
        .{ sel("> .select"), .{ .width = .auto } },
    },
};

pub const table_sort: Style = .{
    .display = .inline_flex,
    .align_items = .center,
    .gap = .px(4),
    .padding = .px(0),
    .border = .px(0),
    .background = .none,
    .color = .inherit,
    .font = .inherit,
    .text_decoration = .none,
    .cursor = .pointer,
    .hover = &.{ .color = .variable(prefix ++ "foreground") },
    .nest = &.{
        .{ sel("> .icon"), .{
            .width = .px(14),
            .height = .px(14),
            .opacity = .number(0.5),
        } },
        .{ sel("[aria-sort] > & > .icon"), .{ .opacity = .number(1) } },
    },
};

pub const table_scroll: Style = .{
    .overflow = .auto,
    .extra = "overflow-anchor: none; ",
    .nest = &.{
        .{ "thead th", .{
            .position = .sticky,
            .z_index = .number(1),
            .top = .px(0),
            .border_bottom = .px(0),
            .background = .variable(prefix ++ "card"),
            .box_shadow = .join(&.{ .inset, .px(0), .px(-1), .variable(prefix ++ "border") }),
        } },
        .{ "tbody td", .{
            .padding_top = .px(0),
            .padding_bottom = .px(0),
            .white_space = .nowrap,
        } },
    },
};

pub const table_gap: Style = .{
    .nest = &.{
        .{ "> td", .{
            .padding = .px(0),
            .border = .px(0),
        } },
    },
};

pub const prose: Style = .{
    .line_height = .number(1.65),
    .nest = &.{
        .{ "h1", .{ .margin = .raw("0 0 8px"), .font_size = .px(30), .line_height = .number(1.2), .letter_spacing = .em(-0.02) } },
        .{ "h2", .{ .margin = .raw("44px 0 12px"), .font_size = .px(20), .line_height = .number(1.3), .letter_spacing = .em(-0.01) } },
        .{ "h3", .{ .margin = .raw("28px 0 8px"), .font_size = .px(16) } },
        .{ "p, ul, ol, blockquote", .{ .margin = .raw("0 0 16px") } },
        .{ "ul, ol", .{ .padding_left = .px(20) } },
        .{ "li + li", .{ .margin_top = .px(4) } },
        .{ "blockquote", .{
            .padding_left = .px(16),
            .border_left = .join(&.{ .px(2), .solid, .variable(prefix ++ "border") }),
            .color = .variable(prefix ++ "muted-foreground"),
        } },
        .{ "p a, li a, td a", .{ .color = .inherit, .text_underline_offset = .px(3) } },
        // Not the lines of a diff.
        .{ ":not(pre) > code:not([data-line])", .{
            .padding = .join(&.{ .px(2), .px(5) }),
            .border_radius = .px(5),
            .background = .variable(prefix ++ "muted"),
            .font_family = .variable(prefix ++ "font-mono"),
            .font_size = .em(0.88),
        } },
    },
};

/// Prose at the size of the text around it.
pub const markdown: Style = .{
    .overflow_wrap = .anywhere,
    .nest = &.{
        .{ ":is(h1, h2, h3, h4, h5, h6)", .{ .margin = .raw("20px 0 8px"), .font_size = .em(1.1), .line_height = .number(1.35), .letter_spacing = .raw("normal") } },
        .{ ":is(h1, h2)", .{ .font_size = .em(1.25) } },
        .{ ":is(p, ul, ol, blockquote, figure)", .{ .margin = .raw("0 0 12px") } },
        .{ "li > :is(ul, ol, p)", .{ .margin = .raw("4px 0 0") } },
        .{ sel(".separator"), .{ .margin = .raw("20px 0") } },
        .{ "> :first-child", .{ .margin_top = .px(0) } },
        .{ "> :last-child", .{ .margin_bottom = .px(0) } },
        .{ "li.is-task", .{ .list_style = .none, .margin_left = .px(-20) } },
        .{ "li.is-task > input", .{ .margin = .raw("0 8px 0 0"), .vertical_align = .raw("-2px") } },
    },
};

pub const markdown_table: Style = .{
    .margin = .raw("0 0 12px"),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .overflow_x = .auto,
    .nest = &.{
        // Whole words, so a wide table scrolls rather than breaking them.
        .{ ":is(th, td)", .{ .min_width = .px(88), .padding = .join(&.{ .px(8), .px(12) }), .vertical_align = .top, .overflow_wrap = .raw("break-word"), .font_variant_numeric = .tabular_nums } },
        .{ "th", .{ .background = .raw(mix(ref("muted"), 60, "transparent")), .white_space = .normal } },
        .{ ":is(th, td).is-center", .{ .text_align = .center } },
        .{ ":is(th, td).is-right", .{ .text_align = .right } },
    },
};

/// Set these where the diff is, or above it. The kit's theme colors them otherwise.
const diff_added = "var(--" ++ prefix ++ "diff-added, " ++ ref("success") ++ ")";
const diff_removed = "var(--" ++ prefix ++ "diff-removed, " ++ ref("destructive") ++ ")";
const diff_line = "var(--" ++ prefix ++ "diff-line-height, 20px)";
/// Where headers stick, below a bar of the page for example.
const diff_top = "var(--" ++ prefix ++ "diff-top, 0px)";
const diff_gutter = "calc(var(--digits, 3) * 1ch + 16px)";

pub const diff: Style = .{
    .width = .percent(100),
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1fr)"),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "card"),
    .color = .variable(prefix ++ "card-foreground"),
    .extra = "container-type: inline-size; overflow: clip; scroll-margin-top: " ++ diff_top ++ "; ",
    .nest = &.{
        .{ "> *", .{ .grid_area = .raw("1 / 1"), .min_width = .px(0) } },
        .{ "> details > summary", .{
            .display = .flex,
            .flex_wrap = .wrap,
            .align_items = .center,
            .gap = .join(&.{ .px(0), .px(8) }),
            .position = .sticky,
            .top = .raw(diff_top),
            .z_index = .number(1),
            .min_height = .px(40),
            .padding = .join(&.{ .px(8), .px(12) }),
            .background = .raw(mix(ref("muted"), 60, ref("card"))),
            .font_size = .px(12.5),
            .list_style = .none,
            .cursor = .pointer,
        } },
        .{ "> details > summary::-webkit-details-marker", .{ .display = .none } },
        .{ "> details[open] > summary", .{ .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }) } },
        .{ "> details > summary:focus-visible", .{ .outline = .raw("2px solid " ++ ref("ring")), .outline_offset = .px(-2) } },
        .{ sel("> details > summary > .icon"), .{ .color = .variable(prefix ++ "muted-foreground"), .transition = .raw("transform 0.15s") } },
        .{ sel("> details[open] > summary > .icon"), .{ .transform = .raw("rotate(90deg)") } },
        .{ "> details > summary > span:first-of-type", .{ .min_width = .px(0), .font_family = .variable(prefix ++ "font-mono"), .overflow_wrap = .anywhere } },
        .{ "> details > summary s", .{ .color = .variable(prefix ++ "muted-foreground"), .text_decoration = .none } },
        .{ sel("> details > .alert"), .{ .margin = .px(12) } },
        // Room for the buttons, which are apart: a summary can't hold any.
        .{ sel("&:has(> .diff-actions) > details > summary"), .{ .padding_right = .px(136) } },
        .{ sel("&:has(> .diff-actions :checked) > details > summary > span"), .{ .opacity = .number(0.6) } },
    },
};

pub const diff_actions: Style = .{
    .display = .flex,
    .align_items = .center,
    .align_self = .start,
    .justify_self = .end,
    .gap = .px(4),
    .position = .sticky,
    .top = .raw(diff_top),
    .z_index = .number(2),
    .height = .px(40),
    .padding_right = .px(12),
    .nest = &.{
        .{ "label", .{ .align_items = .center, .font_size = .px(12.5) } },
        .{ "input", .{ .margin = .px(0) } },
        .{ "button", .{ .width = .px(28), .padding = .px(0) } },
        .{ sel("button:not(.is-copied) > .icon:last-child, button.is-copied > .icon:first-child"), .{ .display = .none } },
        .{ "@media (scripting: none)", .{ .nest = &.{.{ "button", .{ .display = .none } }} } },
    },
};

pub const diff_commit: Style = .{
    .font_size = .px(13),
    .nest = &.{
        .{ "strong", .{ .font_size = .px(15), .overflow_wrap = .anywhere } },
        .{ "p", .{ .display = .flex, .flex_wrap = .wrap, .gap = .join(&.{ .px(2), .px(12) }), .margin = .raw("4px 0 0"), .color = .variable(prefix ++ "muted-foreground") } },
        .{ "code", .{ .font_family = .variable(prefix ++ "font-mono") } },
        .{ "pre", .{ .margin = .raw("8px 0 0"), .font = .inherit, .white_space = .pre_wrap, .overflow_wrap = .anywhere } },
    },
};

pub const diff_opener: Style = .{ .width = .percent(100) };

pub const diff_drop: Style = .{
    .width = .percent(100),
    .border = .join(&.{ .px(1), .raw("dashed"), .variable(prefix ++ "input") }),
    .border_radius = .variable(prefix ++ "radius"),
    .nest = &.{
        .{ "&.is-over", .{ .border_color = .variable(prefix ++ "ring"), .background = .raw(mix(ref("accent"), 60, "transparent")) } },
        .{ sel("> .empty"), .{ .display = .grid, .gap = .px(12), .justify_items = .center, .text_align = .center } },
        .{ sel(":is(.input, .textarea)"), .{ .width = .percent(100), .max_width = .px(420) } },
    },
};

pub const diff_counts: Style = .{
    .display = .inline_flex,
    .gap = .px(6),
    .font_size = .px(12.5),
    .font_variant_numeric = .tabular_nums,
    .white_space = .nowrap,
    .nest = &.{
        .{ ".is-added", .{ .color = .raw(diff_added) } },
        .{ ".is-removed", .{ .color = .raw(diff_removed) } },
    },
};

pub const diff_note: Style = .{
    .margin = .px(0),
    .padding = .px(12),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12.5),
};

pub const diff_body: Style = .{
    .overflow_x = .auto,
    .font = .raw("var(--" ++ prefix ++ "diff-font-size, 12px)/" ++ diff_line ++ " " ++ ref("font-mono")),
    .extra = "tab-size: 4; --width: calc(var(--columns, 0) * 1ch + 2 * " ++ diff_gutter ++ " + 32px); ",
    .nest = &.{
        .{ "> :is(p, details)", .{ .min_width = .raw("max(100%, var(--width))") } },
        .{ "> p, > details > summary", .{
            .margin = .px(0),
            .padding = .join(&.{ .px(4), .px(12) }),
            .background = .raw(mix(ref("muted"), 50, "transparent")),
            .color = .variable(prefix ++ "muted-foreground"),
        } },
        .{ "> p > span", .{ .white_space = .pre } },
        .{ "> details > summary", .{ .cursor = .pointer } },
        .{ "> details > summary:hover", .{ .color = .variable(prefix ++ "foreground") } },
        .{ "> details > summary:focus-visible", .{ .outline = .raw("2px solid " ++ ref("ring")), .outline_offset = .px(-2) } },
    },
};

/// A group of lines the browser skips while it is out of view. Each line is a row: its numbers
/// are drawn from attributes, so copied text is only code.
pub const diff_lines: Style = .{
    .min_width = .raw("max(100%, var(--width))"),
    .extra = "content-visibility: auto; contain-intrinsic-block-size: auto calc(var(--rows) * " ++ diff_line ++ "); ",
    .nest = &.{
        .{ "div", .{
            .display = .grid,
            .grid_template_columns = .raw(diff_gutter ++ " " ++ diff_gutter ++ " minmax(0, 1fr)"),
            .min_height = .raw(diff_line),
        } },
        .{ "div::before, div::after", .{
            .grid_area = .raw("1 / 1"),
            .padding_right = .px(8),
            .color = .variable(prefix ++ "muted-foreground"),
            .text_align = .right,
            .user_select = .none,
        } },
        .{ "div::before", .{ .content = .raw("attr(data-o)") } },
        .{ "div::after", .{ .content = .raw("attr(data-n)"), .grid_column = .raw("2") } },
        .{ "code", .{
            .position = .relative,
            .grid_area = .raw("1 / 3"),
            .padding = .join(&.{ .px(0), .px(12), .px(0), .px(20) }),
            .background = .none,
            .font = .inherit,
            .white_space = .pre,
        } },
        // A line ending, when nothing else changed.
        .{ "i", .{ .grid_area = .raw("1 / 3"), .justify_self = .end, .padding_right = .px(12), .color = .variable(prefix ++ "muted-foreground"), .font_style = .normal, .user_select = .none } },
        .{ "i::before", .{ .content = .raw("attr(data-end)") } },
        .{ "code::before", .{ .position = .absolute, .left = .px(6), .user_select = .none } },
        .{ "code.is-cut::after", .{ .content = .raw("\"⊘\""), .margin_left = .px(8), .color = .variable(prefix ++ "muted-foreground"), .user_select = .none } },
        .{ "[data-n] > [data-side=old]", .{ .display = .none } },
        .{ ".is-added", .{ .background = .raw(mix(diff_added, 12, "transparent")) } },
        .{ ".is-removed", .{ .background = .raw(mix(diff_removed, 12, "transparent")) } },
        .{ ".is-added > code::before", .{ .content = .raw("\"+\""), .color = .raw(diff_added) } },
        .{ ".is-removed > code::before", .{ .content = .raw("\"−\""), .color = .raw(diff_removed) } },
        .{ "mark", .{ .border_radius = .px(2), .color = .inherit } },
        .{ ".is-added mark", .{ .background = .raw(mix(diff_added, 32, "transparent")) } },
        .{ ".is-removed mark", .{ .background = .raw(mix(diff_removed, 32, "transparent")) } },
    },
};

pub const diff_viewer: Style = .{
    .width = .percent(100),
    .extra = "container-type: inline-size; ",
};

pub const diff_bar: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .align_items = .center,
    .gap = .join(&.{ .px(8), .px(16) }),
    .margin_bottom = .px(12),
    .font_size = .px(13),
    .nest = &.{
        .{ "> p", .{ .margin = .raw("0 auto 0 0"), .min_width = .px(0), .overflow_wrap = .anywhere } },
        .{ sel("+ .alert"), .{ .margin_bottom = .px(12) } },
    },
};

pub const diff_tools: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .align_items = .center,
    .gap = .px(4),
    .nest = &.{
        .{ "output", .{ .margin_right = .px(4), .color = .variable(prefix ++ "muted-foreground"), .font_variant_numeric = .tabular_nums } },
        .{ "@media (scripting: none)", .{ .display = .none } },
    },
};

pub const diff_layout: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1fr)"),
    .align_items = .start,
    .gap = .px(16),
};

pub const diff_files: Style = .{ .max_height = .px(200), .overflow_y = .auto };

pub const diff_list: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1fr)"),
    .gap = .px(16),
};

/// `:has` only looks into the bar: around the lines, it would run again for each one loaded.
const is_wrapped = sel(":is(.diff.is-wrapped, .diff-bar:has([value=wrap]:checked) ~ .diff-layout) ");
const is_split = sel(":is(.diff.is-split, .diff-bar:has([value=split]:checked) ~ .diff-layout) ");
const split_columns = diff_gutter ++ " minmax(0, 1fr) ";

pub const diff_views: []const Nested = &.{
    .{ is_wrapped ++ sel(".diff-body > p > span"), .{ .white_space = .pre_wrap, .overflow_wrap = .anywhere } },
    .{ is_wrapped ++ sel(".diff-lines code"), .{ .white_space = .pre_wrap, .overflow_wrap = .anywhere } },
    // Two columns need the room. Narrower ones show the other view.
    .{
        "@container (min-width: 640px)",
        .{
            .nest = &.{
                .{ is_split ++ sel(".diff-body"), .{ .extra = "--width: calc(2 * (var(--columns, 0) * 1ch + " ++ diff_gutter ++ " + 32px)); " } },
                .{ is_split ++ sel(".diff-lines div"), .{ .grid_template_columns = .raw(split_columns ++ split_columns) } },
                .{ is_split ++ sel(".diff-lines div::after"), .{ .grid_column = .raw("3") } },
                .{ is_split ++ sel(".diff-lines code[data-side=new]"), .{ .grid_column = .raw("4") } },
                .{ is_split ++ sel(".diff-lines code[data-side=old]"), .{ .display = .block, .grid_column = .raw("2") } },
                // Removed lines on the left and added ones on the right, each from the top.
                .{ is_split ++ sel(".diff-lines section"), .{
                    .display = .grid,
                    .grid_template_columns = .raw("repeat(2, minmax(0, 1fr))"),
                    .grid_auto_flow = .raw("dense"),
                    .background = .raw(mix(ref("muted"), 50, "transparent")),
                } },
                .{ is_split ++ sel(".diff-lines section > div"), .{ .grid_template_columns = .raw(split_columns), .grid_column = .raw("1") } },
                .{ is_split ++ sel(".diff-lines section > .is-added"), .{ .grid_column = .raw("2") } },
                .{ is_split ++ sel(".diff-lines section > .is-added::before"), .{ .display = .none } },
                .{ is_split ++ sel(".diff-lines section > .is-added::after"), .{ .grid_column = .raw("1") } },
                .{ is_split ++ sel(".diff-lines section > .is-added > code"), .{ .grid_column = .raw("2") } },
                .{ is_split ++ sel(".diff-lines section i"), .{ .grid_column = .raw("2") } },
                .{ is_split ++ sel(".diff-lines section > .is-removed::after"), .{ .display = .none } },
                .{ is_split ++ sel("[data-pick=old] code[data-side=new], ") ++ is_split ++ sel("[data-pick=new] code[data-side=old]"), .{ .user_select = .none } },
            },
        },
    },
    // After the width of split lines, to replace it.
    .{ is_wrapped ++ sel(".diff-body"), .{ .extra = "--width: 0px; " } },
    .{ "@container (min-width: 900px)", .{ .nest = &.{
        .{ sel(".diff-layout"), .{ .grid_template_columns = .raw("240px minmax(0, 1fr)") } },
        .{ sel(".diff-files"), .{ .position = .sticky, .top = .raw(diff_top), .max_height = .raw("calc(100dvh - " ++ diff_top ++ ")") } },
    } } },
    .{ "@container (max-width: 639px)", .{ .nest = &.{
        .{ sel(".diff-bar > .toggle-group"), .{ .display = .none } },
    } } },
};

pub const code_block: Style = .{
    .margin = .px(0),
    .overflow = .hidden,
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "muted"),
    .nest = &.{
        .{ "figcaption", .{
            .display = .flex,
            .align_items = .center,
            .justify_content = .space_between,
            .min_height = .px(36),
            .padding = .raw("0 4px 0 12px"),
            .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .color = .variable(prefix ++ "muted-foreground"),
            .font_family = .variable(prefix ++ "font-mono"),
            .font_size = .px(12),
        } },
        .{ sel("figcaption .btn"), .{ .border_color = .transparent, .background = .transparent, .box_shadow = .none } },
        .{ "pre", .{ .margin = .px(0), .padding = .px(12), .overflow_x = .auto, .overflow_wrap = .normal, .extra = "tab-size: 4; " } },
        .{ "code", .{ .font_family = .variable(prefix ++ "font-mono"), .font_size = .px(13) } },
        .{ "&.is-sm figcaption", .{ .min_height = .px(30), .padding_left = .px(10), .font_size = .px(11) } },
        .{ "&.is-sm pre", .{ .padding = .px(8) } },
        .{ "&.is-sm code", .{ .font_size = .px(12) } },
        .{ "&.is-wrapped pre", .{ .overflow_wrap = .anywhere, .white_space = .pre_wrap } },
        .{ "&.is-failed", .{
            .border_color = .raw(mix(ref("destructive"), 40, ref("border"))),
            .background = .raw(mix(ref("destructive"), 6, ref("background"))),
        } },
        .{ "&.is-failed figcaption", .{
            .border_bottom_color = .raw(mix(ref("destructive"), 20, ref("border"))),
            .color = .variable(prefix ++ "destructive"),
        } },
        // From its end, which is also where it stays while it grows.
        .{ "&.is-growing pre", .{ .display = .flex, .flex_direction = .column_reverse } },
        .{ "&.is-growing code", .{ .display = .block, .flex = .none, .align_self = .flex_start, .min_width = .percent(100) } },
        .{ sel("pre:has(.code-line)"), .{ .padding_left = .px(0), .padding_right = .px(0) } },
        .{ sel("code:has(> .code-line)"), .{ .display = .block, .width = .max_content, .min_width = .percent(100) } },
        .{ sel("&.is-wrapped code:has(> .code-line)"), .{ .width = .auto } },
    },
};

pub const code_line: Style = .{
    .position = .relative,
    .display = .inline_block,
    .width = .percent(100),
    .padding = .raw("0 12px"),
    .vertical_align = .top,
    .nest = &.{
        .{ "&.is-marked", .{
            .background = .raw(mix(ref("primary"), 10, "transparent")),
            .box_shadow = .raw("inset 2px 0 " ++ ref("primary")),
        } },
        .{ ".is-numbered > &", .{ .padding_left = .raw("calc(var(--" ++ prefix ++ "digits) * 1ch + 28px)") } },
        .{ ".is-numbered > &::before", .{
            .content = .raw("attr(data-line)"),
            .position = .absolute,
            .left = .px(12),
            .width = .raw("calc(var(--" ++ prefix ++ "digits) * 1ch)"),
            .color = .variable(prefix ++ "muted-foreground"),
            .text_align = .right,
            .user_select = .none,
        } },
    },
};

/// Set `--syntax-keyword` and the others for other colors.
pub const syntax: []const Nested = syntax: {
    @setEvalBranchQuota(20_000);
    var out: []const Nested = &.{};
    for (syntax_colors) |color| out = out ++ .{Nested{
        "::highlight(" ++ prefix ++ "syntax-" ++ color[0] ++ ")",
        .{ .color = .raw(syntaxColor(color[0])) },
    }};
    break :syntax out;
};

const syntax_colors: []const struct { []const u8, []const u8 } = &.{
    .{ "comment", ref("muted-foreground") },
    .{ "keyword", "light-dark(#b4236a, #ff8ab8)" },
    .{ "string", "light-dark(#17713a, #8ddb9d)" },
    .{ "number", "light-dark(#a04a00, #ffbd7a)" },
    .{ "constant", "light-dark(#a04a00, #ffbd7a)" },
    .{ "type", "light-dark(#7a3fc4, #c9a6ff)" },
    .{ "function", "light-dark(#1d5fc2, #8fc1ff)" },
    .{ "property", "light-dark(#0b6b7a, #7fd4e0)" },
    .{ "tag", "light-dark(#b4236a, #ff8ab8)" },
    .{ "attribute", "light-dark(#1d5fc2, #8fc1ff)" },
    .{ "punctuation", ref("muted-foreground") },
    .{ "inserted", ref("success") },
    .{ "deleted", ref("destructive") },
};

/// Only the code editor tells these apart. Without a color of their own they have the other's.
const editor_colors: []const struct { []const u8, []const u8 } = &.{
    .{ "label", "keyword" },   .{ "operator", "punctuation" }, .{ "bracket", "punctuation" }, .{ "string-prefix", "punctuation" },
    .{ "escape", "constant" }, .{ "boolean", "constant" },     .{ "builtin", "function" },    .{ "module", "type" },
    .{ "enum", "type" },       .{ "error", "deleted" },        .{ "heading", "function" },    .{ "link", "function" },
};

fn syntaxColor(comptime name: []const u8) []const u8 {
    @setEvalBranchQuota(10_000);
    const other = for (syntax_colors ++ editor_colors) |color| {
        if (std.mem.eql(u8, color[0], name)) break color[1];
    } else "var(--zxe-text)";
    const is_name = for (syntax_colors) |color| {
        if (std.mem.eql(u8, color[0], other)) break true;
    } else false;
    return "var(--" ++ prefix ++ "syntax-" ++ name ++ ", " ++ (if (is_name) syntaxColor(other) else other) ++ ")";
}

pub const code_editor: Style = .{
    .display = .flex,
    .min_width = .px(0),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "input") }),
    .border_radius = .raw(radius(-2)),
    .background = .variable(prefix ++ "background"),
    .box_shadow = .raw(shadow_xs),
    .overflow = .clip,
    .nest = &.{
        .{ "&:has(.zxe-content:focus-visible, > textarea:focus-visible)", focused },
        .{ "&:has(.zxe) > textarea, &:not(:has(.zxe)) > div", .{ .display = .none } },
        .{ "> div", .{ .flex = .number(1), .min_width = .px(0), .max_height = .inherit } },
        .{ ".zxe-scroller", .{ .min_height = .raw("calc(var(--rows) * var(--zxe-size) * var(--zxe-line))") } },
        .{ sel("> .textarea"), .{
            .min_height = .raw("calc(var(--rows) * 1.6em)"),
            .padding = .px2(0, 12),
            .border = .px(0),
            .background = .none,
            .box_shadow = .none,
            .font = .join(&.{ .raw("13px/1.6"), .variable(prefix ++ "font-mono") }),
            .white_space = .pre,
            .extra = "outline: none; field-sizing: content; ",
        } },
    },
};

/// The code editor, for which `--zxe-*` and `--syntax-*` set other colors and fonts.
pub const code_editor_parts: []const Nested = &.{
    .{ ".zxe", .{
        .position = .relative,
        .height = .percent(100),
        .min_height = .px(0),
        .overflow = .hidden,
        .background = .variable("zxe-background"),
        .color = .variable("zxe-text"),
        .font = .raw("var(--zxe-size) / var(--zxe-line) var(--zxe-font)"),
        .font_variant_ligatures = .none,
        .text_align = .left,
        .extra = zxe_variables,
    } },
    .{ ".zxe *, .zxe *::before, .zxe *::after", .{ .box_sizing = .border_box } },
    .{ ".zxe-grows", .{ .height = .auto } },
    .{ ".zxe-scroller", .{
        .display = .flex,
        .height = .percent(100),
        .max_height = .inherit,
        .overflow = .auto,
        .overscroll_behavior = .contain,
        .overflow_anchor = .none,
        .scrollbar_width = .thin,
        .scrollbar_color = .raw("var(--zxe-border) transparent"),
    } },
    .{ ".zxe-main", .{ .position = .relative, .flex = .raw("1 0 auto"), .min_height = .percent(100), .cursor = .text } },
    .{ ".zxe-back, .zxe-front", .{ .position = .absolute, .inset = .px(0), .pointer_events = .none } },
    .{ ".zxe-back > *, .zxe-front > *", .{ .position = .absolute } },
    .{ ".zxe-content", .{
        .position = .absolute,
        .left = .px(0),
        .min_width = .percent(100),
        .padding = .px2(0, 6),
        .outline = .none,
        .caret_color = .transparent,
        .white_space = .pre,
        .tab_size = .raw("var(--zxe-tab, 4)"),
        .user_select = .text,
        .extra = "-webkit-user-select: text; -webkit-tap-highlight-color: transparent; ",
    } },
    .{ ".zxe-content::selection, .zxe-content *::selection", .{ .background = .transparent } },
    .{ ".zxe-row", .{ .height = .raw("calc(var(--zxe-size) * var(--zxe-line))") } },
    .{ ".zxe-probe", .{ .position = .absolute, .visibility = .hidden } },
    .{ ".zxe-folded::after", .{
        .content = .raw("'⋯'"),
        .margin_left = .px(4),
        .padding = .px2(0, 5),
        .border_radius = .px(3),
        .background = .variable("zxe-hover"),
        .color = .variable("zxe-current"),
        .cursor = .pointer,
    } },
    .{ ".zxe-empty::before", .{
        .content = .raw("attr(data-placeholder)"),
        .position = .absolute,
        .left = .px(6),
        .color = .variable("zxe-faint"),
        .pointer_events = .none,
    } },
    .{ ".zxe-status", .{ .position = .absolute, .width = .px(1), .height = .px(1), .overflow = .hidden, .clip_path = .raw("inset(50%)"), .white_space = .nowrap } },
    .{ ".zxe-gutter", .{
        .position = .sticky,
        .left = .px(0),
        .z_index = .number(2),
        .flex = .none,
        .width = .variable("zxe-gutter"),
        .height = .max_content,
        .min_height = .percent(100),
        .background = .raw("var(--zxe-gutter-background, var(--zxe-panel))"),
        .border_right = .raw("1px solid var(--zxe-gutter-border)"),
        .color = .variable("zxe-number"),
        .font_variant_numeric = .tabular_nums,
        .user_select = .none,
        .cursor = .default,
        .extra = "-webkit-user-select: none; ",
    } },
    .{ ".zxe-line", .{ .display = .flex, .justify_content = .flex_end, .height = .raw("calc(var(--zxe-size) * var(--zxe-line))") } },
    .{ ".zxe-line > span", .{ .padding_right = .px(4) } },
    .{ ".zxe-line::after", .{ .content = .raw("''"), .flex = .none, .width = .px(18) } },
    .{ ".zxe-line:has(.zxe-fold)::after", .{ .display = .none } },
    .{ ".zxe-current", .{ .color = .variable("zxe-number-current") } },
    .{ ".zxe-fold", .{
        .flex = .none,
        .display = .flex,
        .align_items = .center,
        .justify_content = .center,
        .width = .px(18),
        .color = .variable("zxe-number-current"),
        .font_style = .normal,
        .opacity = .number(0),
        .cursor = .pointer,
    } },
    .{ ".zxe-fold::before", .{
        .content = .raw("''"),
        .width = .px(5),
        .height = .px(5),
        .border = .raw("solid currentColor"),
        .border_width = .px4(0, 1.5, 1.5, 0),
        .transform = .raw("translateY(-1px) rotate(45deg)"),
    } },
    .{ ".zxe-fold.zxe-closed::before", .{ .transform = .raw("translateX(-1px) rotate(-45deg)") } },
    .{ ".zxe-gutter:hover .zxe-fold, .zxe-fold.zxe-closed", .{ .opacity = .number(1) } },
    .{ "@media (hover: none)", .{ .nest = &.{.{ ".zxe-fold", .{ .opacity = .number(1) } }} } },
    .{ ".zxe-active", .{ .left = .px(0), .right = .px(0), .background = .variable("zxe-active") } },
    .{ ".zxe-guide", .{ .width = .px(1), .background = .variable("zxe-guide") } },
    .{ ".zxe-selection", .{ .border_radius = .px(2), .background = .variable("zxe-selection-blurred") } },
    .{ ".zxe-focused .zxe-selection", .{ .background = .variable("zxe-selection") } },
    .{ ".zxe-match", .{ .border_radius = .px(2), .background = .variable("zxe-match") } },
    .{ ".zxe-found", .{ .outline = .raw("1px solid var(--zxe-accent)") } },
    .{ ".zxe-same", .{ .border_radius = .px(2), .background = .variable("zxe-same") } },
    .{ ".zxe-link", .{ .background = .raw("linear-gradient(var(--zxe-accent), var(--zxe-accent)) 0 85% / 100% 1px no-repeat") } },
    .{ ".zxe-main.zxe-linked", .{ .cursor = .pointer } },
    .{ ".zxe-bracket", .{ .border_radius = .px(2), .outline = .raw("1px solid var(--zxe-faint)"), .outline_offset = .px(-1) } },
    .{ ".zxe-cursor", .{ .width = .px(2), .margin_left = .px(-1), .background = .variable("zxe-accent"), .visibility = .hidden } },
    .{ ".zxe-other", .{ .opacity = .number(0.7) } },
    .{ ".zxe-focused .zxe-cursor, .zxe-cursor.zxe-drop", .{ .visibility = .visible } },
    .{ ".zxe-blink-a .zxe-cursor", .{ .animation = .raw("zxe-blink-a 1.1s step-end infinite") } },
    .{ ".zxe-blink-b .zxe-cursor", .{ .animation = .raw("zxe-blink-b 1.1s step-end infinite") } },
    .{ "@keyframes zxe-blink-a", .{ .nest = &.{.{ "50%", .{ .opacity = .number(0) } }} } },
    .{ "@keyframes zxe-blink-b", .{ .nest = &.{.{ "50%", .{ .opacity = .number(0) } }} } },
    .{ "@media (prefers-reduced-motion: reduce)", .{ .nest = &.{.{ ".zxe .zxe-cursor", .{ .animation = .none } }} } },
    .{ ".zxe-error, .zxe-warning, .zxe-info", .{
        .text_decoration = .raw("underline wavy"),
        .text_decoration_skip_ink = .none,
        .text_underline_offset = .px(3),
        .text_decoration_thickness = .px(1),
    } },
    .{ ".zxe-error", .{ .text_decoration_color = .variable("zxe-error") } },
    .{ ".zxe-warning", .{ .text_decoration_color = .variable("zxe-warning") } },
    .{ ".zxe-info", .{ .text_decoration_color = .variable("zxe-info") } },
    .{ ".zxe-hint", .{ .text_decoration = .raw("underline dotted var(--zxe-faint)") } },
    .{ ".zxe-unnecessary", .{ .opacity = .number(0.55) } },
    .{ ".zxe-popup", .{
        .position = .fixed,
        .z_index = .number(1000),
        .border = .raw("1px solid var(--zxe-border)"),
        .border_radius = .px(6),
        .background = .variable("zxe-panel"),
        .box_shadow = .raw("0 6px 24px rgba(0, 0, 0, 0.45)"),
    } },
    .{ ".zxe-tip", .{
        .max_width = .raw("min(560px, calc(100vw - 16px))"),
        .max_height = .raw("min(320px, 50vh)"),
        .overflow = .auto,
        .padding = .px2(6, 10),
        .font_family = .raw("system-ui, sans-serif"),
        .line_height = .number(1.5),
        .overflow_wrap = .break_word,
    } },
    .{ ".zxe-tip p, .zxe-about p", .{ .margin = .raw("0.4em 0") } },
    .{ ".zxe-tip > :first-child, .zxe-about > :first-child", .{ .margin_top = .px(0) } },
    .{ ".zxe-tip > :last-child, .zxe-about > :last-child", .{ .margin_bottom = .px(0) } },
    .{ ".zxe-tip pre, .zxe-about pre", .{
        .margin = .raw("0.4em 0"),
        .padding = .px(0),
        .background = .none,
        .border = .px(0),
        .font = .raw("var(--zxe-size) / 1.5 var(--zxe-font)"),
        .white_space = .pre_wrap,
    } },
    .{ ".zxe-tip code, .zxe-about code", .{
        .padding = .px(0),
        .background = .none,
        .border = .px(0),
        .color = .raw(syntaxColor("string")),
        .font_family = .variable("zxe-font"),
        .font_size = .inherit,
    } },
    .{ ".zxe-tip pre code, .zxe-about pre code", .{ .color = .variable("zxe-text") } },
    .{ ".zxe-tip a, .zxe-about a", .{ .color = .variable("zxe-accent"), .text_decoration = .none } },
    .{ ".zxe-tip a:hover, .zxe-about a:hover", .{ .text_decoration = .underline } },
    .{ ".zxe-tip ul, .zxe-tip ol, .zxe-about ul, .zxe-about ol", .{ .margin = .raw("0.4em 0"), .padding_left = .em(1.4) } },
    .{ ".zxe-tip hr, .zxe-about hr", .{ .margin = .raw("0.5em 0"), .border = .px(0), .border_top = .raw("1px solid var(--zxe-border)") } },
    .{ ".zxe-tip blockquote, .zxe-about blockquote", .{ .margin = .raw("0.4em 0"), .padding_left = .px(10), .border_left = .raw("2px solid var(--zxe-border)") } },
    .{ ".zxe-tip table, .zxe-about table", .{ .margin = .raw("0.5em 0"), .border_collapse = .collapse, .font_size = .em(0.95) } },
    .{ ".zxe-tip :is(th, td), .zxe-about :is(th, td)", .{ .padding = .px2(3, 8), .border = .raw("1px solid var(--zxe-border)"), .vertical_align = .top } },
    .{ ".zxe-tip th, .zxe-about th", .{ .background = .variable("zxe-hover"), .font_weight = .number(600) } },
    .{ ".zxe-tip :is(th, td):not([align]), .zxe-about :is(th, td):not([align])", .{ .text_align = .left } },
    .{ ".zxe-tip :is(h1, h2, h3, h4, h5, h6), .zxe-about :is(h1, h2, h3, h4, h5, h6)", .{
        .margin = .raw("0.5em 0 0.3em"),
        .font_size = .em(1),
        .font_weight = .number(600),
    } },
    .{ ".zxe-problem", .{ .display = .flex, .gap = .px(8), .align_items = .baseline, .white_space = .pre_wrap } },
    .{ ".zxe-problem::before", .{
        .content = .raw("''"),
        .flex = .none,
        .width = .px(7),
        .height = .px(7),
        .border_radius = .percent(50),
        .background = .variable("zxe-info"),
    } },
    .{ ".zxe-is-error::before", .{ .background = .variable("zxe-error") } },
    .{ ".zxe-is-warning::before", .{ .background = .variable("zxe-warning") } },
    .{ ".zxe-problem small", .{ .color = .variable("zxe-current") } },
    .{ ".zxe-signature b", .{ .color = .variable("zxe-accent") } },
    .{ ".zxe-list", .{
        .max_height = .px(260),
        .overflow = .auto,
        .padding = .px(3),
        .outline = .none,
        .scrollbar_width = .thin,
        .scrollbar_color = .raw("var(--zxe-border) transparent"),
    } },
    .{ ".zxe-option", .{
        .display = .flex,
        .gap = .px(8),
        .align_items = .center,
        .padding = .px2(1, 6),
        .border_radius = .px(4),
        .white_space = .nowrap,
        .cursor = .pointer,
    } },
    .{ ".zxe-option:hover", .{ .background = .variable("zxe-hover") } },
    .{ ".zxe-option[aria-selected='true']", .{ .background = .variable("zxe-selection") } },
    .{ ".zxe-option b", .{ .color = .variable("zxe-accent"), .font_weight = .inherit } },
    .{ ".zxe-label", .{ .flex = .none, .max_width = .percent(100), .overflow = .hidden, .text_overflow = .ellipsis } },
    .{ ".zxe-detail", .{ .overflow = .hidden, .text_overflow = .ellipsis, .color = .variable("zxe-current") } },
    .{ ".zxe-hint-key", .{
        .margin_left = .auto,
        .padding_left = .px(16),
        .color = .variable("zxe-current"),
        .font_family = .raw("system-ui, sans-serif"),
        .font_size = .em(0.9),
    } },
    .{ ".zxe-none", .{ .padding = .px2(4, 8), .color = .variable("zxe-current") } },
    .{ ".zxe-suggest", .{ .display = .flex, .align_items = .flex_start, .max_width = .raw("calc(100vw - 8px)") } },
    .{ ".zxe-suggest .zxe-list", .{ .flex = .none, .min_width = .px(200), .max_width = .px(380), .max_height = .px(240) } },
    .{ ".zxe-about", .{
        .max_width = .px(360),
        .max_height = .px(240),
        .overflow = .auto,
        .padding = .px2(6, 10),
        .border_left = .raw("1px solid var(--zxe-border)"),
        .font_family = .raw("system-ui, sans-serif"),
        .line_height = .number(1.5),
        .overflow_wrap = .break_word,
    } },
    .{ ".zxe-about:empty", .{ .display = .none } },
    .{ "@media (max-width: 640px)", .{ .nest = &.{.{ ".zxe-about", .{ .display = .none } }} } },
    .{ ".zxe-kind", .{ .flex = .none, .width = .px(16), .text_align = .center, .font_style = .normal, .font_size = .px(11), .color = .raw(syntaxColor("operator")) } },
    .{ ".zxe-kind::before", .{ .content = .raw("'·'") } },
    .{ ".zxe-kind[data-kind='function']::before, .zxe-kind[data-kind='method']::before, .zxe-kind[data-kind='constructor']::before", .{
        .content = .raw("'ƒ'"),
        .color = .raw(syntaxColor("function")),
    } },
    .{ ".zxe-kind[data-kind='field']::before, .zxe-kind[data-kind='property']::before", .{ .content = .raw("'p'"), .color = .raw(syntaxColor("constant")) } },
    .{ ".zxe-kind[data-kind='variable']::before", .{ .content = .raw("'v'") } },
    .{ ".zxe-kind[data-kind='constant']::before, .zxe-kind[data-kind='value']::before", .{ .content = .raw("'c'"), .color = .raw(syntaxColor("constant")) } },
    .{ ".zxe-kind[data-kind='struct']::before, .zxe-kind[data-kind='class']::before, .zxe-kind[data-kind='interface']::before, .zxe-kind[data-kind='type_parameter']::before", .{
        .content = .raw("'T'"),
        .color = .raw(syntaxColor("type")),
    } },
    .{ ".zxe-kind[data-kind='enum']::before, .zxe-kind[data-kind='enum_member']::before", .{ .content = .raw("'e'"), .color = .raw(syntaxColor("type")) } },
    .{ ".zxe-kind[data-kind='module']::before, .zxe-kind[data-kind='file']::before, .zxe-kind[data-kind='folder']::before", .{
        .content = .raw("'m'"),
        .color = .raw(syntaxColor("type")),
    } },
    .{ ".zxe-kind[data-kind='keyword']::before", .{ .content = .raw("'k'"), .color = .raw(syntaxColor("keyword")) } },
    .{ ".zxe-kind[data-kind='snippet']::before", .{ .content = .raw("'▭'") } },
    .{ ".zxe-prompt", .{
        .position = .absolute,
        .top = .px(6),
        .left = .percent(50),
        .z_index = .number(20),
        .width = .raw("min(560px, calc(100% - 16px))"),
        .transform = .raw("translateX(-50%)"),
        .border = .raw("1px solid var(--zxe-border)"),
        .border_radius = .px(6),
        .background = .variable("zxe-panel"),
        .box_shadow = .raw("0 6px 24px rgba(0, 0, 0, 0.45)"),
    } },
    .{ ".zxe-prompt.zxe-popup", .{
        .position = .fixed,
        .width = .max_content,
        .min_width = .px(200),
        .max_width = .raw("min(560px, calc(100vw - 16px))"),
        .transform = .none,
        .z_index = .number(1000),
    } },
    .{ ".zxe-prompt .zxe-list:empty", .{ .display = .none } },
    .{ ".zxe input", .{
        .width = .percent(100),
        .min_width = .px(0),
        .margin = .px(0),
        .padding = .px2(3, 8),
        .border = .raw("1px solid transparent"),
        .border_radius = .px(4),
        .outline = .none,
        .background = .variable("zxe-hover"),
        .color = .variable("zxe-text"),
        .font = .raw("var(--zxe-size) / 1.6 var(--zxe-font)"),
    } },
    .{ ".zxe input:focus", .{ .border_color = .variable("zxe-accent") } },
    .{ ".zxe-prompt-text", .{ .display = .block } },
    .{ "@media (pointer: coarse)", .{ .nest = &.{.{ ".zxe input", .{ .font_size = .px(16) } }} } },
    .{ ".zxe-find", .{
        .position = .absolute,
        .top = .px(0),
        .right = .px(14),
        .z_index = .number(10),
        .display = .none,
        .gap = .px(4),
        .width = .raw("min(440px, calc(100% - 28px))"),
        .padding = .px(5),
        .border = .raw("1px solid var(--zxe-border)"),
        .border_top = .px(0),
        .border_radius = .px4(0, 0, 6, 6),
        .background = .variable("zxe-panel"),
        .box_shadow = .raw("0 4px 16px rgba(0, 0, 0, 0.35)"),
    } },
    .{ ".zxe-find.zxe-open", .{ .display = .flex } },
    .{ ".zxe-find-rows", .{ .flex = .number(1), .min_width = .px(0) } },
    .{ ".zxe-find-row", .{ .display = .flex, .gap = .px(2), .align_items = .center } },
    .{ ".zxe-replace-row", .{ .display = .none, .margin_top = .px(4) } },
    .{ ".zxe-replacing .zxe-replace-row", .{ .display = .flex } },
    .{ ".zxe-find button", .{
        .flex = .none,
        .min_width = .px(24),
        .height = .px(24),
        .margin = .px(0),
        .padding = .px2(0, 4),
        .border = .raw("1px solid transparent"),
        .border_radius = .px(4),
        .background = .none,
        .color = .variable("zxe-current"),
        .font = .raw("12px / 1 var(--zxe-font)"),
        .cursor = .pointer,
    } },
    .{ ".zxe-find button:hover", .{ .background = .variable("zxe-hover"), .color = .variable("zxe-text") } },
    .{ ".zxe-find button:focus-visible", .{ .border_color = .variable("zxe-accent"), .outline = .none } },
    .{ ".zxe-find button[aria-pressed='true']", .{ .border_color = .variable("zxe-accent"), .background = .variable("zxe-selection"), .color = .variable("zxe-text") } },
    .{ ".zxe-find .zxe-find-more", .{ .min_width = .px(16), .height = .auto } },
    .{ ".zxe-find-more::before", .{ .content = .raw("'›'") } },
    .{ ".zxe-replacing .zxe-find-more::before", .{ .content = .raw("'⌄'") } },
    .{ ".zxe-find-count", .{
        .flex = .none,
        .min_width = .px(76),
        .padding = .px2(0, 4),
        .color = .variable("zxe-current"),
        .font = .raw("11px / 1 system-ui, sans-serif"),
        .text_align = .center,
    } },
    .{ ".zxe-invalid .zxe-find-count", .{ .color = .variable("zxe-error") } },
    .{ "@media (max-width: 520px)", .{ .nest = &.{.{ ".zxe-find-count", .{ .min_width = .px(0) } }} } },
};

const zxe_variables = "--zxe-font: var(--" ++ prefix ++ "font-mono, ui-monospace, Menlo, monospace); --zxe-size: 13px; --zxe-line: 1.6; --zxe-background: transparent; " ++
    "--zxe-text: " ++ ref("foreground") ++ "; --zxe-faint: " ++ mix(ref("foreground"), 35, "transparent") ++ "; " ++
    "--zxe-current: " ++ ref("muted-foreground") ++ "; --zxe-number: var(--zxe-faint); --zxe-number-current: var(--zxe-current); " ++
    "--zxe-gutter-border: transparent; --zxe-gutter-background: " ++ ref("background") ++ "; --zxe-accent: " ++ ref("primary") ++ "; " ++
    "--zxe-selection: " ++ mix(ref("primary"), 25, "transparent") ++ "; --zxe-selection-blurred: " ++ mix(ref("foreground"), 12, "transparent") ++ "; " ++
    "--zxe-active: " ++ mix(ref("foreground"), 4, "transparent") ++ "; --zxe-guide: " ++ mix(ref("foreground"), 9, "transparent") ++ "; " ++
    "--zxe-match: " ++ mix(ref("warning"), 30, "transparent") ++ "; --zxe-same: " ++ mix(ref("foreground"), 10, "transparent") ++ "; " ++
    "--zxe-panel: " ++ ref("popover") ++ "; --zxe-border: " ++ ref("border") ++ "; --zxe-hover: " ++ mix(ref("foreground"), 8, "transparent") ++ "; " ++
    "--zxe-error: " ++ ref("destructive") ++ "; --zxe-warning: " ++ ref("warning") ++ "; --zxe-info: " ++ ref("primary") ++ "; ";

/// No weights but for strong: a bold letter may be wider, and places are counted in columns.
pub const code_editor_tokens: []const Nested = tokens: {
    @setEvalBranchQuota(50_000);
    var out: []const Nested = &.{};
    for (syntax_colors ++ editor_colors) |color| {
        var name = color[0][0..color[0].len].*;
        std.mem.replaceScalar(u8, &name, '-', '_');
        const final = name;
        out = out ++ .{Nested{ ".tok-" ++ final, .{ .color = .raw(syntaxColor(color[0])) } }};
    }
    break :tokens out ++ .{
        Nested{ ".tok-variable", .{ .color = .raw(syntaxColor("variable")) } },
        Nested{ ".tok-parameter", .{ .color = .raw(syntaxColor("parameter")) } },
        Nested{ ".tok-comment, .tok-parameter, .tok-emphasis", .{ .font_style = .italic } },
        Nested{ ".tok-strong", .{ .font_weight = .number(600) } },
        Nested{ ".tok-link", .{ .text_decoration = .underline } },
        Nested{ ".tok-deprecated", .{ .text_decoration = .line_through } },
    };
};

pub const studio_parts: []const Nested = &.{
    .{ ".studio, .storage", .{
        .extra = "--studio-bg: " ++ ref("background") ++ "; --studio-border: " ++ ref("border") ++ "; --studio-hover: " ++ ref("accent") ++ "; --studio-muted: " ++ ref("muted-foreground") ++ "; --studio-text: " ++ ref("foreground") ++ "; ",
    } },
    .{ ".studio", .{
        .border = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .border_radius = .px(10),
        .display = .grid,
        .flex = .join(&.{ .number(1), .number(1), .px(0) }),
        .grid_template_columns = .raw("220px minmax(0, 1fr)"),
        .min_height = .px(0),
        .overflow = .hidden,
    } },
    .{ ".studio-sidebar", .{
        .border_right = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .display = .flex,
        .flex_direction = .column,
        .gap = .rem(0.5),
        .min_height = .px(0),
        .padding = .rem(0.6),
    } },
    .{ ".studio-search", .{
        .background = .variable("studio-bg"),
        .border = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .border_radius = .px(7),
        .color = .variable("studio-text"),
        .font = .inherit,
        .font_size = .rem(0.85),
        .padding = .rem2(0.45, 0.6),
    } },
    .{ ".studio-sidebar-bar", .{
        .align_items = .center,
        .border_bottom = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .color = .variable("studio-muted"),
        .display = .flex,
        .font_size = .rem(0.8),
        .justify_content = .space_between,
        .padding_bottom = .rem(0.4),
    } },
    .{ ".studio-icon-button", .{
        .background = .variable("studio-bg"),
        .border = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .border_radius = .px(6),
        .color = .variable("studio-text"),
        .cursor = .pointer,
        .padding = .rem2(0.1, 0.45),
    } },
    .{ ".studio-tables", .{ .list_style = .none, .margin = .px(0), .overflow_y = .auto, .padding = .px(0) } },
    .{ ".studio-table", .{
        .align_items = .center,
        .background = .none,
        .border = .px(0),
        .border_radius = .px(6),
        .color = .variable("studio-text"),
        .cursor = .pointer,
        .display = .flex,
        .font = .inherit,
        .font_size = .rem(0.85),
        .gap = .rem(0.5),
        .padding = .rem2(0.4, 0.5),
        .text_align = .left,
        .width = .percent(100),
    } },
    .{ ".studio-table:hover", .{ .background = .variable("studio-hover") } },
    .{ ".studio-table-icon", .{ .color = .variable("studio-muted") } },
    .{ ".studio-main", .{ .display = .flex, .flex_direction = .column, .min_height = .px(0), .min_width = .px(0) } },
    .{ ".studio-tabs", .{
        .background = .variable("studio-hover"),
        .box_shadow = .raw("inset 0 -1px var(--studio-border)"),
        .display = .flex,
        .overflow_x = .auto,
        .overflow_y = .hidden,
        .scrollbar_width = .thin,
    } },
    .{ ".studio-tab", .{
        .align_items = .center,
        .border_right = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .color = .variable("studio-muted"),
        .display = .flex,
        .flex = .none,
        .font_size = .rem(0.85),
    } },
    .{ ".studio-tab.active", .{ .background = .variable("studio-bg"), .color = .variable("studio-text") } },
    .{ ".studio-tab button, .studio-tab-add", .{ .background = .none, .border = .px(0), .color = .inherit, .cursor = .pointer, .font = .inherit } },
    .{ ".studio-tab button", .{ .padding = .join(&.{ .rem(0.5), .rem(0.3), .rem(0.5), .rem(1) }) } },
    .{ ".studio-tab .studio-tab-close", .{ .opacity = .number(0.45), .padding = .join(&.{ .rem(0.5), .rem(0.7), .rem(0.5), .rem(0.3) }) } },
    .{ ".studio-tab .studio-tab-close:hover", .{ .opacity = .number(1) } },
    .{ ".studio-tab-add", .{ .color = .variable("studio-muted"), .font_size = .rem(1), .padding = .join(&.{ .px(0), .rem(0.8) }) } },
    .{ ".studio-result-tabs .studio-tab button", .{ .padding = .rem2(0.5, 1) } },
    .{ ".studio-tab.failed", .{ .color = .variable(prefix ++ "destructive") } },
    .{ ".studio-result-error", .{
        .color = .variable(prefix ++ "destructive"),
        .font_size = .rem(0.85),
        .overflow = .auto,
        .padding = .rem(0.75),
    } },
    .{ ".studio-result-error small", .{ .color = .variable("studio-muted"), .margin_left = .rem(0.5) } },
    .{ ".studio-result-error pre", .{
        .background = .none,
        .color = .inherit,
        .font_family = .variable(prefix ++ "font-mono"),
        .margin = .join(&.{ .rem(0.4), .px(0), .px(0) }),
        .padding = .px(0),
        .white_space = .pre_wrap,
    } },
    .{ ".studio-editor", .{ .height = .px(180), .min_height = .px(0) } },
    .{ ".studio .zxe", .{ .extra = "--zxe-size: 14px; " } },
    .{ ".studio .zxe input", .{ .background = .variable("studio-hover") } },
    .{ ".studio-diagnostic", .{
        .flex = .number(1),
        .margin = .join(&.{ .px(0), .rem(0.75) }),
        .overflow = .hidden,
        .text_overflow = .ellipsis,
        .white_space = .nowrap,
    } },
    .{ ".studio-toolbar", .{
        .align_items = .center,
        .border_bottom = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .color = .variable("studio-muted"),
        .display = .flex,
        .font_size = .rem(0.8),
        .justify_content = .space_between,
        .padding = .rem2(0.45, 0.75),
    } },
    .{ ".studio-actions", .{ .align_items = .center, .display = .flex, .gap = .rem(0.5) } },
    .{ ".studio-shortcut", .{ .color = .variable("studio-muted"), .font_family = .inherit, .font_size = .rem(0.75) } },
    .{ ".studio-run", .{
        .align_items = .center,
        .background = .variable(prefix ++ "primary"),
        .border = .px(0),
        .border_radius = .px(7),
        .color = .variable(prefix ++ "primary-foreground"),
        .cursor = .pointer,
        .display = .inline_flex,
        .font = .inherit,
        .font_size = .rem(0.85),
        .gap = .rem(0.4),
        .padding = .rem2(0.4, 0.9),
    } },
    .{ ".studio-run-icon", .{
        .background = .raw("currentColor"),
        .clip_path = .raw("polygon(20% 8%, 92% 50%, 20% 92%)"),
        .display = .inline_block,
        .height = .rem(0.8),
        .width = .rem(0.8),
    } },
    .{ ".studio-run-icon.spinning", .{
        .animation = .raw("studio-spin .7s linear infinite"),
        .background = .none,
        .clip_path = .none,
        .border = .raw("2px solid currentColor"),
        .border_radius = .percent(50),
        .border_right_color = .transparent,
        .box_sizing = .border_box,
    } },
    .{ "@keyframes studio-spin", .{ .nest = &.{
        .{ "to", .{ .transform = .raw("rotate(360deg)") } },
    } } },
    .{ ".studio-run:hover:not(:disabled)", .{ .background = .variable(prefix ++ "primary") } },
    .{ ".studio-run:disabled", .{ .cursor = .progress, .opacity = .number(0.65) } },
    .{ ".studio-results", .{ .display = .flex, .flex = .number(1), .flex_direction = .column, .min_height = .px(0) } },
    .{ ".studio-results-empty", .{
        .background_image = .raw("radial-gradient(var(--studio-border) 1px, transparent 1px)"),
        .background_size = .px2(14, 14),
    } },
    .{ ".studio-grid", .{ .flex = .number(1), .overflow = .auto } },
    .{ ".studio-grid:focus-visible", .{ .outline = .none } },
    .{ ".studio-grid table", .{
        .border_collapse = .separate,
        .border_spacing = .px(0),
        .font_family = .variable(prefix ++ "font-mono"),
        .font_size = .rem(0.8),
        .min_width = .percent(100),
        .table_layout = .fixed,
    } },
    .{ ".studio-grid th, .studio-grid td", .{
        .border_bottom = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .border_right = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .box_sizing = .border_box,
        .color = .variable("studio-text"),
        .height = .px(29),
        .line_height = .px(18),
        .overflow = .hidden,
        .padding = .join(&.{ .px(5), .rem(0.6) }),
        .position = .relative,
        .text_align = .left,
        .text_overflow = .ellipsis,
        .white_space = .nowrap,
    } },
    .{ ".studio-grid thead", .{ .position = .sticky, .top = .px(0), .z_index = .number(1) } },
    .{ ".studio-grid thead :is(th, td)", .{ .background = .raw(mix("var(--studio-muted)", 12, "var(--studio-bg)")) } },
    .{ ".studio-grid th button", .{
        .background = .none,
        .border = .px(0),
        .color = .inherit,
        .cursor = .pointer,
        .font = .inherit,
        .overflow = .hidden,
        .padding = .px(0),
        .text_align = .left,
        .text_overflow = .ellipsis,
        .width = .percent(100),
    } },
    .{ ".studio-grid th[aria-sort=\"ascending\"] button::after", .{ .content = .raw("\" ▲\"") } },
    .{ ".studio-grid th[aria-sort=\"descending\"] button::after", .{ .content = .raw("\" ▼\"") } },
    .{ ".studio-grid .studio-filters td:not(.studio-row-number)", .{ .padding = .px(2) } },
    .{ ".studio-grid td input", .{
        .background = .variable("studio-bg"),
        .border = .px(0),
        .box_sizing = .border_box,
        .color = .variable("studio-text"),
        .font = .inherit,
        .height = .percent(100),
        .padding = .join(&.{ .px(0), .rem(0.4) }),
        .width = .percent(100),
    } },
    .{ ".studio-grid .studio-row-number", .{
        .color = .variable("studio-muted"),
        .font_variant_numeric = .tabular_nums,
        .text_align = .right,
        .user_select = .none,
    } },
    .{ ".studio-grid td.number", .{ .font_variant_numeric = .tabular_nums, .text_align = .right } },
    .{ ".studio-grid td.null", .{ .color = .variable("studio-muted"), .font_style = .italic } },
    .{ ".studio-grid td.selected", .{ .box_shadow = .raw("inset 0 0 0 2px " ++ ref("primary")) } },
    .{ ".studio-grid td.editing", .{ .box_shadow = .raw("inset 0 0 0 2px " ++ ref("primary")), .padding = .px(2) } },
    .{ ".studio-grid td.edited", .{ .background = .raw(mix(ref("warning"), 22, "transparent")) } },
    .{ ".studio-grid td.changed", .{ .background = .raw(mix(ref("primary"), 28, "transparent")) } },
    .{ ".studio-grid tr.added td", .{ .background = .raw(mix(ref("primary"), 12, "transparent")) } },
    .{ ".studio-grid tr.deleted td", .{ .background = .raw(mix(ref("destructive"), 14, "transparent")), .text_decoration = .line_through } },
    .{ ".studio-link", .{
        .background = .variable("studio-bg"),
        .border = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .border_radius = .px(4),
        .color = .inherit,
        .cursor = .pointer,
        .font = .inherit,
        .line_height = .number(1),
        .opacity = .number(0),
        .padding = .rem2(0.1, 0.25),
        .position = .absolute,
        .right = .px(4),
        .top = .px(5),
    } },
    .{ ".studio-grid td:hover .studio-link, .studio-link:focus-visible", .{ .opacity = .number(1) } },
    .{ ".studio-split", .{ .display = .flex, .flex = .number(1), .min_height = .px(0) } },
    .{ ".studio-split .studio-grid", .{ .min_width = .px(0) } },
    .{ ".studio-viewer", .{
        .border_left = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .display = .flex,
        .flex = .none,
        .flex_direction = .column,
        .min_height = .px(0),
        .width = .raw("min(340px, 45%)"),
    } },
    .{ ".studio-status button, .studio-status select, .studio-popup button", .{
        .background = .none,
        .border = .raw("1px solid transparent"),
        .border_radius = .px(5),
        .color = .inherit,
        .cursor = .pointer,
        .font = .inherit,
        .padding = .join(&.{ .px(0), .rem(0.35) }),
    } },
    .{ ".studio-status button:hover:not(:disabled), .studio-status select:hover, .studio-popup button:hover", .{
        .background = .variable("studio-hover"),
        .color = .variable("studio-text"),
    } },
    .{ ".studio-status button:disabled", .{ .cursor = .default, .opacity = .number(0.4) } },
    .{ ".studio-main [aria-pressed=\"true\"], .studio-modes [aria-pressed=\"true\"]", .{
        .background = .raw(mix(ref("primary"), 18, "transparent")),
        .color = .variable("studio-text"),
    } },
    .{ ".studio-status .studio-actions", .{ .flex_wrap = .wrap, .row_gap = .px(0), .white_space = .nowrap } },
    .{ ".studio-status .studio-actions:last-child", .{ .margin_left = .auto } },
    .{ ".studio-message", .{
        .flex = .join(&.{ .number(1), .number(1), .rem(10) }),
        .margin = .join(&.{ .px(0), .rem(0.75) }),
        .min_width = .px(0),
        .overflow = .hidden,
        .text_overflow = .ellipsis,
        .white_space = .nowrap,
    } },
    .{ ".studio-message:empty", .{ .flex_basis = .px(0) } },
    .{ ".studio-menu", .{ .position = .relative } },
    .{ ".studio-popup", .{
        .background = .variable("studio-bg"),
        .border = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .border_radius = .px(7),
        .bottom = .rem(1.8),
        .box_shadow = .raw("0 6px 18px rgb(0 0 0 / .18)"),
        .min_width = .rem(13),
        .padding = .rem(0.4),
        .position = .absolute,
        .right = .px(0),
        .z_index = .number(3),
    } },
    .{ ".studio-popup-row", .{ .align_items = .center, .display = .flex, .gap = .rem(0.3), .padding = .rem2(0.15, 0.5) } },
    .{ ".studio-popup-row span", .{ .flex = .number(1) } },
    .{ ".studio-pending, .studio-warning", .{
        .background = .raw(mix(ref("warning"), 14, "transparent")),
        .border_top = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .color = .variable("studio-text"),
    } },
    .{ ".studio-params", .{
        .border_bottom = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .display = .flex,
        .flex_wrap = .wrap,
        .font_size = .rem(0.8),
        .gap = .rem2(0.4, 0.8),
        .max_height = .rem(5),
        .overflow_y = .auto,
        .padding = .rem2(0.4, 0.75),
    } },
    .{ ".studio-params input, .studio-save input", .{
        .background = .variable("studio-bg"),
        .border = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .border_radius = .px(6),
        .color = .variable("studio-text"),
        .font = .inherit,
        .padding = .rem2(0.2, 0.4),
    } },
    .{ ".studio-panel", .{ .overflow = .hidden } },
    .{ ".studio-panel-body", .{ .flex = .number(1), .font_size = .rem(0.85), .min_height = .px(0), .overflow = .auto, .padding = .rem(0.75) } },
    .{ ".studio-panel-body h3", .{ .font_size = .rem(0.85), .margin = .join(&.{ .rem(1), .px(0), .rem(0.3) }) } },
    .{ ".studio-sql", .{
        .background = .none,
        .border = .px(0),
        .color = .variable("studio-text"),
        .font_family = .variable(prefix ++ "font-mono"),
        .font_size = .rem(0.8),
        .margin = .px(0),
        .overflow = .auto,
        .padding = .rem2(0.5, 0.75),
        .white_space = .pre_wrap,
    } },
    .{ ".studio-structure", .{ .border_collapse = .collapse, .font_size = .rem(0.8) } },
    .{ ".studio-structure :is(th, td)", .{
        .border_bottom = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .padding = .join(&.{ .rem(0.3), .rem(1.2), .rem(0.3), .px(0) }),
        .text_align = .left,
    } },
    .{ ".studio-plan", .{
        .font_family = .variable(prefix ++ "font-mono"),
        .font_size = .rem(0.8),
        .list_style = .none,
        .margin = .join(&.{ .rem(0.5), .px(0) }),
        .padding = .px(0),
    } },
    .{ ".studio-plan li", .{ .border_left = .join(&.{ .px(2), .solid, .variable("studio-border") }), .padding = .rem2(0.15, 0.6) } },
    .{ ".studio-plan li.scan", .{ .border_left_color = .variable(prefix ++ "warning") } },
    .{ ".studio-plan small", .{ .color = .variable(prefix ++ "warning"), .margin_left = .rem(0.6) } },
    .{ ".studio-canvas", .{ .position = .relative } },
    .{ ".studio-canvas path", .{ .fill = .none, .stroke = .variable("studio-muted"), .stroke_width = .number(1.5) } },
    .{ ".studio-box", .{
        .background = .variable("studio-bg"),
        .border_radius = .px(6),
        .box_shadow = .join(&.{ .px(0), .px(0), .px(0), .px(1), .variable("studio-border") }),
        .font_size = .rem(0.75),
        .overflow = .hidden,
        .position = .absolute,
    } },
    .{ ".studio-box button", .{
        .background = .variable("studio-hover"),
        .border = .px(0),
        .color = .variable("studio-text"),
        .cursor = .pointer,
        .display = .block,
        .font = .inherit,
        .font_weight = .number(600),
        .height = .px(28),
        .overflow = .hidden,
        .padding = .join(&.{ .px(0), .rem(0.6) }),
        .text_align = .left,
        .text_overflow = .ellipsis,
        .width = .percent(100),
    } },
    .{ ".studio-box div", .{
        .align_items = .center,
        .box_sizing = .border_box,
        .display = .flex,
        .gap = .rem(0.5),
        .height = .px(22),
        .justify_content = .space_between,
        .padding = .join(&.{ .px(0), .rem(0.6) }),
        .white_space = .nowrap,
    } },
    .{ ".studio-box span", .{ .overflow = .hidden, .text_overflow = .ellipsis } },
    .{ ".studio-box small", .{ .color = .variable("studio-muted") } },
    .{ ".studio-box .key span", .{ .font_weight = .number(600) } },
    .{ ".studio-box .link span", .{ .text_decoration = .raw("underline dotted") } },
    .{ ".studio-modes button", .{
        .background = .none,
        .border = .px(0),
        .border_radius = .px(5),
        .color = .inherit,
        .cursor = .pointer,
        .font = .inherit,
        .padding = .rem2(0.15, 0.35),
    } },
    .{ ".studio-list", .{ .display = .flex, .flex = .number(1), .flex_direction = .column, .gap = .rem(0.5), .min_height = .px(0) } },
    .{ ".studio-save", .{ .display = .flex, .font_size = .rem(0.8), .gap = .rem(0.3) } },
    .{ ".studio-save input", .{ .flex = .number(1), .min_width = .px(0) } },
    .{ ".studio-row:not([hidden])", .{ .align_items = .center, .display = .flex } },
    .{ ".studio-row > :first-child", .{ .flex = .number(1), .min_width = .px(0) } },
    .{ ".studio-item", .{
        .background = .none,
        .border = .px(0),
        .border_radius = .px(6),
        .color = .variable("studio-text"),
        .cursor = .pointer,
        .display = .block,
        .font = .inherit,
        .font_size = .rem(0.8),
        .overflow = .hidden,
        .padding = .rem2(0.35, 0.5),
        .text_align = .left,
        .text_overflow = .ellipsis,
        .white_space = .nowrap,
        .width = .percent(100),
    } },
    .{ ".studio-item:hover", .{ .background = .variable("studio-hover") } },
    .{ ".studio-item code", .{
        .background = .none,
        .border = .px(0),
        .display = .block,
        .overflow = .hidden,
        .padding = .px(0),
        .text_overflow = .ellipsis,
    } },
    .{ ".studio-item small:not(.studio-error)", .{ .color = .variable("studio-muted") } },
    .{ ".studio-row-action", .{
        .background = .none,
        .border = .px(0),
        .color = .variable("studio-muted"),
        .cursor = .pointer,
        .opacity = .number(0),
        .padding = .rem2(0.2, 0.3),
    } },
    .{ ".studio-row:hover .studio-row-action, .studio-row:focus-within .studio-row-action", .{ .opacity = .number(1) } },
    .{ "@media (hover: none)", .{ .nest = &.{
        .{ ".studio-row-action, .studio-link", .{ .opacity = .number(1) } },
    } } },
    .{ ".studio-status", .{
        .border_top = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .color = .variable("studio-muted"),
        .display = .flex,
        .flex_wrap = .wrap,
        .font_variant_numeric = .tabular_nums,
        .justify_content = .space_between,
        .font_size = .rem(0.8),
        .margin = .px(0),
        .padding = .rem2(0.4, 0.75),
    } },
    .{ ".studio-error", .{ .color = .variable(prefix ++ "destructive") } },
    .{ ".studio-table.active", .{ .background = .raw(mix(ref("primary"), 16, "transparent")) } },
    .{ ".studio-table small", .{ .color = .variable("studio-muted"), .flex = .none, .margin_left = .auto } },
    .{ ".studio-button", .{
        .background = .variable("studio-bg"),
        .border = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .border_radius = .px(7),
        .color = .variable("studio-text"),
        .cursor = .pointer,
        .font = .inherit,
        .font_size = .rem(0.8),
        .padding = .rem2(0.35, 0.7),
    } },
    .{ ".studio-button.primary", .{
        .background = .variable(prefix ++ "primary"),
        .border_color = .transparent,
        .color = .variable(prefix ++ "primary-foreground"),
    } },
    .{ ".studio-button.danger", .{ .color = .variable(prefix ++ "destructive") } },
    .{ ".studio-button:disabled", .{ .cursor = .default, .opacity = .number(0.5) } },
    .{ ".studio-button:hover:not(:disabled, .primary)", .{ .background = .variable("studio-hover") } },
    .{ ".studio :is(button, input, select, textarea):focus-visible, .storage :is(button, input, select, textarea):focus-visible", .{
        .outline = .join(&.{ .px(2), .solid, .variable(prefix ++ "primary") }),
        .outline_offset = .px(-2),
    } },
    .{ ".storage", .{
        .background = .variable("studio-bg"),
        .color = .variable("studio-text"),
        .display = .grid,
        .flex = .join(&.{ .number(1), .number(1), .px(0) }),
        .font_size = .px(13),
        .grid_template_columns = .raw("190px minmax(0, 1fr)"),
        .min_height = .px(0),
    } },
    .{ ".storage-sources", .{
        .border_right = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .min_height = .px(0),
        .overflow_y = .auto,
        .padding = .rem(0.6),
    } },
    .{ ".storage-group + .storage-group", .{
        .border_top = .join(&.{ .px(1), .solid, .variable("studio-border") }),
        .margin_top = .rem(0.6),
        .padding_top = .rem(0.6),
    } },
    .{ ".storage-group h2", .{
        .font_size = .rem(0.85),
        .margin = .join(&.{ .px(0), .px(0), .rem(0.3) }),
        .padding = .join(&.{ .px(0), .rem(0.5) }),
    } },
    .{ ".storage-group h3", .{
        .color = .variable("studio-muted"),
        .font_size = .rem(0.8),
        .font_weight = .number(500),
        .margin = .join(&.{ .rem(0.5), .px(0), .rem(0.1) }),
        .padding = .join(&.{ .px(0), .rem(0.5) }),
    } },
    .{ ".storage-note", .{ .color = .variable("studio-muted"), .font_size = .rem(0.8), .margin = .px(0), .padding = .rem2(0.3, 0.5) } },
    .{ ".storage-note.studio-error", .{ .color = .variable(prefix ++ "destructive") } },
    .{ ".storage-body", .{ .display = .flex, .min_height = .px(0), .min_width = .px(0) } },
    .{ ".storage .studio", .{ .border = .px(0), .border_radius = .px(0) } },
    .{ ".storage-name", .{ .min_width = .px(0), .overflow = .hidden, .text_overflow = .ellipsis, .white_space = .nowrap } },
    .{ ".storage-crumbs", .{ .min_width = .px(0), .overflow_wrap = .anywhere } },
    .{ ".storage-crumbs button", .{
        .background = .none,
        .border = .px(0),
        .color = .inherit,
        .cursor = .pointer,
        .font = .inherit,
        .padding = .join(&.{ .px(0), .rem(0.15) }),
    } },
    .{ ".storage-crumbs button:hover", .{ .color = .variable("studio-text"), .text_decoration = .underline } },
    .{ ".storage-empty", .{
        .align_items = .center,
        .color = .variable("studio-muted"),
        .display = .flex,
        .flex = .number(1),
        .flex_direction = .column,
        .justify_content = .center,
        .padding = .rem(1),
    } },
    .{ ".storage-value", .{ .display = .flex, .flex = .number(1), .flex_direction = .column, .min_height = .px(0) } },
    .{ ".storage-value .studio-actions", .{ .flex = .none, .margin_left = .rem(0.75) } },
    .{ ".storage-new", .{ .flex = .number(1), .min_width = .px(0) } },
    .{ ".storage-text", .{
        .background = .none,
        .border = .px(0),
        .border_radius = .px(0),
        .color = .variable("studio-text"),
        .flex = .number(1),
        .font_family = .variable(prefix ++ "font-mono"),
        .font_size = .rem(0.85),
        .line_height = .number(1.5),
        .margin = .px(0),
        .min_height = .px(0),
        .outline = .none,
        .overflow = .auto,
        .padding = .rem2(0.6, 0.75),
        .resize = .none,
        .tab_size = .number(4),
    } },
    .{ ".storage-file", .{ .flex = .number(1), .min_height = .px(0) } },
    .{ ".storage-file .zxe", .{ .extra = "--zxe-size: 13px; " } },
    .{ ".storage-hex", .{ .white_space = .pre } },
    .{ ".storage-delete", .{ .color = .variable(prefix ++ "destructive") } },
    .{ "@media (prefers-reduced-motion: reduce)", .{ .nest = &.{
        .{ ".studio-run-icon.spinning", .{ .animation_duration = .s(3) } },
    } } },
    .{ "@media (max-width: 700px)", .{ .nest = &.{
        .{ ".studio", .{ .grid_template_columns = .raw("1fr"), .min_height = .rem(24) } },
        .{ ".studio-sidebar", .{
            .border_right = .px(0),
            .border_bottom = .join(&.{ .px(1), .solid, .variable("studio-border") }),
            .max_height = .px(180),
        } },
        .{ ".studio-results", .{ .min_height = .px(240) } },
        .{ ".storage", .{ .grid_template_columns = .raw("1fr"), .grid_template_rows = .raw("auto minmax(0, 1fr)") } },
        .{ ".storage-sources", .{
            .border_bottom = .join(&.{ .px(1), .solid, .variable("studio-border") }),
            .border_right = .px(0),
            .max_height = .px(150),
        } },
    } } },
};

pub const chat: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .width = .percent(100),
    .min_width = .px(0),
    .min_height = .px(0),
    .max_height = .percent(100),
    .overflow = .hidden,
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .raw(radius(4)),
    .background = .variable(prefix ++ "card"),
    .nest = &.{
        .{ "> header", .{
            .display = .flex,
            .align_items = .center,
            .justify_content = .space_between,
            .gap = .px(12),
            .padding = .join(&.{ .px(10), .px(12), .px(10), .px(16) }),
            .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
        } },
        .{ "> header > strong", .{ .min_width = .px(0), .overflow = .hidden, .text_overflow = .ellipsis, .white_space = .nowrap } },
        .{ "> footer", .{ .display = .grid, .grid_template_columns = .raw("minmax(0, 1fr)"), .gap = .px(8), .padding = .join(&.{ .px(4), .px(12), .px(12) }) } },
    },
};

pub const chat_welcome: Style = .{
    .flex = .number(1),
    .display = .flex,
    .flex_direction = .column,
    .align_items = .center,
    // Tall contents stay reachable from the top.
    .justify_content = .raw("safe center"),
    .gap = .px(16),
    .min_height = .px(0),
    .padding = .px(16),
    .overflow_y = .auto,
    .text_align = .center,
    .nest = &.{.{ "> strong", .{ .font_size = .px(20), .letter_spacing = .em(-0.01) } }},
};

pub const chat_failed: Style = .{
    .display = .flex,
    .align_items = .center,
    .justify_content = .space_between,
    .gap = .px(12),
    .padding = .join(&.{ .px(8), .px(8), .px(8), .px(12) }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .raw(mix(ref("destructive"), 10, "transparent")),
};

pub const chat_note: Style = .{
    .margin = .px(0),
    .overflow_wrap = .anywhere,
    .nest = &.{.{ "p&", .{ .margin = .px(0) } }},
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12.5),
    .text_align = .center,
};

/// Scrolls from the bottom, so new text stays in view without a script. A new question snaps
/// there from anywhere, while its reply is still only dots; after that you can read further up.
pub const messages: Style = .{
    .flex = .number(1),
    .display = .flex,
    .flex_direction = .column_reverse,
    .min_height = .px(0),
    .overflow_y = .auto,
    .extra = "overscroll-behavior: contain; scrollbar-gutter: stable both-edges; ",
    .nest = &.{
        .{ sel("&:has(.typing)"), .{ .extra = "scroll-snap-type: y mandatory; " } },
        .{ sel(".message:has(> .typing)"), .{ .extra = "scroll-snap-align: end; scroll-margin-bottom: 16px; " } },
        .{ "&:focus-visible", .{ .outline = .raw("2px solid " ++ ref("ring")), .outline_offset = .px(-2) } },
    },
};

/// Shows once you scroll up, in browsers with scroll-driven animations.
pub const messages_latest: Style = .{
    .visibility = .hidden,
    .position = .sticky,
    .bottom = .px(8),
    .z_index = .number(1),
    .flex = .none,
    .align_self = .center,
    .margin_top = .px(-32),
    .nest = &.{
        .{ sel("&.btn"), .{ .width = .px(32), .height = .px(32), .border_radius = .px(999), .box_shadow = .raw(shadow_md) } },
        .{ "@supports (animation-timeline: scroll())", .{ .extra = "animation: " ++ prefix ++ "latest linear both; animation-timeline: scroll(nearest block); animation-range: 40px 120px; " } },
    },
};

pub const file_tree: Style = .{
    .width = .percent(100),
    .font_size = .px(13.5),
    .nest = &.{
        .{ "ul", .{ .margin = .px(0), .padding = .px(0), .list_style = .none } },
        .{ "ul :is(li, li + li)", .{ .margin = .px(0) } },
        .{ "ul ul", .{ .margin_left = .px(13), .padding_left = .px(8), .border_left = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }) } },
        .{ "summary, li > :is(a, button, span)", .{
            .display = .flex,
            .align_items = .center,
            .gap = .px(6),
            .width = .percent(100),
            .min_height = .px(28),
            .padding = .join(&.{ .px(2), .px(6) }),
            .border = .px(0),
            .border_radius = .raw(radius(-4)),
            .background = .none,
            .color = .variable(prefix ++ "foreground"),
            .font = .inherit,
            .text_align = .left,
            .text_decoration = .none,
            .list_style = .none,
        } },
        .{ "summary::-webkit-details-marker", .{ .display = .none } },
        .{ ":is(summary, a, button)", .{ .cursor = .pointer } },
        .{ ":is(summary, a, button):hover", .{ .background = .variable(prefix ++ "accent") } },
        .{ "summary > a", .{ .flex = .number(1), .min_width = .px(0), .overflow = .hidden, .color = .inherit, .text_decoration = .none, .text_overflow = .ellipsis, .white_space = .nowrap } },
        .{ ":is(summary, a, button):focus-visible", focused },
        .{ "[aria-current]", .{ .background = .variable(prefix ++ "accent"), .font_weight = .number(500) } },
        .{ sel(".icon"), .{ .width = .px(15), .height = .px(15), .color = .variable(prefix ++ "muted-foreground") } },
        .{ sel(":is(summary, .is-folder) > .icon:first-child"), .{ .width = .px(12), .height = .px(12), .transition = .raw("transform 0.15s") } },
        .{ sel("details[open] > summary > .icon:first-child, .is-folder[aria-expanded=true] > .icon:first-child"), .{ .transform = .raw("rotate(90deg)") } },
        // In line with the names of folders, which have an arrow.
        .{ "li > :is(a, button, span):not(.is-folder) > :first-child", .{ .margin_left = .px(18) } },
        .{ "li > * > span", .{ .min_width = .px(0), .overflow = .hidden, .text_overflow = .ellipsis, .white_space = .nowrap } },
        .{ ".is-removed > span", .{ .text_decoration = .line_through } },
    },
};

pub const file_note: Style = .{
    .flex = .number(1),
    .min_width = .px(0),
    .overflow = .hidden,
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .em(0.92),
    .font_weight = .number(400),
    .text_overflow = .ellipsis,
    .white_space = .nowrap,
};

/// Two panes where they fit. Where they don't, folders open from the list alone.
pub const explorer: Style = .{
    .width = .percent(100),
    .min_width = .px(0),
    .max_height = .percent(100),
    .extra = "container-type: inline-size; ",
    .nest = &.{
        .{ "> div", .{
            .display = .grid,
            .grid_template_columns = .raw("minmax(0, 1fr)"),
            .grid_template_rows = .raw("minmax(0, 1fr)"),
            .height = .percent(100),
            .overflow = .hidden,
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .border_radius = .raw(radius(4)),
            .background = .variable(prefix ++ "card"),
        } },
        .{ "> div:has(> aside)", .{ .grid_template_columns = .raw("minmax(180px, 260px) minmax(0, 1fr)") } },
        .{ "> div > aside", .{ .min_width = .px(0), .padding = .px(8), .overflow = .auto, .border_right = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }), .extra = "overscroll-behavior: contain; " } },
        .{ "@container (max-width: 620px)", .{ .nest = &.{
            .{ "> div:has(> aside)", .{ .grid_template_columns = .raw("minmax(0, 1fr)") } },
            .{ "> div > aside", .{ .display = .none } },
            .{ sel(".explorer-main > header > form"), .{ .width = .percent(100) } },
        } } },
    },
};

pub const explorer_main: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .min_width = .px(0),
    .min_height = .px(0),
    .nest = &.{
        .{ "> header", .{
            .display = .flex,
            .flex = .none,
            .flex_wrap = .wrap,
            .align_items = .center,
            .gap = .px(8),
            .min_height = .px(52),
            .padding = .raw("8px 12px 8px 16px"),
            .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
        } },
        .{ "> header > form", .{ .display = .flex, .align_items = .center, .gap = .px(4) } },
        .{ "> header > form > input", .{ .flex = .number(1), .min_width = .px(0) } },
        .{ sel("> header > .crumbs"), .{ .flex = .raw("1 1 160px"), .flex_wrap = .wrap, .margin = .px(0), .overflow_wrap = .anywhere } },
    },
};

pub const explorer_body: Style = .{
    .nest = &.{.{ sel(".code-block"), .{ .border = .px(0), .border_radius = .px(0) } }},
    .flex = .number(1),
    .min_height = .px(0),
    .overflow = .auto,
    .extra = "overscroll-behavior: contain; ",
    .focus_visible = &.{ .outline = .raw("2px solid " ++ ref("ring")), .outline_offset = .px(-2) },
};

pub const explorer_list: Style = .{ .nest = &.{
    .{ "thead th", .{ .position = .sticky, .z_index = .number(1), .top = .px(0), .background = .variable(prefix ++ "card") } },
    .{ "th > a", .{ .display = .inline_flex, .align_items = .center, .gap = .px(4), .color = .inherit, .text_decoration = .none } },
    .{ "th > a:hover", .{ .color = .variable(prefix ++ "foreground") } },
    .{ "td", .{ .padding = .join(&.{ .px(0), .px(16) }), .height = .px(40) } },
    .{ "td:first-child", .{ .width = .percent(100), .max_width = .px(0) } },
    .{ "td > a", .{ .display = .flex, .align_items = .center, .gap = .px(10), .min_height = .px(40), .color = .inherit, .text_decoration = .none } },
    .{ "td > a > span", .{ .min_width = .px(0), .overflow = .hidden, .text_overflow = .ellipsis, .white_space = .nowrap } },
    .{ "td > a:hover > span", .{ .text_decoration = .underline } },
    .{ sel("td .icon"), .{ .color = .variable(prefix ++ "muted-foreground") } },
    .{ "td > a > small:not([title])", .{ .flex = .raw("0 9 auto"), .min_width = .px(0), .overflow = .hidden, .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12), .text_overflow = .ellipsis, .white_space = .nowrap } },
    .{ "td.is-num", .{ .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(13) } },
    .{ "@container (max-width: 420px)", .{ .nest = &.{.{ ".is-num + .is-num", .{ .display = .none } }} } },
} };

pub const explorer_grid: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("repeat(auto-fill, minmax(116px, 1fr))"),
    .gap = .px(8),
    .margin = .px(0),
    .padding = .px(12),
    .list_style = .none,
    .nest = &.{
        .{ ":is(li, li + li)", .{ .position = .relative, .min_width = .px(0), .margin = .px(0) } },
        .{ "a", .{ .display = .grid, .justify_items = .center, .gap = .px(2), .padding = .px(10), .border_radius = .variable(prefix ++ "radius"), .color = .inherit, .text_align = .center, .text_decoration = .none } },
        .{ "a:hover", .{ .background = .variable(prefix ++ "accent") } },
        .{ "a:focus-visible", focused },
        .{ "a > span", .{ .display = .grid, .place_items = .center, .width = .percent(100), .height = .px(64), .color = .variable(prefix ++ "muted-foreground") } },
        .{ sel("a > span > .icon"), .{ .width = .px(36), .height = .px(36), .extra = "stroke-width: 1.25; " } },
        .{ "img", .{ .max_width = .percent(100), .height = .px(64), .border_radius = .raw(radius(-4)), .extra = "object-fit: contain; " } },
        .{ "strong", .{ .max_width = .percent(100), .overflow = .hidden, .font_size = .px(13), .font_weight = .number(500), .text_overflow = .ellipsis, .white_space = .nowrap } },
        .{ "small", .{ .max_width = .percent(100), .overflow = .hidden, .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12), .text_overflow = .ellipsis, .white_space = .nowrap } },
        .{ "li > div", .{ .position = .absolute, .top = .px(4), .right = .px(4) } },
    },
};

pub const explorer_more: Style = .{ .margin = .px(0), .padding = .px(16), .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(13), .text_align = .center };

pub const file_change: Style = .{
    .margin_left = .auto,
    .font = .raw("500 11.5px/1 " ++ ref("font-mono")),
    .nest = &.{
        .{ "&.is-added", .{ .color = .variable(prefix ++ "success") } },
        .{ "&:is(.is-changed, .is-renamed)", .{ .color = .variable(prefix ++ "warning") } },
        .{ "&.is-removed", .{ .color = .variable(prefix ++ "destructive") } },
    },
};

/// Two panes where they fit, by the width of the inbox itself rather than the window's.
pub const inbox: Style = .{
    .width = .percent(100),
    .min_width = .px(0),
    .max_height = .percent(100),
    .extra = "container-type: inline-size; ",
    .nest = &.{
        .{ "> div", .{
            .display = .grid,
            .grid_template_columns = .raw("minmax(240px, 340px) minmax(0, 1fr)"),
            .grid_template_rows = .raw("minmax(0, 1fr)"),
            .height = .percent(100),
            .overflow = .hidden,
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .border_radius = .raw(radius(4)),
            .background = .variable(prefix ++ "card"),
        } },
        .{ "@container (max-width: 680px)", .{ .nest = &.{
            .{ "> div", .{ .grid_template_columns = .raw("minmax(0, 1fr)") } },
            .{ sel("&:not(.is-open) > div > .inbox-main"), .{ .display = .none } },
            .{ sel("&.is-open > div > .inbox-side"), .{ .display = .none } },
        } } },
        .{ "@container (min-width: 680.02px)", .{ .nest = &.{.{ sel(".thread-back"), .{ .display = .none } }} } },
    },
};

pub const inbox_side: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .min_width = .px(0),
    .border_right = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .nest = &.{
        .{ "> header", .{ .display = .flex, .align_items = .center, .justify_content = .space_between, .gap = .px(8), .min_height = .px(52), .padding = .raw("0 12px 0 16px"), .font_size = .px(15) } },
        .{ "> form", .{ .display = .flex, .gap = .px(8), .padding = .raw("0 12px 10px") } },
        .{ sel("> form > .input"), .{ .flex = .number(1), .min_width = .px(0) } },
        .{ sel("> form > .select"), .{ .flex = .none, .width = .auto } },
        .{ sel("> .tabs"), .{ .flex = .none, .margin = .px(0), .padding = .raw("0 8px") } },
        .{ ":is(ul, ul ul)", .{ .flex = .number(1), .min_height = .px(0), .margin = .px(0), .padding = .px(6), .overflow_y = .auto, .list_style = .none, .extra = "overscroll-behavior: contain; " } },
        // Rows out of view cost nothing.
        .{ ":is(li, li + li)", .{ .margin = .px(0), .extra = "content-visibility: auto; contain-intrinsic-size: auto 76px; " } },
    },
};

/// Drawn before it is in view, or it would never come near.
pub const inbox_more: Style = .{
    .display = .flex,
    .justify_content = .center,
    .padding = .px(10),
    .nest = &.{.{ sel(".inbox-side &"), .{ .extra = "content-visibility: visible; " } }},
};

pub const inbox_row: Style = .{
    .position = .relative,
    .display = .flex,
    .gap = .px(12),
    .padding = .join(&.{ .px(10), .px(10) }),
    .border_radius = .variable(prefix ++ "radius"),
    .color = .inherit,
    .text_decoration = .none,
    .hover = &.{ .background = .raw(mix(ref("accent"), 60, "transparent")) },
    .nest = &.{
        .{ "&.is-active", .{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground"), .extra = "scroll-initial-target: nearest; " } },
        .{ "&:focus-visible", .{ .outline = .raw("2px solid " ++ ref("ring")), .outline_offset = .px(-2) } },
        .{ "> span:last-child", .{ .display = .grid, .flex = .number(1), .gap = .px(1), .min_width = .px(0), .font_size = .px(13.5) } },
        .{ "> span:last-child > span", .{ .display = .flex, .align_items = .center, .gap = .px(8), .min_width = .px(0), .overflow = .hidden, .text_overflow = .ellipsis, .white_space = .nowrap } },
        .{ "strong, span > span > span:first-child", .{ .flex = .number(1), .min_width = .px(0), .overflow = .hidden, .text_overflow = .ellipsis } },
        .{ "strong", .{ .font_size = .px(14), .font_weight = .number(500) } },
        .{ "small, span > span > span:first-child", .{ .color = .variable(prefix ++ "muted-foreground") } },
        .{ "small", .{ .flex = .none, .font_size = .px(12) } },
        .{ "&.is-unread strong", .{ .font_weight = .number(650) } },
        .{ "&.is-unread span > span > span:first-child", .{ .color = .inherit } },
        .{ "b", .{
            .flex = .none,
            .min_width = .px(18),
            .padding = .raw("0 5px"),
            .border_radius = .px(999),
            .background = .variable(prefix ++ "primary"),
            .color = .variable(prefix ++ "primary-foreground"),
            .font = .raw("600 11px/18px " ++ ref("font-sans")),
            .text_align = .center,
        } },
        .{ sel("> span > span > .badge.badge"), .{ .flex = .none, .margin_top = .px(4), .color = .inherit } },
    },
};

pub const inbox_none: Style = .{
    .display = .grid,
    .flex = .number(1),
    .place_items = .center,
    .margin = .px(0),
    .padding = .px(16),
    .color = .variable(prefix ++ "muted-foreground"),
    .text_align = .center,
};

pub const inbox_main: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .min_width = .px(0),
    .min_height = .px(0),
    .nest = &.{
        .{ "> *", .{ .flex = .number(1), .min_height = .px(0) } },
        // The inbox has the border already.
        .{ sel("> .chat"), .{ .border = .px(0), .border_radius = .px(0) } },
    },
};

pub const thread: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .min_width = .px(0),
    .min_height = .px(0),
    .nest = &.{
        .{ "> header", .{
            .display = .flex,
            .align_items = .center,
            .gap = .px(10),
            .min_height = .px(52),
            .padding = .raw("6px 12px 6px 16px"),
            .border_bottom = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
        } },
        .{ "> header > div:first-of-type", .{ .display = .grid, .flex = .number(1), .min_width = .px(0) } },
        .{ "> header > div:first-of-type > *", .{ .overflow = .hidden, .text_overflow = .ellipsis, .white_space = .nowrap } },
        .{ "> header small", .{ .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12.5) } },
        .{ "> footer", .{ .padding = .raw("4px 12px 12px") } },
        .{ sel(".messages > .messages-list"), .{ .gap = .px(16), .margin = .raw("0 auto auto"), .padding = .px(16), .list_style = .none } },
        .{ ":is(li, li + li)", .{ .margin = .px(0) } },
    },
};

pub const thread_back: Style = .{ .margin_left = .px(-8) };

pub const thread_day: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(12),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12),
    .nest = &.{.{ "&::before, &::after", .{ .content = .raw("\"\""), .flex = .number(1), .height = .px(1), .background = .variable(prefix ++ "border") } }},
};

pub const thread_more: Style = .{ .display = .flex, .justify_content = .center };

pub const thread_reactions: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .gap = .px(4),
    .margin_top = .px(-8),
    .padding = .raw("0 8px"),
    .nest = &.{.{ "> span", .{
        .padding = .raw("1px 7px"),
        .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
        .border_radius = .px(999),
        .background = .variable(prefix ++ "card"),
        .font_size = .px(12),
    } }},
};

pub const thread_message: Style = .{
    .display = .flex,
    .gap = .px(10),
    .nest = &.{
        .{ "> div", .{ .display = .flex, .flex_direction = .column, .align_items = .flex_start, .gap = .px(4), .min_width = .px(0), .max_width = .raw("min(85%, 560px)") } },
        .{ "small", .{ .display = .flex, .gap = .px(6), .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12) } },
        .{ "> div > p", .{
            .margin = .px(0),
            .padding = .join(&.{ .px(8), .px(14) }),
            .border_radius = .px(18),
            .background = .variable(prefix ++ "muted"),
            .overflow_wrap = .anywhere,
            .white_space = .pre_wrap,
        } },
        .{ "&.is-mine", .{ .justify_content = .flex_end } },
        .{ "&.is-mine > div", .{ .align_items = .flex_end } },
        .{ "&.is-mine > div > p", .{ .background = .variable(prefix ++ "primary"), .color = .variable(prefix ++ "primary-foreground") } },
        .{ "&.is-note > div > p", .{ .background = .raw(mix(ref("warning"), 16, "transparent")), .color = .inherit } },
        // Under the message before, past where its picture is.
        .{ sel(".messages-list > &.is-joined"), .{ .margin_top = .px(-10) } },
        .{ "&.is-joined:not(.is-mine)", .{ .padding_left = .px(38) } },
        .{ "small.is-failed", .{ .color = .variable(prefix ++ "destructive") } },
        .{ "&.is-marked > div > p", .{ .outline = .raw("2px solid " ++ ref("ring")), .outline_offset = .px(2) } },
    },
};

pub const messages_list: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .gap = .px(20),
    .width = .percent(100),
    .max_width = .px(760),
    .margin = .raw("0 auto auto"),
    .padding = .px(16),
};

pub const message: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .gap = .px(10),
    .min_width = .px(0),
    .position = .relative,
    .nest = &.{
        .{ "&.is-user", .{ .align_items = .flex_end } },
        .{ "&.is-user > p", .{
            .max_width = .percent(85),
            .margin = .px(0),
            .padding = .join(&.{ .px(8), .px(14) }),
            .border_radius = .px(18),
            .background = .variable(prefix ++ "muted"),
            .overflow_wrap = .anywhere,
            .white_space = .pre_wrap,
        } },
    },
};

pub const message_actions: Style = .{
    .display = .flex,
    .gap = .px(4),
    .margin_left = .px(-8),
    .nest = &.{.{ sel(".btn"), .{
        .border_color = .transparent,
        .background = .transparent,
        .box_shadow = .none,
        .color = .variable(prefix ++ "muted-foreground"),
        .hover = &.{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground") },
    } }},
};

pub const typing: Style = .{
    .display = .inline_flex,
    .align_items = .center,
    .gap = .px(4),
    .height = .px(24),
    .nest = &.{
        .{ "> i", .{
            .width = .px(6),
            .height = .px(6),
            .border_radius = .px(999),
            .background = .variable(prefix ++ "muted-foreground"),
            .animation = .raw(prefix ++ "typing 1.2s ease-in-out infinite"),
        } },
        .{ "> i:nth-child(2)", .{ .extra = "animation-delay: 0.15s; " } },
        .{ "> i:nth-child(3)", .{ .extra = "animation-delay: 0.3s; " } },
    },
};

pub const sources: Style = .{
    .nest = &.{
        .{ "ol", .{ .display = .flex, .flex_wrap = .wrap, .gap = .px(6), .margin = .px(0), .padding = .px(0), .list_style = .none } },
        .{ ":is(li, li + li)", .{ .max_width = .percent(100), .margin = .px(0) } },
        .{ "a", .{
            .display = .inline_flex,
            .align_items = .center,
            .gap = .px(6),
            .max_width = .raw("min(280px, 100%)"),
            .padding = .join(&.{ .px(4), .px(10) }),
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .border_radius = .px(999),
            .color = .inherit,
            .font_size = .px(12.5),
            .text_decoration = .none,
            .white_space = .nowrap,
            .hover = &.{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground") },
        } },
        .{ "span", .{ .overflow = .hidden, .text_overflow = .ellipsis } },
        .{ "small", .{ .flex = .none, .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12) } },
    },
};

pub const suggestions: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .justify_content = .center,
    .gap = .px(8),
    .nest = &.{
        .{ "> button", .{
            .padding = .join(&.{ .px(7), .px(14) }),
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .border_radius = .px(18),
            .background = .variable(prefix ++ "card"),
            .color = .inherit,
            .font = .raw("inherit"),
            .font_size = .px(13.5),
            .text_align = .left,
            .max_width = .percent(100),
            .overflow_wrap = .anywhere,
            .cursor = .pointer,
            .hover = &.{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground") },
        } },
        .{ "> button:focus-visible", focused },
    },
};

pub const prompt_box: Style = .{
    .display = .flex,
    .flex_direction = .column,
    .gap = .px(6),
    .width = .percent(100),
    .padding = .px(8),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "input") }),
    .border_radius = .raw(radius(8)),
    .background = .variable(prefix ++ "card"),
    .box_shadow = .raw(shadow_xs),
    .cursor = .text,
    .nest = &.{
        .{ "&:has(textarea:focus-visible)", focused },
        .{ "textarea", .{
            .width = .percent(100),
            .max_height = .px(200),
            .padding = .join(&.{ .px(6), .px(8) }),
            .border = .px(0),
            .background = .transparent,
            .color = .inherit,
            .font = .raw("inherit"),
            .resize = .none,
            .extra = "outline: none; field-sizing: content; ",
        } },
        .{ "textarea::placeholder", .{ .color = .variable(prefix ++ "muted-foreground") } },
        .{ sel("&:not(:has(.prompt-files)):has(textarea:placeholder-shown) button[type=submit]"), .{ .opacity = .number(0.45) } },
        // iPhones zoom in on smaller text.
        .{ "@media (pointer: coarse)", .{ .nest = &.{.{ "textarea", .{ .font_size = .px(16) } }} } },
    },
};

pub const prompt_bar: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(4),
    .nest = &.{
        .{ sel("> .btn"), .{ .border_radius = .px(999) } },
        .{ sel("> button.btn"), .{ .margin_left = .auto } },
        .{ "> label", .{ .position = .relative } },
        .{ "> label:focus-within", focused },
    },
};

pub const prompt_files: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .gap = .px(6),
    .margin = .px(0),
    .padding = .px(0),
    .list_style = .none,
    .nest = &.{
        .{ ":is(li, li + li)", .{ .max_width = .percent(100), .margin = .px(0) } },
        .{ "span", .{
            .display = .inline_flex,
            .align_items = .center,
            .gap = .px(6),
            .max_width = .percent(100),
            .padding = .join(&.{ .px(5), .px(8) }),
            .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
            .border_radius = .raw(radius(-2)),
            .font_size = .px(12.5),
            .overflow_wrap = .anywhere,
        } },
        .{ "img, video", .{ .display = .block, .max_width = .percent(100), .max_height = .px(320), .border_radius = .variable(prefix ++ "radius") } },
        .{ "audio", .{ .display = .block, .width = .px(280), .max_width = .percent(100), .height = .px(40) } },
        .{ "a", .{ .color = .inherit, .text_decoration = .none } },
        .{ "button", .{
            .display = .inline_flex,
            .padding = .px(2),
            .border = .px(0),
            .border_radius = .px(4),
            .background = .transparent,
            .color = .variable(prefix ++ "muted-foreground"),
            .cursor = .pointer,
            .hover = &.{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground") },
        } },
        .{ "button:focus-visible", focused },
        .{ sel("button .icon"), .{ .width = .px(12), .height = .px(12) } },
    },
};

pub const trace: Style = .{
    .width = .percent(100),
    .min_width = .px(0),
    .margin = .px(0),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(14),
    .nest = &.{
        .{ "&:is(div), > summary", .{
            .display = .flex,
            .align_items = .center,
            .gap = .px(8),
            .min_height = .px(28),
            .list_style = .none,
        } },
        .{ "> summary", .{ .border_radius = .raw(radius(-4)), .cursor = .pointer } },
        .{ "> summary::-webkit-details-marker", .{ .display = .none } },
        .{ "> summary:hover", .{ .color = .variable(prefix ++ "foreground") } },
        .{ "> summary:focus-visible", focused },
        .{ sel("> summary > .icon"), .{ .width = .px(14), .height = .px(14), .transition = .raw("transform 0.15s") } },
        .{ sel("&[open] > summary > .icon"), .{ .transform = .raw("rotate(90deg)") } },
        .{ "&:is(div) > small, > summary > small", .{ .flex = .none, .font_size = .px(12.5), .font_variant_numeric = .tabular_nums } },
        .{ sel("&.is-failed > .trace-icon, &.is-failed > summary > .trace-icon"), .{ .color = .variable(prefix ++ "destructive") } },
        .{ sel("&.is-failed > .trace-title, &.is-failed > summary > .trace-title"), .{ .color = .variable(prefix ++ "foreground") } },
    },
};

pub const trace_icon: Style = .{
    .display = .inline_flex,
    .flex = .none,
    .align_items = .center,
    .justify_content = .center,
    .width = .px(16),
    .height = .px(20),
    .nest = &.{.{ sel("> .spinner"), .{ .width = .px(14), .height = .px(14) } }},
};

pub const trace_title: Style = .{
    .min_width = .px(0),
    .overflow = .hidden,
    .color = .inherit,
    .text_decoration = .none,
    .text_overflow = .ellipsis,
    .white_space = .nowrap,
    .nest = &.{.{ "&[href]:hover", .{ .color = .variable(prefix ++ "foreground"), .text_decoration = .underline } }},
};

pub const trace_body: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1fr)"),
    .gap = .px(8),
    .margin = .raw("4px 0 8px 7px"),
    .padding_left = .px(16),
    .border_left = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .nest = &.{
        .{ "> p", .{ .margin = .px(0) } },
        .{ sel("> .code-block"), .{ .margin = .px(0) } },
        .{ sel("> .markdown"), .{ .font_size = .inherit } },
        // Lines stay as close as they are outside of it.
        .{ sel("> .trace + .trace"), .{ .margin_top = .px(-8) } },
    },
};

pub const trace_steps: Style = .{
    .display = .grid,
    .gap = .px(6),
    .margin = .px(0),
    .padding = .px(0),
    .list_style = .none,
    .font_size = .px(14),
    .nest = &.{
        .{ "> :is(li, li + li)", .{ .display = .flex, .gap = .px(8), .margin = .px(0), .color = .variable(prefix ++ "muted-foreground"), .line_height = .px(20) } },
        .{ "> li > span:last-child", .{ .flex = .number(1), .min_width = .px(0), .overflow_wrap = .anywhere } },
        .{ "> li.is-running", .{ .color = .variable(prefix ++ "foreground") } },
        .{ sel("> li.is-done > .trace-icon"), .{ .color = .variable(prefix ++ "success") } },
        .{ sel("> li.is-failed > .trace-icon"), .{ .color = .variable(prefix ++ "destructive") } },
        .{ "> li.is-skipped > span:last-child", .{ .text_decoration = .line_through } },
        .{ "small", .{ .display = .block, .font_size = .px(12.5) } },
        .{ "small.is-inline", .{ .display = .raw("inline"), .margin_left = .px(6), .font_variant_numeric = .tabular_nums } },
        .{ sel(".code-block"), .{ .margin = .raw("6px 0 4px") } },
    },
};

pub const shimmer: Style = .{
    .background = .raw("linear-gradient(90deg, " ++ ref("muted-foreground") ++ " 35%, " ++ ref("foreground") ++ " 50%, " ++ ref("muted-foreground") ++ " 65%) 0 0 / 200% 100%"),
    .color = .transparent,
    .animation = .raw(prefix ++ "shimmer 2s linear infinite"),
    .extra = "-webkit-background-clip: text; background-clip: text; ",
    .nest = &.{.{ "@media (forced-colors: active)", .{ .color = .raw("CanvasText") } }},
};

pub const queue: Style = .{
    .display = .grid,
    .gap = .px(8),
    .width = .percent(100),
    .padding = .px(12),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "card"),
};

/// Setting `--ansi-0` to `--ansi-15` replaces the terminal's colors.
const ansi: [16]struct { []const u8, []const u8 } = .{
    .{ "#24292f", "#6e7681" },
    .{ "#c41e2b", "#ff7b72" },
    .{ "#116329", "#3fb950" },
    .{ "#8a5a00", "#d29922" },
    .{ "#0860c4", "#58a6ff" },
    .{ "#8250df", "#bc8cff" },
    .{ "#126d75", "#39c5cf" },
    .{ "#6e7781", "#b1bac4" },
    .{ "#57606a", "#8b949e" },
    .{ "#a40e26", "#ffa198" },
    .{ "#1a7f37", "#56d364" },
    .{ "#7a4f00", "#e3b341" },
    .{ "#0550ae", "#79c0ff" },
    .{ "#6639ba", "#d2a8ff" },
    .{ "#0b5f66", "#56d4dd" },
    .{ "#424a53", "#f0f6fc" },
};

const ansi_colors: []const Nested = colors: {
    var out: []const Nested = &.{.{ ".is-inverse", .{ .background = .variable(prefix ++ "foreground"), .color = .variable(prefix ++ "background") } }};
    for (ansi, 0..) |pair, i| {
        const color = std.fmt.comptimePrint("var(--{s}ansi-{d}, light-dark({s}, {s}))", .{ prefix, i, pair[0], pair[1] });
        out = out ++ .{
            Nested{ std.fmt.comptimePrint(".is-color-{d}", .{i}), .{ .color = .raw(color) } },
            Nested{ std.fmt.comptimePrint(".is-on-{d}", .{i}), .{ .background = .raw(color) } },
        };
    }
    break :colors out;
};

pub const terminal: Style = .{
    // A column that starts from its end keeps the last lines in view.
    .display = .flex,
    .flex_direction = .column_reverse,
    .overflow = .auto,
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "muted"),
    .color = .variable(prefix ++ "foreground"),
    .nest = ansi_colors ++ .{
        Nested{ "&:focus-visible", focused },
        Nested{ "> pre", .{
            .margin = .px(0),
            .padding = .px(12),
            .border = .px(0),
            .background = .none,
            .font = .raw("12.5px/1.6 " ++ ref("font-mono")),
            .white_space = .pre_wrap,
            .overflow_wrap = .anywhere,
            .extra = "tab-size: 4; ",
        } },
        Nested{ ".is-prompt", .{ .color = .variable(prefix ++ "muted-foreground"), .user_select = .none } },
        Nested{ ".is-bold", .{ .font_weight = .number(600) } },
        Nested{ ".is-dim", .{ .opacity = .number(0.65) } },
        Nested{ ".is-italic", .{ .font_style = .italic } },
        Nested{ ".is-underline", .{ .text_decoration = .underline } },
        Nested{ ".is-strike", .{ .text_decoration = .line_through } },
        Nested{ ".is-underline.is-strike", .{ .text_decoration = .raw("underline line-through") } },
    },
};

pub const stack_trace: Style = .{
    .display = .grid,
    .gap = .px(8),
    .width = .percent(100),
    .padding = .px(12),
    .border = .raw("1px solid " ++ mix(ref("destructive"), 30, ref("border"))),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .raw(mix(ref("destructive"), 5, ref("background"))),
    .color = .variable(prefix ++ "muted-foreground"),
    .font = .raw("12.5px/1.6 " ++ ref("font-mono")),
    .overflow_wrap = .anywhere,
    .nest = &.{
        .{ "> strong", .{ .color = .variable(prefix ++ "destructive"), .font_weight = .number(500), .white_space = .pre_wrap } },
        .{ "ol", .{ .display = .grid, .gap = .px(2), .margin = .px(0), .padding = .px(0), .list_style = .none } },
        .{ "ol > :is(li, li + li)", .{ .margin = .px(0) } },
        .{ "b", .{ .color = .variable(prefix ++ "foreground"), .font_weight = .number(500) } },
        .{ "summary", .{ .cursor = .pointer } },
        .{ "summary:focus-visible", focused },
        .{ "details > ol", .{ .margin_top = .px(6) } },
    },
};

pub const confirmation: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1fr)"),
    .gap = .px(10),
    .width = .percent(100),
    .margin = .px(0),
    .padding = .px(14),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "card"),
    .color = .variable(prefix ++ "card-foreground"),
    .font_size = .px(14),
    .nest = &.{
        .{ "> strong", .{ .font_weight = .number(500) } },
        .{ "> p", .{ .margin = .px(0) } },
        .{ sel("> .code-block"), .{ .margin = .px(0) } },
        .{ "> footer", .{ .display = .flex, .flex_wrap = .wrap, .justify_content = .flex_end, .gap = .px(8) } },
    },
};

pub const checkpoint: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(8),
    .width = .percent(100),
    .margin = .px(0),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(13),
    .nest = &.{
        .{ "&::after", .{ .content = .raw("\"\""), .order = .number(1), .flex = .number(1), .height = .px(1), .background = .variable(prefix ++ "border") } },
        .{ "> span", .{ .display = .inline_flex, .align_items = .center, .gap = .px(6), .min_width = .px(0) } },
        .{ sel("> .btn"), .{ .order = .number(2) } },
    },
};

pub const context_use: Style = .{
    .display = .inline_flex,
    .align_items = .center,
    .gap = .px(6),
    .height = .px(28),
    .padding = .join(&.{ .px(0), .px(8) }),
    .border = .px(0),
    .border_radius = .raw(radius(-4)),
    .background = .none,
    .color = .variable(prefix ++ "muted-foreground"),
    .font = .raw("13px/1 " ++ ref("font-sans")),
    .font_variant_numeric = .tabular_nums,
    .cursor = .default,
    .hover = &.{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground") },
    .nest = &.{
        .{ "&:focus-visible", focused },
        .{ "> i", .{
            .width = .px(14),
            .height = .px(14),
            .border_radius = .px(999),
            .background = .raw("conic-gradient(currentColor " ++ ref("used") ++ ", " ++ mix(ref("foreground"), 18, "transparent") ++ " 0)"),
            .extra = "-webkit-mask: radial-gradient(closest-side, transparent 62%, #000 66%); mask: radial-gradient(closest-side, transparent 62%, #000 66%); ",
        } },
    },
};

/// It sits by the prompt box, so its panel opens above.
pub const context_above: []const Nested = &.{
    .{ sel(".hover-card:has(> .context-use) > .hover-panel"), .{ .top = .auto, .bottom = .percent(100) } },
};

pub const context_panel: Style = .{
    .display = .grid,
    .gap = .px(8),
    .width = .px(224),
    .max_width = .percent(100),
    .font_size = .px(13),
    .font_variant_numeric = .tabular_nums,
    .nest = &.{
        .{ "> span", .{ .display = .flex, .justify_content = .space_between, .gap = .px(12), .color = .variable(prefix ++ "muted-foreground") } },
        .{ "strong", .{ .color = .variable(prefix ++ "foreground"), .font_weight = .number(500) } },
    },
};

pub const citation: Style = .{
    .display = .inline_block,
    .padding = .join(&.{ .px(0), .px(7) }),
    .border_radius = .px(999),
    .background = .variable(prefix ++ "muted"),
    .color = .variable(prefix ++ "muted-foreground"),
    .font_size = .px(12),
    .line_height = .px(19),
    .text_decoration = .none,
    .white_space = .nowrap,
    .hover = &.{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground") },
    .nest = &.{.{ "&:focus-visible", focused }},
};

pub const citation_list: Style = .{
    .display = .grid,
    .gap = .px(10),
    .font_size = .px(13),
    .line_height = .number(1.45),
    .nest = &.{
        .{ "> a", .{ .display = .grid, .min_width = .px(0), .color = .inherit, .text_decoration = .none } },
        .{ "> a:hover > strong", .{ .text_decoration = .underline } },
        .{ "strong", .{ .font_weight = .number(500) } },
        .{ "small", .{ .overflow = .hidden, .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12), .text_overflow = .ellipsis, .white_space = .nowrap } },
    },
};

pub const model_selector: Style = .{
    .display = .inline_flex,
    .gap = .px(2),
    .max_width = .percent(100),
    .nest = &.{
        .{ "> select", .{
            .min_width = .px(0),
            .height = .px(28),
            .padding = .join(&.{ .px(0), .px(6) }),
            .border = .px(0),
            .border_radius = .raw(radius(-4)),
            .background = .transparent,
            .color = .variable(prefix ++ "muted-foreground"),
            .font = .raw("500 13px/1 " ++ ref("font-sans")),
            .text_overflow = .ellipsis,
            .cursor = .pointer,
            .extra = "field-sizing: content; ",
        } },
        .{ "> select:hover", .{ .background = .variable(prefix ++ "accent"), .color = .variable(prefix ++ "accent-foreground") } },
        .{ "> select:focus-visible", focused },
        .{ "> select:disabled", .{ .opacity = .number(0.5), .cursor = .default } },
        .{ "option, optgroup", .{ .background = .variable(prefix ++ "popover"), .color = .variable(prefix ++ "popover-foreground") } },
    },
};

pub const questionnaire: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1fr)"),
    .gap = .px(20),
    .width = .percent(100),
    .margin = .px(0),
    .padding = .px(16),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .variable(prefix ++ "radius"),
    .background = .variable(prefix ++ "card"),
    .color = .variable(prefix ++ "card-foreground"),
    .font_size = .px(14),
    .nest = &.{
        .{ "> small", .{ .margin_bottom = .px(-12), .color = .variable(prefix ++ "muted-foreground"), .font_size = .px(12.5) } },
        .{ sel("> .choices"), .{ .gap = .px(8), .min_width = .px(0) } },
        .{ sel("> .choices[hidden]"), .{ .display = .none } },
        .{ "legend", .{ .margin_bottom = .px(4) } },
        .{ "legend > small", .{ .color = .variable(prefix ++ "muted-foreground"), .font_weight = .normal } },
        .{ "> footer", .{ .display = .flex, .justify_content = .flex_end, .gap = .px(8) } },
    },
};

pub const question_option: Style = .{
    .display = .flex,
    .align_items = .flex_start,
    .gap = .px(10),
    .padding = .join(&.{ .px(9), .px(12) }),
    .border = .join(&.{ .px(1), .solid, .variable(prefix ++ "border") }),
    .border_radius = .raw(radius(-2)),
    .cursor = .pointer,
    .hover = &.{ .background = .raw(mix(ref("accent"), 60, "transparent")) },
    .nest = &.{
        .{ "&:has(:checked)", .{ .border_color = .variable(prefix ++ "primary"), .background = .raw(mix(ref("primary"), 6, "transparent")) } },
        .{ "&:has(:disabled)", .{ .opacity = .number(0.5), .cursor = .default } },
        .{ "> input", .{ .margin = .raw("2px 0 0") } },
        .{ "small", .{ .display = .block } },
    },
};

pub const animations: []const Nested = &.{
    .{ "@keyframes " ++ prefix ++ "pop", .{ .nest = &.{.{ "from", .{ .opacity = .number(0), .transform = .raw("scale(0.96)") } }} } },
    .{ "@keyframes " ++ prefix ++ "from-left", .{ .nest = &.{.{ "from", .{ .transform = .raw("translateX(-100%)") } }} } },
    .{ "@keyframes " ++ prefix ++ "from-right", .{ .nest = &.{.{ "from", .{ .transform = .raw("translateX(100%)") } }} } },
    .{ "@keyframes " ++ prefix ++ "from-bottom", .{ .nest = &.{.{ "from", .{ .transform = .raw("translateY(100%)") } }} } },
    .{ "@keyframes " ++ prefix ++ "spin", .{ .nest = &.{.{ "to", .{ .transform = .raw("rotate(360deg)") } }} } },
    .{ "@keyframes " ++ prefix ++ "shimmer", .{ .nest = &.{.{ "from", .{ .background_position = .raw("200% 0") } }} } },
    .{ "@keyframes " ++ prefix ++ "typing", .{ .nest = &.{.{ "0%, 60%, 100%", .{ .opacity = .number(0.3) } }} } },
    .{ "@keyframes " ++ prefix ++ "latest", .{ .nest = &.{
        .{ "from", .{ .opacity = .number(0), .visibility = .hidden } },
        .{ "1%, to", .{ .visibility = .visible } },
        .{ "to", .{ .opacity = .number(1) } },
    } } },
    .{ "@keyframes " ++ prefix ++ "toast", .{ .nest = &.{
        .{ "from", .{ .opacity = .number(0), .transform = .raw("translateY(12px)") } },
        .{ "4%, 94%", .{ .opacity = .number(1), .transform = .none } },
        .{ "to", .{ .opacity = .number(0), .visibility = .hidden } },
    } } },
    .{ "@media (prefers-reduced-motion: reduce)", .{ .nest = &.{
        .{ sel(".dialog, .popover, .skeleton, .shimmer, .typing > i"), .{ .animation = .raw("none !important") } },
    } } },
};

pub const printing: []const Nested = &.{
    .{ "@media print", .{
        .nest = &.{
            .{ sel(".sidebar, .topbar, .alert"), .{ .display = .none } },
        },
    } },
};

const shadow_xs = "0 1px 2px 0 rgb(0 0 0 / 0.05)";
const shadow_md = "0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)";

const focused: Style = .{
    .outline = .join(&.{ .px(3), .solid, .raw(mix(ref("ring"), 50, "transparent")) }),
    .outline_offset = .px(0),
    .border_color = .variable(prefix ++ "ring"),
};

const desktop = "@media (min-width: 901px)";
const mobile = "@media (max-width: 900px)";

fn sel(comptime selector: []const u8) []const u8 {
    @setEvalBranchQuota(10_000);
    var out: []const u8 = "";
    for (selector, 0..) |c, i| {
        const prefixed = c == '.' and !std.mem.startsWith(u8, selector[i + 1 ..], "is-");
        out = out ++ .{c} ++ if (prefixed) prefix else "";
    }
    return out;
}

fn ref(comptime name: []const u8) []const u8 {
    return "var(--" ++ prefix ++ name ++ ")";
}

fn mix(comptime color: []const u8, comptime percent: comptime_int, comptime with: []const u8) []const u8 {
    return std.fmt.comptimePrint("color-mix(in srgb, {s} {d}%, {s})", .{ color, percent, with });
}

fn radius(comptime px: comptime_int) []const u8 {
    return std.fmt.comptimePrint("calc({s} {c} {d}px)", .{ ref("radius"), if (px < 0) '-' else '+', @abs(px) });
}
