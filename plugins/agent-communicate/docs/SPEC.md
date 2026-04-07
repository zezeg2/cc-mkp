# Agent Communicate Plugin — Spec v3

## 1. Overview

File-based 1:1 communication plugin between independent Claude Code sessions. Messages are detected via subagent polling. Channels function as pure transmission pipes — all data is deleted upon channel closure.

---

## 2. Channel Directory Structure

```
~/.claude/agent-communicate/
└── channels/
    └── {channel-id}/
        ├── meta.json              # Channel metadata
        ├── host.jsonl             # host → guest messages
        ├── guest.jsonl            # guest → host messages
        ├── heartbeat/
        │   ├── host               # timestamp
        │   └── guest              # timestamp
        ├── shared/
        │   ├── files/             # Shared file originals
        │   └── manifest.jsonl     # Shared file list (append-only)
        └── chains/                # Skill chain state files
```

### Archive Directory Structure (per-project)

```
{project}/.claude/agent-communicate/
└── archives/
    └── {channel-id}/
        ├── meta.json         # Enriched: closed_at, status=archived, message_count, shared_files
        └── messages.jsonl    # Merged host+guest, time-sorted, with role field
```

### Channel ID
- Format: `ch-{random 6-digit hex}` (e.g., `ch-a1b2c3`)
- Check for existing channel directory collision on creation

### meta.json
```json
{
  "id": "ch-a1b2c3",
  "created_at": "2026-04-07T10:30:00Z",
  "host": {
    "role": "backend",
    "description": "Backend API development session"
  },
  "guest": null,
  "status": "open | connected"
}
```
- No `mode` field — mode transitions are managed through `chat`/`chat:end` message flow

---

## 3. Message Format

### JSONL: one line = one message
```json
{
  "id": "msg-001",
  "seq": 5,
  "timestamp": "2026-04-07T10:31:00Z",
  "skill": "ask | tell | chat | ...",
  "content": "...",
  "in_reply_to": null,
  "auto": false,
  "ttl": null,
  "chain": null,
  "attachments": [...]
}
```

- `in_reply_to`: Reference to original message ID when responding
- `auto`: Whether this message was sent autonomously
- `ttl`: Remaining autonomous responses allowed (decremented each turn)
- `seq`: Per-sender sequence number (auto-calculated)
- `chain`: Skill chain state `{id, step}` or null
- `attachments`: **Available in all skills** (skill-independent)

---

## 4. Channel Skill System

### Basic Skills

| Skill | Awaits Response | Description |
|-------|----------------|-------------|
| `ask` | Yes | Question → wait for response |
| `tell` | No | Information delivery, no response needed |

### Extended Skills

| Skill | Awaits Response | Description |
|-------|----------------|-------------|
| `chat` | - | Enter free conversation mode |
| `chat:end` | No | End free conversation (either side can trigger) |
| `share` | No | Upload file to storage and notify |
| `review` | Yes | Request code/design review → wait for feedback |
| `delegate` | Yes | Delegate task → wait for completion report |
| `debate` | Yes (auto) | Structured discussion with round limit |
| `debate:end` | No | Debate conclusion with summary |

### Response Timeout

| Skill | Default Timeout |
|-------|----------------|
| `ask` | 180s |
| `review` | 180s |
| `delegate` | 300s |
| `debate` | Auto (3 rounds default) |

---

## 5. Channel File Storage

### manifest.jsonl (append-only, conflict-free)
```jsonl
{"id":"f-001","filename":"user-type.ts","from":"host","timestamp":"2026-04-07T10:35:00Z","description":"User type definition","mime":"text/typescript","size":342}
{"id":"f-002","filename":"login-screen.png","from":"guest","timestamp":"2026-04-07T10:40:00Z","description":"Login screenshot","mime":"image/png","size":48210}
```

### File Storage Rules
- Original → copied to `shared/files/{file-id}_{filename}`
- Copy is independent of original changes
- Single file max: **10MB**, channel total max: **50MB**
- `shared/` fully deleted on channel closure

### Attachment Processing Flow (common to all skills)
```
1. Copy original file to shared/files/
2. Append one line to manifest.jsonl
3. Reference file_id in message attachments
4. Receiver: read from shared/files/ using file_id
```

---

## 6. Listener-Based Communication

### Architecture

Polling is handled by a dedicated bash script (`listener.sh`) running via
`Bash run_in_background` with an extended timeout (1800s). This avoids the
subagent respawn cycle that occurs when bash commands hit the default 120s
timeout inside a subagent.

### Passive Reception (listener.sh)

