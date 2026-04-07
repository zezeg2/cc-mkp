#!/bin/bash
source "$(dirname "$0")/helpers.sh"

TEST_TMPDIR=$(mktemp -d)
trap 'rm -rf "$TEST_TMPDIR"' EXIT

echo "--- notify-watcher: triggers on notification ---"
NOTIFY_FILE="$TEST_TMPDIR/notify-test"
OUTPUT_FILE="$TEST_TMPDIR/output-test"
> "$NOTIFY_FILE"
echo "line1" > "$OUTPUT_FILE"
echo "line2" >> "$OUTPUT_FILE"

# Write notification after 1 second
(sleep 1 && echo "NEW" > "$NOTIFY_FILE") &
BG_PID=$!

RESULT=$(bash "$SCRIPTS/notify-watcher.sh" "$NOTIFY_FILE" "$OUTPUT_FILE" 0)
wait $BG_PID 2>/dev/null
assert_contains "$RESULT" "line1"
assert_contains "$RESULT" "line2"
assert_contains "$RESULT" "PROCESSED_THROUGH: 2"

echo "--- notify-watcher: respects last_processed ---"
NOTIFY_FILE="$TEST_TMPDIR/notify-test2"
OUTPUT_FILE="$TEST_TMPDIR/output-test2"
> "$NOTIFY_FILE"
echo "old" > "$OUTPUT_FILE"
echo "new" >> "$OUTPUT_FILE"

(sleep 1 && echo "NEW" > "$NOTIFY_FILE") &
BG_PID=$!

RESULT=$(bash "$SCRIPTS/notify-watcher.sh" "$NOTIFY_FILE" "$OUTPUT_FILE" 1)
wait $BG_PID 2>/dev/null
assert_contains "$RESULT" "new"
assert_contains "$RESULT" "PROCESSED_THROUGH: 2"
# Should NOT contain "old"
echo "$RESULT" | grep -qFe "old"
assert_eq "$?" "1"

echo "--- notify-watcher: clears notify file ---"
NOTIFY_FILE="$TEST_TMPDIR/notify-test3"
OUTPUT_FILE="$TEST_TMPDIR/output-test3"
> "$NOTIFY_FILE"
echo "data" > "$OUTPUT_FILE"

(sleep 1 && echo "NEW" > "$NOTIFY_FILE") &
BG_PID=$!

bash "$SCRIPTS/notify-watcher.sh" "$NOTIFY_FILE" "$OUTPUT_FILE" 0 > /dev/null
wait $BG_PID 2>/dev/null
# Notify file should be empty after watcher exits
NOTIFY_CONTENT=$(cat "$NOTIFY_FILE")
assert_eq "$NOTIFY_CONTENT" ""

echo "--- notify-watcher: works with continuous listener output format ---"
NOTIFY_FILE="$TEST_TMPDIR/notify-test4"
OUTPUT_FILE="$TEST_TMPDIR/output-test4"
> "$NOTIFY_FILE"
cat > "$OUTPUT_FILE" << 'EOF'
---NEW_MESSAGES---
LINES_READ: 1
DATA:
[{"id":"msg-1","skill":"tell","content":"hello"}]
---END_MESSAGES---
EOF

(sleep 1 && echo "NEW" > "$NOTIFY_FILE") &
BG_PID=$!

RESULT=$(bash "$SCRIPTS/notify-watcher.sh" "$NOTIFY_FILE" "$OUTPUT_FILE" 0)
wait $BG_PID 2>/dev/null
assert_contains "$RESULT" "---NEW_MESSAGES---"
assert_contains "$RESULT" "hello"
assert_contains "$RESULT" "PROCESSED_THROUGH: 5"

print_results
