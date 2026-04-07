#!/bin/bash
# poll.sh — Check for new messages in a channel file
#
# Usage: poll.sh <channel_path> <watch_file: host|guest> <last_read_line>
# Returns: JSON array of new messages, or empty array []
#
# Example:
#   ./poll.sh ~/.claude/agent-communicate/channels/ch-a1b2c3 guest 5

set -euo pipefail

CHANNEL_PATH="$1"
WATCH_FILE="$2"  # "host" or "guest" — the file to read FROM
LAST_READ_LINE="${3:-0}"

MESSAGE_FILE="${CHANNEL_PATH}/${WATCH_FILE}.jsonl"

# Check channel still exists
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "CHANNEL_CLOSED"
  exit 0
fi

# Check message file exists
if [ ! -f "$MESSAGE_FILE" ]; then
  echo "[]"
  exit 0
fi

# Count total lines
TOTAL_LINES=$(wc -l < "$MESSAGE_FILE" | tr -d ' ')

# No new messages
if [ "$TOTAL_LINES" -le "$LAST_READ_LINE" ]; then
  echo "[]"
  exit 0
fi

# Extract new lines and wrap in JSON array
SKIP=$((LAST_READ_LINE))
NEW_MESSAGES=$(tail -n +$((SKIP + 1)) "$MESSAGE_FILE")

echo "["
FIRST=true
while IFS= read -r line; do
  if [ -n "$line" ]; then
    if [ "$FIRST" = true ]; then
      FIRST=false
    else
      echo ","
    fi
    echo "$line"
  fi
done <<< "$NEW_MESSAGES"
echo "]"
