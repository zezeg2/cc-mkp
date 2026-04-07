#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- heartbeat: updates host timestamp ---"
setup_test_channel
bash "$SCRIPTS/heartbeat.sh" "$CHANNEL_PATH" host
HB=$(cat "$CHANNEL_PATH/heartbeat/host")
NOW=$(date +%s)
DIFF=$((NOW - HB))
assert_eq "$([ $DIFF -le 2 ] && echo ok)" "ok"
teardown_test_channel

echo "--- heartbeat: updates guest timestamp ---"
setup_test_channel
bash "$SCRIPTS/heartbeat.sh" "$CHANNEL_PATH" guest
assert_file_exists "$CHANNEL_PATH/heartbeat/guest"
teardown_test_channel

echo "--- heartbeat: CHANNEL_CLOSED when missing ---"
RESULT=$(bash "$SCRIPTS/heartbeat.sh" "/tmp/nonexistent-channel-$$" host)
assert_eq "$RESULT" "CHANNEL_CLOSED"

print_results
