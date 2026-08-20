# Project Context Document Contract

Use this contract to keep the five root documents complementary. Adapt section labels to the repository's primary language, but preserve each role and cross-link.

## Contents

- `GENESIS.md`
- `ROADMAP.md`
- `HANDOFF.md`
- `AGENTS.md`
- `CLAUDE.md`
- Cross-document rules

## `GENESIS.md`

Treat this file as the durable source of truth for what the project is and what must remain true.

Required sections:

```markdown
# GENESIS

**As of:** YYYY-MM-DD
**Purpose:** Durable facts, accepted decisions, and invariants.

## Identity
## Decisions
## Invariants
## Current Verified Facts
## Open Decisions
## File Map
```

Use stable decision IDs when useful. Separate accepted decisions from proposals. Link `ROADMAP.md` for sequence and `HANDOFF.md` for resumable status. Do not turn transient task notes into invariants.

## `ROADMAP.md`

Treat this file as the source of truth for ordering, gates, milestones, and completion criteria.

Required sections:

```markdown
# ROADMAP

**As of:** YYYY-MM-DD

## Goal
## Current Baseline
## Gates and Milestones
## Execution Order
## Completion Evidence
```

Use `R-*` for readiness gates and `M-*` for implementation milestones when no project-native convention exists. Define a gate by evidence required to proceed; define a milestone by a bounded deliverable. Mark completion only with cited repository evidence or an observed validation result. Reference `GENESIS.md` invariants instead of restating them.

## `HANDOFF.md`

Treat this file as the shortest sufficient state needed to resume work safely.

Required sections:

```markdown
# HANDOFF

**As of:** YYYY-MM-DD
**Status:** One-sentence verified state and next entry point.

## Current State
## Next Actions
## Blockers and Open Limits
## Validation
## Entry Points
```

Keep current state factual and actionable. Record commands with pass/fail/not-run status. Point durable decisions to `GENESIS.md` and ordering to `ROADMAP.md`; do not copy their full narratives.

## `AGENTS.md`

Treat this file as the canonical repository-wide operating contract shared by coding agents.

Required sections:

```markdown
# AGENTS.md — Repository Working Rules

## Start Here
## Working Modes
## Boundaries and Rules
## Validation
## Documentation Updates
```

Set the default reading order to `GENESIS.md` → `ROADMAP.md` → `HANDOFF.md` → relevant design documents → changed code and tests. Include only commands verified from repository tooling. State how to report commands that cannot be run. Add nested `AGENTS.md` files only when a subtree truly needs narrower rules.

If the repository has no native mode convention, use concise read-only discussion/question/report modes and an implementation mode that respects the user's approval requirements. Do not invent slash commands that the active agent environment cannot support.

## `CLAUDE.md`

Treat this file as a thin compatibility entry point:

```markdown
# CLAUDE.md

Follow the project working rules and required reading order in [AGENTS.md](AGENTS.md).
```

Add Claude-specific instructions only when they are necessary and cannot be expressed in `AGENTS.md`. Avoid copying the full working rules because duplicate rules drift.

## Cross-document rules

- Use `ROADMAP.md` as the only roadmap filename.
- Keep one consistent as-of date for a single initialization pass.
- Keep decisions and invariants in `GENESIS.md`, ordering in `ROADMAP.md`, resumable state in `HANDOFF.md`, operating rules in `AGENTS.md`, and tool-specific delegation in `CLAUDE.md`.
- Link rather than duplicate. Preserve repository-native terminology and identifiers.
- Mark inference explicitly. Never convert an unknown into a decision to fill a template.
- Avoid TODO placeholders in the delivered set. Use explicit open decisions or not-run validation entries instead.
- Never include secrets, tokens, private keys, or credential values.
