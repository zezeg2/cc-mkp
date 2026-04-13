# Agent Communicate Plugin — Spec v4 (Draft)

## Changelog from v3

This specification addresses architectural issues discovered during live operation of v3, where the dual-process listener/watcher pattern caused systematic message delivery failures.

### Key Changes
1. **Single-process message detection** (replaces listener-continuous.sh + notify-watcher.sh)
2. **Separate heartbeat daemon** (decoupled from message detection)
3. **SSOT state management** (watcher-state as single source of truth)
4. **Session recovery** via `/resume` command
5. **Channel token authentication**
6. **Cross-platform atomic locking** (mkdir-based, replaces flock)
7. **Declarative skill metadata** (skills.conf)
8. **Archive path fix** (absolute path via meta.json)
9. **Robust JSON serialization** (python3 json.dumps in poll.sh)
10. **SKILL.md cleanup** (remove duplicate lifecycle docs)

---

## 1. Overview

File-based 1:1 communication plugin between independent Claude Code sessions. Messages are detected via single-process polling with catch-up guarantee. Channels function as pure transmission pipes — all data is archived upon channel closure.

---

## 2. Lessons from v3 Operation

### 2.1 State Management Flaw (Critical)

v3 used two independent counters tracking the same messages:

```
listener-continuous.sh: LAST_READ_LINE (internal variable, never written to file)
agent: watcher-state (file on disk)
→ Two independent counters tracking same messages → desync
```

**Symptom**: poll.sh returned empty arrays on every call during a full conversation session. Messages had to be read manually via `sed`.

**Root cause**: listener consumed messages internally (incrementing its own counter) while the agent's watcher-state was updated independently, causing the agent to poll with an already-advanced offset.

### 2.2 Notify File Race Condition

listener-continuous.sh line 82: `if [ ! -s "$NOTIFY_FILE" ]; then` — if a previous "NEW" was still in the notify file when a new message arrived, the listener silently dropped the notification.

### 2.3 First Message Delivery Failure

After channel connection, the guest's `tell "Connected"` message caused watcher-state to advance, but the listener started with `LAST_READ_LINE=0` independently, creating an immediate desync.

### 2.4 Auto Chain Manual Intervention

Despite TTL-based auto-response design, every message required manual agent intervention due to the poll failure cascade from 2.1.

### 2.5 Resolution

All four issues are resolved by the **single-process SSOT model** described in Section 6.

---

## 3. Channel Directory Structure

```
~/.claude/agent-communicate/
└── channels/
    └── {channel-id}/
        ├── meta.json              # Channel metadata (now includes token, project_root)
        ├── host.jsonl             # host → guest messages (append-only)
        ├── guest.jsonl            # guest → host messages (append-only)
        ├── watcher-state          # Single integer: last processed line (SSOT)
        ├── heartbeat/
        │   ├── host               # unix timestamp
        │   └── guest              # unix timestamp
        ├── shared/
        │   ├── files/             # Shared file originals
        │   └── manifest.jsonl     # Shared file list (append-only)
        └── chains/                # Skill chain state files
```

### Archive Directory Structure (absolute path)

```
{project_root}/.claude/agent-communicate/
└── archives/
    └── {channel-id}/
        ├── meta.json         # Enriched: closed_at, status=archived, message_count, shared_files
        └── messages.jsonl    # Merged host+guest, time-sorted, with role field
```

- `project_root` is stored in `meta.json` at channel creation time (absolute path)
- Archive always writes to the stored `project_root`, regardless of current working directory

### Channel ID
- Format: `ch-{random 6-digit hex}` (e.g., `ch-a1b2c3`)
- Check for existing channel directory collision on creation

### meta.json
```json
{
  "id": "ch-a1b2c3",
  "created_at": "2026-04-07T10:30:00Z",
  "token": "a8f3e1b2c4d5e6f7a8b9c0d1e2f3a4b5",
  "project_root": "/Users/me/my-project",
  "host": {
    "role": "backend",
    "description": "Backend API development session"
  },
  "guest": null,
  "status": "open | connected"
}
```

- `token`: Generated via `openssl rand -hex 16` on `/open`. Required for `/enter`.
- `project_root`: Absolute path of CWD at channel creation time. Used for archive destination.
- No `mode` field — mode transitions are managed through `chat`/`chat:end` message flow

---

## 4. Message Format

