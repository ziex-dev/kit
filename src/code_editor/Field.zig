/// The editor of one `CodeEditor`, which takes the place of its textarea and keeps the text in it.
const Field = @This();

const std = @import("std");
const dom = @import("dom.zig");
const core = @import("core.zig");
const highlighter = @import("highlighter.zig");
const View = @import("View.zig");
const Buffer = @import("Buffer.zig");
const Element = dom.Element;
const gpa = dom.gpa;

pub const Settings = struct {
    // The language, unless `language` is set.
    path: []const u8,
    language: []const u8,
    label: []const u8,
    placeholder: []const u8,
    readonly: bool,
    line_numbers: bool,
    wrap: bool,

    fn dupe(settings: Settings) !Settings {
        var copy = settings;
        inline for (texts) |name| @field(copy, name) = "";
        errdefer copy.free();
        inline for (texts) |name| @field(copy, name) = try gpa.dupe(u8, @field(settings, name));
        return copy;
    }

    fn free(settings: Settings) void {
        inline for (texts) |name| gpa.free(@field(settings, name));
    }

    fn isSame(a: Settings, b: Settings) bool {
        inline for (texts) |name| if (!std.mem.eql(u8, @field(a, name), @field(b, name))) return false;
        return a.readonly == b.readonly and a.line_numbers == b.line_numbers and a.wrap == b.wrap;
    }

    fn languageOf(settings: Settings) *const core.Language {
        return core.Language.byId(settings.language) orelse .of(settings.path);
    }

    const texts = .{ "path", "language", "label", "placeholder" };
};

pub const Options = struct {
    onchange: ?*const fn (field: *Field) void = null,
    // After the editor is on the page, e.g. to give its buffer a language server.
    onready: ?*const fn (field: *Field) void = null,
    actions: []const View.Action = &.{},
    highlighter: ?View.Highlighter = highlighter.on_page,
};

id: []const u8,
// As last rendered.
given: []const u8,
settings: Settings,
options: Options,
// On the page, once it is there.
shown: ?Shown = null,
timer: dom.Timer(Field, update) = .{},
is_stale: bool = false,

const Shown = struct { host: Element, textarea: Element, view: *View, buffer: *Buffer };

var mounted: std.ArrayList(*Field) = .empty;
var sweeper: dom.Timer(std.ArrayList(*Field), closeGone) = .{};

pub fn find(id: []const u8) ?*Field {
    for (mounted.items) |field| if (std.mem.eql(u8, field.id, id)) return field;
    return null;
}

pub fn create(id: []const u8, value: []const u8, settings: Settings, options: Options) !*Field {
    const field = try gpa.create(Field);
    errdefer gpa.destroy(field);
    const own_id = try gpa.dupe(u8, id);
    errdefer gpa.free(own_id);
    const given = try gpa.dupe(u8, value);
    errdefer gpa.free(given);
    const own = try settings.dupe();
    errdefer own.free();
    field.* = .{ .id = own_id, .given = given, .settings = own, .options = options };
    try mounted.append(gpa, field);
    field.timer.start(field, 0);
    return field;
}

// The page follows after it has rendered.
pub fn configure(field: *Field, value: []const u8, settings: Settings) !void {
    if (!std.mem.eql(u8, field.given, value)) {
        const given = try gpa.dupe(u8, value);
        gpa.free(field.given);
        field.given = given;
        if (field.shown) |shown| shown.buffer.model.setText(given, .{ .undoable = true }) catch {};
    }
    if (field.settings.isSame(settings)) return;
    const own = try settings.dupe();
    field.settings.free();
    field.settings = own;
    field.is_stale = true;
    field.timer.start(field, 0);
}

pub fn text(field: *const Field) []const u8 {
    return if (field.shown) |shown| shown.buffer.model.text.all() else field.given;
}

// Closes those that are no longer on the page.
pub fn sweep() void {
    sweeper.start(&mounted, 0);
}

fn closeGone(list: *std.ArrayList(*Field)) void {
    var i = list.items.len;
    while (i > 0) {
        i -= 1;
        const shown = list.items[i].shown orelse continue;
        if (shown.host.object().get(bool, "isConnected") catch false) continue;
        list.swapRemove(i).destroy();
    }
}

fn destroy(field: *Field) void {
    field.timer.stop();
    field.hide();
    field.settings.free();
    gpa.free(field.given);
    gpa.free(field.id);
    gpa.destroy(field);
}

fn update(field: *Field) void {
    if (field.shown != null and !field.is_stale) return;
    field.show() catch |err| std.log.scoped(.code_editor).warn("{t}", .{err});
}

// Again for other settings, with the text as it is now.
fn show(field: *Field) !void {
    const now = try gpa.dupe(u8, field.text());
    defer gpa.free(now);
    field.hide();
    field.is_stale = false;
    const settings = field.settings;
    const textarea = byId(field.id) orelse return error.NoTextarea;
    errdefer textarea.deinit();
    const host: Element = .{ .h = (try textarea.object().get(js.Object, "nextElementSibling")).value };
    errdefer host.deinit();
    const language = settings.languageOf();
    const buffer = try Buffer.create(if (settings.path.len > 0) settings.path else field.id, now, language, .{
        .tab_size = language.tab_size,
        .read_only = settings.readonly,
    });
    errdefer buffer.destroy();
    buffer.watcher = .{ .ctx = field, .changed = onChange };
    const view = try View.mount(host.h, .{
        .ctx = field,
        .label = settings.label,
        .placeholder = settings.placeholder,
        .line_numbers = settings.line_numbers,
        .wrap = settings.wrap,
        .active_line = !settings.readonly,
        .grows = true,
        .actions = field.options.actions,
        .highlighter = field.options.highlighter,
    });
    view.show(buffer);
    field.shown = .{ .host = host, .textarea = textarea, .view = view, .buffer = buffer };
    if (field.options.onready) |call| call(field);
}

fn hide(field: *Field) void {
    const shown = field.shown orelse return;
    field.shown = null;
    shown.view.destroy();
    shown.buffer.destroy();
    shown.host.deinit();
    shown.textarea.deinit();
}

fn onChange(ctx: ?*anyopaque, buffer: *Buffer) void {
    const field: *Field = @ptrCast(@alignCast(ctx.?));
    const shown = field.shown orelse return;
    shown.textarea.set("value", buffer.model.text.all());
    if (field.options.onchange) |call| call(field);
}

fn byId(id: []const u8) ?Element {
    const document = dom.document();
    defer document.deinit();
    const found = document.call(?js.Object, "getElementById", .{id}) catch return null;
    return .{ .h = (found orelse return null).value };
}

const js = dom.js;
