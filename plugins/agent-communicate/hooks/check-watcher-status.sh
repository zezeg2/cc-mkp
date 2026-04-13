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

# Find active channels
for ch_dir in "$CHANNELS_DIR"/ch-*/; do
  [ -d "$ch_dir" ] || continue

  CH_ID=$(basename "$ch_dir")

  # Check if channel is connected
  STATUS=$(python3 -c "import json; print(json.load(open('${ch_dir}meta.json')).get('status',''))" 2>/dev/null || echo "")
  [ "$STATUS" != "connected" ] && continue

  # Check if watcher-state exists (indicates this session participates)
  [ ! -f "${ch_dir}watcher-state" ] && continue

  # Check if any message-watcher or listener process is running for this channel
  if pgrep -f "message-watcher.sh.*${CH_ID}" > /dev/null 2>&1 || \
     pgrep -f "listener-continuous.sh.*${CH_ID}" > /dev/null 2>&1 || \
     pgrep -f "notify-watcher.sh.*${CH_ID}" > /dev/null 2>&1; then
    # Watcher is running → OK
    echo '{}'
    exit 0
  fi

  # Watcher NOT running for active channel
  # Determine role
  HOST_ROLE=$(python3 -c "import json; print(json.load(open('${ch_dir}meta.json')).get('host',{}).get('role',''))" 2>/dev/null || echo "")
  GUEST_ROLE=$(python3 -c "import json; print(json.load(open('${ch_dir}meta.json')).get('guest',{}).get('role',''))" 2>/dev/null || echo "")

  # Determine watch_file based on role context (check which jsonl has fewer lines = likely our side)
  HOST_LINES=$(wc -l < "${ch_dir}host.jsonl" 2>/dev/null | tr -d ' ')
  GUEST_LINES=$(wc -l < "${ch_dir}guest.jsonl" 2>/dev/null | tr -d ' ')

  jq -n --arg chid "$CH_ID" --arg chdir "$ch_dir" --arg host "$HOST_ROLE" --arg guest "$GUEST_ROLE" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      additionalContext: ("⚠️ CHANNEL ACTIVE BUT NO WATCHER: Channel " + $chid + " is connected (" + $host + " ↔ " + $guest + ") but no message watcher is running. You MUST start one immediately via Bash run_in_background:\n\nbash \"${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/listener-continuous.sh\" " + $chdir + " <watch_file> <role> $(cat " + $chdir + "watcher-state) /tmp/agent-comm-notify-" + $chid + "-<role>\n\nThen start notify-watcher.sh:\nbash \"${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/notify-watcher.sh\" /tmp/agent-comm-notify-" + $chid + "-<role>\n\nReplace <watch_file> with the partner file (host reads guest, guest reads host) and <role> with your role.")
    }
  }'
  exit 0
done

echo '{}'
exit 0
