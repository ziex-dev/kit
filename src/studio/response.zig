const zx = @import("zx");

const storage = zx.util.devtool.storage;

pub fn problemOf(data: ?storage.Response) ?[]const u8 {
    const response = data orelse return null;
    if (response.err) |err| return err;
    if (response.statements.len == 0) return "No result";
    return if (response.statements[0].err) |err| err.message else null;
}
