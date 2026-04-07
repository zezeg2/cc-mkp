---
name: close
description: Close the current communication channel and clean up all data
---

# Close Channel

Close the active communication channel and delete all associated data.

## Steps

1. Use the remembered `channel_path` and `channel_id` from `/open` or `/enter`.
   - If not remembered: scan `~/.claude/agent-communicate/channels/` for a channel where this session is host or guest.
   - If still not found: output "No active channel" and stop.

2. Delete the entire channel directory:
   ```bash
   rm -rf ~/.claude/agent-communicate/channels/{channel-id}
   ```

3. The partner's listener subagent will auto-terminate when it detects the missing directory.

4. Output to user:
   ```
   Channel {channel-id} closed.
   ```
