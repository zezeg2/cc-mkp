#!/bin/bash
# notify-watcher.sh — Lightweight notification watcher
#
# Waits for a notification file to have content, then exits.
# Designed to trigger Claude Code's background task completion notification.
#
# Usage: notify-watcher.sh <notify_file> <output_file> <last_processed_line>
#
# On exit, outputs new lines from output_file since last_processed_line.
#
# Example:
#   ./notify-watcher.sh /tmp/notify-ch-abc /tmp/listener-output.txt 0

set -euo pipefail

NOTIFY_FILE="$1"
OUTPUT_FILE="$2"
LAST_PROCESSED="${3:-0}"
MAX_WAIT=1800  # 30 minutes
ELAPSED=0

# Do NOT clear notify file on start — it may already have a pending notification

while [ $ELAPSED -lt $MAX_WAIT ]; do
  if [ -s "$NOTIFY_FILE" ]; then
    # Notification received — output new lines from listener output
    if [ -f "$OUTPUT_FILE" ]; then
      TOTAL_LINES=$(wc -l < "$OUTPUT_FILE" | tr -d ' ')
      if [ "$TOTAL_LINES" -gt "$LAST_PROCESSED" ]; then
        tail -n +$((LAST_PROCESSED + 1)) "$OUTPUT_FILE"
        echo "PROCESSED_THROUGH: $TOTAL_LINES"
      else
        echo "NO_NEW"
        echo "PROCESSED_THROUGH: $LAST_PROCESSED"
      fi
    fi
    # Clear for next watcher
    > "$NOTIFY_FILE"
    exit 0
  fi
  sleep 1
  ELAPSED=$((ELAPSED + 1))
done

echo "WATCHER_TIMEOUT"
exit 0
