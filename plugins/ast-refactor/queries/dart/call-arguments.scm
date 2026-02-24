; Dart call site queries

; Function/method call via selector with arguments
(identifier) @call.name
(selector
  (argument_part
    (arguments) @call.arguments))

; Constructor invocation
(constructor_signature
  name: (identifier) @call.name
  parameters: (formal_parameter_list) @call.arguments)
