const std = @import("std");
const kit = @import("kit");

pub fn confirmation(arena: std.mem.Allocator, link: []const u8) !struct { html: []const u8, text: []const u8 } {
    const notice: kit.email.Notice = .{
        .brand = .{ .name = "Acme", .url = "https://acme.example" },
        .title = "Confirm your email",
        .lines = &.{"Open the link to finish signing up."},
        .action = .{ .label = "Confirm", .url = link },
    };
    return .{ .html = try notice.html(arena), .text = try notice.text(arena) };
}

pub fn migrate() !void {
    try kit.db.migrate(&.{
        .{ .name = "0001_auth.sql", .sql = kit.auth.store.schema },
        .{ .name = "0002_projects.sql", .sql = "CREATE TABLE projects (id INTEGER PRIMARY KEY, name TEXT NOT NULL)" },
    }, .{});
}
