---
name: enter
description: Join an existing communication channel
arguments:
  - name: channel-id
    description: "Channel ID to join (e.g., ch-a1b2c3)"
    required: true
  - name: role
    description: "Role description for this session (e.g., frontend, backend)"
    required: true
  - name: description
    description: "Optional session description"
    required: false
---

# Enter Channel

Join an existing communication channel opened by another session.

## Steps

1. Verify channel exists at `~/.claude/agent-communicate/channels/{channel-id}/`.
   - If not found: output "Channel not found" and stop.

2. Read `meta.json` and verify `status` is `"open"`.
   - If `"connected"`: output "Channel already connected" and stop.

3. Update `meta.json`:
   - Set `guest.role` to `{role argument}`
   - Set `guest.description` to `{description argument or null}`
   - Set `status` to `"connected"`

4. Write initial heartbeat for guest:
   ```bash
   date +%s > ~/.claude/agent-communicate/channels/{channel-id}/heartbeat/guest
   ```

5. Start the continuous listener and notification watcher:

   First, set up file paths:
   - `notify_file`: `/tmp/agent-comm-notify-{channel-id}`
   - `output_file`: The output file path from the background task

   Start the continuous listener via Bash `run_in_background` with `timeout: 1800000`:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/listener-continuous.sh" \
     ~/.claude/agent-communicate/channels/{channel-id} host guest 0 /tmp/agent-comm-notify-{channel-id}
   ```
   Note the output file path.

   Then start the notification watcher via Bash `run_in_background`:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/notify-watcher.sh" \
     /tmp/agent-comm-notify-{channel-id} {listener-output-file} 0
   ```

6. Send connection notification to host:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/send.sh" \
     ~/.claude/agent-communicate/channels/{channel-id} guest tell "Connected"
   ```

7. **Remember session context** for use with future commands:
   - `channel_id`: the joined channel ID
   - `channel_path`: `~/.claude/agent-communicate/channels/{channel-id}`
   - `role`: `guest`
   - `watch_file`: `host` (guest reads from host.jsonl)
   - `last_read_line`: `0`

8. Output to user:
   ```
   Joined channel {channel-id}.
   Partner: {host.role} ({host.description})
   ```

## Message Reception

When the notification watcher completes (background task notification):

1. Read the watcher's output to get new message blocks from the listener
2. Process each `---NEW_MESSAGES---` block:
   0. (All skills) Display received/sent messages to the user:
      - On receive: `[수신] {partner_role}({skill}): {content first 100 chars}`
      - On send: `[송신] → {partner_role}({skill}): {content first 100 chars}`
      - If attachments: `[파일] {filename}`
      - If in_reply_to: `↩ {in_reply_to}`
   - `ask`: Formulate a response and send via send.sh with `in_reply_to` set to the message ID
   - `tell`: Absorb the information into context, no response needed
   - `share`: Read the attached file(s) from `{channel_path}/shared/files/{file_id}_{filename}` and absorb into context
   - `chat`: Respond autonomously to continue the conversation
   - `chat:end`: Stop autonomous responding, resume normal operation
   - `review`: Review the attached code/design autonomously and send feedback with `in_reply_to`
   - `delegate`: Execute the requested task autonomously and report results with `in_reply_to`
   - `debate`: Extract DEBATE_LOOP:N, present your position autonomously, track rounds
   - `debate:end`: Output the debate summary to the user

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

3. Check for `---STATUS---` blocks (CHANNEL_CLOSED, PARTNER_DISCONNECTED, TIMEOUT)
4. Extract `PROCESSED_THROUGH: N` from watcher output
5. Respawn the notification watcher only (the continuous listener keeps running):
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/notify-watcher.sh" \
     /tmp/agent-comm-notify-{channel-id} {listener-output-file} {PROCESSED_THROUGH value}
   ```
