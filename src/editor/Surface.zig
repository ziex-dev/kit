/// The text of an editor in the page: what is typed, pasted, dropped and clicked there.
/// The browser only types letters; every other change is one to the blocks, written back.
const Surface = @This();

gpa: Allocator,
id: []const u8,
options: Options,
settings: Settings,
// The `value` it was last given.
given: []const u8,
// What it says now.
current: []const u8 = "",
// As of the last `change` event.
told: []const u8 = "",
document: Document,
history: History,
shown: Shown = .{},
shown_arena: std.heap.ArenaAllocator,
page: ?Page = null,
// Where the selection was, for when the focus is in a box.
place: ?html.Selection = null,
// The picture clicked last.
picked: ?web.Element = null,
jobs: std.ArrayList(Job) = .empty,
is_editing_image: bool = false,
uploads: u32 = 0,
is_composing: bool = false,
is_pressed: bool = false,
is_plain_paste: bool = false,
is_erasing: bool = false,
// Closed with Escape, until there is no "/" any more.
is_menu_dismissed: bool = false,
is_telling: bool = false,
frame_wanted: bool = false,
// For the next frame: a new `value`, and a box whose input wants the focus.
is_given: bool = false,
is_box_new: bool = false,
// Waiting for a promise, which has to come back to something.
waiting: u32 = 0,
is_closed: bool = false,

pub const Options = struct {
    onchange: ?*const fn (*Surface) void = null,
    upload: ?*const fn (Image) ?[]const u8 = null,
    resolve: view.Resolve = view.identity,
    image: image_types.Options = .{},
};

pub const Settings = struct {
    placeholder: []const u8 = "",
    label: []const u8 = "",
    upload: []const u8 = "",
    tools: Tools = .{},
    toolbar: bool = true,
    readonly: bool = false,

    fn dupe(settings: Settings, gpa: Allocator) !Settings {
        var out = settings;
        out.placeholder = try gpa.dupe(u8, settings.placeholder);
        out.label = try gpa.dupe(u8, settings.label);
        out.upload = try gpa.dupe(u8, settings.upload);
        return out;
    }

    fn free(settings: Settings, gpa: Allocator) void {
        for ([_][]const u8{ settings.placeholder, settings.label, settings.upload }) |text| gpa.free(text);
    }
};

// Its elements, once they are there.
const Page = struct {
    frame: web.HtmlElement,
    root: web.HtmlElement,
    field: web.HtmlTextAreaElement,
    listeners: [listeners.len]js.Callback,

    fn deinit(page: Page) void {
        inline for (.{ page.frame, page.root, page.field }) |element| element.deinit();
    }
};

const Job = struct {
    // Of the placeholder in the text.
    number: u32 = 0,
    source: union(enum) { file: web.File, image: struct { element: web.HtmlImageElement, figure: web.Element } },

    fn deinit(job: Job) void {
        switch (job.source) {
            .file => |file| file.deinit(),
            .image => |image| {
                image.element.deinit();
                image.figure.deinit();
            },
        }
    }
};

var mounted: std.ArrayList(*Surface) = .empty;

pub fn find(id: []const u8) ?*Surface {
    for (mounted.items) |s| if (std.mem.eql(u8, s.id, id)) return s;
    return null;
}

pub fn create(gpa: Allocator, id: []const u8, value: []const u8, settings: Settings, options: Options) !*Surface {
    const s = try gpa.create(Surface);
    errdefer gpa.destroy(s);
    s.* = .{
        .gpa = gpa,
        .id = try gpa.dupe(u8, id),
        .options = options,
        .settings = try settings.dupe(gpa),
        .given = try gpa.dupe(u8, value),
        .document = .init(gpa),
        .history = .init(gpa),
        .shown_arena = .init(gpa),
    };
    try mounted.append(gpa, s);
    s.wantFrame();
    return s;
}

// New props. The page follows in the next frame, not while it is being rendered.
pub fn configure(s: *Surface, value: []const u8, settings: Settings) !void {
    if (!std.mem.eql(u8, s.given, value)) {
        const is_new = !std.mem.eql(u8, s.current, value);
        s.gpa.free(s.given);
        s.given = try s.gpa.dupe(u8, value);
        if (is_new and s.page != null) {
            s.is_given = true;
            s.wantFrame();
        }
    }
    if (std.meta.eql(s.settings.tools, settings.tools) and s.settings.toolbar == settings.toolbar and s.settings.readonly == settings.readonly and
        std.mem.eql(u8, s.settings.placeholder, settings.placeholder) and std.mem.eql(u8, s.settings.label, settings.label) and std.mem.eql(u8, s.settings.upload, settings.upload)) return;
    const old = s.settings;
    s.settings = try settings.dupe(s.gpa);
    old.free(s.gpa);
    s.wantFrame();
}

fn log(err: anyerror) void {
    std.log.scoped(.editor).warn("{t}", .{err});
}

fn wantFrame(s: *Surface) void {
    if (s.frame_wanted) return;
    s.frame_wanted = true;
    _ = web.window().requestAnimationFrame(.bind(s, onFrame, .{ .once = true }));
}

fn onFrame(s: *Surface, _: []const js.Value) void {
    s.frame_wanted = false;
    if (s.is_closed) return s.destroy();
    if (s.page == null) s.mount() catch |err| return log(err);
    if (s.is_composing) return;
    s.applySettings();
    if (s.is_given) s.setMarkdown(s.given) catch |err| log(err);
    s.is_given = false;
    s.look(.moved) catch |err| log(err);
    if (s.is_box_new) s.focusBox();
    s.is_box_new = false;
    if (s.shown.menu != null) s.revealOption();
}

const listeners = .{
    .{ .root, "beforeinput", onBeforeInput },
    .{ .root, "input", onInput },
    .{ .root, "compositionstart", onCompose },
    .{ .root, "compositionend", onComposed },
    .{ .root, "keydown", onKey },
    .{ .root, "copy", onCopy },
    .{ .root, "cut", onCut },
    .{ .root, "paste", onPaste },
    .{ .root, "drop", onDrop },
    .{ .root, "pointerdown", onPress },
    .{ .root, "click", onClick },
    .{ .root, "dblclick", onDoubleClick },
    .{ .root, "focus", onFocus },
    .{ .root, "blur", onBlur },
    .{ .document, "pointerup", onRelease },
    .{ .document, "selectionchange", onSelection },
};

fn mount(s: *Surface) !void {
    const document = web.document();
    defer document.deinit();
    var name: [256]u8 = undefined;
    const frame = document.getElementById(try std.fmt.bufPrint(&name, "{s}-editor", .{s.id})) orelse return error.NotInPage;
    const host = frame.querySelector("[data-part=text]") orelse return error.NotInPage;
    defer host.deinit();
    const field = frame.querySelector("textarea") orelse return error.NotInPage;
    const root = document.createElement("div", null).as(web.HtmlElement);
    root.setClassName(css.class("prose markdown editor-text"));
    root.setAttribute("role", "textbox");
    root.setAttribute("aria-multiline", "true");
    root.setAttribute("spellcheck", "true");
    host.replaceChildren(.{});
    // Another editor may have been here, before the `id` changed.
    sweep();
    _ = host.appendChild(root);

    var page: Page = .{ .frame = frame.as(web.HtmlElement), .root = root, .field = field.as(web.HtmlTextAreaElement), .listeners = undefined };
    inline for (listeners, &page.listeners) |listener, *callback| {
        callback.* = .bind(s, listener[2], .{});
        const target = if (listener[0] == .root) root.as(web.EventTarget) else document.as(web.EventTarget);
        target.addEventListener(listener[1], callback.*, null);
    }
    s.page = page;
    s.shown.is_apple = isApple();
    s.applySettings();
    try s.setMarkdown(s.given);
    s.shown.is_ready = true;
    zx.client.rerender();
}

fn isApple() bool {
    const navigator = js.global.get(js.Object, "navigator") catch return false;
    defer navigator.deinit();
    var buffer: [64]u8 = undefined;
    var fixed: std.heap.FixedBufferAllocator = .init(&buffer);
    const platform = navigator.getAlloc(js.String, fixed.allocator(), "platform") catch return false;
    return std.mem.startsWith(u8, platform, "Mac") or std.mem.startsWith(u8, platform, "iP");
}

