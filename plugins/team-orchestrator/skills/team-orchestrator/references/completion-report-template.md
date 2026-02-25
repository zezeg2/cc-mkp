# Completion Report & Communication Log Templates

Two documents generated after team execution: a communication log (Phase 6)
and a completion report (Phase 7). Both saved to `docs/team_plan/`.

---

## Communication Log Template

**File**: `docs/team_plan/{team-name}-comms-log.md`

```markdown
# {Team Name} — Communication Log

> Generated: {date}
> Team: {team_name}
> Duration: {start_time} — {end_time}

## Message Timeline

| # | Time | From | To | Type | Summary |
|---|------|------|----|------|---------|
| 1 | {timestamp} | `lead` | all | broadcast | Monorepo ready, start work |
| 2 | {timestamp} | `core-eng` | all | broadcast | Types finalized |
| 3 | {timestamp} | `core-eng` | `cli-dev`, `be-dev` | message | Registry + config ready |
| 4 | {timestamp} | `be-dev` | `fe-dev` | message | API endpoint spec |
| 5 | {timestamp} | `be-dev` | `fe-dev` | message | WebSocket protocol |
| ... | ... | ... | ... | ... | ... |

## Task State Transitions

| Task | Owner | pending → in_progress | in_progress → completed | Duration |
|------|-------|----------------------|------------------------|----------|
| T1 | `lead` | {timestamp} | {timestamp} | {Xm} |
| T2 | `core-eng` | {timestamp} | {timestamp} | {Xm} |
| ... | ... | ... | ... | ... |

## Key Decisions & Agreements

### Interface Agreements

| Between | Agreement | Timestamp |
|---------|-----------|-----------|
| `be-dev` → `fe-dev` | API: GET /api/checks returns HealthReport JSON | {timestamp} |
| `be-dev` → `fe-dev` | WS: { type: 'report', data: HealthReport } | {timestamp} |
| `be-dev` → `cli-dev` | POST /api/checks accepts HealthReport body | {timestamp} |

### Blockers & Resolutions

| Blocker | Reported by | Resolved by | Resolution | Time to resolve |
|---------|------------|-------------|------------|-----------------|
| {description} | `{agent}` | `{agent}` | {how resolved} | {Xm} |

## Agent Activity Summary

| Agent | Messages Sent | Messages Received | Tasks Completed | Active Duration |
|-------|--------------|-------------------|-----------------|-----------------|
| `lead` | {n} | {n} | {n} | {Xm} |
| `core-eng` | {n} | {n} | {n} | {Xm} |
| ... | ... | ... | ... | ... |
```

### How to Compile the Log

During Phase 5 (Team Execution), the team lead tracks:

1. **Every SendMessage call** — record sender, recipient, type, summary, timestamp
2. **Every TaskUpdate status change** — record task ID, old/new status, owner, timestamp
3. **Teammate messages received** — captured automatically in conversation
4. **Idle/shutdown notifications** — note timestamps for duration calculation
5. **Integration fixes** — record what broke, how it was fixed, which agent's code

Store these in memory during execution and write the log document in Phase 6.

---

## Completion Report Template

**File**: `docs/team_plan/{team-name}-report.md`

```markdown
# {Team Name} — Completion Report

> Generated: {date}
> Project: {project_name}
> Status: Complete

## 1. Executive Summary

{2-3 sentences: what was built, how many agents, total wall-clock time}

**Key metrics:**
- Team size: {n} agents
- Total tasks: {n} completed / {n} total
- Total tests: {n} passing
- Total commits: {n}
- Duration: ~{X} minutes

## 2. Team Roster

| Agent | Role | Skills Equipped | Tasks | Commits | Tests |
|-------|------|----------------|-------|---------|-------|
| `lead` | Team Lead | {skills} | {n} | {n} | — |
| `core-eng` | Core Engineer | {skills} | {n} | {n} | {n} |
| `cli-dev` | CLI Developer | {skills} | {n} | {n} | {n} |
| `be-dev` | Backend Dev | {skills} | {n} | {n} | {n} |
| `fe-dev` | Frontend Dev | {skills} | {n} | {n} | {n} |

## 3. Task Completion Matrix

| Phase | Task | Owner | Status | Key Commit | Notes |
|-------|------|-------|--------|------------|-------|
| 1 | T1: {title} | `lead` | completed | {hash} | {notes} |
| 2 | T2: {title} | `core-eng` | completed | {hash} | {notes} |
| ... | ... | ... | ... | ... | ... |

## 4. Test Results

| Package | Test Files | Tests | Pass | Fail |
|---------|-----------|-------|------|------|
| @{project}/shared | {n} | {n} | {n} | {n} |
| @{project}/cli | {n} | {n} | {n} | {n} |
| @{project}/api | {n} | {n} | {n} | {n} |
| @{project}/web | {n} | {n} | {n} | {n} |
| **Total** | **{n}** | **{n}** | **{n}** | **{n}** |

## 5. Integration Fixes

Issues discovered and fixed during integration testing:

| # | Issue | Package | Fix | Severity |
|---|-------|---------|-----|----------|
| 1 | {description} | {package} | {fix applied} | {minor/major} |
| ... | ... | ... | ... | ... |

## 6. Communication Stats

| Metric | Value |
|--------|-------|
| Total messages | {n} |
| Broadcasts | {n} |
| Direct messages | {n} |
| Key handoff points | {n} |
| Blockers encountered | {n} |
| Average response time | {Xm} |

**Communication flow diagram:**
```
lead ←→ core-eng: {n} messages
lead ←→ cli-dev: {n} messages
lead ←→ be-dev: {n} messages
lead ←→ fe-dev: {n} messages
be-dev → fe-dev: {n} messages (API spec, WS protocol)
core-eng → all: {n} broadcasts (type finalization)
```

## 7. Skill Usage

### Equipped vs Invoked

| Agent | Equipped | Actually Invoked | External Discovered |
|-------|----------|-----------------|-------------------|
| `lead` | {skills} | {skills} | {none / skill names} |
| `core-eng` | {skills} | {skills} | {none / skill names} |
| ... | ... | ... | ... |

### External Skill Discovery

| Role | Search Query | Results Found | Installed | Reason |
|------|-------------|---------------|-----------|--------|
| {role} | `npx skills find {query}` | {n} results | {yes/no} | {why installed or not} |

## 8. Artifacts

| Document | Path | Description |
|----------|------|-------------|
| Design Document | `docs/plans/{date}-{name}-design.md` | Architecture and requirements |
| Implementation Plan | `docs/plans/{date}-{name}-implementation.md` | Bite-sized task plan |
| Collaboration Guide | `docs/team_plan/{name}-guide.md` | Team roles, tasks, protocols |
| Communication Log | `docs/team_plan/{name}-comms-log.md` | Full message timeline |
| Completion Report | `docs/team_plan/{name}-report.md` | This document |

## 9. Lessons Learned

### What Worked Well

- {observation 1}
- {observation 2}

### Areas for Improvement

- {observation 1}
- {observation 2}

### Recommendations for Next Run

- {recommendation 1}
- {recommendation 2}
```

---

## Template Usage Notes

- The communication log should be written during or immediately after Phase 5,
  while message details are still in context
- The completion report references the communication log, so write the log first
- For short projects (< 10 tasks), the comms log and report may be combined
  into a single document
- The "Lessons Learned" section is critical — capture honest observations about
  what the team-orchestrator skill should improve
- Keep both documents factual and concise; avoid verbose descriptions
