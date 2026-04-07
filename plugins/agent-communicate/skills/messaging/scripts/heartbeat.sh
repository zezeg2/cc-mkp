#!/bin/bash
# heartbeat.sh — Update session heartbeat timestamp
#
# Usage: heartbeat.sh <channel_path> <role: host|guest>
#
# Example:
#   ./heartbeat.sh ~/.claude/agent-communicate/channels/ch-a1b2c3 host

set -euo pipefail

CHANNEL_PATH="$1"
ROLE="$2"

# Check channel exists
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "CHANNEL_CLOSED"
  exit 0
fi

date +%s > "${CHANNEL_PATH}/heartbeat/${ROLE}"