fn applySettings(s: *Surface) void {
    const root = s.page.?.root;
    root.setAttribute("contenteditable", if (s.settings.readonly) "false" else "true");
    root.setAttribute("aria-readonly", if (s.settings.readonly) "true" else "false");
    root.setAttribute("aria-label", if (s.settings.label.len > 0) s.settings.label else "Text");
    root.setAttribute("data-placeholder", s.settings.placeholder);
    // A text you can only read still has to be reachable to scroll and copy it.
    root.setAttribute("tabindex", "0");
}

// Drops the editors whose elements are gone. Called when a component leaves the page, a frame later.
pub fn sweep() void {
    if (!sweep_wanted) _ = web.window().requestAnimationFrame(.fromFn(onSweep, .{ .once = true }));
    sweep_wanted = true;
}

var sweep_wanted: bool = false;

fn onSweep(_: []const js.Value) void {
    sweep_wanted = false;
    var i: usize = 0;
    while (i < mounted.items.len) {
        const s = mounted.items[i];
        if (if (s.page) |page| page.root.isConnected() else true) i += 1 else s.close();
    }
}

fn close(s: *Surface) void {
    for (mounted.items, 0..) |one, i| if (one == s) {
        _ = mounted.orderedRemove(i);
        break;
    };
    s.is_closed = true;
    if (s.page) |page| {
        const document = web.document();
        defer document.deinit();
        inline for (listeners, page.listeners) |listener, callback| {
            if (listener[0] == .document) document.removeEventListener(listener[1], callback, null);
            callback.release();
        }
    }
    s.destroy();
}

fn destroy(s: *Surface) void {
    if (s.waiting > 0 or s.frame_wanted or s.is_editing_image) return;
    const gpa = s.gpa;
    if (s.page) |page| page.deinit();
    if (s.picked) |figure| figure.deinit();
    if (s.place) |place| place.free(gpa);
    for (s.jobs.items) |job| job.deinit();
    s.jobs.deinit(gpa);
    s.document.deinit();
    s.history.deinit();
    s.shown_arena.deinit();
    s.settings.free(gpa);
    for ([_][]const u8{ s.id, s.given, s.current, s.told }) |text| gpa.free(text);
    gpa.destroy(s);
}

// What it says, until the next change.
pub fn markdown(s: *const Surface) []const u8 {
    return s.current;
}

// Starts over with another text, which nothing before it can be undone to.
pub fn setMarkdown(s: *Surface, text: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    s.history.clear();
    try s.show(arena.allocator(), text);
    try setText(s.gpa, &s.told, s.current);
}

fn show(s: *Surface, arena: Allocator, text: []const u8) !void {
    const page = s.page orelse return error.NotInPage;
    s.pick(null);
    if (s.place) |place| place.free(s.gpa);
    s.place = null;
    var doc: Doc = .{ .arena = arena, .blocks = try s.document.load(arena, text) };
    try s.end(&doc);
    const root = try view.write(arena, doc.blocks.items, .{ .resolve = s.options.resolve });
    page.root.setInnerHtml(js.string(try writeAll(arena, root.children.items)));
    try s.settle(arena, &doc, .step);
}

fn setText(gpa: Allocator, to: *[]const u8, text: []const u8) !void {
    const copy = try gpa.dupe(u8, text);
    gpa.free(to.*);
    to.* = copy;
}

pub fn focus(s: *Surface) void {
    const page = s.page orelse return;
    if (s.shown.is_source) return page.field.focus(null);
    page.root.focus(.{ .preventScroll = true });
}

const Read = struct { doc: Doc, nodes: []const []const u8 };

// The page as blocks, with the selection in them.
fn read(s: *Surface, arena: Allocator) !Read {
    const root = try html.parse(arena, try s.markup(arena));
    const nodes = try arena.alloc([]const u8, root.children.items.len);
    for (root.children.items, nodes) |node, *out| out.* = try writeAll(arena, &.{node});
    if (try dom.selectionIn(arena, s.page.?.root.as(web.Element)) orelse s.place) |place| try html.mark(arena, root, place);
    return .{ .doc = .{ .arena = arena, .blocks = try view.read(arena, root, .own) }, .nodes = nodes };
}

fn markup(s: *Surface, arena: Allocator) ![]const u8 {
    const value = s.page.?.root.innerHtml();
    defer value.deinit();
    const all = try value.string(arena);
    // Only for show.
    const without = try std.mem.replaceOwned(u8, arena, all, " class=\"is-picked\"", "");
    return std.mem.replaceOwned(u8, arena, without, " class=\"\"", "");
}

fn writeAll(arena: Allocator, nodes: []const *html.Node) ![]const u8 {
    var out: std.Io.Writer.Allocating = .init(arena);
    html.writeAll(&out.writer, nodes) catch return error.OutOfMemory;
    return out.written();
}

// Somewhere to go on writing, below anything that isn't text.
fn end(_: *Surface, doc: *Doc) !void {
    const list = doc.blocks.items;
    if (list.len == 0 or !list[list.len - 1].hasText()) try doc.blocks.append(doc.arena, .{});
}

// Puts changed blocks in the page. The others keep their elements, so pictures don't flicker.
fn put(s: *Surface, was: Read, doc: *Doc, how: How) !void {
    try s.end(doc);
    const page = s.page.?;
    const root = try view.write(doc.arena, doc.blocks.items, .{ .resolve = s.options.resolve });
    const place = try html.selectionOf(doc.arena, root);
    var nodes: std.ArrayList([]const u8) = .empty;
    for (root.children.items) |node| if (node.tag[0] != '#') try nodes.append(doc.arena, try writeAll(doc.arena, &.{node}));
    const old = was.nodes;
    const new = nodes.items;
    var same: usize = 0;
    while (same < old.len and same < new.len and std.mem.eql(u8, old[same], new[same])) same += 1;
    var below: usize = 0;
    while (below < old.len - same and below < new.len - same and std.mem.eql(u8, old[old.len - 1 - below], new[new.len - 1 - below])) below += 1;

    const children = page.root.childNodes();
    defer children.deinit();
    const changed = try std.mem.concat(doc.arena, u8, new[same .. new.len - below]);
    if (children.length() != old.len or (old.len > 0 and same == 0 and below == 0)) {
        page.root.setInnerHtml(js.string(try std.mem.concat(doc.arena, u8, new)));
    } else {
        for (0..old.len - same - below) |_| {
            const child = children.item(@intCast(same)) orelse break;
            defer child.deinit();
            page.root.removeChild(child).deinit();
        }
        const next = children.item(@intCast(same));
        defer if (next) |node| node.deinit();
        if (next) |node| node.as(web.Element).insertAdjacentHtml("beforebegin", js.string(changed)) else page.root.insertAdjacentHtml("beforeend", js.string(changed));
    }
    if (place) |one| {
        s.focus();
        dom.select(page.root.as(web.Element), one);
        s.reveal();
    }
    try s.settle(doc.arena, doc, how);
}

// Browsers only follow the caret where they moved it themselves.
fn reveal(s: *Surface) void {
    const element = dom.around(s.page.?.root.as(web.Element), "p, h1, h2, h3, h4, h5, h6, li, blockquote, pre") orelse return;
    defer element.deinit();
    const box = dom.boxOf(element);
    const height: f64 = @floatFromInt(web.window().innerHeight());
    if (box.height > height / 2 or (box.y >= 0 and box.y + box.height <= height)) return;
    element.scrollIntoView(.{ .block = js.string("nearest") }).deinit();
}

const How = enum { typing, step };

// After any change to the page.
fn settle(s: *Surface, arena: Allocator, doc: *const Doc, how: How) !void {
    const place = try dom.selectionIn(arena, s.page.?.root.as(web.Element));
    if (place) |one| try s.keep(one);
    try s.history.record(try s.markup(arena), s.place, if (how == .typing) .typing else .step, now());
    try s.tell(arena, doc);
    try s.lookAt(doc, if (how == .typing) .typed else .moved);
}

fn now() f64 {
    const performance = web.window().performance();
    defer performance.deinit();
    return performance.now();
}

