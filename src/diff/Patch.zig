/// A .patch or .diff file: what `git diff`, `git show`, `git log -p`, `git format-patch` and
/// `diff -u` print. What can't be read is left out, and marked where it was.
const Patch = @This();

const std = @import("std");
const Allocator = std.mem.Allocator;
const File = @import("File.zig");

// One without a subject for a patch that is only a diff.
commits: []const Commit,

pub const Commit = struct {
    hash: []const u8 = "",
    subject: []const u8 = "",
    author: []const u8 = "",
    date: []const u8 = "",
    // After the subject.
    message: []const u8 = "",
    files: []const File = &.{},

    pub fn isNamed(commit: Commit) bool {
        return commit.hash.len > 0 or commit.subject.len > 0;
    }
};

// Its lines point into `text`.
pub fn parse(arena: Allocator, text: []const u8) Allocator.Error!Patch {
    var commits: std.ArrayList(Commit) = .empty;
    var commit: Commit = .{};
    var files: std.ArrayList(File) = .empty;
    var lines: Lines = .{ .text = text };
    while (lines.peek()) |line| {
        const is_mail = isMail(line);
        if (is_mail or isLog(line)) {
            commit.files = files.items;
            if (commit.isNamed() or files.items.len > 0) try commits.append(arena, commit);
            files = .empty;
            commit = if (is_mail) try readMail(arena, &lines) else try readLog(arena, &lines);
            continue;
        }
        // A saved mail without the line git starts one with.
        if (!commit.isNamed() and files.items.len == 0 and (cut(line, "From: ") orelse cut(line, "Subject: ")) != null) {
            commit = try readMail(arena, &lines);
            continue;
        }
        _ = lines.next();
        if (cut(line, "diff --git ")) |names| {
            try files.append(arena, try readGit(arena, &lines, names));
        } else if (cut(line, "diff --cc ") orelse cut(line, "diff --combined ")) |name| {
            try files.append(arena, .{ .name = try unquote(arena, name), .body = .merge });
        } else if (cut(line, "Binary files ")) |names| {
            if (try readBinary(arena, names)) |file| try files.append(arena, file);
        } else if (cut(line, "--- ")) |old| {
            const new = cut(lines.peek() orelse break, "+++ ") orelse continue;
            _ = lines.next();
            // Before the versions of a merge, and not in a message.
            if (!isHunk(lines.peek() orelse "")) continue;
            var file: File = .{ .name = "" };
            try setNames(arena, &file, old, new, null);
            try readHunks(arena, &lines, &file);
            try files.append(arena, file);
        }
    }
    commit.files = files.items;
    if (commit.isNamed() or files.items.len > 0) try commits.append(arena, commit);
    return .{ .commits = commits.items };
}

// The files of all commits.
pub fn filesOf(patch: Patch, arena: Allocator) Allocator.Error![]const File {
    var out: std.ArrayList(File) = .empty;
    for (patch.commits) |commit| try out.appendSlice(arena, commit.files);
    return out.items;
}

// `From <hash> Mon Sep 17 00:00:00 2001`
fn isMail(line: []const u8) bool {
    return hashOf(cut(line, "From ") orelse return false) != null;
}

// `commit <hash> (main)`
fn isLog(line: []const u8) bool {
    return hashOf(cut(line, "commit ") orelse return false) != null;
}

fn hashOf(text: []const u8) ?[]const u8 {
    const hash = text[0 .. std.mem.findScalar(u8, text, ' ') orelse text.len];
    if (hash.len < 7 or hash.len > 64) return null;
    for (hash) |c| if (!std.ascii.isHex(c)) return null;
    return hash;
}

