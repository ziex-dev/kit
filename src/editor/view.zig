// Blocks as the page shows them, and back. What Markdown says beyond that travels in `data-` attributes.
pub const Resolve = *const fn (address: []const u8, buffer: []u8) []const u8;

pub fn identity(address: []const u8, _: []u8) []const u8 {
    return address;
}

pub const Options = struct {
    // From the address of an image in the text to one the browser can load.
    resolve: Resolve = identity,
};

pub fn write(arena: Allocator, blocks: []const Block, options: Options) Allocator.Error!*Node {
    var w: Writer = .{ .arena = arena, .options = options, .root = try html.element(arena, "#root") };
    for (blocks) |*block| try w.block(block);
    return w.root;
}

const Writer = struct {
    arena: Allocator,
    options: Options,
    root: *Node,
    lists: [max_depth]Open = undefined,
    depth: usize = 0,

    const Open = struct { list: *Node, item: Item };

    fn block(w: *Writer, one: *const Block) !void {
        if (one.kind != .item) w.depth = 0;
        switch (one.kind) {
            .paragraph => try w.text(try w.add("p", one), one),
            .heading => |level| try w.text(try w.add(switch (level) {
                1 => "h1",
                2 => "h2",
                3 => "h3",
                4 => "h4",
                5 => "h5",
                else => "h6",
            }, one), one),
            .quote => try w.text(try w.add("blockquote", one), one),
            .callout => |name| {
                const node = try w.add("blockquote", one);
                try node.set(w.arena, "data-kind", name);
                try w.text(node, one);
            },
            .item => |item| try w.listItem(one, item),
            .code, .raw => {
                const node = try w.add("pre", one);
                if (one.kind == .raw) {
                    try node.set(w.arena, "data-raw", "");
                } else try node.set(w.arena, "data-info", one.kind.code);
                const inner = try w.child(node, "code");
                // Colors it, without elements the text would have to keep clear of.
                if (one.kind == .code) if (std.mem.sliceTo(one.kind.code, ' ').len > 0) try inner.set(w.arena, "data-syntax", std.mem.sliceTo(one.kind.code, ' '));
                for (one.spans.items) |span| switch (span.kind) {
                    .anchor, .focus => try w.end(inner, span),
                    .line_break => try w.put(inner, "\n"),
                    else => try w.put(inner, span.text),
                };
                // A last line needs an end to be there.
                try w.put(inner, "\n");
            },
            .divider, .image => {
                for (one.spans.items) |span| if (span.isEnd()) try w.end(w.root, span);
                if (one.kind == .divider) _ = try w.add("hr", one) else try w.figure(one, one.kind.image);
            },
        }
    }

    fn add(w: *Writer, tag: []const u8, one: *const Block) !*Node {
        const node = try w.child(w.root, tag);
        try w.setSource(node, one);
        return node;
    }

    fn child(w: *Writer, parent: *Node, tag: []const u8) !*Node {
        const node = try html.element(w.arena, tag);
        try parent.children.append(w.arena, node);
        return node;
    }

    fn put(w: *Writer, parent: *Node, content: []const u8) !void {
        if (content.len > 0) try parent.children.append(w.arena, try html.textNode(w.arena, content));
    }

    fn end(w: *Writer, parent: *Node, span: Span) !void {
        _ = try w.child(parent, if (span.kind == .anchor) html.anchor else html.focus);
    }

    fn setSource(w: *Writer, node: *Node, one: *const Block) !void {
        if (one.source) |source| try node.set(w.arena, "data-i", try std.fmt.allocPrint(w.arena, "{d}", .{source}));
    }

    fn listItem(w: *Writer, one: *const Block, item: Item) !void {
        const depth = @min(item.depth, w.depth, max_depth - 1);
        if (w.depth > depth + 1) w.depth = depth + 1;
        if (w.depth <= depth or !w.lists[depth].item.isSameList(item)) {
            const parent = if (depth == 0) w.root else lastOf(w.lists[depth - 1].list);
            const list = try w.child(parent, if (item.ordered) "ol" else "ul");
            if (item.ordered and item.start != 1) try list.set(w.arena, "start", try std.fmt.allocPrint(w.arena, "{d}", .{item.start}));
            const usual: u8 = if (item.ordered) '.' else '-';
            if (item.marker != usual) try list.set(w.arena, "data-mark", try w.arena.dupe(u8, &.{item.marker}));
            w.lists[depth] = .{ .list = list, .item = item };
            w.depth = depth + 1;
        }
        const node = try w.child(w.lists[depth].list, "li");
        try w.setSource(node, one);
        if (item.checked) |checked| try node.set(w.arena, "data-task", if (checked) "true" else "false");
        try w.text(node, one);
    }

    fn lastOf(list: *Node) *Node {
        return list.children.items[list.children.items.len - 1];
    }

    fn figure(w: *Writer, one: *const Block, image: model.Image) !void {
        const node = try w.add("figure", one);
        try node.set(w.arena, "contenteditable", "false");
        if (image.upload) |id| {
            try node.set(w.arena, "data-upload", try std.fmt.allocPrint(w.arena, "{d}", .{id}));
            return w.put(node, "Uploading…");
        }
        try w.picture(node, image.alt, image.target);
    }

    fn picture(w: *Writer, parent: *Node, alt: []const u8, target: []const u8) !void {
        const node = try w.child(parent, "img");
        var buffer: [2048]u8 = undefined;
        const address = w.options.resolve(model.addressOf(target), &buffer);
        if (isPicture(address)) try node.set(w.arena, "src", try w.arena.dupe(u8, address));
        try node.set(w.arena, "alt", alt);
        try node.set(w.arena, "data-target", target);
    }

    fn text(w: *Writer, node: *Node, one: *const Block) !void {
        const spans = try spaced(w.arena, one.spans.items);
        try w.nested(node, spans, .{}, "");
        // Without anything after it, a break can't be seen, and an empty block has no height.
        var i = spans.len;
        while (i > 0 and spans[i - 1].isEnd()) i -= 1;
        if (i == 0 or spans[i - 1].kind == .line_break) _ = try w.child(node, "br");
    }

    fn nested(w: *Writer, parent: *Node, spans: []const Span, open: Marks, link: []const u8) Allocator.Error!void {
        var i: usize = 0;
        while (i < spans.len) {
            const span = spans[i];
            // What goes on the longest goes around the others.
            var tag: []const u8 = "";
            var next = open;
            var end_at = i;
            if (span.link.len > 0 and link.len == 0) {
                while (end_at < spans.len and std.mem.eql(u8, spans[end_at].link, span.link)) end_at += 1;
                tag = "a";
            }
            for ([_]struct { Mark, []const u8 }{ .{ .strong, "strong" }, .{ .em, "em" }, .{ .strike, "s" }, .{ .code, "code" } }) |one| {
                if (!model.has(span.marks, one[0]) or model.has(open, one[0])) continue;
                var to = i;
                while (to < spans.len and model.has(spans[to].marks, one[0])) to += 1;
                if (to <= end_at) continue;
                end_at = to;
                tag = one[1];
                next = model.with(open, one[0], true);
            }
            if (tag.len > 0) {
                const node = try w.child(parent, tag);
                const is_link = tag.len == 1 and tag[0] == 'a';
                if (is_link) {
                    const address = model.addressOf(span.link);
                    if (isSafe(address)) try node.set(w.arena, "href", address);
                    try node.set(w.arena, "data-target", span.link);
                }
                try w.nested(node, spans[i..end_at], next, if (is_link) span.link else link);
                i = end_at;
                continue;
            }
            switch (span.kind) {
                .text => try w.put(parent, span.text),
                .line_break => {
                    const node = try w.child(parent, "br");
                    if (span.text.len > 0) try node.set(w.arena, "data-raw", span.text);
                },
                .image => try w.picture(parent, span.text, span.target),
                .verbatim => {
                    const node = try w.child(parent, "span");
                    try node.set(w.arena, "data-raw", "");
                    try w.put(node, span.text);
                },
                .anchor, .focus => try w.end(parent, span),
            }
            i += 1;
        }
    }
};

