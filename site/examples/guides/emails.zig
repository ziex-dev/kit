const std = @import("std");
const zx = @import("zx");
const kit = @import("kit");

const brand: kit.email.Brand = .{
    .name = "Acme",
    .url = "https://acme.example",
    .support = "help@acme.example",
    .theme = .blue,
};

pub fn sendReset(mailer: zx.Email, arena: std.mem.Allocator, to: []const u8, link: []const u8) !void {
    const reset: kit.email.templates.ResetPassword = .{ .url = link };
    const mail = try reset.message(arena, brand);
    _ = try mailer.send(arena, .{
        .from = .{ .name = brand.name, .email = "hello@acme.example" },
        .to = &.{.{ .email = to }},
        .subject = mail.subject,
        .html = try mail.html(arena),
        .text = try mail.text(arena),
    });
}

pub fn sendWelcome(arena: std.mem.Allocator, name: []const u8) !kit.email.Message {
    const welcome: kit.email.templates.Welcome = .{ .name = name, .url = "https://acme.example/start" };
    var mail = try welcome.message(arena, brand);
    mail.subject = "Your Acme account is ready";
    return mail;
}

pub fn report(arena: std.mem.Allocator, sales: []const u8) ![]const u8 {
    const mail: kit.email.Message = .{
        .brand = brand,
        .subject = "Sales yesterday",
        .blocks = &.{
            .{ .figures = &.{.{ .label = "Sales", .value = sales }} },
            .{ .button = .{ .label = "Open the report", .url = "https://acme.example/reports" } },
        },
    };
    return mail.html(arena);
}
