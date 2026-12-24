const std = @import("std");
const kit = @import("kit");
const ziex = @import("ziex");

pub fn build(b: *std.Build) !void {
    const exe = b.addExecutable(.{
        .name = "starter",
        .root_module = b.createModule(.{
            .root_source_file = b.path("app/main.zig"),
            .target = b.standardTargetOptions(.{}),
            .optimize = b.standardOptimizeOption(.{}),
        }),
    });

    const ui = kit.init(b, .{ .prefix = "ui-", .icons = .lucide });
    const app = try ziex.init(b, exe, .{
        .app = .{ .styles = &.{ui.styles()} },
    });
    ui.addImport(app);
}
