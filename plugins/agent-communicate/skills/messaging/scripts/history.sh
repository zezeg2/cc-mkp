#!/bin/bash
# history.sh — Show message history for a channel
#
# Usage: history.sh <channel_path> [lines=20]
# Output: Time-sorted messages from both host.jsonl and guest.jsonl
#
# Example:
#   ./history.sh ~/.claude/agent-communicate/channels/ch-a1b2c3 10

set -euo pipefail

CHANNEL_PATH="$1"
LINES="${2:-20}"

if [ ! -d "$CHANNEL_PATH" ]; then
  echo "ERROR: Channel not found"
  exit 1
fi

HOST_FILE="$CHANNEL_PATH/host.jsonl"
GUEST_FILE="$CHANNEL_PATH/guest.jsonl"

python3 -c "
import json, sys, os

msgs = []
for role, path in [('host', '$HOST_FILE'), ('guest', '$GUEST_FILE')]:
    if os.path.exists(path):
        for line in open(path):
            line = line.strip()
            if line:
                try:
                    m = json.loads(line)
                    m['_from'] = role
                    msgs.append(m)
                except json.JSONDecodeError:
                    continue

msgs.sort(key=lambda x: x.get('timestamp', ''))
msgs = msgs[-$LINES:]

for m in msgs:
    ts = m.get('timestamp', '')[11:19]  # HH:MM:SS
    role = m['_from']
    skill = m.get('skill', '?')
    content = m.get('content', '')[:100]
    reply = m.get('in_reply_to')
    attachments = m.get('attachments', [])

    print(f'[{ts}] {role}({skill}): {content}')
    if reply:
        print(f'  ↩ {reply}')
    for att in attachments:
        if att:
            print(f'  [파일] {att.get(\"filename\", \"unknown\")}')
"
