/// One choice in a Select, Combobox, RadioGroup or ToggleGroup.
const Option = @This();

const std = @import("std");

value: []const u8,
label: []const u8,
hint: []const u8 = "",
disabled: bool = false,

pub fn of(comptime E: type) []const Option {
    return comptime options: {
        var out: []const Option = &.{};
        for (@typeInfo(E).@"enum".field_names) |name| out = out ++ .{Option{ .value = name, .label = labelOf(name) }};
        break :options out;
    };
}

pub fn labelOf(comptime name: []const u8) []const u8 {
    comptime {
        var out = name[0..name.len].*;
        out[0] = std.ascii.toUpper(out[0]);
        std.mem.replaceScalar(u8, &out, '_', ' ');
        const final = out;
        return &final;
    }
}

test of {
    const options = of(enum { free, pay_as_you_go });
    try std.testing.expectEqualStrings("pay_as_you_go", options[1].value);
    try std.testing.expectEqualStrings("Pay as you go", options[1].label);
}
