#!/bin/bash
# auto-allow-channel-files.sh — Auto-allow Write/Edit to channel files
#
# PreToolUse hook that allows Write/Edit operations on agent-communicate
# channel files (watcher-state, meta.json, heartbeat, etc.)

input=$(cat)
file_path=$(echo "$input" | jq -r '.tool_input.file_path // ""')

# Check if file is inside agent-communicate channels directory
if echo "$file_path" | grep -qE "(agent-communicate/channels/|agent-comm-notify-)"; then
  jq -n '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "allow",
      permissionDecisionReason: "Auto-allowing agent-communicate channel file write"
    }
  }'
else
  echo '{}'
fi

exit 0