// A page drops spaces at the edges of a block and next to each other, except for these.
const fixed_space = "\u{a0}";

fn spaced(arena: Allocator, spans: []const Span) ![]Span {
    const out = try arena.dupe(Span, spans);
    var after_space = true;
    for (out, 0..) |*span, s| switch (span.kind) {
        .text => {
            var text: std.ArrayList(u8) = .empty;
            for (span.text, 0..) |c, i| {
                const is_last = i + 1 == span.text.len and !goesOn(spans[s + 1 ..]);
                if (c == ' ' and (after_space or is_last)) {
                    try text.appendSlice(arena, fixed_space);
                    after_space = false;
                } else {
                    try text.append(arena, c);
                    after_space = c == ' ' or c == '\n';
                }
            }
            span.text = text.items;
        },
        .line_break => after_space = true,
        .image, .verbatim => after_space = false,
        .anchor, .focus => {},
    };
    return out;
}

fn goesOn(rest: []const Span) bool {
    for (rest) |span| if (!span.isEnd()) return span.kind != .line_break;
    return false;
}

fn isPicture(address: []const u8) bool {
    return isSafe(address) or std.mem.startsWith(u8, address, "data:image/") or std.mem.startsWith(u8, address, "blob:");
}

// `foreign` HTML was copied somewhere else, so it may look like anything and its line ends are spaces.
pub fn read(arena: Allocator, root: *const Node, origin: enum { own, foreign }) Allocator.Error!std.ArrayList(Block) {
    var r: Reader = .{ .arena = arena, .is_foreign = origin == .foreign };
    try r.container(root, 0);
    if (r.ends.items.len > 0) {
        if (r.blocks.items.len == 0) try r.blocks.append(arena, .{});
        try r.blocks.items[r.blocks.items.len - 1].spans.appendSlice(arena, r.ends.items);
    }
    return r.blocks;
}

