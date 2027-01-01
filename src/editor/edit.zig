// Everything a key or a button does to the text, as changes to a list of blocks.
// Each returns whether it did something; if not, the key keeps its usual effect.
pub const Style = enum { paragraph, h1, h2, h3, h4, h5, h6, bullet, ordered, task, quote, callout, code };

// Gives the selected blocks a style, or takes it away when they all have it.
pub fn setStyle(doc: *Doc, style: Style) !bool {
    const at = doc.selection() orelse return false;
    const first = at.from.block;
    const last = at.to.block;
    const list = doc.blocks.items;
    const is_set = for (list[first .. last + 1]) |*block| {
        if ((block.hasText() or block.isCode()) and !hasStyle(block, style)) break false;
    } else true;
    const wanted: Style = if (is_set) .paragraph else style;

    // Code and quotes hold several lines, so the selected blocks become one.
    var i = first;
    var end = last;
    while (i <= end) : (i += 1) {
        const block = &doc.blocks.items[i];
        if (!block.hasText() and !block.isCode()) continue;
        const joins = (wanted == .code or wanted == .quote or wanted == .callout) and i > first and hasStyle(&doc.blocks.items[i - 1], wanted);
        try restyle(doc, block, wanted);
        if (!joins) continue;
        const above = &doc.blocks.items[i - 1];
        if (wanted == .code) try above.spans.append(doc.arena, .{ .text = "\n" }) else try above.spans.appendNTimes(doc.arena, .{ .kind = .line_break }, 2);
        try above.spans.appendSlice(doc.arena, doc.blocks.orderedRemove(i).spans.items);
        i -= 1;
        end -= 1;
    }
    if (wanted == .code) try dropEnds(&doc.blocks.items[first]);
    settleDepths(doc);
    return true;
}

fn hasStyle(block: *const Block, style: Style) bool {
    return switch (block.kind) {
        .paragraph => style == .paragraph,
        .heading => |level| switch (style) {
            .h1, .h2, .h3, .h4, .h5, .h6 => level == @backingInt(style) - @backingInt(Style.h1) + 1,
            else => false,
        },
        .quote => style == .quote,
        .callout => style == .callout,
        .item => |item| if (item.checked != null) style == .task else if (item.ordered) style == .ordered else style == .bullet,
        .code => style == .code,
        else => false,
    };
}

fn restyle(doc: *Doc, block: *Block, style: Style) !void {
    if (hasStyle(block, style)) return;
    if (block.isCode() and style != .code) block.spans = try linesOf(doc.arena, block.spans.items);
    const depth = if (block.kind == .item) block.kind.item.depth else 0;
    block.kind = switch (style) {
        .paragraph => .paragraph,
        .h1, .h2, .h3, .h4, .h5, .h6 => .{ .heading = @intCast(@backingInt(style) - @backingInt(Style.h1) + 1) },
        .quote => .quote,
        .callout => .{ .callout = "NOTE" },
        .bullet => .{ .item = .{ .depth = depth } },
        .ordered => .{ .item = .{ .depth = depth, .ordered = true, .marker = '.' } },
        .task => .{ .item = .{ .depth = depth, .checked = false } },
        .code => .{ .code = "" },
    };
    if (style != .code) return;
    // Code has no marks.
    var spans: std.ArrayList(Span) = .empty;
    for (block.spans.items) |span| switch (span.kind) {
        .anchor, .focus => try spans.append(doc.arena, .{ .kind = span.kind }),
        .line_break => try inlines.append(doc.arena, &spans, .{ .text = "\n" }),
        else => try inlines.append(doc.arena, &spans, .{ .text = span.text }),
    };
    block.spans = spans;
}

// Lines of code as text with breaks.
fn linesOf(arena: Allocator, spans: []const Span) !std.ArrayList(Span) {
    var out: std.ArrayList(Span) = .empty;
    for (spans) |span| {
        if (span.isEnd()) {
            try out.append(arena, span);
            continue;
        }
        var lines = std.mem.splitScalar(u8, span.text, '\n');
        var is_first = true;
        while (lines.next()) |line| : (is_first = false) {
            if (!is_first) try out.append(arena, .{ .kind = .line_break });
            if (line.len > 0) try out.append(arena, .{ .text = line });
        }
    }
    return out;
}

fn dropEnds(block: *Block) !void {
    for (block.spans.items) |*span| {
        span.marks = .{};
        span.link = "";
    }
}

// An item can only be one level below the item above it.
fn settleDepths(doc: *Doc) void {
    var allowed: u8 = 0;
    for (doc.blocks.items) |*block| switch (block.kind) {
        .item => |*item| {
            item.depth = @min(item.depth, allowed);
            allowed = item.depth + 1;
        },
        else => allowed = 0,
    };
}

// Tab and Shift+Tab, with what is nested below.
pub fn indent(doc: *Doc, direction: enum { in, out }) Allocator.Error!bool {
    const at = doc.selection() orelse return false;
    const list = doc.blocks.items;
    if (list[at.from.block].isCode()) return indentCode(doc, at, direction == .in);
    var has_items = false;
    var i = at.from.block;
    while (i <= at.to.block) : (i += 1) {
        if (list[i].kind != .item) continue;
        has_items = true;
        const depth = list[i].kind.item.depth;
        if (direction == .in) {
            const above = if (i > 0 and list[i - 1].kind == .item) list[i - 1].kind.item.depth + 1 else 0;
            if (depth + 1 > above or depth + 1 >= max_depth) continue;
        } else if (depth == 0) continue;
        var end = i + 1;
        while (end < list.len and list[end].kind == .item and list[end].kind.item.depth > depth) end += 1;
        for (list[i..end]) |*block| {
            if (direction == .in) block.kind.item.depth = @min(block.kind.item.depth + 1, max_depth - 1) else block.kind.item.depth -= 1;
        }
        // An item that moves takes on the list it arrives in.
        joinList(list, i);
        i = @max(i, end - 1);
    }
    settleDepths(doc);
    return has_items;
}

fn joinList(list: []Block, i: usize) void {
    const item = &list[i].kind.item;
    var above = i;
    while (above > 0 and list[above - 1].kind == .item) {
        above -= 1;
        const other = list[above].kind.item;
        if (other.depth < item.depth) break;
        if (other.depth > item.depth) continue;
        item.ordered = other.ordered;
        item.marker = other.marker;
        item.start = other.start;
        return;
    }
    item.start = 1;
}

