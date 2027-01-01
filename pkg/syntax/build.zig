const std = @import("std");

pub const package_util = @import("package.zig");
const wasm_libc = @import("wasm_libc");

pub const Grammar = struct {
    // Has `parser.c`, and `scanner.c` if there is one.
    src: std.Build.LazyPath,
    // `zig` for `tree_sitter_zig`. The language's name without one.
    symbol: ?[]const u8 = null,
    scanner: bool = false,
    // The later patterns win.
    highlights: []const std.Build.LazyPath,
    injections: []const std.Build.LazyPath = &.{},
};

const Language = struct {
    name: []const u8,
    dependency: []const u8,
    dir: []const u8 = "",
    symbol: ?[]const u8 = null,
    scanner: bool = false,
    // The later patterns win.
    queries: []const Query = &.{.{}},
    injections: []const Query = &.{},

    const Query = struct {
        // The language's own without one.
        dependency: ?[]const u8 = null,
        file: []const u8 = "queries/highlights.scm",
        // In `queries` here instead, for where the grammar's fall short.
        is_ours: bool = false,

        fn ours(comptime name: []const u8) Query {
            return .{ .file = "queries/" ++ name ++ ".scm", .is_ours = true };
        }
    };
};

const javascript: Language.Query = .{ .dependency = "javascript" };
const jsx: Language.Query = .{ .dependency = "javascript", .file = "queries/highlights-jsx.scm" };
const params: Language.Query = .{ .dependency = "javascript", .file = "queries/highlights-params.scm" };
const own_injections: Language.Query = .{ .file = "queries/injections.scm" };

const languages: []const Language = &.{
    .{ .name = "javascript", .dependency = "javascript", .scanner = true, .queries = &.{ javascript, jsx, params, .ours("javascript") } },
    .{ .name = "typescript", .dependency = "typescript", .dir = "typescript/", .scanner = true, .queries = &.{ javascript, .{} } },
    .{ .name = "tsx", .dependency = "typescript", .dir = "tsx/", .scanner = true, .queries = &.{ javascript, jsx, .{} } },
    .{ .name = "json", .dependency = "json", .queries = &.{ .{}, .ours("json") } },
    .{ .name = "python", .dependency = "python", .scanner = true },
    .{ .name = "bash", .dependency = "bash", .scanner = true },
    .{ .name = "html", .dependency = "html", .scanner = true, .queries = &.{ .{}, .ours("html") }, .injections = &.{ own_injections, .ours("html-injections") } },
    .{ .name = "css", .dependency = "css", .scanner = true, .queries = &.{ .{}, .ours("css") } },
    .{ .name = "go", .dependency = "go" },
    .{ .name = "rust", .dependency = "rust", .scanner = true },
    .{ .name = "c", .dependency = "c" },
    .{ .name = "sql", .dependency = "sql", .scanner = true },
    .{ .name = "yaml", .dependency = "yaml", .scanner = true },
    .{ .name = "cpp", .dependency = "cpp", .scanner = true, .queries = &.{ .{ .dependency = "c" }, .{} } },
    .{ .name = "java", .dependency = "java" },
    .{ .name = "ruby", .dependency = "ruby", .scanner = true },
    .{ .name = "php", .dependency = "php", .dir = "php/", .scanner = true },
    .{ .name = "csharp", .dependency = "csharp", .symbol = "c_sharp", .scanner = true },
    .{ .name = "toml", .dependency = "toml", .scanner = true },
    .{ .name = "lua", .dependency = "lua", .scanner = true },
    .{ .name = "diff", .dependency = "diff" },
    .{ .name = "make", .dependency = "make" },
    .{ .name = "zig", .dependency = "zig", .queries = &.{ .{}, .ours("zig") }, .injections = &.{.ours("zig-injections")} },
};

pub fn build(b: *std.Build) void {
    const names = b.option([]const []const u8, "language", "Build only this one, can be repeated") orelse &.{};
    const optimize = b.option(std.lang.Optimize, "optimize", "Defaults to small") orelse .small;
    if (b.package.isRoot() and names.len == 0) {
        for (languages) |language| addLanguage(b, language, optimize);
        addTests(b);
    } else for (names) |name| addLanguage(b, find(name) orelse std.debug.panic("the kit has no language named {s}", .{name}), optimize);
}

