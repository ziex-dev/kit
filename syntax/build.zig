const std = @import("std");

const Language = struct {
    name: []const u8,
    dependency: []const u8,
    // Where in the package the grammar is.
    dir: []const u8 = "",
    symbol: ?[]const u8 = null,
    scanner: bool = false,
    queries: []const Query = &.{.{}},

    const Query = struct { dependency: ?[]const u8 = null, file: []const u8 = "queries/highlights.scm" };
};

const javascript: Language.Query = .{ .dependency = "javascript" };
const jsx: Language.Query = .{ .dependency = "javascript", .file = "queries/highlights-jsx.scm" };

const languages: []const Language = &.{
    .{ .name = "javascript", .dependency = "javascript", .scanner = true, .queries = &.{ javascript, jsx } },
    .{ .name = "typescript", .dependency = "typescript", .dir = "typescript/", .scanner = true, .queries = &.{ javascript, .{} } },
    .{ .name = "tsx", .dependency = "typescript", .dir = "tsx/", .scanner = true, .queries = &.{ javascript, jsx, .{} } },
    .{ .name = "json", .dependency = "json" },
    .{ .name = "python", .dependency = "python", .scanner = true },
    .{ .name = "bash", .dependency = "bash", .scanner = true },
    .{ .name = "html", .dependency = "html", .scanner = true },
    .{ .name = "css", .dependency = "css", .scanner = true },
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
};

/// `zig build` compiles every language, `zig build update` also writes them to `prebuilt`.
/// Apps copy those files and never run this.
pub fn build(b: *std.Build) void {
    const only = b.option([]const u8, "only", "Build one language");
    const optimize = b.option(std.lang.Optimize, "optimize", "Defaults to small") orelse .small;
    const target = b.resolveTargetQuery(.{ .cpu_arch = .wasm32, .os_tag = .wasi });
    const update = b.step("update", "Write the languages to prebuilt");
    const files = b.addUpdateSourceFiles();
    update.dependOn(&files.step);

    for (languages) |language| {
        if (only) |name| if (!std.mem.eql(u8, name, language.name)) continue;
        add(b, files, language.name, grammar(b, language, target, optimize));
    }
    if (only == null or std.mem.eql(u8, only.?, "zig")) add(b, files, "zig", zig(b, optimize));

    const tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/Pattern.zig"),
        .target = b.graph.host,
    }) });
    b.step("test", "Run the tests").dependOn(&b.addRunArtifact(tests).step);
}

fn add(b: *std.Build, files: *std.Build.Step.UpdateSourceFiles, name: []const u8, root: *std.Build.Module) void {
    const exe = b.addExecutable(.{ .name = name, .root_module = root });
    exe.entry = .disabled;
    if (root.link_libc orelse false) exe.wasi_exec_model = .reactor;
    exe.root_module.export_symbol_names = &.{ "alloc", "highlight", "tokens" };
    exe.stack_size = 256 * 1024;
    b.getInstallStep().dependOn(&b.addInstallArtifact(exe, .{ .dest_dir = .{ .override = .prefix } }).step);
    const pack = b.addSystemCommand(&.{ "gzip", "-9", "-n", "-c" });
    pack.addFileArg(exe.getEmittedBin());
    files.addCopyFileToSource(pack.captureStdOut(.{}), b.fmt("prebuilt/{s}.wasm.gz", .{name}));
}

fn grammar(b: *std.Build, language: Language, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) *std.Build.Module {
    const mod = b.createModule(.{
        .root_source_file = b.path("src/grammar.zig"),
        .target = target,
        .optimize = optimize,
        .strip = true,
        .link_libc = true,
        .sanitize_c = .off,
    });
    const options = b.addOptions();
    options.addOption([]const u8, "symbol", language.symbol orelse language.name);
    mod.addOptions("options", options);
    mod.addAnonymousImport("query", .{ .root_source_file = query(b, language) });

    const flags: []const []const u8 = &.{ "-std=c11", "-DNDEBUG", "-D_DEFAULT_SOURCE", "-include", "src/no_stdio.h" };
    const runtime = b.dependency("tree_sitter", .{}).path("lib");
    mod.addIncludePath(runtime.path(b, "include"));
    mod.addIncludePath(runtime.path(b, "src"));
    mod.addCSourceFile(.{ .file = runtime.path(b, "src/lib.c"), .flags = flags });

    const src = b.dependency(language.dependency, .{}).path(b.fmt("{s}src", .{language.dir}));
    mod.addIncludePath(src);
    mod.addCSourceFile(.{ .file = src.path(b, "parser.c"), .flags = flags });
    if (language.scanner) mod.addCSourceFile(.{ .file = src.path(b, "scanner.c"), .flags = flags });
    return mod;
}

fn query(b: *std.Build, language: Language) std.Build.LazyPath {
    const cat = b.addSystemCommand(&.{"cat"});
    for (language.queries) |part| cat.addFileArg(b.dependency(part.dependency orelse language.dependency, .{}).path(part.file));
    return cat.captureStdOut(.{});
}

fn zig(b: *std.Build, optimize: std.lang.Optimize) *std.Build.Module {
    const target = b.resolveTargetQuery(.{ .cpu_arch = .wasm32, .os_tag = .freestanding });
    const lang = b.createModule(.{
        .root_source_file = b.dependency("ziex", .{}).path("src/lang.zig"),
        .target = target,
        .optimize = optimize,
    });
    return b.createModule(.{
        .root_source_file = b.path("src/zig.zig"),
        .target = target,
        .optimize = optimize,
        .strip = true,
        .imports = &.{.{ .name = "lang", .module = lang }},
    });
}
