---
name: status
description: Show active communication channels
---

# Channel Status

Display all active communication channels.

## Steps

1. Scan `~/.claude/agent-communicate/channels/` for channel directories.

2. If none found: output "No active channels" and stop.

3. For each channel, read `meta.json` and display:
   ```
   Active channels:
   {channel-id} [{status}] host:{host.role} ↔ guest:{guest.role}
   ```

4. For channels with status `"open"` (no guest yet):
   ```
   {channel-id} [open] host:{host.role} (waiting for partner)
   ```
