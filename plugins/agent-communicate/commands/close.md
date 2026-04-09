---
name: close
description: Close the current communication channel (host only). Archives conversation and cleans up.
---

# Close Channel

Close the active communication channel. Only the host (channel creator) can close it.

## Steps

1. Use the remembered `channel_path`, `channel_id`, and `role` from `/open` or `/enter`.
   - If not remembered: scan `~/.claude/agent-communicate/channels/` for a channel where this session is host or guest.
   - If still not found: output "No active channel" and stop.

2. Run the close script:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/close.sh" \
     ~/.claude/agent-communicate/channels/{channel-id} \
     {role} \
     "$(pwd)/.claude/agent-communicate/archives"
   ```

3. If the script returns "Only the host can close": output the error to the user.
   - Suggest: "Ask the host session to close the channel, or use `/agent-communicate:open` in a new channel."

4. Display the output to the user:
   ```
   Channel {channel-id} closed.
   Archived to .claude/agent-communicate/archives/{channel-id}/
   ```
