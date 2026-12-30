/// What a piece of code is. `Painter.kinds` and `core.tokens.Kind` in the kit have the same list.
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
    // Only editors tell these from the ones above.
    boolean,
    bracket,
    builtin,
    escape,
    label,
    module,
    operator,
    parameter,
    string_prefix,
    variable,
    @"error",

    // Null for a capture that colors nothing. `keyword.import` is a `keyword` unless it's listed itself.
    pub fn of(capture: []const u8) ?Kind {
        var name = capture;
        while (true) {
            for (captures) |entry| if (std.mem.eql(u8, entry[0], name)) return entry[1];
            name = name[0 .. std.mem.findScalarLast(u8, name, '.') orelse return null];
        }
    }

    pub fn basic(kind: Kind) Kind {
        return switch (kind) {
            .boolean, .escape => .constant,
            .bracket, .operator => .punctuation,
            .builtin => .function,
            .label => .attribute,
            .module => .type,
            .string_prefix => .string,
            .parameter, .variable, .@"error" => .plain,
            else => kind,
        };
    }

    const captures: []const struct { []const u8, Kind } = &.{
        .{ "string.special.key", .property },
        .{ "string.escape", .escape },
        .{ "variable.builtin", .constant },
        .{ "variable.member", .property },
        .{ "variable.parameter", .parameter },
        .{ "function.builtin", .builtin },
        .{ "constant.macro", .function },
        .{ "diff.plus", .inserted },
        .{ "diff.minus", .deleted },
        .{ "diff.delta", .comment },
        .{ "punctuation.bracket", .bracket },
        .{ "punctuation.special", .keyword },
        .{ "tag.error", .@"error" },
        .{ "type.qualifier", .keyword },
        .{ "comment", .comment },
        .{ "keyword", .keyword },
        .{ "string", .string },
        .{ "character", .string },
        .{ "number", .number },
        .{ "float", .number },
        .{ "constant", .constant },
        .{ "boolean", .boolean },
        .{ "escape", .escape },
        .{ "type", .type },
        .{ "constructor", .type },
        .{ "module", .module },
        .{ "namespace", .module },
        .{ "function", .function },
        .{ "method", .function },
        .{ "property", .property },
        .{ "field", .property },
        .{ "tag", .tag },
        .{ "attribute", .attribute },
        .{ "label", .label },
        .{ "operator", .operator },
        .{ "punctuation", .punctuation },
        .{ "delimiter", .punctuation },
        .{ "conditional", .keyword },
        .{ "repeat", .keyword },
        .{ "include", .keyword },
        .{ "import", .keyword },
        .{ "exception", .keyword },
        .{ "storageclass", .keyword },
        .{ "preproc", .keyword },
        .{ "media", .keyword },
        .{ "supports", .keyword },
        .{ "keyframes", .keyword },
        .{ "charset", .keyword },
        .{ "variable", .variable },
        .{ "parameter", .parameter },
        .{ "embedded", .plain },
        .{ "none", .plain },
    };
};

const std = @import("std");
