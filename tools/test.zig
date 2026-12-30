// Runs every test binary it's given and prints one summary, like `test/all.zig` in Ziex.
// With `--report`, Ziex's test runner lists the tests as they run and writes their results to stdout.
const std = @import("std");

const slowest_count = 15;

const Test = struct {
    status: []const u8,
    ns: u64,
    scope: []const u8,
    name: []const u8,

    fn isSlower(_: void, a: Test, b: Test) bool {
        return a.ns > b.ns;
    }
};

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const io = init.io;

    var tests: std.ArrayList(Test) = .empty;
    var leaked: u64 = 0;
    var crashed: usize = 0;
    for ((try init.minimal.args.toSlice(arena))[1..]) |binary| {
        const name = std.fs.path.stem(binary);
        var child = try std.process.spawn(io, .{
            .argv = &.{ binary, "--report", try arena.print("--scope={s}", .{name}) },
            .stdin = .ignore,
            .stdout = .pipe,
            .stderr = .inherit,
        });
        var buf: [4096]u8 = undefined;
        var reader = child.stdout.?.readerStreaming(io, &buf);
        const report = try reader.interface.allocRemaining(arena, .unlimited);
        const term = try child.wait(io);

        // The last line, so without it the binary crashed.
        var is_finished = false;
        var lines = std.mem.tokenizeScalar(u8, report, '\n');
        while (lines.next()) |line| {
            var fields = std.mem.splitScalar(u8, line, '\t');
            const status = fields.first();
            const n = std.fmt.parseInt(u64, fields.next() orelse continue, 10) catch continue;
            if (std.mem.eql(u8, status, "leak")) {
                leaked += n;
                is_finished = true;
            } else try tests.append(arena, .{ .status = status, .ns = n, .scope = fields.next() orelse "", .name = fields.rest() });
        }
        if (!is_finished) {
            crashed += 1;
            std.debug.print("\x1b[31m✗ {s} did not finish ({any})\x1b[0m\n", .{ name, term });
        }
    }

    std.mem.sort(Test, tests.items, {}, Test.isSlower);
    std.debug.print("\n\x1b[1mSlowest\x1b[0m:\n", .{});
    for (tests.items[0..@min(slowest_count, tests.items.len)]) |t| {
        std.debug.print("  {d:.2}ms\t\x1b[90m{s} > {s}\x1b[0m\n", .{ @as(f64, @floatFromInt(t.ns)) / std.time.ns_per_ms, t.scope, t.name });
    }

    const failed = count(tests.items, "fail");
    if (failed > 0) std.debug.print("\n\x1b[1mFailed\x1b[0m:\n", .{});
    for (tests.items) |t| {
        if (std.mem.eql(u8, t.status, "fail")) std.debug.print("  \x1b[31m✗\x1b[0m {s} > {s}\n", .{ t.scope, t.name });
    }

    std.debug.print("\n{d} tests: {d} passed, {d} failed, {d} skipped, {d} to do, {d} leaked, {d} crashed\n", .{
        tests.items.len, count(tests.items, "pass"), failed, count(tests.items, "skip"), count(tests.items, "todo"), leaked, crashed,
    });
    if (failed > 0 or leaked > 0 or crashed > 0) std.process.exit(1);
}

fn count(tests: []const Test, status: []const u8) usize {
    var n: usize = 0;
    for (tests) |t| n += @intFromBool(std.mem.eql(u8, t.status, status));
    return n;
}
