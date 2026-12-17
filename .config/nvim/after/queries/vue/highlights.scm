; extends

(directive_attribute
  [
    ":"
    "@"
    "#"
  ] @punctuation.delimiter)

(directive_attribute
  (directive_value) @tag.attribute)

(directive_modifiers
  [
    "."
    (directive_modifier)
  ] @variable)

(directive_name) @keyword

(directive_attribute
  (quoted_attribute_value
    [
      "\""
      "'"
    ] @string))
