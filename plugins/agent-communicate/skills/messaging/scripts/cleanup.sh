#!/bin/bash
# cleanup.sh — Remove channels with expired heartbeats
#
# Usage: cleanup.sh <channels_root_path>
#
# Example:
#   ./cleanup.sh ~/.claude/agent-communicate/channels
#
# Removes channels where BOTH host and guest heartbeats are expired (>300s / 5min)
# or where the channel has no heartbeat files at all.

set -euo pipefail

CHANNELS_ROOT="$1"
EXPIRY_SECONDS=300

# Exit if channels directory doesn't exist
if [ ! -d "$CHANNELS_ROOT" ]; then
  exit 0
fi

NOW=$(date +%s)

for channel_dir in "$CHANNELS_ROOT"/ch-*/; do
  [ -d "$channel_dir" ] || continue

  HOST_HB="${channel_dir}heartbeat/host"
  GUEST_HB="${channel_dir}heartbeat/guest"

  HOST_EXPIRED=true
  GUEST_EXPIRED=true

  if [ -f "$HOST_HB" ]; then
    HOST_TS=$(cat "$HOST_HB")
    DIFF=$((NOW - HOST_TS))
    if [ "$DIFF" -le "$EXPIRY_SECONDS" ]; then
      HOST_EXPIRED=false
    fi
  fi

  if [ -f "$GUEST_HB" ]; then
    GUEST_TS=$(cat "$GUEST_HB")
    DIFF=$((NOW - GUEST_TS))
    if [ "$DIFF" -le "$EXPIRY_SECONDS" ]; then
      GUEST_EXPIRED=false
    fi
  fi

  # Only remove if BOTH are expired
  if [ "$HOST_EXPIRED" = true ] && [ "$GUEST_EXPIRED" = true ]; then
    CHANNEL_ID=$(basename "$channel_dir")
    echo "Removing expired channel: $CHANNEL_ID"
    rm -rf "$channel_dir"
  fi
done
