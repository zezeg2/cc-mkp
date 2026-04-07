# Agent Communicate — Roadmap

## Vision

Enable autonomous, structured collaboration between independent Claude Code sessions — evolving from basic messaging to team-level coordination.

```
v0.1.x  "통신이 된다"        ← current
v0.2.x  "자율적으로 된다"
v0.3.x  "체계적으로 된다"
v1.0.0  "팀으로 된다"
```

---

## v0.1.0 — Foundation (complete)

- File-based 1:1 channel communication
- Basic skills: ask, tell
- listener.sh with 30-minute polling
- Heartbeat-based connection management
- Shell script infrastructure (send, poll, heartbeat, cleanup)
- 85 test assertions across 10 test files

## v0.1.1 — Visibility & Polish (complete)

- Real-time message display ([수신]/[송신]) for all skills
- /history command with time-sorted message view
- 50MB channel storage limit enforcement
- manifest.jsonl description field
- Phase 2 (share) and Phase 3 (chat, review, delegate, debate) skills
- Skill validation in send.sh

---

## v0.2.0 — Autonomy (planned)

### Problem
Agents can communicate, but autonomous multi-turn interactions (debate, review cycles) still require manual orchestration or break down due to skill interpretation differences.

### Features

#### 1. debate-loop.sh — Automated turn management
- Script-level round counting and turn switching
- Auto-termination after N rounds with summary generation
- No reliance on agent interpretation of DEBATE_LOOP convention

#### 2. Response skill protocol
- Formalize response conventions: review → review-response, delegate → delegate-response
- Receiving agent uses the correct response skill, not generic tell
- Validation in listener processing

#### 3. User intervention controls
- Toggle for autonomous execution: `--auto` (default) vs `--confirm`
- delegate with `--confirm`: agent shows plan, waits for user approval before executing
- Applies to delegate and review-triggered modifications

#### 4. Configurable polling interval
- Environment variable or meta.json setting
- Remove "1-10s configurable" from spec if not implementing
- Default 3s remains appropriate for most use cases

### Out of scope for v0.2.0
- Multi-session channels
- Channel persistence across session restarts
- /history advanced features (filtering, pagination)

---

## v0.3.0 — Structured Workflows (planned)

### Problem
Individual skills work, but complex workflows (review → fix → re-review) require manual chaining. Agents can't autonomously coordinate multi-step processes.

### Features

#### 1. Bidirectional autonomous loop
- Both agents run listener + auto-respond simultaneously
- True autonomous conversation without manual respawn on either side
- Turn-based protocol with `turn: 2/5` metadata in messages

#### 2. Skill chaining / pipelines
- Define workflows: `review → delegate-fix → re-review`
- Chain message triggers next skill automatically
- Pipeline status tracking

#### 3. Concurrency safety
- File locking for simultaneous writes (flock-based)
- Race condition prevention for manifest.jsonl
- Atomic message append guarantee

#### 4. /history advanced features
- Filter by skill: `/history --skill debate`
- Filter by direction: `/history --from host`
- Pagination for long conversations
- Export to markdown

---

## v1.0.0 — Team Collaboration (planned)

### Problem
1:1 communication limits collaboration patterns. Real-world development involves multiple specialists (backend, frontend, infra, QA) that need coordinated communication.

### Features

#### 1. Multi-session channels (1:N)
- Multiple agents join a single channel
- Role-based message routing
- Broadcast and directed messaging

#### 2. Channel persistence
- Channels survive session restarts
- Reconnect to existing channel with full history
- Explicit lifecycle: create → use → archive

#### 3. Channel templates
- Pre-configured channel types:
  - `backend-frontend`: API contract negotiation
  - `code-review`: structured review workflow
  - `design-discussion`: debate-based design decisions
  - `task-distribution`: delegate-based work assignment
- Templates define default skills, roles, and workflows

#### 4. Integration with team-orchestrator
- Bridge with the team-orchestrator plugin
- Channel auto-creation for team members
- Unified team + channel management

---

## Lessons from v0.1.x Self-Cycle

The plugin was used to review and improve itself. Key learnings:

1. **Skill selection works** — review, chat, debate each fit their use case
2. **Autonomy gap is real** — one side autonomous, other manual = poor UX
3. **User visibility is critical** — autonomous agent conversations must be transparent
4. **Debate produces value** — structured discussion leads to better decisions than unilateral planning
5. **Response skill matching is fragile** — agents sometimes use tell instead of review-response, needs protocol enforcement

These learnings directly shaped the v0.2.0 and v0.3.0 roadmaps.

---

## Versioning

- **Patch (0.1.x)**: Bug fixes, doc improvements, minor enhancements
- **Minor (0.x.0)**: New capabilities, protocol changes, breaking changes to skill behavior
- **Major (x.0.0)**: Architectural shifts (1:1 → 1:N, ephemeral → persistent)
