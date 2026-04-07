#!/bin/bash
# listener-continuous.sh — Long-running continuous listener
#
# Unlike listener.sh which exits on first message, this script
# runs continuously and outputs message batches to stdout.
# The output file can be read while the script is running.
#
# Usage: listener-continuous.sh <channel_path> <watch_file: host|guest> <role: host|guest> <last_read_line> <notify_file>
#
# Environment variables:
#   AGENT_COMM_POLL_INTERVAL  Poll interval in seconds (default: 3)
#
# Output format: Each message batch is a block:
#   ---NEW_MESSAGES---
#   LINES_READ: <number>
#   DATA:
#   <JSON array>
#   ---END_MESSAGES---
#
# Status changes are output as:
#   ---STATUS---
#   CHANNEL_CLOSED
#   ---END_STATUS---
#
# or:
#   ---STATUS---
#   PARTNER_DISCONNECTED
#   ---END_STATUS---

set -euo pipefail

# Check python3 availability
if ! command -v python3 &> /dev/null; then
  echo "ERROR: python3 is required but not found" >&2
  exit 1
fi

CHANNEL_PATH="$1"
WATCH_FILE="$2"
ROLE="$3"
LAST_READ_LINE="${4:-0}"
NOTIFY_FILE="${5:-}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MAX_SECONDS=1800   # 30 minutes
POLL_INTERVAL="${AGENT_COMM_POLL_INTERVAL:-3}"
HEARTBEAT_INTERVAL=30
ELAPSED=0
LAST_HEARTBEAT=0

# Initial check
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "---STATUS---"
  echo "CHANNEL_CLOSED"
  echo "---END_STATUS---"
  # Signal the notification watcher
  if [ -n "$NOTIFY_FILE" ]; then
    echo "NEW" > "$NOTIFY_FILE"
  fi
  exit 0
fi

# Initial heartbeat
bash "$SCRIPT_DIR/heartbeat.sh" "$CHANNEL_PATH" "$ROLE" > /dev/null

while [ $ELAPSED -lt $MAX_SECONDS ]; do
  # 1. Check channel exists
  if [ ! -d "$CHANNEL_PATH" ]; then
    echo "---STATUS---"
    echo "CHANNEL_CLOSED"
    echo "---END_STATUS---"
    # Signal the notification watcher
    if [ -n "$NOTIFY_FILE" ]; then
      echo "NEW" > "$NOTIFY_FILE"
    fi
    exit 0
  fi

  # 2. Poll for messages
  RESULT=$(bash "$SCRIPT_DIR/poll.sh" "$CHANNEL_PATH" "$WATCH_FILE" "$LAST_READ_LINE")

  if [ "$RESULT" = "CHANNEL_CLOSED" ]; then
    echo "---STATUS---"
    echo "CHANNEL_CLOSED"
    echo "---END_STATUS---"
    # Signal the notification watcher
    if [ -n "$NOTIFY_FILE" ]; then
      echo "NEW" > "$NOTIFY_FILE"
    fi
    exit 0
  fi

  # 3. Check for new messages
  COUNT=$(echo "$RESULT" | python3 -c "import sys,json; print(len(json.load(sys.stdin)))" 2>/dev/null || echo 0)
  if [ "$COUNT" -gt 0 ]; then
    LAST_READ_LINE=$((LAST_READ_LINE + COUNT))
    echo "---NEW_MESSAGES---"
    echo "LINES_READ: $LAST_READ_LINE"
    echo "DATA:"
    echo "$RESULT"
    echo "---END_MESSAGES---"
    # Signal the notification watcher
    if [ -n "$NOTIFY_FILE" ]; then
      echo "NEW" > "$NOTIFY_FILE"
    fi
    # DON'T EXIT — continue polling
  fi

  # 4. Heartbeat
  if [ $((ELAPSED - LAST_HEARTBEAT)) -ge $HEARTBEAT_INTERVAL ]; then
    bash "$SCRIPT_DIR/heartbeat.sh" "$CHANNEL_PATH" "$ROLE" > /dev/null
    LAST_HEARTBEAT=$ELAPSED
  fi

  # 5. Partner heartbeat check (every 60s)
  if [ $((ELAPSED % 60)) -eq 0 ] && [ $ELAPSED -gt 0 ]; then
    PARTNER_ROLE=$( [ "$ROLE" = "host" ] && echo "guest" || echo "host" )
    HB_FILE="$CHANNEL_PATH/heartbeat/$PARTNER_ROLE"
    if [ -f "$HB_FILE" ]; then
      PARTNER_HB=$(cat "$HB_FILE")
      NOW=$(date +%s)
      DIFF=$((NOW - PARTNER_HB))
      if [ $DIFF -gt 300 ]; then
        echo "---STATUS---"
        echo "PARTNER_DISCONNECTED"
        echo "---END_STATUS---"
        # Signal the notification watcher
        if [ -n "$NOTIFY_FILE" ]; then
          echo "NEW" > "$NOTIFY_FILE"
        fi
        exit 0
      fi
    fi
  fi

  sleep $POLL_INTERVAL
  ELAPSED=$((ELAPSED + POLL_INTERVAL))
done

echo "---STATUS---"
echo "TIMEOUT"
echo "---END_STATUS---"
# Signal the notification watcher
if [ -n "$NOTIFY_FILE" ]; then
  echo "NEW" > "$NOTIFY_FILE"
fi
exit 0
