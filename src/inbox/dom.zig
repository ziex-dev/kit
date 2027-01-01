const zx = @import("zx");

const js = zx.client.js;

pub fn byId(id: []const u8) !?js.Object {
    const document = try js.global.get(js.Object, "document");
    defer document.deinit();
    return document.call(?js.Object, "getElementById", .{js.string(id)});
}
