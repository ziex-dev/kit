pub const theme: kit.Theme = theme: {
    var out: kit.Theme = .slate;
    out.light.primary = .hex(0x0055dc);
    out.dark = null;
    break :theme out;
};

const kit = @import("kit");
