; Data and import maps, which the rule for scripts before it takes for code.
((script_element
  (start_tag (attribute (attribute_name) @_name (quoted_attribute_value (attribute_value) @_type)))
  (raw_text) @injection.content)
 (#eq? @_name "type")
 (#match? @_type "json|importmap")
 (#set! injection.language "json"))
