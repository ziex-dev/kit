pub fn GET(ctx: zx.Route) void {
    ctx.response.setContentType(.@"text/css");
    ctx.response.text(themes.css);
}

pub const options: zx.Route.Options = .{ .rendering = .prerendered };

const zx = @import("zx");
const themes = @import("../../themes.zig");