fn readMail(arena: Allocator, lines: *Lines) Allocator.Error!Commit {
    var commit: Commit = .{};
    if (cut(lines.peek() orelse "", "From ")) |rest| {
        commit.hash = hashOf(rest) orelse "";
        _ = lines.next();
    }
    while (lines.next()) |line| {
        if (line.len == 0) break;
        const name, const start = std.mem.cut(u8, line, ":") orelse continue;
        var value: std.ArrayList(u8) = .empty;
        try value.appendSlice(arena, std.mem.trim(u8, start, " "));
        // A long header goes on in lines that start with a space.
        while (lines.peek()) |more| : (_ = lines.next()) {
            if (more.len == 0 or (more[0] != ' ' and more[0] != '\t')) break;
            try value.append(arena, ' ');
            try value.appendSlice(arena, std.mem.trim(u8, more, " \t"));
        }
        const text = try decodeHeader(arena, value.items);
        if (std.ascii.eqlIgnoreCase(name, "From")) commit.author = text;
        if (std.ascii.eqlIgnoreCase(name, "Date")) commit.date = text;
        if (std.ascii.eqlIgnoreCase(name, "Subject")) commit.subject = subjectOf(text);
    }
    const start = @min(lines.start, lines.text.len);
    var end = start;
    while (lines.peek()) |line| {
        if (std.mem.eql(u8, line, "---") or cut(line, "diff --") != null or isMail(line)) break;
        if (cut(line, "--- ") != null and cut(lines.after() orelse "", "+++ ") != null) break;
        _ = lines.next();
        end = @min(lines.start, lines.text.len);
    }
    commit.message = std.mem.trim(u8, lines.text[start..end], " \r\n");
    return commit;
}

// Without `[PATCH 1/2]`, which is about the mail.
fn subjectOf(text: []const u8) []const u8 {
    if (cut(text, "[") == null) return text;
    const tag, const rest = std.mem.cut(u8, text, "]") orelse return text;
    return if (std.mem.find(u8, tag, "PATCH") != null) std.mem.trimStart(u8, rest, " ") else text;
}

fn readLog(arena: Allocator, lines: *Lines) Allocator.Error!Commit {
    var commit: Commit = .{ .hash = hashOf(cut(lines.next().?, "commit ").?).? };
    while (lines.peek()) |line| : (_ = lines.next()) {
        if (cut(line, "Author:")) |author| commit.author = std.mem.trim(u8, author, " ");
        if (cut(line, "Date:") orelse cut(line, "AuthorDate:")) |date| commit.date = std.mem.trim(u8, date, " ");
        if (line.len == 0 or cut(line, "diff --") != null) break;
    }
    var message: std.ArrayList(u8) = .empty;
    while (lines.peek()) |line| : (_ = lines.next()) {
        const text = if (line.len == 0) "" else cut(line, "    ") orelse break;
        if (commit.subject.len == 0) {
            commit.subject = text;
            continue;
        }
        try message.appendSlice(arena, text);
        try message.append(arena, '\n');
    }
    commit.message = std.mem.trim(u8, message.items, "\n");
    return commit;
}

// Mail headers hold only ASCII, so other names come as `=?UTF-8?q?J=C3=B6rg?=`.
fn decodeHeader(arena: Allocator, text: []const u8) Allocator.Error![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    var rest = text;
    var after_word = false;
    while (std.mem.cut(u8, rest, "=?")) |parts| {
        const before, const tail = parts;
        const word = readWord(tail) orelse {
            try out.appendSlice(arena, rest[0 .. before.len + 2]);
            rest = tail;
            after_word = false;
            continue;
        };
        // Spaces between two of them only fold the line.
        if (!after_word or std.mem.trim(u8, before, " ").len > 0) try out.appendSlice(arena, before);
        if (word.is_base64) {
            const decoder = std.base64.standard.Decoder;
            const size = decoder.calcSizeForSlice(word.text) catch 0;
            const bytes = try out.addManyAsSlice(arena, size);
            if (size > 0) decoder.decode(bytes, word.text) catch @memset(bytes, '?');
        } else {
            var i: usize = 0;
            while (i < word.text.len) : (i += 1) switch (word.text[i]) {
                '_' => try out.append(arena, ' '),
                '=' => {
                    const hex = word.text[@min(i + 1, word.text.len)..@min(i + 3, word.text.len)];
                    try out.append(arena, std.fmt.parseInt(u8, hex, 16) catch '=');
                    i += hex.len;
                },
                else => |c| try out.append(arena, c),
            };
        }
        rest = tail[word.len..];
        after_word = true;
    }
    try out.appendSlice(arena, rest);
    return out.items;
}