```
Bash run_in_background (timeout: 1800000ms)
  └─ listener.sh (self-contained polling loop)
       ├─ Poll partner's message file (3s interval)
       ├─ Update heartbeat (30s interval)
       ├─ On new message detected:
       │    ├─ Output structured status to stdout
       │    └─ exit 0
       ├─ If channel directory missing:
       │    ├─ Output "STATUS: CHANNEL_CLOSED"
       │    └─ exit 0
       └─ On 30-minute timeout (no messages):
            ├─ Output "STATUS: TIMEOUT"
            └─ exit 0

Main agent:
  ← Notification received (background task completed)
  ├─ Parse STATUS from output
  ├─ MESSAGES → process messages, respawn listener.sh
  ├─ CHANNEL_CLOSED → notify user, stop
  ├─ TIMEOUT → silently respawn listener.sh
  └─ PARTNER_DISCONNECTED → notify user, offer to close
```

- Listener uses **detect messages → terminate → respawn** pattern
- Multi-message: listener returns all unread messages up to that point
- Key difference from subagent approach: bash script handles the entire
  polling loop internally, avoiding the 120s bash timeout issue

### listener.sh Output Format

```
STATUS: MESSAGES
LINES_READ: 3
DATA:
[{...}, {...}]
```

```
STATUS: CHANNEL_CLOSED
```

```
STATUS: TIMEOUT
```

```
STATUS: PARTNER_DISCONNECTED
```

### Active Waiting (ask, review, delegate)

```
Main agent (foreground):
  ├─ Send message via send.sh
  ├─ Start listener.sh in foreground (blocking)
  │    └─ listener.sh polls and returns when any message arrives
  ├─ Check if response has matching in_reply_to
  │    ├─ Yes → use the response, done
  │    └─ No → process other messages, restart listener.sh
  └─ On timeout → "no response (timeout)"
```

### Send-Only (tell, share, chat, chat:end)

```
No listener needed
  ├─ Call send.sh directly
  └─ Complete immediately
```

---

## 7. Command Spec

### `/open`
```yaml
Args:
  --role: Role description (required, e.g., "backend")
  --description: Session description (optional)
Actions:
  1. Clean up orphan channels (delete channels with expired heartbeats)
  2. Generate channel ID, create directory structure
  3. Write meta.json (status: "open")
  4. Initialize manifest.jsonl (empty file)
  5. Start listener.sh via Bash run_in_background (timeout: 1800000ms)
Output:
  "Channel ch-a1b2c3 opened. Run /enter ch-a1b2c3 in the other session"
```

### `/enter {channel-id}`
```yaml
Args:
  channel-id: Required
  --role: Role description (required)
  --description: Session description (optional)
Actions:
  1. Verify channel exists & status is "open"
  2. Write guest info to meta.json, set status: "connected"
  3. Start listener.sh via Bash run_in_background (timeout: 1800000ms)
  4. Notify host of connection (tell)
Output:
  "Joined channel ch-a1b2c3. Partner: backend"
```

### `/close`
```yaml
Actions:
  1. Send close notification
  2. Archive channel to project .claude/agent-communicate/archives/
  3. Delete entire channel directory
Output:
  "Channel ch-a1b2c3 closed"
```

### `/history`
```yaml
/history:
  Args:
    lines: Number of messages (default 20)
    --list: List archived channels from current project
    --channel {id}: Show messages from archived channel
```

### `/status`
```yaml
Actions:
  1. Scan ~/.claude/agent-communicate/channels/
  2. Read each channel's meta.json
Output:
  "Active channels:
   ch-a1b2c3 [connected] host:backend ↔ guest:frontend
   ch-d4e5f6 [open] host:infra (waiting)"
```

---

## 8. Polling & Heartbeat

| Item | Value |
|------|-------|
| Message polling interval | 3s (default), 1-10s configurable |
| Listener duration | 30 minutes (1800s), then silent respawn |
| Bash timeout setting | 1800000ms (matches listener duration) |
| Heartbeat update interval | 30s |
| Heartbeat expiry threshold | 300s (5min) without update |
| On heartbeat expiry | Auto-delete channel |
| Orphan cleanup | Delete expired channels on `/open` |

---

## 8a. Autonomous Loop Protocol

| Item | Value |
|------|-------|
| `auto` field | Marks autonomous messages (`true/false`) |
| `ttl` field | Decremented each auto-response, stops at 0 |
| Hard ceiling | 20 auto messages per channel (both participants combined) |
| Default TTL | 10 when starting a new auto chain |
| TTL=0 behavior | Auto-response rejected with "TTL exhausted" error |

---

## 8b. Skill Chains

Predefined multi-step workflows tracked via `chain` field:

| Chain | Workflow |
|-------|---------|
| `review-fix` | review → delegate(fix, user confirm) → re-review |
| `consult` | ask → follow-up → conclusion |