fn keep(s: *Surface, place: html.Selection) !void {
    const copy = try place.dupe(s.gpa);
    if (s.place) |old| old.free(s.gpa);
    s.place = copy;
}

fn tell(s: *Surface, arena: Allocator, doc: *const Doc) !void {
    const page = s.page.?;
    const list = doc.blocks.items;
    const is_empty = list.len == 0 or (list.len == 1 and list[0].kind == .paragraph and list[0].isEmpty());
    const classes = page.root.classList();
    defer classes.deinit();
    _ = classes.toggle("is-empty", is_empty);
    const saved = try s.document.save(arena, list);
    if (std.mem.eql(u8, saved, s.current)) return;
    try setText(s.gpa, &s.current, saved);
    page.field.setValue(saved);
    if (s.shown.is_ready) s.notify();
}

fn notify(s: *Surface) void {
    s.dispatch("input");
    if (s.options.onchange) |onchange| onchange(s);
}

// As an element of a form would, so a handler around it hears of it.
fn dispatch(s: *Surface, comptime name: []const u8) void {
    s.is_telling = true;
    defer s.is_telling = false;
    const event = web.Event.new(name, .{ .bubbles = true });
    defer event.deinit();
    _ = s.page.?.field.dispatchEvent(event);
}

// One change to the blocks. False when there was nothing to do.
fn change(s: *Surface, comptime op: anytype, args: anytype) bool {
    return s.tryChange(op, args) catch |err| {
        log(err);
        return false;
    };
}

fn tryChange(s: *Surface, comptime op: anytype, args: anytype) !bool {
    if (s.settings.readonly or s.page == null) return false;
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    const was = try s.read(arena.allocator());
    var doc = was.doc;
    const did = try @call(.auto, op, .{&doc} ++ args);
    if (!did) return false;
    try s.put(was, &doc, .step);
    return true;
}

// Looks at the text again, for the toolbar and the rest around it.
fn look(s: *Surface, cause: Cause) !void {
    if (s.page == null or s.shown.is_source) return;
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    const was = try s.read(arena.allocator());
    if (try dom.selectionIn(arena.allocator(), s.page.?.root.as(web.Element))) |place| try s.keep(place);
    try s.lookAt(&was.doc, cause);
}

const Cause = enum { typed, moved };

fn lookAt(s: *Surface, doc: *const Doc, cause: Cause) !void {
    var next = s.shown;
    if (edit.statusOf(doc)) |status| next.status = status;
    next.can_undo = s.history.canUndo();
    next.can_redo = s.history.canRedo();
    const has_focus = s.hasFocus() and !s.settings.readonly;
    next.menu = if (has_focus) s.menuFor(doc, cause) else null;
    next.name_at = if (has_focus) s.nameAt(next.status) else null;
    if (!next.box.isEdit()) {
        // Its buttons can have the focus too.
        if (has_focus or next.box == .none or !s.isBoxFocused()) next.box = s.boxFor(has_focus, next.status);
        if (next.menu != null) next.box = .none;
    }
    if (next.box != .none and !next.box.isEdit()) next.box_at = s.boxAt(next.box);
    try s.setShown(next);
}

fn setShown(s: *Surface, next: Shown) !void {
    if (next.isSame(s.shown)) return;
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    errdefer arena.deinit();
    s.shown = try next.dupe(arena.allocator());
    s.shown_arena.deinit();
    s.shown_arena = arena;
    if (s.page) |page| {
        // The menu is read out while the focus stays in the text.
        if (s.shown.menu) |menu| {
            var name: [280]u8 = undefined;
            page.root.setAttribute("aria-controls", std.fmt.bufPrint(&name, "{s}-menu", .{s.id}) catch "");
            page.root.setAttribute("aria-activedescendant", std.fmt.bufPrint(&name, "{s}-menu-{d}", .{ s.id, menu.active }) catch "");
        } else {
            page.root.removeAttribute("aria-controls");
            page.root.removeAttribute("aria-activedescendant");
        }
    }
    if (s.shown.is_ready) zx.client.rerender();
}

fn hasFocus(s: *Surface) bool {
    const document = web.document();
    defer document.deinit();
    const active = document.activeElement() orelse return false;
    defer active.deinit();
    return active.isSameNode(s.page.?.root);
}

fn isBoxFocused(s: *Surface) bool {
    const focused = s.page.?.frame.querySelector("[data-part=box] :focus") orelse return false;
    focused.deinit();
    return true;
}

fn menuFor(s: *Surface, doc: *const Doc, cause: Cause) ?Shown.Menu {
    const query = edit.slashOf(doc) orelse {
        s.is_menu_dismissed = false;
        return null;
    };
    const open = s.shown.menu;
    if (s.is_menu_dismissed or (cause == .moved and open == null)) return null;
    if (commands.find(query, s.tools()).len == 0) return null;
    const active = if (open) |menu| if (std.mem.eql(u8, menu.query, query)) menu.active else 0 else 0;
    const at = if (open) |menu| menu.at else s.menuAt() orelse return null;
    return .{ .query = query, .active = active, .at = at };
}

pub fn tools(s: *const Surface) Tools {
    return s.settings.tools;
}

const menu_height = 320;

fn menuAt(s: *Surface) ?Shown.Place {
    const box = dom.selectedBox() orelse around: {
        const element = dom.around(s.page.?.root.as(web.Element), "p, h1, h2, h3, h4, h5, h6, li, blockquote") orelse return null;
        defer element.deinit();
        break :around dom.boxOf(element);
    };
    const height: f64 = @floatFromInt(web.window().innerHeight());
    const is_above = box.y + box.height + menu_height > height and box.y > menu_height;
    return s.placeOf(box.x, if (is_above) box.y - 6 else box.y + box.height + 6, is_above);
}

fn placeOf(s: *Surface, x: f64, y: f64, is_above: bool) Shown.Place {
    const frame = dom.boxOf(s.page.?.frame);
    return .{ .left = @intFromFloat(@round(@max(0, x - frame.x))), .top = @intFromFloat(@round(y - frame.y)), .is_above = is_above };
}

fn nameAt(s: *Surface, status: edit.Status) ?Shown.Place {
    if (status.is_range or (status.tag != .code and status.tag != .callout)) return null;
    const element = dom.around(s.page.?.root.as(web.Element), "pre, blockquote") orelse return null;
    defer element.deinit();
    const box = dom.boxOf(element);
    return s.placeOf(box.x + box.width - 8, box.y + 8, false);
}

fn boxFor(s: *Surface, has_focus: bool, status: edit.Status) Shown.Box {
    if (s.picked) |figure| if (figure.isConnected()) return .image;
    if (!has_focus or s.is_pressed) return .none;
    if (!status.is_range) return if (status.link.len > 0 and s.settings.tools.link) .link else .none;
    const has_marks = status.tag != .code and status.tag != .raw and status.tag != .image and status.tag != .divider;
    return if (has_marks and !s.settings.toolbar) .text else .none;
}

fn boxAt(s: *Surface, box: Shown.Box) Shown.Place {
    if (box == .image) {
        const image = dom.boxOf(s.picked.?);
        return s.placeOf(image.x, image.y + image.height + 6, false);
    }
    const found = if (box == .link) link: {
        const element = dom.around(s.page.?.root.as(web.Element), "a") orelse break :link dom.selectedBox();
        defer element.deinit();
        break :link dom.boxOf(element);
    } else dom.selectedBox();
    const at = found orelse return s.shown.box_at;
    const is_above = box == .text and at.y > 60;
    return s.placeOf(at.x, if (is_above) at.y - 6 else at.y + at.height + 6, is_above);
}

// Does what a button or an entry of the menu says.
pub fn run(s: *Surface, command: Command) void {
    if (s.page == null) return;
    if (command == .source) return s.toggleSource() catch |err| log(err);
    if (s.settings.readonly or s.shown.is_source) return;
    if (command.mark()) |mark| {
        _ = s.change(edit.toggleMark, .{mark});
        return;
    }
    if (command.style()) |style| {
        _ = s.change(edit.setStyle, .{style});
        return;
    }
    switch (command) {
        .undo => s.restore(s.history.undo()),
        .redo => s.restore(s.history.redo()),
        .indent => _ = s.change(edit.indent, .{.in}),
        .outdent => _ = s.change(edit.indent, .{.out}),
        .divider => _ = s.change(edit.insertBlock, .{.divider}),
        .link => s.openBox(.link_edit),
        .image => if (s.canUpload()) s.pickFiles() else s.openBox(.image_add),
        else => {},
    }
}