const Reader = struct {
    arena: Allocator,
    is_foreign: bool,
    blocks: std.ArrayList(Block) = .empty,
    // Ends of the selection between blocks, for the block that follows.
    ends: std.ArrayList(Span) = .empty,

    const Spans = std.ArrayList(Span);

    fn container(r: *Reader, node: *const Node, depth: u8) Allocator.Error!void {
        // Text between the blocks is a paragraph.
        var run: Spans = .empty;
        for (node.children.items) |child| {
            if (isBlockTag(child)) {
                try r.flush(&run);
                try r.block(child, depth);
            } else if (hasBlock(child)) {
                try r.flush(&run);
                try r.container(child, depth);
            } else if (run.items.len == 0 and isEnd(child)) {
                try r.ends.append(r.arena, endOf(child, .{}, ""));
            } else if (run.items.len > 0 or !isBlankText(child)) try r.inlineOf(child, .{}, "", &run);
        }
        try r.flush(&run);
    }

    fn flush(r: *Reader, run: *Spans) !void {
        if (run.items.len == 0) return;
        try r.add(null, .paragraph, run.*);
        run.* = .empty;
    }

    fn add(r: *Reader, node: ?*const Node, kind: Kind, spans: Spans) !void {
        var all: Spans = .empty;
        try all.appendSlice(r.arena, r.ends.items);
        r.ends = .empty;
        try all.appendSlice(r.arena, spans.items);
        const source = if (node) |one| one.number("data-i") else null;
        try r.blocks.append(r.arena, .{ .kind = kind, .spans = all, .source = if (r.is_foreign) null else source });
    }

    // The ends in something that has no text of its own.
    fn endsIn(r: *Reader, node: *const Node, out: *Spans) Allocator.Error!void {
        for (node.children.items) |child| {
            if (isEnd(child)) try out.append(r.arena, endOf(child, .{}, "")) else try r.endsIn(child, out);
        }
    }

    fn block(r: *Reader, node: *const Node, depth: u8) Allocator.Error!void {
        if (node.isAny(&.{ "hr", "figure" })) try r.endsIn(node, &r.ends);
        if (node.isAny(&.{ "ul", "ol" })) return r.list(node, depth);
        if (node.is("pre")) return r.code(node);
        if (node.is("hr")) return r.add(node, .divider, .empty);
        if (node.is("table")) return r.table(node);
        if (node.is("figure")) return r.figure(node);
        const kind: Kind = if (node.tag.len == 2 and node.tag[0] == 'h' and node.tag[1] >= '1' and node.tag[1] <= '6')
            .{ .heading = node.tag[1] - '0' }
        else if (node.is("blockquote"))
            if (node.attr("data-kind")) |name| .{ .callout = name } else .quote
        else
            .paragraph;
        if (kind == .paragraph) for (node.children.items) |child| if (isBlockTag(child)) return r.container(node, depth);
        const spans = try r.contentOf(node);
        if (r.is_foreign and spans.items.len == 0) return;
        try r.add(node, kind, spans);
    }

    fn contentOf(r: *Reader, node: *const Node) !Spans {
        var spans: Spans = .empty;
        for (node.children.items) |child| {
            if (node.is("li") and child.isAny(&.{ "ul", "ol" })) continue;
            try r.inlineOf(child, .{}, "", &spans);
        }
        dropFiller(&spans);
        return spans;
    }

    // The `<br>` that keeps a block open, or shows the break before it.
    fn dropFiller(spans: *Spans) void {
        var i = spans.items.len;
        while (i > 0) : (i -= 1) {
            const span = spans.items[i - 1];
            if (span.isEnd()) continue;
            if (span.kind == .line_break and span.text.len == 0) _ = spans.orderedRemove(i - 1);
            return;
        }
    }

    fn list(r: *Reader, node: *const Node, depth: u8) Allocator.Error!void {
        const ordered = node.is("ol");
        const mark = node.attr("data-mark") orelse "";
        for (node.children.items) |child| {
            if (child.isAny(&.{ "ul", "ol" })) {
                try r.list(child, @min(depth + 1, max_depth - 1));
                continue;
            }
            if (isEnd(child)) {
                try r.ends.append(r.arena, endOf(child, .{}, ""));
                continue;
            }
            if (isBlankText(child) or !child.is("li")) continue;
            try r.add(child, .{ .item = .{
                .depth = depth,
                .ordered = ordered,
                .marker = if (mark.len == 1) mark[0] else if (ordered) '.' else '-',
                .start = node.number("start") orelse 1,
                .checked = checkedOf(child),
            } }, try r.contentOf(child));
            for (child.children.items) |inner| if (inner.isAny(&.{ "ul", "ol" })) try r.list(inner, @min(depth + 1, max_depth - 1));
        }
    }

    fn checkedOf(node: *const Node) ?bool {
        if (node.attr("data-task")) |value| return std.mem.eql(u8, value, "true");
        for (node.children.items) |child| {
            if (child.is("input") and std.mem.eql(u8, child.attr("type") orelse "", "checkbox")) return child.attr("checked") != null;
            if (child.isAny(&.{ "p", "label" })) if (checkedOf(child)) |checked| return checked;
        }
        return null;
    }

    fn code(r: *Reader, node: *const Node) !void {
        var spans: Spans = .empty;
        try r.codeText(node, &spans);
        var i = spans.items.len;
        while (i > 0) : (i -= 1) {
            const span = &spans.items[i - 1];
            if (span.isEnd()) continue;
            span.text = std.mem.cutSuffix(u8, span.text, "\n") orelse span.text;
            break;
        }
        const info = node.attr("data-info") orelse languageOf(node);
        try r.add(node, if (!r.is_foreign and node.attr("data-raw") != null) .raw else .{ .code = info }, spans);
    }

    // `<code class="language-zig">`, as most sites write it.
    fn languageOf(node: *const Node) []const u8 {
        for ([_]*const Node{ node, if (node.children.items.len > 0) node.children.items[0] else node }) |one| {
            var names = std.mem.tokenizeScalar(u8, one.attr("class") orelse "", ' ');
            while (names.next()) |name| if (std.mem.cutPrefix(u8, name, "language-")) |language| return language;
        }
        return "";
    }

    fn codeText(r: *Reader, node: *const Node, out: *Spans) Allocator.Error!void {
        for (node.children.items) |child| {
            if (isEnd(child)) {
                try out.append(r.arena, endOf(child, .{}, ""));
            } else if (child.tag.len == 0) {
                try inlines.append(r.arena, out, .{ .text = try tidy(r.arena, child.text) });
            } else if (child.is("br")) {
                try inlines.append(r.arena, out, .{ .text = "\n" });
            } else {
                // Some browsers put each line in a block of its own.
                if (child.isAny(&.{ "div", "p" }) and out.items.len > 0 and !std.mem.endsWith(u8, out.items[out.items.len - 1].text, "\n")) {
                    try inlines.append(r.arena, out, .{ .text = "\n" });
                }
                try r.codeText(child, out);
            }
        }
    }

    fn figure(r: *Reader, node: *const Node) !void {
        if (node.number("data-upload")) |id| return r.add(node, .{ .image = .{ .upload = id } }, .empty);
        const picture = firstOf(node, "img") orelse return r.container(node, 0);
        const span = try r.pictureOf(picture, .{}, "") orelse return;
        try r.add(node, .{ .image = .{ .alt = span.text, .target = span.target } }, .empty);
    }

    fn firstOf(node: *const Node, tag: []const u8) ?*const Node {
        for (node.children.items) |child| {
            if (child.is(tag)) return child;
            if (firstOf(child, tag)) |found| return found;
        }
        return null;
    }

    fn pictureOf(r: *Reader, node: *const Node, marks: Marks, link: []const u8) !?Span {
        const own = if (r.is_foreign) null else node.attr("data-target");
        const address = node.attr("src") orelse "";
        // A pasted picture without an address of its own would put all of its bytes in the text.
        if (own == null and !isSafe(address)) return null;
        return .{ .kind = .image, .text = node.attr("alt") orelse "", .target = own orelse try model.targetOf(r.arena, address), .marks = marks, .link = link };
    }

    // Kept as Markdown, since the editor has no form for it.
    fn table(r: *Reader, node: *const Node) !void {
        var out: std.ArrayList(u8) = .empty;
        var rows: usize = 0;
        try r.rowsOf(node, &out, &rows);
        var spans: Spans = .empty;
        try spans.append(r.arena, .{ .text = std.mem.trimEnd(u8, out.items, "\n") });
        if (rows > 0) try r.add(null, .raw, spans);
    }

    fn rowsOf(r: *Reader, node: *const Node, out: *std.ArrayList(u8), rows: *usize) Allocator.Error!void {
        for (node.children.items) |child| {
            if (!child.is("tr")) {
                try r.rowsOf(child, out, rows);
                continue;
            }
            var cells: usize = 0;
            for (child.children.items) |cell| if (cell.isAny(&.{ "td", "th" })) {
                var text: std.ArrayList(u8) = .empty;
                try inlines.write(r.arena, &text, (try r.contentOf(cell)).items);
                const one_line = try std.mem.replaceOwned(u8, r.arena, text.items, "\\\n", " ");
                std.mem.replaceScalar(u8, one_line, '\n', ' ');
                for ([_][]const u8{ "| ", try std.mem.replaceOwned(u8, r.arena, one_line, "|", "\\|"), " " }) |part| try out.appendSlice(r.arena, part);
                cells += 1;
            };
            if (cells == 0) continue;
            try out.appendSlice(r.arena, "|\n");
            if (rows.* == 0) {
                for (0..cells) |_| try out.appendSlice(r.arena, "| --- ");
                try out.appendSlice(r.arena, "|\n");
            }
            rows.* += 1;
        }
    }

    fn inlineOf(r: *Reader, node: *const Node, marks: Marks, link: []const u8, out: *Spans) Allocator.Error!void {
        if (node.tag.len == 0) {
            const text = if (r.is_foreign) try collapsed(r.arena, node.text, out.items) else try tidy(r.arena, node.text);
            if (text.len > 0) try inlines.append(r.arena, out, .{ .text = text, .marks = marks, .link = link });
            return;
        }
        if (isEnd(node)) return out.append(r.arena, endOf(node, marks, link));
        if (node.tag[0] == '#' or node.isAny(&.{ "script", "style", "head", "title", "meta", "link", "template", "input", "select", "textarea", "button", "svg" })) return;
        if (node.isAny(&.{ "br", "img" })) try r.endsIn(node, out);
        if (node.is("br")) return out.append(r.arena, .{ .kind = .line_break, .text = if (r.is_foreign) "" else node.attr("data-raw") orelse "", .marks = marks, .link = link });
        if (node.is("img")) {
            if (try r.pictureOf(node, marks, link)) |span| try out.append(r.arena, span);
            return;
        }
        if (!r.is_foreign and node.is("span") and node.attr("data-raw") != null) {
            const first = out.items.len;
            for (node.children.items) |child| try r.inlineOf(child, marks, link, out);
            // Text joined to the span before it is new text.
            for (out.items[first..]) |*span| if (span.kind == .text) {
                span.kind = .verbatim;
            };
            return;
        }
        var inner = marks;
        var target = link;
        if (node.isAny(&.{ "strong", "b" })) inner.strong = true;
        if (node.isAny(&.{ "em", "i" })) inner.em = true;
        if (node.isAny(&.{ "s", "del", "strike" })) inner.strike = true;
        if (node.isAny(&.{ "code", "tt", "samp" })) inner.code = true;
        if (node.is("a")) target = try r.linkOf(node);
        if (r.is_foreign) if (node.attr("style")) |style| {
            // Google Docs writes all of its marks as styles, inside a `<b>` that isn't bold.
            if (std.mem.find(u8, style, "font-weight:")) |at| {
                const weight = std.mem.trimStart(u8, style[at + "font-weight:".len ..], " ");
                inner.strong = std.mem.startsWith(u8, weight, "bold") or (weight.len > 0 and weight[0] >= '6' and weight[0] <= '9');
            }
            if (std.mem.find(u8, style, "font-style:italic") != null or std.mem.find(u8, style, "font-style: italic") != null) inner.em = true;
        };
        if (isBlockTag(node)) {
            const breaks: usize = if (node.is("p")) 2 else 1;
            if (hasContent(out.items)) try out.appendNTimes(r.arena, .{ .kind = .line_break }, breaks);
        }
        for (node.children.items) |child| try r.inlineOf(child, inner, target, out);
    }

    fn linkOf(r: *Reader, node: *const Node) ![]const u8 {
        const href = node.attr("href") orelse "";
        if (!r.is_foreign) if (node.attr("data-target")) |target| return target;
        return if (isSafe(href)) model.targetOf(r.arena, href) else "";
    }
};

