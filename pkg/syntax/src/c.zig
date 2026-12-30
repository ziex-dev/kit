// What is used of tree-sitter's API.
pub const Language = opaque {};
pub const Parser = opaque {};
pub const Tree = opaque {};
pub const Query = opaque {};
pub const QueryCursor = opaque {};
pub const Point = extern struct { row: u32, column: u32 };
pub const Range = extern struct { start_point: Point, end_point: Point, start_byte: u32, end_byte: u32 };
pub const Edit = extern struct { start_byte: u32, old_end_byte: u32, new_end_byte: u32, start_point: Point, old_end_point: Point, new_end_point: Point };
pub const Node = extern struct { context: [4]u32, id: ?*const anyopaque, tree: ?*const Tree };
pub const TreeCursor = extern struct { tree: ?*const anyopaque, id: ?*const anyopaque, context: [3]u32 };
pub const Capture = extern struct { node: Node, index: u32 };
pub const Match = extern struct {
    id: u32,
    pattern_index: u16,
    capture_count: u16,
    captures: [*]const Capture,

    pub fn all(match: Match) []const Capture {
        return match.captures[0..match.capture_count];
    }
};
pub const Step = extern struct { type: enum(c_uint) { done, capture, string }, value_id: u32 };

pub extern fn ts_parser_new() ?*Parser;
pub extern fn ts_parser_delete(*Parser) void;
pub extern fn ts_parser_set_language(*Parser, *const Language) bool;
pub extern fn ts_parser_set_included_ranges(*Parser, ?[*]const Range, u32) bool;
pub extern fn ts_parser_parse_string(*Parser, ?*const Tree, [*]const u8, u32) ?*Tree;
pub extern fn ts_tree_delete(*Tree) void;
pub extern fn ts_tree_edit(*Tree, *const Edit) void;
pub extern fn ts_tree_root_node(*const Tree) Node;
pub extern fn ts_node_child(Node, u32) Node;
pub extern fn ts_node_child_count(Node) u32;
pub extern fn ts_node_end_byte(Node) u32;
pub extern fn ts_node_end_point(Node) Point;
pub extern fn ts_node_is_missing(Node) bool;
pub extern fn ts_node_is_named(Node) bool;
pub extern fn ts_node_start_byte(Node) u32;
pub extern fn ts_node_start_point(Node) Point;
pub extern fn ts_node_type(Node) [*:0]const u8;
pub extern fn ts_tree_cursor_new(Node) TreeCursor;
pub extern fn ts_tree_cursor_delete(*TreeCursor) void;
pub extern fn ts_tree_cursor_current_node(*const TreeCursor) Node;
pub extern fn ts_tree_cursor_goto_first_child(*TreeCursor) bool;
pub extern fn ts_tree_cursor_goto_next_sibling(*TreeCursor) bool;
pub extern fn ts_tree_cursor_goto_parent(*TreeCursor) bool;
pub extern fn ts_query_new(*const Language, [*]const u8, u32, *u32, *u32) ?*Query;
pub extern fn ts_query_delete(*Query) void;
pub extern fn ts_query_capture_count(*const Query) u32;
pub extern fn ts_query_pattern_count(*const Query) u32;
pub extern fn ts_query_string_count(*const Query) u32;
pub extern fn ts_query_capture_name_for_id(*const Query, u32, *u32) [*]const u8;
pub extern fn ts_query_string_value_for_id(*const Query, u32, *u32) [*]const u8;
pub extern fn ts_query_predicates_for_pattern(*const Query, u32, *u32) ?[*]const Step;
pub extern fn ts_query_cursor_new() ?*QueryCursor;
pub extern fn ts_query_cursor_delete(*QueryCursor) void;
pub extern fn ts_query_cursor_exec(*QueryCursor, *const Query, Node) void;
pub extern fn ts_query_cursor_set_byte_range(*QueryCursor, u32, u32) bool;
pub extern fn ts_query_cursor_next_match(*QueryCursor, *Match) bool;
pub extern fn ts_query_cursor_next_capture(*QueryCursor, *Match, *u32) bool;
