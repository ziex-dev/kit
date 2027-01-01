const zx = @import("zx");

const Style = zx.Style;
const Nested = zx.style.Nested;

pub const prefix = "site-";

const wide = "@media (min-width: 961px)";
const narrow = "@media (max-width: 960px)";
const line: @FieldType(Style, "border") = .raw("1px solid var(--border)");

pub const page: []const Nested = &.{
    .{ "html", .{ .extra = "scroll-behavior: smooth; scroll-padding-top: 80px; " } },
};

pub const header: Style = .{
    .position = .sticky,
    .top = .px(0),
    .z_index = .raw("20"),
    .border_top = .raw("4px solid var(--chart)"),
    .border_bottom = .raw("1px solid var(--border)"),
    .background = .raw("color-mix(in srgb, var(--background) 88%, transparent)"),
    .extra = "backdrop-filter: blur(10px); ",
};

pub const bar: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(24),
    .max_width = .px(1280),
    .height = .px(60),
    .margin = .raw("0 auto"),
    .padding = .raw("0 24px"),
    .nest = &.{
        .{ narrow, .{ .gap = .px(14), .padding = .raw("0 16px") } },
    },
};

pub const brand: Style = .{
    .display = .inline_flex,
    .align_items = .center,
    .gap = .px(9),
    .color = .raw("var(--foreground)"),
    .font_weight = .raw("650"),
    .text_decoration = .none,
    .white_space = .nowrap,
};

pub const links: Style = .{
    .display = .flex,
    .gap = .px(20),
    .margin_right = .auto,
    .nest = &.{
        .{ "& a", .{ .color = .raw("var(--muted-foreground)"), .font_size = .px(14), .text_decoration = .none } },
        .{ "& a:hover, & a[aria-current]", .{ .color = .raw("var(--foreground)") } },
    },
};

pub const wide_only: Style = .{ .nest = &.{.{ "@media (max-width: 640px)", .{ .display = .none } }} };

pub const picker: Style = .{
    .width = .auto,
    .height = .px(32),
    .padding = .raw("0 8px"),
    .font_size = .px(13),
};

pub const docs: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("220px minmax(0, 1fr)"),
    .gap = .px(48),
    .max_width = .px(1280),
    .margin = .raw("0 auto"),
    .padding = .raw("0 24px"),
    .nest = &.{
        .{ narrow, .{ .display = .block, .padding = .raw("0 16px") } },
    },
};

pub const side: Style = .{
    .nest = &.{
        .{ wide, .{
            .position = .sticky,
            .top = .px(65),
            .align_self = .start,
            .height = .raw("calc(100dvh - 65px)"),
            .padding = .raw("28px 0"),
            .overflow_y = .auto,
        } },
        .{ narrow, .{ .margin = .raw("16px 0 0") } },
        .{ "& > summary", .{ .cursor = .pointer, .font_weight = .raw("550") } },
        .{ "& a", .{
            .display = .block,
            .padding = .raw("5px 10px"),
            .border_radius = .raw("calc(var(--radius) - 2px)"),
            .color = .raw("var(--muted-foreground)"),
            .font_size = .px(14),
            .text_decoration = .none,
        } },
        .{ "& a:hover", .{ .color = .raw("var(--foreground)") } },
        .{ "& a[aria-current]", .{
            .background = .raw("var(--accent)"),
            .color = .raw("var(--accent-foreground)"),
            .font_weight = .raw("550"),
        } },
    },
};

pub const side_title: Style = .{
    .margin = .raw("22px 10px 6px"),
    .color = .raw("var(--foreground)"),
    .font_size = .px(13),
    .font_weight = .raw("600"),
    .nest = &.{.{ "&:first-child", .{ .margin_top = .px(0) } }},
};

pub const side_toggle: Style = .{
    .display = .none,
    .nest = &.{.{ narrow, .{ .display = .flex, .width = .raw("100%") } }},
};

pub const side_open: Style = .{
    .position = .absolute,
    .opacity = .raw("0"),
    .pointer_events = .none,
};

