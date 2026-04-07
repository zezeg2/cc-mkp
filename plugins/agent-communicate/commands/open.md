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

7. Start the listener via Bash `run_in_background` with `timeout: 1800000`:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/listener.sh" \
     ~/.claude/agent-communicate/channels/{channel-id} guest host 0
   ```

8. **Remember session context** for use with future commands:
   - `channel_id`: the generated channel ID
   - `channel_path`: `~/.claude/agent-communicate/channels/{channel-id}`
   - `role`: `host`
   - `watch_file`: `guest` (host reads from guest.jsonl)
   - `last_read_line`: `0`

9. Output to user:
   ```
   Channel {channel-id} opened.
   Run `/enter {channel-id}` in the other session.
   Role: {role}
   ```

## Message Reception

When the listener script returns with new messages:

0. (All skills) Display received/sent messages to the user:
   - On receive: `[수신] {partner_role}({skill}): {content first 100 chars}`
   - On send: `[송신] → {partner_role}({skill}): {content first 100 chars}`
   - If attachments: `[파일] {filename}`
   - If in_reply_to: `↩ {in_reply_to}`

1. Process each message based on its `skill` field:
   - `ask`: Formulate a response and send via send.sh with `in_reply_to` set to the message ID
   - `tell`: Absorb the information into context, no response needed
   - `share`: Read the attached file(s) from `{channel_path}/shared/files/{file_id}_{filename}` and absorb into context
   - `chat`: Respond autonomously to continue the conversation. No user approval needed.
   - `chat:end`: Stop autonomous responding, resume normal operation
   - `review`: Review the attached code/design autonomously and send feedback with `in_reply_to`
   - `delegate`: Execute the requested task autonomously and report results with `in_reply_to`
   - `debate`: Extract DEBATE_LOOP:N from content, present your position autonomously, track rounds
   - `debate:end`: Output the debate summary to the user
2. Update `last_read_line` by adding the number of messages received
3. Start a new listener via Bash `run_in_background` with `timeout: 1800000` using the updated `last_read_line`
4. Continue with the user's current task
