#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- archive: creates archive directory and files ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "hello" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "world" > /dev/null
ARCHIVE_ROOT="$TEST_TMPDIR/archives"
RESULT=$(bash "$SCRIPTS/archive.sh" "$CHANNEL_PATH" "$ARCHIVE_ROOT")
assert_contains "$RESULT" "Archived 2 messages"
assert_file_exists "$ARCHIVE_ROOT/ch-test01/meta.json"
assert_file_exists "$ARCHIVE_ROOT/ch-test01/messages.jsonl"
teardown_test_channel

echo "--- archive: messages.jsonl has role field and is sorted ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "first" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "second" > /dev/null
ARCHIVE_ROOT="$TEST_TMPDIR/archives"
bash "$SCRIPTS/archive.sh" "$CHANNEL_PATH" "$ARCHIVE_ROOT" > /dev/null
MSGS=$(cat "$ARCHIVE_ROOT/ch-test01/messages.jsonl")
assert_contains "$MSGS" '"role": "host"'
assert_contains "$MSGS" '"role": "guest"'
# Check count
MSG_COUNT=$(wc -l < "$ARCHIVE_ROOT/ch-test01/messages.jsonl" | tr -d ' ')
assert_eq "$MSG_COUNT" "2"
teardown_test_channel

echo "--- archive: meta.json includes closed_at and archived status ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "test" > /dev/null
ARCHIVE_ROOT="$TEST_TMPDIR/archives"
bash "$SCRIPTS/archive.sh" "$CHANNEL_PATH" "$ARCHIVE_ROOT" > /dev/null
META=$(cat "$ARCHIVE_ROOT/ch-test01/meta.json")
assert_contains "$META" '"status": "archived"'
assert_contains "$META" '"closed_at"'
assert_contains "$META" '"message_count": 1'
teardown_test_channel

echo "--- archive: includes shared_files manifest ---"
setup_test_channel
echo "test content" > "$TEST_TMPDIR/doc.txt"
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host share "doc" --attach "$TEST_TMPDIR/doc.txt" > /dev/null
ARCHIVE_ROOT="$TEST_TMPDIR/archives"
bash "$SCRIPTS/archive.sh" "$CHANNEL_PATH" "$ARCHIVE_ROOT" > /dev/null
META=$(cat "$ARCHIVE_ROOT/ch-test01/meta.json")
assert_contains "$META" '"shared_files"'
assert_contains "$META" "doc.txt"
# Verify actual file was copied
SHARED_FILES=$(ls "$ARCHIVE_ROOT/ch-test01/shared/files/" 2>/dev/null)
assert_not_empty "$SHARED_FILES"
SHARED_CONTENT=$(cat "$ARCHIVE_ROOT/ch-test01/shared/files/"*doc.txt 2>/dev/null)
assert_eq "$SHARED_CONTENT" "test content"
teardown_test_channel

echo "--- archive: handles empty channel ---"
setup_test_channel
ARCHIVE_ROOT="$TEST_TMPDIR/archives"
RESULT=$(bash "$SCRIPTS/archive.sh" "$CHANNEL_PATH" "$ARCHIVE_ROOT")
assert_contains "$RESULT" "Archived 0 messages"
assert_file_exists "$ARCHIVE_ROOT/ch-test01/messages.jsonl"
teardown_test_channel

echo "--- archive: error on missing channel ---"
RESULT=$(bash "$SCRIPTS/archive.sh" "/tmp/nonexistent-$$" "/tmp/archive-$$" 2>&1 || true)
assert_contains "$RESULT" "ERROR"

print_results