const Word = struct { text: []const u8, is_base64: bool, len: usize };

fn readWord(tail: []const u8) ?Word {
    const charset, const coded = std.mem.cut(u8, tail, "?") orelse return null;
    if (!std.ascii.eqlIgnoreCase(charset, "utf-8") and !std.ascii.eqlIgnoreCase(charset, "us-ascii")) return null;
    const kind, const rest = std.mem.cut(u8, coded, "?") orelse return null;
    if (kind.len != 1) return null;
    const text, _ = std.mem.cut(u8, rest, "?=") orelse return null;
    const is_base64 = switch (kind[0]) {
        'b', 'B' => true,
        'q', 'Q' => false,
        else => return null,
    };
    return .{ .text = text, .is_base64 = is_base64, .len = charset.len + kind.len + text.len + 4 };
}

fn readGit(arena: Allocator, lines: *Lines, names: []const u8) Allocator.Error!File {
    var file: File = .{ .name = "" };
    const has_sides = headerHasSides(names);
    while (lines.peek()) |line| {
        if (cut(line, "old mode ")) |mode| {
            file.old_mode = mode;
        } else if (cut(line, "new mode ")) |mode| {
            file.new_mode = mode;
        } else if (cut(line, "new file mode ")) |mode| {
            file.status = .added;
            file.new_mode = mode;
        } else if (cut(line, "deleted file mode ")) |mode| {
            file.status = .deleted;
            file.old_mode = mode;
        } else if (cut(line, "rename from ")) |from| {
            file.status = .renamed;
            file.old_name = try unquote(arena, from);
        } else if (cut(line, "copy from ")) |from| {
            file.status = .copied;
            file.old_name = try unquote(arena, from);
        } else if (cut(line, "rename to ") orelse cut(line, "copy to ")) |to| {
            file.name = try unquote(arena, to);
        } else if (cut(line, "Binary files ") != null) {
            file.body = .binary;
        } else if (std.mem.eql(u8, line, "GIT binary patch")) {
            file.body = .binary;
            _ = lines.next();
            // Its data has no spaces.
            while (lines.peek()) |data| : (_ = lines.next()) {
                if (std.mem.findScalar(u8, data, ' ') != null and cut(data, "literal ") == null and cut(data, "delta ") == null) break;
            }
            break;
        } else if (cut(line, "--- ")) |old| {
            _ = lines.next();
            const new = cut(lines.peek() orelse "", "+++ ") orelse {
                file.is_damaged = true;
                break;
            };
            _ = lines.next();
            if (file.name.len == 0) try setNames(arena, &file, old, new, has_sides);
            try readHunks(arena, lines, &file);
            break;
        } else if (cut(line, "index ") == null and cut(line, "similarity index ") == null and cut(line, "dissimilarity index ") == null) break;
        _ = lines.next();
    }
    if (file.name.len == 0) {
        const name = try unquote(arena, names[0 .. names.len / 2]);
        file.name = if (has_sides and hasSide(name)) name[2..] else name;
    }
    if (file.status == .modified and file.body == .text and file.isEmpty() and file.new_mode.len == 0) file.is_damaged = true;
    return file;
}

// `diff -r` says this and nothing else.
fn readBinary(arena: Allocator, names: []const u8) Allocator.Error!?File {
    const both = std.mem.cutSuffix(u8, names, " differ") orelse return null;
    const old, const new = std.mem.cut(u8, both, " and ") orelse return null;
    var file: File = .{ .name = "", .body = .binary };
    try setNames(arena, &file, old, new, null);
    return file;
}

