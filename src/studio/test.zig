const std = @import("std");
const zx = @import("zx");
const Db = @import("Db.zig");

const protocol = zx.util.devtool.storage;
const io = std.testing.io;
const gpa = std.testing.allocator;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

test "split" {
    const src = " SELECT 1; -- c\n SELECT ';' AS x ; /* only */ ;\nSELECT $$a;b$$, $1 -- end";
    const spans = try Db.split(gpa, src);
    defer gpa.free(spans);
    try expectEqual(3, spans.len);
    try expectEqualStrings("SELECT 1", src[spans[0].start..spans[0].end]);
    try expectEqualStrings("SELECT ';' AS x", src[spans[1].start..spans[1].end]);
    try expectEqualStrings("SELECT $$a;b$$, $1", src[spans[2].start..spans[2].end]);
}

test "selectTable quotes only when needed" {
    for ([_]struct { Db.Engine, []const u8, []const u8 }{
        .{ .sqlite, "customers", "SELECT * FROM customers LIMIT 100;" },
        .{ .postgres, "Order Items", "SELECT * FROM \"Order Items\" LIMIT 100;" },
        .{ .sqlite, "order", "SELECT * FROM \"order\" LIMIT 100;" },
        .{ .mysql, "a`b", "SELECT * FROM `a``b` LIMIT 100;" },
    }) |case| {
        const sql = try Db.selectTable(gpa, case[0], case[1]);
        defer gpa.free(sql);
        try expectEqualStrings(case[2], sql);
    }
}

test "completion" {
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const id: Db.Column = .{ .name = "id", .type = "INTEGER", .nullable = false, .pk = true };
    const email: Db.Column = .{ .name = "email", .type = "TEXT", .nullable = true, .pk = false };
    const tables = [_]Db.Table{ .{ .name = "users", .columns = &.{ id, email } }, .{ .name = "orders", .columns = &.{id}, .view = true } };
    for ([_]struct { []const u8, []const u8 }{
        .{ "SELECT i", "users:table orders:view id:users, orders email:users " },
        .{ "SELECT users.", "id:INTEGER email:TEXT " },
        .{ "SELECT \"users\".em", "id:INTEGER email:TEXT " },
        .{ "SELECT nothing.", "" },
    }) |case| {
        var out: std.Io.Writer.Allocating = .init(arena.allocator());
        for (try Db.complete(arena.allocator(), &tables, case[0], case[0].len)) |s| try out.writer.print("{s}:{s} ", .{ s.label, s.detail });
        try expectEqualStrings(case[1], out.written());
    }
}

test "lexer" {
    const src = "SELECT u.id, count(*) FROM users u WHERE name = 'a' AND n > $1 -- x";
    const tokens = try Db.lexer.tokenize(gpa, src);
    defer gpa.free(tokens);
    const expected = [_]struct { []const u8, Db.Kind }{
        .{ "SELECT", .keyword },
        .{ "u", .table },
        .{ "id", .column },
        .{ "count", .function },
        .{ "*", .operator },
        .{ "FROM", .keyword },
        .{ "users", .table },
        .{ "u", .column },
        .{ "WHERE", .keyword },
        .{ "name", .column },
        .{ "=", .operator },
        .{ "'a'", .string },
        .{ "AND", .keyword },
        .{ "n", .column },
        .{ ">", .operator },
        .{ "$1", .param },
        .{ "-- x", .comment },
    };
    try expectEqual(expected.len, tokens.len);
    for (expected, tokens) |e, t| {
        try expectEqualStrings(e[0], src[t.start..t.end]);
        try expectEqual(e[1], t.kind);
    }
}

const sample =
    \\CREATE TABLE customers (id INTEGER PRIMARY KEY, name TEXT NOT NULL, age INTEGER);
    \\CREATE TABLE orders (id INTEGER PRIMARY KEY, customer_id INTEGER REFERENCES customers, note TEXT);
    \\CREATE TABLE logs (line TEXT);
    \\CREATE VIEW adults AS SELECT * FROM customers WHERE age >= 18;
    \\INSERT INTO customers VALUES (1, 'Ada', 36), (2, 'Linus', NULL), (3, 'O''Brien', 12);
    \\INSERT INTO orders VALUES (10, 1, 'first');
