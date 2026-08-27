# Project Context Document Contract

Use this contract to keep the six root documents complementary. Adapt section labels to the repository's primary language, but preserve each role, required content, and cross-link.

## Contents

- `GENESIS.md`
- `SYSTEM.md`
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

Use stable decision IDs when useful. Separate accepted decisions from proposals. Record adoption of the Human Legibility Contract as an invariant or accepted decision, and keep its operating details canonical in `AGENTS.md`. Link `SYSTEM.md` for current architecture, `ROADMAP.md` for sequence, and `HANDOFF.md` for resumable status. Do not turn transient task notes into invariants.

## `SYSTEM.md`

Treat this file as the human-maintained source of truth for the currently implemented system structure and runtime behavior. Every material claim must point to concrete repository evidence. Record proposals in `ROADMAP.md`, not here, and mark incomplete or contradictory evidence as unknown.

Required sections:

```markdown
# SYSTEM

**As of:** YYYY-MM-DD
**Purpose:** Verified map of the implemented architecture and runtime.

## Executables and Deployment Units
## Capabilities and Use Cases
## External Boundaries and Implementations
## State Ownership and Data Stores
## Request and Event Flows
## Workers and Background Tasks
## Lifecycle and Failure Domains
## Architecture Evidence
## Unknowns and Verification Gaps
```

Document at least:

- executables, services, deployment units, and their responsibilities;
- composition roots or designated bootstrap modules and the concrete implementations wired to each boundary;
- public application and use-case APIs;
- interfaces, traits, ports, DTOs, events, messages, protocol schemas, database schemas, and migrations that define boundaries;
- state ownership, reads, writes, and external side effects for each major capability;
- representative request and event flows from entry point through state and side effects, including error propagation and cancellation;
- managed workers and background tasks, including what starts, fails, restarts, cancels, and stops together;
- exact files or symbols that let a reviewer verify each structure.

Do not use an automatically generated dependency graph as a substitute for the human-maintained map. Use generated graphs only as supporting validation evidence.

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

Use `R-*` for readiness gates and `M-*` for implementation milestones when no project-native convention exists. Define a gate by evidence required to proceed; define a milestone by a bounded deliverable. Mark completion only with cited repository evidence or an observed validation result. Reference `GENESIS.md` invariants and the verified `SYSTEM.md` baseline instead of restating them.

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

Keep current state factual and actionable. Record commands with pass/fail/not-run status. Point durable decisions to `GENESIS.md`, current architecture to `SYSTEM.md`, and ordering to `ROADMAP.md`; do not copy their full narratives. Record known system-map drift or verification gaps only while they affect resumption.

## `AGENTS.md`

Treat this file as the canonical repository-wide operating contract shared by coding agents.

Required top-level sections:

```markdown
# AGENTS.md — Repository Working Rules

## Start Here
## Working Modes
## Boundaries and Rules
## Human Legibility Contract
## Validation
## Documentation Updates
```

Set the default reading order to `GENESIS.md` → `SYSTEM.md` → `ROADMAP.md` → `HANDOFF.md` → relevant design documents → changed code and tests. Include only commands verified from repository tooling. State how to report commands that cannot be run. Add nested `AGENTS.md` files only when a subtree truly needs narrower rules.

If the repository has no native mode convention, use concise read-only discussion/question/report modes and an implementation mode that respects the user's approval requirements. Do not invent slash commands that the active agent environment cannot support.

### Required Human Legibility Contract

Write the Human Legibility Contract as enforceable repository instructions, not a summary of aspirations. Preserve all requirements below while adapting terminology to the repository.

#### Legibility standard and official surfaces

- Require a reviewer to understand the system's executables, responsibilities, capabilities, external boundaries, implementations, composition, lifecycle, state changes, and side effects from the designated architecture surfaces without repository-wide search.
- Designate executable and process entry points, composition roots or bootstrap modules, public application and use-case APIs, external-dependency ports, transport and message schemas, database schemas and migrations, worker lifecycle definitions, and `SYSTEM.md` as the official architecture surfaces.
- Keep business rules out of executable entry points. Limit them to configuration loading, dependency assembly, execution, and shutdown management.
- Require major component construction and wiring to remain explicit at the composition root.

