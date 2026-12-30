/// A file by its path. A path that ends with "/" is a folder, for one with nothing in it.
const File = @This();

const std = @import("std");
const Allocator = std.mem.Allocator;

path: []const u8,
change: Change = .none,
href: []const u8 = "",
size: ?u64 = null,
// When it last changed, in seconds since 1970. 0 if unknown.
at: i64 = 0,
// Shown next to its name in a tree.
note: []const u8 = "",
// Lines, shown next to `change`.
added: usize = 0,
removed: usize = 0,
// The address of a small picture, for the grid.
thumb: []const u8 = "",

pub const Change = enum { none, added, changed, removed, renamed };

pub const Kind = enum { folder, image, text, other };

// A file, or a folder with the `files` in it.
pub const Node = struct {
    name: []const u8,
    path: []const u8,
    // The folder a found file is in.
    where: []const u8 = "",
    file: ?File = null,
    files: []const File = &.{},

    pub fn size(node: Node) ?u64 {
        if (node.file) |file| return file.size;
        var total: ?u64 = null;
        for (node.files) |file| if (file.size) |bytes| {
            total = (total orelse 0) +| bytes;
        };
        return total;
    }

    pub fn at(node: Node) i64 {
        if (node.file) |file| return file.at;
        var newest: i64 = 0;
        for (node.files) |file| newest = @max(newest, file.at);
        return newest;
    }

    pub fn note(node: Node) []const u8 {
        if (node.file) |file| return file.note;
        // In order of path, so its own entry comes first.
        const first = node.files[0];
        return if (first.path.len == node.path.len + 1) first.note else "";
    }

    pub fn kind(node: Node) Kind {
        if (node.file == null) return .folder;
        const extension = std.fs.path.extension(node.name);
        for (images) |known| if (std.ascii.eqlIgnoreCase(extension, known)) return .image;
        for (binaries) |known| if (std.ascii.eqlIgnoreCase(extension, known)) return .other;
        return .text;
    }

    const images: []const []const u8 = &.{ ".avif", ".gif", ".ico", ".jpeg", ".jpg", ".png", ".svg", ".webp" };
    const binaries: []const []const u8 = &.{ ".7z", ".bin", ".gz", ".mov", ".mp3", ".mp4", ".pdf", ".tar", ".wasm", ".zip", ".zst" };
};

// What `below` and `find` read: without leading slashes, and in order of path.
pub fn sorted(arena: Allocator, files: []const File) ![]const File {
    if (isSorted(files)) return files;
    const out = try arena.dupe(File, files);
    for (out) |*file| file.path = std.mem.trimStart(u8, file.path, "/");
    std.mem.sort(File, out, {}, struct {
        fn lessThan(_: void, a: File, b: File) bool {
            return std.mem.order(u8, a.path, b.path) == .lt;
        }
    }.lessThan);
    return out;
}

fn isSorted(files: []const File) bool {
    var last: []const u8 = "";
    for (files) |file| {
        if (std.mem.startsWith(u8, file.path, "/") or std.mem.order(u8, last, file.path) == .gt) return false;
        last = file.path;
    }
    return true;
}

// The files and folders right in `folder`, "" for the top. Folders come first.
pub fn below(arena: Allocator, files: []const File, folder: []const u8) ![]const Node {
    const skip = if (folder.len == 0) 0 else folder.len + 1;
    var folders: std.ArrayList(Node) = .empty;
    var leaves: std.ArrayList(Node) = .empty;
    var i: usize = 0;
    while (i < files.len) {
        const file = files[i];
        i += 1;
        if (!isIn(file.path, folder)) continue;
        const rest = file.path[skip..];
        const slash = std.mem.findScalar(u8, rest, '/') orelse {
            if (rest.len > 0) try leaves.append(arena, .{ .name = rest, .path = file.path, .file = file });
            continue;
        };
        const path = file.path[0 .. skip + slash];
        const start = i - 1;
        while (i < files.len and isIn(files[i].path, path)) i += 1;
        try folders.append(arena, .{ .name = rest[0..slash], .path = path, .files = files[start..i] });
    }
    std.mem.sort(Node, folders.items, {}, isBefore);
    std.mem.sort(Node, leaves.items, {}, isBefore);
    try folders.appendSlice(arena, leaves.items);
    return folders.items;
}

pub fn isBefore(_: void, a: Node, b: Node) bool {
    return std.ascii.orderIgnoreCase(a.name, b.name) == .lt;
}

// Whether `path` is somewhere in `folder`, and not the folder itself.
pub fn isIn(path: []const u8, folder: []const u8) bool {
    if (folder.len == 0) return true;
    return path.len > folder.len and path[folder.len] == '/' and std.mem.startsWith(u8, path, folder);
}

pub fn find(files: []const File, path: []const u8) ?File {
    if (path.len == 0) return null;
    for (files) |file| if (std.mem.eql(u8, std.mem.trimStart(u8, file.path, "/"), path)) return file;
    return null;
}

test below {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const files = try sorted(arena.allocator(), &.{
        .{ .path = "build.zig", .size = 5 },
        .{ .path = "src/ui/input.zx", .size = 10, .at = 7 },
        .{ .path = "src-old/x.zig" },
        .{ .path = "src/main.zig", .size = 20, .at = 3 },
        .{ .path = "/app/page.zx" },
        .{ .path = "empty/", .note = "Nothing yet" },
        .{ .path = "src" },
    });
    const top = try below(arena.allocator(), files, "");
    try expectNames(&.{ "app", "empty", "src", "src-old", "build.zig", "src" }, top);
    try std.testing.expectEqual(30, top[2].size());
    try std.testing.expectEqual(7, top[2].at());
    try std.testing.expectEqual(null, top[0].size());
    try std.testing.expectEqualStrings("Nothing yet", top[1].note());
    try std.testing.expectEqualStrings("", top[2].note());
    try expectNames(&.{ "ui", "main.zig" }, try below(arena.allocator(), files, "src"));
    try expectNames(&.{}, try below(arena.allocator(), files, "empty"));
    try expectNames(&.{}, try below(arena.allocator(), files, "nowhere"));
}

fn expectNames(names: []const []const u8, nodes: []const Node) !void {
    try std.testing.expectEqual(names.len, nodes.len);
    for (names, nodes) |name, node| try std.testing.expectEqualStrings(name, node.name);
}
