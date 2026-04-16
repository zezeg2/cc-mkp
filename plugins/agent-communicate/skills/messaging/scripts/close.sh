#!/bin/bash
# close.sh — Close a channel with permission check, archiving, and cleanup
#
# Usage: close.sh <channel_path> <role>
#
# Only the host can close a channel.
# Steps: verify host → send close notification → archive → delete
# archive_root is read from meta.json project_root field.
#
# Example:
#   ./close.sh ~/.claude/agent-communicate/channels/ch-abc host

set -euo pipefail

CHANNEL_PATH="$1"
ROLE="$2"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CHANNEL_ID=$(basename "$CHANNEL_PATH")

# 1. Check channel exists
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "ERROR: Channel not found: $CHANNEL_PATH"
  exit 1
fi

# Read project_root from meta.json
PROJECT_ROOT=$(python3 -c "import json; print(json.load(open('${CHANNEL_PATH}/meta.json')).get('project_root', ''))" 2>/dev/null || echo "")
if [ -z "$PROJECT_ROOT" ]; then
  echo "WARNING: No project_root in meta.json, using current directory"
  PROJECT_ROOT="$(pwd)"
fi
ARCHIVE_ROOT="${PROJECT_ROOT}/.claude/agent-communicate/archives"

# 2. Verify host permission
if [ "$ROLE" != "host" ]; then
  echo "ERROR: Only the host can close the channel. Your role: $ROLE"
  exit 1
fi

# 3. Send close notification to partner
bash "$SCRIPT_DIR/send.sh" "$CHANNEL_PATH" host tell "채널을 종료합니다." > /dev/null 2>&1 || true

# 4. Archive the channel
ARCHIVE_RESULT=$(bash "$SCRIPT_DIR/archive.sh" "$CHANNEL_PATH" "$ARCHIVE_ROOT" 2>&1) || true
if echo "$ARCHIVE_RESULT" | grep -q "Archived"; then
  echo "$ARCHIVE_RESULT"
else
  echo "WARNING: Archive failed — $ARCHIVE_RESULT"
fi

# 5. Kill watcher processes for this channel
pkill -f "message-watcher.sh.*${CHANNEL_ID}" 2>/dev/null || true
pkill -f "heartbeat-daemon.sh.*${CHANNEL_ID}" 2>/dev/null || true
pkill -f "dashboard.py.*${CHANNEL_ID}" 2>/dev/null || true

# 6. Delete channel directory
rm -rf "$CHANNEL_PATH"

echo "Channel $CHANNEL_ID closed."
