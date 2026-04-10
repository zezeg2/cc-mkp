#!/bin/bash
source "$(dirname "$0")/helpers.sh"

# Use low ceiling for testing
export AGENT_COMM_MAX_AUTO=20

echo "--- ttl: auto with ttl=0 rejected ---"
setup_test_channel
RESULT=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "hello" --auto --ttl 0 2>&1 || true)
assert_contains "$RESULT" "TTL exhausted"
teardown_test_channel

echo "--- ttl: auto with ttl=1 accepted ---"
setup_test_channel
MSG_ID=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "hello" --auto --ttl 1)
assert_not_empty "$MSG_ID"
teardown_test_channel

echo "--- ttl: hard ceiling at 20 ---"
setup_test_channel
for i in $(seq 1 20); do
  bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "auto-$i" --auto --ttl 99 > /dev/null
done
RESULT=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "auto-21" --auto --ttl 99 2>&1 || true)
assert_contains "$RESULT" "ceiling"
teardown_test_channel

echo "--- ttl: non-auto messages don't count toward ceiling ---"
setup_test_channel
for i in $(seq 1 20); do
  bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "normal-$i" > /dev/null
done
# This should succeed — 20 non-auto messages don't count
MSG_ID=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "auto-1" --auto --ttl 5)
assert_not_empty "$MSG_ID"
teardown_test_channel

echo "--- ttl: ceiling counts both host and guest ---"
setup_test_channel
for i in $(seq 1 10); do
  bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "h-$i" --auto --ttl 99 > /dev/null
done
for i in $(seq 1 10); do
  bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest chat "g-$i" --auto --ttl 99 > /dev/null
done
RESULT=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "over" --auto --ttl 99 2>&1 || true)
assert_contains "$RESULT" "ceiling"
teardown_test_channel

print_results
