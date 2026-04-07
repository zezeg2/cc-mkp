---
name: open
description: Open a new communication channel for inter-session messaging
arguments:
  - name: role
    description: "Role description for this session (e.g., backend, frontend, infra)"
    required: true
  - name: description
    description: "Optional session description"
    required: false
---

# Open Channel

Open a new communication channel for another Claude Code session to connect to.

## Steps

1. Run cleanup script to remove orphan channels with expired heartbeats:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/cleanup.sh" ~/.claude/agent-communicate/channels
   ```

2. Generate a channel ID (`ch-` + 6 random hex chars). Verify no collision exists under `~/.claude/agent-communicate/channels/`.

3. Create channel directory structure:
   ```
   ~/.claude/agent-communicate/channels/{channel-id}/
   ├── meta.json
   ├── host.jsonl
   ├── guest.jsonl
   ├── heartbeat/
   │   ├── host
   │   └── guest
   └── shared/
       ├── files/
       └── manifest.jsonl
   ```

4. Write `meta.json`:
   ```json
   {
     "id": "{channel-id}",
     "created_at": "{ISO 8601 timestamp}",
     "host": {
       "role": "{role argument}",
       "description": "{description argument or null}"
     },
     "guest": null,
     "status": "open"
   }
   ```

5. Initialize empty files: `host.jsonl`, `guest.jsonl`, `manifest.jsonl`.

6. Write initial heartbeat for host:
   ```bash
   date +%s > ~/.claude/agent-communicate/channels/{channel-id}/heartbeat/host
   ```

7. Spawn the `channel-listener` agent in background to poll `guest.jsonl` for incoming messages.

8. Output to user:
   ```
   Channel {channel-id} opened.
   Run `/enter {channel-id}` in the other session.
   Role: {role}
   ```