// `has_sides` is whether names start with `a/` and `b/`, when that is known.
fn setNames(arena: Allocator, file: *File, old_field: []const u8, new_field: []const u8, has_sides: ?bool) Allocator.Error!void {
    var old = try pathOf(arena, old_field);
    var new = try pathOf(arena, new_field);
    const old_is_none, const new_is_none = .{ std.mem.eql(u8, old, "/dev/null"), std.mem.eql(u8, new, "/dev/null") };
    if (has_sides orelse ((old_is_none or cut(old, "a/") != null) and (new_is_none or cut(new, "b/") != null))) {
        if (!old_is_none and hasSide(old)) old = old[2..];
        if (!new_is_none and hasSide(new)) new = new[2..];
    }
    file.name = if (new_is_none) old else new;
    if (old_is_none) file.status = .added;
    if (new_is_none) file.status = .deleted;
}

// Not with `--no-prefix`. The two sides differ, so a folder called `a` isn't taken for one.
fn headerHasSides(names: []const u8) bool {
    const old = std.mem.trimStart(u8, names, "\"");
    if (!hasSide(old)) return false;
    var rest = old;
    while (std.mem.cut(u8, rest, " ")) |parts| {
        rest = parts[1];
        const new = std.mem.trimStart(u8, rest, "\"");
        if (hasSide(new) and new[0] != old[0]) return true;
    }
    return false;
}

// `a/` and `b/`, or git's `i/`, `w/`, `c/` and `o/`.
fn hasSide(path: []const u8) bool {
    return path.len > 2 and path[1] == '/' and std.mem.findScalar(u8, "abciow", path[0]) != null;
}

// `diff -u` and paths with a space put a tab after the name.
fn pathOf(arena: Allocator, field: []const u8) Allocator.Error![]const u8 {
    if (cut(field, "\"") != null) return unquote(arena, field);
    return field[0 .. std.mem.findScalar(u8, field, '\t') orelse field.len];
}

// Git quotes names with unusual characters as C strings.
fn unquote(arena: Allocator, text: []const u8) Allocator.Error![]const u8 {
    if (cut(text, "\"") == null) return text;
    var out: std.ArrayList(u8) = .empty;
    var i: usize = 1;
    while (i < text.len and text[i] != '"') : (i += 1) {
        if (text[i] != '\\' or i + 1 == text.len) {
            try out.append(arena, text[i]);
            continue;
        }
        i += 1;
        if (i + 3 <= text.len) if (std.fmt.parseInt(u8, text[i..][0..3], 8)) |byte| {
            try out.append(arena, byte);
            i += 2;
            continue;
        } else |_| {};
        try out.append(arena, switch (text[i]) {
            'n' => '\n',
            't' => '\t',
            'r' => '\r',
            else => |c| c,
        });
    }
    return out.items;
}

fn isHunk(line: []const u8) bool {
    return cut(line, "@@ -") != null;
}

fn readHunks(arena: Allocator, lines: *Lines, file: *File) Allocator.Error!void {
    var hunks: std.ArrayList(File.Hunk) = .empty;
    while (lines.peek()) |line| {
        if (!isHunk(line)) {
            // More lines than the hunk said, or something else in their place.
            const is_line = line.len > 0 and std.mem.findScalar(u8, "+- ", line[0]) != null;
            const is_end = isStart(line) or std.mem.eql(u8, std.mem.trimEnd(u8, line, " "), "--");
            if (is_end or !(is_line or file.is_damaged)) break;
            file.is_damaged = true;
            _ = lines.next();
            continue;
        }
        _ = lines.next();
        const range = Range.parse(line) orelse {
            file.is_damaged = true;
            continue;
        };
        var out: std.ArrayList(File.Line) = .empty;
        // By their number, as a removed `-- x` looks like the start of a file.
        var old, var new = .{ range.old_len, range.new_len };
        while (old > 0 or new > 0) {
            const next = lines.peek() orelse break;
            const kind: File.Line.Kind = if (next.len == 0) .same else switch (next[0]) {
                ' ' => .same,
                '+' => .added,
                '-' => .removed,
                '\\' => {
                    markCut(out.items);
                    _ = lines.next();
                    continue;
                },
                else => break,
            };
            const ending: File.Line.Ending = if (lines.hasReturn()) .crlf else .lf;
            _ = lines.next();
            if (kind != .added) old -|= 1;
            if (kind != .removed) new -|= 1;
            if (kind == .added) file.added += 1;
            if (kind == .removed) file.removed += 1;
            try out.append(arena, .{ .kind = kind, .text = if (next.len > 0) next[1..] else "", .ending = ending });
        }
        if (old > 0 or new > 0) file.is_damaged = true;
        if (cut(lines.peek() orelse "", "\\ ") != null) {
            markCut(out.items);
            _ = lines.next();
        }
        try hunks.append(arena, .{ .old_start = range.old_start, .new_start = range.new_start, .heading = range.heading, .lines = out.items });
    }
    if (hunks.items.len == 0) file.is_damaged = true;
    file.hunks = hunks.items;
}

