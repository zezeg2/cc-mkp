#!/bin/bash
source "$(dirname "$0")/helpers.sh"

# Portable timeout: run_with_timeout <seconds> <cmd> [args...]
# Works without the `timeout` binary (not available on all macOS installs).
run_with_timeout() {
  local secs="$1"; shift
  local tmpout; tmpout=$(mktemp)
  bash "$@" > "$tmpout" 2>/dev/null &
  local pid=$!
  local elapsed=0
  while kill -0 "$pid" 2>/dev/null && [ $elapsed -lt $secs ]; do
    sleep 1
    elapsed=$((elapsed + 1))
  done
  if kill -0 "$pid" 2>/dev/null; then
    kill "$pid" 2>/dev/null
    wait "$pid" 2>/dev/null
  fi
  cat "$tmpout"
  rm -f "$tmpout"
}

echo "--- listener: detects new message ---"
setup_test_channel
# Send a message before starting listener
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "hello" > /dev/null
# Run listener checking guest.jsonl as host
RESULT=$(run_with_timeout 10 "$SCRIPTS/listener.sh" "$CHANNEL_PATH" guest host 0)
assert_contains "$RESULT" "STATUS: MESSAGES"
assert_contains "$RESULT" "LINES_READ: 1"
assert_contains "$RESULT" "hello"
teardown_test_channel

echo "--- listener: returns CHANNEL_CLOSED when dir missing ---"
RESULT=$(run_with_timeout 10 "$SCRIPTS/listener.sh" "/tmp/nonexistent-listener-$$" host guest 0)
assert_eq "$(echo "$RESULT" | head -1)" "STATUS: CHANNEL_CLOSED"

echo "--- listener: skips already-read lines ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "old" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "new" > /dev/null
RESULT=$(run_with_timeout 10 "$SCRIPTS/listener.sh" "$CHANNEL_PATH" host guest 1)
assert_contains "$RESULT" "STATUS: MESSAGES"
assert_contains "$RESULT" "LINES_READ: 2"
assert_contains "$RESULT" "new"
# Should NOT contain "old" in the DATA section
teardown_test_channel

echo "--- listener: updates heartbeat ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "trigger" > /dev/null
# Clear heartbeat first
echo "0" > "$CHANNEL_PATH/heartbeat/host"
RESULT=$(run_with_timeout 10 "$SCRIPTS/listener.sh" "$CHANNEL_PATH" guest host 0)
# Heartbeat should have been updated
HB=$(cat "$CHANNEL_PATH/heartbeat/host")
NOW=$(date +%s)
DIFF=$((NOW - HB))
assert_eq "$([ $DIFF -le 5 ] && echo ok)" "ok"
teardown_test_channel

echo "--- listener: CHANNEL_CLOSED when dir deleted during poll ---"
setup_test_channel
# Start listener in background, delete channel after 1 second
(sleep 1 && rm -rf "$CHANNEL_PATH") &
BG_PID=$!
RESULT=$(run_with_timeout 15 "$SCRIPTS/listener.sh" "$CHANNEL_PATH" guest host 0)
wait $BG_PID 2>/dev/null
assert_contains "$RESULT" "STATUS: CHANNEL_CLOSED"
teardown_test_channel

print_results
