#!/bin/bash
# history.sh — Show message history for a channel
#
# Usage: history.sh <channel_path> [lines=20]
# Output: Time-sorted messages from both host.jsonl and guest.jsonl
#
# Example:
#   ./history.sh ~/.claude/agent-communicate/channels/ch-a1b2c3 10

set -euo pipefail

# Check python3 availability
if ! command -v python3 &> /dev/null; then
  echo "ERROR: python3 is required but not found" >&2
  exit 1
fi

# Mode detection
if [ "${1:-}" = "--list" ]; then
  ARCHIVES_ROOT="${2:?Usage: history.sh --list <archives_root>}"
  if [ ! -d "$ARCHIVES_ROOT" ]; then
    echo "No archived channels found"
    exit 0
  fi
  python3 -c "
import json, os
root = '${ARCHIVES_ROOT}'
archives = sorted([d for d in os.listdir(root) if d.startswith('ch-') and os.path.isdir(os.path.join(root, d))])
if not archives:
    print('No archived channels found')
    exit(0)
for ch in archives:
    meta_path = os.path.join(root, ch, 'meta.json')
    if not os.path.exists(meta_path):
        continue
    with open(meta_path) as f:
        meta = json.load(f)
    created = meta.get('created_at', '?')[:16].replace('T', ' ')
    closed = meta.get('closed_at', '?')[:16].replace('T', ' ')
    host_role = meta.get('host', {}).get('role', '?')
    guest_role = meta.get('guest', {}).get('role', '?') if meta.get('guest') else '?'
    msg_count = meta.get('message_count', 0)
    print(f'{ch}  created:{created}  closed:{closed}  host:{host_role} \u2194 guest:{guest_role}  ({msg_count} msgs)')
"
  exit 0
elif [ "${1:-}" = "--archive" ]; then
  ARCHIVE_PATH="${2:?Usage: history.sh --archive <archive_path> [lines]}"
  LINES="${3:-20}"
  MSGS_FILE="${ARCHIVE_PATH}/messages.jsonl"
  if [ ! -f "$MSGS_FILE" ]; then
    echo "ERROR: Archive not found"
    exit 1
  fi
  python3 -c "
import json, os
msgs = []
for line in open('${MSGS_FILE}'):
    line = line.strip()
    if line:
        try:
            msgs.append(json.loads(line))
        except json.JSONDecodeError:
            continue
msgs = msgs[-${LINES}:]
for m in msgs:
    ts = m.get('timestamp', '')[11:19]
    role = m.get('role', '?')
    skill = m.get('skill', '?')
    content = m.get('content', '')[:100]
    reply = m.get('in_reply_to')
    attachments = m.get('attachments', [])
    print(f'[{ts}] {role}({skill}): {content}')
    if reply:
        print(f'  \u21a9 {reply}')
    for att in attachments:
        if att:
            print(f'  [\ud30c\uc77c] {att.get(\"filename\", \"unknown\")}')
"
  exit 0
fi

# Mode 1: Active channel (existing code below, unchanged)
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