// Of another file or commit.
fn isStart(line: []const u8) bool {
    return cut(line, "diff ") != null or cut(line, "--- ") != null or isMail(line) or isLog(line);
}

fn markCut(lines: []File.Line) void {
    if (lines.len > 0) lines[lines.len - 1].ending = .none;
}

const Range = struct {
    old_start: usize,
    old_len: usize,
    new_start: usize,
    new_len: usize,
    heading: []const u8,

    // `@@ -1,3 +1,4 @@ fn main() void {`
    fn parse(line: []const u8) ?Range {
        const ranges, const rest = std.mem.cut(u8, line["@@ -".len..], " @@") orelse return null;
        const old, const new = std.mem.cut(u8, ranges, " +") orelse return null;
        const old_start, const old_len = read(old) orelse return null;
        const new_start, const new_len = read(new) orelse return null;
        return .{ .old_start = old_start, .old_len = old_len, .new_start = new_start, .new_len = new_len, .heading = std.mem.trim(u8, rest, " ") };
    }

    fn read(text: []const u8) ?struct { usize, usize } {
        const start, const len = std.mem.cut(u8, text, ",") orelse .{ text, "1" };
        // Small enough to add to anywhere.
        return .{ std.fmt.parseInt(u30, start, 10) catch return null, std.fmt.parseInt(u30, len, 10) catch return null };
    }
};

const Lines = struct {
    text: []const u8,
    start: usize = 0,

    fn endOf(lines: *const Lines, start: usize) usize {
        return std.mem.findScalarPos(u8, lines.text, start, '\n') orelse lines.text.len;
    }

    fn peek(lines: *const Lines) ?[]const u8 {
        if (lines.start >= lines.text.len) return null;
        const line = lines.text[lines.start..lines.endOf(lines.start)];
        return std.mem.cutSuffix(u8, line, "\r") orelse line;
    }

    // The one after the next.
    fn after(lines: *const Lines) ?[]const u8 {
        var further = lines.*;
        _ = further.next();
        return further.peek();
    }

    fn hasReturn(lines: *const Lines) bool {
        const end = lines.endOf(lines.start);
        return end > lines.start and lines.text[end - 1] == '\r';
    }

    fn next(lines: *Lines) ?[]const u8 {
        const line = lines.peek() orelse return null;
        lines.start = lines.endOf(lines.start) + 1;
        return line;
    }
};

fn cut(line: []const u8, start: []const u8) ?[]const u8 {
    return std.mem.cutPrefix(u8, line, start);
}

const Wanted = struct { []const u8, File.Status, File.Body, usize, usize, usize };

fn expectFiles(wanted: []const Wanted, files: []const File) !void {
    try std.testing.expectEqual(wanted.len, files.len);
    for (wanted, files) |want, file| {
        errdefer std.debug.print("in {s}\n", .{want[0]});
        try std.testing.expectEqualStrings(want[0], file.name);
        try std.testing.expectEqual(want[1], file.status);
        try std.testing.expectEqual(want[2], file.body);
        try std.testing.expectEqual(want[3], file.hunks.len);
        try std.testing.expectEqual(want[4], file.added);
        try std.testing.expectEqual(want[5], file.removed);
        try std.testing.expect(!file.is_damaged);
    }
}