;

const Fixture = struct {
    db: zx.Db,
    tables: []const Db.Table,
    arena: std.mem.Allocator,

    fn open(arena: std.mem.Allocator) !Fixture {
        var db = try zx.Db.open(gpa, io, try .parse("sqlite::memory:"), .{});
        errdefer db.deinit();
        for (try Db.split(arena, sample)) |span| _ = try db.run(sample[span.start..span.end], .empty);
        const studio: Db = .{ .engine = .sqlite };
        return .{ .db = db, .tables = try studio.schema(&db, arena, io), .arena = arena };
    }

    fn query(self: *Fixture, q: protocol.Query) !protocol.Statement {
        const result = protocol.exec(&self.db, self.arena, io, q, 1000);
        if (result.err) |err| {
            std.debug.print("{s}\n{s}\n", .{ q.sql, err.message });
            return error.QueryFailed;
        }
        return result;
    }

    fn origin(self: *Fixture, sql: []const u8) !Db.origin.Origin {
        const result = try self.query(.{ .sql = sql });
        return Db.origin.of(self.arena, .sqlite, sql, result.columns, self.tables);
    }
};

test "schema has views and foreign keys" {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var f = try Fixture.open(arena);
    defer f.db.deinit();
    // The remote and local paths read the same schema.
    var remote: [Db.schemaQueries(.sqlite).len]protocol.Statement = undefined;
    for (Db.schemaQueries(.sqlite), &remote) |q, *result| result.* = try f.query(q);
    try std.testing.expectEqualDeep(f.tables, try Db.tablesFrom(arena, &remote));
    try expect(Db.findTable(f.tables, "adults").?.view);
    const fk = Db.findTable(f.tables, "orders").?.foreignKey("customer_id").?;
    try expectEqualStrings("customers", fk.table);
    // `REFERENCES customers` leaves the column out.
    try expectEqualStrings("id", fk.target);
}

test "only traceable rows are editable" {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    var f = try Fixture.open(arena_state.allocator());
    defer f.db.deinit();

    for ([_][]const u8{
        "SELECT * FROM customers LIMIT 100",
        "SELECT c.* FROM customers AS c WHERE age > (SELECT min(age) FROM customers) ORDER BY id",
        "SELECT name, id FROM main.customers c",
        "SELECT id, \"name\" AS age, upper(name) FROM customers -- trailing",
    }) |sql| try expectEqualStrings("", (try f.origin(sql)).why);

    for ([_][]const u8{
        "SELECT name FROM customers",
        "SELECT DISTINCT id, name FROM customers",
        "SELECT customers.id, note FROM customers JOIN orders ON customer_id = customers.id",
        "SELECT customers.id, note FROM customers, orders",
        "SELECT id, name FROM customers GROUP BY name",
        "SELECT id, name FROM customers UNION SELECT id, note FROM orders",
        "SELECT * FROM adults",
        "SELECT * FROM logs",
        "SELECT * FROM (SELECT * FROM customers)",
        "WITH customers AS (SELECT 1 AS id) SELECT * FROM customers",
        "SELECT 1",
    }) |sql| try expect(!(try f.origin(sql)).editable());

    // An alias doesn't pass for the column it's named after, and expressions have none.
    const aliased = try f.origin("SELECT id, name AS age, upper(name) FROM customers");
    try expectEqualStrings("name", aliased.column(1).?.name);
    try expectEqual(null, aliased.column(2));
}