#### Explicit boundaries

- Express external dependencies through interfaces, traits, ports, or explicit function contracts, and express crossing data through identifiable DTOs, commands, events, messages, or schemas.
- Keep public surfaces small, declarations cohesive, and contract-to-implementation wiring visible at the composition root.
- Forbid bypassing established boundaries to access another layer's implementation directly.
- Do not hide architecture or behavior behind global mutable state, service locators, implicit runtime registration, hard-to-trace callbacks, hidden side effects, unmanaged goroutines or async tasks, excessive reflection or macros, runtime string lookup, or generic registries or context objects that obscure dependency direction.
- If one of those mechanisms is necessary, require a proposal covering necessity, alternatives, and the human-visible inspection surface, followed by explicit user approval before implementation.

#### Architecture boundary change gate

- Stop before implementation and obtain explicit user approval for a material architecture-boundary change.
- Treat package, module, crate, service, or binary addition/removal/split/merge; responsibility movement among Domain, Application, Transport, or Adapter; a new dependency direction; public interface, trait, port, DTO, event, protocol, database schema, or external API change; a new worker or background task; lifecycle policy change; direct boundary bypass; or a mechanism not explainable through existing architecture surfaces as a boundary change.
- Before approval, report: current boundaries and responsibilities; proposed boundaries and responsibilities; dependency direction before and after; changed public surfaces; affected packages, crates, binaries, and deployment units; runtime and lifecycle changes; alternatives and tradeoffs; and updates to `SYSTEM.md` and validation rules.
- Do not classify private helpers, internal refactors, a new implementation behind an approved port, tests, behavior-preserving internal data-structure changes, or handlers following an existing pattern as boundary changes unless they alter a public contract, responsibility, or dependency direction.
- If classification is uncertain, stop and ask the user.

#### System-map maintenance and completion

- Keep `SYSTEM.md` synchronized in the same task whenever system structure, boundaries, lifecycle, state ownership, runtime flow, or deployment units change.
- Consider work incomplete until a reviewer can trace entry point, application or use-case behavior, crossed boundaries, state reads and writes, external side effects, error propagation, failure handling, cancellation, and shutdown through the official architecture surfaces.
- If existing surfaces cannot explain a proposed feature, require a proposal for the surface to add or expand before implementation.

#### Required completion report

Require every completed task to emit the parent `System Changes` heading and every child heading below. Do not flatten or omit the parent heading. Write `No change` or the repository language equivalent when an item is unchanged:

```markdown
## System Changes

### Executables and Deployment Units
### Architecture Boundaries
### Public Surfaces
### Runtime Flow
### State and Side Effects
### Lifecycle
### External Dependencies
### Review Order
```

Under `Review Order`, list the files a human should read first to understand the change.

## `CLAUDE.md`

Treat this file as a thin compatibility entry point:

```markdown
# CLAUDE.md

Follow the project working rules and required reading order in [AGENTS.md](AGENTS.md).
```

Add Claude-specific instructions only when they are necessary and cannot be expressed in `AGENTS.md`. Avoid copying the full working rules because duplicate rules drift.

## Cross-document rules

- Use `ROADMAP.md` as the only roadmap filename and `SYSTEM.md` as the only system-map filename.
- Migrate `PRODUCT_ROADMAP.md`, `SYSTEM_MAP.md`, and `docs/system-map.md`; do not retain stale files or references.
- Keep one consistent as-of date across `GENESIS.md`, `SYSTEM.md`, `ROADMAP.md`, and `HANDOFF.md` for a single initialization pass.
- Keep decisions and invariants in `GENESIS.md`, implemented architecture in `SYSTEM.md`, ordering in `ROADMAP.md`, resumable state in `HANDOFF.md`, operating rules in `AGENTS.md`, and tool-specific delegation in `CLAUDE.md`.
- Link rather than duplicate. Preserve repository-native terminology and identifiers.
- Mark inference explicitly. Never convert an unknown into a decision or verified architecture claim to fill a template.
- Avoid TODO placeholders in the delivered set. Use explicit open decisions, verification gaps, or not-run validation entries instead.
- Never include secrets, tokens, private keys, or credential values.