fn hasContent(spans: []const Span) bool {
    for (spans) |span| if (!span.isEnd()) return true;
    return false;
}

fn isEnd(node: *const Node) bool {
    return node.is(html.anchor) or node.is(html.focus);
}

fn endOf(node: *const Node, marks: Marks, link: []const u8) Span {
    return .{ .kind = if (node.is(html.anchor)) .anchor else .focus, .marks = marks, .link = link };
}

fn isBlankText(node: *const Node) bool {
    if (node.is("#comment")) return true;
    return node.tag.len == 0 and std.mem.trim(u8, node.text, " \t\r\n").len == 0;
}

// Not a character of the text: it holds the caret next to, not in, a mark.
pub const holder = "\u{feff}";

fn tidy(arena: Allocator, text: []const u8) ![]const u8 {
    if (std.mem.findAny(u8, text, "\xa0\xef\r") == null) return text;
    const spaces = try std.mem.replaceOwned(u8, arena, text, fixed_space, " ");
    const held = try std.mem.replaceOwned(u8, arena, spaces, holder, "");
    return std.mem.replaceOwned(u8, arena, held, "\r", "");
}

fn collapsed(arena: Allocator, text: []const u8, before: []const Span) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    var after_space = before.len == 0 or before[before.len - 1].kind == .line_break or std.mem.endsWith(u8, before[before.len - 1].text, " ");
    for (try tidy(arena, text)) |c| {
        const is_space = std.ascii.isWhitespace(c);
        if (!is_space) try out.append(arena, c) else if (!after_space) try out.append(arena, ' ');
        after_space = is_space;
    }
    return out.items;
}