test "edits apply together or not at all" {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var f = try Fixture.open(arena);
    defer f.db.deinit();
    const st = Db.statement;
    const table = Db.findTable(f.tables, "customers").?;
    const id, const name, const age = .{ table.columns[0], table.columns[1], table.columns[2] };

    const good = [_]protocol.Query{
        try st.update(arena, .sqlite, "customers", &.{.{ .column = id, .value = .{ .integer = 2 } }}, &.{
            .{ .column = age, .old = .null, .new = .{ .integer = 54 } },
            .{ .column = name, .old = .{ .text = "Linus" }, .new = .{ .text = "x'); DROP TABLE customers; --" } },
        }),
        try st.insert(arena, .sqlite, "customers", &.{.{ .column = name, .value = .{ .text = "Grace" } }}),
        try st.delete(arena, .sqlite, "customers", &.{.{ .column = id, .value = .{ .integer = 3 } }}),
    };
    const saved = protocol.apply(&f.db, arena, io, .sqlite, &good);
    try expectEqual(null, saved.err);
    try expectEqual(3, saved.changes);
    const rows = (try f.query(.{ .sql = "SELECT name, age FROM customers ORDER BY id" })).rows;
    try expectEqual(3, rows.len);
    try expectEqualStrings("x'); DROP TABLE customers; --", rows[1][0].text);
    try expectEqual(54, rows[1][1].integer);

    // The second one is stale, so the first is undone too, through transactions and D1's batches.
    const stale = [_]protocol.Query{
        try st.insert(arena, .sqlite, "customers", &.{.{ .column = name, .value = .{ .text = "Undone" } }}),
        try st.update(arena, .sqlite, "customers", &.{.{ .column = id, .value = .{ .integer = 1 } }}, &.{
            .{ .column = name, .old = .{ .text = "Not Ada" }, .new = .{ .text = "Lost" } },
        }),
    };
    for ([_]Db.Engine{ .sqlite, .d1 }) |engine| {
        try expect(std.mem.startsWith(u8, protocol.apply(&f.db, arena, io, engine, &stale).err.?.message, "A row changed"));
        try expectEqual(3, (try f.query(.{ .sql = "SELECT count(*) FROM customers" })).rows[0][0].integer);
    }
    try expectEqual(1, protocol.apply(&f.db, arena, io, .d1, good[1..2]).changes);
}

test "browsing filters, sorts and pages" {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var f = try Fixture.open(arena);
    defer f.db.deinit();
    const st = Db.statement;
    const table = Db.findTable(f.tables, "customers").?;

    const Case = struct { st.View, []const i64 };
    for ([_]Case{
        .{ .{ .table = table }, &.{ 1, 2, 3 } },
        .{ .{ .table = table, .sort = .{ .column = "name", .desc = true } }, &.{ 3, 2, 1 } },
        .{ .{ .table = table, .limit = 1, .offset = 1 }, &.{2} },
        .{ .{ .table = table, .filters = &.{.{ .column = "name", .text = "'b" }} }, &.{3} },
        .{ .{ .table = table, .filters = &.{.{ .column = "name", .text = "%" }} }, &.{} },
        .{ .{ .table = table, .filters = &.{.{ .column = "age", .text = "null" }} }, &.{2} },
        .{ .{ .table = table, .filters = &.{ .{ .column = "age", .text = ">= 12" }, .{ .column = "id", .text = "<3" } } }, &.{1} },
        .{ .{ .sql = "SELECT * FROM customers WHERE id > 1 -- why", .sort = .{ .column = "id", .desc = true } }, &.{ 3, 2 } },
        .{ .{ .sql = "WITH a AS (SELECT 7 AS id) SELECT * FROM a" }, &.{7} },
    }) |case| {
        const rows = (try f.query(try st.browse(arena, .sqlite, case[0]))).rows;
        try expectEqual(case[1].len, rows.len);
        for (case[1], rows) |id, row| try expectEqual(id, row[0].integer);
        if (case[0].limit == 100) try expectEqual(@as(i64, @intCast(rows.len)), (try f.query(try st.count(arena, .sqlite, case[0]))).rows[0][0].integer);
    }
    try expectEqualStrings(
        "SELECT * FROM customers WHERE age > $1 AND name::text ILIKE $2 ESCAPE '!' ORDER BY id LIMIT 100",
        (try st.browse(arena, .postgres, .{ .table = table, .filters = &.{ .{ .column = "age", .text = ">5" }, .{ .column = "name", .text = "a" } } })).sql,
    );
    try expect(st.browsable("SELECT 1"));
    try expect(!st.browsable("PRAGMA table_info(x)"));
    try expect(!st.browsable("WITH a AS (SELECT 1) DELETE FROM b"));
}

