#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- history: shows messages in time order ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "first message" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "second message" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host ask "third message?" > /dev/null
RESULT=$(bash "$SCRIPTS/history.sh" "$CHANNEL_PATH")
# Should have 3 lines of messages
MSG_COUNT=$(echo "$RESULT" | grep -c '^\[')
assert_eq "$MSG_COUNT" "3"
assert_contains "$RESULT" "host(tell)"
assert_contains "$RESULT" "guest(tell)"
assert_contains "$RESULT" "host(ask)"
teardown_test_channel

echo "--- history: respects lines limit ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg1" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg2" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg3" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg4" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg5" > /dev/null
RESULT=$(bash "$SCRIPTS/history.sh" "$CHANNEL_PATH" 2)
MSG_COUNT=$(echo "$RESULT" | grep -c '^\[')
assert_eq "$MSG_COUNT" "2"
# Should show the last 2 messages
assert_contains "$RESULT" "msg4"
assert_contains "$RESULT" "msg5"
teardown_test_channel

echo "--- history: shows attachments ---"
setup_test_channel
echo "test" > "$TEST_TMPDIR/test.txt"
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host share "shared file" --attach "$TEST_TMPDIR/test.txt" > /dev/null
RESULT=$(bash "$SCRIPTS/history.sh" "$CHANNEL_PATH")
assert_contains "$RESULT" "[파일]"
assert_contains "$RESULT" "test.txt"
teardown_test_channel

echo "--- history: shows in_reply_to ---"
setup_test_channel
MSG_ID=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host ask "question?")
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "answer" --reply-to "$MSG_ID" > /dev/null
RESULT=$(bash "$SCRIPTS/history.sh" "$CHANNEL_PATH")
assert_contains "$RESULT" "↩"
assert_contains "$RESULT" "$MSG_ID"
teardown_test_channel

echo "--- history: error on missing channel ---"
RESULT=$(bash "$SCRIPTS/history.sh" "/tmp/nonexistent-$$" 2>&1 || true)
assert_contains "$RESULT" "ERROR"

print_results