fn indentCode(doc: *Doc, at: Doc.Range, is_in: bool) !bool {
    if (at.from.block != at.to.block) return true;
    const block = &doc.blocks.items[at.from.block];
    if (is_in and at.from.span == at.to.span) return insertText(doc, "    ");
    // Every line the selection touches.
    var out: std.ArrayList(Span) = .empty;
    const before = try model.plainOf(doc.arena, block.spans.items[0..at.from.span]);
    const line_start = if (std.mem.findScalarLast(u8, before, '\n')) |n| n + 1 else 0;
    var offset: usize = 0;
    var skip: usize = 0;
    var is_line_start = line_start == 0;
    var is_inside = true;
    for (block.spans.items, 0..) |span, s| {
        if (span.isEnd()) {
            // The rest of the line is still part of it, but no line after that.
            if (s == at.to.span) is_inside = false;
            try out.append(doc.arena, span);
            continue;
        }
        var text: std.ArrayList(u8) = .empty;
        for (span.text, 0..) |c, n| {
            if (is_line_start and offset >= line_start and (is_inside or offset == line_start)) {
                if (is_in) try text.appendSlice(doc.arena, "    ") else skip = 4;
            }
            is_line_start = false;
            offset += 1;
            if (skip > 0 and (c == ' ' or c == '\t')) {
                skip = if (c == '\t') 0 else skip - 1;
                continue;
            }
            skip = 0;
            if (c == '\n') is_line_start = true;
            try text.append(doc.arena, span.text[n]);
        }
        try out.append(doc.arena, .{ .text = text.items });
    }
    block.spans = out;
    return true;
}

// Enter.
pub fn split(doc: *Doc) Allocator.Error!bool {
    _ = try deleteSelection(doc);
    const at = (doc.selection() orelse return false).from;
    const block = &doc.blocks.items[at.block];
    switch (block.kind) {
        .code, .raw => {
            // On an empty last line, out of the code.
            const before = try model.plainOf(doc.arena, block.spans.items[0..at.span]);
            const after = try model.plainOf(doc.arena, block.spans.items[at.span..]);
            if (after.len == 0 and before.len > 0 and before[before.len - 1] == '\n') {
                block.spans = .empty;
                try block.spans.append(doc.arena, .{ .text = before[0 .. before.len - 1] });
                return addBelow(doc, at.block);
            }
            return insertText(doc, "\n");
        },
        .quote, .callout => {
            const before = lastBefore(block, at.span);
            const is_last = !hasContent(block.spans.items[at.span..]);
            if (is_last and (before == null or block.spans.items[before.?].kind == .line_break)) {
                if (before) |n| {
                    block.spans.shrinkRetainingCapacity(n);
                    return addBelow(doc, at.block);
                }
                block.kind = .paragraph;
                return true;
            }
            return breakLine(doc);
        },
        .divider, .image => return addBelow(doc, at.block),
        .item => |*item| if (block.isEmpty()) {
            if (item.depth > 0) return indent(doc, .out);
            block.kind = .paragraph;
            settleDepths(doc);
            return true;
        },
        else => {},
    }
    var below: Block = .{ .kind = block.kind };
    try below.spans.appendSlice(doc.arena, block.spans.items[at.span..]);
    block.spans.shrinkRetainingCapacity(at.span);
    // Without a caret, an emptied block would keep the old one's marks.
    if (below.kind == .heading and below.isEmpty()) below.kind = .paragraph;
    if (below.isEmpty()) clearMarks(&below);
    if (below.kind == .item) {
        if (below.kind.item.checked != null) below.kind.item.checked = false;
    }
    if (!hasContent(block.spans.items) and block.kind == .heading) {
        // Enter before a heading makes room above it.
        below.kind = block.kind;
        block.kind = .paragraph;
    }
    try doc.blocks.insert(doc.arena, at.block + 1, below);
    return true;
}

fn clearMarks(block: *Block) void {
    for (block.spans.items) |*span| {
        span.marks = .{};
        span.link = "";
    }
}

fn lastBefore(block: *const Block, span: usize) ?usize {
    var i = span;
    while (i > 0) : (i -= 1) if (!block.spans.items[i - 1].isEnd()) return i - 1;
    return null;
}

fn hasContent(spans: []const Span) bool {
    for (spans) |span| if (!span.isEnd() and (span.kind != .text or span.text.len > 0)) return true;
    return false;
}

// A paragraph below, with the caret in it.
fn addBelow(doc: *Doc, i: usize) !bool {
    dropSelection(doc);
    var block: Block = .{};
    try block.spans.append(doc.arena, .{ .kind = .focus });
    try doc.blocks.insert(doc.arena, i + 1, block);
    return true;
}

fn dropSelection(doc: *Doc) void {
    for (doc.blocks.items) |*block| {
        var i: usize = 0;
        while (i < block.spans.items.len) if (block.spans.items[i].isEnd()) {
            _ = block.spans.orderedRemove(i);
        } else {
            i += 1;
        };
    }
}

// Ctrl+Enter: on with a paragraph below this block, or a done task.
pub fn leave(doc: *Doc) !bool {
    const at = doc.selection() orelse return false;
    const block = &doc.blocks.items[at.to.block];
    if (block.kind == .item and block.kind.item.checked != null) {
        block.kind.item.checked = !block.kind.item.checked.?;
        return true;
    }
    return addBelow(doc, at.to.block);
}

// Shift+Enter.
pub fn breakLine(doc: *Doc) Allocator.Error!bool {
    _ = try deleteSelection(doc);
    const at = (doc.selection() orelse return false).from;
    const block = &doc.blocks.items[at.block];
    if (block.isCode()) return insertText(doc, "\n");
    if (!block.hasText()) return addBelow(doc, at.block);
    if (block.kind == .heading) return split(doc);
    const caret = block.spans.items[at.span];
    try block.spans.insert(doc.arena, at.span, .{ .kind = .line_break, .marks = caret.marks, .link = caret.link });
    return true;
}

pub const Joined = enum { no, yes, picture };

