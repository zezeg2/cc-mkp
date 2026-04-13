---
name: messaging
description: This skill should be used when an agent needs to send messages through an active communication channel, share files with a connected partner session, or manage channel communication. Triggers on "send message to partner", "ask the other session", "share file with partner", "delegate to partner", "request review from partner", or when the agent decides to communicate through the channel autonomously.
---

# Inter-Session Messaging

Provides the message protocol and utilities for communicating through an active agent-communicate channel.

## Channel Skills

Use channel skills to communicate with the partner session. Each skill has different semantics:

### Basic Skills

- **`ask`** — Send a question and wait for a response. Use the sender subagent pattern (foreground, blocking).
- **`tell`** — Send information without expecting a response. Write directly to message file.

### Extended Skills

- **`chat`** — Enter free conversation mode. Both sides exchange messages freely until `chat:end`.
- **`chat:end`** — End free conversation. Either side can trigger.
- **`share`** — Upload a file to the channel's shared storage and notify partner.
- **`review`** — Send code or design for review, wait for feedback.
- **`delegate`** — Assign a task to partner, wait for completion report.
- **`debate`** — Structured discussion with automatic turn-taking and round limit.
- **`debate:end`** — Conclude debate with summary. Auto-terminates the debate loop.

> All channel skills are now active: `ask`, `tell`, `share`, `chat`, `chat:end`, `review`, `delegate`, and `debate`.

## Sending Messages

### Fire-and-forget (tell, share, chat, chat:end, debate:end)

Write directly using the send script:
```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/send.sh" \
  <channel_path> <sender> <skill> <content> \
  [--reply-to <msg_id>] [--auto] [--ttl <n>] [--attach <file>] \
  [--chain-id <id>] [--chain-step <n>]
```

### Request-response (ask, review, delegate)

Spawn a **foreground** subagent that:
1. Sends the message via `send.sh`
2. Polls the partner's response file via `poll.sh`
3. Returns when a response with matching `in_reply_to` is found
4. Returns timeout error if no response within the limit

Timeout defaults: `ask` 180s, `review` 180s, `delegate` 300s.

## Sharing Files

To share a file through the channel:

1. Copy the file to `{channel_path}/shared/files/{file-id}_{filename}`
2. Append metadata to `{channel_path}/shared/manifest.jsonl`
3. Send a message with the attachment reference

File limits: single file max 10MB, channel total max 50MB.

Attachments can be included with **any** skill, not just `share`.

### Best Practice: Long Content as Files

For long responses (code reviews, delegate results, debate summaries), write content to a `.md` file and send via `share` instead of embedding in the message content. This keeps JSONL lines small and poll.sh parsing fast.

```bash
# Instead of: send.sh ... host tell "3000 lines of review..."
# Do this:
echo "review content..." > /tmp/review-result.md
send.sh <channel_path> host share "Review result" "" /tmp/review-result.md
```

## Autonomous Loop Control

Messages support autonomous response chaining via `auto` and `ttl` fields.

### Fields
- `auto: true/false` — whether this message was sent autonomously
- `ttl: N` — remaining autonomous responses allowed (decremented each turn)
- `seq: N` — per-sender sequence number (auto-calculated)

### Rules
- Auto response: `--auto --ttl $((received_ttl - 1))`
- TTL=0: auto-response rejected, chain ends
- Hard ceiling: max 20 auto messages per channel (across both participants)
- Default TTL: 10 when starting a new auto chain

### send.sh Flag Syntax
```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/send.sh" \
  <channel_path> <sender> <skill> <content> \
  [--reply-to <msg_id>] [--auto] [--ttl <n>] [--attach <file>] \
  [--chain-id <id>] [--chain-step <n>]
```

## Skill Chains

Multi-step workflows that trigger automatically:

### review-fix
`review → delegate(fix) → re-review`

1. Send review request
2. If issues found → user confirms → delegate fix
3. Fix complete → auto re-review
4. Chain ends when no issues or user declines

### consult
`ask → process → follow-up ask → conclusion`

1. Send question
2. Process answer
3. If follow-up needed → auto ask
4. Send conclusion

## Receiving Shared Files

When a message with `"skill":"share"` is received:

1. Extract `attachments` from the message
2. For each attachment, read the file from `{channel_path}/shared/files/{file_id}_{filename}`
3. Use the Read tool to load the file content into context
4. For images (png, jpg, gif), use the Read tool which supports image viewing
5. Acknowledge receipt to the partner if appropriate

## Chat Mode (Autonomous Conversation)

To enter chat mode, send a `chat` message. Both agents then exchange messages autonomously without per-message user approval.

### Initiating
```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/send.sh" \
  <channel_path> <sender> chat "Let's discuss the authentication approach"
```

