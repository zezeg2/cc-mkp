#!/bin/bash
# debate-loop.sh — Automated debate turn management
#
# Manages a structured debate between two agents with automatic
# round counting and termination.
#
# Usage: debate-loop.sh <channel_path> <sender: host|guest> <topic> [max_rounds=3]
#
# Flow:
#   1. Sends initial debate message with DEBATE_LOOP:{max_rounds}
#   2. Waits for response via poll.sh
#   3. Counts rounds from both sides
#   4. When max_rounds reached, sends debate:end with summary request
#
# Output: Each round's messages as they arrive
#
# Example:
#   ./debate-loop.sh ~/.claude/agent-communicate/channels/ch-abc host "JWT vs Sessions?" 3

set -euo pipefail

CHANNEL_PATH="$1"
SENDER="$2"
TOPIC="$3"
MAX_ROUNDS="${4:-3}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PARTNER=$( [ "$SENDER" = "host" ] && echo "guest" || echo "host" )
POLL_INTERVAL=3
TIMEOUT=300  # 5 minutes per round

# Send initial debate message
INIT_MSG_ID=$(bash "$SCRIPT_DIR/send.sh" "$CHANNEL_PATH" "$SENDER" debate "DEBATE_LOOP:${MAX_ROUNDS}
${TOPIC}" --auto --ttl $((MAX_ROUNDS * 2)))
echo "DEBATE_STARTED: ${INIT_MSG_ID}"
echo "TOPIC: ${TOPIC}"
echo "MAX_ROUNDS: ${MAX_ROUNDS}"

CURRENT_ROUND=1
LAST_READ=0

while [ $CURRENT_ROUND -le $MAX_ROUNDS ]; do
  echo "---WAITING_ROUND_${CURRENT_ROUND}---"

  # Wait for partner's response
  ELAPSED=0
  while [ $ELAPSED -lt $TIMEOUT ]; do
    RESULT=$(bash "$SCRIPT_DIR/poll.sh" "$CHANNEL_PATH" "$PARTNER" "$LAST_READ")

    if [ "$RESULT" = "CHANNEL_CLOSED" ]; then
      echo "DEBATE_INTERRUPTED: Channel closed"
      exit 0
    fi

    COUNT=$(echo "$RESULT" | python3 -c "import sys,json; print(len(json.load(sys.stdin)))" 2>/dev/null || echo 0)
    if [ "$COUNT" -gt 0 ]; then
      LAST_READ=$((LAST_READ + COUNT))
      echo "---ROUND_${CURRENT_ROUND}_RECEIVED---"
      echo "$RESULT"
      echo "---END_ROUND---"
      break
    fi

    sleep $POLL_INTERVAL
    ELAPSED=$((ELAPSED + POLL_INTERVAL))
  done

  if [ $ELAPSED -ge $TIMEOUT ]; then
    echo "DEBATE_TIMEOUT: No response in round ${CURRENT_ROUND}"
    exit 0
  fi

  CURRENT_ROUND=$((CURRENT_ROUND + 1))
done

# Debate complete — send debate:end
bash "$SCRIPT_DIR/send.sh" "$CHANNEL_PATH" "$SENDER" "debate:end" "Debate complete after ${MAX_ROUNDS} rounds on: ${TOPIC}" --auto > /dev/null
echo "---DEBATE_COMPLETE---"
echo "ROUNDS: ${MAX_ROUNDS}"
echo "TOPIC: ${TOPIC}"
