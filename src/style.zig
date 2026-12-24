pub const prefix = @import("kit_options").prefix;

pub const base: []const Nested = &.{
    .{ if (prefix.len == 0) "*" else "[class^=\"" ++ prefix ++ "\"], [class*=\" " ++ prefix ++ "\"]", .{ .box_sizing = .border_box } },
};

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
};

pub const skeleton: Style = .{
    .display = .block,
    .height = .px(16),
    .border_radius = .raw(radius(-2)),
    .background = .variable(prefix ++ "muted"),
    .animation = .raw(prefix ++ "pulse 1.8s ease-in-out infinite"),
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
        .{ ":not(pre) > code", .{
            .padding = .join(&.{ .px(2), .px(5) }),
            .border_radius = .px(5),
            .background = .variable(prefix ++ "muted"),
            .font_family = .variable(prefix ++ "font-mono"),
            .font_size = .em(0.88),
        } },
    },
};

pub const animations: []const Nested = &.{
    .{ "@keyframes " ++ prefix ++ "pop", .{ .nest = &.{.{ "from", .{ .opacity = .number(0), .transform = .raw("scale(0.96)") } }} } },
    .{ "@keyframes " ++ prefix ++ "from-left", .{ .nest = &.{.{ "from", .{ .transform = .raw("translateX(-100%)") } }} } },
    .{ "@keyframes " ++ prefix ++ "from-right", .{ .nest = &.{.{ "from", .{ .transform = .raw("translateX(100%)") } }} } },
    .{ "@keyframes " ++ prefix ++ "spin", .{ .nest = &.{.{ "to", .{ .transform = .raw("rotate(360deg)") } }} } },
    .{ "@keyframes " ++ prefix ++ "pulse", .{ .nest = &.{.{ "50%", .{ .opacity = .number(0.5) } }} } },
    .{ "@keyframes " ++ prefix ++ "toast", .{ .nest = &.{
        .{ "from", .{ .opacity = .number(0), .transform = .raw("translateY(12px)") } },
        .{ "4%, 94%", .{ .opacity = .number(1), .transform = .none } },
        .{ "to", .{ .opacity = .number(0), .visibility = .hidden } },
    } } },
    .{ "@media (prefers-reduced-motion: reduce)", .{ .nest = &.{
        .{ sel(".dialog, .popover, .skeleton"), .{ .animation = .raw("none !important") } },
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

const std = @import("std");
const zx = @import("zx");
const Style = zx.Style;
const Nested = zx.style.Nested;
