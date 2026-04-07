---
name: close
description: Close the current communication channel and clean up all data
---

# Close Channel

Close the active communication channel and delete all associated data.

## Steps

1. Identify the active channel for this session by scanning `~/.claude/agent-communicate/channels/` for a channel where this session is host or guest.

2. If no active channel found: output "No active channel" and stop.

3. Delete the entire channel directory:
   ```bash
   rm -rf ~/.claude/agent-communicate/channels/{channel-id}
   ```

4. The partner's listener subagent will auto-terminate when it detects the missing directory.

5. Output to user:
   ```
   Channel {channel-id} closed.
   ```
