const std = @import("std");

const Kit = @This();

b: *std.Build,
package: *std.Build,
prefix: []const u8,
icons: Icons,

pub const Icons = enum { basic, lucide };

pub const Options = struct {
    prefix: []const u8 = "",
    icons: Icons = .basic,
};

pub fn init(b: *std.Build, opts: Options) Kit {
    return .{
        .b = b,
        .package = b.dependencyFromBuildZig(Kit, .{}).builder,
        .prefix = opts.prefix,
        .icons = opts.icons,
    };
}

pub fn styles(kit: Kit) std.Build.Module.Import {
    const module = kit.b.createModule(.{ .root_source_file = kit.package.path("src/style.zig") });
    module.addOptions("kit_options", kit.options());
    return .{ .name = "kit", .module = module };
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
    return opts;
}

pub fn build(b: *std.Build) !void {
    if (!b.isRoot()) return;
    const ziex = b.lazyImport(Kit, "ziex") orelse return;
    const kit: Kit = .{ .b = b, .package = b, .prefix = "", .icons = .lucide };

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
