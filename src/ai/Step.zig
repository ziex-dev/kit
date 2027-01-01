const State = @import("state.zig").State;

label: []const u8,
hint: []const u8 = "",
state: State = .waiting,
