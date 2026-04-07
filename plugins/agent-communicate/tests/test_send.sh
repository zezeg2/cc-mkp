#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- send: tell message appends to host.jsonl ---"
setup_test_channel
MSG_ID=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "hello world")
assert_not_empty "$MSG_ID"
assert_contains "$(cat "$CHANNEL_PATH/host.jsonl")" '"skill":"tell"'
assert_contains "$(cat "$CHANNEL_PATH/host.jsonl")" '"content":"hello world"'
teardown_test_channel

echo "--- send: guest message appends to guest.jsonl ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "from guest" > /dev/null
LINES=$(wc -l < "$CHANNEL_PATH/guest.jsonl" | tr -d ' ')
assert_eq "$LINES" "1"
teardown_test_channel

echo "--- send: in_reply_to is null when not provided ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "test" > /dev/null
assert_contains "$(cat "$CHANNEL_PATH/host.jsonl")" '"in_reply_to":null'
teardown_test_channel

echo "--- send: in_reply_to is set when provided ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "reply" --reply-to msg-original > /dev/null
assert_contains "$(cat "$CHANNEL_PATH/host.jsonl")" '"in_reply_to":"msg-original"'
teardown_test_channel

echo "--- send: special characters in content ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell 'say "hello" & <bye>' > /dev/null
LINE=$(cat "$CHANNEL_PATH/host.jsonl")
echo "$LINE" | python3 -m json.tool > /dev/null 2>&1
assert_eq "$?" "0"
teardown_test_channel

echo "--- send: error on missing channel ---"
RESULT=$(bash "$SCRIPTS/send.sh" "/tmp/nonexistent-$$" host tell "fail" 2>&1 || true)
assert_contains "$RESULT" "ERROR"

echo "--- send: rejects invalid skill ---"
setup_test_channel
RESULT=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host "invalid-skill" "test" 2>&1 || true)
assert_contains "$RESULT" "ERROR"
assert_contains "$RESULT" "Invalid skill"
teardown_test_channel

print_results
