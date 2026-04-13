#!/bin/bash
# heartbeat-daemon.sh — Long-running heartbeat manager and partner health monitor
#
# Updates own heartbeat every 30s. Checks partner heartbeat every 60s.
# Exits with status message if partner disconnects or channel closes.
#
# Usage: heartbeat-daemon.sh <channel_path> <role: host|guest>
# Output: "PARTNER_DISCONNECTED" or "CHANNEL_CLOSED"
#
# Example:
#   ./heartbeat-daemon.sh /tmp/agent-communicate/channels/ch-a1b2c3 host

set -euo pipefail

CHANNEL_PATH="$1"
ROLE="$2"
PARTNER_ROLE=$( [ "$ROLE" = "host" ] && echo "guest" || echo "host" )
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

HEARTBEAT_INTERVAL=30
PARTNER_CHECK_INTERVAL=60
PARTNER_EXPIRY=300
ELAPSED=0

# Initial heartbeat
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "CHANNEL_CLOSED"
  exit 0
fi
bash "$SCRIPT_DIR/heartbeat.sh" "$CHANNEL_PATH" "$ROLE" > /dev/null

while true; do
  sleep "$HEARTBEAT_INTERVAL"
  ELAPSED=$((ELAPSED + HEARTBEAT_INTERVAL))

  # Check channel exists
  if [ ! -d "$CHANNEL_PATH" ]; then
    echo "CHANNEL_CLOSED"
    exit 0
  fi

  # Update own heartbeat
  bash "$SCRIPT_DIR/heartbeat.sh" "$CHANNEL_PATH" "$ROLE" > /dev/null

  # Check partner heartbeat periodically
  if [ $((ELAPSED % PARTNER_CHECK_INTERVAL)) -eq 0 ]; then
    HB_FILE="$CHANNEL_PATH/heartbeat/$PARTNER_ROLE"
    if [ -f "$HB_FILE" ]; then
      PARTNER_HB=$(cat "$HB_FILE" | tr -d '[:space:]')
      NOW=$(date +%s)
      DIFF=$((NOW - PARTNER_HB))
      if [ "$DIFF" -gt "$PARTNER_EXPIRY" ]; then
        echo "PARTNER_DISCONNECTED"
        exit 0
      fi
    fi
  fi
done