// The same changes in each format, as git and diff printed them.
const changed = [_]Wanted{
    .{ "a file.txt", .modified, .text, 1, 1, 1 },
    .{ "binary.dat", .modified, .binary, 0, 0, 0 },
    .{ "copy.txt", .copied, .text, 1, 1, 1 },
    .{ "crlf.txt", .modified, .text, 1, 1, 1 },
    .{ "empty.txt", .added, .text, 0, 0, 0 },
    .{ "gone.txt", .deleted, .text, 1, 0, 2 },
    .{ "héllo \"x\".txt", .modified, .text, 1, 1, 0 },
    .{ "long.txt", .modified, .text, 3, 3, 2 },
    .{ "moved.txt", .renamed, .text, 0, 0, 0 },
    .{ "new.zig", .added, .text, 1, 2, 0 },
    .{ "renamed.txt", .renamed, .text, 1, 1, 1 },
    .{ "run.sh", .modified, .text, 0, 0, 0 },
    .{ "sql.sql", .modified, .text, 1, 1, 1 },
};

test parse {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    for ([_][]const u8{ @embedFile("examples/git.patch"), @embedFile("examples/no_prefix.patch"), @embedFile("examples/binary.patch") }, 0..) |text, i| {
        errdefer std.debug.print("example {d}: ", .{i});
        const patch = try parse(arena.allocator(), text);
        try std.testing.expectEqual(1, patch.commits.len);
        const files = patch.commits[0].files;
        try expectFiles(&changed, files);
        try std.testing.expectEqualStrings("100755", files[11].new_mode);
        try std.testing.expectEqualStrings("old name.txt", files[8].old_name);
        try std.testing.expectEqual(.none, files[6].hunks[0].lines[1].ending);
        try std.testing.expectEqual(.crlf, files[3].hunks[0].lines[1].ending);
        // What looks like the names of a file is a line here.
        try std.testing.expectEqualStrings("-- a comment", files[12].hunks[0].lines[1].text);
    }
}

test "commits in mails and a log" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    for ([_][]const u8{ @embedFile("examples/mail.patch"), @embedFile("examples/log.patch") }, 0..) |text, i| {
        errdefer std.debug.print("example {d}: ", .{i});
        for ([_][]const u8{ text, try std.mem.replaceOwned(u8, arena.allocator(), text, "\n", "\r\n") }) |patch_text| {
            const patch = try parse(arena.allocator(), patch_text);
            try std.testing.expectEqual(2, patch.commits.len);
            // `git log` starts with the last one.
            const first, const second = if (i == 0) .{ patch.commits[0], patch.commits[1] } else .{ patch.commits[1], patch.commits[0] };
            try std.testing.expectEqualStrings("Change a bit of everything, with a subject so long that git has to put it on two lines", first.subject);
            try std.testing.expectEqualStrings("Jörg Müller <jorg@example.com>", first.author);
            try std.testing.expectEqualStrings("Files of all kinds.", std.mem.trimEnd(u8, first.message[0..@min(19, first.message.len)], "\r"));
            try std.testing.expect(std.mem.endsWith(u8, first.message, "And a second paragraph."));
            try std.testing.expectEqual(40, first.hash.len);
            try std.testing.expect(std.mem.find(u8, first.date, "2026") != null);
            try std.testing.expectEqualStrings("Größer", second.subject);
            try std.testing.expectEqualStrings("", second.message);
            try expectFiles(&changed, first.files);
            try expectFiles(&.{.{ "new.zig", .modified, .text, 1, 1, 1 }}, second.files);
        }
    }
}

test "diff -u" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const files = try (try parse(arena.allocator(), @embedFile("examples/plain.patch"))).filesOf(arena.allocator());
    try expectFiles(&.{
        .{ "new/a file.txt", .modified, .text, 1, 1, 1 },
        .{ "new/binary.dat", .modified, .binary, 0, 0, 0 },
        .{ "new/long.txt", .modified, .text, 3, 3, 2 },
    }, files);
}

test "merges" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const files = try (try parse(arena.allocator(), @embedFile("examples/merge.patch"))).filesOf(arena.allocator());
    try expectFiles(&.{.{ "both.txt", .modified, .merge, 0, 0, 0 }}, files);
}

