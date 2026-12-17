; extends

([
  (plain_value)
  (keyword_query)
] @constant.builtin
  (#set! priority 99))

((keyframes_name) @constant.builtin
  (#set! priority 101))

((unit) @type.builtin
  (#set! priority 101))

(color_value
  "#" @string.special)
