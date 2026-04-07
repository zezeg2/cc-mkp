#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- poll: empty file returns [] ---"
setup_test_channel
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" host 0)
assert_eq "$(echo "$RESULT" | tr -d '[:space:]')" "[]"
teardown_test_channel

echo "--- poll: returns messages after last_read_line ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg1" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg2" > /dev/null
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" host 0)
COUNT=$(echo "$RESULT" | python3 -c "import sys,json; print(len(json.load(sys.stdin)))")
assert_eq "$COUNT" "2"
teardown_test_channel

echo "--- poll: skips already-read lines ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "old1" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "old2" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "new1" > /dev/null
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" host 2)
COUNT=$(echo "$RESULT" | python3 -c "import sys,json; print(len(json.load(sys.stdin)))")
assert_eq "$COUNT" "1"
assert_contains "$RESULT" "new1"
teardown_test_channel

echo "--- poll: no new messages returns [] ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "read" > /dev/null
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" host 1)
assert_eq "$(echo "$RESULT" | tr -d '[:space:]')" "[]"
teardown_test_channel

echo "--- poll: CHANNEL_CLOSED when dir missing ---"
RESULT=$(bash "$SCRIPTS/poll.sh" "/tmp/nonexistent-$$" host 0)
assert_eq "$RESULT" "CHANNEL_CLOSED"

echo "--- poll: missing file returns [] ---"
setup_test_channel
rm "$CHANNEL_PATH/host.jsonl"
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" host 0)
assert_eq "$(echo "$RESULT" | tr -d '[:space:]')" "[]"
teardown_test_channel

print_results
