---
name: enter
description: Join an existing communication channel
arguments:
  - name: channel-id
    description: "Channel ID to join (e.g., ch-a1b2c3)"
    required: true
  - name: role
    description: "Role description for this session (e.g., frontend, backend)"
    required: true
  - name: description
    description: "Optional session description"
    required: false
---

# Enter Channel

Join an existing communication channel opened by another session.

## Steps

1. Verify channel exists at `~/.claude/agent-communicate/channels/{channel-id}/`.
   - If not found: output "Channel not found" and stop.

2. Read `meta.json` and verify `status` is `"open"`.
   - If `"connected"`: output "Channel already connected" and stop.

3. Update `meta.json`:
   - Set `guest.role` to `{role argument}`
   - Set `guest.description` to `{description argument or null}`
   - Set `status` to `"connected"`

4. Write initial heartbeat for guest:
   ```bash
   date +%s > ~/.claude/agent-communicate/channels/{channel-id}/heartbeat/guest
   ```

5. Start the listener via Bash `run_in_background` with `timeout: 1800000`:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/listener.sh" \
     ~/.claude/agent-communicate/channels/{channel-id} host guest 0
   ```

6. Send connection notification to host:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/send.sh" \
     ~/.claude/agent-communicate/channels/{channel-id} guest tell "Connected"
   ```

7. **Remember session context** for use with future commands:
   - `channel_id`: the joined channel ID
   - `channel_path`: `~/.claude/agent-communicate/channels/{channel-id}`
   - `role`: `guest`
   - `watch_file`: `host` (guest reads from host.jsonl)
   - `last_read_line`: `0`

8. Output to user:
   ```
   Joined channel {channel-id}.
   Partner: {host.role} ({host.description})
   ```

## Message Reception

When the listener script returns with new messages:

1. Process each message based on its `skill` field:
   - `ask`: Formulate a response and send via send.sh with `in_reply_to` set to the message ID
   - `tell`: Absorb the information into context, no response needed
2. Update `last_read_line` by adding the number of messages received
3. Start a new listener via Bash `run_in_background` with `timeout: 1800000` using the updated `last_read_line`
4. Continue with the user's current task