### During Chat
- Both sides respond to incoming `chat` messages autonomously
- No user approval needed per message — the agent formulates and sends responses on its own
- Continue until one side sends `chat:end`

### Ending
```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/send.sh" \
  <channel_path> <sender> chat:end "Concluded discussion"
```

Either side can end the chat. On receiving `chat:end`, stop autonomous responding and resume normal operation.

## Review (Code/Design Review)

Send code or design for the partner to review. The partner reviews autonomously and returns feedback.

### Requesting Review
Send a `review` message with the code/design as content. Optionally attach files.
Wait for response using foreground polling (timeout: 180s).

### Receiving Review Request
When a `review` message is received:
1. Read the content and any attached files
2. Analyze the code/design autonomously
3. Provide detailed feedback (strengths, issues, suggestions)
4. Send response via send.sh with `in_reply_to` set

### No user approval needed — the reviewing agent acts autonomously.

## Delegate (Task Assignment)

Assign a task to the partner agent for autonomous execution.

### Delegating
Send a `delegate` message describing the task. Wait for completion using foreground polling (timeout: 300s).

### Receiving Delegation
When a `delegate` message is received:
1. Read the task description
2. Execute the task autonomously (write code, run commands, etc.)
3. Report results via send.sh with `in_reply_to` set
4. Include what was done, files changed, and any issues encountered

### Key: The receiving agent executes without asking the user for permission. This is the intended behavior — delegation means trust.

## Debate (Structured Discussion)

Two agents discuss a topic with automatic turn-taking and round limit.

### Initiating
Send a `debate` message. Include the loop count in the first line of content:
```
DEBATE_LOOP:3
Should we use JWT or session-based authentication?
```

### Debate Flow
1. Initiator sends `debate` with topic and loop count
2. Responder presents their position (round 1)
3. Initiator responds with counterarguments (round 2)
4. Responder responds (round 3)
5. After n rounds reached, both sides generate a summary
6. Auto-terminates — no `chat:end` needed

### Receiving Debate
When a `debate` message is received:
1. Extract `DEBATE_LOOP:N` from the first line of content
2. Read the topic from remaining content
3. Present your position autonomously
4. Track round count — after reaching the limit, send a final summary with `debate:end` as the skill

### Round Tracking
- Each message in the debate increments the round counter
- When rounds reach the limit, the responding agent sends `debate:end` with a summary
- On receiving `debate:end`, the other side also generates and outputs a summary

## Receiving Messages

Message reception uses a two-process pattern: `message-watcher.sh` exits immediately when new messages are detected (triggering Claude Code's background task completion notification), and `heartbeat-daemon.sh` runs continuously to manage heartbeats and partner health monitoring.

Start both via `Bash run_in_background`:
1. `heartbeat-daemon.sh` — long-running, updates own heartbeat every 30s, monitors partner heartbeat every 60s
2. `message-watcher.sh` — one-shot detector: reads watcher-state (SSOT), exits with "NEW_MESSAGE" when messages arrive or "CHANNEL_CLOSED" when channel disappears; respawn after each message

## Message Watcher Pattern

The single-process message watcher is the SSOT-based approach:

1. `message-watcher.sh` starts, reads `watcher-state` for last processed position
2. Catch-up check: if JSONL line count > last position → exits immediately with "NEW_MESSAGE"
3. Poll loop: checks every 3s for new lines in partner's JSONL
4. On detection → exits with "NEW_MESSAGE" → triggers auto-notification
5. Main agent receives notification:
   - Reads `watcher-state` for current `last_read_line`
   - Calls `poll.sh` directly to get new messages from JSONL
   - Processes messages
   - Updates `watcher-state` with new line count (SSOT write)
   - Respawns `message-watcher.sh`

Key: `message-watcher.sh` NEVER writes watcher-state — only reads it. The main agent is the sole writer. No notify files. No internal counters.

## Scripts Reference

All scripts are in `${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/`:

- **`send.sh`** — Write a message to the channel. Flags: `--reply-to`, `--auto`, `--ttl`, `--attach`, `--chain-id`, `--chain-step`
- **`poll.sh`** — Check for new messages since last read line
- **`heartbeat.sh`** — Update session heartbeat timestamp
- **`cleanup.sh`** — Remove channels with expired heartbeats
- **`message-watcher.sh`** — One-shot message detector: reads watcher-state (SSOT), polls partner JSONL, exits with "NEW_MESSAGE" or "CHANNEL_CLOSED". Respawn after each message cycle.
- **`heartbeat-daemon.sh`** — Long-running heartbeat manager: updates own heartbeat every 30s, monitors partner every 60s, exits with "PARTNER_DISCONNECTED" or "CHANNEL_CLOSED".
