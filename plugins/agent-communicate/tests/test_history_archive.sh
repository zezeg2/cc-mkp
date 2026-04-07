#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- history --list: shows archived channels ---"
ARCHIVE_ROOT=$(mktemp -d)
CH_DIR="$ARCHIVE_ROOT/ch-listed1"
mkdir -p "$CH_DIR"
echo '{"id":"ch-listed1","created_at":"2026-04-07T10:00:00Z","closed_at":"2026-04-07T11:00:00Z","host":{"role":"backend"},"guest":{"role":"frontend"},"status":"archived","message_count":5}' > "$CH_DIR/meta.json"
touch "$CH_DIR/messages.jsonl"
RESULT=$(bash "$SCRIPTS/history.sh" --list "$ARCHIVE_ROOT")
assert_contains "$RESULT" "ch-listed1"
assert_contains "$RESULT" "backend"
assert_contains "$RESULT" "frontend"
assert_contains "$RESULT" "5 msgs"
rm -rf "$ARCHIVE_ROOT"

echo "--- history --list: handles no archives ---"
EMPTY_ROOT=$(mktemp -d)
RESULT=$(bash "$SCRIPTS/history.sh" --list "$EMPTY_ROOT")
assert_contains "$RESULT" "No archived channels"
rm -rf "$EMPTY_ROOT"

echo "--- history --list: handles missing directory ---"
RESULT=$(bash "$SCRIPTS/history.sh" --list "/tmp/nonexistent-$$")
assert_contains "$RESULT" "No archived channels"

echo "--- history --archive: shows messages ---"
ARCHIVE_ROOT=$(mktemp -d)
CH_DIR="$ARCHIVE_ROOT/ch-arch1"
mkdir -p "$CH_DIR"
echo '{"timestamp":"2026-04-07T10:00:01Z","role":"host","skill":"tell","content":"hello","in_reply_to":null,"attachments":[]}' > "$CH_DIR/messages.jsonl"
echo '{"timestamp":"2026-04-07T10:00:02Z","role":"guest","skill":"tell","content":"world","in_reply_to":null,"attachments":[]}' >> "$CH_DIR/messages.jsonl"
RESULT=$(bash "$SCRIPTS/history.sh" --archive "$CH_DIR")
assert_contains "$RESULT" "host(tell)"
assert_contains "$RESULT" "guest(tell)"
assert_contains "$RESULT" "hello"
rm -rf "$ARCHIVE_ROOT"

echo "--- history --archive: respects lines limit ---"
ARCHIVE_ROOT=$(mktemp -d)
CH_DIR="$ARCHIVE_ROOT/ch-arch2"
mkdir -p "$CH_DIR"
for i in 1 2 3 4 5; do
  echo "{\"timestamp\":\"2026-04-07T10:00:0${i}Z\",\"role\":\"host\",\"skill\":\"tell\",\"content\":\"msg${i}\",\"in_reply_to\":null,\"attachments\":[]}" >> "$CH_DIR/messages.jsonl"
done
RESULT=$(bash "$SCRIPTS/history.sh" --archive "$CH_DIR" 2)
MSG_COUNT=$(echo "$RESULT" | grep -c '^\[')
assert_eq "$MSG_COUNT" "2"
assert_contains "$RESULT" "msg4"
assert_contains "$RESULT" "msg5"
rm -rf "$ARCHIVE_ROOT"

echo "--- history --archive: error on missing archive ---"
RESULT=$(bash "$SCRIPTS/history.sh" --archive "/tmp/nonexistent-$$" 2>&1 || true)
assert_contains "$RESULT" "ERROR"

echo "--- history: existing mode unchanged (regression) ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "regression test" > /dev/null
RESULT=$(bash "$SCRIPTS/history.sh" "$CHANNEL_PATH")
assert_contains "$RESULT" "host(tell)"
assert_contains "$RESULT" "regression test"
teardown_test_channel

print_results
