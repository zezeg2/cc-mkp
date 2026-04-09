#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- notify-watcher: triggers on notification ---"
NOTIFY_FILE=$(mktemp)
> "$NOTIFY_FILE"
(sleep 1 && echo "NEW" > "$NOTIFY_FILE") &
BG_PID=$!
RESULT=$(bash "$SCRIPTS/notify-watcher.sh" "$NOTIFY_FILE" 10)
wait $BG_PID 2>/dev/null
assert_eq "$RESULT" "NEW_MESSAGE"
rm -f "$NOTIFY_FILE"

echo "--- notify-watcher: clears notify file on exit ---"
NOTIFY_FILE=$(mktemp)
> "$NOTIFY_FILE"
(sleep 1 && echo "NEW" > "$NOTIFY_FILE") &
BG_PID=$!
bash "$SCRIPTS/notify-watcher.sh" "$NOTIFY_FILE" 10 > /dev/null
wait $BG_PID 2>/dev/null
CONTENT=$(cat "$NOTIFY_FILE")
assert_eq "$CONTENT" ""
rm -f "$NOTIFY_FILE"

echo "--- notify-watcher: detects pre-existing notification ---"
NOTIFY_FILE=$(mktemp)
echo "NEW" > "$NOTIFY_FILE"
RESULT=$(bash "$SCRIPTS/notify-watcher.sh" "$NOTIFY_FILE" 10)
assert_eq "$RESULT" "NEW_MESSAGE"
rm -f "$NOTIFY_FILE"

echo "--- notify-watcher: timeout returns WATCHER_TIMEOUT ---"
NOTIFY_FILE=$(mktemp)
> "$NOTIFY_FILE"
RESULT=$(bash "$SCRIPTS/notify-watcher.sh" "$NOTIFY_FILE" 2)
assert_eq "$RESULT" "WATCHER_TIMEOUT"
rm -f "$NOTIFY_FILE"

print_results
