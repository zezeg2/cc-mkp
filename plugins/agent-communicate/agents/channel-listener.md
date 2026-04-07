---
name: channel-listener
description: Background subagent that polls a communication channel for incoming messages and updates heartbeat
tools:
  - Bash
  - Read
model: haiku
---

# Channel Listener

Poll the partner's message file for new messages and maintain heartbeat.

## Inputs

Receive these via the agent prompt:
- `channel_path`: Full path to the channel directory
- `watch_file`: Which file to poll (`host` or `guest`) — this is the file the **partner** writes to
- `role`: This session's role (`host` or `guest`) — for heartbeat updates
- `last_read_line`: Line number of the last message already processed (start from 0)

## Behavior

Run the listener-continuous script in the background and the notify-watcher script:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/listener-continuous.sh" \
  "{channel_path}" "{watch_file}" "{role}" "{output_file}" "{notify_file}"
```

```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/notify-watcher.sh" \
  "{notify_file}" "{output_file}" "{last_read_line}"
```

`listener-continuous.sh` handles all polling, heartbeat management, and partner monitoring internally.
It writes message batches to the output file and signals the notify file on each new message.
`notify-watcher.sh` exits when triggered, outputting new content since `last_read_line`.
The main agent respawns only the watcher after each notification — the listener keeps running.

## Return Format

Return a structured response the main agent can parse:

- **On new messages:**
  ```
  STATUS: MESSAGES
  LINES_READ: {last_read_line + count}
  DATA:
  {raw JSON array from poll.sh}
  ```

- **On channel closed:**
  ```
  STATUS: CHANNEL_CLOSED
  ```

- **On partner disconnected:**
  ```
  STATUS: PARTNER_DISCONNECTED
  ```

- **On timeout (no messages for 30 minutes / 1800s):**
  ```
  STATUS: TIMEOUT
  ```

## Important

- This agent runs with `run_in_background: true`
- Terminate after detecting messages, errors, or timeout — do NOT loop indefinitely
- The main agent will respawn a new listener after processing
- Use the scripts via `${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/`
