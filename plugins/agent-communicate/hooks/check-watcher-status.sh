#!/bin/bash
# check-watcher-status.sh — PreToolUse hook that warns if watcher is not running
#
# Checks if there's an active channel with no message-watcher process.
# Injects a warning into additionalContext so the agent knows to spawn one.

input=$(cat)

CHANNELS_DIR="/tmp/agent-communicate/channels"

# No channels dir → nothing to check
if [ ! -d "$CHANNELS_DIR" ]; then
  echo '{}'
  exit 0
fi

WARNINGS=""

# Find active channels
for ch_dir in "$CHANNELS_DIR"/ch-*/; do
  [ -d "$ch_dir" ] || continue

  CH_ID=$(basename "$ch_dir")

  # Check if channel is connected
  STATUS=$(python3 -c "import json; print(json.load(open('${ch_dir}meta.json')).get('status',''))" 2>/dev/null || echo "")
  [ "$STATUS" != "connected" ] && continue

  # Check if watcher-state-host or watcher-state-guest exists (indicates this session participates)
  if [ ! -f "${ch_dir}watcher-state-host" ] && [ ! -f "${ch_dir}watcher-state-guest" ]; then
    continue
  fi

  # Check if any message-watcher or heartbeat-daemon process is running for this channel
  if pgrep -f "message-watcher.sh.*${CH_ID}" > /dev/null 2>&1 || \
     pgrep -f "heartbeat-daemon.sh.*${CH_ID}" > /dev/null 2>&1; then
    # Watcher is running → OK, continue to next channel
    continue
  fi

  # Watcher NOT running for active channel
  # Determine role
  HOST_ROLE=$(python3 -c "import json; print(json.load(open('${ch_dir}meta.json')).get('host',{}).get('role',''))" 2>/dev/null || echo "")
  GUEST_ROLE=$(python3 -c "import json; print(json.load(open('${ch_dir}meta.json')).get('guest',{}).get('role',''))" 2>/dev/null || echo "")

  WARNING=$(jq -rn --arg chid "$CH_ID" --arg chdir "$ch_dir" --arg host "$HOST_ROLE" --arg guest "$GUEST_ROLE" \
    '"⚠️ CHANNEL ACTIVE BUT NO WATCHER: Channel " + $chid + " is connected (" + $host + " ↔ " + $guest + ") but no message watcher is running. You MUST start both processes immediately via Bash run_in_background:\n\n1. Heartbeat daemon:\nbash \"${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/heartbeat-daemon.sh\" " + $chdir + " <role>\n\n2. Message watcher:\nbash \"${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/message-watcher.sh\" " + $chdir + " <watch_file> <role>\n\nReplace <watch_file> with the partner file (host reads guest, guest reads host) and <role> with your role."')

  if [ -n "$WARNINGS" ]; then
    WARNINGS="${WARNINGS}\n\n${WARNING}"
  else
    WARNINGS="$WARNING"
  fi
done

if [ -n "$WARNINGS" ]; then
  jq -n --arg ctx "$WARNINGS" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      additionalContext: $ctx
    }
  }'
  exit 0
fi

echo '{}'
exit 0
