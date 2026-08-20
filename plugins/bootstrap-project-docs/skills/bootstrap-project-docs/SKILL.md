---
name: bootstrap-project-docs
description: Initialize or reconcile a repository's evidence-based project context set using GENESIS.md, ROADMAP.md, HANDOFF.md, AGENTS.md, and CLAUDE.md. Use when Codex is asked to bootstrap project documentation, establish agent onboarding and operating rules, split facts and invariants from milestones and current-session status, migrate PRODUCT_ROADMAP.md to ROADMAP.md, or repair drift and cross-links among these five root documents.
---

# Bootstrap Project Docs

Create a compact repository context system from verified evidence. Keep `ROADMAP.md` as the only roadmap filename and keep the five documents distinct rather than duplicating the same status narrative.

## Preserve scope and existing work

1. Resolve the repository root with `git rev-parse --show-toplevel` when Git is available; otherwise use the user-specified directory.
2. Inspect `git status --short` before editing. Treat existing and untracked content as user-owned.
3. Limit changes to `GENESIS.md`, `ROADMAP.md`, `HANDOFF.md`, `AGENTS.md`, `CLAUDE.md`, and cross-links in documentation explicitly included by the request. Do not change product code while initializing this set.
4. Read every applicable `AGENTS.md` before changing files and obey narrower repository instructions.
5. Never discard an existing rule, decision, or unresolved item merely to make the new set shorter. Reclassify it into the correct document or report the conflict.

## Build an evidence inventory

Read existing sources before drafting. Prefer this order when the files exist:

1. `GENESIS.md`
2. `ROADMAP.md`; read legacy `PRODUCT_ROADMAP.md` as migration input when present
3. `HANDOFF.md`
4. `AGENTS.md`
5. `CLAUDE.md`
6. `README*`, architecture and design documents, package manifests, CI workflows, build scripts, tests, and relevant source entry points

Use `rg --files` and targeted `rg` searches instead of loading generated, vendored, dependency, or build-output trees. Infer the repository's primary language, toolchain, validation commands, architecture boundaries, and implemented capabilities from direct evidence.

Classify each candidate statement before writing:

- **Verified fact**: supported by current files, tests, configuration, or an observed command result.
- **Recorded decision**: explicitly documented as accepted; preserve its identifier when one exists.
- **Proposal**: intended direction without accepted evidence; place it in the roadmap or unresolved section.
- **Unknown**: unresolved or contradictory; state it as such and do not silently choose a value.

Do not claim a milestone, gate, feature, or test is complete from names, stubs, TODOs, or plans alone. Record exact commands as passed only when they were actually run; otherwise mark them not run.

## Apply the document contract

Read [references/document-contract.md](references/document-contract.md) completely before drafting. Use its required roles, sections, and cross-links while adapting wording and depth to the repository's language and maturity.

Create or reconcile documents in this order:

1. `GENESIS.md` — establish identity, accepted decisions, invariants, verified current facts, unresolved decisions, and the evidence/file map.
2. `ROADMAP.md` — derive gates and implementation milestones from `GENESIS.md`; distinguish entry criteria from deliverables and completion evidence.
3. `HANDOFF.md` — capture the current resumable state, next bounded work, blockers, recent verification, and exact entry points.
4. `AGENTS.md` — encode repository-wide reading order, operating boundaries, commands, validation, and document ownership rules.
5. `CLAUDE.md` — point to `AGENTS.md` as the canonical shared instructions and include only Claude-specific additions that cannot live there.

Use one consistent as-of date. Prefer stable identifiers for decisions, gates, and milestones when the repository already uses them. Keep secrets, credentials, personal tokens, and environment-specific private values out of all five files.

## Normalize the roadmap filename

- Use `ROADMAP.md`; never introduce `PRODUCT_ROADMAP.md` in the initialized set.
- When only `PRODUCT_ROADMAP.md` exists, read it, migrate its valid content into `ROADMAP.md`, update in-scope cross-links, and remove the legacy file within the authorized documentation initialization.
- When both files contain substantive content, stop before merging and ask which source is canonical unless one is only an unambiguous pointer to the other.
- Preserve Git history with a rename when practical, then make content changes separately enough to remain reviewable.

## Validate and report

Run:

```bash
python3 <this-skill-directory>/scripts/validate_project_docs.py <repository-root>
```

Fix structural errors and stale `PRODUCT_ROADMAP.md` references. Then review the diff for invented facts, duplicated responsibilities, overwritten user content, inconsistent dates, secrets, and unsupported completion claims.

Report:

- documents created, migrated, or reconciled;
- key evidence sources and assumptions;
- validation results and commands actually run;
- unresolved conflicts, unverified claims, and intentionally deferred decisions.