// Backspace at the start of a block. `picture` when a picture is above, which is selected first.
pub fn joinBefore(doc: *Doc) !Joined {
    const at = doc.selection() orelse return .no;
    if (!std.meta.eql(at.from, at.to)) return if (try deleteSelection(doc)) .yes else .no;
    const i = at.from.block;
    const block = &doc.blocks.items[i];
    if (hasContent(block.spans.items[0..at.from.span])) return .no;
    switch (block.kind) {
        .heading, .quote, .callout => {
            block.kind = .paragraph;
            return .yes;
        },
        .item => |item| {
            if (item.depth > 0) _ = try indent(doc, .out) else block.kind = .paragraph;
            settleDepths(doc);
            return .yes;
        },
        .code, .raw => {
            if (block.isEmpty()) block.kind = .paragraph;
            return .yes;
        },
        .divider, .image => return .no,
        .paragraph => {},
    }
    if (i == 0) return .yes;
    const above = &doc.blocks.items[i - 1];
    switch (above.kind) {
        .divider => _ = doc.blocks.orderedRemove(i - 1),
        .image => return .picture,
        .code, .raw => {
            if (!block.isEmpty()) {
                dropSelection(doc);
            } else _ = doc.blocks.orderedRemove(i);
            try doc.blocks.items[i - 1].spans.append(doc.arena, .{ .kind = .focus });
        },
        else => {
            try above.spans.appendSlice(doc.arena, block.spans.items);
            _ = doc.blocks.orderedRemove(i);
        },
    }
    return .yes;
}

// Delete at the end of a block.
pub fn joinAfter(doc: *Doc) !Joined {
    const at = doc.selection() orelse return .no;
    if (!std.meta.eql(at.from, at.to)) return if (try deleteSelection(doc)) .yes else .no;
    const i = at.from.block;
    const block = &doc.blocks.items[i];
    if (hasContent(block.spans.items[at.from.span..]) or !block.hasText()) return .no;
    if (i + 1 >= doc.blocks.items.len) return .yes;
    const below = &doc.blocks.items[i + 1];
    if (block.isEmpty()) {
        if (below.kind == .image) return .picture;
        _ = doc.blocks.orderedRemove(i);
        try doc.blocks.items[i].spans.insert(doc.arena, 0, .{ .kind = .focus });
        settleDepths(doc);
        return .yes;
    }
    switch (below.kind) {
        .divider => _ = doc.blocks.orderedRemove(i + 1),
        .image => return .picture,
        .code, .raw => {},
        else => {
            try block.spans.appendSlice(doc.arena, below.spans.items);
            _ = doc.blocks.orderedRemove(i + 1);
            settleDepths(doc);
        },
    }
    return .yes;
}

pub fn deleteSelection(doc: *Doc) !bool {
    const at = doc.selection() orelse return false;
    if (std.meta.eql(at.from, at.to)) return false;
    const first = &doc.blocks.items[at.from.block];
    const last = &doc.blocks.items[at.to.block];
    var spans: std.ArrayList(Span) = .empty;
    try spans.appendSlice(doc.arena, first.spans.items[0..at.from.span]);
    const start = first.spans.items[at.from.span];
    try spans.append(doc.arena, .{ .kind = .focus, .marks = start.marks, .link = start.link });
    const rest = last.spans.items[at.to.span + 1 ..];
    if (at.from.block != at.to.block and first.isCode() and !last.isCode()) {
        try inlines.append(doc.arena, &spans, .{ .text = try model.plainOf(doc.arena, rest) });
    } else try spans.appendSlice(doc.arena, rest);
    // A picture or a line that goes leaves a paragraph.
    if (!first.hasText() and !first.isCode()) first.kind = if (last.hasText()) last.kind else .paragraph;
    const is_all = at.from.block == 0 and at.to.block + 1 == doc.blocks.items.len and at.from.block != at.to.block;
    if (is_all and for (spans.items) |span| {
        if (!span.isEnd()) break false;
    } else true) first.kind = .paragraph;
    first.spans = spans;
    for (at.from.block..at.to.block) |_| _ = doc.blocks.orderedRemove(at.from.block + 1);
    settleDepths(doc);
    return true;
}

pub fn insertText(doc: *Doc, text: []const u8) Allocator.Error!bool {
    _ = try deleteSelection(doc);
    const at = (doc.selection() orelse return false).from;
    const block = &doc.blocks.items[at.block];
    if (!block.hasText() and !block.isCode()) {
        _ = try addBelow(doc, at.block);
        return insertText(doc, text);
    }
    const caret = block.spans.items[at.span];
    var spans: std.ArrayList(Span) = .empty;
    if (block.isCode()) {
        try spans.append(doc.arena, .{ .text = text });
    } else {
        spans = try linesOf(doc.arena, &.{.{ .text = text }});
        for (spans.items) |*span| {
            span.marks = caret.marks;
            span.link = caret.link;
        }
    }
    try block.spans.insertSlice(doc.arena, at.span, spans.items);
    return true;
}

// Pasted blocks. Text goes on in the block with the caret, on both sides of them.
pub fn insertBlocks(doc: *Doc, pasted: []const Block) !bool {
    if (pasted.len == 0) return false;
    _ = try deleteSelection(doc);
    const at = (doc.selection() orelse return false).from;
    const block = &doc.blocks.items[at.block];
    if (block.isCode()) {
        var text: std.ArrayList(u8) = .empty;
        for (pasted, 0..) |*one, i| for ([_][]const u8{ if (i > 0) "\n" else "", try one.plain(doc.arena) }) |part| try text.appendSlice(doc.arena, part);
        return insertText(doc, text.items);
    }
    if (pasted.len == 1 and pasted[0].kind == .paragraph and block.hasText()) {
        try block.spans.insertSlice(doc.arena, at.span, pasted[0].spans.items);
        return true;
    }
    const base: Item = if (block.kind == .item) block.kind.item else .{};
    var below: Block = .{ .kind = block.kind, .source = null };
    if (block.hasText()) {
        try below.spans.appendSlice(doc.arena, block.spans.items[at.span + 1 ..]);
        block.spans.shrinkRetainingCapacity(at.span);
    }
    dropSelection(doc);
    var index = at.block;
    var rest = pasted;
    if (block.hasText() and block.isEmpty()) {
        _ = doc.blocks.orderedRemove(index);
    } else {
        index += 1;
        if (rest[0].kind == .paragraph and block.hasText()) {
            try block.spans.appendSlice(doc.arena, rest[0].spans.items);
            rest = rest[1..];
        }
    }
    for (rest) |one| {
        var copy = one;
        copy.spans = .empty;
        try copy.spans.appendSlice(doc.arena, one.spans.items);
        if (copy.kind == .item) copy.kind.item.depth = @min(copy.kind.item.depth + base.depth, max_depth - 1);
        try doc.blocks.insert(doc.arena, index, copy);
        index += 1;
    }
    const last = &doc.blocks.items[index - 1];
    if (last.hasText() or last.isCode()) {
        try last.spans.append(doc.arena, .{ .kind = .focus });
        if (hasContent(below.spans.items)) {
            if (last.hasText()) try last.spans.appendSlice(doc.arena, below.spans.items) else try doc.blocks.insert(doc.arena, index, below);
        }
    } else {
        if (below.kind == .heading or !hasContent(below.spans.items)) below.kind = .paragraph;
        try below.spans.insert(doc.arena, 0, .{ .kind = .focus });
        try doc.blocks.insert(doc.arena, index, below);
    }
    settleDepths(doc);
    return true;
}

