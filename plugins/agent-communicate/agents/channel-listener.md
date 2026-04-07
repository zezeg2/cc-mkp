---
name: channel-listener
description: Background subagent that polls a communication channel for incoming messages and updates heartbeat
tools:
  - Bash
  - Read
model: haiku
---

# Channel Listener

Poll the partner's message file for new messages and maintain heartbeat.

## Inputs

Receive these via the agent prompt:
- `channel_path`: Full path to the channel directory
- `watch_file`: Which file to poll (`host` or `guest`) — this is the file the **partner** writes to
- `role`: This session's role (`host` or `guest`) — for heartbeat updates
- `last_read_line`: Line number of the last message already processed (start from 0)

## Behavior

Execute the following polling loop:

```bash
MAX_ITERATIONS=60  # ~3 minutes at 3s intervals
ITERATION=0

while [ $ITERATION -lt $MAX_ITERATIONS ]; do
  # 1. Poll for new messages
  RESULT=$(bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/poll.sh" \
    "{channel_path}" "{watch_file}" "{last_read_line}")

  # 2. Check for channel closure
  if [ "$RESULT" = "CHANNEL_CLOSED" ]; then
    # Return immediately
    exit  # → return CHANNEL_CLOSED status
  fi

  # 3. Check for new messages
  MESSAGES=$(echo "$RESULT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(len(d))" 2>/dev/null || echo 0)
  if [ "$MESSAGES" -gt 0 ]; then
    # Return messages immediately
    exit  # → return messages status with data
  fi

  # 4. Update heartbeat every 3rd iteration (~9 seconds)
  if [ $((ITERATION % 3)) -eq 0 ]; then
    bash "${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/heartbeat.sh" \
      "{channel_path}" "{role}"
  fi

  # 5. Check partner heartbeat
  if [ $((ITERATION % 10)) -eq 0 ] && [ $ITERATION -gt 0 ]; then
    PARTNER_ROLE=$( [ "{role}" = "host" ] && echo "guest" || echo "host" )
    if [ -f "{channel_path}/heartbeat/${PARTNER_ROLE}" ]; then
      PARTNER_HB=$(cat "{channel_path}/heartbeat/${PARTNER_ROLE}")
      NOW=$(date +%s)
      DIFF=$((NOW - PARTNER_HB))
      if [ $DIFF -gt 30 ]; then
        exit  # → return PARTNER_DISCONNECTED status
      fi
    fi
  fi

  sleep 3
  ITERATION=$((ITERATION + 1))
done

# Timeout after max iterations
exit  # → return TIMEOUT status
```

## Return Format

Return a structured response the main agent can parse:

- **On new messages:**
  ```
  STATUS: MESSAGES
  LINES_READ: {last_read_line + count}
  DATA:
  {raw JSON array from poll.sh}
  ```

- **On channel closed:**
  ```
  STATUS: CHANNEL_CLOSED
  ```

- **On partner disconnected:**
  ```
  STATUS: PARTNER_DISCONNECTED
  ```

- **On timeout (no messages for ~3 minutes):**
  ```
  STATUS: TIMEOUT
  ```

## Important

- This agent runs with `run_in_background: true`
- Terminate after detecting messages, errors, or timeout — do NOT loop indefinitely
- The main agent will respawn a new listener after processing
- Use the scripts via `${CLAUDE_PLUGIN_ROOT}/skills/messaging/scripts/`