fn find(name: []const u8) ?Language {
    for (languages) |language| if (std.mem.eql(u8, language.name, name)) return language;
    return null;
}

fn addLanguage(b: *std.Build, language: Language, optimize: std.lang.Optimize) void {
    const file = addGrammar(b, language.name, grammarOf(b, language) orelse return, optimize) orelse return;
    b.addNamedLazyPath(language.name, file);
    b.getInstallStep().dependOn(&b.addInstallFile(file, b.fmt("{s}.wasm.gz", .{language.name})).step);
}

// `b` is this package's. Null while Zig still has something to fetch.
pub fn addGrammar(b: *std.Build, name: []const u8, grammar: Grammar, optimize: std.lang.Optimize) ?std.Build.LazyPath {
    if (package(b, "tree_sitter") == null) return null;
    const exe = b.addExecutable(.{ .name = name, .root_module = wasm(b, name, grammar, optimize) });
    exe.entry = .disabled;
    exe.root_module.export_symbol_names = &.{ "alloc", "tokens", "highlight", "track", "forget", "edit", "include", "paint", "folds", "pieces" };
    exe.stack_size = 256 * 1024;
    const run = b.addRunArtifact(tool(b, "pack", .fast));
    run.setName(b.fmt("pack {s}", .{name}));
    run.addFileArg(exe.getEmittedBin());
    return run.addOutputFileArg(b.fmt("{s}.wasm.gz", .{name}));
}

// Asks for all that is missing, as Zig then runs this again.
fn grammarOf(b: *std.Build, language: Language) ?Grammar {
    const source = package(b, language.dependency);
    const highlights = queryFiles(b, language, language.queries);
    const injections = queryFiles(b, language, language.injections);
    return .{
        .src = (source orelse return null).path(b.fmt("{s}src", .{language.dir})),
        .symbol = language.symbol,
        .scanner = language.scanner,
        .highlights = highlights orelse return null,
        .injections = injections orelse return null,
    };
}

fn queryFiles(b: *std.Build, language: Language, queries: []const Language.Query) ?[]const std.Build.LazyPath {
    const files = b.allocator.alloc(std.Build.LazyPath, queries.len) catch @panic("OOM");
    var is_fetched = true;
    for (queries, files) |query, *file| {
        if (query.is_ours) {
            file.* = b.path(query.file);
        } else if (package(b, query.dependency orelse language.dependency)) |dependency| {
            file.* = dependency.path(query.file);
        } else is_fetched = false;
    }
    return if (is_fetched) files else null;
}

fn package(b: *std.Build, name: []const u8) ?*std.Build.Dependency {
    // Its own, as another package may use one of these with other options.
    return b.createNamespace().lazyDependency(name, .{});
}

fn tool(b: *std.Build, name: []const u8, optimize: std.lang.Optimize) *std.Build.Step.Compile {
    return b.addExecutable(.{ .name = name, .root_module = b.createModule(.{
        .root_source_file = b.path(b.fmt("src/{s}.zig", .{name})),
        .target = b.graph.host,
        .optimize = optimize,
    }) });
}

fn wasm(b: *std.Build, name: []const u8, grammar: Grammar, optimize: std.lang.Optimize) *std.Build.Module {
    // Zig has no libc for wasm.
    const target = b.resolveTargetQuery(.{ .cpu_arch = .wasm32, .os_tag = .freestanding });
    const libc = b.dependency("wasm_libc", .{ .target = target, .optimize = optimize });
    const mod = b.createModule(.{
        .root_source_file = b.path("src/wasm.zig"),
        .target = target,
        .optimize = optimize,
        .strip = true,
        .sanitize_c = .off,
    });
    const options = b.addOptions();
    options.addOption([]const u8, "symbol", grammar.symbol orelse name);
    options.addOption(bool, "has_injections", grammar.injections.len > 0);
    mod.addOptions("options", options);

    const flags: []const []const u8 = &.{ "-std=c11", "-DNDEBUG", "-D_DEFAULT_SOURCE", "-D__wasi__" };
    mod.addIncludePath(b.path("src/include"));
    wasm_libc.includeHeaders(b, libc.path("include"), mod);
    mod.addObjectFile(libc.artifact("c").getEmittedBin());
    addRuntime(b, mod, flags);
    addParser(mod, grammar, flags);
    mod.addCSourceFile(.{ .file = compiledQueries(b, name, grammar), .flags = flags });
    return mod;
}

