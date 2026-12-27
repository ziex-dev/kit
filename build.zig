const std = @import("std");

const Kit = @This();

b: *std.Build,
package: *std.Build,
prefix: []const u8,
icons: Icons,
languages: []const Language,

pub const Icons = enum { basic, lucide };

pub const Options = struct {
    prefix: []const u8 = "",
    icons: Icons = .basic,
    // What `kit.Syntax` can color. Pages fetch only the ones they show.
    languages: []const Language = Language.default,
};

pub const Language = struct {
    name: []const u8,
    aliases: []const []const u8 = &.{},
    // Your own, built as `syntax/README.md` says.
    wasm: ?std.Build.LazyPath = null,

    pub const default: []const Language = &.{ javascript, typescript, tsx, json, python, bash, html, css, go, rust, c, sql, yaml, zig };
    pub const all: []const Language = default ++ [_]Language{ cpp, csharp, diff, java, lua, make, php, ruby, toml };

    pub const bash: Language = .{ .name = "bash", .aliases = &.{ "sh", "shell", "zsh", "console" } };
    pub const c: Language = .{ .name = "c", .aliases = &.{"h"} };
    pub const cpp: Language = .{ .name = "cpp", .aliases = &.{ "c++", "cc", "cxx", "hpp" } };
    pub const csharp: Language = .{ .name = "csharp", .aliases = &.{ "cs", "c#" } };
    pub const css: Language = .{ .name = "css" };
    pub const diff: Language = .{ .name = "diff", .aliases = &.{"patch"} };
    pub const go: Language = .{ .name = "go", .aliases = &.{"golang"} };
    pub const html: Language = .{ .name = "html", .aliases = &.{ "htm", "xml", "svg" } };
    pub const java: Language = .{ .name = "java" };
    pub const javascript: Language = .{ .name = "javascript", .aliases = &.{ "js", "jsx", "mjs", "cjs" } };
    pub const json: Language = .{ .name = "json", .aliases = &.{ "jsonc", "jsonl" } };
    pub const lua: Language = .{ .name = "lua" };
    pub const make: Language = .{ .name = "make", .aliases = &.{ "makefile", "mk" } };
    pub const php: Language = .{ .name = "php" };
    pub const python: Language = .{ .name = "python", .aliases = &.{"py"} };
    pub const ruby: Language = .{ .name = "ruby", .aliases = &.{"rb"} };
    pub const rust: Language = .{ .name = "rust", .aliases = &.{"rs"} };
    pub const sql: Language = .{ .name = "sql", .aliases = &.{ "postgres", "postgresql", "mysql", "sqlite" } };
    pub const toml: Language = .{ .name = "toml" };
    pub const tsx: Language = .{ .name = "tsx" };
    pub const typescript: Language = .{ .name = "typescript", .aliases = &.{ "ts", "mts", "cts" } };
    pub const yaml: Language = .{ .name = "yaml", .aliases = &.{"yml"} };
    pub const zig: Language = .{ .name = "zig", .aliases = &.{ "zx", "zon" } };
};

pub fn init(b: *std.Build, opts: Options) Kit {
    return .{
        .b = b,
        .package = b.dependencyFromBuildZig(Kit, .{}).builder,
        .prefix = opts.prefix,
        .icons = opts.icons,
        .languages = opts.languages,
    };
}

pub fn styles(kit: Kit) std.Build.Module.Import {
    const module = kit.b.createModule(.{ .root_source_file = kit.package.path("src/style.zig") });
    module.addOptions("kit_options", kit.options());
    kit.installLanguages();
    return .{ .name = "kit", .module = module };
}

// With the styles, which come before `ziex.init` looks for files to embed.
fn installLanguages(kit: Kit) void {
    for (kit.languages) |language| {
        const file = kit.fileOf(language);
        const source = language.wasm orelse kit.package.path(kit.b.fmt("syntax/prebuilt/{s}", .{file}));
        const install = kit.b.addInstallFileWithDir(source, .{ .custom = "static" }, kit.b.fmt("assets/syntax/{s}", .{file}));
        kit.b.getInstallStep().dependOn(&install.step);
    }
}

pub fn addImport(kit: Kit, app: anytype) void {
    app.addImport("kit", kit.component(app));
}

fn component(kit: Kit, app: anytype) *std.Build.Module {
    const module = app.addComponent(.{ .root_source_file = kit.package.path("src/kit.zx") });
    module.addOptions("kit_options", kit.options());
    module.addAnonymousImport("icons", .{ .root_source_file = kit.iconSource() });
    return module;
}

fn fileOf(kit: Kit, language: Language) []const u8 {
    return kit.b.fmt("{s}{s}", .{ language.name, if (language.wasm == null) ".wasm.gz" else ".wasm" });
}

