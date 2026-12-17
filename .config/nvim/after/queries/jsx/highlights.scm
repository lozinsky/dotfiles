; extends

(jsx_opening_element
  (member_expression
    (identifier) @tag))

(jsx_closing_element
  (member_expression
    (identifier) @tag))

(jsx_self_closing_element
  (member_expression
    (identifier) @tag))

(html_character_reference) @string.special
