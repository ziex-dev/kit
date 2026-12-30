// Finds what changed between two sequences with Myers' algorithm in linear space. After
// `max_cost` edits without a meeting point it settles for the furthest path so far, so
// texts with nothing in common stay fast.
pub const max_cost = 1024;

// True for each item that isn't in the other sequence at that place.
pub const Changes = struct { old: []bool, new: []bool };

pub fn changes(arena: Allocator, old: []const u32, new: []const u32) Allocator.Error!Changes {
    const out: Changes = .{ .old = try arena.alloc(bool, old.len), .new = try arena.alloc(bool, new.len) };
    @memset(out.old, false);
    @memset(out.new, false);
    var same: usize = 0;
    while (same < old.len and same < new.len and old[same] == new[same]) same += 1;
    var tail: usize = 0;
    while (tail < old.len - same and tail < new.len - same and old[old.len - 1 - tail] == new[new.len - 1 - tail]) tail += 1;

    // What only one side has is changed for certain, which leaves far less to search.
    const a = try keepShared(arena, old[same .. old.len - tail], new[same .. new.len - tail], out.old[same..]);
    const b = try keepShared(arena, new[same .. new.len - tail], old[same .. old.len - tail], out.new[same..]);
    const size = a.items.len + b.items.len + 3;
    var search: Search = .{
        .a = a,
        .b = b,
        .forward = try arena.alloc(i32, size),
        .backward = try arena.alloc(i32, size),
        .offset = @intCast(b.items.len + 1),
    };
    search.run(0, @intCast(a.items.len), 0, @intCast(b.items.len));
    return out;
}

const Side = struct {
    items: []const u32,
    // Where each item was before the others were left out.
    places: []const u32,
    changed: []bool,

    fn mark(side: Side, from: i32, to: i32) void {
        for (side.places[@intCast(from)..@intCast(to)]) |place| side.changed[place] = true;
    }
};

fn keepShared(arena: Allocator, items: []const u32, other: []const u32, changed: []bool) Allocator.Error!Side {
    var most: u32 = 0;
    for (items) |item| most = @max(most, item);
    var shared: std.DynamicBitSetUnmanaged = try .initEmpty(arena, @as(usize, most) + 1);
    for (other) |item| if (item <= most) shared.set(item);
    var kept: std.ArrayList(u32) = try .initCapacity(arena, items.len);
    var places: std.ArrayList(u32) = try .initCapacity(arena, items.len);
    for (items, 0..) |item, i| {
        if (shared.isSet(item)) {
            kept.appendAssumeCapacity(item);
            places.appendAssumeCapacity(@intCast(i));
        } else changed[i] = true;
    }
    return .{ .items = kept.items, .places = places.items, .changed = changed };
}

