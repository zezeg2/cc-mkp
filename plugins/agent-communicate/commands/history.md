---
name: history
description: Show message history for the active channel
arguments:
  - name: lines
    description: "Number of recent messages to show (default: 20)"
    required: false
---

# Message History

Display recent messages exchanged through the active communication channel.

## Steps

1. Use the remembered `channel_path` from `/open` or `/enter`.
   - If not remembered: scan `~/.claude/agent-communicate/channels/` for an active channel.
   - If not found: output "No active channel" and stop.

2. Run the history script:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/history.sh" \
     {channel_path} {lines or 20}
   ```

3. Display the output to the user.
