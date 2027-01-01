/// Editing without a screen: everything here runs anywhere Zig does.
pub const Model = @import("core/Model.zig");
pub const Text = @import("core/Text.zig");
pub const Selection = @import("core/Selection.zig");
pub const History = @import("core/History.zig");
pub const Display = @import("core/Display.zig");
pub const Language = @import("core/Language.zig");
pub const Regex = @import("core/Regex.zig");
pub const Search = @import("core/Search.zig");
pub const Snippet = @import("core/Snippet.zig");
pub const change = @import("core/change.zig");
pub const commands = @import("core/commands.zig");
pub const diff = @import("core/diff.zig");
pub const fuzzy = @import("core/fuzzy.zig");
pub const highlight = @import("core/highlight.zig");
pub const lexer = @import("core/lexer.zig");
pub const keymap = @import("core/keymap.zig");
pub const tokens = @import("core/tokens.zig");
pub const unicode = @import("core/unicode.zig");

pub const Command = commands.Command;

test {
    _ = @import("core/commands_test.zig");
    @import("std").testing.refAllDecls(@This());
}
