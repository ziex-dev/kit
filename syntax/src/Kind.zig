/// What a piece of code is. The painter in the kit's `src/syntax/Painter.zig` has the same list.
pub const Kind = enum(u8) {
    plain,
    comment,
    keyword,
    string,
    number,
    constant,
    type,
    function,
    property,
    tag,
    attribute,
    punctuation,
    inserted,
    deleted,

    // Null for a capture that colors nothing.
    pub fn of(capture: []const u8) ?Kind {
        for (exact) |entry| if (std.mem.eql(u8, entry[0], capture)) return entry[1];
        const first = capture[0 .. std.mem.findScalar(u8, capture, '.') orelse capture.len];
        for (families) |entry| if (std.mem.eql(u8, entry[0], first)) return entry[1];
        return null;
    }

    const Entry = struct { []const u8, Kind };

    const exact: []const Entry = &.{
        .{ "string.special.key", .property },
        .{ "string.escape", .constant },
        .{ "variable.builtin", .constant },
        .{ "variable.member", .property },
        .{ "constant.macro", .function },
        .{ "diff.plus", .inserted },
        .{ "diff.minus", .deleted },
        .{ "diff.delta", .comment },
        .{ "punctuation.special", .keyword },
    };

    const families: []const Entry = &.{
        .{ "comment", .comment },       .{ "keyword", .keyword },      .{ "string", .string },
        .{ "number", .number },         .{ "float", .number },         .{ "constant", .constant },
        .{ "boolean", .constant },      .{ "escape", .constant },      .{ "type", .type },
        .{ "constructor", .type },      .{ "module", .type },          .{ "namespace", .type },
        .{ "function", .function },     .{ "method", .function },      .{ "property", .property },
        .{ "field", .property },        .{ "tag", .tag },              .{ "attribute", .attribute },
        .{ "label", .attribute },       .{ "operator", .punctuation }, .{ "punctuation", .punctuation },
        .{ "delimiter", .punctuation }, .{ "conditional", .keyword },  .{ "repeat", .keyword },
        .{ "include", .keyword },       .{ "import", .keyword },       .{ "exception", .keyword },
        .{ "storageclass", .keyword },  .{ "preproc", .keyword },      .{ "media", .keyword },
        .{ "supports", .keyword },      .{ "keyframes", .keyword },    .{ "charset", .keyword },
        .{ "variable", .plain },        .{ "parameter", .plain },      .{ "embedded", .plain },
        .{ "none", .plain },
    };
};

const std = @import("std");
