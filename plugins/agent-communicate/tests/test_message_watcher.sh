#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- message-watcher: catch-up detects existing messages ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "waiting message" > /dev/null
echo "0" > "$CHANNEL_PATH/watcher-state-host"
# Watcher should immediately detect (catch-up) without sleeping
RESULT=$(bash "$SCRIPTS/message-watcher.sh" "$CHANNEL_PATH" guest host 2>/dev/null)
assert_eq "$RESULT" "NEW_MESSAGE"
teardown_test_channel

echo "--- message-watcher: no messages returns nothing until new ---"
setup_test_channel
echo "0" > "$CHANNEL_PATH/watcher-state-host"
# Start watcher in background capturing output
bash "$SCRIPTS/message-watcher.sh" "$CHANNEL_PATH" host host > /tmp/mw_out2_$$.txt 2>/dev/null &
MW_PID=$!
# Send message after 2 seconds
sleep 2
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "delayed" > /dev/null
# Wait for watcher to detect (poll interval is 3s, so wait 5 total)
sleep 5
kill $MW_PID 2>/dev/null
wait $MW_PID 2>/dev/null
RESULT=$(cat /tmp/mw_out2_$$.txt 2>/dev/null)
rm -f /tmp/mw_out2_$$.txt
assert_eq "$RESULT" "NEW_MESSAGE"
teardown_test_channel

echo "--- message-watcher: CHANNEL_CLOSED on missing dir ---"
RESULT=$(bash "$SCRIPTS/message-watcher.sh" "/tmp/nonexistent-$$" host host 2>/dev/null)
assert_eq "$RESULT" "CHANNEL_CLOSED"

echo "--- message-watcher: CHANNEL_CLOSED on dir deletion ---"
setup_test_channel
echo "0" > "$CHANNEL_PATH/watcher-state-host"
bash "$SCRIPTS/message-watcher.sh" "$CHANNEL_PATH" guest host > /tmp/mw_out3_$$.txt 2>/dev/null &
MW_PID=$!
sleep 2
rm -rf "$CHANNEL_PATH"
# Wait for watcher to detect deletion (poll interval 3s)
sleep 5
kill $MW_PID 2>/dev/null
wait $MW_PID 2>/dev/null
RESULT=$(cat /tmp/mw_out3_$$.txt 2>/dev/null)
rm -f /tmp/mw_out3_$$.txt
assert_eq "$RESULT" "CHANNEL_CLOSED"
teardown_test_channel

echo "--- message-watcher: respects watcher-state offset ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "old1" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "old2" > /dev/null
echo "2" > "$CHANNEL_PATH/watcher-state-host"
# No new messages beyond offset 2, start watcher
bash "$SCRIPTS/message-watcher.sh" "$CHANNEL_PATH" host host > /tmp/mw_out4_$$.txt 2>/dev/null &
MW_PID=$!
# Send new message after 2 seconds
sleep 2
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "new" > /dev/null
# Wait for watcher to detect (poll interval 3s)
sleep 5
kill $MW_PID 2>/dev/null
wait $MW_PID 2>/dev/null
RESULT=$(cat /tmp/mw_out4_$$.txt 2>/dev/null)
rm -f /tmp/mw_out4_$$.txt
assert_eq "$RESULT" "NEW_MESSAGE"
teardown_test_channel

print_results