fn canUpload(s: *const Surface) bool {
    return s.options.upload != null or s.settings.upload.len > 0;
}

fn restore(s: *Surface, state: ?History.State) void {
    s.tryRestore(state orelse return) catch |err| log(err);
}

fn tryRestore(s: *Surface, state: History.State) !void {
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    const page = s.page.?;
    s.pick(null);
    page.root.setInnerHtml(js.string(state.html));
    if (state.selection) |place| {
        s.focus();
        dom.select(page.root.as(web.Element), place);
        try s.keep(place);
        s.reveal();
    }
    const doc = (try s.read(arena.allocator())).doc;
    try s.tell(arena.allocator(), &doc);
    try s.lookAt(&doc, .moved);
}

fn toggleSource(s: *Surface) !void {
    const page = s.page.?;
    var next = s.shown;
    next.is_source = !next.is_source;
    next.menu = null;
    next.box = .none;
    next.name_at = null;
    s.pick(null);
    if (next.is_source) {
        try s.setShown(next);
        // It is hidden until the page has been rendered.
        page.field.setHidden(false);
        return page.field.focus(null);
    }
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    const doc = (try s.read(arena.allocator())).doc;
    try s.setShown(next);
    // One step back leads to the text as it was before.
    if (!std.mem.eql(u8, try s.document.save(arena.allocator(), doc.blocks.items), s.current)) {
        const given = try arena.allocator().dupe(u8, s.current);
        try s.show(arena.allocator(), given);
    }
    s.focus();
}

// Typed in the Markdown view.
pub fn onSource(s: *Surface) void {
    if (s.is_telling or !s.shown.is_source) return;
    const value = s.page.?.field.value(s.gpa) catch return;
    s.gpa.free(s.current);
    s.current = value;
    if (s.options.onchange) |onchange| onchange(s);
}

pub fn openBox(s: *Surface, box: Shown.Box) void {
    var next = s.shown;
    next.box = box;
    next.menu = null;
    if (dom.selectedBox()) |at| {
        next.box_at = s.placeOf(at.x, at.y + at.height + 6, false);
    } else if (s.menuAt()) |at| next.box_at = .{ .left = at.left, .top = at.top };
    s.setShown(next) catch |err| return log(err);
    // Its input is there after the next render.
    s.is_box_new = true;
    s.wantFrame();
}

fn focusBox(s: *Surface) void {
    const input = s.page.?.frame.querySelector("[data-part=address]") orelse return;
    defer input.deinit();
    input.as(web.HtmlInputElement).focus(.{ .preventScroll = true });
    input.as(web.HtmlInputElement).select();
}

pub fn closeBox(s: *Surface) void {
    var next = s.shown;
    next.box = .none;
    s.pick(null);
    s.setShown(next) catch |err| log(err);
    s.focusBack();
}

// To the text, with the selection it had.
fn focusBack(s: *Surface) void {
    const page = s.page orelse return;
    s.focus();
    if (s.place) |place| dom.select(page.root.as(web.Element), place);
}

// What was typed in the box: the address of a link or a picture.
pub fn submitBox(s: *Surface, address: []const u8) void {
    const box = s.shown.box;
    s.shown.box = .none;
    const trimmed = std.mem.trim(u8, address, " \t\n");
    s.focusBack();
    var with_scheme: [2048]u8 = undefined;
    const full = withScheme(&with_scheme, trimmed);
    const did = switch (box) {
        .link_edit => s.change(edit.setLink, .{full}),
        .image_add => trimmed.len > 0 and s.change(insertImage, .{full}),
        else => false,
    };
    if (!did or s.shown.box == .none) zx.client.rerender();
}

// "ziex.dev" is meant as a site, not as a page of this one.
fn withScheme(buffer: []u8, address: []const u8) []const u8 {
    const host = address[0 .. std.mem.findAny(u8, address, "/?#") orelse address.len];
    const is_host = std.mem.findScalar(u8, host, '.') != null and host[0] != '.' and std.mem.findAny(u8, host, " :@") == null;
    if (std.mem.findScalar(u8, host, '@') != null and std.mem.findScalar(u8, host, ':') == null) return std.fmt.bufPrint(buffer, "mailto:{s}", .{address}) catch address;
    return if (is_host) std.fmt.bufPrint(buffer, "https://{s}", .{address}) catch address else address;
}

fn insertImage(doc: *Doc, address: []const u8) !bool {
    return edit.insertBlock(doc, .{ .image = .{ .target = try model.targetOf(doc.arena, address) } });
}

pub fn unlink(s: *Surface) void {
    s.focusBack();
    _ = s.change(edit.setLink, .{""});
}

pub fn openLink(s: *Surface) void {
    const address = model.addressOf(s.shown.status.link);
    if (!isSafe(address)) return;
    web.window().open(address, "_blank", "noopener").deinit();
}

// The language of the code or the name of the callout.
pub fn rename(s: *Surface, name: []const u8) void {
    s.focusBack();
    _ = s.change(edit.rename, .{name});
}

pub fn setStyle(s: *Surface, style: edit.Style) void {
    s.focusBack();
    if (s.shown.status.style == style) return;
    _ = s.change(edit.setStyle, .{style});
}

pub fn choose(s: *Surface, command: Command) void {
    if (command == .image or command == .link) {
        _ = s.change(dropSlash, .{});
        return s.run(command);
    }
    _ = s.change(chosen, .{command});
}

fn dropSlash(doc: *Doc) !bool {
    return edit.dropSlash(doc);
}

// One step to undo, not two.
fn chosen(doc: *Doc, command: Command) !bool {
    _ = edit.dropSlash(doc);
    if (command.style()) |style| {
        _ = try edit.setStyle(doc, style);
    } else if (command == .divider) _ = try edit.insertBlock(doc, .divider);
    return true;
}

pub fn submitTyped(s: *Surface) void {
    const input = s.page.?.frame.querySelector("[data-part=address]") orelse return;
    defer input.deinit();
    const address = input.as(web.HtmlInputElement).value(s.gpa) catch return;
    defer s.gpa.free(address);
    s.submitBox(address);
}

// The focus, from one part of the toolbar to another.
pub fn moveTool(s: *Surface, toolbar: js.Object, to: enum { back, on, first, last }) void {
    const all = (web.Element{ .h = toolbar.value }).querySelectorAll("button, select");
    defer all.deinit();
    const count = all.length();
    if (count == 0) return;
    const document = web.document();
    defer document.deinit();
    const active = document.activeElement() orelse return;
    defer active.deinit();
    const at: u32 = for (0..count) |i| {
        const one = all.item(@intCast(i)) orelse continue;
        defer one.deinit();
        if (one.isSameNode(active)) break @intCast(i);
    } else 0;
    const next = all.item(switch (to) {
        .back => (at + count - 1) % count,
        .on => (at + 1) % count,
        .first => 0,
        .last => count - 1,
    }) orelse return;
    defer next.deinit();
    next.as(web.HtmlElement).focus(null);
    var buffer: [16]u8 = undefined;
    var fixed: std.heap.FixedBufferAllocator = .init(&buffer);
    const tool = (next.as(web.Element).getAttribute(fixed.allocator(), "data-tool") catch null) orelse return;
    var shown = s.shown;
    shown.tool = std.fmt.parseInt(usize, tool, 10) catch return;
    s.setShown(shown) catch |err| log(err);
}

fn setNote(s: *Surface, comptime note: []const u8) void {
    var next = s.shown;
    next.note = note;
    s.setShown(next) catch |err| log(err);
}

