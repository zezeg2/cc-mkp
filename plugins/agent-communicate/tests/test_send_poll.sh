#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- send+poll: full round trip ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg1" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg2" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg3" > /dev/null
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" host 0)
COUNT=$(echo "$RESULT" | python3 -c "import sys,json; print(len(json.load(sys.stdin)))")
assert_eq "$COUNT" "3"
teardown_test_channel

echo "--- send+poll: partial read ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "a" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "b" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "c" > /dev/null
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" guest 2)
COUNT=$(echo "$RESULT" | python3 -c "import sys,json; print(len(json.load(sys.stdin)))")
assert_eq "$COUNT" "1"
assert_contains "$RESULT" '"content":"c"'
teardown_test_channel

echo "--- send+poll: bidirectional ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host ask "question?" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "answer!" > /dev/null
HOST_MSG=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" host 0)
GUEST_MSG=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" guest 0)
assert_contains "$HOST_MSG" "question?"
assert_contains "$GUEST_MSG" "answer!"
teardown_test_channel

print_results
