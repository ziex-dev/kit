// What the toolbar, the "/" menu and the keyboard can do, by name.
pub const Command = enum {
    undo,
    redo,
    bold,
    italic,
    strike,
    code,
    link,
    paragraph,
    h1,
    h2,
    h3,
    bullet,
    ordered,
    task,
    outdent,
    indent,
    quote,
    callout,
    code_block,
    image,
    divider,
    source,

    pub fn mark(command: Command) ?Mark {
        return switch (command) {
            .bold => .strong,
            .italic => .em,
            .strike => .strike,
            .code => .code,
            else => null,
        };
    }

    pub fn style(command: Command) ?Style {
        return switch (command) {
            .paragraph => .paragraph,
            .h1 => .h1,
            .h2 => .h2,
            .h3 => .h3,
            .bullet => .bullet,
            .ordered => .ordered,
            .task => .task,
            .quote => .quote,
            .callout => .callout,
            .code_block => .code,
            else => null,
        };
    }

    pub fn label(command: Command) []const u8 {
        return switch (command) {
            .undo => "Undo",
            .redo => "Redo",
            .bold => "Bold",
            .italic => "Italic",
            .strike => "Strikethrough",
            .code => "Inline code",
            .link => "Link",
            .paragraph => "Text",
            .h1 => "Heading 1",
            .h2 => "Heading 2",
            .h3 => "Heading 3",
            .bullet => "Bullet list",
            .ordered => "Numbered list",
            .task => "Task list",
            .outdent => "Outdent",
            .indent => "Indent",
            .quote => "Quote",
            .callout => "Callout",
            .code_block => "Code block",
            .image => "Image",
            .divider => "Divider",
            .source => "Markdown",
        };
    }

    // What to type for it.
    pub fn typed(command: Command) []const u8 {
        return switch (command) {
            .h1 => "#",
            .h2 => "##",
            .h3 => "###",
            .bullet => "-",
            .ordered => "1.",
            .task => "[]",
            .quote => ">",
            .code_block => "```",
            .divider => "---",
            else => "",
        };
    }

    pub fn shortcut(command: Command, on_apple: bool) []const u8 {
        return switch (command) {
            .undo => if (on_apple) "⌘Z" else "Ctrl+Z",
            .redo => if (on_apple) "⇧⌘Z" else "Ctrl+Y",
            .bold => if (on_apple) "⌘B" else "Ctrl+B",
            .italic => if (on_apple) "⌘I" else "Ctrl+I",
            .strike => if (on_apple) "⇧⌘S" else "Ctrl+Shift+S",
            .code => if (on_apple) "⌘E" else "Ctrl+E",
            .link => if (on_apple) "⌘K" else "Ctrl+K",
            .paragraph => if (on_apple) "⌥⌘0" else "Ctrl+Alt+0",
            .h1 => if (on_apple) "⌥⌘1" else "Ctrl+Alt+1",
            .h2 => if (on_apple) "⌥⌘2" else "Ctrl+Alt+2",
            .h3 => if (on_apple) "⌥⌘3" else "Ctrl+Alt+3",
            .ordered => if (on_apple) "⇧⌘7" else "Ctrl+Shift+7",
            .bullet => if (on_apple) "⇧⌘8" else "Ctrl+Shift+8",
            .task => if (on_apple) "⇧⌘9" else "Ctrl+Shift+9",
            .indent => "Tab",
            .outdent => if (on_apple) "⇧Tab" else "Shift+Tab",
            else => "",
        };
    }
};

// A key held with ⌘ or Ctrl, by its place on the keyboard and by its letter.
pub fn commandOf(code: []const u8, key: []const u8, shift: bool, alt: bool) ?Command {
    if (alt) {
        if (shift) return null;
        for ([_]struct { []const u8, Command }{ .{ "Digit0", .paragraph }, .{ "Digit1", .h1 }, .{ "Digit2", .h2 }, .{ "Digit3", .h3 } }) |one| {
            if (std.mem.eql(u8, code, one[0])) return one[1];
        }
        return null;
    }
    if (shift) for ([_]struct { []const u8, Command }{ .{ "Digit7", .ordered }, .{ "Digit8", .bullet }, .{ "Digit9", .task } }) |one| {
        if (std.mem.eql(u8, code, one[0])) return one[1];
    };
    if (key.len != 1) return null;
    return switch (std.ascii.toLower(key[0])) {
        'z' => if (shift) .redo else .undo,
        's' => if (shift) .strike else null,
        'y' => if (shift) null else .redo,
        'b' => if (shift) null else .bold,
        'i' => if (shift) null else .italic,
        'e' => if (shift) null else .code,
        'k' => if (shift) null else .link,
        else => null,
    };
}

