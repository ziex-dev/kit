const std = @import("std");
const zx = @import("zx");

pub const Migration = struct { name: []const u8, sql: []const u8 };

pub const MigrateOptions = struct {
    table: []const u8 = "d1_migrations",
};

pub fn migrate(migrations: []const Migration, comptime options: MigrateOptions) !void {
    if (zx.platform.isWasm()) return;

    var arena_state: std.heap.ArenaAllocator = .init(zx.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    _ = try zx.db.run("CREATE TABLE IF NOT EXISTS " ++ options.table ++
        \\ (
        \\  id INTEGER PRIMARY KEY AUTOINCREMENT,
        \\  name TEXT UNIQUE,
        \\  applied_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
        \\)
    , .{});

    for (migrations) |migration| {
        const applied = try zx.db.row(arena, struct { id: i64 }, "SELECT id FROM " ++ options.table ++ " WHERE name = ?1", .{migration.name});
        if (applied != null) continue;
        try runScript(arena, migration.sql);
        _ = try zx.db.run("INSERT INTO " ++ options.table ++ " (name) VALUES (?1)", .{migration.name});
        std.log.info("migration applied: {s}", .{migration.name});
    }
}

fn runScript(arena: std.mem.Allocator, sql: []const u8) !void {
    var statements = std.mem.splitScalar(u8, try withoutComments(arena, sql), ';');
    while (statements.next()) |raw| {
        const statement = std.mem.trim(u8, raw, &std.ascii.whitespace);
        if (statement.len == 0) continue;
        _ = zx.db.run(statement, .{}) catch |err| {
            std.log.err("migration statement failed: {t}\n  sql: {s}", .{ err, statement });
            return err;
        };
    }
}

fn withoutComments(arena: std.mem.Allocator, sql: []const u8) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    var lines = std.mem.splitScalar(u8, sql, '\n');
    while (lines.next()) |line| {
        if (std.mem.startsWith(u8, std.mem.trimStart(u8, line, " \t"), "--")) continue;
        try out.appendSlice(arena, line);
        try out.append(arena, '\n');
    }
    return out.items;
}

test withoutComments {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("SELECT 1;\n\n", try withoutComments(arena.allocator(), "-- a; b\nSELECT 1;\n"));
}
