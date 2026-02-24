; Dart inheritance queries

; Class with superclass (extends)
(class_definition
  name: (identifier) @class.name
  superclass: (superclass
    (type_identifier) @class.extends))

; Class with mixins (with)
(class_definition
  name: (identifier) @class.name
  superclass: (superclass
    (mixins
      (type_identifier) @class.mixin)))

; Class with interfaces (implements)
(class_definition
  name: (identifier) @class.name
  (interfaces
    (type_identifier) @class.implements))
