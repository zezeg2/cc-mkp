---
name: analyze
description: Use when the user asks to find references, list symbols, detect dead code, check unused imports, measure complexity, view dependency graphs, import maps, type hierarchies, code statistics, or analyze change impact. Triggers on keywords like "find references", "where is used", "symbol list", "dead code", "unused imports", "complexity", "dependency graph", "import map", "type hierarchy", "code stats", "diff impact", "analyze code", "code quality".
---

# AST Analyze

tree-sitter AST-based code analysis toolkit. All commands are read-only — no dry-run needed.

**Script path**: `~/.claude/plugins/local/ast-refactor/scripts/`
**Supported languages**: TypeScript/JavaScript, Python, Java, Kotlin, Dart

## Core Rules

1. **Use `--format json`** → Parse results for follow-up decisions
2. Analysis scripts are read-only — no `--dry-run` needed
3. For `unused-imports.sh --fix`, run `--dry-run` first (it modifies files)

## Choosing the Right Script

```
Where is a symbol used?       → find-references.sh --symbol NAME --path DIR
List all symbols?             → symbol-list.sh --path DIR
Dead code?                    → dead-code.sh --path DIR
Unused imports?               → unused-imports.sh --path DIR
Function complexity?          → complexity-report.sh --path DIR --threshold 10
File dependency graph?        → dependency-graph.sh --path DIR --format mermaid
Import matrix?                → import-map.sh --path DIR --format table
Class inheritance hierarchy?  → type-hierarchy.sh --symbol CLASS --path DIR
Code statistics?              → code-stats.sh --path DIR
Change impact analysis?       → diff-impact.sh --commit HEAD~1..HEAD
```

## Execution Templates

> `S=~/.claude/plugins/local/ast-refactor/scripts` is used as shorthand.

### Find Symbol References

```bash
bash $S/find-references.sh --symbol SYMBOL_NAME --path ./src --format json
```

### Symbol List

```bash
bash $S/symbol-list.sh --path ./src --format json
```

### Dead Code Detection

```bash
bash $S/dead-code.sh --path ./src --format json
```

### Unused Import Detection

```bash
bash $S/unused-imports.sh --path ./src --format json

# Auto-remove (dry-run first!):
bash $S/unused-imports.sh --path ./src --fix --dry-run
bash $S/unused-imports.sh --path ./src --fix
```

### Complexity Analysis

```bash
bash $S/complexity-report.sh --path ./src --threshold 10 --format json
```

### Dependency Graph

```bash
bash $S/dependency-graph.sh --path ./src --format mermaid
```

### Import Matrix

```bash
bash $S/import-map.sh --path ./src --format table
```

### Type Hierarchy

```bash
bash $S/type-hierarchy.sh --symbol ClassName --path ./src --format json
```

### Code Statistics

```bash
bash $S/code-stats.sh --path ./src --format json
```

### Change Impact Analysis

```bash
bash $S/diff-impact.sh --commit HEAD~1..HEAD --path ./src --format json
```

## Standard Workflow

```
code-stats.sh (overview) → dead-code.sh + unused-imports.sh (detect issues) → complexity-report.sh (complexity) → summarize findings
```

## Validate (after --fix operations)

```bash
bash $S/validate.sh --path ./src --format json
```

## Feedback

Submit feedback ONLY on failure or critical defects:

```bash
bash $S/submit-feedback.sh --script SCRIPT_NAME.sh --status fail --error "Error message"
```