// Whether text was written as Markdown, rather than only being readable as such.
pub fn isMarkdown(pasted: []const Block) bool {
    for (pasted) |*block| {
        if (block.kind != .paragraph) return true;
        for (block.spans.items) |span| {
            if (span.marks != Marks{} or span.kind == .image) return true;
            if (span.link.len > 0 and std.mem.find(u8, span.link, span.text) == null) return true;
        }
    }
    return false;
}

pub fn insertBlock(doc: *Doc, kind: Kind) !bool {
    return insertBlocks(doc, &.{.{ .kind = kind }});
}

// Bold and such, on the selection or on what is typed next.
pub fn toggleMark(doc: *Doc, mark: Mark) !bool {
    const at = doc.selection() orelse return false;
    if (std.meta.eql(at.from, at.to)) {
        const block = &doc.blocks.items[at.from.block];
        if (!block.hasText()) return false;
        const caret = &block.spans.items[at.from.span];
        caret.marks = model.with(caret.marks, mark, !model.has(caret.marks, mark));
        // The caret needs a text with the mark around it.
        try block.spans.insert(doc.arena, at.from.span, .{ .text = view.holder, .marks = caret.marks, .link = caret.link });
        return true;
    }
    var is_set = true;
    var any = false;
    var each: Selected = .of(doc, at);
    while (each.next()) |span| {
        if (span.kind != .text or std.mem.trim(u8, span.text, " \n").len == 0) continue;
        any = true;
        if (!model.has(span.marks, mark)) is_set = false;
    }
    if (!any) return false;
    each = .of(doc, at);
    while (each.next()) |span| span.marks = model.with(span.marks, mark, !is_set);
    return true;
}

// The spans of text in the selection.
const Selected = struct {
    doc: *Doc,
    at: Doc.Range,
    block: usize,
    span: usize,

    fn of(doc: *Doc, at: Doc.Range) Selected {
        return .{ .doc = doc, .at = at, .block = at.from.block, .span = at.from.span };
    }

    fn next(s: *Selected) ?*Span {
        while (s.block <= s.at.to.block) {
            const block = &s.doc.blocks.items[s.block];
            const end = if (s.block == s.at.to.block) s.at.to.span + 1 else block.spans.items.len;
            if (!block.hasText() or s.span >= end) {
                s.block += 1;
                s.span = 0;
                continue;
            }
            s.span += 1;
            return &block.spans.items[s.span - 1];
        }
        return null;
    }
};

// Links the selection, the link around the caret, or else the address itself. Without an address it unlinks.
pub fn setLink(doc: *Doc, address: []const u8) !bool {
    const at = doc.selection() orelse return false;
    const target = try model.targetOf(doc.arena, address);
    if (!std.meta.eql(at.from, at.to)) {
        var each: Selected = .of(doc, at);
        while (each.next()) |span| span.link = target;
        return true;
    }
    const block = &doc.blocks.items[at.from.block];
    if (!block.hasText()) return false;
    const caret = &block.spans.items[at.from.span];
    if (caret.link.len > 0) {
        const old = caret.link;
        var from = at.from.span;
        while (from > 0 and std.mem.eql(u8, block.spans.items[from - 1].link, old)) from -= 1;
        for (block.spans.items[from..]) |*span| {
            if (!std.mem.eql(u8, span.link, old)) break;
            span.link = target;
        }
        return true;
    }
    if (target.len == 0) return false;
    try block.spans.insertSlice(doc.arena, at.from.span, &.{
        .{ .text = model.addressOf(target), .link = target, .marks = caret.marks },
        .{ .text = view.holder, .marks = caret.marks },
    });
    return true;
}

pub const Typed = enum { nothing, text, block };

// Markdown typed by hand takes effect when its last character is there.
pub fn applyTyped(doc: *Doc, tools: Tools) !Typed {
    const at = doc.selection() orelse return .nothing;
    if (!std.meta.eql(at.from, at.to)) return .nothing;
    const block = &doc.blocks.items[at.from.block];
    if (!block.hasText()) return .nothing;
    if (at.from.span == 0) return .nothing;
    const last = block.spans.items[at.from.span - 1];
    if (last.kind != .text or last.marks.code or last.link.len > 0) return .nothing;
    if (at.from.span == 1 and last.marks == Marks{}) if (typedStyle(block, last.text)) |typed| {
        if (if (typed == .divider) !tools.divider else !tools.hasStyle(typed.style.style)) return .nothing;
        const rest = hasContent(block.spans.items[1..]);
        if (typed == .divider) {
            if (rest or block.kind != .paragraph) return .nothing;
            _ = block.spans.orderedRemove(0);
            return if (try insertBlock(doc, .divider)) .block else .nothing;
        }
        if (typed.style.style == .code and rest) return .nothing;
        _ = block.spans.orderedRemove(0);
        const depth = if (block.kind == .item) block.kind.item.depth else 0;
        try restyle(doc, block, typed.style.style);
        if (block.kind == .item) {
            block.kind.item.depth = depth;
            block.kind.item.start = typed.style.start;
            if (typed.style.checked) block.kind.item.checked = true;
            block.kind.item.marker = typed.style.marker;
        }
        if (block.kind == .code) block.kind.code = typed.style.info;
        return .block;
    };
    return if (try typedMark(doc, block, at.from.span, last, tools)) .text else .nothing;
}

const TypedStyle = union(enum) {
    divider,
    style: struct { style: Style, start: u32 = 1, marker: u8 = '-', checked: bool = false, info: []const u8 = "" },
};

