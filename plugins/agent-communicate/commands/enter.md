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

5. Spawn the `channel-listener` agent in background to poll `host.jsonl` for incoming messages.

6. Send connection notification to host:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/send.sh" \
     ~/.claude/agent-communicate/channels/{channel-id} guest tell "Connected"
   ```

7. Output to user:
   ```
   Joined channel {channel-id}.
   Partner: {host.role} ({host.description})
   ```
