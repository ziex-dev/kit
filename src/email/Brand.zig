const Theme = @import("../Theme.zig");

name: []const u8,
url: []const u8,
logo: []const u8 = "",
/// Where people can ask for help, shown in the footer.
support: []const u8 = "",
/// Many countries want a postal address in newsletters.
address: []const u8 = "",
theme: Theme = .neutral,