const Search = struct {
    a: Side,
    b: Side,
    // The furthest x on each diagonal x - y, from the start and from the end.
    forward: []i32,
    backward: []i32,
    offset: i32,

    const Point = struct { x: i32, y: i32 };

    fn isSame(s: *const Search, x: i32, y: i32) bool {
        return s.a.items[@intCast(x)] == s.b.items[@intCast(y)];
    }

    fn at(s: *const Search, d: i32) usize {
        return @intCast(d + s.offset);
    }

    fn run(s: *Search, a_start: i32, a_end: i32, b_start: i32, b_end: i32) void {
        var x0, var x1, var y0, var y1 = .{ a_start, a_end, b_start, b_end };
        while (true) {
            while (x0 < x1 and y0 < y1 and s.isSame(x0, y0)) {
                x0 += 1;
                y0 += 1;
            }
            while (x0 < x1 and y0 < y1 and s.isSame(x1 - 1, y1 - 1)) {
                x1 -= 1;
                y1 -= 1;
            }
            if (x0 == x1) return s.b.mark(y0, y1);
            if (y0 == y1) return s.a.mark(x0, x1);
            const middle = s.split(x0, x1, y0, y1);
            s.run(x0, middle.x, y0, middle.y);
            x0 = middle.x;
            y0 = middle.y;
        }
    }

    // A point on a shortest path, or on a good one once that costs too much.
    fn split(s: *Search, x0: i32, x1: i32, y0: i32, y1: i32) Point {
        const none = std.math.maxInt(i32);
        const fd, const bd = .{ s.forward, s.backward };
        const lowest, const highest = .{ x0 - y1, x1 - y0 };
        const start, const end = .{ x0 - y0, x1 - y1 };
        const odd = @mod(start - end, 2) != 0;
        var f_min, var f_max = .{ start, start };
        var b_min, var b_max = .{ end, end };
        fd[s.at(start)] = x0;
        bd[s.at(end)] = x1;
        var cost: usize = 1;
        while (true) : (cost += 1) {
            if (f_min > lowest) {
                f_min -= 1;
                fd[s.at(f_min - 1)] = -1;
            } else f_min += 1;
            if (f_max < highest) {
                f_max += 1;
                fd[s.at(f_max + 1)] = -1;
            } else f_max -= 1;
            var d = f_max;
            while (d >= f_min) : (d -= 2) {
                const below, const above = .{ fd[s.at(d - 1)], fd[s.at(d + 1)] };
                var x = if (below < above) above else below + 1;
                while (x < x1 and x - d < y1 and s.isSame(x, x - d)) x += 1;
                fd[s.at(d)] = x;
                if (odd and b_min <= d and d <= b_max and bd[s.at(d)] <= x) return .{ .x = x, .y = x - d };
            }

            if (b_min > lowest) {
                b_min -= 1;
                bd[s.at(b_min - 1)] = none;
            } else b_min += 1;
            if (b_max < highest) {
                b_max += 1;
                bd[s.at(b_max + 1)] = none;
            } else b_max -= 1;
            d = b_max;
            while (d >= b_min) : (d -= 2) {
                const below, const above = .{ bd[s.at(d - 1)], bd[s.at(d + 1)] };
                var x = if (below < above) below else above - 1;
                while (x > x0 and x - d > y0 and s.isSame(x - 1, x - d - 1)) x -= 1;
                bd[s.at(d)] = x;
                if (!odd and f_min <= d and d <= f_max and x <= fd[s.at(d)]) return .{ .x = x, .y = x - d };
            }

            if (cost < max_cost) continue;
            var from_start: Point = .{ .x = x0, .y = y0 };
            d = f_max;
            while (d >= f_min) : (d -= 2) {
                const x = @min(fd[s.at(d)], x1, y1 + d);
                if (x + x - d > from_start.x + from_start.y) from_start = .{ .x = x, .y = x - d };
            }
            var from_end: Point = .{ .x = x1, .y = y1 };
            d = b_max;
            while (d >= b_min) : (d -= 2) {
                const x = @max(bd[s.at(d)], x0, y0 + d);
                if (x + x - d < from_end.x + from_end.y) from_end = .{ .x = x, .y = x - d };
            }
            const gone = from_start.x + from_start.y - x0 - y0;
            const left = x1 + y1 - from_end.x - from_end.y;
            return if (left < gone) from_start else from_end;
        }
    }
};

fn expectSound(arena: Allocator, old: []const u32, new: []const u32) !usize {
    const found = try changes(arena, old, new);
    var i: usize = 0;
    var edits: usize = 0;
    for (new, found.new) |item, is_new| {
        if (is_new) {
            edits += 1;
            continue;
        }
        while (found.old[i]) i += 1;
        try std.testing.expectEqual(old[i], item);
        i += 1;
    }
    for (found.old[i..]) |is_old| try std.testing.expect(is_old);
    for (found.old) |is_old| edits += @intFromBool(is_old);
    return edits;
}

test changes {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var random: std.Random.DefaultPrng = .init(1);
    const r = random.random();
    for (0..3000) |_| {
        const kinds = r.intRangeAtMost(u32, 1, 12);
        const old = try arena.allocator().alloc(u32, r.uintLessThan(usize, 30));
        const new = try arena.allocator().alloc(u32, r.uintLessThan(usize, 30));
        for (old) |*item| item.* = r.uintLessThan(u32, kinds);
        for (new) |*item| item.* = r.uintLessThan(u32, kinds);
        // As few edits as the textbook way finds.
        var lengths: [31][31]usize = @splat(@splat(0));
        for (old, 1..) |a, i| for (new, 1..) |b, j| {
            lengths[i][j] = if (a == b) lengths[i - 1][j - 1] + 1 else @max(lengths[i - 1][j], lengths[i][j - 1]);
        };
        try std.testing.expectEqual(old.len + new.len - 2 * lengths[old.len][new.len], try expectSound(arena.allocator(), old, new));
        _ = arena.reset(.retain_capacity);
    }
}

test "past the most it may cost" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var random: std.Random.DefaultPrng = .init(2);
    const old = try arena.allocator().alloc(u32, 9000);
    const new = try arena.allocator().alloc(u32, 7000);
    for (old) |*item| item.* = random.random().uintLessThan(u32, 500);
    for (new) |*item| item.* = random.random().uintLessThan(u32, 500);
    _ = try expectSound(arena.allocator(), old, new);
}

const std = @import("std");
const Allocator = std.mem.Allocator;
