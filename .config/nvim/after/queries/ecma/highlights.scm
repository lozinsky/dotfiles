; extends

(new_expression
  constructor: (identifier) @type)

((identifier) @variable
  (#any-of? @variable "arguments" "module" "console" "window" "document" "self"))

(regex_flags) @keyword.operator
