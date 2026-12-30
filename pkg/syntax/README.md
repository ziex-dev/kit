# syntax

The languages that `kit.Syntax` and the code editor color, compiled to WebAssembly. An app's build runs this for the languages in its `kit.init`, and downloads only their grammars.

```sh
zig build
zig build test
```

`zig build` compiles every language to `zig-out`. Add `-Dlanguage=json` for one.

The build also parses the queries and writes them as constants, so pages don't wait for that. If an upgrade of tree-sitter changes its private query structs, that step fails: the fields to write are in `src/precompile.c`.

To add a language to the kit, fetch its grammar with `zig fetch --save=name <url>`, make it `.lazy = true`, list it in `languages` in `build.zig`, and add it to `Language` in the kit's `build.zig`. Queries of our own, for where a grammar's fall short, are in `queries`.

## Your own language

Give its tree-sitter grammar to `kit.init`, and the build does the same with it:

```zig
.languages = &.{.{ .name = "elixir", .grammar = .{
    .src = elixir.path("src"),
    .scanner = true,
    .highlights = &.{elixir.path("queries/highlights.scm")},
} }},
```

Queries can use `#eq?`, `#match?`, `#any-of?` and their `not-` forms. `#lua-match?` is read as `#match?`, so Lua's `%` classes don't work.

Code in other languages is found by `.injections`, where a pattern names its language with `#set! injection.language` or captures it as `@injection.language`.

A file made another way works too, as `.wasm = b.path("elixir.wasm")`. It may import nothing, can be gzipped, and exports:

- `memory`
- `alloc(size) address`: where the page writes the code, as UTF-8
- `highlight(size) count`: reads the code and returns how many tokens it has
- `tokens() address`: the tokens, in order and not overlapping, each three `u32`: start, end and kind

Offsets count UTF-16 units. The kinds are the first 13 in `src/Kind.zig`.

The code editor needs more, for texts that stay open under an id. Here offsets count bytes, and every kind can be used:

- `track(id, size) bool`: opens the text that was written to `alloc`'s address
- `forget(id)`
- `edit(id, from, to, size) bool`: puts what was written there in place of a part
- `include(id, count) bool`: reads only the ranges written there, each two `u32`
- `paint(id, from, to) count`: the tokens of a part
- `folds(id) count`: the first and last line of what can be folded
- `pieces(id) count`: code in other languages: start, end, and the address of its language's name, which ends with a zero. Without a name, a piece goes on with the one before

What returns a count puts its rows at `tokens()`, and returns -1 when it fails.

## Licenses

See [LICENSES.md](LICENSES.md).