test "statements: what reads, what's risky, what takes values" {
    const sql = zx.util.devtool.sql;
    for ([_][]const u8{ "SELECT 1", " -- hi\n(SELECT 'delete')", "EXPLAIN SELECT 1", "PRAGMA table_info(x)", "PRAGMA user_version;", "WITH a AS (SELECT 1) SELECT * FROM a;", "SHOW TABLES" }) |s| try expect(sql.isRead(s));
    for ([_][]const u8{ "DELETE FROM a", "WITH a AS (DELETE FROM b RETURNING *) SELECT * FROM a", "SELECT * INTO b FROM a", "EXPLAIN ANALYZE DELETE FROM a", "PRAGMA user_version = 3", "PRAGMA journal_mode(wal)", "SELECT 1; DROP TABLE a", "VACUUM" }) |s| try expect(!sql.isRead(s));

    const Case = struct { []const u8, ?sql.Risk };
    for ([_]Case{
        .{ "DELETE FROM a", .delete_all },
        .{ "update a set b = (select 1 where 1)", .update_all },
        .{ "WITH x AS (SELECT 1) DELETE FROM a", .delete_all },
        .{ "DROP TABLE a", .drop },
        .{ "TRUNCATE a", .truncate },
        .{ "DELETE FROM a WHERE id = 1", null },
        .{ "INSERT INTO a VALUES (1) ON CONFLICT DO UPDATE SET b = 1", null },
        .{ "SELECT * FROM a FOR UPDATE", null },
        .{ "CREATE TABLE a (b INT REFERENCES c ON DELETE CASCADE)", null },
        .{ "EXPLAIN DELETE FROM a", null },
    }) |case| try expectEqual(case[1], sql.riskOf(case[0]));

    try expectEqual(2, sql.paramCount("SELECT ?, '?', ? -- ?"));
    try expectEqual(2, sql.paramCount("SELECT $2, $1, $1, $$ $9 $$"));
}

test "literals, exports and structs" {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const f = Db.format;
    const Cell = protocol.Cell;

    try expectEqualStrings("SELECT 'it''s', NULL, '?'", try Db.statement.inlined(arena, .sqlite, .{ .sql = "SELECT ?, ?, '?'", .params = &.{ .{ .text = "it's" }, .null } }));
    try expectEqualStrings("SELECT 'a\\\\b'", try Db.statement.inlined(arena, .mysql, .{ .sql = "SELECT ?", .params = &.{.{ .text = "a\\b" }} }));

    const columns = [_][]const u8{ "id", "full name" };
    const rows = [_][]const Cell{ &.{ .{ .integer = 1 }, .{ .text = "a \"b\", c" } }, &.{ .null, .{ .text = "" } } };
    try expectEqualStrings("id,full name\r\n1,\"a \"\"b\"\", c\"\r\n,\"\"\r\n", try f.write(arena, .csv, .sqlite, "t", &columns, &rows));
    try expectEqualStrings("INSERT INTO t (id, \"full name\") VALUES (1, 'a \"b\", c');\nINSERT INTO t (id, \"full name\") VALUES (NULL, '');\n", try f.write(arena, .sql, .sqlite, "t", &columns, &rows));
    const json = try std.json.parseFromSliceLeaky([]const struct { id: ?i64, @"full name": []const u8 }, arena, try f.write(arena, .json, .sqlite, "t", &columns, &rows), .{});
    try expectEqual(null, json[1].id);

    try expectEqualStrings("const OrderItems = struct {\n    id: i64,\n    @\"type\": ?[]const u8,\n    paid: bool,\n};\n", try f.zigStruct(arena, "order_items", &.{
        .{ .name = "id", .type = "INTEGER", .nullable = true, .pk = true },
        .{ .name = "type", .type = "varchar(9)", .nullable = true, .pk = false },
        .{ .name = "paid", .type = "boolean", .nullable = false, .pk = false },
    }));
}

