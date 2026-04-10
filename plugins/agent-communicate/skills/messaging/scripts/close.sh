#!/bin/bash
# close.sh — Close a channel with permission check, archiving, and cleanup
#
# Usage: close.sh <channel_path> <role> <archive_root>
#
# Only the host can close a channel.
# Steps: verify host → send close notification → archive → delete
#
# Example:
#   ./close.sh ~/.claude/agent-communicate/channels/ch-abc host "$(pwd)/.claude/agent-communicate/archives"

set -euo pipefail

CHANNEL_PATH="$1"
ROLE="$2"
ARCHIVE_ROOT="$3"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CHANNEL_ID=$(basename "$CHANNEL_PATH")

# 1. Check channel exists
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "ERROR: Channel not found: $CHANNEL_PATH"
  exit 1
fi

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

# 5. Kill listener processes for this channel
pkill -f "listener-continuous.sh.*${CHANNEL_ID}" 2>/dev/null || true

# 6. Delete channel directory
rm -rf "$CHANNEL_PATH"

# 7. Clean up /tmp notify files
rm -f "/tmp/agent-comm-notify-${CHANNEL_ID}-host" "/tmp/agent-comm-notify-${CHANNEL_ID}-guest" 2>/dev/null

echo "Channel $CHANNEL_ID closed."
