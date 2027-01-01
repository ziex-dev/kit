const std = @import("std");
const zx = @import("zx");
const kit = @import("kit");

/// Plays the assistant of the docs: a scripted reply, sent as `kit.chat.respond` sends a model's.
pub fn GET(route: zx.Route) !void {
    try route.socket.upgrade({});
}

pub fn Socket(socket: zx.Route.Socket, message: zx.Route.Socket.Message) !void {
    const request: kit.chat.Request = .parse(socket.arena, message.bytes());
    const messages = try request.conversation(socket.arena);
    if (messages.len == 0) return kit.chat.send(socket, .{ .failed = "InvalidRequest" });

    const reply = pick(messages[messages.len - 1].content);
    try socket.io.sleep(.fromMilliseconds(400), .awake);
    for (reply.sources) |source| try kit.chat.send(socket, .{ .source = source });
    var words = std.mem.splitScalar(u8, reply.text, ' ');
    while (words.next()) |word| {
        try kit.chat.send(socket, .{ .text = word });
        if (words.peek() != null) try kit.chat.send(socket, .{ .text = " " });
        try socket.io.sleep(.fromMilliseconds(30), .awake);
    }
    try kit.chat.send(socket, .done);
}

const Reply = struct { about: []const u8 = "", text: []const u8, sources: []const kit.chat.Source = &.{} };

fn pick(question: []const u8) Reply {
    for (replies) |reply| if (std.ascii.findIgnoreCase(question, reply.about) != null) return reply;
    return .{ .text =
    \\This is a **scripted demo**, so no model read your message. It can answer these:
    \\
    \\- *Show me some code*
    \\- *Compare the plans*
    \\- *Plan a launch*
    };
}

const replies: []const Reply = &.{
    .{
        .about = "attached file",
        .text = "The file arrived. A model would get its text along with your question.",
    },
    .{
        .about = "code",
        .text =
        \\A button that counts its clicks:
        \\
        \\```zig
        \\pub fn Counter(allocator: zx.Allocator, hooks: *zx.Hooks) zx.Component {
        \\    const count = hooks.state(u32, 0);
        \\    return (<button @{allocator} onclick={hooks.bind(add, .{count})}>{count}</button>);
        \\}
        \\
        \\fn add(_: *zx.client.Event, count: *zx.State(u32)) void {
        \\    count.set(count.get() + 1);
        \\}
        \\```
        \\
        \\Add `@client` where you use it, so it runs in the browser.
        ,
        .sources = &.{
            .{ .url = "https://ziex.dev/learn", .title = "Learn Ziex" },
            .{ .url = "https://ziex.dev/reference", .title = "Reference" },
        },
    },
    .{
        .about = "plans",
        .text =
        \\Two made-up plans, side by side:
        \\
        \\| | Starter | Team |
        \\| :-- | --: | --: |
        \\| Price | **$0** | **$20** |
        \\| Projects | 3 | Unlimited |
        \\| Sign-in with SSO | No | Yes |
        \\
        \\**Starter** is enough to try things out. Pick *Team* once more than one person needs access.
        ,
    },
    .{
        .about = "launch",
        .text =
        \\### Before the launch
        \\
        \\1. Pick a date, and one person to decide on it
        \\2. Write the announcement
        \\   - what changed
        \\   - who it is for
        \\3. Try the sign-up yourself
        \\
        \\### On the day
        \\
        \\- [x] Publish the post
        \\- [ ] Watch for errors
        \\- [ ] Answer questions
        \\
        \\> Launch early in the week, so there is time to fix what breaks.
        ,
    },
};
