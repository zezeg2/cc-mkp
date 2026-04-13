#!/bin/bash
# message-watcher.sh — One-shot message detector with catch-up guarantee
#
# Reads watcher-state to get last processed position, compares to
# partner's JSONL line count. Exits immediately if messages waiting
# (catch-up), otherwise polls until new message detected.
#
# Single Source of Truth: only READS watcher-state, never writes it.
# The main agent updates watcher-state after processing messages.
#
# Usage: message-watcher.sh <channel_path> <watch_file: host|guest> <role: host|guest>
# Output: "NEW_MESSAGE" or "CHANNEL_CLOSED"
#
# Example:
#   ./message-watcher.sh /tmp/agent-communicate/channels/ch-a1b2c3 guest host

set -euo pipefail

CHANNEL_PATH="$1"
WATCH_FILE="$2"  # "host" or "guest" — partner's file to watch
ROLE="$3"        # "host" or "guest" — this session's role (determines state file)
MESSAGE_FILE="$CHANNEL_PATH/${WATCH_FILE}.jsonl"
STATE_FILE="$CHANNEL_PATH/watcher-state-${ROLE}"
POLL_INTERVAL="${AGENT_COMM_POLL_INTERVAL:-3}"

# Check channel exists
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "CHANNEL_CLOSED"
  exit 0
fi

# Read current position from SSOT
LAST_READ=$(cat "$STATE_FILE" 2>/dev/null | tr -d '[:space:]')
[ -z "$LAST_READ" ] && LAST_READ=0

# Catch-up check: messages arrived while watcher was not running
CURRENT=$(wc -l < "$MESSAGE_FILE" 2>/dev/null | tr -d ' ')
[ -z "$CURRENT" ] && CURRENT=0
if [ "$CURRENT" -gt "$LAST_READ" ]; then
  echo "NEW_MESSAGE"
  exit 0
fi

# Poll loop — wait for new messages
while true; do
  sleep "$POLL_INTERVAL"

  # Check channel still exists
  if [ ! -d "$CHANNEL_PATH" ]; then
    echo "CHANNEL_CLOSED"
    exit 0
  fi

  # Check for new messages
  CURRENT=$(wc -l < "$MESSAGE_FILE" 2>/dev/null | tr -d ' ')
  [ -z "$CURRENT" ] && CURRENT=0
  if [ "$CURRENT" -gt "$LAST_READ" ]; then
    echo "NEW_MESSAGE"
    exit 0
  fi
done