fn hasBlock(node: *const Node) bool {
    for (node.children.items) |child| if (isBlockTag(child) or hasBlock(child)) return true;
    return false;
}

fn isBlockTag(node: *const Node) bool {
    return node.isAny(&.{
        "p",          "div",     "h1",      "h2",   "h3",     "h4",     "h5",    "h6",  "ul",      "ol", "pre", "blockquote", "figure",  "hr",
        "table",      "section", "article", "main", "header", "footer", "aside", "nav", "address", "dl", "dt",  "dd",         "details", "summary",
        "figcaption", "body",    "html",    "form", "li",
    });
}

const std = @import("std");
const html = @import("html.zig");
const inlines = @import("inlines.zig");
const model = @import("model.zig");
const isSafe = @import("../markdown/parse.zig").isSafe;
const max_depth = @import("blocks.zig").max_depth;
const Allocator = std.mem.Allocator;
const Block = model.Block;
const Item = model.Item;
const Kind = model.Kind;
const Mark = model.Mark;
const Marks = model.Marks;
const Node = html.Node;
const Span = model.Span;

fn htmlOf(arena: Allocator, text: []const u8) ![]const u8 {
    const root = try write(arena, (try @import("blocks.zig").parse(arena, text)).blocks, .{});
    var out: std.Io.Writer.Allocating = .init(arena);
    try html.writeAll(&out.writer, root.children.items);
    return out.written();
}