fn addRuntime(b: *std.Build, mod: *std.Build.Module, flags: []const []const u8) void {
    addHeaders(b, mod);
    mod.addCSourceFile(.{ .file = runtime(b).path(b, "src/lib.c"), .flags = flags });
}

fn addHeaders(b: *std.Build, mod: *std.Build.Module) void {
    for ([_][]const u8{ "include", "src", "src/wasm" }) |dir| mod.addIncludePath(runtime(b).path(b, dir));
}

fn runtime(b: *std.Build) std.Build.LazyPath {
    return package(b, "tree_sitter").?.path("lib");
}

fn addParser(mod: *std.Build.Module, grammar: Grammar, flags: []const []const u8) void {
    const b = mod.owner;
    mod.addIncludePath(grammar.src);
    mod.addCSourceFile(.{ .file = grammar.src.path(b, "parser.c"), .flags = flags });
    if (grammar.scanner) mod.addCSourceFile(.{ .file = grammar.src.path(b, "scanner.c"), .flags = flags });
}

// Its queries, parsed here and written as constants, so pages don't wait for that.
fn compiledQueries(b: *std.Build, name: []const u8, grammar: Grammar) std.Build.LazyPath {
    const flags: []const []const u8 = &.{ "-std=gnu11", "-D_DEFAULT_SOURCE", "-D_DARWIN_C_SOURCE" };
    const mod = b.createModule(.{
        .root_source_file = b.path("src/precompile.zig"),
        .target = b.graph.host,
        .optimize = .debug,
        .link_libc = true,
    });
    const options = b.addOptions();
    options.addOption([]const u8, "symbol", grammar.symbol orelse name);
    mod.addOptions("options", options);
    addHeaders(b, mod);
    mod.addCSourceFile(.{ .file = b.path("src/precompile.c"), .flags = flags });
    mod.linkLibrary(parserLibrary(b, name, grammar));
    const run = b.addRunArtifact(b.addExecutable(.{ .name = "precompile", .root_module = mod }));
    run.setName(b.fmt("compile the {s} queries", .{name}));
    const out = run.addOutputFileArg("queries.c");
    run.addFileArg(runtime(b).path(b, "src/query.c"));
    for (grammar.highlights) |file| run.addFileArg(file);
    if (grammar.injections.len > 0) {
        run.addArg("--injections");
        for (grammar.injections) |file| run.addFileArg(file);
    }
    return out;
}

// On its own, as each grammar comes with its own `tree_sitter/parser.h`.
fn parserLibrary(b: *std.Build, name: []const u8, grammar: Grammar) *std.Build.Step.Compile {
    const mod = b.createModule(.{ .target = b.graph.host, .optimize = .debug, .link_libc = true, .sanitize_c = .off });
    addParser(mod, grammar, &.{"-std=c11"});
    return b.addLibrary(.{ .name = b.fmt("tree-sitter-{s}", .{name}), .linkage = .static, .root_module = mod });
}

fn addTests(b: *std.Build) void {
    for (languages) |language| if (grammarOf(b, language) == null) return;
    if (package(b, "tree_sitter") == null) return;
    const flags: []const []const u8 = &.{ "-std=gnu11", "-D_DEFAULT_SOURCE", "-D_DARWIN_C_SOURCE" };
    const mod = b.createModule(.{
        .root_source_file = b.path("src/test.zig"),
        .target = b.graph.host,
        .link_libc = true,
        .sanitize_c = .off,
        // What the editor does with the languages, here without a browser.
        .imports = &.{.{ .name = "service", .module = b.createModule(.{ .root_source_file = b.path("../../src/code_editor/service.zig") }) }},
    });
    addRuntime(b, mod, flags);
    for ([_][]const u8{ "zig", "html", "css", "json", "javascript", "sql" }) |name| {
        const grammar = grammarOf(b, find(name).?).?;
        mod.linkLibrary(parserLibrary(b, name, grammar));
        mod.addCSourceFile(.{ .file = compiledQueries(b, name, grammar), .flags = flags });
    }
    b.step("test", "Run the tests").dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = mod })).step);
}
