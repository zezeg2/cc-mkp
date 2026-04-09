#!/bin/bash
# notify-watcher.sh — Lightweight notification watcher
#
# Waits for a notification file to have content, then exits.
# Designed to trigger Claude Code's background task completion notification.
# Does NOT read message content — the main agent uses poll.sh directly.
#
# Usage: notify-watcher.sh <notify_file> [max_wait=1800]
#
# Output: "NEW_MESSAGE" or "WATCHER_TIMEOUT"
#
# Example:
#   ./notify-watcher.sh /tmp/agent-comm-notify-ch-abc

set -euo pipefail

NOTIFY_FILE="$1"
MAX_WAIT="${2:-1800}"
ELAPSED=0

while [ $ELAPSED -lt $MAX_WAIT ]; do
  if [ -s "$NOTIFY_FILE" ]; then
    > "$NOTIFY_FILE"
    echo "NEW_MESSAGE"
    exit 0
  fi
  sleep 1
  ELAPSED=$((ELAPSED + 1))
done

echo "WATCHER_TIMEOUT"
exit 0