### JSONL: one line = one message
```json
{
  "id": "msg-1775810396-32bc4e32",
  "seq": 5,
  "timestamp": "2026-04-07T10:31:00Z",
  "skill": "ask | tell | chat | ...",
  "content": "...",
  "in_reply_to": null,
  "auto": false,
  "ttl": null,
  "chain": null,
  "attachments": []
}
```

- `id`: `msg-{unix_timestamp}-{random_hex8}`
- `in_reply_to`: Reference to original message ID when responding
- `auto`: Whether this message was sent autonomously
- `ttl`: Remaining autonomous responses allowed (decremented each turn)
- `seq`: Per-sender sequence number (line count at send time)
- `chain`: Skill chain state `{id, step}` or null
- `attachments`: Available in all skills (skill-independent)

---

## 5. Channel Skill System

### skills.conf (Declarative Metadata)

```conf
# skill	requires_response	timeout	auto_reply
ask	true	180	true
tell	false	0	false
chat	false	0	conditional
chat:end	false	0	false
share	false	0	false
review	true	300	true
delegate	true	600	true
debate	true	300	true
debate:end	false	0	false
```

Note: Tab-delimited format. Avoids pipe (`|`) ambiguity in shell contexts
and colon conflicts with skill names like `chat:end`.

- `requires_response`: Whether sender waits for reply
- `timeout`: Seconds to wait (0 = no wait)
- `auto_reply`: Whether receiving agent should auto-respond
- New skills added by appending one line to skills.conf

### Skill Reference

| Skill | Awaits Response | Timeout | Description |
|-------|----------------|---------|-------------|
| `ask` | Yes | 180s | Question → wait for response |
| `tell` | No | - | Information delivery, no response needed |
| `chat` | - | - | Enter free conversation mode |
| `chat:end` | No | - | End free conversation (either side) |
| `share` | No | - | Upload file to storage and notify |
| `review` | Yes | 300s | Request code/design review → wait for feedback |
| `delegate` | Yes | 600s | Delegate task → wait for completion report |
| `debate` | Yes (auto) | 300s | Structured discussion with round limit |
| `debate:end` | No | - | Debate conclusion with summary |

---

## 6. Single-Process Communication Model

### Architecture (v4 — replaces v3 dual-process model)

v4 uses two independent background processes with clear separation of concerns:

```
message-watcher.sh (one-shot, respawned after each notification)
  ├─ Read watcher-state to get LAST_READ
  ├─ Count lines in partner's .jsonl
  ├─ If LAST_READ < line count → output "NEW_MESSAGE", exit 0 (catch-up)
  └─ Else → poll every 3s until new line detected → output "NEW_MESSAGE", exit 0

heartbeat-daemon.sh (long-running, runs indefinitely — Bash timeout: 1800000ms)
  ├─ Update own heartbeat every 30s
  ├─ Check partner heartbeat every 60s
  ├─ If partner heartbeat expired (>300s):
  │    └─ Output "PARTNER_DISCONNECTED", exit 0
  └─ If channel directory deleted:
       └─ Output "CHANNEL_CLOSED", exit 0
  Note: Runs with MAX_SECONDS=0 (indefinite), same as v3's listener-continuous.sh.
        Bash timeout (1800000ms) is a safety net only. If it fires, agent respawns.
```

### SSOT Principle

```
watcher-state file: SINGLE source of truth for message position
  - message-watcher.sh: READS watcher-state (never writes)
  - agent: WRITES watcher-state after processing messages via poll.sh
  - No other process touches watcher-state
```

### Main Agent Loop

```
1. message-watcher.sh completes → agent receives background task notification
2. Agent reads watcher-state → calls poll.sh with that value
3. poll.sh returns new messages (guaranteed non-empty due to catch-up)
4. Agent processes messages by skill type
5. Agent updates watcher-state to new line count
6. Agent respawns message-watcher.sh
```

### Catch-Up Guarantee

The catch-up check at message-watcher.sh startup eliminates the gap problem:

```
Timeline:
  t0: watcher exits (message detected)
  t1: agent processes message, updates watcher-state
  t2: new message arrives (during processing)
  t3: agent respawns watcher
  t4: watcher reads watcher-state, finds LAST_READ < line count
  t5: watcher immediately outputs NEW_MESSAGE, exits
  → No message lost
```

### message-watcher.sh Pseudocode

