const std = @import("std");

pub const File = struct { name: []const u8, source: []const u8 };

pub fn file(comptime path: []const u8, comptime source: []const u8) File {
    return .{ .name = std.fs.path.basename(path), .source = comptime body(source) };
}

pub fn decls(comptime path: []const u8, comptime source: []const u8, comptime names: []const []const u8) File {
    return .{ .name = std.fs.path.basename(path), .source = comptime source: {
        var out: []const u8 = "";
        for (names) |name| out = out ++ (if (out.len > 0) "\n\n" else "") ++ (find(source, name) orelse @compileError(path ++ " has no " ++ name));
        break :source out;
    } };
}

fn body(comptime source: []const u8) []const u8 {
    @setEvalBranchQuota(1_000_000);
    const start = std.mem.find(u8, source, "\npub const meta = ") orelse return std.mem.trimEnd(u8, source, "\n");
    const end = std.mem.findPos(u8, source, start, "\n};\n").? + "\n};\n".len;
    return std.mem.trimEnd(u8, source[0..start] ++ source[end..], "\n");
}

pub fn importsFile(comptime source: []const u8) bool {
    @setEvalBranchQuota(1_000_000);
    var rest = source;
    while (std.mem.cut(u8, rest, "@import(\"")) |parts| {
        rest = parts[1];
        const name = rest[0..std.mem.findScalar(u8, rest, '"').?];
        if (std.mem.findScalar(u8, name, '.') != null) return true;
    }
    return false;
}

// A declaration ends at the first line that closes it without indentation.
fn find(comptime source: []const u8, comptime name: []const u8) ?[]const u8 {
    @setEvalBranchQuota(1_000_000);
    var start: usize = 0;
    var lines = std.mem.splitScalar(u8, source, '\n');
    var open = false;
    while (lines.next()) |line| {
        const end = @min(source.len, lines.index orelse source.len);
        if (!open) {
            open = declares(line, name);
            start = end - line.len - @intFromBool(lines.index != null);
        }
        if (open and line.len > 0 and line[0] != ' ' and (line[line.len - 1] == ';' or line[line.len - 1] == '}')) {
            return std.mem.trimEnd(u8, source[start..end], "\n");
        }
    }
    return null;
}

fn declares(line: []const u8, name: []const u8) bool {
    const rest = std.mem.cutPrefix(u8, line, "pub ") orelse line;
    const start = if (std.mem.startsWith(u8, rest, "const ")) "const ".len else if (std.mem.startsWith(u8, rest, "fn ")) "fn ".len else return false;
    const named = rest[start..];
    if (!std.mem.startsWith(u8, named, name)) return false;
    return named.len == name.len or (!std.ascii.isAlphanumeric(named[name.len]) and named[name.len] != '_');
}

test decls {
    const source =
        \\pub fn one() void {
        \\    return;
        \\}
        \\
        \\const two = 2;
        \\const twofold: []const u8 = &.{
        \\    1,
        \\};
        \\
        \\const std = @import("std");
    ;
    try std.testing.expectEqualStrings("pub fn one() void {\n    return;\n}\n\nconst two = 2;", decls("a.zig", source, &.{ "one", "two" }).source);
    try std.testing.expectEqualStrings("const twofold: []const u8 = &.{\n    1,\n};", decls("a.zig", source, &.{"twofold"}).source);
}

test file {
    const source =
        \\const one = 1;
        \\
        \\pub const meta = .{
        \\    .summary = "Not shown.",
        \\};
        \\
        \\const std = @import("std");
        \\
    ;
    try std.testing.expectEqualStrings("const one = 1;\n\nconst std = @import(\"std\");", file("a.zig", source).source);
    try std.testing.expect(!comptime importsFile(source));
    try std.testing.expect(comptime importsFile("const a = @import(\"std\");\nconst b = @import(\"b.zx\");"));
}
