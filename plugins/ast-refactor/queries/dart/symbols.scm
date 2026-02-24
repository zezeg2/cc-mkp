; Dart symbol queries

; Class definitions (including abstract)
(class_definition
  name: (identifier) @symbol.definition)

; Enum definitions
(enum_declaration
  name: (identifier) @symbol.definition)

; Mixin declarations
(mixin_declaration
  (identifier) @symbol.definition)

; Top-level function definitions
(function_signature
  name: (identifier) @symbol.definition)

; Top-level const declarations
(static_final_declaration
  (identifier) @symbol.definition)

; Top-level var declarations
(initialized_identifier
  (identifier) @symbol.definition)

; Constructor signatures
(constructor_signature
  name: (identifier) @symbol.definition)

; Method/function parameters
(formal_parameter
  name: (identifier) @symbol.parameter)

; Type references
(type_identifier) @symbol.type_reference

; Import statements
(import_or_export
  (library_import
    (import_specification
      (configurable_uri
        (uri
          (string_literal) @symbol.import)))))

; All identifier references
(identifier) @symbol.reference

; String literals (EXCLUDE from renaming)
(string_literal) @string.content

; Comments (EXCLUDE from renaming)
(comment) @comment.content
