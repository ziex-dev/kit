# syntax

The languages that `kit.Syntax` colors, compiled to WebAssembly. Apps copy the files in `prebuilt` and never build this package.

```sh
zig build update
zig build test
```

`zig build update` compiles every language and writes it to `prebuilt`. Add `-Donly=json` for one. It needs `cat` and `gzip`.

To add a language to the kit, fetch its grammar with `zig fetch --save=name <url>`, list it in `languages` in `build.zig`, and add it to `Language` in the kit's `build.zig`. Zig and ZX use Ziex's own parser instead of a grammar.

## Your own language

Copy this directory, change `languages` in `build.zig`, and give the file that `zig build` makes to `kit.init`:

```zig
.languages = &.{.{ .name = "elixir", .wasm = b.path("elixir.wasm") }},
```

A file made another way works too. It may import nothing, can be gzipped, and exports:

- `memory`
- `alloc(size) address`: where the page writes the code, as UTF-8
- `highlight(size) count`: reads the code and returns how many tokens it has
- `tokens() address`: the tokens, in order and not overlapping, each three `u32`: start, end and kind

Offsets count UTF-16 units. The kinds are in `src/Kind.zig`.

## Licenses

See [LICENSES.md](LICENSES.md).
