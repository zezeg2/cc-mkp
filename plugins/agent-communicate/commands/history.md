---
name: history
description: Show message history for the active channel
arguments:
  - name: lines
    description: "Number of recent messages to show (default: 20)"
    required: false
  - name: list
    description: "List all archived channels from the current project"
    required: false
  - name: channel
    description: "View history from an archived channel (e.g., ch-a1b2c3)"
    required: false
---

# Message History

Display recent messages exchanged through the active communication channel.

## Steps

1. **If `--list` is provided:**
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/history.sh" \
     --list "$(pwd)/.claude/agent-communicate/archives"
   ```
   Display the list of archived channels and stop.

2. **If `--channel {id}` is provided:**
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/history.sh" \
     --archive "$(pwd)/.claude/agent-communicate/archives/{id}" {lines or 20}
   ```
   Display the archived messages and stop.

3. **Otherwise (active channel):**
   Use the remembered `channel_path` from `/open` or `/enter`.
   - If not remembered: scan `~/.claude/agent-communicate/channels/` for an active channel.
   - If not found: output "No active channel" and stop.

4. Run the history script:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/history.sh" \
     {channel_path} {lines or 20}
   ```

5. Display the output to the user.