test "CSV import round-trips and explains itself" {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var f = try Fixture.open(arena);
    defer f.db.deinit();
    const table = Db.findTable(f.tables, "customers").?;

    var csv: std.Io.Writer.Allocating = .init(arena);
    try csv.writer.writeAll("name;age\r\n\"a;\"\"b\"\"\nc\";7\n\"\";\n");
    for (0..200) |i| try csv.writer.print("n{d};{d}\n", .{ i, i });
    const import = try Db.format.importCsv(arena, table, csv.written());
    try expectEqualStrings("", import.problem);
    const queries = try Db.statement.insertMany(arena, .sqlite, "customers", import.columns, import.rows);
    for (queries) |q| try expect(q.params.len <= 90);
    try expectEqual(202, protocol.apply(&f.db, arena, io, .sqlite, queries).changes);
    const rows = (try f.query(.{ .sql = "SELECT name, age FROM customers WHERE id IN (4, 5) ORDER BY id" })).rows;
    try expectEqualStrings("a;\"b\"\nc", rows[0][0].text);
    try expectEqual(7, rows[0][1].integer);
    try expectEqualStrings("", rows[1][0].text);
    try expect(rows[1][1] == .null);

    for ([_][]const u8{ "", "name\n", "nope\n1\n", "name,name\na,b\n", "name,age\na\n", "name\n\"a\n", "name\n\"a\"b\n" }) |bad|
        try expect((try Db.format.importCsv(arena, table, bad)).problem.len > 0);
}

test "plans read the same for every engine" {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var f = try Fixture.open(arena);
    defer f.db.deinit();
    const plan = Db.plan;

    const scan = try plan.parse(arena, .sqlite, try f.query(.{ .sql = try plan.explain(arena, .sqlite, "SELECT * FROM customers ORDER BY name") }));
    try expect(scan[0].scan);
    const search = try plan.parse(arena, .sqlite, try f.query(.{ .sql = try plan.explain(arena, .sqlite, "SELECT * FROM customers WHERE id = 1") }));
    for (search) |n| try expect(!n.scan);

    const postgres = try plan.parse(arena, .postgres, .{ .rows = &.{
        &.{.{ .text = "Hash Join  (cost=1..2)" }},                   &.{.{ .text = "  Hash Cond: (a.id = b.id)" }},
        &.{.{ .text = "  ->  Seq Scan on a  (cost=0..1)" }},         &.{.{ .text = "  ->  Hash  (cost=1..1)" }},
        &.{.{ .text = "        ->  Index Scan using b_pkey on b" }},
    } });
    for ([_]usize{ 0, 1, 1, 1, 2 }, postgres) |depth, n| try expectEqual(depth, n.depth);
    try expect(postgres[2].scan);
    const mysql = try plan.parse(arena, .mysql, .{ .rows = &.{&.{.{ .text = "-> Sort: a.x\n    -> Table scan on a  (rows=3)\n" }}} });
    try expectEqual(1, mysql[1].depth);
    try expect(mysql[1].scan);
}

test "the diagram places every table and link" {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var f = try Fixture.open(arena);
    defer f.db.deinit();
    const d = try Db.diagram.layout(arena, f.tables);
    try expectEqual(f.tables.len, d.boxes.len);
    try expectEqual(1, d.links.len);
    for (d.boxes, 0..) |a, i| for (d.boxes[i + 1 ..]) |b| {
        try expect(a.x != b.x or a.y + a.height <= b.y or b.y + b.height <= a.y);
    };

    // Two tables that refer to each other.
    const columns = [_]Db.Column{.{ .name = "id", .type = "", .nullable = false, .pk = true }};
    const cycle = try Db.diagram.layout(arena, &.{
        .{ .name = "a", .columns = &columns, .foreign_keys = &.{.{ .column = "id", .table = "b", .target = "id" }} },
        .{ .name = "b", .columns = &columns, .foreign_keys = &.{.{ .column = "id", .table = "a", .target = "id" }} },
    });
    try expectEqual(2, cycle.links.len);
}