fn typedStyle(block: *const Block, text: []const u8) ?TypedStyle {
    const is_item = block.kind == .item;
    if (is_item and block.kind.item.checked != null) return null;
    for ([_]struct { []const u8, bool }{ .{ "[] ", false }, .{ "[ ] ", false }, .{ "[x] ", true } }) |one| {
        if (std.mem.eql(u8, text, one[0])) return .{ .style = .{ .style = .task, .checked = one[1] } };
    }
    if (block.kind != .paragraph) return null;
    if (std.mem.eql(u8, text, "---") or std.mem.eql(u8, text, "***")) return .divider;
    if (std.mem.cutPrefix(u8, text, "```")) |info| {
        // A language, then a space or Enter.
        if (info.len == 0 or info[info.len - 1] != ' ' or std.mem.findScalar(u8, info, '`') != null) return null;
        return .{ .style = .{ .style = .code, .info = std.mem.trim(u8, info, " ") } };
    }
    if (std.mem.eql(u8, text, "> ")) return .{ .style = .{ .style = .quote } };
    if (text.len < 2 or text[text.len - 1] != ' ') return null;
    const sign = text[0 .. text.len - 1];
    if (std.mem.findNone(u8, sign, "#") == null) return if (sign.len > 6) null else .{ .style = .{ .style = switch (sign.len) {
        1 => .h1,
        2 => .h2,
        3 => .h3,
        4 => .h4,
        5 => .h5,
        else => .h6,
    } } };
    if (sign.len == 1 and std.mem.findScalar(u8, "-*+", sign[0]) != null) return .{ .style = .{ .style = .bullet, .marker = sign[0] } };
    const end = sign[sign.len - 1];
    if (end != '.' and end != ')') return null;
    const start = std.fmt.parseInt(u32, sign[0 .. sign.len - 1], 10) catch return null;
    return .{ .style = .{ .style = .ordered, .start = start, .marker = end } };
}

// Enter after "```zig", which makes a code block of it.
pub fn applyFence(doc: *Doc) !bool {
    const at = doc.selection() orelse return false;
    if (!std.meta.eql(at.from, at.to)) return false;
    const block = &doc.blocks.items[at.from.block];
    if (block.kind != .paragraph or hasContent(block.spans.items[at.from.span..])) return false;
    const info = std.mem.cutPrefix(u8, try block.plain(doc.arena), "```") orelse return false;
    if (std.mem.findAny(u8, info, "`\n") != null) return false;
    block.kind = .{ .code = std.mem.trim(u8, info, " ") };
    block.spans = .empty;
    try block.spans.append(doc.arena, .{ .kind = .focus });
    return true;
}

fn typedMark(doc: *Doc, block: *Block, caret: usize, last: Span, tools: Tools) !bool {
    const text = last.text;
    if (tools.link) if (typedLink(text)) |link| {
        const target = std.mem.trim(u8, text[link.close + 2 .. text.len - 1], " ");
        return replaceTyped(doc, block, caret, last, link.open, .{ .text = text[link.open + 1 .. link.close], .marks = last.marks, .link = target });
    };
    for ([_]struct { []const u8, Mark }{ .{ "**", .strong }, .{ "__", .strong }, .{ "~~", .strike }, .{ "`", .code }, .{ "*", .em }, .{ "_", .em } }) |one| {
        const sign, const mark = one;
        if (!tools.hasMark(mark) or !std.mem.endsWith(u8, text, sign) or text.len <= sign.len * 2) continue;
        const end = text.len - sign.len;
        const open = std.mem.findLast(u8, text[0..end], sign) orelse continue;
        const inner = text[open + sign.len .. end];
        if (inner.len == 0 or (mark != .code and (inner[0] == ' ' or inner[inner.len - 1] == ' '))) continue;
        if (sign.len == 1 and mark == .em and ((open > 0 and text[open - 1] == sign[0]) or inner[inner.len - 1] == sign[0])) continue;
        // Inside of a word, `_` is a character like any other.
        if (sign[0] == '_' and open > 0 and std.ascii.isAlphanumeric(text[open - 1])) continue;
        return replaceTyped(doc, block, caret, last, open, .{ .text = inner, .marks = model.with(last.marks, mark, true) });
    }
    return false;
}

fn typedLink(text: []const u8) ?struct { open: usize, close: usize } {
    if (!std.mem.endsWith(u8, text, ")")) return null;
    const close = std.mem.findLast(u8, text, "](") orelse return null;
    const open = std.mem.findScalarLast(u8, text[0..close], '[') orelse return null;
    if (open + 1 == close or close + 3 >= text.len or (open > 0 and text[open - 1] == '!')) return null;
    return .{ .open = open, .close = close };
}

fn replaceTyped(doc: *Doc, block: *Block, caret: usize, last: Span, open: usize, span: Span) !bool {
    var before = last;
    before.text = last.text[0..open];
    // The caret goes on after the mark, not in it.
    var after = last;
    after.text = view.holder;
    block.spans.items[caret].marks = last.marks;
    block.spans.items[caret].link = "";
    try block.spans.replaceRange(doc.arena, caret - 1, 1, &.{ before, span, after });
    return true;
}

// What is typed after a "/" at the caret, for the menu.
pub fn slashOf(doc: *const Doc) ?[]const u8 {
    const at = doc.selection() orelse return null;
    if (!std.meta.eql(at.from, at.to) or at.from.span == 0) return null;
    const block = &doc.blocks.items[at.from.block];
    const last = block.spans.items[at.from.span - 1];
    if (!block.hasText() or last.kind != .text or last.marks.code or last.link.len > 0) return null;
    const slash = std.mem.findScalarLast(u8, last.text, '/') orelse return null;
    const query = last.text[slash + 1 ..];
    if (query.len > 24 or std.mem.findAny(u8, query, " \n") != null) return null;
    const starts = if (slash > 0) last.text[slash - 1] == ' ' or last.text[slash - 1] == '\n' else at.from.span == 1 or block.spans.items[at.from.span - 2].kind == .line_break;
    return if (starts) query else null;
}

pub fn dropSlash(doc: *Doc) bool {
    const query = slashOf(doc) orelse return false;
    const at = doc.selection().?.from;
    const span = &doc.blocks.items[at.block].spans.items[at.span - 1];
    span.text = span.text[0 .. span.text.len - query.len - 1];
    return true;
}

