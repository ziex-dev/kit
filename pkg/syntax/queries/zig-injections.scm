; SQL: the string passed to a `Db` call, wherever it sits among the arguments:
; `db.run(sql, args)`, `db.get(gpa, sql, args)`, `tx.rows(gpa, T, sql, args)`,
; `ctx.db.all(...)`, `batch.row(T, sql, args)`, `Db.rows(T, sql, args)`.
; Strings inside the args tuple are not direct arguments, so they stay plain.
((call_expression
    function: (field_expression
        object: [
            (identifier) @_db
            (field_expression member: (identifier) @_db)
        ]
        member: (identifier) @_method)
    [
        (string
            (string_content) @injection.content)
        (multiline_string) @injection.content
    ])
 (#any-of? @_db "db" "database" "tx" "txn" "conn" "batch" "session" "Db")
 (#any-of? @_method "run" "get" "all" "row" "rows" "prepare" "query" "exec")
 (#set! injection.language "sql"))

; SQL: a declaration marked by a `// @sql()` comment on the line above.
;   // @sql()
;   const users = "SELECT * FROM users";
((comment) @_marker
 .
 (variable_declaration
    [
        (string
            (string_content) @injection.content)
        (multiline_string) @injection.content
    ])
 (#match? @_marker "^//\\s*.sql\\(")
 (#set! injection.language "sql"))
