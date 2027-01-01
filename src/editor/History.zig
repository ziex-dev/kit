/// What the editor showed, step by step. The browser's own undo doesn't know about changes made by code.
const History = @This();

const std = @import("std");
const html = @import("html.zig");

const Allocator = std.mem.Allocator;

gpa: Allocator,
states: std.ArrayList(State) = .empty,
at: usize = 0,
bytes: usize = 0,
typing_since: ?f64 = null,

pub const State = struct { html: []const u8, selection: ?html.Selection };

const max_states = 400;
const max_bytes = 16 << 20;
/// Typing without a pause this long is one step.
const pause_ms = 900;

pub fn init(gpa: Allocator) History {
    return .{ .gpa = gpa };
}

pub fn deinit(h: *History) void {
    h.clear();
    h.states.deinit(h.gpa);
}

pub fn clear(h: *History) void {
    while (h.states.items.len > 0) h.drop(h.states.items.len - 1);
    h.at = 0;
    h.typing_since = null;
}

fn drop(h: *History, i: usize) void {
    const state = h.states.orderedRemove(i);
    h.bytes -= state.html.len;
    h.gpa.free(state.html);
    if (state.selection) |selection| selection.free(h.gpa);
}

/// `now` in milliseconds.
pub fn record(h: *History, page: []const u8, selection: ?html.Selection, how: enum { typing, step }, now: f64) !void {
    if (h.states.items.len > 0 and std.mem.eql(u8, h.states.items[h.at].html, page)) return h.move(selection);
    while (h.states.items.len > h.at + 1) h.drop(h.states.items.len - 1);
    const goes_on = how == .typing and h.at > 0 and if (h.typing_since) |last| now - last < pause_ms else false;
    h.typing_since = if (how == .typing) now else null;
    if (goes_on) h.drop(h.at);
    const copy = try h.gpa.dupe(u8, page);
    errdefer h.gpa.free(copy);
    const place = if (selection) |one| try one.dupe(h.gpa) else null;
    errdefer if (place) |one| one.free(h.gpa);
    try h.states.append(h.gpa, .{ .html = copy, .selection = place });
    h.bytes += copy.len;
    while (h.states.items.len > 2 and (h.states.items.len > max_states or h.bytes > max_bytes)) h.drop(0);
    h.at = h.states.items.len - 1;
}

/// Where the caret was before the next change, for undo.
pub fn move(h: *History, selection: ?html.Selection) !void {
    const place = (selection orelse return).dupe(h.gpa) catch return;
    if (h.states.items.len == 0) return place.free(h.gpa);
    const state = &h.states.items[h.at];
    if (state.selection) |old| old.free(h.gpa);
    state.selection = place;
}

pub fn undo(h: *History) ?State {
    if (!h.canUndo()) return null;
    h.at -= 1;
    h.typing_since = null;
    return h.states.items[h.at];
}

pub fn redo(h: *History) ?State {
    if (!h.canRedo()) return null;
    h.at += 1;
    h.typing_since = null;
    return h.states.items[h.at];
}

pub fn canUndo(h: *const History) bool {
    return h.at > 0;
}

pub fn canRedo(h: *const History) bool {
    return h.at + 1 < h.states.items.len;
}

/// In every step, so undo doesn't bring back a picture's placeholder.
pub fn replace(h: *History, old: []const u8, new: []const u8) !void {
    for (h.states.items) |*state| {
        if (std.mem.find(u8, state.html, old) == null) continue;
        const copy = try std.mem.replaceOwned(u8, h.gpa, state.html, old, new);
        h.bytes = h.bytes - state.html.len + copy.len;
        h.gpa.free(state.html);
        state.html = copy;
    }
}

test History {
    const caret: html.Selection = .{ .anchor = .{ .path = &.{0}, .offset = 1 }, .focus = .{ .path = &.{0}, .offset = 1 } };
    var h: History = .init(std.testing.allocator);
    defer h.deinit();
    try h.record("", null, .step, 0);
    try h.record("a", caret, .typing, 100);
    try h.record("ab", caret, .typing, 200);
    try h.record("ab c", caret, .typing, 5000);
    try h.record("ab c!", caret, .step, 5001);
    try std.testing.expectEqualStrings("ab c", h.undo().?.html);
    try std.testing.expectEqualStrings("ab", h.undo().?.html);
    try std.testing.expectEqualStrings("", h.undo().?.html);
    try std.testing.expectEqual(null, h.undo());
    try std.testing.expectEqualStrings("ab", h.redo().?.html);
    try h.record("abc", caret, .typing, 5100);
    try std.testing.expectEqual(null, h.redo());
    try h.replace("ab", "x");
    try std.testing.expectEqualStrings("x", h.undo().?.html);
}
