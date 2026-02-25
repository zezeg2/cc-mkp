---
name: rename
description: Use when the user asks to rename symbols, variables, functions, classes, files, or convert naming conventions. Triggers on keywords like "rename", "symbol rename", "rename file", "rename case", "batch rename", "camelCase", "snake_case", "PascalCase", "selective rename", "rename variable", "rename function", "rename class".
---

# AST Rename

tree-sitter AST-based symbol and file renaming. Only renames actual code references — skips strings and comments.

**Script path**: `~/.claude/plugins/local/ast-refactor/scripts/`
**Supported languages**: TypeScript/JavaScript, Python, Java, Kotlin, Dart

## Core Rules

1. **Always run `--dry-run` first** → Show results to user → Execute after confirmation
2. **Always run `validate.sh` after execution** → Check for syntax/import breakage
3. **Use `--format json`** → Parse results for follow-up decisions

## Choosing the Right Script

```
Single symbol rename?
├─ Entire project  → rename-symbol.sh --scope project
├─ Specific file   → rename-symbol.sh --scope file --file FILE
├─ Line range only → rename-symbol.sh --file FILE --start-line N --end-line M
└─ Selected refs   → selective-rename.sh --include-lines "N,M"

Multiple symbols at once?
└─ batch-rename.sh --map rename-map.json

Naming convention conversion? (camelCase→snake_case etc.)
└─ rename-case.sh --to snake

File rename + import update?
└─ rename-file.sh --file OLD --new NEW
```

## Execution Templates

> `S=~/.claude/plugins/local/ast-refactor/scripts` is used as shorthand.

### Rename Symbol

```bash
# Step 1: dry-run
bash $S/rename-symbol.sh --symbol OLD_NAME --new NEW_NAME --path ./src --dry-run --format json

# Step 2: execute after user confirmation
bash $S/rename-symbol.sh --symbol OLD_NAME --new NEW_NAME --path ./src --format json

# Step 3: validate
bash $S/validate.sh --path ./src --format json
```

### Selective Rename

```bash
# Step 1: list all references
bash $S/selective-rename.sh --symbol OLD --new NEW --path ./src

# Step 2: rename only specific lines
bash $S/selective-rename.sh --symbol OLD --new NEW --path ./src --include-lines "12,15,20" --dry-run
```

### Batch Rename

```bash
# Create rename-map.json first:
# {"renames": [{"old": "userId", "new": "accountId"}, {"old": "getData", "new": "fetchData"}]}

bash $S/batch-rename.sh --map rename-map.json --path ./src --dry-run
```

### Rename Case (Naming Convention)

```bash
bash $S/rename-case.sh --symbol camelCaseName --to snake --path ./src --dry-run
```

Targets: `camel`, `snake`, `pascal`, `kebab`

### Rename File

```bash
# Step 1: dry-run
bash $S/rename-file.sh --file src/old-name.ts --new src/new-name.ts --dry-run --format json

# Step 2: execute
bash $S/rename-file.sh --file src/old-name.ts --new src/new-name.ts --format json

# Step 3: validate
bash $S/validate.sh --path ./src --format json
```

## Standard Workflow

```
find-references.sh (understand usage) → rename-symbol.sh --dry-run (preview) → user confirms → rename-symbol.sh (execute) → validate.sh (verify)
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
