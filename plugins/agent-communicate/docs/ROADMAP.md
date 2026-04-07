# Agent Communicate — Roadmap

## Vision

Enable autonomous, structured collaboration between independent Claude Code sessions — evolving from basic messaging to team-level coordination.

```
v0.1.x  "통신이 된다"        ✓ 완료
v0.2.x  "자율적으로 된다"    ✓ 완료
v0.3.x  "체계적으로 된다"    ✓ 완료
v1.0.0  "팀으로 된다"
```

---

## v0.1.0 — Foundation (complete)

- File-based 1:1 channel communication
- Basic skills: ask, tell
- listener-continuous.sh with 30-minute continuous polling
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

## v0.2.0 — Autonomy (complete)

### Problem
Agents can communicate, but autonomous multi-turn interactions (debate, review cycles) still require manual orchestration or break down due to skill interpretation differences.

### Features Implemented

#### 1. Channel archiving to project .claude/ on close
- Channels automatically archived to `~/.claude/agent-communicate/archive/` when closed
- Preserves conversation history for post-session review and audit
- Clean separation between active channels and archived records

#### 2. /history --list and --channel for past channels
- `--list` flag shows all archived channels with timestamps and participants
- `--channel <id>` retrieves full history from archived channel
- Enables conversation continuity across session boundaries

#### 3. Continuous listener + notification watcher (gap-free messaging)
- listener-continuous.sh runs continuously without gaps between polls
- notification watcher monitors manifest.jsonl changes in real-time
- Guarantees no message loss during autonomous interactions

#### 4. Best practice: long content as shared files
- Agents automatically use `share` skill for content >500 chars
- Large responses stored as files rather than inline messages
- Reduces channel file bloat and improves readability

### Out of scope for v0.2.0
- Multi-session channels
- Channel persistence across session restarts
- /history advanced filtering beyond --list and --channel

---

## v0.2.1 — Reliability & Automation (planned)

### Features

#### 1. python3 availability check in listener scripts
- Detect and handle environments where python is not available
- Graceful fallback to shell-only implementations
- Compatibility with restricted execution environments

#### 2. manifest.jsonl flock-based locking
- Atomic writes to manifest.jsonl using flock
- Race condition prevention for concurrent message appends
- Guaranteed message ordering in multi-agent scenarios

#### 3. debate-loop.sh automated turn management
- Script-level round counting and turn switching
- Auto-termination after N rounds with summary generation
- No reliance on agent interpretation of DEBATE_LOOP convention
- Integration with debate skill for fully autonomous structured debate

#### 4. Configurable polling interval
- Environment variable (`AGENT_COMM_POLL_INTERVAL`) or meta.json setting
- Allows tuning for different use cases (aggressive polling vs. low latency)
- Default 3s remains appropriate for most scenarios

---

## v0.3.0 — Structured Workflows (complete)

### Problem
Individual skills work, but complex workflows (review → fix → re-review) require manual chaining. Agents can't autonomously coordinate multi-step processes.

### Features Implemented

#### 1. Bidirectional autonomous loop
- Both agents run listener + auto-respond simultaneously
- True autonomous conversation without manual respawn on either side
- `auto` and `ttl` fields in messages with TTL decrement per turn
- Hard ceiling: 20 auto messages per channel
- Default TTL: 10 when starting a new auto chain

#### 2. Skill chaining / pipelines
- `review-fix`: review → delegate(fix) → re-review
- `consult`: ask → follow-up → conclusion
- `--chain-id` and `--chain-step` flags in send.sh
- Chain state tracked in `{channel}/chains/` directory

#### 3. Autonomous response guidance in command docs
- open.md and enter.md updated with Autonomous Response Conditions
- TTL-based loop termination protocol documented

#### 4. Updated specs and documentation
- SPEC.md: message format updated with seq/auto/ttl/chain fields
- SKILL.md: new Autonomous Loop Control and Skill Chains sections
- send.sh: flag-based interface with --chain-id, --chain-step

### Out of scope for v0.3.0
- Turn Protocol (발언 프로토콜) — deferred to v0.4.0
- /history advanced filtering — deferred

---

## v0.4.0 — Multi-Agent Channels (planned)

### Problem
1:1 limits collaboration. Real development involves multiple specialists (backend, frontend, infra, QA) that need coordinated communication with structured turn-taking.

### Features

#### 1. 1:N channel support
- `meta.json`: `host/guest` → `participants: [{role, ...}, ...]`
- Message files: `host.jsonl + guest.jsonl` → single `messages.jsonl` with `from` field
- `/enter`: remove 1-guest limit, multiple agents join
- `/open --mode 1:n`: explicit multi-agent channel creation
- Self-message filtering in poll.sh (skip own messages)

#### 2. Turn distribution & speaking order (발언권 분배)
- **Round-robin**: fixed order rotation (standup, status reports)
- **Token-passing**: only token holder can speak (structured debate)
- **Leader-mediated**: leader assigns speaking rights (task distribution)
- **Free + queue**: anyone speaks, processed in timestamp order (brainstorm)
- Turn metadata in messages: `turn: 2/5`, `speaker: "backend"`, `next: "frontend"`

#### 3. Synchronization barrier (전원 컨텍스트 인지)
- After each message, all participants must ack before next turn
- `ack` message type with participant tracking
- Barrier state in channel: `pending_acks: ["frontend", "qa"]`
- Timeout for ack (participant unresponsive → skip or pause)
```
A: [발언] ──────────────────────→
B:         ← [수신] → [ack] ───→
C:         ← [수신] → [ack] ───→
                     전원 ack → 다음 발언자
```

#### 4. Voting & decision-making (투표/의사결정)
- `vote` skill: propose options → each participant votes
- Modes: majority, unanimous, weighted (by role priority)
- Vote status tracking: `votes: {backend: "A", frontend: "B", qa: "A"}`
- Auto-resolve when threshold reached
- Tie-breaking: leader decides or additional round

#### 5. Task distribution (태스크 분배)
- Leader sends task breakdown → each subtask delegated to specific participant
- Parallel execution: all participants work simultaneously
- Completion barrier: leader waits for all subtasks done
- Result aggregation: leader synthesizes results
```
Leader: "로그인 구현"
  → backend: API 구현 (delegate)
  → frontend: UI 구현 (delegate)
  → qa: 테스트 작성 (delegate)
  → Leader: 전원 완료 → 통합 리뷰
```

#### 6. Review committee (리뷰 위원회)
- Code/design submitted to multiple reviewers simultaneously
- Independent reviews → auto-synthesized feedback
- Consensus check: agree/disagree tracking
- Final decision by submitter or vote

---

## v1.0.0 — Production Platform (planned)

### Features

#### 1. Channel persistence
- Channels survive session restarts
- Reconnect to existing channel with full history
- Explicit lifecycle: create → use → archive

#### 2. Channel templates
- Pre-configured channel types:
  - `backend-frontend`: API contract negotiation, turn protocol: token-passing
  - `code-review`: review committee, turn protocol: round-robin
  - `design-discussion`: debate + voting, turn protocol: free + queue
  - `task-distribution`: leader-mediated delegation
- Templates define default skills, roles, turn protocol, and workflows

#### 3. Persona & role behavior
- `--persona "You are a senior architect. Challenge design decisions."`
- Role-based system prompt injection on channel join
- Channel-specific behavior modification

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