```bash
#!/bin/bash
CHANNEL_PATH="$1"
WATCH_FILE="$2"  # "host" or "guest"
MESSAGE_FILE="$CHANNEL_PATH/${WATCH_FILE}.jsonl"
STATE_FILE="$CHANNEL_PATH/watcher-state"
POLL_INTERVAL="${AGENT_COMM_POLL_INTERVAL:-3}"

# Check channel exists
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "CHANNEL_CLOSED"
  exit 0
fi

# Read current position
LAST_READ=$(cat "$STATE_FILE" 2>/dev/null || echo 0)

# Catch-up check: messages arrived while watcher was not running
CURRENT=$(wc -l < "$MESSAGE_FILE" 2>/dev/null || echo 0)
if [ "$CURRENT" -gt "$LAST_READ" ]; then
  echo "NEW_MESSAGE"
  exit 0
fi

# Poll loop
while true; do
  sleep "$POLL_INTERVAL"

  if [ ! -d "$CHANNEL_PATH" ]; then
    echo "CHANNEL_CLOSED"
    exit 0
  fi

  CURRENT=$(wc -l < "$MESSAGE_FILE" 2>/dev/null || echo 0)
  if [ "$CURRENT" -gt "$LAST_READ" ]; then
    echo "NEW_MESSAGE"
    exit 0
  fi
done
```

### Active Waiting (ask, review, delegate)

```
Main agent (foreground):
  ├─ Send message via send.sh
  ├─ Run message-watcher.sh via Bash run_in_background
  ├─ On completion → poll.sh for messages
  ├─ Check if response has matching in_reply_to
  │    ├─ Yes → use the response, done
  │    └─ No → process other messages, respawn message-watcher.sh
  └─ On timeout → "no response ({timeout}s timeout)"
```

---

## 7. Failure Scenarios and Recovery

| Component | Failure | Detection | Recovery |
|-----------|---------|-----------|----------|
| message-watcher.sh crash | Unexpected exit | Agent receives bg task notification with error | Respawn message-watcher.sh |
| heartbeat-daemon.sh crash | Stops updating heartbeat | Partner detects heartbeat expiry (>300s) | Partner sees PARTNER_DISCONNECTED |
| Both crash (session restart) | No processes running | `/resume` checks for existing channel | Restart both processes |
| Partner session dies | Heartbeat expires | heartbeat-daemon.sh detects >300s gap | Output PARTNER_DISCONNECTED |
| Channel directory deleted | External deletion | message-watcher.sh or heartbeat-daemon.sh checks | Output CHANNEL_CLOSED |
| send.sh write conflict | Concurrent append | mkdir-based lock contention | Retry after lock released |

---

## 8. Channel File Storage

### manifest.jsonl (append-only, conflict-free)
```jsonl
{"id":"f-001","filename":"user-type.ts","from":"host","timestamp":"2026-04-07T10:35:00Z","description":"User type definition","mime":"text/typescript","size":342}
```

### File Storage Rules
- Original copied to `shared/files/{file-id}_{filename}`
- Copy is independent of original changes
- Single file max: **10MB**, channel total max: **50MB**
- `shared/` fully deleted on channel closure (archived first)

### Attachment Processing Flow (common to all skills)
```
1. Copy original file to shared/files/
2. Append one line to manifest.jsonl (with lock)
3. Reference file_id in message attachments
4. Receiver: read from shared/files/ using file_id
```

---

## 9. Command Spec

### `/open`
```yaml
Args:
  --role: Role description (required)
  --description: Session description (optional)
Actions:
  1. Check python3 availability (fail with install guide if missing)
  2. Clean up orphan channels (delete channels with expired heartbeats)
  3. Generate channel ID, verify no collision
  4. Generate token: openssl rand -hex 16
  5. Create directory structure
  6. Write meta.json (status: "open", token, project_root=CWD)
  7. Initialize empty files: host.jsonl, guest.jsonl, manifest.jsonl
  8. Initialize watcher-state to 0
  9. Write initial heartbeat
  10. Start heartbeat-daemon.sh via Bash run_in_background (timeout: 1800000ms)
  11. Start message-watcher.sh via Bash run_in_background
Output:
  "Channel ch-a1b2c3 opened.
   Join command: /enter ch-a1b2c3 --token a8f3e1...4b5
   Role: {role}"
```

