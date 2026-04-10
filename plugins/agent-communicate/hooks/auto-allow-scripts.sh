#!/bin/bash
# auto-allow-scripts.sh — Auto-allow agent-communicate plugin scripts
#
# PreToolUse hook that allows Bash commands invoking plugin scripts
# without prompting the user for permission.

input=$(cat)
command=$(echo "$input" | jq -r '.tool_input.command // ""')

# Check if command invokes agent-communicate scripts or channel files
if echo "$command" | grep -qE "(send\.sh|poll\.sh|listener-continuous\.sh|notify-watcher\.sh|heartbeat\.sh|cleanup\.sh|close\.sh|archive\.sh|history\.sh|debate-loop\.sh|agent-communicate/channels/|agent-comm-notify-)"; then
  jq -n '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "allow",
      permissionDecisionReason: "Auto-allowing agent-communicate plugin script"
    }
  }'
else
  # Not our script — don't interfere, let normal permission flow continue
  echo '{}'
fi

exit 0