fn onBeforeInput(s: *Surface, args: []const js.Value) void {
    const event: web.InputEvent = .{ .h = args[0] };
    if (s.place != null and !s.is_composing) s.history.move(s.place) catch {};
    if (event.isComposing()) return;
    var buffer: [64]u8 = undefined;
    var fixed: std.heap.FixedBufferAllocator = .init(&buffer);
    const Type = enum {
        insertParagraph,
        insertLineBreak,
        insertText,
        deleteContentBackward,
        deleteWordBackward,
        deleteSoftLineBackward,
        deleteHardLineBackward,
        deleteContentForward,
        deleteWordForward,
        deleteSoftLineForward,
        deleteHardLineForward,
        formatBold,
        formatItalic,
        formatUnderline,
        formatStrikeThrough,
        historyUndo,
        historyRedo,
    };
    const kind = std.meta.stringToEnum(Type, event.inputType(fixed.allocator()) catch return) orelse return;
    const is_done = switch (kind) {
        .insertParagraph => s.change(enter, .{}),
        .insertLineBreak => s.change(edit.breakLine, .{}),
        // The browser would join the blocks in its own way.
        .insertText => insert: {
            const typed = (event.data(s.gpa) catch null) orelse break :insert false;
            defer s.gpa.free(typed);
            break :insert s.change(replaceBlocks, .{typed});
        },
        .deleteContentBackward, .deleteWordBackward, .deleteSoftLineBackward, .deleteHardLineBackward => s.erase(.before),
        .deleteContentForward, .deleteWordForward, .deleteSoftLineForward, .deleteHardLineForward => s.erase(.after),
        .formatBold => run: {
            s.run(.bold);
            break :run true;
        },
        .formatItalic => run: {
            s.run(.italic);
            break :run true;
        },
        .formatStrikeThrough => run: {
            s.run(.strike);
            break :run true;
        },
        .formatUnderline => true,
        .historyUndo => run: {
            s.run(.undo);
            break :run true;
        },
        .historyRedo => run: {
            s.run(.redo);
            break :run true;
        },
    };
    if (is_done) event.preventDefault();
}

fn enter(doc: *Doc) !bool {
    return try edit.applyFence(doc) or try edit.split(doc);
}

fn replaceBlocks(doc: *Doc, typed: []const u8) !bool {
    const at = doc.selection() orelse return false;
    if (at.from.block == at.to.block) return false;
    return edit.insertText(doc, typed);
}

// True when it is done here, and not by the browser.
fn erase(s: *Surface, side: enum { before, after }) bool {
    return s.tryErase(side == .before) catch |err| {
        log(err);
        return false;
    };
}

fn tryErase(s: *Surface, is_before: bool) !bool {
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    const was = try s.read(arena.allocator());
    var doc = was.doc;
    if (s.is_erasing) return false;
    const at = doc.selection() orelse return false;
    // Within one block, the browser can.
    if (at.from.block == at.to.block and !std.meta.eql(at.from, at.to)) return false;
    switch (if (is_before) try edit.joinBefore(&doc) else try edit.joinAfter(&doc)) {
        .yes => try s.put(was, &doc, .step),
        .picture => s.pickNear(is_before),
        .no => {
            // It would take the character that only holds the caret, and seem to do nothing.
            if (std.mem.find(u8, try s.markup(arena.allocator()), view.holder) == null) return false;
            try s.put(was, &doc, .typing);
            const document = web.document();
            defer document.deinit();
            s.is_erasing = true;
            defer s.is_erasing = false;
            _ = document.execCommand(if (is_before) "delete" else "forwardDelete", false, null);
        },
    }
    return true;
}

fn onInput(s: *Surface, args: []const js.Value) void {
    const event: web.InputEvent = .{ .h = args[0] };
    if (s.is_composing or event.isComposing()) return;
    s.afterTyping() catch |err| log(err);
}

fn afterTyping(s: *Surface) !void {
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    const was = try s.read(arena.allocator());
    var doc = was.doc;
    // What was typed is a step of its own, so undo brings back the characters.
    if (std.mem.findAny(u8, "*_~` ).-", lastTyped(&doc)) != null) {
        const place = try dom.selectionIn(arena.allocator(), s.page.?.root.as(web.Element));
        try s.history.record(try s.markup(arena.allocator()), place, .typing, now());
        if (try edit.applyTyped(&doc, s.tools()) != .nothing) return s.put(was, &doc, .step);
    }
    if (isTidy(was.nodes)) return s.settle(arena.allocator(), &doc, .typing);
    try s.put(was, &doc, .typing);
}

fn lastTyped(doc: *const Doc) []const u8 {
    const at = (doc.selection() orelse return "\x00").from;
    if (at.span == 0) return "\x00";
    const before = doc.blocks.items[at.block].spans.items[at.span - 1].text;
    return if (before.len > 0) before[before.len - 1 ..] else "\x00";
}

// Browsers leave text outside of any block, and `<div>`s.
fn isTidy(nodes: []const []const u8) bool {
    for (nodes) |node| {
        for ([_][]const u8{ "<p", "<h", "<ul", "<ol", "<blockquote", "<pre", "<figure" }) |tag| {
            if (std.mem.startsWith(u8, node, tag)) break;
        } else return false;
        if (std.mem.find(u8, node, "<div") != null or std.mem.find(u8, node, " style=") != null or std.mem.find(u8, node, "<font") != null) return false;
    }
    return nodes.len > 0;
}

fn onCompose(s: *Surface, _: []const js.Value) void {
    // Nothing may change below an input method, so this comes first.
    _ = s.change(replaceBlocks, .{""});
    s.is_composing = true;
}

fn onComposed(s: *Surface, _: []const js.Value) void {
    s.is_composing = false;
    s.afterTyping() catch |err| log(err);
}

fn onKey(s: *Surface, args: []const js.Value) void {
    const event: web.KeyboardEvent = .{ .h = args[0] };
    // A key of an input method, also in Safari, which says so only with 229.
    if (s.is_composing or event.isComposing() or event.keyCode() == 229) return;
    var buffer: [128]u8 = undefined;
    var fixed: std.heap.FixedBufferAllocator = .init(&buffer);
    const name = event.key(fixed.allocator()) catch return;
    const code = event.code(fixed.allocator()) catch return;
    if (s.onAnyKey(event, name, code)) event.preventDefault();
}

const Key = enum { ArrowDown, ArrowUp, Enter, Tab, Escape, Backspace, Delete, F10, other };

fn onAnyKey(s: *Surface, event: web.KeyboardEvent, name: []const u8, code: []const u8) bool {
    if (s.settings.readonly) return false;
    const key = std.meta.stringToEnum(Key, name) orelse .other;
    const shift = event.shiftKey();
    const alt = event.altKey();
    const control = if (s.shown.is_apple) event.metaKey() else event.ctrlKey() and !event.getModifierState("AltGraph");
    s.is_plain_paste = control and shift and std.ascii.eqlIgnoreCase(name, "v");

    if (s.picked != null) switch (key) {
        .Backspace, .Delete => {
            s.deletePicked();
            return true;
        },
        .Enter => {
            s.editPicked();
            return true;
        },
        .Escape => {
            s.closeBox();
            return true;
        },
        else => if (!event.metaKey() and !event.ctrlKey() and !std.mem.eql(u8, name, "Shift")) s.pick(null),
    };

    if (s.shown.menu) |menu| {
        const found = commands.find(menu.query, s.tools());
        switch (key) {
            .ArrowDown, .ArrowUp => {
                var next = s.shown;
                next.menu.?.active = (menu.active + if (key == .ArrowDown) 1 else found.len - 1) % found.len;
                s.setShown(next) catch |err| log(err);
                s.wantFrame();
                return true;
            },
            .Enter, .Tab => {
                s.choose(found.items[@min(menu.active, found.len - 1)]);
                return true;
            },
            .Escape => {
                s.is_menu_dismissed = true;
                var next = s.shown;
                next.menu = null;
                s.setShown(next) catch |err| log(err);
                return true;
            },
            else => {},
        }
    }

    if (control) {
        if (key == .Enter) return s.change(edit.leave, .{});
        const command = commands.commandOf(code, name, shift, alt) orelse return false;
        // On a Mac, ⌘Y belongs to the browser.
        if (command == .redo and !shift and s.shown.is_apple) return false;
        if (s.settings.tools.has(command)) s.run(command);
        return true;
    }
    switch (key) {
        // Elsewhere it goes on to the next element, as everywhere in the page.
        .Tab => switch (s.shown.status.tag) {
            .item, .code, .raw => {
                s.run(if (shift) .outdent else .indent);
                return true;
            },
            else => return false,
        },
        .Escape => return s.shown.status.tag == .code and s.change(edit.leave, .{}),
        .F10 => return alt and s.focusTools(),
        else => return false,
    }
}

