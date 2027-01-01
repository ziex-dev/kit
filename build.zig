const std = @import("std");

const Kit = @This();
const syntax = @import("syntax");
const package_util = syntax.package_util;

b: *std.Build,
package: *std.Build,
prefix: []const u8,
icons: Icons,
languages: []const Language,
lsp: bool,

pub const Icons = enum { basic, lucide };

pub const Options = struct {
    prefix: []const u8 = "",
    icons: Icons = .basic,
    // What code can be colored in: the values of `kit.Language`. Only these are built, and pages fetch only the ones they show.
    languages: []const Language = &.{},
    // `kit.lsp`, and the code editor's `Server` for language servers.
    lsp: bool = false,
};

pub const Language = struct {
    name: []const u8,
    aliases: []const []const u8 = &.{},
    // For a language of your own: what to build it from, or its file, as `pkg/syntax/README.md` says.
    grammar: ?Grammar = null,
    wasm: ?std.Build.LazyPath = null,

    pub const Grammar = syntax.Grammar;

    pub const common: []const Language = &.{ javascript, typescript, tsx, json, python, bash, html, css, go, rust, c, sql, yaml, zig };
    pub const all: []const Language = common ++ [_]Language{ cpp, csharp, diff, java, lua, make, php, ruby, toml };

    pub const bash: Language = .{ .name = "bash", .aliases = &.{ "sh", "shell", "shellscript", "zsh", "console" } };
    pub const c: Language = .{ .name = "c", .aliases = &.{"h"} };
    pub const cpp: Language = .{ .name = "cpp", .aliases = &.{ "c++", "cc", "cxx", "hpp" } };
    pub const csharp: Language = .{ .name = "csharp", .aliases = &.{ "cs", "c#" } };
    pub const css: Language = .{ .name = "css" };
    pub const diff: Language = .{ .name = "diff", .aliases = &.{"patch"} };
    pub const go: Language = .{ .name = "go", .aliases = &.{"golang"} };
    pub const html: Language = .{ .name = "html", .aliases = &.{ "htm", "xml", "svg" } };
    pub const java: Language = .{ .name = "java" };
    pub const javascript: Language = .{ .name = "javascript", .aliases = &.{ "js", "jsx", "javascriptreact", "mjs", "cjs" } };
    pub const json: Language = .{ .name = "json", .aliases = &.{ "jsonc", "jsonl", "importmap" } };
    pub const lua: Language = .{ .name = "lua" };
    pub const make: Language = .{ .name = "make", .aliases = &.{ "makefile", "mk" } };
    pub const php: Language = .{ .name = "php" };
    pub const python: Language = .{ .name = "python", .aliases = &.{"py"} };
    pub const ruby: Language = .{ .name = "ruby", .aliases = &.{"rb"} };
    pub const rust: Language = .{ .name = "rust", .aliases = &.{"rs"} };
    pub const sql: Language = .{ .name = "sql", .aliases = &.{ "postgres", "postgresql", "mysql", "sqlite" } };
    pub const toml: Language = .{ .name = "toml" };
    pub const tsx: Language = .{ .name = "tsx", .aliases = &.{"typescriptreact"} };
    pub const typescript: Language = .{ .name = "typescript", .aliases = &.{ "ts", "mts", "cts" } };
    pub const yaml: Language = .{ .name = "yaml", .aliases = &.{"yml"} };
    pub const zig: Language = .{ .name = "zig", .aliases = &.{"zon"} };
};