### `/enter {channel-id}`
```yaml
Args:
  channel-id: Required
  --role: Role description (required)
  --token: Channel token (required)
  --description: Session description (optional)
Actions:
  1. Verify channel exists & status is "open"
  2. Verify token matches meta.json token
  3. Write guest info to meta.json, set status: "connected"
  4. Initialize watcher-state to 0
  5. Write initial heartbeat
  6. Start heartbeat-daemon.sh via Bash run_in_background (timeout: 1800000ms)
  7. Start message-watcher.sh via Bash run_in_background
  8. Send tell "Connected" to host
Output:
  "Joined channel ch-a1b2c3. Partner: {host_role}"
```

### `/resume {channel-id}`
```yaml
Args:
  channel-id: Required
  --role: Role to resume as (host|guest, required)
  --token: Channel token (required)
Actions:
  1. Verify channel exists & status is "connected"
  2. Verify token matches meta.json token
  3. Verify role matches (host or guest in meta.json)
  4. Read watcher-state (resume from last position)
     Note: /resume guarantees at-least-once delivery. If the previous session
     crashed after poll but before updating watcher-state, some messages may be
     re-delivered. Deduplication is handled at script level: poll.sh returns
     message ids, and the resume.md command instructs the agent to track
     seen message ids in a session-local set, skipping any id already processed.
     The command documentation MUST include explicit dedup guidance.
  5. Update heartbeat
  6. Start heartbeat-daemon.sh via Bash run_in_background (timeout: 1800000ms)
  7. Start message-watcher.sh via Bash run_in_background
  8. Send tell "Reconnected" to partner
Output:
  "Resumed channel ch-a1b2c3. Messages since disconnect: {count}"
```

### `/close`
```yaml
Actions:
  1. Send close notification to partner
  2. Archive channel to {project_root}/.claude/agent-communicate/archives/
  3. Kill heartbeat-daemon.sh for this channel
  4. Delete entire channel directory
Output:
  "Channel ch-a1b2c3 closed. Archive: {archive_path}"
Note:
  Host-only in v4. Guest can request close via tell.
```

### `/status`
```yaml
Actions:
  1. Scan /tmp/agent-communicate/channels/
  2. Read each channel's meta.json
Output:
  "Active channels:
   ch-a1b2c3 [connected] host:backend <-> guest:frontend
   ch-d4e5f6 [open] host:infra (waiting)"
```

### `/history`
```yaml
Args:
  lines: Number of messages (default 20)
  --list: List archived channels from project_root
  --channel {id}: Show messages from archived channel
```

---

## 10. Polling & Heartbeat

| Item | Value |
|------|-------|
| Message polling interval | 3s (default), configurable via AGENT_COMM_POLL_INTERVAL |
| message-watcher.sh duration | Until message detected or channel closed (one-shot) |
| heartbeat-daemon.sh duration | Indefinite (MAX_SECONDS=0). Bash timeout 1800000ms is safety net only; if it fires, agent respawns automatically. |
| Heartbeat update interval | 30s |
| Heartbeat expiry threshold | 300s (5min) without update |
| On heartbeat expiry | PARTNER_DISCONNECTED notification |
| Orphan cleanup | Delete expired channels on `/open` |

---

## 11. Autonomous Loop Protocol

| Item | Value |
|------|-------|
| `auto` field | Marks autonomous messages (`true/false`) |
| `ttl` field | Decremented each auto-response, stops at 0 |
| Hard ceiling | 50 auto messages per channel (both participants combined). Changed from v3's 20 to support longer autonomous conversations based on real usage patterns. |
| Default TTL | 10 when starting a new auto chain |
| TTL=0 behavior | send.sh rejects with "ERROR: TTL exhausted (0)" |
| Env override | AGENT_COMM_MAX_AUTO (default: 50) |

---

## 12. Skill Chains

Predefined multi-step workflows tracked via `chain` field:

| Chain | Workflow |
|-------|---------|
| `review-fix` | review -> delegate(fix, user confirm) -> re-review |
| `consult` | ask -> follow-up ask -> conclusion tell |

Chain state stored at `{channel}/chains/{id}.json`.

---

## 13. Atomic Write Protocol

### mkdir-based locking (cross-platform)

