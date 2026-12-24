const std = @import("std");
const kit = @import("kit");

pub const Status = enum {
    live,
    building,
    failed,
    draft,

    pub fn badge(status: Status) kit.badge.Variant {
        return switch (status) {
            .live => .ok,
            .building => .warn,
            .failed => .err,
            .draft => .neutral,
        };
    }

    pub fn label(status: Status) []const u8 {
        return switch (status) {
            inline else => |tag| comptime kit.Option.labelOf(@tagName(tag)),
        };
    }
};

pub const Project = struct {
    slug: []const u8,
    name: []const u8,
    owner: []const u8,
    status: Status,
    deploys: u32,
    quota_percent: u8,
    week: [7]i64 = @splat(0),

    pub fn deployments(project: Project) []const Deployment {
        return recent[0..@min(project.deploys, recent.len)];
    }
};

pub const Deployment = struct { message: []const u8, author: []const u8, seconds: i64 };

pub const all: []const Project = &.{
    .{ .slug = "atlas", .name = "Atlas", .owner = "Ada Lovelace", .status = .live, .deploys = 214, .quota_percent = 72, .week = .{ 3, 5, 2, 8, 6, 4, 7 } },
    .{ .slug = "beacon", .name = "Beacon", .owner = "Grace Hopper", .status = .live, .deploys = 168, .quota_percent = 41, .week = .{ 1, 4, 4, 3, 6, 2, 5 } },
    .{ .slug = "compass", .name = "Compass", .owner = "Alan Turing", .status = .building, .deploys = 97, .quota_percent = 58, .week = .{ 2, 2, 5, 4, 1, 3, 6 } },
    .{ .slug = "drift", .name = "Drift", .owner = "Radia Perlman", .status = .failed, .deploys = 43, .quota_percent = 12, .week = .{ 0, 1, 0, 3, 2, 4, 1 } },
    .{ .slug = "ember", .name = "Ember", .owner = "Ada Lovelace", .status = .live, .deploys = 305, .quota_percent = 89, .week = .{ 9, 7, 8, 6, 9, 5, 8 } },
    .{ .slug = "fjord", .name = "Fjord", .owner = "Barbara Liskov", .status = .draft, .deploys = 0, .quota_percent = 0 },
    .{ .slug = "granite", .name = "Granite", .owner = "Margaret Hamilton", .status = .live, .deploys = 121, .quota_percent = 36, .week = .{ 2, 3, 1, 4, 2, 2, 3 } },
    .{ .slug = "harbor", .name = "Harbor", .owner = "Edsger Dijkstra", .status = .live, .deploys = 76, .quota_percent = 25, .week = .{ 1, 0, 2, 1, 3, 1, 2 } },
    .{ .slug = "iris", .name = "Iris", .owner = "Katherine Johnson", .status = .building, .deploys = 12, .quota_percent = 7, .week = .{ 0, 0, 1, 3, 2, 4, 2 } },
    .{ .slug = "juniper", .name = "Juniper", .owner = "Grace Hopper", .status = .failed, .deploys = 58, .quota_percent = 63, .week = .{ 4, 3, 5, 2, 1, 1, 3 } },
    .{ .slug = "kestrel", .name = "Kestrel", .owner = "Alan Turing", .status = .live, .deploys = 189, .quota_percent = 54, .week = .{ 5, 6, 4, 7, 5, 6, 8 } },
    .{ .slug = "lumen", .name = "Lumen", .owner = "Radia Perlman", .status = .draft, .deploys = 0, .quota_percent = 0 },
};

const recent: []const Deployment = &.{
    .{ .message = "Cache the search results", .author = "Ada Lovelace", .seconds = 48 },
    .{ .message = "Fix the sign-in redirect", .author = "Grace Hopper", .seconds = 51 },
    .{ .message = "Update the pricing page", .author = "Alan Turing", .seconds = 73 },
    .{ .message = "Add an export to CSV", .author = "Radia Perlman", .seconds = 64 },
};

pub fn find(slug: []const u8) ?Project {
    for (all) |project| if (std.mem.eql(u8, project.slug, slug)) return project;
    return null;
}

pub fn isTaken(name: []const u8) bool {
    for (all) |project| if (std.ascii.eqlIgnoreCase(project.name, name)) return true;
    return false;
}