pub fn init(b: *std.Build, opts: Options) Kit {
    return .{
        .b = b,
        .package = package_util.builderOf(package_util.dependencyFromBuildZig(b, Kit, .{})),
        .prefix = opts.prefix,
        .icons = opts.icons,
        .languages = opts.languages,
        .lsp = opts.lsp,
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
    var names: std.ArrayList([]const u8) = .empty;
    for (kit.languages) |language| {
        if (language.wasm == null and language.grammar == null) names.append(kit.b.allocator, language.name) catch @panic("OOM");
    }
    if (kit.languages.len == 0) return;
    const builder = package_util.builderOf(kit.package.dependency("syntax", .{ .language = names.items }));
    for (kit.languages) |language| {
        // Not there while Zig still has its grammar to fetch.
        const source = language.wasm orelse if (language.grammar) |grammar|
            syntax.addGrammar(builder, language.name, grammar, .small) orelse continue
        else
            builder.package.named_lazy_paths.get(language.name) orelse continue;
        const file = kit.fileOf(language);
        const install = kit.b.addInstallFileWithDir(source, .{ .custom = "static" }, kit.b.fmt("assets/syntax/{s}", .{file}));
        kit.b.getInstallStep().dependOn(&install.step);
    }
}

pub fn addImport(kit: Kit, app: anytype) void {
    app.addImport("kit", kit.component(app));
}

// For an app that also gives it to a package of components. Use the same one for both.
pub fn component(kit: Kit, app: anytype) *std.Build.Module {
    const module = app.addComponent(.{ .root_source_file = kit.package.path("src/kit.zx") });
    module.addOptions("kit_options", kit.options());
    module.addAnonymousImport("icons", .{ .root_source_file = kit.iconSource() });
    if (kit.lspModule()) |lsp| module.addImport("lsp", lsp);
    return module;
}

fn lspModule(kit: Kit) ?*std.Build.Module {
    if (!kit.lsp) return null;
    const lsp_kit = kit.package.lazyDependency("lsp_kit", .{}) orelse return null;
    // For whoever imports it, as a page's module is for the server and the browser both.
    for ([_][]const u8{ "lsp", "lsp-types", "lsp-parser" }) |name| {
        const module = lsp_kit.module(name);
        module.resolved_target = null;
        module.optimize = null;
    }
    return lsp_kit.module("lsp");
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
    opts.addOption(bool, "lsp", kit.lsp);
    const languages = kit.b.allocator.alloc([]const u8, kit.languages.len) catch @panic("OOM");
    for (kit.languages, languages) |language, *line| {
        const aliases = std.mem.join(kit.b.allocator, " ", language.aliases) catch @panic("OOM");
        line.* = kit.b.fmt("{s} {s} {s}", .{ kit.fileOf(language), language.name, aliases });
    }
    opts.addOption([]const []const u8, "languages", languages);
    return opts;
}

pub fn build(b: *std.Build) !void {
    if (!b.package.isRoot()) return;
    // In a package that isn't the root, `lazyImport` gives the package itself.
    const ziex = (if (@import("root").root == Kit) b.lazyImport(Kit, "ziex") else null) orelse return;
    const kit: Kit = .{ .b = b, .package = b, .prefix = "", .icons = .lucide, .languages = Language.all, .lsp = true };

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
            // For the tests of the studio.
            .features = .{ .sqlite = .{ .server = .enabled } },
            .client = .{ .bindings = .{ .install_subdir = "bindings" } },
        },
    });
    const module = kit.component(app);
    app.addImport("kit", module);
    app.addImport("lang", package_util.dependencyFromBuildZig(b, ziex, .{}).module("lang"));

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

    // Zig runs only the tests of a binary's root module, so there's one for each, run by `tools/test.zig` as one list.
    const run = b.addRunArtifact(b.addExecutable(.{
        .name = "test-all",
        .root_module = b.createModule(.{ .root_source_file = b.path("tools/test.zig"), .target = b.graph.host }),
    }));
    run.setName("run the unit tests");
    test_step.dependOn(&run.step);
    for ([_][]const u8{ "src/kit.zx", "site/test.zx" }, [_][]const u8{ "kit", "site" }) |path, name| {
        // Copied, as the site already has the kit's translated files in another module.
        const translated = ziex.addTranslateZx(b, .{ .root_source_file = b.path(path) }).getOutput();
        const files = b.addWriteFiles();
        _ = files.addCopyDirectory(translated.dirname(), name, .{});
        // In a folder, as the runner leaves the first part out of a test's name.
        const root = b.createModule(.{
            .root_source_file = files.add("test.zig", b.fmt("test {{\n    _ = @import(\"{s}/{s}.zig\");\n}}\n", .{ name, std.fs.path.stem(path) })),
            .target = exe.root_module.resolved_target,
            .optimize = exe.root_module.optimize,
        });
        for (module.import_table.keys(), module.import_table.values()) |import_name, import| root.addImport(import_name, import);
        root.addImport("kit", module);
        root.addAnonymousImport("syntax_kind", .{ .root_source_file = b.path("pkg/syntax/src/Kind.zig") });
        const unit = b.addTest(.{
            .name = name,
            .root_module = root,
            .test_runner = .{ .path = package_util.dependencyFromBuildZig(b, ziex, .{}).path("test/runner.zig"), .mode = .simple },
        });
        // The site's tests import files that its build generates.
        unit.step.dependOn(&exe.step);
        run.addArtifactArg(unit);
    }
}

// The kit compiles from a translated copy, so ZLS needs a module for each source `.zig` file.
fn addEditorGraph(b: *std.Build, module: *std.Build.Module) !void {
    const io = b.graph.io;
    const root = b.createModule(.{
        .root_source_file = b.addWriteFiles().add("sources.zig", ""),
        .target = b.graph.host,
    });

    var dir = try b.root().openDir(io, "src", .{ .iterate = true });
    defer dir.close(io);
    b.dependOnDirectoryContents(b.path("src"));
    var walker = try dir.walk(b.allocator);
    defer walker.deinit(io);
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
