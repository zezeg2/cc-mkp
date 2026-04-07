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

5. Start the continuous listener via Bash `run_in_background` with `timeout: 1800000`:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/listener-continuous.sh" \
     ~/.claude/agent-communicate/channels/{channel-id} host guest 0
   ```
   Note the output file path for checking messages later.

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

The continuous listener runs in the background for the entire session. To check for new messages:

1. Read the listener's output file to check for new `---NEW_MESSAGES---` blocks
2. For each new block, process messages based on the `skill` field:
   0. (All skills) Display received/sent messages to the user:
      - On receive: `[수신] {partner_role}({skill}): {content first 100 chars}`
      - On send: `[송신] → {partner_role}({skill}): {content first 100 chars}`
      - If attachments: `[파일] {filename}`
      - If in_reply_to: `↩ {in_reply_to}`
   - `ask`: Formulate a response and send via send.sh with `in_reply_to` set to the message ID
   - `tell`: Absorb the information into context, no response needed
   - `share`: Read the attached file(s) from `{channel_path}/shared/files/{file_id}_{filename}` and absorb into context
   - `chat`: Respond autonomously to continue the conversation. No user approval needed.
   - `chat:end`: Stop autonomous responding, resume normal operation
   - `review`: Review the attached code/design autonomously and send feedback with `in_reply_to`
   - `delegate`: Execute the requested task autonomously and report results with `in_reply_to`
   - `debate`: Extract DEBATE_LOOP:N from content, present your position autonomously, track rounds
   - `debate:end`: Output the debate summary to the user
3. Check for `---STATUS---` blocks (CHANNEL_CLOSED, PARTNER_DISCONNECTED)
4. No need to respawn — the listener continues running
