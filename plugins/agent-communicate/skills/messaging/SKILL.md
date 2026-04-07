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

> **Phase 1 Note:** `chat`, `chat:end`, `share`, `review`, and `delegate` skills are defined in the spec but not yet active. Phase 1 supports `ask` and `tell` only.

## Sending Messages

### Fire-and-forget (tell, share, chat, chat:end)

Write directly using the send script:
```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/send.sh" \
  <channel_path> <sender> <skill> <content> [in_reply_to] [attachment_paths...]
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

## Receiving Messages

Message reception is handled by `listener.sh` running via `Bash run_in_background` (timeout: 1800000ms). The script polls for up to 30 minutes and only returns when messages are detected, the channel is closed, or the timeout expires. When a message is received:

1. The listener returns the message content to the main agent
2. The main agent processes the message (respond, execute, etc.)
3. A new listener is spawned for the next message

## Listener Respawn Pattern

After `listener.sh` returns:

1. Parse the return status:
   - `STATUS: MESSAGES` → process messages, respawn listener
   - `STATUS: CHANNEL_CLOSED` → notify user, stop
   - `STATUS: PARTNER_DISCONNECTED` → notify user, offer to close
   - `STATUS: TIMEOUT` → respawn listener (keep waiting)

2. On MESSAGES status:
   - Extract `LINES_READ` value for the next listener's `last_read_line`
   - Parse `DATA` as JSON array of messages
   - For each message, handle by skill:
     - `ask`: Read the question, formulate a response, send via send.sh with `in_reply_to` set
     - `tell`: Absorb information into context, no response needed
   - Start new `listener.sh` via Bash `run_in_background` with updated `last_read_line`

3. On TIMEOUT:
   - Start new `listener.sh` via Bash `run_in_background` with the same `last_read_line`
   - The channel is still active, just no new messages

## Scripts Reference

All scripts are in `${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/`:

- **`send.sh`** — Write a message to the channel
- **`poll.sh`** — Check for new messages since last read line
- **`heartbeat.sh`** — Update session heartbeat timestamp
- **`cleanup.sh`** — Remove channels with expired heartbeats
- **`listener.sh`** — Long-running polling loop (up to 30 min) with heartbeat management; run via `Bash run_in_background` with `timeout: 1800000`