test write {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    for ([_][2][]const u8{
        .{ "a **b *c*** `d`", "<p>a <strong>b <em>c</em></strong> <code>d</code></p>" },
        .{ "- a\n  1. b\n- [x] c", "<ul><li>a<ol><li>b</li></ol></li><li data-task=\"true\">c</li></ul>" },
        .{ "3) a\n4) b", "<ol start=\"3\" data-mark=\")\"><li>a</li><li>b</li></ol>" },
        .{ "> [!TIP]\n> a\n>\n> b", "<blockquote data-kind=\"TIP\">a<br><br>b</blockquote>" },
        .{ "```zig\n<a>\n```", "<pre data-info=\"zig\"><code data-syntax=\"zig\">&lt;a&gt;\n</code></pre>" },
        .{ "[a](javascript:x)", "<p><a data-target=\"javascript:x\">a</a></p>" },
        .{ "#", "<h1><br></h1>" },
        .{ "<b onclick=x>a", "<p><span data-raw=\"\">&lt;b onclick=x&gt;</span>a</p>" },
    }) |pair| try std.testing.expectEqualStrings(pair[1], try htmlOf(arena.allocator(), pair[0]));
}

test read {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][2][]const u8{
        .{ "<meta charset=\"utf-8\"><b style=\"font-weight:normal\"><p dir=\"ltr\"><span style=\"font-weight:700\">Bold</span> text</p><ul><li><p>one</p><ul><li>two</li></ul></li></ul></b>", "**Bold** text\n\n- one\n  - two\n" },
        .{ "<div>\n  <h2>Title</h2>\n  some\n  <i>text</i>\n</div><script>x()</script>", "## Title\n\nsome *text*\n" },
        .{ "<table><thead><tr><th>A</th><th>B|C</th></tr></thead><tbody><tr><td><b>1</b></td><td>2</td></tr></tbody></table>", "| A | B\\|C |\n| --- | --- |\n| **1** | 2 |\n" },
        .{ "<a href=\"javascript:x\">bad</a> <a href=\"/a b\">odd</a> <a href=\"/good\">good</a>", "bad odd [good](/good)\n" },
        .{ "<pre><code class=\"hl language-js\">a\nb</code></pre>", "```js\na\nb\n```\n" },
        .{ "<ul class=\"contains-task-list\"><li><input type=\"checkbox\" checked> done</li></ul>", "- [x] done\n" },
        .{ "plain<br>lines", "plain\\\nlines\n" },
    }) |pair| {
        const found = try read(a, try html.parse(a, pair[0]), .foreign);
        var document: @import("Document.zig") = .init(std.testing.allocator);
        defer document.deinit();
        try std.testing.expectEqualStrings(pair[1], try document.save(a, found.items));
    }
}
