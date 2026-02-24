; Assignment value captures for inline-variable (Dart)

; final/var declarations with initializer
(initialized_variable_definition
  name: (identifier) @variable.name
  value: (_) @variable.value)

; const/final top-level declarations
(static_final_declaration
  (identifier) @variable.name
  (_) @variable.value)