```bash
LOCK_DIR="$CHANNEL_PATH/${FILE}.lock"

lock() {
  local max_wait=60
  local waited=0
  while ! mkdir "$LOCK_DIR" 2>/dev/null; do
    sleep 0.1
    waited=$((waited + 1))
    if [ $waited -ge $((max_wait * 10)) ]; then
      # Stale lock detection: if lock dir is older than 60s, force remove
      if [ -d "$LOCK_DIR" ]; then
        local lock_age=$(( $(date +%s) - $(stat -f %m "$LOCK_DIR" 2>/dev/null || stat -c %Y "$LOCK_DIR" 2>/dev/null || echo 0) ))
        if [ $lock_age -gt 60 ]; then
          rmdir "$LOCK_DIR" 2>/dev/null || rm -rf "$LOCK_DIR"
          continue
        fi
      fi
      echo "ERROR: Lock acquisition timeout" >&2
      exit 1
    fi
  done
}

unlock() {
  rmdir "$LOCK_DIR"
}

# Usage in send.sh
lock
echo "$MESSAGE_JSON" >> "$CHANNEL_PATH/${SENDER}.jsonl"
unlock
```

- Replaces flock (not available on all macOS versions)
- mkdir is atomic on all POSIX filesystems
- Stale lock detection: if lock directory is older than 60s, force-remove and retry
- stat uses `-f %m` (macOS) with `-c %Y` (Linux) fallback for cross-platform age check

---

## 14. Script Interfaces

### message-watcher.sh (NEW in v4)
```bash
# One-shot message detector with catch-up guarantee
# Args: channel_path, watch_file(host|guest)
# Outputs: "NEW_MESSAGE" | "CHANNEL_CLOSED"
# Exit codes: 0 (normal), 1 (error)
./message-watcher.sh /tmp/agent-communicate/channels/ch-a1b2c3 guest
```

### heartbeat-daemon.sh (NEW in v4)
```bash
# Long-running heartbeat manager and partner health monitor
# Args: channel_path, role(host|guest)
# Outputs: "PARTNER_DISCONNECTED" | "CHANNEL_CLOSED" | "TIMEOUT"
# Exit codes: 0 (normal), 1 (error)
./heartbeat-daemon.sh /tmp/agent-communicate/channels/ch-a1b2c3 host
```

### poll.sh
```bash
# Read new messages since last_read_line (single check, no loop)
# Args: channel_path, watch_file(host|guest), last_read_line
# Returns: JSON array of new messages (serialized via python3 json.dumps)
# Exit codes: 0 (success, may return []), 1 (error)
./poll.sh /tmp/agent-communicate/channels/ch-a1b2c3 guest 5
```

### send.sh
```bash
# Send message with mkdir-based atomic write
# Args: <channel_path> <sender: host|guest> <skill> <content>
# Flags: [--reply-to <id>] [--auto] [--ttl <n>] [--attach <file>...] [--chain-id <id>] [--chain-step <n>]
# Validates skill against skills.conf
# Exit codes: 0 (success, outputs msg-id), 1 (error)
./send.sh <channel_path> host ask "question" --reply-to msg-001
```

### heartbeat.sh
```bash
# Update heartbeat (single write)
# Args: channel_path, role(host|guest)
./heartbeat.sh <channel_path> host
```

### cleanup.sh
```bash
# Clean up expired channels (both heartbeats expired >300s)
# Args: channels_root_path
./cleanup.sh /tmp/agent-communicate/channels
```

### archive.sh
```bash
# Archive channel to project_root (read from meta.json)
# Args: channel_path
# Reads project_root from meta.json, no longer depends on CWD
./archive.sh /tmp/agent-communicate/channels/ch-a1b2c3
```

### close.sh
```bash
# Close channel: verify host → notify → archive → kill daemons → delete → cleanup
# Args: channel_path, role(host|guest)
# Only host can close
./close.sh /tmp/agent-communicate/channels/ch-a1b2c3 host
```

---

## 15. Error Handling