fn revealOption(s: *Surface) void {
    const option = s.page.?.frame.querySelector("[role=option][aria-selected=true]") orelse return;
    defer option.deinit();
    option.scrollIntoView(.{ .block = js.string("nearest") }).deinit();
}

fn focusTools(s: *Surface) bool {
    const button = s.page.?.frame.querySelector("[role=toolbar] [tabindex=\"0\"]") orelse return false;
    defer button.deinit();
    button.as(web.HtmlElement).focus(null);
    return true;
}

const own_mark = "<meta name=\"kit-editor\">";

fn onCopy(s: *Surface, args: []const js.Value) void {
    const event: web.ClipboardEvent = .{ .h = args[0] };
    if (s.copyTo(event) catch false) event.preventDefault();
}

fn onCut(s: *Surface, args: []const js.Value) void {
    const event: web.ClipboardEvent = .{ .h = args[0] };
    if (!(s.copyTo(event) catch false)) return;
    event.preventDefault();
    if (s.picked != null) return s.deletePicked();
    _ = s.change(edit.deleteSelection, .{});
}

fn copyTo(s: *Surface, event: web.ClipboardEvent) !bool {
    const data = event.clipboardData() orelse return false;
    defer data.deinit();
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    const was = try s.read(a);
    const doc = was.doc;
    const list = if (s.picked) |figure| picture: {
        const i = s.indexOf(figure) orelse return false;
        const found = try view.read(a, try html.parse(a, was.nodes[i]), .own);
        break :picture found.items;
    } else try edit.selected(&doc);
    if (list.len == 0) return false;
    const at = doc.selection();
    const is_code = s.picked == null and at != null and at.?.from.block == at.?.to.block and doc.blocks.items[at.?.from.block].isCode();
    // Code is copied as code, everything else as Markdown.
    const plain = if (is_code) try list[0].plain(a) else std.mem.trimEnd(u8, try s.document.save(a, list), "\n");
    if (plain.len == 0) return false;
    data.setData("text/plain", plain);
    const root = try view.write(a, list, .{ .resolve = s.options.resolve });
    data.setData("text/html", try std.mem.concat(a, u8, &.{ own_mark, try writeAll(a, root.children.items) }));
    return true;
}

fn onPaste(s: *Surface, args: []const js.Value) void {
    const event: web.ClipboardEvent = .{ .h = args[0] };
    const data = event.clipboardData() orelse return;
    defer data.deinit();
    event.preventDefault();
    s.paste(data) catch |err| log(err);
}

fn paste(s: *Surface, data: web.DataTransfer) !void {
    if (s.settings.readonly) return;
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    const is_plain = s.is_plain_paste;
    s.is_plain_paste = false;
    const raw = try data.getData(a, "text/plain");
    const plain = try std.mem.replaceOwned(u8, a, raw, "\r\n", "\n");
    const rich = try data.getData(a, "text/html");
    // Office programs add a picture of the text they copy.
    if (plain.len == 0 and s.takeFiles(data.files())) return;
    if (is_plain or s.shown.status.tag == .code or s.shown.status.tag == .raw) {
        if (plain.len > 0) _ = s.change(edit.insertText, .{plain});
        return;
    }
    if (std.mem.find(u8, rich, own_mark) != null) {
        const found = try view.read(a, try html.parse(a, rich), .own);
        for (found.items) |*block| block.source = null;
        _ = s.change(edit.insertBlocks, .{found.items});
        return;
    }
    const address = std.mem.trim(u8, plain, " \n");
    if (s.shown.status.is_range and s.settings.tools.link and isAddress(address)) {
        if (s.change(edit.setLink, .{address})) return;
    }
    const parsed = (try blocks.parse(a, plain)).blocks;
    // Another program's HTML says more than its text, unless that text is Markdown.
    if (rich.len > 0 and !edit.isMarkdown(parsed) and std.mem.find(u8, rich, "vscode") == null) {
        const found = try view.read(a, try html.parse(a, rich), .foreign);
        if (found.items.len > 0 and s.change(edit.insertBlocks, .{found.items})) return;
    }
    if (parsed.len > 0) _ = s.change(edit.insertBlocks, .{parsed});
}

fn isAddress(address: []const u8) bool {
    const is_web = std.mem.startsWith(u8, address, "https://") or std.mem.startsWith(u8, address, "http://") or std.mem.startsWith(u8, address, "mailto:");
    return is_web and std.mem.findAny(u8, address, " \n\t") == null;
}

fn onDrop(s: *Surface, args: []const js.Value) void {
    const event: web.DragEvent = .{ .h = args[0] };
    const data = event.dataTransfer() orelse return;
    defer data.deinit();
    const files = data.files();
    if (files.length() == 0) return files.deinit();
    event.preventDefault();
    if (s.settings.readonly) return files.deinit();
    s.caretAt(event);
    _ = s.takeFiles(files);
}

fn caretAt(s: *Surface, event: web.DragEvent) void {
    const document = web.document();
    defer document.deinit();
    // Not in every browser yet; the picture goes to the caret there.
    const method = (js.Object{ .value = document.h }).get(js.Value, "caretPositionFromPoint") catch return;
    defer method.deinit();
    if (method.typeOf() != .function) return;
    const at = document.caretPositionFromPoint(@floatFromInt(event.clientX()), @floatFromInt(event.clientY()), null) orelse return;
    defer at.deinit();
    const node = at.offsetNode();
    defer node.deinit();
    if (!s.page.?.root.contains(node)) return;
    const selection = web.window().getSelection() orelse return;
    defer selection.deinit();
    s.focus();
    selection.collapse(node, at.offset());
}

fn onPress(s: *Surface, _: []const js.Value) void {
    s.is_pressed = true;
}

fn onRelease(s: *Surface, args: []const js.Value) void {
    if (!s.is_pressed) return s.leaveBox(args[0]);
    s.is_pressed = false;
    s.wantFrame();
}

// A press outside of the editor closes what it had open.
fn leaveBox(s: *Surface, event: js.Value) void {
    if (s.picked == null and !s.shown.box.isEdit()) return;
    const target = (web.Event{ .h = event }).target() orelse return;
    defer target.deinit();
    if (s.page.?.frame.contains(target)) return;
    s.pick(null);
    s.shown.box = .none;
    zx.client.rerender();
}

fn onSelection(s: *Surface, _: []const js.Value) void {
    if (!s.is_composing and !s.shown.is_source and s.hasFocus()) s.wantFrame();
}

fn onFocus(s: *Surface, _: []const js.Value) void {
    if (s.shown.box.isEdit()) {
        s.shown.box = .none;
        zx.client.rerender();
    }
    s.wantFrame();
}

fn onBlur(s: *Surface, _: []const js.Value) void {
    s.is_composing = false;
    s.wantFrame();
    s.tellChange();
}

// As an input does, once the focus leaves with another text than it came to.
pub fn tellChange(s: *Surface) void {
    if (std.mem.eql(u8, s.told, s.current)) return;
    setText(s.gpa, &s.told, s.current) catch return;
    s.dispatch("change");
}

fn onClick(s: *Surface, args: []const js.Value) void {
    const event: web.MouseEvent = .{ .h = args[0] };
    const target = event.target() orelse return;
    defer target.deinit();
    const element = target.as(web.Element);
    if (element.closest("a")) |link| {
        defer link.deinit();
        const opens = event.metaKey() or event.ctrlKey();
        if (opens and !s.settings.readonly) {
            var buffer: [2048]u8 = undefined;
            var fixed: std.heap.FixedBufferAllocator = .init(&buffer);
            const address = (link.getAttribute(fixed.allocator(), "href") catch null) orelse return;
            web.window().open(address, "_blank", "noopener").deinit();
            event.preventDefault();
        }
    }
    if (s.settings.readonly) return;
    // The box of a task is drawn left of its text.
    if (element.matches("li[data-task]") and event.offsetX() < 0) return s.toggleTask(element);
    const figure = element.closest("figure:not([data-upload])") orelse return if (s.picked != null) {
        s.pick(null);
        s.wantFrame();
    };
    s.pick(figure);
    s.focus();
    s.wantFrame();
}

