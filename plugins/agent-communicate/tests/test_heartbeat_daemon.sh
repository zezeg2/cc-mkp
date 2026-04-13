#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- heartbeat-daemon: updates heartbeat ---"
setup_test_channel
echo "0" > "$CHANNEL_PATH/heartbeat/host"
bash "$SCRIPTS/heartbeat-daemon.sh" "$CHANNEL_PATH" host &
DAEMON_PID=$!
sleep 35  # Wait for at least one heartbeat cycle
HB=$(cat "$CHANNEL_PATH/heartbeat/host")
NOW=$(date +%s)
DIFF=$((NOW - HB))
assert_eq "$([ $DIFF -le 35 ] && echo ok)" "ok"
kill $DAEMON_PID 2>/dev/null
wait $DAEMON_PID 2>/dev/null
teardown_test_channel

echo "--- heartbeat-daemon: CHANNEL_CLOSED on dir deletion ---"
setup_test_channel
bash "$SCRIPTS/heartbeat-daemon.sh" "$CHANNEL_PATH" host > /tmp/hbd_out_$$.txt 2>&1 &
DAEMON_PID=$!
sleep 2
rm -rf "$CHANNEL_PATH"
sleep 35
RESULT=$(cat /tmp/hbd_out_$$.txt 2>/dev/null)
rm -f /tmp/hbd_out_$$.txt
assert_eq "$RESULT" "CHANNEL_CLOSED"
kill $DAEMON_PID 2>/dev/null
wait $DAEMON_PID 2>/dev/null
teardown_test_channel

print_results