// The selected blocks, for the clipboard.
pub fn selected(doc: *const Doc) ![]const Block {
    const at = doc.selection() orelse return &.{};
    var out: std.ArrayList(Block) = .empty;
    for (at.from.block..at.to.block + 1) |b| {
        const block = doc.blocks.items[b];
        const from = if (b == at.from.block) at.from.span else 0;
        const to = if (b == at.to.block) at.to.span + 1 else block.spans.items.len;
        var copy: Block = .{ .kind = block.kind };
        for (block.spans.items[from..to]) |span| if (!span.isEnd()) try copy.spans.append(doc.arena, span);
        // Part of a block is only text.
        const is_part = at.from.block == at.to.block and (hasContent(block.spans.items[0..from]) or hasContent(block.spans.items[to..]));
        if (is_part) {
            if (block.isCode()) copy.spans = try linesOf(doc.arena, copy.spans.items);
            copy.kind = .paragraph;
        }
        try out.append(doc.arena, copy);
    }
    return out.items;
}

pub const Status = struct {
    tag: model.Tag = .paragraph,
    style: ?Style = .paragraph,
    marks: Marks = .{},
    // What stands in the parentheses of the link the selection is in.
    link: []const u8 = "",
    // The language of code, or the name of a callout.
    name: []const u8 = "",
    is_range: bool = false,
};

pub fn statusOf(doc: *const Doc) ?Status {
    const at = doc.selection() orelse return null;
    const block = &doc.blocks.items[at.from.block];
    var out: Status = .{
        .tag = block.kind,
        .style = for (std.enums.values(Style)) |style| {
            if (hasStyle(block, style)) break style;
        } else null,
        .name = switch (block.kind) {
            .code => |info| info[0 .. std.mem.findAny(u8, info, " \t{") orelse info.len],
            .callout => |name| name,
            else => "",
        },
        .is_range = !std.meta.eql(at.from, at.to),
    };
    const caret = block.spans.items[at.from.span];
    if (!out.is_range) {
        out.marks = caret.marks;
        out.link = caret.link;
        return out;
    }
    var all: ?Marks = null;
    var each: Selected = .of(@constCast(doc), at);
    while (each.next()) |span| if (span.kind == .text and std.mem.trim(u8, span.text, " \n").len > 0) {
        const bits: u4 = @bitCast(span.marks);
        all = if (all) |marks| @bitCast(bits & @as(u4, @bitCast(marks))) else span.marks;
        if (out.link.len == 0) out.link = span.link;
    };
    out.marks = all orelse .{};
    return out;
}

// The language of code, before anything else on its first line, or the name of a callout.
pub fn rename(doc: *Doc, name: []const u8) !bool {
    const at = doc.selection() orelse return false;
    const block = &doc.blocks.items[at.from.block];
    switch (block.kind) {
        .callout => |*old| old.* = try doc.arena.dupe(u8, name),
        .code => |*info| {
            const rest = info.*[std.mem.findAny(u8, info.*, " \t{") orelse info.len ..];
            info.* = try std.mem.concat(doc.arena, u8, &.{ name, rest });
        },
        else => return false,
    }
    return true;
}

pub fn toggleTask(doc: *Doc, i: usize) !bool {
    if (i >= doc.blocks.items.len) return false;
    const block = &doc.blocks.items[i];
    if (block.kind != .item) return false;
    block.kind.item.checked = !(block.kind.item.checked orelse return false);
    return true;
}

const std = @import("std");
const inlines = @import("inlines.zig");
const model = @import("model.zig");
const view = @import("view.zig");
const Tools = @import("commands.zig").Tools;
const max_depth = @import("blocks.zig").max_depth;
const Allocator = std.mem.Allocator;
const Block = model.Block;
const Doc = model.Doc;
const Item = model.Item;
const Kind = model.Kind;
const Mark = model.Mark;
const Marks = model.Marks;
const Span = model.Span;

// Tests write a caret as `^`, and the other end of a selection as `@`.
const Case = struct {
    arena: std.heap.ArenaAllocator,
    document: Document,

    const Document = @import("Document.zig");
    const html = @import("html.zig");

    fn init() Case {
        return .{ .arena = .init(std.testing.allocator), .document = .init(std.testing.allocator) };
    }

    fn deinit(case: *Case) void {
        case.document.deinit();
        case.arena.deinit();
    }

    fn doc(case: *Case, text: []const u8) !Doc {
        const arena = case.arena.allocator();
        const out: Doc = .{ .arena = arena, .blocks = try case.document.load(arena, text) };
        for (out.blocks.items) |*block| {
            var spans: std.ArrayList(Span) = .empty;
            for (block.spans.items) |span| {
                var rest = span;
                while (std.mem.findAny(u8, rest.text, "^@")) |i| {
                    var before = rest;
                    before.text = rest.text[0..i];
                    if (i > 0) try spans.append(arena, before);
                    try spans.append(arena, .{ .kind = if (rest.text[i] == '^') .focus else .anchor, .marks = rest.marks, .link = rest.link });
                    rest.text = rest.text[i + 1 ..];
                }
                if (rest.kind != .text or rest.text.len > 0) try spans.append(arena, rest);
            }
            block.spans = spans;
        }
        return out;
    }

    // Through the page and back, then as Markdown.
    fn expect(case: *Case, expected: []const u8, given: *Doc) !void {
        const arena = case.arena.allocator();
        const root = try view.write(arena, given.blocks.items, .{});
        const place = try html.selectionOf(arena, root);
        var out: std.Io.Writer.Allocating = .init(arena);
        try html.writeAll(&out.writer, root.children.items);
        const page = try html.parse(arena, out.written());
        if (place) |found| try html.mark(arena, page, found);
        const back = try view.read(arena, page, .own);
        for (back.items) |*block| for (block.spans.items) |*span| if (span.isEnd()) {
            span.text = if (span.kind == .focus) "^" else "@";
            span.kind = .text;
        };
        try std.testing.expectEqualStrings(expected, std.mem.trimEnd(u8, try case.document.save(arena, back.items), "\n"));
    }
};

fn expectEdit(before: []const u8, after: []const u8, op: anytype, args: anytype) !void {
    var case: Case = .init();
    defer case.deinit();
    var doc = try case.doc(before);
    errdefer std.debug.print("before: {s}\n", .{before});
    _ = try @call(.auto, op, .{&doc} ++ args);
    try case.expect(after, &doc);
}

