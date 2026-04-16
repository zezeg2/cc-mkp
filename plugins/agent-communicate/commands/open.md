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
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/cleanup.sh" /tmp/agent-communicate/channels
   ```

2. Generate a channel ID (`ch-` + 6 random hex chars). Verify no collision exists under `/tmp/agent-communicate/channels/`.

3. Create channel directory structure:
   ```
   /tmp/agent-communicate/channels/{channel-id}/
   ├── meta.json
   ├── host.jsonl
   ├── guest.jsonl
   ├── heartbeat/
   │   ├── host
   │   └── guest
   ├── shared/
   │   ├── files/
   │   └── manifest.jsonl
   └── chains/
   ```
   ```bash
   mkdir -p "$CHANNEL_DIR/heartbeat" "$CHANNEL_DIR/shared/files" "$CHANNEL_DIR/chains"
   ```

4. Write `meta.json`:
   ```json
   {
     "id": "{channel-id}",
     "created_at": "{ISO 8601 timestamp}",
     "project_root": "$(pwd)",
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
   date +%s > /tmp/agent-communicate/channels/{channel-id}/heartbeat/host
   ```

7. Start the message watcher and heartbeat daemon:

   Initialize watcher-state:
   ```bash
   echo "0" > /tmp/agent-communicate/channels/{channel-id}/watcher-state-host
   ```

   Start the heartbeat daemon via Bash `run_in_background`:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/heartbeat-daemon.sh" \
     /tmp/agent-communicate/channels/{channel-id} host
   ```

   Start the message watcher via Bash `run_in_background`:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/message-watcher.sh" \
     /tmp/agent-communicate/channels/{channel-id} guest host
   ```

8. Start the channel dashboard (optional but recommended):
   ```bash
   python3 "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/dashboard.py" \
     /tmp/agent-communicate/channels/{channel-id}
   ```
   Run this via Bash `run_in_background`. The dashboard auto-opens in the browser and auto-closes when the channel is closed.

9. **Remember session context** for use with future commands:
   - `channel_id`: the generated channel ID
   - `channel_path`: `/tmp/agent-communicate/channels/{channel-id}`
   - `role`: `host`
   - `watch_file`: `guest` (host reads from guest.jsonl)

10. Output to user:
   ```
   Channel {channel-id} opened.
   Run `/enter {channel-id}` in the other session.
   Role: {role}
   ```

## Message Reception

When the message watcher completes (background task notification):

1. Check watcher output:
   - `NEW_MESSAGE`: new messages available
   - `CHANNEL_CLOSED`: channel was closed, stop

2. On `NEW_MESSAGE`:
   a. Read `last_read_line` from `{channel_path}/watcher-state`
   b. Poll for new messages:
      ```bash
      bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/poll.sh" \
        {channel_path} {watch_file} {last_read_line}
      ```
   c. If poll returns empty `[]`: ignore (false positive from timing), go to step 3
   d. Process each message by skill:
      0. (All skills) Display received/sent messages to the user:
         - On receive: `[수신] {partner_role}({skill}): {content first 100 chars}`
         - On send: `[송신] → {partner_role}({skill}): {content first 100 chars}`
         - If attachments: `[파일] {filename}`
         - If in_reply_to: `↩ {in_reply_to}`
      - `ask`: Formulate a response and send via send.sh with `--reply-to` set to the message ID
      - `tell`: Absorb the information into context, no response needed
      - `share`: Read the attached file(s) from `{channel_path}/shared/files/{file_id}_{filename}`
      - `chat`: Respond autonomously (see Autonomous Response Conditions)
      - `chat:end`: Stop autonomous responding
      - `review`: Review autonomously and send feedback with `--reply-to`
      - `delegate`: Execute task autonomously and report with `--reply-to`
      - `debate`: Extract DEBATE_LOOP:N, present position autonomously
      - `debate:end`: Output summary to user
   e. Count messages received and update watcher-state:
      ```bash
      echo "{last_read_line + message_count}" > {channel_path}/watcher-state-host
      ```

3. Respawn the message watcher:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/message-watcher.sh" \
     {channel_path} {watch_file} host
   ```

### Autonomous Response Conditions

When responding autonomously to a received message (chat, review, delegate, debate):

1. Check the received message's `auto` and `ttl` fields:
   - If `auto: true` AND `ttl: 0`: do NOT auto-respond. Notify user: "Auto-response chain ended (TTL exhausted)"
   - If `auto: true` AND `ttl: N` (N > 0): auto-respond with `--auto --ttl $((N-1))`
   - If `auto: false` or no auto field: respond with `--auto --ttl 10` (start new auto chain)
2. If send.sh rejects with "Auto message ceiling reached": stop auto-responding, notify user
3. Always display the auto-response to the user with `[송신]` prefix before sending

### Skill Chains

Predefined skill chains for multi-step workflows:

**review-fix** (review → delegate-fix → re-review):
1. When a `review` response contains issues/problems/suggestions:
   - Notify user: "Review found issues. Auto-fix and re-review? [Y/n]"
   - On approval: send `delegate` with fix instructions + `--chain-id <id> --chain-step 1`
   - On delegate completion: auto-send `review` for re-review + `--chain-id <id> --chain-step 2`
2. Chain terminates when review has no issues or user declines

**consult** (ask → follow-up → conclusion):
1. After receiving an `ask` response, if follow-up needed:
   - Auto-send follow-up `ask` with `--chain-id <id> --chain-step 1`
   - After second response: send `tell` with conclusion + `--chain-id <id> --chain-step 2`
