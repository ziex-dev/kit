const std = @import("std");
const zx = @import("zx");
const clipboard = @import("../clipboard.zig");
const css = @import("../css.zig");

const js = zx.client.js;
const Object = js.Object;

/// What the viewers of a page do beyond HTML and CSS. One set of listeners on the document
/// serves them all, so no line or file costs a script of its own.
var listening = false;

pub fn listen() void {
    if (comptime zx.platform.role != .client) return;
    js.global.call(void, "setTimeout", .{ js.Callback.fromFn(onStart, .{ .once = true }), 0 }) catch {};
    if (listening) return;
    listening = true;
    const document = js.global.get(Object, "document") catch return;
    defer document.deinit();
    inline for (.{ .{ "click", onClick }, .{ "change", onChange }, .{ "keydown", onKey }, .{ "pointerdown", onPointer } }) |event| {
        document.call(void, "addEventListener", .{ js.string(event[0]), js.Callback.fromFn(event[1], .{}) }) catch {};
    }
}

const viewer_selector = "." ++ css.prefix ++ "diff-viewer";
const file_selector = "." ++ css.prefix ++ "diff";
const viewed_selector = "input[name=viewed]";

fn onStart(_: []const js.Value) void {
    var viewers = All.of(null, viewer_selector) orelse return;
    defer viewers.deinit();
    while (viewers.next()) |viewer| {
        defer viewer.deinit();
        restore(viewer);
        count(viewer);
    }
}

fn onClick(args: []const js.Value) void {
    const button = closestTo(args, "button[name=diff]") orelse return;
    defer button.deinit();
    const Action = enum { copy, previous, next, open, close };
    const name = button.getAlloc(js.String, zx.allocator, "value") catch return;
    defer zx.allocator.free(name);
    const viewer = closest(button, viewer_selector) orelse return;
    defer viewer.deinit();
    switch (std.meta.stringToEnum(Action, name) orelse return) {
        .copy => copy(button),
        .previous => step(viewer, -1),
        .next => step(viewer, 1),
        .open => setAll(viewer, true),
        .close => setAll(viewer, false),
    }
}

fn copy(button: Object) void {
    const file = closest(button, file_selector) orelse return;
    defer file.deinit();
    const path = attribute(file, "aria-label") orelse return;
    defer zx.allocator.free(path);
    if (!clipboard.write(path)) return;
    toggleClass(button, true);
    const kept = button.value.dup();
    const handle: ?*anyopaque = @ptrFromInt(@backingInt(kept));
    js.global.call(void, "setTimeout", .{ js.Callback.init(handle, onCopied, .{ .once = true }), 1500 }) catch {};
}

fn onCopied(handle: ?*anyopaque, _: []const js.Value) void {
    const button: Object = .{ .value = @fromBackingInt(@as(u32, @intCast(@intFromPtr(handle)))) };
    defer button.deinit();
    toggleClass(button, false);
}

fn toggleClass(button: Object, on: bool) void {
    const classes = button.get(Object, "classList") catch return;
    defer classes.deinit();
    classes.call(void, "toggle", .{ js.string("is-copied"), on }) catch {};
}

fn setAll(viewer: Object, open: bool) void {
    var files = All.of(viewer, file_selector ++ " > details") orelse return;
    defer files.deinit();
    while (files.next()) |file| {
        defer file.deinit();
        file.set("open", open) catch {};
    }
}

fn onChange(args: []const js.Value) void {
    const box = closestTo(args, viewed_selector) orelse return;
    defer box.deinit();
    const viewer = closest(box, viewer_selector) orelse return;
    defer viewer.deinit();
    close(box, box.get(bool, "checked") catch return);
    count(viewer);
    save(viewer);
}

fn close(box: Object, viewed: bool) void {
    const file = closest(box, file_selector) orelse return;
    defer file.deinit();
    const details = first(file, "details") orelse return;
    defer details.deinit();
    details.set("open", !viewed) catch {};
    // A long file would leave the page somewhere below it.
    if (viewed and topOf(file) < 0) scrollTo(file);
}

fn count(viewer: Object) void {
    var boxes = All.of(viewer, viewed_selector) orelse return;
    defer boxes.deinit();
    var viewed: usize = 0;
    while (boxes.next()) |box| {
        defer box.deinit();
        viewed += @intFromBool(box.get(bool, "checked") catch false);
    }
    const output = first(viewer, "output") orelse return;
    defer output.deinit();
    var buffer: [64]u8 = undefined;
    const text = std.mem.print(&buffer, "{d} of {d} viewed", .{ viewed, boxes.len }) catch return;
    output.set("textContent", js.string(text)) catch {};
}

fn save(viewer: Object) void {
    const key = attribute(viewer, "data-save") orelse return;
    defer zx.allocator.free(key);
    var hashes: std.ArrayList(u8) = .empty;
    defer hashes.deinit(zx.allocator);
    var boxes = All.of(viewer, viewed_selector ++ ":checked") orelse return;
    defer boxes.deinit();
    while (boxes.next()) |box| {
        defer box.deinit();
        const file = closest(box, file_selector) orelse continue;
        defer file.deinit();
        const hash = attribute(file, "data-hash") orelse continue;
        defer zx.allocator.free(hash);
        hashes.print(zx.allocator, "{s} ", .{hash}) catch return;
    }
    const storage = js.global.get(Object, "localStorage") catch return;
    defer storage.deinit();
    storage.call(void, "setItem", .{ js.string(key), js.string(hashes.items) }) catch {};
}