test setStyle {
    try expectEdit("^text", "# ^text", setStyle, .{.h1});
    try expectEdit("# ^text", "^text", setStyle, .{.h1});
    try expectEdit("a@b\n\nc\n\nd^e\n\nf", "- a@b\n- c\n- d^e\n\nf", setStyle, .{.bullet});
    try expectEdit("- a@b\n- c^\n- d", "1. a@b\n2. c^\n- d", setStyle, .{.ordered});
    try expectEdit("- a\n- b^\n  - c", "- a\n\nb^\n\n- c", setStyle, .{.paragraph});
    try expectEdit("@a **b**\n\nc^", "```\n@a b\nc^\n```", setStyle, .{.code});
    try expectEdit("```zig\n@a\n*b*^\n```", "@a\\\n\\*b\\*^", setStyle, .{.paragraph});
    try expectEdit("@a\n\nb^", "> @a\n>\n> b^", setStyle, .{.quote});
    try expectEdit("^a", "> [!NOTE]\n> ^a", setStyle, .{.callout});
    try expectEdit("- ^a", "- [ ] ^a", setStyle, .{.task});
    try expectEdit("^", "- [ ] ^", setStyle, .{.task});
}

test indent {
    try expectEdit("- a\n- ^b\n  - c", "- a\n  - ^b\n    - c", indent, .{.in});
    try expectEdit("- ^a", "- ^a", indent, .{.in});
    try expectEdit("- a\n  - ^b\n    - c\n- d", "- a\n- ^b\n  - c\n- d", indent, .{.out});
    try expectEdit("1. a\n2. ^b\n3. c", "1. a\n   1. ^b\n2. c", indent, .{.in});
    try expectEdit("- a\n- @b\n- c^", "- a\n  - @b\n  - c^", indent, .{.in});
    try expectEdit("```\na\n^b\n```", "```\na\n    ^b\n```", indent, .{.in});
    try expectEdit("```\n@a\nb^\nc\n```", "```\n@    a\n    b^\nc\n```", indent, .{.in});
    try expectEdit("```\n    a\n    b^\n```", "```\n    a\nb^\n```", indent, .{.out});
}

test split {
    try expectEdit("one ^two", "one\n\n^two", split, .{});
    try expectEdit("a **b^c** d", "a **b**\n\n**^c** d", split, .{});
    try expectEdit("# Title^\n\ntext", "# Title\n\n^\n\ntext", split, .{});
    try expectEdit("# ^Title", "# ^Title", split, .{});
    try expectEdit("- a^b\n- c", "- a\n- ^b\n- c", split, .{});
    try expectEdit("- [x] a^", "- [x] a\n- [ ] ^", split, .{});
    try expectEdit("- a\n  - ^", "- a\n- ^", split, .{});
    try expectEdit("- a\n- ^\n- c", "- a\n\n^\n\n- c", split, .{});
    try expectEdit("> a^", "> a\\\n> ^", split, .{});
    try expectEdit("```\na^\n```", "```\na\n^\n```", split, .{});
    try expectEdit("```\na\n^\n```", "```\na\n```\n\n^", split, .{});
    try expectEdit("a@bc^d", "a\n\n^d", split, .{});
    try expectEdit("1. a^\n2. b", "1. a\n2. ^\n3. b", split, .{});
}

test joinBefore {
    try expectEdit("a\n\n^b", "a^b", joinBefore, .{});
    try expectEdit("## ^b", "^b", joinBefore, .{});
    try expectEdit("- a\n  - ^b", "- a\n- ^b", joinBefore, .{});
    try expectEdit("- a\n- ^b", "- a\n\n^b", joinBefore, .{});
    try expectEdit("---\n\n^b", "^b", joinBefore, .{});
    try expectEdit("```\na\n```\n\n^", "```\na^\n```", joinBefore, .{});
    try expectEdit("![](a.png)\n\n^b", "![](a.png)\n\n^b", joinBefore, .{});
    try expectEdit("a\n\nb^c", "a\n\nb^c", joinBefore, .{});
}

test joinAfter {
    try expectEdit("a^\n\nb", "a^b", joinAfter, .{});
    try expectEdit("- a^\n- b", "- a^b", joinAfter, .{});
    try expectEdit("a^\n\n---\n\nb", "a^\n\nb", joinAfter, .{});
    try expectEdit("a^b\n\nc", "a^b\n\nc", joinAfter, .{});
}

test deleteSelection {
    try expectEdit("a@b\n\nc\n\nd^e", "a^e", deleteSelection, .{});
    try expectEdit("# @a\n\nb^", "^", deleteSelection, .{});
    try expectEdit("# a^b\n\n- c@d", "# a^d", deleteSelection, .{});
    try expectEdit("```\na@b\n```\n\nc^ *d*", "```\na^ d\n```", deleteSelection, .{});
    try expectEdit("**a@b** c^ d", "**a^** d", deleteSelection, .{});
}

test insertText {
    try expectEdit("a@b^c", "ax\\\ny^c", insertText, .{"x\ny"});
    try expectEdit("**a^b**", "**ax^b**", insertText, .{"x"});
    try expectEdit("```\na^\n```", "```\nax\ny^\n```", insertText, .{"x\ny"});
}

test toggleMark {
    try expectEdit("a @b^ c", "a **@b^** c", toggleMark, .{.strong});
    try expectEdit("a **@b^** c", "a @b^ c", toggleMark, .{.strong});
    try expectEdit("**a @b^ c**", "**a** @b^ **c**", toggleMark, .{.strong});
    try expectEdit("@a\n\nb^", "*@a*\n\n*b^*", toggleMark, .{.em});
    try expectEdit("a ^b", "a **^**b", toggleMark, .{.strong});
}

test setLink {
    try expectEdit("a @b^", "a [@b^](/x)", setLink, .{"/x"});
    try expectEdit("a [b^c *d*](/x) e", "a [b^c *d*](/y) e", setLink, .{"/y"});
    try expectEdit("a [b^c](/x) e", "a b^c e", setLink, .{""});
    try expectEdit("a ^", "a https://e.com/x^", setLink, .{"https://e.com/x"});
}

test applyTyped {
    for ([_][2][]const u8{
        .{ "a **b**^", "a **b**^" },
        .{ "a \\*b\\*^ c", "a *b*^ c" },
        .{ "a \\`b\\`^", "a `b`^" },
        .{ "a \\~\\~b\\~\\~^", "a ~~b~~^" },
        .{ "\\[a](/b)^ c", "[a](/b)^ c" },
        .{ "snake\\_case\\_^", "snake\\_case\\_^" },
        .{ "2 * 3 *^", "2 * 3 *^" },
        .{ "\\*a*^", "*a*^" },
    }) |pair| try expectEdit(pair[0], pair[1], applyTyped, .{Tools{}});
    for ([_][2][]const u8{
        .{ "# ", "# ^" }, .{ "### ", "### ^" },   .{ "- ", "- ^" },                 .{ "* ", "* ^" },       .{ "7) ", "7) ^" },
        .{ "> ", "> ^" }, .{ "---", "---\n\n^" }, .{ "```zig ", "```zig\n^\n```" }, .{ "[x] ", "- [x] ^" }, .{ "-", "-^" },
    }) |pair| {
        var case: Case = .init();
        defer case.deinit();
        var doc = try case.doc("^");
        _ = try insertText(&doc, pair[0]);
        _ = try applyTyped(&doc, Tools{});
        try case.expect(pair[1], &doc);
    }
}