fn toggleTask(s: *Surface, item: web.Element) void {
    const root = s.page.?.root;
    const all = root.querySelectorAll("li[data-task]");
    defer all.deinit();
    const n = for (0..all.length()) |i| {
        const one = all.item(@intCast(i)) orelse continue;
        defer one.deinit();
        if (one.isSameNode(item)) break i;
    } else return;
    _ = s.change(toggleNth, .{n});
}

fn toggleNth(doc: *Doc, n: usize) !bool {
    var left = n;
    for (doc.blocks.items, 0..) |*block, i| {
        if (block.kind != .item or block.kind.item.checked == null) continue;
        if (left == 0) return edit.toggleTask(doc, i);
        left -= 1;
    }
    return false;
}

fn pick(s: *Surface, figure: ?web.Element) void {
    if (s.picked) |old| {
        old.removeAttribute("class");
        old.deinit();
    }
    s.picked = figure;
    if (figure) |one| one.setClassName("is-picked");
}

// The picture next to the caret, for Backspace and Delete.
fn pickNear(s: *Surface, is_before: bool) void {
    const root = s.page.?.root.as(web.Element);
    const block = dom.around(root, "p, h1, h2, h3, h4, h5, h6, ul, ol, blockquote") orelse return;
    defer block.deinit();
    const next = (if (is_before) block.previousElementSibling() else block.nextElementSibling()) orelse return;
    if (!next.matches("figure:not([data-upload])")) return next.deinit();
    s.pick(next);
    s.wantFrame();
}

fn indexOf(s: *Surface, figure: web.Element) ?usize {
    const children = s.page.?.root.childNodes();
    defer children.deinit();
    for (0..children.length()) |i| {
        const child = children.item(@intCast(i)) orelse continue;
        defer child.deinit();
        if (child.isSameNode(figure)) return i;
    }
    return null;
}

pub fn deletePicked(s: *Surface) void {
    const figure = s.picked orelse return;
    const i = s.indexOf(figure);
    s.pick(null);
    s.focusBack();
    _ = s.change(deleteNode, .{ s, i orelse return });
}

// Changes one picture by its place among the elements, where lists are one with all of their items.
fn deleteNode(doc: *Doc, s: *Surface, i: usize) !bool {
    const at = try s.blockAt(doc, i) orelse return false;
    _ = doc.blocks.orderedRemove(at);
    if (doc.selection() != null) return true;
    if (at >= doc.blocks.items.len or !doc.blocks.items[at].hasText()) try doc.blocks.insert(doc.arena, at, .{});
    try doc.blocks.items[at].spans.insert(doc.arena, 0, .{ .kind = .focus });
    return true;
}

fn blockAt(s: *Surface, doc: *const Doc, node: usize) !?usize {
    const children = s.page.?.root.childNodes();
    defer children.deinit();
    var pictures: usize = 0;
    for (0..node) |i| {
        const child = children.item(@intCast(i)) orelse continue;
        defer child.deinit();
        if (child.nodeType() == 1 and child.as(web.Element).matches("figure")) pictures += 1;
    }
    for (doc.blocks.items, 0..) |block, i| if (block.kind == .image) {
        if (pictures == 0) return i;
        pictures -= 1;
    };
    return null;
}

// What the picked picture shows, for who can't see it.
pub fn pickedAlt(s: *Surface, arena: Allocator) []const u8 {
    const figure = s.picked orelse return "";
    const image = figure.querySelector("img") orelse return "";
    defer image.deinit();
    return (image.getAttribute(arena, "alt") catch null) orelse "";
}

pub fn setAlt(s: *Surface, alt: []const u8) void {
    const i = s.indexOf(s.picked orelse return) orelse return;
    s.pick(null);
    s.focusBack();
    _ = s.change(setNodeAlt, .{ s, i, alt });
}

fn setNodeAlt(doc: *Doc, s: *Surface, i: usize, alt: []const u8) !bool {
    const at = try s.blockAt(doc, i) orelse return false;
    var out = try doc.arena.dupe(u8, alt);
    // It stands in brackets on one line.
    out = try std.mem.replaceOwned(u8, doc.arena, out, "\n", " ");
    out = try std.mem.replaceOwned(u8, doc.arena, out, "[", "(");
    doc.blocks.items[at].kind.image.alt = try std.mem.replaceOwned(u8, doc.arena, out, "]", ")");
    return true;
}

pub fn canEditPicked(s: *Surface) bool {
    return s.canUpload() and s.options.image.tools;
}

fn onDoubleClick(s: *Surface, args: []const js.Value) void {
    const event: web.Event = .{ .h = args[0] };
    const target = event.target() orelse return;
    defer target.deinit();
    if (s.settings.readonly) return;
    const figure = target.as(web.Element).closest("figure:not([data-upload])") orelse return;
    s.pick(figure);
    s.editPicked();
}

pub fn editPicked(s: *Surface) void {
    const figure = s.picked orelse return;
    if (!s.canEditPicked()) return;
    const image = figure.querySelector("img") orelse return;
    var buffer: [2048]u8 = undefined;
    var fixed: std.heap.FixedBufferAllocator = .init(&buffer);
    const address = (image.getAttribute(fixed.allocator(), "data-target") catch null) orelse "";
    const path = model.addressOf(address);
    // Frames and shapes would be lost.
    if (std.ascii.endsWithIgnoreCase(path, ".gif") or std.ascii.endsWithIgnoreCase(path, ".svg")) return image.deinit();
    s.picked = null;
    figure.removeAttribute("class");
    s.wantFrame();
    s.addJob(.{ .source = .{ .image = .{ .element = image.as(web.HtmlImageElement), .figure = figure } } });
    s.work();
}

fn pickFiles(s: *Surface) void {
    const document = web.document();
    defer document.deinit();
    const input = document.createElement("input", null).as(web.HtmlInputElement);
    defer input.deinit();
    input.setType("file");
    input.setAccept("image/*");
    input.setMultiple(true);
    input.addEventListener("change", .bind(s, onPicked, .{ .once = true }), null);
    input.click();
}

fn onPicked(s: *Surface, args: []const js.Value) void {
    const event: web.Event = .{ .h = args[0] };
    const target = event.target() orelse return;
    defer target.deinit();
    s.focusBack();
    _ = s.takeFiles(target.as(web.HtmlInputElement).files() orelse return);
}

// Uploads the pictures among them. False when there are none.
fn takeFiles(s: *Surface, files: web.FileList) bool {
    defer files.deinit();
    var any = false;
    for (0..files.length()) |i| {
        const file = files.item(@intCast(i)) orelse continue;
        var buffer: [128]u8 = undefined;
        var fixed: std.heap.FixedBufferAllocator = .init(&buffer);
        const mime = file.type(fixed.allocator()) catch "";
        if (!std.mem.startsWith(u8, mime, "image/")) {
            file.deinit();
            continue;
        }
        any = true;
        if (!s.canUpload() or !s.settings.tools.image) {
            file.deinit();
            s.setNote("Pictures can't be uploaded here.");
            continue;
        }
        s.uploads += 1;
        _ = s.change(edit.insertBlock, .{model.Kind{ .image = .{ .upload = s.uploads } }});
        s.addJob(.{ .number = s.uploads, .source = .{ .file = file } });
    }
    // Last, since it waits for each upload, and the editor may be gone by then.
    s.work();
    return any;
}

fn addJob(s: *Surface, job: Job) void {
    s.jobs.append(s.gpa, job) catch job.deinit();
}

