#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- debate-loop: sends initial message with DEBATE_LOOP ---"
setup_test_channel
# Run debate-loop in background, it will wait for response
# Use background + kill pattern (macOS has no 'timeout' command)
bash "$SCRIPTS/debate-loop.sh" "$CHANNEL_PATH" host "Test topic?" 2 > "$TEST_TMPDIR/debate-output.txt" 2>&1 &
LOOP_PID=$!
sleep 5
kill $LOOP_PID 2>/dev/null || true
wait $LOOP_PID 2>/dev/null || true
RESULT=$(cat "$TEST_TMPDIR/debate-output.txt")
assert_contains "$RESULT" "DEBATE_STARTED"
assert_contains "$RESULT" "MAX_ROUNDS: 2"
# Check the message was sent
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" "DEBATE_LOOP:2"
assert_contains "$MSG" "Test topic?"
teardown_test_channel

echo "--- debate-loop: completes full debate ---"
setup_test_channel
# Start debate-loop in background
bash "$SCRIPTS/debate-loop.sh" "$CHANNEL_PATH" host "Is X good?" 2 > "$TEST_TMPDIR/debate-output2.txt" 2>&1 &
DEBATE_PID=$!
sleep 2

# Simulate partner responses
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest debate "X is great because..." > /dev/null
sleep 4
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest debate "Final point on X" > /dev/null
sleep 4

wait $DEBATE_PID 2>/dev/null
RESULT=$(cat "$TEST_TMPDIR/debate-output2.txt")
assert_contains "$RESULT" "ROUND_1_RECEIVED"
assert_contains "$RESULT" "ROUND_2_RECEIVED"
assert_contains "$RESULT" "DEBATE_COMPLETE"
# Check debate:end was sent
MSGS=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSGS" '"skill":"debate:end"'
teardown_test_channel

print_results