pub const side_nav: Style = .{
    .nest = &.{
        .{ narrow, .{ .display = .none, .padding = .raw("16px 0 0") } },
        .{ ".site-side-open:checked ~ &", .{ .display = .block } },
    },
};

pub const article: Style = .{
    .width = .raw("100%"),
    .max_width = .px(780),
    .padding = .raw("36px 0 80px"),
    .nest = &.{
        .{ "& h1 + p:not(.editor-text *)", .{ .margin = .raw("0 0 28px"), .color = .raw("var(--muted-foreground)"), .font_size = .px(17) } },
    },
};

pub const example: Style = .{
    .margin = .raw("0 0 24px"),
    .border = line,
    .border_radius = .raw("var(--radius)"),
    .overflow = .hidden,
    .nest = &.{
        .{ "& > figure", .{ .margin = .px(0), .border = .raw("0"), .border_radius = .raw("0"), .border_top = .raw("1px solid var(--border)") } },
    },
};

pub const preview: Style = .{
    .display = .flex,
    .flex_wrap = .wrap,
    .align_items = .center,
    .justify_content = .center,
    .gap = .px(12),
    .min_height = .px(150),
    .padding = .px(32),
    .line_height = .raw("1.5"),
    .nest = &.{
        .{ "& > :is(form, nav, .card, .field, .alert, .page-head, .empty, .metric, .progress, .skeleton-text, .auth-methods, .choices, .combobox, .accordions, .prose, .trace, .queue, .stack-trace, div:has(> .trace))", .{ .width = .raw("100%"), .max_width = .px(460), .margin = .raw("0") } },
        .{ "& > :is(.page-head, .pager, .chart, .bar-list, .tracker, .calendar, div:has(> :is(.table-wrap, .table-scroll)))", .{ .max_width = .none } },
        .{ "@media (max-width: 640px)", .{ .padding = .px(20) } },
    },
};

pub const code: Style = .{
    .position = .relative,
    .margin = .raw("0 0 20px"),
    .border = line,
    .border_radius = .raw("var(--radius)"),
    .background = .raw("var(--muted)"),
    .overflow = .hidden,
    .nest = &.{
        .{ "& figcaption", .{
            .display = .flex,
            .align_items = .center,
            .justify_content = .space_between,
            .min_height = .px(40),
            .padding = .raw("0 8px 0 16px"),
            .border_bottom = .raw("1px solid var(--border)"),
            .color = .raw("var(--muted-foreground)"),
            .font = .raw("12.5px/1.4 var(--font-mono)"),
        } },
        .{ "& pre", .{
            .margin = .px(0),
            .padding = .raw("16px"),
            .overflow_x = .auto,
            .font = .raw("13px/1.65 var(--font-mono)"),
            .extra = "tab-size: 4; ",
        } },
        .{ "& code", .{ .font = .raw("inherit") } },
        .{ "& .hl-comment", .{ .color = .raw("var(--muted-foreground)") } },
        .{ "& :is(.hl-keyword, .hl-tag, .hl-builtin)", .{ .color = .raw("light-dark(#b4236a, #ff8ab8)") } },
        .{ "& :is(.hl-string, .hl-escape)", .{ .color = .raw("light-dark(#17713a, #8ddb9d)") } },
        .{ "& :is(.hl-component, .hl-type)", .{ .color = .raw("light-dark(#7a3fc4, #c9a6ff)") } },
        .{ "& :is(.hl-function, .hl-attribute)", .{ .color = .raw("light-dark(#1d5fc2, #8fc1ff)") } },
        .{ "& :is(.hl-number, .hl-literal, .hl-constant)", .{ .color = .raw("light-dark(#a04a00, #ffbd7a)") } },
    },
};

