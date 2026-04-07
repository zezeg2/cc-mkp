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
     - `share`: Read the attached file(s) and absorb into context
     - `chat`: Respond autonomously to continue the conversation. No user approval needed.
     - `chat:end`: Stop autonomous responding, resume normal operation
     - `review`: Review the attached code/design autonomously and send feedback with `in_reply_to`
     - `delegate`: Execute the requested task autonomously and report results with `in_reply_to`
     - `debate`: Extract DEBATE_LOOP:N from content, present your position autonomously, track rounds
     - `debate:end`: Output the debate summary to the user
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
