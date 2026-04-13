# Agent Communicate — Roadmap

## Vision

Enable autonomous, structured collaboration between independent Claude Code sessions — evolving from basic messaging to team-level coordination.

```
v0.1.x  "통신이 된다"        ✓ 완료
v0.2.x  "자율적으로 된다"    ✓ 완료
v0.3.x  "체계적으로 된다"    ✓ 완료
v0.4.x  "안정적으로 된다"    ← 현재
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

## v0.4.0 — Reliability & Architecture (planned)

### Problem
v0.3.x's dual-process listener/watcher architecture caused systematic message delivery failures in production. The state management flaw (dual counters tracking the same messages) resulted in poll.sh never returning messages during a full conversation session. This was discovered during a live architect-engineer discussion about the plugin itself.

### Features

#### 1. Single-process message detection (message-watcher.sh)
- Replaces listener-continuous.sh + notify-watcher.sh with single one-shot process
- Catch-up poll on startup: check watcher-state vs actual line count before entering poll loop
- Eliminates notify file intermediary and associated race conditions
- SSOT principle: watcher-state is the single source of truth, only agent writes it

#### 2. Dedicated heartbeat daemon (heartbeat-daemon.sh)
- Separated from message detection (was coupled in listener-continuous.sh)
- Runs indefinitely (MAX_SECONDS=0), Bash timeout as safety net only
- Monitors partner heartbeat, reports PARTNER_DISCONNECTED on expiry

#### 3. Session recovery (/resume command)
- Reconnect to existing channel after session restart
- Reads watcher-state to resume from last position
- At-least-once delivery with script-level id-based dedup
- Token-based authentication on reconnect

#### 4. Channel token authentication
- openssl rand -hex 16 on /open
- Required for /enter and /resume
- Prevents channel ID brute-force (ch-XXXXXX is only 6 hex chars)

#### 5. Cross-platform atomic locking
- mkdir-based lock replaces flock (not available on all macOS)
- Stale lock detection: force-remove if older than 60s
- Cross-platform stat (macOS -f %m / Linux -c %Y)

#### 6. Declarative skill metadata (skills.conf)
- Tab-delimited config: skill, requires_response, timeout, auto_reply
- send.sh validates against skills.conf instead of hardcoded checks
- New skills added by appending one line

#### 7. Archive path fix
- meta.json stores project_root at channel creation (absolute path)
- archive.sh reads from meta.json, no longer depends on CWD
- archive.sh interface: 2 args → 1 arg (breaking change)

#### 8. Robust JSON serialization
- poll.sh uses python3 json.dumps instead of bash echo
- Handles special characters, newlines, quotes safely

#### 9. SKILL.md cleanup
- Remove duplicate channel lifecycle docs (already in command .md files)
- Reduce token cost for skill loading

### Migration (v3 → v4)
- v3 channels NOT compatible (no token in meta.json)
- Close active v3 channels before upgrading
- Scripts removed: listener-continuous.sh, notify-watcher.sh
- Scripts added: message-watcher.sh, heartbeat-daemon.sh
- 22+ tests require migration
- Full migration plan in SPEC.md Section 17

### Out of scope for v0.4.0
- Guest channel close (heartbeat expiry based)
- SKILL.md splitting (auto-response.md, skill-chains.md)
- debate-loop.sh refactor
- Multi-agent channels (deferred to v0.5.0)

---

## v0.5.0 — Multi-Agent Channels (planned)

### Problem
1:1 limits collaboration. Real development involves multiple specialists (backend, frontend, infra, QA) that need coordinated communication with structured turn-taking.

### Design Decision
agent-communicate remains a 1:1 communication primitive (Unix pipe philosophy). N:N coordination is the responsibility of team-orchestrator, which creates multiple 1:1 channels. However, protocol-level support for multi-participant channels may be added here if team-orchestrator integration proves insufficient.

### Features (tentative, pending v0.4.0 experience)

#### 1. 1:N channel support
- `meta.json`: `host/guest` → `participants: [{role, ...}, ...]`
- Message files: `host.jsonl + guest.jsonl` → single `messages.jsonl` with `from` field
- `/enter`: remove 1-guest limit, multiple agents join
- `/open --mode 1:n`: explicit multi-agent channel creation
- Self-message filtering in poll.sh (skip own messages)

#### 2. Turn distribution & speaking order
- **Round-robin**: fixed order rotation
- **Token-passing**: only token holder can speak
- **Leader-mediated**: leader assigns speaking rights
- **Free + queue**: anyone speaks, timestamp ordered

#### 3. Synchronization barrier
- All participants must ack before next turn
- Timeout for unresponsive participants

#### 4. Voting & decision-making
- `vote` skill with majority/unanimous/weighted modes

#### 5. Task distribution
- Leader sends task breakdown, parallel execution, completion barrier

#### 6. Review committee
- Multiple simultaneous reviewers, consensus tracking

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

## Lessons from v0.3.x Live Operation

The plugin was used for an architect-engineer discussion about its own architecture. Key learnings:

1. **Dual-process model is fundamentally flawed** — listener-continuous.sh and notify-watcher.sh maintain independent counters for the same messages, causing systematic desync
2. **Notify file is a race condition source** — `[ ! -s "$NOTIFY_FILE" ]` check silently drops notifications when previous signal hasn't been consumed
3. **poll.sh never worked in practice** — watcher-state advanced independently, making every poll return empty arrays throughout the entire session
4. **Auto chain requires manual intervention** — despite TTL design, each message required manual agent processing due to poll failures
5. **SSOT is non-negotiable** — any state tracked in two places will desync. watcher-state must be the single owner
6. **Dogfooding reveals what specs miss** — the v3 SPEC looked correct on paper, but 30 minutes of real use exposed 4+ critical bugs

These learnings directly shaped the v0.4.0 architecture redesign.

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
