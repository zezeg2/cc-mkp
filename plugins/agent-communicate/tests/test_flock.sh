#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- flock: send.sh has append_with_lock ---"
assert_contains "$(cat "$SCRIPTS/send.sh")" "append_with_lock"

echo "--- flock: concurrent sends don't corrupt ---"
setup_test_channel
# Send 10 messages rapidly in parallel
for i in $(seq 1 10); do
  bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg-$i" > /dev/null &
done
wait
# All 10 messages should be valid JSON
LINES=$(wc -l < "$CHANNEL_PATH/host.jsonl" | tr -d ' ')
assert_eq "$LINES" "10"
# Each line should be valid JSON
VALID=0
while IFS= read -r line; do
  echo "$line" | python3 -m json.tool > /dev/null 2>&1 && VALID=$((VALID+1))
done < "$CHANNEL_PATH/host.jsonl"
assert_eq "$VALID" "10"
teardown_test_channel

print_results
