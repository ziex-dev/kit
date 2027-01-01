pub const File = @import("diff/File.zig");
pub const Patch = @import("diff/Patch.zig");
pub const compare = File.compare;
pub const parse = Patch.parse;

test {
    _ = File;
    _ = Patch;
    _ = @import("diff/html.zig");
    _ = @import("diff/myers.zig");
    _ = @import("diff/tools.zig");
    _ = @import("diff/words.zig");
}
