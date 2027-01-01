/// The client side of the Language Server Protocol, on lsp-kit's types.
pub const lsp = @import("lsp");
pub const types = lsp.types;

pub const Client = @import("lsp/Client.zig");
pub const Document = @import("lsp/Document.zig");
pub const Program = @import("lsp/Program.zig");
pub const results = @import("lsp/results.zig");
pub const uri = @import("lsp/uri.zig");

test {
    _ = @import("lsp/client_test.zig");
    @import("std").testing.refAllDecls(@This());
}