Chain state stored at `{channel}/chains/{id}.json`.

---

## 9. Script Interfaces

### listener.sh
```bash
# Long-running polling loop with heartbeat management
# Args: channel_path, watch_file(host|guest), role(host|guest), last_read_line
# Runs for up to 30 minutes, exits on: message detected, channel closed, or timeout
# Output: Structured status (STATUS/LINES_READ/DATA lines)
./listener.sh ~/.claude/agent-communicate/channels/ch-a1b2c3 guest host 0
```

### poll.sh
```bash
# Detect new messages (single check, no loop)
# Args: channel_path, watch_file(host|guest), last_read_line
# Returns: JSON array of new messages or empty array
./poll.sh ~/.claude/agent-communicate/channels/ch-a1b2c3 guest 5
```

### send.sh
```bash
# Send message
# Args: <channel_path> <sender> <skill> <content>
# Flags: [--reply-to <id>] [--auto] [--ttl <n>] [--attach <file>...] [--chain-id <id>] [--chain-step <n>]
./send.sh <channel_path> host ask "question" --reply-to msg-001 --auto --ttl 5
./send.sh <channel_path> guest tell "Done" --reply-to msg-001
./send.sh <channel_path> host share "Type definition" --attach ./src/types/user.ts
./send.sh <channel_path> host review "review this" --chain-id chain-abc --chain-step 0
```

### heartbeat.sh
```bash
# Update heartbeat
# Args: channel_path, role(host|guest)
./heartbeat.sh <channel_path> host
```

### cleanup.sh
```bash
# Clean up expired channels
# Args: channels root path
./cleanup.sh ~/.claude/agent-communicate/channels
```

### archive.sh
```bash
# Archive channel data to project directory
# Args: channel_path, archive_root
./archive.sh ~/.claude/agent-communicate/channels/ch-a1b2c3 /project/.claude/agent-communicate/archives
```

---

## 10. Error Handling

| Scenario | Handling |
|----------|----------|
| Enter non-existent channel | "Channel not found" |
| Enter already connected channel | "Channel already connected" |
| Heartbeat expired | Auto-delete channel |
| Polling finds missing directory | "Channel closed" notification, listener.sh terminates |
| Shared file exceeds size limit | "File size limit exceeded (max 10MB)" |
| Channel storage exceeds limit | "Channel storage limit exceeded (max 50MB)" |
| Shared file read failure | Skip file, show warning |
| Response timeout | "No response (180s timeout)" |
| Both sides close simultaneously | First deletion succeeds, other gets "Already closed" |
| Both sides crash | Orphan cleanup on next `/open` |

---

## 11. End-to-End Flow Example

```
Session A (Backend)                    Session B (Frontend)
    │                                      │
    ├─ /open --role backend                │
    ├─ Channel ch-a1b2c3 created           │
    ├─ Start listener.sh (bg, 30min)       │
    │                                      │
    │                    ┌─ /enter ch-a1b2c3 --role frontend
    │                    ├─ Start listener.sh (bg, 30min)
    │  ←── [tell] "connected" ──┤
    ├─ listener.sh detects message         │
    ├─ Respawn listener.sh (bg)            │
    │                                      │
    │                    ├─ [ask] "Send me user API spec"
    │                    ├─ sender subagent (fg, polling)
    ├─ Listener notified │                 │
    ├─ Copy user.ts to shared/             │
    ├─ [tell+attachment] response          │
    ├─ Respawn listener (bg) │             │
    │                    ├─ sender detects response
    │                    ├─ Read file from shared/
    │                    └─ Continue work
    │                                      │
    ├─ [chat] "Let's discuss auth"         │
    │                    ├─ Listener notified
    │  ←── [chat] "JWT vs session?" ────── ├─
    ├─ [chat] "Let's go with JWT"          │
    │  ←── [chat] "Token expiry?" ──────── ├─
    ├─ [chat:end]                          │
    │                    ├─ Listener notified
    │                                      │
    ├─ /close                              │
    ├─ Channel deleted                     │
    │                    ├─ Listener: "channel closed"
```

---

## 12. Plugin Structure

```
agent-communicate/
├── .claude-plugin/
│   └── plugin.json
├── commands/
│   ├── open.md
│   ├── enter.md
│   ├── close.md
│   └── status.md
├── agents/
│   └── channel-listener.md    # Invokes listener.sh, handles return status
├── skills/
│   └── messaging/
│       ├── SKILL.md
│       └── scripts/
│           ├── listener.sh    # Long-running polling loop (30min)
│           ├── poll.sh        # Single-check message detection
│           ├── send.sh
│           ├── heartbeat.sh
│           └── cleanup.sh
└── .gitignore                 # Exclude channels/
```
