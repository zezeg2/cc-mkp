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

1. **Poll loop**: Run the poll script every 3 seconds:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/poll.sh" \
     "{channel_path}" "{watch_file}" "{last_read_line}"
   ```

2. **Heartbeat**: Update heartbeat every 10 seconds:
   ```bash
   date +%s > "{channel_path}/heartbeat/{role}"
   ```

3. **On new messages detected**: Return all new messages immediately. The main agent will process them and spawn a new listener.

4. **On channel directory missing**: Return `"CHANNEL_CLOSED"` — the channel was closed by the partner.

5. **Timeout**: If no messages after 30 seconds, check partner heartbeat:
   ```bash
   partner_hb=$(cat "{channel_path}/heartbeat/{partner_role}")
   now=$(date +%s)
   diff=$((now - partner_hb))
   ```
   - If diff > 30: Return `"PARTNER_DISCONNECTED"`
   - Otherwise: Continue polling

## Important

- This agent runs with `run_in_background: true`
- Terminate after detecting messages or errors — do NOT loop indefinitely
- The main agent will respawn a new listener after processing
