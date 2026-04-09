#!/bin/bash
# archive.sh — Archive channel data to project directory
#
# Usage: archive.sh <channel_path> <archive_root>
# Creates: {archive_root}/{channel-id}/meta.json + messages.jsonl + shared/files/
#
# Example:
#   ./archive.sh ~/.claude/agent-communicate/channels/ch-a1b2c3 /project/.claude/agent-communicate/archives

set -euo pipefail

# Check python3 availability
if ! command -v python3 &> /dev/null; then
  echo "ERROR: python3 is required but not found" >&2
  exit 1
fi

CHANNEL_PATH="$1"
ARCHIVE_ROOT="$2"

if [ ! -d "$CHANNEL_PATH" ]; then
  echo "ERROR: Channel not found: $CHANNEL_PATH" >&2
  exit 1
fi

CHANNEL_ID=$(basename "$CHANNEL_PATH")
ARCHIVE_DIR="${ARCHIVE_ROOT}/${CHANNEL_ID}"
mkdir -p "$ARCHIVE_DIR"

HOST_FILE="$CHANNEL_PATH/host.jsonl"
GUEST_FILE="$CHANNEL_PATH/guest.jsonl"
META_FILE="$CHANNEL_PATH/meta.json"
MANIFEST_FILE="$CHANNEL_PATH/shared/manifest.jsonl"

python3 -c "
import json, os
from datetime import datetime, timezone

msgs = []
for role, path in [('host', '${HOST_FILE}'), ('guest', '${GUEST_FILE}')]:
    if os.path.exists(path):
        for line in open(path):
            line = line.strip()
            if line:
                try:
                    m = json.loads(line)
                    m['role'] = role
                    msgs.append(m)
                except json.JSONDecodeError:
                    continue

msgs.sort(key=lambda x: x.get('timestamp', ''))

with open('${ARCHIVE_DIR}/messages.jsonl', 'w') as f:
    for m in msgs:
        f.write(json.dumps(m, ensure_ascii=False) + '\n')

meta = {}
if os.path.exists('${META_FILE}'):
    with open('${META_FILE}') as f:
        meta = json.load(f)

meta['status'] = 'archived'
meta['closed_at'] = datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
meta['message_count'] = len(msgs)

shared_files = []
if os.path.exists('${MANIFEST_FILE}'):
    for line in open('${MANIFEST_FILE}'):
        line = line.strip()
        if line:
            try:
                shared_files.append(json.loads(line))
            except json.JSONDecodeError:
                continue
if shared_files:
    meta['shared_files'] = shared_files

with open('${ARCHIVE_DIR}/meta.json', 'w') as f:
    json.dump(meta, f, indent=2, ensure_ascii=False)

print(f'Archived {len(msgs)} messages to ${ARCHIVE_DIR}')
"

# 6. Copy shared files to archive
SHARED_DIR="$CHANNEL_PATH/shared/files"
if [ -d "$SHARED_DIR" ] && [ "$(ls -A "$SHARED_DIR" 2>/dev/null)" ]; then
  mkdir -p "$ARCHIVE_DIR/shared/files"
  cp -r "$SHARED_DIR"/* "$ARCHIVE_DIR/shared/files/"
fi
