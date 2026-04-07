#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- continuous-listener: detects message without exiting ---"
setup_test_channel
# Start continuous listener in background
bash "$SCRIPTS/listener-continuous.sh" "$CHANNEL_PATH" guest host 0 > "$TEST_TMPDIR/listener-output.txt" 2>&1 &
LISTENER_PID=$!
sleep 1

# Send a message
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "first message" > /dev/null
sleep 4  # Wait for poll cycle

# Check output has message
OUTPUT=$(cat "$TEST_TMPDIR/listener-output.txt")
assert_contains "$OUTPUT" "---NEW_MESSAGES---"
assert_contains "$OUTPUT" "first message"

# Send another message — listener should still be running
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "second message" > /dev/null
sleep 4

OUTPUT=$(cat "$TEST_TMPDIR/listener-output.txt")
assert_contains "$OUTPUT" "second message"

# Verify listener is still alive
kill -0 $LISTENER_PID 2>/dev/null
assert_eq "$?" "0"

kill $LISTENER_PID 2>/dev/null
wait $LISTENER_PID 2>/dev/null
teardown_test_channel

echo "--- continuous-listener: CHANNEL_CLOSED on directory deletion ---"
setup_test_channel
bash "$SCRIPTS/listener-continuous.sh" "$CHANNEL_PATH" guest host 0 > "$TEST_TMPDIR/listener-output2.txt" 2>&1 &
LISTENER_PID=$!
sleep 1

rm -rf "$CHANNEL_PATH"
sleep 4

OUTPUT=$(cat "$TEST_TMPDIR/listener-output2.txt")
assert_contains "$OUTPUT" "CHANNEL_CLOSED"

# Listener should have exited
kill -0 $LISTENER_PID 2>/dev/null
STILL_ALIVE=$?
assert_eq "$STILL_ALIVE" "1"
wait $LISTENER_PID 2>/dev/null
teardown_test_channel

echo "--- continuous-listener: handles multiple batches ---"
setup_test_channel
bash "$SCRIPTS/listener-continuous.sh" "$CHANNEL_PATH" host guest 0 > "$TEST_TMPDIR/listener-output3.txt" 2>&1 &
LISTENER_PID=$!
sleep 1

# Send 3 messages in separate poll cycles
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "batch1" > /dev/null
sleep 4
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "batch2" > /dev/null
sleep 4

OUTPUT=$(cat "$TEST_TMPDIR/listener-output3.txt")
# Should have multiple NEW_MESSAGES blocks
BLOCK_COUNT=$(echo "$OUTPUT" | grep -cFe "---NEW_MESSAGES---")
assert_eq "$([ $BLOCK_COUNT -ge 2 ] && echo ok)" "ok"

kill $LISTENER_PID 2>/dev/null
wait $LISTENER_PID 2>/dev/null
teardown_test_channel

echo "--- check-messages: reads new output ---"
setup_test_channel
# Create a fake listener output
cat > "$TEST_TMPDIR/fake-output.txt" << 'FAKE'
---NEW_MESSAGES---
LINES_READ: 1
DATA:
[{"id":"msg-1","skill":"tell","content":"hello"}]
---END_MESSAGES---
---NEW_MESSAGES---
LINES_READ: 2
DATA:
[{"id":"msg-2","skill":"tell","content":"world"}]
---END_MESSAGES---
FAKE

# Read all from beginning
RESULT=$(bash "$SCRIPTS/check-messages.sh" "$TEST_TMPDIR/fake-output.txt" 0)
assert_contains "$RESULT" "hello"
assert_contains "$RESULT" "world"
assert_contains "$RESULT" "PROCESSED_THROUGH: 10"

# Read from line 5 (skip first batch)
RESULT=$(bash "$SCRIPTS/check-messages.sh" "$TEST_TMPDIR/fake-output.txt" 5)
assert_contains "$RESULT" "world"
assert_contains "$RESULT" "PROCESSED_THROUGH: 10"

# Read when nothing new
RESULT=$(bash "$SCRIPTS/check-messages.sh" "$TEST_TMPDIR/fake-output.txt" 10)
assert_contains "$RESULT" "NO_NEW"

teardown_test_channel

print_results
