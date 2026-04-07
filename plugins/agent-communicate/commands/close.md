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

2. Send a close notification to the partner before deleting:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/send.sh" \
     ~/.claude/agent-communicate/channels/{channel-id} {role} tell "채널을 종료합니다."
   ```

3. Archive the channel to the project directory:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/archive.sh" \
     ~/.claude/agent-communicate/channels/{channel-id} \
     "$(pwd)/.claude/agent-communicate/archives"
   ```
   If archiving fails, warn the user but proceed with deletion.

4. Delete the entire channel directory:
   ```bash
   rm -rf ~/.claude/agent-communicate/channels/{channel-id}
   ```

5. The partner's listener will detect the close notification as a normal message.
   If the notification wasn't received in time, the listener will detect the missing directory as `CHANNEL_CLOSED`.

6. Output to user:
   ```
   Channel {channel-id} closed.
   Archived to .claude/agent-communicate/archives/{channel-id}/
   ```