// Which of them an editor has. What the text already has is kept and shown all the same.
pub const Tools = struct {
    bold: bool = true,
    italic: bool = true,
    strike: bool = true,
    code: bool = true,
    link: bool = true,
    headings: bool = true,
    lists: bool = true,
    tasks: bool = true,
    quote: bool = true,
    callout: bool = true,
    code_block: bool = true,
    image: bool = true,
    divider: bool = true,

    pub fn has(tools: Tools, command: Command) bool {
        return switch (command) {
            .undo, .redo, .paragraph, .source => true,
            .bold => tools.bold,
            .italic => tools.italic,
            .strike => tools.strike,
            .code => tools.code,
            .link => tools.link,
            .h1, .h2, .h3 => tools.headings,
            .bullet, .ordered => tools.lists,
            .task => tools.tasks,
            .indent, .outdent => tools.lists or tools.tasks,
            .quote => tools.quote,
            .callout => tools.callout,
            .code_block => tools.code_block,
            .image => tools.image,
            .divider => tools.divider,
        };
    }

    pub fn hasStyle(tools: Tools, style: Style) bool {
        return switch (style) {
            .paragraph => true,
            .h1, .h2, .h3, .h4, .h5, .h6 => tools.headings,
            .bullet, .ordered => tools.lists,
            .task => tools.tasks,
            .quote => tools.quote,
            .callout => tools.callout,
            .code => tools.code_block,
        };
    }

    pub fn hasMark(tools: Tools, mark: Mark) bool {
        return switch (mark) {
            .strong => tools.bold,
            .em => tools.italic,
            .strike => tools.strike,
            .code => tools.code,
        };
    }
};

// Groups of the toolbar. Headings are a select next to them.
pub const bar: []const []const Command = &.{
    &.{ .bold, .italic, .strike, .code, .link },
    &.{ .bullet, .ordered, .task, .outdent, .indent },
    &.{ .quote, .callout, .code_block, .image, .divider },
};

pub const selection_bar: []const Command = &.{ .bold, .italic, .strike, .code, .link, .h2, .h3, .quote };

const suggested: []const Command = &.{ .image, .code_block, .callout };
const basic: []const Command = &.{ .paragraph, .h1, .h2, .h3, .bullet, .ordered, .task, .quote, .divider };

pub const Matches = struct {
    items: [suggested.len + basic.len]Command = undefined,
    len: usize = 0,
    // How many of them are the suggested ones.
    suggested: usize = 0,

    pub fn slice(found: *const Matches) []const Command {
        return found.items[0..found.len];
    }
};

// The entries of the "/" menu for what is typed after it.
pub fn find(query: []const u8, tools: Tools) Matches {
    var out: Matches = .{};
    for ([_][]const Command{ suggested, basic }, 0..) |group, g| {
        for (group) |command| if (tools.has(command) and fits(command, query)) {
            out.items[out.len] = command;
            out.len += 1;
        };
        if (g == 0) out.suggested = out.len;
    }
    return out;
}

fn fits(command: Command, query: []const u8) bool {
    if (query.len == 0) return true;
    // As one word too, such as "h1" and "todo".
    const other: []const u8 = switch (command) {
        .h1 => "h1",
        .h2 => "h2",
        .h3 => "h3",
        .bullet => "ul unordered",
        .ordered => "ol ordered",
        .task => "todo checkbox",
        .callout => "note alert",
        .image => "picture photo",
        .divider => "hr line rule",
        .paragraph => "paragraph",
        else => "",
    };
    for ([_][]const u8{ command.label(), other }) |names| {
        var words = std.mem.tokenizeScalar(u8, names, ' ');
        while (words.next()) |word| if (std.ascii.startsWithIgnoreCase(word, query)) return true;
    }
    return false;
}

const std = @import("std");
const Mark = @import("model.zig").Mark;
const Style = @import("edit.zig").Style;

test find {
    const all = find("", .{});
    try std.testing.expectEqual(12, all.len);
    try std.testing.expectEqual(3, all.suggested);
    try std.testing.expectEqualSlices(Command, &.{ .h1, .h2, .h3 }, find("h", .{ .divider = false }).slice());
    try std.testing.expectEqualSlices(Command, &.{.task}, find("TODO", .{}).slice());
    try std.testing.expectEqual(0, find("image", .{ .image = false }).len);
}

test commandOf {
    try std.testing.expectEqual(.redo, commandOf("KeyZ", "Z", true, false));
    try std.testing.expectEqual(.h2, commandOf("Digit2", "™", false, true));
    try std.testing.expectEqual(.bullet, commandOf("Digit8", "*", true, false));
    try std.testing.expectEqual(null, commandOf("KeyS", "s", false, false));
}