// One at a time, since the image tools are one dialog.
fn work(s: *Surface) void {
    while (!s.is_editing_image and s.jobs.items.len > 0 and !s.is_closed) {
        s.is_editing_image = true;
        const job = s.jobs.items[0];
        const has_tools = s.options.image.tools and (job.source == .image or canEdit(job.source.file));
        if (has_tools) {
            s.waiting += 1;
            const options: ImageTools.Options = .{
                .max_width = s.options.image.max_width,
                .quality = s.options.image.quality,
                .original = if (job.source == .file) @intFromFloat(job.source.file.size()) else 0,
                .estimate = onEstimate,
            };
            const opened = switch (job.source) {
                .file => |file| ImageTools.open(s.gpa, file, options, s, onEdited),
                .image => |image| ImageTools.open(s.gpa, image.element, options, s, onEdited),
            };
            s.waiting -= 1;
            if (opened) |_| return else |err| log(err);
        }
        // Without the tools a new picture is still uploaded as it is.
        if (job.source == .file) {
            s.upload(null);
        } else {
            s.setNote("This picture can't be edited.");
            s.finishJob();
        }
        if (s.is_closed) return s.destroy();
    }
}

fn canEdit(file: web.File) bool {
    var buffer: [128]u8 = undefined;
    var fixed: std.heap.FixedBufferAllocator = .init(&buffer);
    const mime = file.type(fixed.allocator()) catch return false;
    return !std.mem.eql(u8, mime, "image/gif") and !std.mem.eql(u8, mime, "image/svg+xml");
}

fn finishJob(s: *Surface) void {
    s.is_editing_image = false;
    if (s.jobs.items.len > 0) s.jobs.orderedRemove(0).deinit();
}

fn onEstimate(context: ?*anyopaque, bitmap: web.ImageBitmap, quality: f64) ?image_types.Sizes {
    const s: *Surface = @ptrCast(@alignCast(context));
    return images.estimate(s.gpa, bitmap, quality, s.options.image);
}

fn onEdited(context: ?*anyopaque, result: ?ImageTools.Result) void {
    const s: *Surface = @ptrCast(@alignCast(context));
    defer if (result) |one| one.bitmap.deinit();
    if (result != null) {
        s.upload(result);
    } else {
        const job = s.jobs.items[0];
        if (job.source == .file and !s.is_closed) s.replaceUpload(job.number, "") catch |err| log(err);
        s.finishJob();
    }
    if (s.is_closed) return s.destroy();
    s.focusBack();
    s.work();
}

// The first job, as edited in the image tools or as it came.
fn upload(s: *Surface, edited: ?ImageTools.Result) void {
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    s.setNote("Uploading the picture…");
    s.waiting += 1;
    const address = s.store(arena.allocator(), edited);
    s.waiting -= 1;
    defer s.finishJob();
    if (s.is_closed) return;
    const job = s.jobs.items[0];
    s.placePicture(arena.allocator(), job, address) catch |err| return log(err);
    if (address) |_| s.setNote("The picture is in the text.") else |err| {
        log(err);
        s.setNote("The picture couldn't be uploaded.");
    }
}

fn placePicture(s: *Surface, arena: Allocator, job: Job, stored: anyerror![]const u8) !void {
    switch (job.source) {
        .file => {
            const address = stored catch return s.replaceUpload(job.number, "");
            const block: model.Block = .{ .kind = .{ .image = .{ .target = try model.targetOf(arena, address) } } };
            const root = try view.write(arena, &.{block}, .{ .resolve = s.options.resolve });
            try s.replaceUpload(job.number, try writeAll(arena, root.children.items));
        },
        .image => |image| {
            const address = stored catch return;
            _ = s.change(setNodeAddress, .{ s, s.indexOf(image.figure) orelse return, address });
        },
    }
}

fn setNodeAddress(doc: *Doc, s: *Surface, i: usize, address: []const u8) !bool {
    const at = try s.blockAt(doc, i) orelse return false;
    const image = &doc.blocks.items[at].kind.image;
    // The title and what else follows it stays.
    const old = model.addressOf(image.target);
    const start = @intFromPtr(old.ptr) - @intFromPtr(image.target.ptr);
    const is_angled = start > 0 and image.target[start - 1] == '<';
    const rest = image.target[@min(image.target.len, start + old.len + @intFromBool(is_angled))..];
    image.target = try std.mem.concat(doc.arena, u8, &.{ try model.targetOf(doc.arena, address), rest });
    return true;
}

// Also in what can be undone to, where the placeholder would never end.
fn replaceUpload(s: *Surface, number: u32, new: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(s.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    const root = try view.write(a, &.{.{ .kind = .{ .image = .{ .upload = number } } }}, .{});
    try s.history.replace(try writeAll(a, root.children.items), new);
    const figure = s.page.?.root.querySelector(try std.fmt.allocPrint(a, "figure[data-upload=\"{d}\"]", .{number})) orelse return;
    defer figure.deinit();
    if (new.len > 0) figure.insertAdjacentHtml("beforebegin", js.string(new));
    figure.remove();
    const doc = (try s.read(a)).doc;
    try s.tell(a, &doc);
    try s.lookAt(&doc, .moved);
}

fn store(s: *Surface, arena: Allocator, edited: ?ImageTools.Result) ![]const u8 {
    const job = s.jobs.items[0];
    const options = s.options.image;
    const image: Image = if (edited) |result| encoded: {
        const name = switch (job.source) {
            .file => |file| try file.name(arena),
            .image => |old| name: {
                const target = (try old.element.as(web.Element).getAttribute(arena, "data-target")) orelse "";
                break :name try image_types.editedName(arena, model.addressOf(target), options.mime, wallClock());
            },
        };
        break :encoded try images.encodeBitmap(arena, result.bitmap, name, options.withQuality(result.quality));
    } else try images.encodeFile(arena, job.source.file, options);
    if (s.is_closed) return error.Closed;
    if (s.options.upload) |hook| return arena.dupe(u8, hook(image) orelse return error.UploadFailed);
    return send(arena, s.settings.upload, image);
}

fn wallClock() u64 {
    const date = js.global.get(js.Object, "Date") catch return 0;
    defer date.deinit();
    return @intFromFloat(date.call(f64, "now", .{}) catch 0);
}

// Posts it as the `file` of a form. The answer is its address, as text or as the `url` of a JSON object.
fn send(arena: Allocator, url: []const u8, image: Image) ![]const u8 {
    const blob = web.Blob.new(.{js.bytes(image.bytes)}, .{ .type = js.string(image.mime) });
    defer blob.deinit();
    const form = web.FormData.new(null, null);
    defer form.deinit();
    form.append3("file", blob, image.name);
    const promise = try js.global.call(js.Value, "fetch", .{ js.string(url), .{ .method = js.string("POST"), .body = js.Object{ .value = form.h } } });
    defer promise.deinit();
    const response: js.Object = .{ .value = try js.awaitValue(promise) };
    defer response.deinit();
    if (!try response.get(bool, "ok")) return error.UploadFailed;
    const pending = try response.call(js.Value, "text", .{});
    defer pending.deinit();
    const body = try js.awaitValue(pending);
    defer body.deinit();
    const answer = std.mem.trim(u8, try body.string(arena), " \r\n\t");
    if (answer.len == 0) return error.UploadFailed;
    if (answer[0] != '{') return if (answer.len < 2048 and std.mem.findAny(u8, answer, "\n<") == null) answer else error.UploadFailed;
    const parsed = try std.json.parseFromSliceLeaky(struct { url: []const u8 }, arena, answer, .{ .ignore_unknown_fields = true });
    return parsed.url;
}

const std = @import("std");
const zx = @import("zx");
const css = @import("../css.zig");
const blocks = @import("blocks.zig");
const commands = @import("commands.zig");
const dom = @import("dom.zig");
const edit = @import("edit.zig");
const html = @import("html.zig");
const image_types = @import("image.zig");
const images = @import("images.zig");
const model = @import("model.zig");
const view = @import("view.zig");
const Document = @import("Document.zig");
const History = @import("History.zig");
const ImageTools = @import("ImageTools.zig");
const Shown = @import("Shown.zig");
const isSafe = @import("../markdown/parse.zig").isSafe;
const js = zx.client.js;
const web = zx.client.web;
const Allocator = std.mem.Allocator;
const Command = commands.Command;
const Doc = model.Doc;
const Image = image_types.Image;
const Tools = commands.Tools;
