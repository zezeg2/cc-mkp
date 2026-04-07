#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- send flags: seq auto-increments ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg1" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg2" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "msg3" > /dev/null
# Check seq values: 0, 1, 2
SEQ1=$(head -1 "$CHANNEL_PATH/host.jsonl" | python3 -c "import sys,json; print(json.load(sys.stdin)['seq'])")
SEQ2=$(sed -n '2p' "$CHANNEL_PATH/host.jsonl" | python3 -c "import sys,json; print(json.load(sys.stdin)['seq'])")
SEQ3=$(sed -n '3p' "$CHANNEL_PATH/host.jsonl" | python3 -c "import sys,json; print(json.load(sys.stdin)['seq'])")
assert_eq "$SEQ1" "0"
assert_eq "$SEQ2" "1"
assert_eq "$SEQ3" "2"
teardown_test_channel

echo "--- send flags: --auto sets auto field ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "hello" --auto > /dev/null
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"auto":true'
teardown_test_channel

echo "--- send flags: default auto=false ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "hello" > /dev/null
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"auto":false'
teardown_test_channel

echo "--- send flags: --ttl sets ttl field ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "hello" --auto --ttl 5 > /dev/null
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"ttl":5'
teardown_test_channel

echo "--- send flags: --auto without --ttl defaults to 10 ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "hello" --auto > /dev/null
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"ttl":10'
teardown_test_channel

echo "--- send flags: no auto means ttl is null ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "hello" > /dev/null
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"ttl":null'
teardown_test_channel

echo "--- send flags: --reply-to sets in_reply_to ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "reply" --reply-to msg-original > /dev/null
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"in_reply_to":"msg-original"'
teardown_test_channel

echo "--- send flags: --attach works ---"
setup_test_channel
echo "test" > "$TEST_TMPDIR/flag-test.txt"
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host share "file" --attach "$TEST_TMPDIR/flag-test.txt" > /dev/null
SHARED=$(ls "$CHANNEL_PATH/shared/files/" 2>/dev/null)
assert_not_empty "$SHARED"
teardown_test_channel

echo "--- send flags: combined flags ---"
setup_test_channel
echo "combo" > "$TEST_TMPDIR/combo.txt"
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host review "review this" --reply-to msg-prev --auto --ttl 3 --attach "$TEST_TMPDIR/combo.txt" > /dev/null
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"auto":true'
assert_contains "$MSG" '"ttl":3'
assert_contains "$MSG" '"in_reply_to":"msg-prev"'
assert_contains "$MSG" '"skill":"review"'
SHARED=$(ls "$CHANNEL_PATH/shared/files/" 2>/dev/null)
assert_not_empty "$SHARED"
teardown_test_channel

print_results
