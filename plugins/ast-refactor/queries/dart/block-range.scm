; block-range.scm — Dart
; Captures function boundaries for extract-function.

; Top-level and method function bodies
(function_signature
  name: (identifier) @block.name)

(function_body
  (block) @block.body)
