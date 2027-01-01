const zx = @import("zx");

/// False without HTTPS, where browsers have no clipboard.
pub fn write(text: []const u8) bool {
    if (!(zx.client.js.global.get(bool, "isSecureContext") catch false)) return false;
    const window = zx.client.web.window();
    defer window.deinit();
    const navigator = window.navigator();
    defer navigator.deinit();
    const clipboard = navigator.clipboard();
    defer clipboard.deinit();
    const written = clipboard.writeText(text);
    defer written.deinit();
    return true;
}