fn iconSource(kit: Kit) std.Build.LazyPath {
    const basic = kit.package.path("src/icons.zig");
    if (kit.icons == .basic) return basic;
    const lucide = kit.package.lazyDependency("lucide", .{}) orelse return basic;
    const run = kit.b.addRunArtifact(kit.b.addExecutable(.{
        .name = "kit-lucide",
        .root_module = kit.b.createModule(.{
            .root_source_file = kit.package.path("tools/lucide.zig"),
            .target = kit.b.graph.host,
        }),
    }));
    run.addDirectoryArg(lucide.path("icons"));
    return run.addOutputFileArg("lucide.zig");
}

fn options(kit: Kit) *std.Build.Step.Options {
    const opts = kit.b.addOptions();
    opts.addOption([]const u8, "prefix", kit.prefix);
    opts.addOption(Icons, "icons", kit.icons);
    const languages = kit.b.allocator.alloc([]const u8, kit.languages.len) catch @panic("OOM");
    for (kit.languages, languages) |language, *line| {
        const aliases = std.mem.join(kit.b.allocator, " ", language.aliases) catch @panic("OOM");
        line.* = kit.b.fmt("{s} {s} {s}", .{ kit.fileOf(language), language.name, aliases });
    }
    opts.addOption([]const []const u8, "languages", languages);
    return opts;
}

pub fn build(b: *std.Build) !void {
    if (!b.isRoot()) return;
    const ziex = b.lazyImport(Kit, "ziex") orelse return;
    const kit: Kit = .{ .b = b, .package = b, .prefix = "", .icons = .lucide, .languages = Language.all };

    const exe = b.addExecutable(.{
        .name = "kit_site",
        .root_module = b.createModule(.{
            .root_source_file = b.path("site/main.zig"),
            .target = b.standardTargetOptions(.{}),
            .optimize = b.standardOptimizeOption(.{}),
        }),
    });
    const app = try ziex.init(b, exe, .{
        .app = .{
            .path = b.path("site"),
            .styles = &.{kit.styles()},
            .client = .{ .bindings = .{ .install_subdir = "bindings" } },
        },
    });
    const module = kit.component(app);
    app.addImport("kit", module);
    app.addImport("lang", b.dependencyFromBuildZig(ziex, .{}).module("lang"));

    const examples = b.addWriteFiles();
    _ = examples.addCopyDirectory(b.path("site/examples"), ".", .{});
    _ = examples.addCopyFile(b.path("site/pages/demo/layout.zx"), "demo.zx");
    app.addImport("examples", b.createModule(.{
        .root_source_file = examples.add("examples.zig",
            \\pub fn source(comptime name: []const u8) []const u8 {
            \\    return @embedFile(name);
            \\}
            \\
        ),
    }));

    try addEditorGraph(b, module);

    const starter = b.addSystemCommand(&.{ b.graph.zig_exe, "build", "--prefix" });
    _ = starter.addOutputDirectoryArg("starter");
    starter.setCwd(b.path("site/examples/starter"));
    starter.setName("build the starter example");
    starter.has_side_effects = true;

    const test_step = b.step("test", "Run the unit tests and build the starter example");
    test_step.dependOn(&starter.step);

    // One root for every test, so they run and print as one list.
    const tests = ziex.addTranslateZx(b, .{
        .root_source_file = b.path("test.zx"),
        .target = exe.root_module.resolved_target,
        .optimize = exe.root_module.optimize,
    }).createModule();
    for (module.import_table.keys(), module.import_table.values()) |name, import| tests.addImport(name, import);
    tests.addImport("kit", module);
    const unit = b.addTest(.{
        .root_module = tests,
        .test_runner = .{ .path = b.dependencyFromBuildZig(ziex, .{}).path("test/runner.zig"), .mode = .simple },
    });
    // The tests import files that the site's build generates.
    unit.step.dependOn(&exe.step);
    test_step.dependOn(&b.addRunArtifact(unit).step);
}

// The kit compiles from a translated copy, so ZLS needs a module for each source `.zig` file.
fn addEditorGraph(b: *std.Build, module: *std.Build.Module) !void {
    const io = b.graph.io;
    const root = b.createModule(.{
        .root_source_file = b.addWriteFiles().add("sources.zig", ""),
        .target = b.graph.host,
    });

    var dir = try b.root.openDir(io, "src", .{ .iterate = true });
    defer dir.close(io);
    b.dependOnDirectoryContents(b.path("src"));
    var walker = try dir.walk(b.allocator);
    defer walker.deinit();
    while (try walker.next(io)) |entry| {
        const path = b.pathJoin(&.{ "src", entry.path });
        if (entry.kind == .directory) b.dependOnDirectoryContents(b.path(path));
        if (!std.mem.endsWith(u8, path, ".zig")) continue;
        const source = b.createModule(.{ .root_source_file = b.path(path) });
        for (module.import_table.keys(), module.import_table.values()) |name, import| source.addImport(name, import);
        root.addImport(path, source);
    }

    const object = b.addObject(.{ .name = "kit-lsp", .root_module = root });
    object.step.dependOn(&b.addFail("kit-lsp only describes modules to ZLS").step);
    b.step("kit-lsp", "Module graph for ZLS (not meant to be run)").dependOn(&object.step);
}