test "damaged patches" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const cases = [_]struct { []const u8, usize }{
        // Ends in a hunk, in the header, at its names.
        .{ "--- a/x\n+++ b/x\n@@ -1,3 +1,3 @@\n a\n-b\n", 2 },
        .{ "diff --git a/x b/x\nindex 1..2 100644\n", 0 },
        .{ "diff --git a/x b/x\n--- a/x\n", 0 },
        .{ "diff --git a/x b/x\n--- a/x\n+++ b/x\n", 0 },
        // Too many lines, words among them, numbers that aren't. The hunk after it is still there.
        .{ "--- a/x\n+++ b/x\n@@ -1 +1 @@\n-a\n+b\n+c\n@@ -9 +9 @@\n-d\n+e\n", 4 },
        .{ "--- a/x\n+++ b/x\n@@ -1,2 +1,2 @@\n-a\noops\n+b\n@@ -9 +9 @@\n-d\n+e\n", 3 },
        .{ "--- a/x\n+++ b/x\n@@ -1,99999999999999999999 +1 @@\n-a\n@@ -9 +9 @@\n-d\n+e\n", 2 },
    };
    for (cases) |case| {
        errdefer std.debug.print("{s}\n", .{case[0]});
        const files = try (try parse(a, case[0])).filesOf(a);
        try std.testing.expectEqual(1, files.len);
        try std.testing.expectEqualStrings("x", files[0].name);
        try std.testing.expect(files[0].is_damaged);
        var count: usize = 0;
        for (files[0].hunks) |hunk| count += hunk.lines.len;
        try std.testing.expectEqual(case[1], count);
    }
    try std.testing.expectEqual(0, (try parse(a, "Dear all,\n\n- one\n+ two\n")).commits.len);
}

test "names" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const cases = [_][2][]const u8{
        .{ "diff --git a/x y b/x y\nold mode 100644\nnew mode 100755\n", "x y" },
        .{ "diff --git a/x a/x\n--- a/x\n+++ a/x\n@@ -1 +1 @@\n-a\n+b\n", "a/x" },
        .{ "diff --git i/x w/x\n--- i/x\n+++ w/x\n@@ -1 +1 @@\n-a\n+b\n", "x" },
        .{ "diff --git a/x a/x\ndeleted file mode 100644\n--- a/x\n+++ /dev/null\n@@ -1 +0,0 @@\n-a\n", "a/x" },
        .{ "--- x.c\t2026-01-01\n+++ x.c\t2026-01-02\n@@ -1 +1 @@\n-a\n+b\n", "x.c" },
        .{ "--- /dev/null\n+++ b/x\n@@ -0,0 +1 @@\n+b\n", "x" },
        .{ "diff --git \"a/t\\tb\\\\c\" \"b/t\\tb\\\\c\"\nnew file mode 100644\n", "t\tb\\c" },
    };
    for (cases) |case| {
        const files = try (try parse(a, case[0])).filesOf(a);
        try std.testing.expectEqualStrings(case[1], files[0].name);
    }
}

// Whatever is cut off or changed, it ends and points into the text.
test "broken anywhere" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var random: std.Random.DefaultPrng = .init(5);
    const r = random.random();
    const text = @embedFile("examples/mail.patch");
    for (0..text.len + 1) |end| {
        _ = try parse(arena.allocator(), text[0..end]);
        _ = try parse(arena.allocator(), text[end..]);
        _ = arena.reset(.retain_capacity);
    }
    for (0..1000) |_| {
        const broken = try arena.allocator().dupe(u8, text);
        for (0..r.uintLessThan(usize, 40)) |_| broken[r.uintLessThan(usize, broken.len)] = if (r.boolean()) r.int(u8) else "+- @\\\n\r\"9?="[r.uintLessThan(usize, 12)];
        const patch = try parse(arena.allocator(), broken);
        for (try patch.filesOf(arena.allocator())) |file| {
            var out: std.Io.Writer.Allocating = .init(arena.allocator());
            try @import("html.zig").write(arena.allocator(), &out.writer, file, .{ .split = true });
            _ = file.hash();
            _ = try file.trimmed(arena.allocator(), 1);
        }
        _ = arena.reset(.retain_capacity);
    }
}
