// Images on their way to an upload: scaled, encoded, and without what a camera wrote in them.

// GIFs keep their frames and SVGs their bytes.
pub fn encodeFile(a: Allocator, file: web.File, o: Options) !Image {
    const mime = try file.type(a);
    if (!std.mem.startsWith(u8, mime, "image/")) return error.NotAnImage;
    const name = try file.name(a);
    if (std.mem.eql(u8, mime, "image/svg+xml")) return .{ .name = name, .mime = mime, .bytes = try bytesOf(a, file.arrayBuffer()) };

    const bitmap: web.ImageBitmap = .{ .h = try js.awaitValue(web.window().createImageBitmap(file, null).h) };
    defer bitmap.deinit();
    if (!std.mem.eql(u8, mime, "image/gif")) return encodeBitmap(a, bitmap, name, o);
    return .{
        .name = name,
        .mime = mime,
        .bytes = try image.stripGif(a, try bytesOf(a, file.arrayBuffer())),
        .width = bitmap.width(),
        .height = bitmap.height(),
        .placeholder = try placeholder(a, bitmap, bitmap.width(), bitmap.height(), o),
    };
}

// Encodes `bitmap`, scaled to `max_width`, as `o.mime` (and `o.alternate`).
pub fn encodeBitmap(a: Allocator, bitmap: web.ImageBitmap, name: []const u8, o: Options) !Image {
    const size = image.outputSize(bitmap.width(), bitmap.height(), .full, o.max_width);
    const w, const h = size;
    const canvas: web.OffscreenCanvas = .new(w, h);
    defer canvas.deinit();
    const ctx = context2d(canvas);
    defer ctx.deinit();
    ctx.drawImage5(bitmap, 0, 0, @floatFromInt(w), @floatFromInt(h));

    var out: Image = .{
        .name = name,
        .mime = o.mime,
        .bytes = &.{},
        .width = w,
        .height = h,
        .placeholder = try placeholder(a, canvas, w, h, o),
    };
    const rgba = if (o.encode != null or o.alternate != null) try pixelsOf(a, ctx, w, h) else &.{};
    const pixels: Pixels = .{ .rgba = rgba, .width = w, .height = h, .quality = o.quality };
    // Without an encoder for it, a browser writes PNG instead.
    if (o.encode) |encode| {
        out.bytes = try encode(a, pixels);
    } else out.mime, out.bytes = try canvasBytes(a, canvas, o.mime, o.quality);
    out.name = try std.fmt.allocPrint(a, "{s}.{s}", .{ name[0 .. std.mem.findScalarLast(u8, name, '.') orelse name.len], image.extensionOf(out.mime) });
    if (o.alternate) |alt| {
        var p = pixels;
        p.quality = alt.quality;
        out.alternate = alt.encode(a, p) catch |err| blk: {
            std.log.warn("editor: {s} encoding failed: {t}", .{ alt.mime, err });
            break :blk null;
        };
    }
    return out;
}

pub const Measured = struct { width: u32, height: u32, placeholder: []const u8 };

// Size and placeholder of an image `blob` already uploaded.
pub fn measure(a: Allocator, blob: anytype, o: Options) !Measured {
    const bitmap: web.ImageBitmap = .{ .h = try js.awaitValue(web.window().createImageBitmap(blob, null).h) };
    defer bitmap.deinit();
    return .{ .width = bitmap.width(), .height = bitmap.height(), .placeholder = try placeholder(a, bitmap, bitmap.width(), bitmap.height(), o) };
}

// `source` at `o.placeholder_size` as a `data:` URL; empty when it has transparency.
fn placeholder(a: Allocator, source: anytype, w: u32, h: u32, o: Options) ![]const u8 {
    if (o.placeholder_size == 0) return "";
    const tw, const th = image.fitWithin(w, h, o.placeholder_size);
    const canvas: web.OffscreenCanvas = .new(tw, th);
    defer canvas.deinit();
    const ctx = context2d(canvas);
    defer ctx.deinit();
    ctx.drawImage5(source, 0, 0, @floatFromInt(tw), @floatFromInt(th));
    const rgba = try pixelsOf(a, ctx, tw, th);
    if (!image.isOpaque(rgba)) return "";
    const quality = 0.5;
    if (o.encode) |encode| return image.dataUrl(a, o.mime, try encode(a, .{ .rgba = rgba, .width = tw, .height = th, .quality = quality }));
    const mime, const bytes = try canvasBytes(a, canvas, o.mime, quality);
    return image.dataUrl(a, mime, bytes);
}

fn context2d(canvas: web.OffscreenCanvas) web.OffscreenCanvasRenderingContext2d {
    const ctx: web.OffscreenCanvasRenderingContext2d = .{ .h = canvas.getContext(.@"2d", null) };
    ctx.setImageSmoothingQuality(.high);
    return ctx;
}

fn pixelsOf(a: Allocator, ctx: web.OffscreenCanvasRenderingContext2d, w: u32, h: u32) ![]u8 {
    const data = ctx.getImageData(0, 0, @intCast(w), @intCast(h), null);
    defer data.deinit();
    const rgba = data.data();
    defer rgba.deinit();
    return rgba.bytesAlloc(a);
}

// The canvas encoded by the browser, with the type it actually wrote.
fn canvasBytes(a: Allocator, canvas: web.OffscreenCanvas, mime: []const u8, quality: f64) !struct { []const u8, []const u8 } {
    const blob: web.Blob = .{ .h = try js.awaitValue(canvas.convertToBlob(.{ .type = mime, .quality = quality }).h) };
    defer blob.deinit();
    return .{ try blob.type(a), try bytesOf(a, blob.arrayBuffer()) };
}

fn bytesOf(a: Allocator, promise: web.Promise) ![]u8 {
    const buf = try js.awaitValue(promise.h);
    defer buf.deinit();
    return buf.bytesAlloc(a);
}

// What `bitmap` would take at `quality`, for the image tools.
pub fn estimate(gpa: Allocator, bitmap: web.ImageBitmap, quality: f64, o: Options) ?image.Sizes {
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var options = o.withQuality(quality);
    options.placeholder_size = 0;
    const found = encodeBitmap(arena.allocator(), bitmap, "estimate", options) catch return null;
    return .{
        .bytes = found.bytes.len,
        .label = image.labelOf(o.mime),
        .alternate = if (found.alternate) |alternate| alternate.len else null,
        .alternate_label = if (o.alternate) |alternate| image.labelOf(alternate.mime) else "",
    };
}

const std = @import("std");
const zx = @import("zx");
const image = @import("image.zig");
const web = zx.client.web;
const js = zx.client.js;
const Allocator = std.mem.Allocator;
const Image = image.Image;
const Options = image.Options;
const Pixels = image.Pixels;