test insertBlocks {
    for ([_][3][]const u8{
        .{ "a^b", "*x*", "a*x*^b" },
        .{ "a^b", "x\n\ny", "ax\n\ny^b" },
        .{ "a^b", "- x\n- y", "a\n\n- x\n- y^b" },
        .{ "^", "# x\n\ny", "# x\n\ny^" },
        .{ "- a\n  - ^", "- x\n  - y", "- a\n  - x\n    - y^" },
        .{ "a^", "![](b.png)", "a\n\n![](b.png)\n\n^" },
        .{ "a^b", "```\nx\n```", "a\n\n```\nx^\n```\n\nb" },
        .{ "```\na^\n```", "# x\n\n*y*", "```\nax\ny^\n```" },
    }) |one| {
        var case: Case = .init();
        defer case.deinit();
        var doc = try case.doc(one[0]);
        const pasted = try case.document.load(case.arena.allocator(), one[1]);
        _ = try insertBlocks(&doc, pasted.items);
        errdefer std.debug.print("{s} into {s}\n", .{ one[1], one[0] });
        try case.expect(one[2], &doc);
    }
}

test isMarkdown {
    var case: Case = .init();
    defer case.deinit();
    for ([_]struct { []const u8, bool }{ .{ "plain\n\ntext https://e.com/x", false }, .{ "a **b**", true }, .{ "- a", true }, .{ "[a](/b)", true }, .{ "a_b_c 2 * 3", false } }) |one| {
        try std.testing.expectEqual(one[1], isMarkdown((try case.document.load(case.arena.allocator(), one[0])).items));
    }
}

test slashOf {
    var case: Case = .init();
    defer case.deinit();
    for ([_]struct { []const u8, ?[]const u8 }{ .{ "/^", "" }, .{ "/he^", "he" }, .{ "a /h^", "h" }, .{ "a/h^", null }, .{ "/a b^", null }, .{ "`/a^`", null } }) |one| {
        var doc = try case.doc(one[0]);
        try std.testing.expectEqualDeep(one[1], slashOf(&doc));
    }
}

test statusOf {
    var case: Case = .init();
    defer case.deinit();
    var doc = try case.doc("a **@b *c^* d**");
    try std.testing.expectEqual(Marks{ .strong = true }, statusOf(&doc).?.marks);
    doc = try case.doc("```zig x\n^\n```");
    try std.testing.expectEqualStrings("zig", statusOf(&doc).?.name);
    _ = try rename(&doc, "c");
    try std.testing.expectEqualStrings("c x", doc.blocks.items[0].kind.code);
}

// Any key at any place, over and over. Nothing may crash, and what is left has to be Markdown that reads the same.
test "random edits" {
    var random: std.Random.DefaultPrng = .init(3);
    const r = random.random();
    const text = "# T^itle\n\nSome **bold *and* text** with [a link](/x).\n\n- one\n- two\n  1. three\n  2. four\n- [ ] five\n\n> quote\n> more\n\n> [!TIP]\n> x\n\n```zig\ncode\n  more\n```\n\n![](a.png)\n\n---\n\n| a |\n|---|\n\nlast";
    for (0..150) |_| {
        var case: Case = .init();
        defer case.deinit();
        const arena = case.arena.allocator();
        var doc = try case.doc(text);
        const pasted = try case.document.load(arena, "x **y**\n\n- a\n  - b\n\n![](b.png)");
        for (0..30) |_| {
            switch (r.uintLessThan(u8, 14)) {
                0 => _ = try split(&doc),
                1 => _ = try breakLine(&doc),
                2 => _ = try joinBefore(&doc),
                3 => _ = try joinAfter(&doc),
                4 => _ = try indent(&doc, .in),
                5 => _ = try indent(&doc, .out),
                6 => _ = try setStyle(&doc, r.enumValue(Style)),
                7 => _ = try toggleMark(&doc, r.enumValue(Mark)),
                8 => _ = try setLink(&doc, if (r.boolean()) "/y z" else ""),
                9 => _ = try insertBlocks(&doc, pasted.items),
                10 => _ = try insertText(&doc, ([_][]const u8{ "a", " ", "**", "- ", "\n", "/", "`" })[r.uintLessThan(usize, 7)]),
                11 => _ = try applyTyped(&doc, Tools{}),
                12 => _ = try leave(&doc),
                else => _ = try selected(&doc),
            }
            // Through the page, with the selection somewhere else in it.
            const root = try view.write(arena, doc.blocks.items, .{});
            try std.testing.expect(try Case.html.selectionOf(arena, root) != null);
            var out: std.Io.Writer.Allocating = .init(arena);
            try Case.html.writeAll(&out.writer, root.children.items);
            const page = try Case.html.parse(arena, out.written());
            const ends = [2]Case.html.Point{ try placeIn(arena, page, r), try placeIn(arena, page, r) };
            try Case.html.mark(arena, page, .{ .anchor = if (r.boolean()) ends[1] else ends[0], .focus = ends[1] });
            doc.blocks = try view.read(arena, page, .own);
            try std.testing.expect(doc.selection() != null);
        }
        const saved = try case.document.save(arena, doc.blocks.items);
        var again: Case.Document = .init(std.testing.allocator);
        defer again.deinit();
        errdefer std.debug.print("saved:\n{s}\n", .{saved});
        const loaded = try again.load(arena, saved);
        try std.testing.expectEqualStrings(saved, try again.save(arena, loaded.items));
    }
}

fn placeIn(arena: Allocator, root: *const @import("html.zig").Node, r: std.Random) !@import("html.zig").Point {
    var path: std.ArrayList(u32) = .empty;
    var node = root;
    while (node.children.items.len > 0) {
        const i = r.uintLessThan(usize, node.children.items.len);
        node = node.children.items[i];
        try path.append(arena, @intCast(i));
    }
    return .{ .path = path.items, .offset = if (node.tag.len == 0) r.uintAtMost(u32, @intCast(node.text.len)) else 0 };
}