pub const table: Style = .{
    .margin = .raw("0 0 24px"),
    .border = line,
    .border_radius = .raw("var(--radius)"),
    .overflow_x = .auto,
    .nest = &.{
        .{ "& table", .{ .width = .raw("100%"), .border_collapse = .collapse, .font_size = .px(14) } },
        .{ "& :is(th, td)", .{ .padding = .raw("10px 14px"), .text_align = .left, .vertical_align = .top } },
        .{ "& th", .{ .background = .raw("var(--muted)"), .color = .raw("var(--muted-foreground)"), .font_size = .px(13), .font_weight = .raw("550") } },
        .{ "& tr + tr td, & tbody td", .{ .border_top = .raw("1px solid var(--border)") } },
    },
};

pub const playground: Style = .{ .margin_bottom = .px(32) };

/// Stays in view while you go down a long table.
pub const stage: Style = .{
    .margin_bottom = .px(12),
    .border = line,
    .border_radius = .raw("var(--radius)"),
    .background = .raw("var(--background)"),
    .nest = &.{
        .{ "@media (min-width: 961px) and (min-height: 860px)", .{ .position = .sticky, .top = .px(72), .z_index = .number(3) } },
        .{ ".site-preview", .{ .padding = .px(24) } },
    },
};

pub const live_code: Style = .{
    .max_height = .px(150),
    .margin = .px(0),
    .padding = .raw("12px 16px"),
    .border_top = .raw("1px solid var(--border)"),
    .background = .raw("var(--muted)"),
    .overflow = .auto,
    .font = .raw("12.5px/1.6 var(--font-mono)"),
    .white_space = .pre_wrap,
    .nest = &.{.{ "& code", .{ .font = .raw("inherit") } }},
};

pub const mail: Style = .{
    .width = .raw("100%"),
    .nest = &.{
        .{ "& > p", .{ .display = .flex, .gap = .px(8), .margin = .raw("0 0 12px"), .overflow = .hidden, .white_space = .nowrap } },
        .{ "& > p > span", .{ .color = .raw("var(--muted-foreground)") } },
        .{ "& > iframe", .{ .display = .block, .width = .raw("100%"), .height = .px(560), .border = line, .border_radius = .raw("var(--radius)"), .background = .raw("#fff") } },
        .{ "& > details", .{ .margin_top = .px(10), .font_size = .px(13) } },
        .{ "& pre", .{ .white_space = .pre_wrap } },
    },
};

pub const cards: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("repeat(auto-fill, minmax(220px, 1fr))"),
    .gap = .px(14),
};

pub const tile: Style = .{
    .display = .block,
    .padding = .px(18),
    .border = line,
    .border_radius = .raw("var(--radius)"),
    .background = .raw("var(--card)"),
    .color = .raw("var(--card-foreground)"),
    .text_decoration = .none,
    .nest = &.{
        .{ "&:is(a):hover", .{ .border_color = .raw("color-mix(in srgb, var(--foreground) 30%, var(--border))") } },
        .{ "& > .icon", .{ .width = .px(20), .height = .px(20), .margin_bottom = .px(12) } },
        .{ "& > strong", .{ .display = .block, .margin_bottom = .px(4), .font_weight = .raw("600") } },
        .{ "& > span", .{ .color = .raw("var(--muted-foreground)"), .font_size = .px(14), .line_height = .raw("1.5") } },
    },
};

pub const icons: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("repeat(auto-fill, minmax(44px, 1fr))"),
    .gap = .px(6),
    .margin_bottom = .px(24),
    .nest = &.{
        .{ "& > button", .{
            .align_items = .center,
            .justify_content = .center,
            .height = .px(44),
            .padding = .px(0),
            .border = line,
            .border_radius = .raw("var(--radius)"),
            .background = .none,
            .color = .raw("inherit"),
            .cursor = .pointer,
            .hover = &.{ .background = .raw("var(--accent)") },
        } },
        .{ "& .icon", .{ .width = .px(20), .height = .px(20) } },
        .{ "& > button:not(:hover, :focus-visible) > [role=tooltip]", .{ .display = .none } },
    },
};

pub const swatches: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("repeat(auto-fill, minmax(150px, 1fr))"),
    .gap = .px(10),
    .margin_bottom = .px(24),
};

