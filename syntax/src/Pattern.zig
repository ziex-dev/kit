/// The regular expressions of highlight queries: `^ $ . | ( ) [ ] * + ?`, `\d`, `\w`, `\s` and escapes.
const Pattern = @This();

const std = @import("std");

text: []const u8,

// Whether it's found anywhere in `subject`.
pub fn matches(pattern: Pattern, subject: []const u8) bool {
    for (0..subject.len + 1) |start| if (pattern.run(0, pattern.text.len, subject, start, null)) return true;
    return false;
}

// What to match after a group: the rest of the pattern around it, and the group again if it repeats.
const Rest = struct { from: usize, to: usize, group: ?Group = null, next: ?*const Rest };
const Group = struct { from: usize, to: usize, started: usize };

// Matches `text[from..to]`, any of its `|` branches, and then `rest`.
fn run(p: Pattern, from: usize, to: usize, subject: []const u8, at: usize, rest: ?*const Rest) bool {
    var branch = from;
    while (true) {
        const end = p.branchEnd(branch, to);
        if (p.sequence(branch, end, subject, at, rest)) return true;
        if (end == to) return false;
        branch = end + 1;
    }
}

fn sequence(p: Pattern, from: usize, to: usize, subject: []const u8, at: usize, rest: ?*const Rest) bool {
    if (from == to) {
        const after = rest orelse return true;
        if (after.group) |group| if (at > group.started) {
            const again: Rest = .{ .from = after.from, .to = after.to, .group = .{ .from = group.from, .to = group.to, .started = at }, .next = after.next };
            if (p.run(group.from, group.to, subject, at, &again)) return true;
        };
        return p.sequence(after.from, after.to, subject, at, after.next);
    }
    switch (p.text[from]) {
        '^' => return at == 0 and p.sequence(from + 1, to, subject, at, rest),
        '$' => return at == subject.len and p.sequence(from + 1, to, subject, at, rest),
        else => {},
    }
    const end = p.atomEnd(from, to);
    const mark: u8 = if (end < to) p.text[end] else 0;
    const next = if (mark == '*' or mark == '+' or mark == '?') end + 1 else end;
    if (p.text[from] == '(') {
        const inner: usize = if (std.mem.startsWith(u8, p.text[from..end], "(?:")) from + 3 else from + 1;
        const repeats = mark == '*' or mark == '+';
        const after: Rest = .{ .from = next, .to = to, .group = if (repeats) .{ .from = inner, .to = end - 1, .started = at } else null, .next = rest };
        if (p.run(inner, end - 1, subject, at, &after)) return true;
        return (mark == '*' or mark == '?') and p.sequence(next, to, subject, at, rest);
    }
    const least: usize = if (mark == '*' or mark == '?') 0 else 1;
    const most: usize = if (mark == '*' or mark == '+') subject.len - at else 1;
    var count: usize = 0;
    while (count < most and at + count < subject.len and p.fits(from, end, subject[at + count])) count += 1;
    while (true) : (count -= 1) {
        if (count < least) return false;
        if (p.sequence(next, to, subject, at + count, rest)) return true;
        if (count == 0) return false;
    }
}

fn branchEnd(p: Pattern, from: usize, to: usize) usize {
    var i = from;
    while (i < to) : (i = p.atomEnd(i, to)) if (p.text[i] == '|') return i;
    return to;
}

fn atomEnd(p: Pattern, from: usize, to: usize) usize {
    switch (p.text[from]) {
        '\\' => return @min(from + 2, to),
        '[' => {
            var i = from + 1;
            if (i < to and p.text[i] == '^') i += 1;
            if (i < to and p.text[i] == ']') i += 1;
            while (i < to and p.text[i] != ']') i += if (p.text[i] == '\\') 2 else 1;
            return @min(i + 1, to);
        },
        '(' => {
            var i = from + 1;
            while (i < to and p.text[i] != ')') i = p.atomEnd(i, to);
            return @min(i + 1, to);
        },
        else => return from + 1,
    }
}

fn fits(p: Pattern, from: usize, to: usize, c: u8) bool {
    switch (p.text[from]) {
        '.' => return c != '\n',
        '\\' => return isEscape(p.text[to - 1], c),
        '[' => {},
        else => |wanted| return c == wanted,
    }
    var i = from + 1;
    const negated = p.text[i] == '^';
    if (negated) i += 1;
    while (i < to - 1) {
        if (p.text[i] == '\\') {
            if (isEscape(p.text[i + 1], c)) return !negated;
            i += 2;
        } else if (i + 2 < to - 1 and p.text[i + 1] == '-') {
            if (c >= p.text[i] and c <= p.text[i + 2]) return !negated;
            i += 3;
        } else {
            if (p.text[i] == c) return !negated;
            i += 1;
        }
    }
    return negated;
}

fn isEscape(name: u8, c: u8) bool {
    return switch (name) {
        'd' => std.ascii.isDigit(c),
        'w' => std.ascii.isAlphanumeric(c) or c == '_',
        's' => std.ascii.isWhitespace(c),
        else => c == name,
    };
}

test Pattern {
    const cases = [_]struct { []const u8, []const u8, bool }{
        .{ "^[A-Z]", "Foo", true },
        .{ "^[A-Z]", "foo", false },
        .{ "^[A-Z_][A-Z\\d_]+$", "MAX_2", true },
        .{ "^[A-Z_][A-Z\\d_]+$", "MAx", false },
        .{ "^_*[A-Z][A-Z\\d_]+$", "__AB", true },
        .{ "^(append|cap|close)$", "cap", true },
        .{ "^(append|cap|close)$", "capo", false },
        .{ "^[-+]?[0-9]*\\.[0-9]*$", "-1.5", true },
        .{ "^[-+]?[0-9]+$", "+", false },
        .{ "[%\\*\\?]", "a*b", true },
        .{ "^(ab|c)+d$", "abcabd", true },
        .{ "^(a*)*$", "b", false },
        .{ "^(?:a|b)?c$", "bc", true },
        .{ "^--", "--gap", true },
        .{ "a|^$", "", true },
    };
    for (cases) |case| {
        errdefer std.debug.print("{s} in {s}\n", .{ case[0], case[1] });
        const pattern: Pattern = .{ .text = case[0] };
        try std.testing.expectEqual(case[2], pattern.matches(case[1]));
    }
}
