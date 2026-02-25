---
name: refactor
description: Use when the user asks to extract functions, inline variables, move symbols between files, or change function signatures. Triggers on keywords like "extract function", "inline variable", "move symbol", "change signature", "add parameter", "remove parameter", "rename parameter", "reorder parameters", "refactor", "restructure code".
---

# AST Refactor

tree-sitter AST-based structural refactoring. Accurately processes only code symbols, excluding strings and comments.

**Script path**: `~/.claude/plugins/local/ast-refactor/scripts/`
**Supported languages**: TypeScript/JavaScript, Python, Java, Kotlin, Dart

## Core Rules

1. **Always run `--dry-run` first** → Show results to user → Execute after confirmation
2. **Always run `validate.sh` after execution** → Check for syntax/import breakage
3. **Use `--format json`** → Parse results for follow-up decisions

## Choosing the Right Script

```
Extract code block into a new function?
└─ extract-function.sh --file FILE --start-line N --end-line M --name FUNC

Replace variable with its value and remove declaration?
└─ inline-variable.sh --symbol VAR --file FILE

Move symbol to another file?
└─ move-symbol.sh --symbol NAME --from FILE --to FILE

Add/remove/rename function parameters?
└─ change-signature.sh --symbol FUNC --add-param "name:type=default"
```

## Execution Templates

> `S=~/.claude/plugins/local/ast-refactor/scripts` is used as shorthand.

### Extract Function

```bash
bash $S/extract-function.sh --file src/utils.ts --start-line 10 --end-line 25 --name newFuncName --dry-run

# After confirmation:
bash $S/extract-function.sh --file src/utils.ts --start-line 10 --end-line 25 --name newFuncName
bash $S/validate.sh --path ./src --format json
```

### Inline Variable

```bash
bash $S/inline-variable.sh --symbol varName --file src/api.ts --dry-run

# After confirmation:
bash $S/inline-variable.sh --symbol varName --file src/api.ts
bash $S/validate.sh --path ./src --format json
```

### Move Symbol

```bash
bash $S/move-symbol.sh --symbol SymbolName --from src/old.ts --to src/new.ts --path ./src --dry-run

# After confirmation:
bash $S/move-symbol.sh --symbol SymbolName --from src/old.ts --to src/new.ts --path ./src
bash $S/validate.sh --path ./src --format json
```

### Change Function Signature

```bash
# Add parameter
bash $S/change-signature.sh --symbol funcName --path ./src --add-param "timeout:number=5000" --dry-run

# Remove parameter
bash $S/change-signature.sh --symbol funcName --path ./src --remove-param "legacyParam" --dry-run

# Rename parameter
bash $S/change-signature.sh --symbol funcName --path ./src --rename-param "oldParam:newParam" --dry-run

# Reorder parameters
bash $S/change-signature.sh --symbol funcName --path ./src --reorder-params "a,b,c" --dry-run
```

## Standard Workflow

```
symbol-list.sh (assess current state) → extract-function.sh / move-symbol.sh --dry-run → user confirms → execute → validate.sh (verify)
```

## Git Integration

Add to any modification script:

```bash
--git                    # Auto-stage changed files
--git-commit "message"   # Auto-commit (includes --git)
```

## Undo

```bash
bash $S/undo.sh --list
bash $S/undo.sh --last
```

## Feedback

Submit feedback ONLY on failure or critical defects:

```bash
bash $S/submit-feedback.sh --script SCRIPT_NAME.sh --status fail --error "Error message"
```
