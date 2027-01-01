/// A day in the calendar, without a time or a time zone.
const Date = @This();

const std = @import("std");

year: u16,
month: u4,
day: u5,

pub const months = [_][]const u8{ "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" };

/// Reads "2027-01-31", the way forms and databases write a date.
pub fn parse(text: []const u8) ?Date {
    if (text.len != 10 or text[4] != '-' or text[7] != '-') return null;
    const year = number(u16, text[0..4]) orelse return null;
    const month = number(u4, text[5..7]) orelse return null;
    const day = number(u5, text[8..10]) orelse return null;
    if (year < 1 or month < 1 or month > 12 or day < 1 or day > daysIn(year, month)) return null;
    return .{ .year = year, .month = month, .day = day };
}

/// Unlike `parseInt`, doesn't take "+1" or "1_0".
fn number(comptime T: type, digits: []const u8) ?T {
    for (digits) |c| if (!std.ascii.isDigit(c)) return null;
    return std.fmt.parseInt(T, digits, 10) catch null;
}

pub fn format(date: Date, w: *std.Io.Writer) std.Io.Writer.Error!void {
    try w.print("{d:0>4}-{d:0>2}-{d:0>2}", .{ date.year, date.month, date.day });
}

/// The day `seconds` after the start of 1970, in UTC.
pub fn of(seconds: i64) Date {
    const epoch: std.time.epoch.EpochSeconds = .{ .secs = @intCast(@max(seconds, 0)) };
    const year = epoch.getEpochDay().calculateYearDay();
    const month = year.calculateMonthDay();
    return .{ .year = year.year, .month = month.month.numeric(), .day = month.day_index + 1 };
}

/// "31 Jan 2027", which reads the same everywhere.
pub fn short(date: Date, arena: std.mem.Allocator) ![]const u8 {
    return arena.print("{d} {s} {d}", .{ date.day, months[date.month - 1][0..3], date.year });
}

pub fn order(a: Date, b: Date) std.math.Order {
    return std.math.order(a.key(), b.key());
}

fn key(date: Date) u32 {
    return (@as(u32, date.year) * 16 + date.month) * 32 + date.day;
}

pub fn isBetween(date: Date, from: ?Date, to: ?Date) bool {
    if (from) |start| if (date.order(start) == .lt) return false;
    if (to) |end| if (date.order(end) == .gt) return false;
    return true;
}

pub fn addDays(date: Date, days: i32) Date {
    var out = date;
    var left = days;
    while (left > 0) : (left -= 1) out = out.next();
    while (left < 0) : (left += 1) out = out.previous();
    return out;
}

/// The last day of the month when the day doesn't exist there.
pub fn addMonths(date: Date, count: i32) Date {
    const total = std.math.clamp(@as(i32, date.year) * 12 + date.month - 1 +| count, 12, 9999 * 12 + 11);
    const year: u16 = @intCast(@divFloor(total, 12));
    const month: u4 = @intCast(@mod(total, 12) + 1);
    return .{ .year = year, .month = month, .day = @min(date.day, daysIn(year, month)) };
}

const earliest: Date = .{ .year = 1, .month = 1, .day = 1 };
const latest: Date = .{ .year = 9999, .month = 12, .day = 31 };

fn next(date: Date) Date {
    if (date.order(latest) != .lt) return latest;
    if (date.day < daysIn(date.year, date.month)) return .{ .year = date.year, .month = date.month, .day = date.day + 1 };
    if (date.month < 12) return .{ .year = date.year, .month = date.month + 1, .day = 1 };
    return .{ .year = date.year + 1, .month = 1, .day = 1 };
}

fn previous(date: Date) Date {
    if (date.order(earliest) != .gt) return earliest;
    if (date.day > 1) return .{ .year = date.year, .month = date.month, .day = date.day - 1 };
    if (date.month > 1) return .{ .year = date.year, .month = date.month - 1, .day = daysIn(date.year, date.month - 1) };
    return .{ .year = date.year - 1, .month = 12, .day = 31 };
}

pub fn daysIn(year: u16, month: u4) u5 {
    return switch (month) {
        4, 6, 9, 11 => 30,
        2 => if (year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)) 29 else 28,
        else => 31,
    };
}

test daysIn {
    try std.testing.expectEqual(29, daysIn(2028, 2));
    try std.testing.expectEqual(28, daysIn(2100, 2));
}

test parse {
    try std.testing.expectEqual(Date{ .year = 2028, .month = 2, .day = 29 }, parse("2028-02-29"));
    for ([_][]const u8{ "", "2027-02-29", "2027-13-01", "2027-00-10", "2027-01-00", "2027-1-1", "2027/01/01", "+027-01-01", "0000-01-01" }) |text| {
        try std.testing.expectEqual(null, parse(text));
    }
}

test format {
    var buffer: [10]u8 = undefined;
    try std.testing.expectEqualStrings("0987-03-04", try std.fmt.bufPrint(&buffer, "{f}", .{Date{ .year = 987, .month = 3, .day = 4 }}));
}

test addDays {
    try std.testing.expectEqual(parse("2028-03-01"), parse("2028-02-28").?.addDays(2));
    try std.testing.expectEqual(parse("2026-12-31"), parse("2027-01-07").?.addDays(-7));
    try std.testing.expectEqual(latest, latest.addDays(1));
    try std.testing.expectEqual(earliest, earliest.addDays(-1));
}

test addMonths {
    try std.testing.expectEqual(parse("2027-02-28"), parse("2027-01-31").?.addMonths(1));
    try std.testing.expectEqual(parse("2026-12-15"), parse("2027-01-15").?.addMonths(-1));
    try std.testing.expectEqual(9999, latest.addMonths(12).year);
    try std.testing.expectEqual(1, earliest.addMonths(-12).year);
}

test isBetween {
    const date = parse("2027-01-15").?;
    try std.testing.expect(date.isBetween(date, date));
    try std.testing.expect(date.isBetween(null, null));
    try std.testing.expect(!date.isBetween(parse("2027-01-16"), null));
}