fn restore(viewer: Object) void {
    const key = attribute(viewer, "data-save") orelse return;
    defer zx.allocator.free(key);
    const storage = js.global.get(Object, "localStorage") catch return;
    defer storage.deinit();
    const saved = (storage.callAlloc(?js.String, zx.allocator, "getItem", .{js.string(key)}) catch return) orelse return;
    defer zx.allocator.free(saved);
    var boxes = All.of(viewer, viewed_selector) orelse return;
    defer boxes.deinit();
    while (boxes.next()) |box| {
        defer box.deinit();
        const file = closest(box, file_selector) orelse continue;
        defer file.deinit();
        const hash = attribute(file, "data-hash") orelse continue;
        defer zx.allocator.free(hash);
        if (!hasWord(saved, hash)) continue;
        box.set("checked", true) catch {};
        const details = first(file, "details") orelse continue;
        defer details.deinit();
        details.set("open", false) catch {};
    }
}

fn hasWord(text: []const u8, wanted: []const u8) bool {
    var words = std.mem.tokenizeScalar(u8, text, ' ');
    while (words.next()) |word| if (std.mem.eql(u8, word, wanted)) return true;
    return false;
}

fn onKey(args: []const js.Value) void {
    if (args.len == 0) return;
    const event: Object = .{ .value = args[0] };
    inline for (.{ "ctrlKey", "metaKey", "altKey", "defaultPrevented" }) |name| if (event.get(bool, name) catch true) return;
    const Key = enum { j, k, v };
    const name = event.getAlloc(js.String, zx.allocator, "key") catch return;
    defer zx.allocator.free(name);
    const key = std.meta.stringToEnum(Key, name) orelse return;
    // Letters typed somewhere stay letters.
    if (closestTo(args, "input:not([type=checkbox], [type=radio]), textarea, select, dialog, [contenteditable], [role=textbox]")) |field| return field.deinit();
    const viewer = closestTo(args, viewer_selector ++ "[data-shortcuts]") orelse first(null, viewer_selector ++ "[data-shortcuts]") orelse return;
    defer viewer.deinit();
    switch (key) {
        .j => step(viewer, 1),
        .k => step(viewer, -1),
        .v => {
            const box = first(viewer, file_selector ++ ":focus-within " ++ viewed_selector) orelse return;
            defer box.deinit();
            box.call(void, "click", .{}) catch {};
        },
    }
    event.call(void, "preventDefault", .{}) catch {};
}

/// From the file with the focus, or else the one at the top of the window.
fn step(viewer: Object, by: i32) void {
    var files = All.of(viewer, file_selector) orelse return;
    defer files.deinit();
    var at: i32 = -1;
    var i: i32 = 0;
    while (files.next()) |file| : (i += 1) {
        defer file.deinit();
        if (file.call(bool, "matches", .{js.string(":focus-within")}) catch false) {
            at = i;
            break;
        }
        if (topOf(file) <= 1) at = i;
    }
    const wanted = std.math.clamp(at + by, 0, @as(i32, @intCast(files.len)) - 1);
    if (wanted < 0) return;
    const file: Object = .{ .value = files.list.value.at(@intCast(wanted)) };
    defer file.deinit();
    scrollTo(file);
    const summary = first(file, "summary") orelse return;
    defer summary.deinit();
    summary.call(void, "focus", .{.{ .preventScroll = true }}) catch {};
}

fn topOf(file: Object) f64 {
    const box = file.call(Object, "getBoundingClientRect", .{}) catch return 0;
    defer box.deinit();
    return box.get(f64, "top") catch 0;
}

fn scrollTo(file: Object) void {
    file.call(void, "scrollIntoView", .{.{ .block = js.string("start") }}) catch {};
}

/// In the split view, a selection stays on the side it started on.
fn onPointer(args: []const js.Value) void {
    const code = closestTo(args, "code[data-side]") orelse return;
    defer code.deinit();
    const file = closest(code, file_selector) orelse return;
    defer file.deinit();
    const side = attribute(code, "data-side") orelse return;
    defer zx.allocator.free(side);
    file.call(void, "setAttribute", .{ js.string("data-pick"), js.string(side) }) catch {};
}

fn closestTo(args: []const js.Value, comptime selector: []const u8) ?Object {
    if (args.len == 0) return null;
    const event: Object = .{ .value = args[0] };
    const target = (event.get(?Object, "target") catch return null) orelse return null;
    defer target.deinit();
    return closest(target, selector);
}

/// Null as well for the document, which has no parents to look through.
fn closest(element: Object, comptime selector: []const u8) ?Object {
    return element.call(?Object, "closest", .{js.string(selector)}) catch null;
}

fn first(parent: ?Object, comptime selector: []const u8) ?Object {
    if (parent) |element| return element.call(?Object, "querySelector", .{js.string(selector)}) catch null;
    const document = js.global.get(Object, "document") catch return null;
    defer document.deinit();
    return document.call(?Object, "querySelector", .{js.string(selector)}) catch null;
}

fn attribute(element: Object, comptime name: []const u8) ?[]const u8 {
    return element.callAlloc(?js.String, zx.allocator, "getAttribute", .{js.string(name)}) catch null;
}

const All = struct {
    list: Object,
    len: usize,
    i: usize = 0,

    fn of(parent: ?Object, comptime selector: []const u8) ?All {
        const document = js.global.get(Object, "document") catch return null;
        defer document.deinit();
        const list = (parent orelse document).call(Object, "querySelectorAll", .{js.string(selector)}) catch return null;
        return .{ .list = list, .len = list.value.len() };
    }

    fn next(all: *All) ?Object {
        if (all.i == all.len) return null;
        defer all.i += 1;
        return .{ .value = all.list.value.at(all.i) };
    }

    fn deinit(all: All) void {
        all.list.deinit();
    }
};

test hasWord {
    try std.testing.expect(hasWord("12ab 34 ", "34"));
    try std.testing.expect(!hasWord("12ab 34 ", "12"));
}
