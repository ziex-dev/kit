# kit

Components, page layouts and helpers for [Ziex](https://github.com/ziex-dev/ziex) apps. Docs and a demo: [kit.ziex.dev](https://kit.ziex.dev).

## Install

```sh
zig fetch --save git+https://github.com/ziex-dev/kit
```

```zig
// build.zig
const kit = @import("kit");

const ui = kit.init(b, .{});
const app = try ziex.init(b, exe, .{
    .app = .{ .styles = &.{ui.styles()} },
});
ui.addImport(app);
```

Link the styles in the root layout:

```zig
<head>
    <kit.Styles theme={kit.Theme.slate.css()} />
</head>
<body class="body">{children}</body>
```

Then use a component:

```zig
<kit.Button variant={.primary} href="/docs">Read the docs</kit.Button>
```

`kit.init` takes two options:

- `.icons = .lucide` adds every [Lucide](https://lucide.dev/icons) icon. Only the ones you use are compiled in.
- `.prefix = "ui-"` renames `.btn` to `.ui-btn` and `--primary` to `--ui-primary`.

## Guides

- [Themes](https://kit.ziex.dev/docs/themes)
- [Icons](https://kit.ziex.dev/docs/icons)
- [Tables](https://kit.ziex.dev/docs/tables)
- [Forms](https://kit.ziex.dev/docs/forms)
- [Sign in](https://kit.ziex.dev/docs/auth)
- [All components](https://kit.ziex.dev/docs/components)

## Development

`src/` is the kit and `site/` is its website.

```sh
zig build dev
zig build test
```