pub const swatch: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(10),
    .padding = .raw("10px 12px"),
    .border = line,
    .border_radius = .raw("var(--radius)"),
    .font_size = .px(14),
    .nest = &.{
        .{ "& i", .{ .width = .px(18), .height = .px(18), .border_radius = .raw("50%"), .border = line } },
    },
};

pub const dot: Style = .{
    .display = .block,
    .width = .px(18),
    .height = .px(18),
    .border = line,
    .border_radius = .px(999),
};

pub const names: Style = .{ .display = .flex, .flex_wrap = .wrap, .gap = .px(6) };

pub const home: Style = .{
    .max_width = .px(1120),
    .margin = .raw("0 auto"),
    .padding = .raw("88px 24px 96px"),
    .nest = &.{
        .{ "@media (max-width: 640px)", .{ .padding = .raw("48px 16px 64px") } },
        .{ "& > h2", .{ .margin = .raw("88px 0 8px"), .font_size = .px(26), .letter_spacing = .raw("-0.02em") } },
        .{ "& > h2 + p", .{ .max_width = .px(620), .margin = .raw("0 0 24px"), .color = .raw("var(--muted-foreground)") } },
    },
};

pub const hero: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1.05fr) minmax(0, 1fr)"),
    .align_items = .center,
    .gap = .px(56),
    .nest = &.{
        .{ narrow, .{ .grid_template_columns = .raw("minmax(0, 1fr)"), .gap = .px(36) } },
        .{ "& h1", .{ .margin = .raw("0 0 16px"), .font_size = .raw("clamp(34px, 5vw, 52px)"), .line_height = .raw("1.08"), .letter_spacing = .raw("-0.035em") } },
        .{ "& p", .{ .max_width = .px(520), .margin = .raw("0 0 28px"), .color = .raw("var(--muted-foreground)"), .font_size = .px(18), .line_height = .raw("1.6") } },
        .{ "& figure", .{ .margin = .px(0) } },
    },
};

pub const buttons: Style = .{ .display = .flex, .flex_wrap = .wrap, .gap = .px(10) };

pub const showcase: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("repeat(3, minmax(0, 1fr))"),
    .align_items = .start,
    .gap = .px(16),
    .nest = &.{
        .{ narrow, .{ .grid_template_columns = .raw("minmax(0, 1fr)") } },
        .{ "& > div", .{ .display = .grid, .gap = .px(16) } },
        .{ "& .row", .{ .display = .flex, .align_items = .center, .gap = .px(10), .margin = .raw("0 0 12px") } },
        .{ "& .alert", .{ .margin = .px(0) } },
    },
};

pub const footer: Style = .{
    .border_top = .raw("1px solid var(--border)"),
    .color = .raw("var(--muted-foreground)"),
    .font_size = .px(13),
    .nest = &.{
        .{ "& > div", .{ .display = .flex, .flex_wrap = .wrap, .justify_content = .space_between, .gap = .px(12), .max_width = .px(1280), .margin = .raw("0 auto"), .padding = .raw("24px") } },
        .{ "& a", .{ .color = .raw("inherit") } },
    },
};

pub const demo: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("repeat(3, minmax(0, 1fr))"),
    .gap = .px(16),
    .margin_bottom = .px(16),
    .nest = &.{
        .{ narrow, .{ .grid_template_columns = .raw("minmax(0, 1fr)") } },
    },
};

pub const stack: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1fr)"),
    .gap = .px(16),
};

pub const halves: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("repeat(2, minmax(0, 1fr))"),
    .gap = .px(16),
    .nest = &.{
        .{ narrow, .{ .grid_template_columns = .raw("minmax(0, 1fr)") } },
    },
};

/// What an agent did, one below the other.
pub const run: Style = .{
    .display = .grid,
    .grid_template_columns = .raw("minmax(0, 1fr)"),
    .gap = .px(12),
    .max_width = .px(760),
};

pub const people: Style = .{
    .display = .flex,
    .align_items = .center,
    .gap = .px(10),
    .margin = .raw("0 0 12px"),
    .nest = &.{.{ "& .badge", .{ .margin_left = .auto } }},
};
