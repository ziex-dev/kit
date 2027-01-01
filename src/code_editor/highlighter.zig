//! Colors for editors from the kit's languages, or simpler ones from `core/lexer.zig` when there are none.

const std = @import("std");
const zx = @import("zx");
const core = @import("core.zig");
const languages = @import("../syntax/languages.zig");
const Grammars = @import("Grammars.zig");
const View = @import("View.zig");

const Request = core.highlight.Request;
const Response = core.highlight.Response;

const Service = @import("service.zig").Service(Grammars);

var grammars: Grammars = .{};
var service: ?Service = null;

/// Also a worker's own functions, for `through`.
pub fn highlight(arena: std.mem.Allocator, request: Request) error{ NoGrammar, HighlightFailed }!Response {
    if (service == null) service = .init(zx.allocator, &grammars);
    return service.?.highlight(arena, request) catch |err| switch (err) {
        error.NoGrammar => error.NoGrammar,
        else => {
            std.log.warn("highlight: {t}", .{err});
            return error.HighlightFailed;
        },
    };
}

pub fn close(id: u32) void {
    if (service) |*one| one.close(id);
}

pub const on_page: View.Highlighter = with(.{ .highlight = highlight, .close = closeHere });

fn closeHere(id: u32) anyerror!void {
    close(id);
}

/// Off the page's main thread. `worker` is `zx.client.Worker.of(@import("worker.zig"))`, where that file has
/// `highlight` and `close` from here.
pub fn through(comptime worker: anytype) View.Highlighter {
    return with(worker);
}

fn with(comptime source: anytype) View.Highlighter {
    const Highlighter = struct {
        var is_used = false;
        /// In browsers where nothing can wait. The lexer does for the rest of the visit.
        var is_broken = false;

        fn highlight(_: ?*anyopaque, arena: std.mem.Allocator, request: Request) anyerror!Response {
            if (comptime !zx.platform.isClient()) return .{};
            if (is_broken or languages.find(request.language) == null) return core.lexer.highlight(arena, request);
            is_used = true;
            var own = request;
            // The text may be gone once there is an answer.
            if (request.text) |text| own.text = try arena.dupe(u8, text);
            return source.highlight(arena, own) catch |err| {
                is_broken = @as(anyerror, err) == error.WorkerUnavailable;
                return core.lexer.highlight(arena, own);
            };
        }

        fn close(_: ?*anyopaque, id: u32) void {
            if (comptime !zx.platform.isClient()) return;
            if (is_used and !is_broken) source.close(id) catch {};
        }
    };
    return .{ .highlight = Highlighter.highlight, .close = Highlighter.close };
}
