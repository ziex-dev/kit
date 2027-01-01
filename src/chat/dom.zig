const zx = @import("zx");

const js = zx.client.js;

pub fn mediaMatches(query: []const u8) bool {
    const list = js.global.call(js.Object, "matchMedia", .{js.string(query)}) catch return false;
    defer list.deinit();
    return list.get(bool, "matches") catch false;
}