| Scenario | Handling |
|----------|----------|
| python3 not found | Fail with: "python3 required. Install: brew install python3 (macOS) / apt install python3 (Linux)" |
| Enter non-existent channel | "Channel not found" |
| Enter with wrong token | "Authentication failed: invalid token" |
| Enter already connected channel | "Channel already connected" |
| Resume non-existent channel | "Channel not found" |
| Resume wrong role | "Role mismatch: expected {role}" |
| Heartbeat expired | PARTNER_DISCONNECTED notification to active session |
| Channel directory deleted | CHANNEL_CLOSED notification, processes exit |
| Shared file exceeds size limit | "File size limit exceeded (max 10MB)" |
| Channel storage exceeds limit | "Channel storage limit exceeded (max 50MB)" |
| Response timeout | "No response ({timeout}s timeout)" |
| TTL exhausted | send.sh rejects: "ERROR: TTL exhausted (0)" |
| Auto ceiling reached | send.sh rejects: "ERROR: Auto message ceiling reached ({max})" |
| mkdir lock stale (>60s old) | Force-remove and retry |
| Both sides crash | Orphan cleanup on next `/open` |

---

## 16. Plugin Structure

```
agent-communicate/
├── .claude-plugin/
│   └── plugin.json
├── commands/
│   ├── open.md
│   ├── enter.md
│   ├── resume.md          # NEW in v4
│   ├── close.md
│   ├── status.md
│   └── history.md
├── skills/
│   └── messaging/
│       ├── SKILL.md        # Core protocol only (cleaned up)
│       ├── skills.conf     # NEW: declarative skill metadata
│       └── scripts/
│           ├── message-watcher.sh    # NEW: single-process message detector
│           ├── heartbeat-daemon.sh   # NEW: dedicated heartbeat manager
│           ├── poll.sh               # Updated: python3 JSON serialization
│           ├── send.sh               # Updated: mkdir lock, skills.conf validation
│           ├── heartbeat.sh
│           ├── cleanup.sh
│           ├── close.sh              # Updated: reads project_root from meta.json
│           ├── archive.sh            # Updated: reads project_root from meta.json
│           ├── history.sh
│           └── debate-loop.sh
├── hooks/
│   ├── hooks.json
│   ├── auto-allow-scripts.sh
│   └── auto-allow-channel-files.sh
├── docs/
│   ├── SPEC.md              # This file (v4)
│   └── ROADMAP.md
├── tests/
└── README.md
```

---

## 17. Migration Plan (v3 → v4)

### Scripts to Remove
- `listener-continuous.sh` — replaced by `message-watcher.sh`
- `notify-watcher.sh` — no longer needed (no notify file intermediary)

### Scripts to Add
- `message-watcher.sh` — single-process message detector with catch-up
- `heartbeat-daemon.sh` — dedicated heartbeat manager

### Scripts to Modify
| Script | Change |
|--------|--------|
| `send.sh` | flock → mkdir lock; validate skills against skills.conf |
| `poll.sh` | JSON serialization via python3 json.dumps |
| `archive.sh` | Remove archive_root arg; read project_root from meta.json |
| `close.sh` | Remove archive_root arg; remove /tmp notify file cleanup (dead code) |

### Commands to Modify
| Command | Change |
|---------|--------|
| `open.md` | Add token generation; start heartbeat-daemon instead of listener-continuous |
| `enter.md` | Add --token arg; start heartbeat-daemon + message-watcher |
| `close.md` | Remove archive_root passing; remove notify file cleanup references |

### Commands to Add
- `resume.md` — session recovery command

### Hooks to Modify
| Hook | Change |
|------|--------|
| `auto-allow-scripts.sh` | Replace listener-continuous/notify-watcher matches with message-watcher/heartbeat-daemon |
| `auto-allow-channel-files.sh` | Remove agent-comm-notify- pattern matching (no more notify files) |

### Test Impact
- Tests referencing `listener-continuous.sh` or `notify-watcher.sh` → rewrite for `message-watcher.sh`
- Tests referencing `archive.sh <path> <root>` → update to single-arg interface
- Tests referencing `close.sh <path> <role> <root>` → update to two-arg interface
- New tests needed: catch-up poll, token auth, stale lock cleanup, /resume dedup

### Breaking Changes
- v3 channels are NOT compatible with v4 (no token field in meta.json)
- Active v3 channels should be closed before upgrading
- Archives from v3 remain readable (format unchanged)

---

## 18. Future Considerations (Out of v4 Scope)

- **Guest channel close**: Allow guest to close via heartbeat expiry detection
- **SKILL.md splitting**: Separate auto-response.md, skill-chains.md when SKILL.md grows
- **debate-loop.sh refactor**: Configurable timeout, integrate with message-watcher pattern
- **Multi-session reconnect**: Multiple guests per channel (N:N via team-orchestrator layer)
