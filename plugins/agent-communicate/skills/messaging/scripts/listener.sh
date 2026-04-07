#!/bin/bash
# listener.sh — Long-running polling loop with heartbeat management
#
# Usage: listener.sh <channel_path> <watch_file: host|guest> <role: host|guest> <last_read_line>
# Runs for up to 30 minutes. Exits when: message detected, channel closed, partner disconnected, or timeout.
#
# Environment variables:
#   AGENT_COMM_POLL_INTERVAL  Poll interval in seconds (default: 3)
#
# Output format (structured, parseable by main agent):
#   STATUS: MESSAGES|CHANNEL_CLOSED|PARTNER_DISCONNECTED|TIMEOUT
#   LINES_READ: <number>  (only for MESSAGES status)
#   DATA:                  (only for MESSAGES status)
#   <JSON array>
#
# Example:
#   ./listener.sh ~/.claude/agent-communicate/channels/ch-a1b2c3 guest host 0

set -euo pipefail

CHANNEL_PATH="$1"
WATCH_FILE="$2"    # "host" or "guest" — the file to read FROM (partner's file)
ROLE="$3"          # "host" or "guest" — this session's role (for heartbeat)
LAST_READ_LINE="${4:-0}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MAX_SECONDS=1800   # 30 minutes
POLL_INTERVAL="${AGENT_COMM_POLL_INTERVAL:-3}"
HEARTBEAT_INTERVAL=30
ELAPSED=0
LAST_HEARTBEAT=0

# Initial check + heartbeat
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "STATUS: CHANNEL_CLOSED"
  exit 0
fi
bash "$SCRIPT_DIR/heartbeat.sh" "$CHANNEL_PATH" "$ROLE" > /dev/null

while [ $ELAPSED -lt $MAX_SECONDS ]; do
  # 1. Check channel still exists
  if [ ! -d "$CHANNEL_PATH" ]; then
    echo "STATUS: CHANNEL_CLOSED"
    exit 0
  fi

  # 2. Poll for new messages
  RESULT=$(bash "$SCRIPT_DIR/poll.sh" "$CHANNEL_PATH" "$WATCH_FILE" "$LAST_READ_LINE")

  if [ "$RESULT" = "CHANNEL_CLOSED" ]; then
    echo "STATUS: CHANNEL_CLOSED"
    exit 0
  fi

  # 3. Check if messages found
  COUNT=$(echo "$RESULT" | python3 -c "import sys,json; print(len(json.load(sys.stdin)))" 2>/dev/null || echo 0)
  if [ "$COUNT" -gt 0 ]; then
    NEW_LINES=$((LAST_READ_LINE + COUNT))
    echo "STATUS: MESSAGES"
    echo "LINES_READ: $NEW_LINES"
    echo "DATA:"
    echo "$RESULT"
    exit 0
  fi

  # 4. Update heartbeat periodically
  if [ $((ELAPSED - LAST_HEARTBEAT)) -ge $HEARTBEAT_INTERVAL ]; then
    bash "$SCRIPT_DIR/heartbeat.sh" "$CHANNEL_PATH" "$ROLE" > /dev/null
    LAST_HEARTBEAT=$ELAPSED
  fi

  # 5. Check partner heartbeat periodically (every 60s)
  if [ $((ELAPSED % 60)) -eq 0 ] && [ $ELAPSED -gt 0 ]; then
    PARTNER_ROLE=$( [ "$ROLE" = "host" ] && echo "guest" || echo "host" )
    HB_FILE="$CHANNEL_PATH/heartbeat/$PARTNER_ROLE"
    if [ -f "$HB_FILE" ]; then
      PARTNER_HB=$(cat "$HB_FILE")
      NOW=$(date +%s)
      DIFF=$((NOW - PARTNER_HB))
      if [ $DIFF -gt 300 ]; then
        echo "STATUS: PARTNER_DISCONNECTED"
        exit 0
      fi
    fi
  fi

  sleep $POLL_INTERVAL
  ELAPSED=$((ELAPSED + POLL_INTERVAL))
done

echo "STATUS: TIMEOUT"
exit 0
