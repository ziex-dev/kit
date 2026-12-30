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

`kit.init` takes four options:

- `.icons = .lucide` adds every [Lucide](https://lucide.dev/icons) icon. Only the ones you use are compiled in.
- `.prefix = "ui-"` renames `.btn` to `.ui-btn` and `--primary` to `--ui-primary`.
- `.languages = &.{ .json, .ruby }` are the languages code is colored in, none by default. Only these are built, and pages fetch only the ones they show.
- `.lsp = true` adds `kit.lsp`, a client for language servers, and connects the code editor to them.

## Guides

- [Themes](https://kit.ziex.dev/docs/themes)
- [Icons](https://kit.ziex.dev/docs/icons)
- [Code](https://kit.ziex.dev/docs/code)
- [Tables](https://kit.ziex.dev/docs/tables)
- [Forms](https://kit.ziex.dev/docs/forms)
- [Sign in](https://kit.ziex.dev/docs/auth)
- [Emails](https://kit.ziex.dev/docs/emails)
- [Files](https://kit.ziex.dev/docs/files)
- [Inbox](https://kit.ziex.dev/docs/inbox)
- [AI chat](https://kit.ziex.dev/docs/chat)
- [AI agents](https://kit.ziex.dev/docs/agents)
- [Diffs](https://kit.ziex.dev/docs/diffs)
- [Text editor](https://kit.ziex.dev/docs/editor)
- [Code editor](https://kit.ziex.dev/docs/code-editor)
- [Database and storage](https://kit.ziex.dev/docs/storage)
- [All components](https://kit.ziex.dev/docs/components)

## Development

`src/` is the kit, `site/` is its website and `pkg/syntax/` builds the languages. To use a local copy of Ziex, add `--fork=../ziex` to these.

```sh
zig build dev
zig build test
```
