const std = @import("std");
const isSafe = @import("../markdown.zig").isSafe;

pub const Message = struct {
    role: Role = .assistant,
    /// Markdown from the assistant, plain text from the user.
    text: []const u8 = "",
    files: []const File = &.{},
    sources: []const Source = &.{},
};

/// `.socket` opens a WebSocket. `.fetch` posts to a route that answers as the AI SDK's do; one of
/// Ziex's needs `.rendering = .streamed`, or its reply comes in one piece.
pub const Transport = enum { socket, fetch };

pub const Route = struct { url: []const u8, transport: Transport };

pub const Role = enum { user, assistant };

pub const Source = struct {
    url: []const u8,
    title: []const u8 = "",

    /// The host, without "www.".
    pub fn site(source: Source) []const u8 {
        _, const rest = std.mem.cut(u8, source.url, "://") orelse return source.url;
        const host = rest[0 .. std.mem.findAny(u8, rest, "/?#") orelse rest.len];
        return std.mem.cutPrefix(u8, host, "www.") orelse host;
    }
};

/// `url` may be a data URL with the file's bytes.
pub const File = struct {
    name: []const u8,
    type: []const u8 = "",
    url: []const u8 = "",

    pub fn isImage(file: File) bool {
        if (!std.mem.startsWith(u8, file.type, "image/")) return false;
        return std.mem.startsWith(u8, file.url, "data:image/") or isSafe(file.url);
    }

    pub fn isVideo(file: File) bool {
        return std.mem.startsWith(u8, file.type, "video/") and isSafe(file.url);
    }

    pub fn isAudio(file: File) bool {
        return std.mem.startsWith(u8, file.type, "audio/") and isSafe(file.url);
    }

    pub fn isLink(file: File) bool {
        return file.url.len > 0 and isSafe(file.url);
    }
};
