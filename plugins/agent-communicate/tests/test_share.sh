#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- share: file copied to shared/files/ ---"
setup_test_channel
# Create a test file to share
echo "export interface User { id: number; name: string; }" > "$TEST_TMPDIR/user-type.ts"
MSG_ID=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host share "User type definition" --attach "$TEST_TMPDIR/user-type.ts")
assert_not_empty "$MSG_ID"
# Check file was copied
SHARED_FILES=$(ls "$CHANNEL_PATH/shared/files/" 2>/dev/null)
assert_not_empty "$SHARED_FILES"
# Check manifest.jsonl has entry
MANIFEST=$(cat "$CHANNEL_PATH/shared/manifest.jsonl")
assert_contains "$MANIFEST" "user-type.ts"
assert_contains "$MANIFEST" '"from":"host"'
# Check message has attachment
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"skill":"share"'
assert_contains "$MSG" "user-type.ts"
teardown_test_channel

echo "--- share: shared file content preserved ---"
setup_test_channel
echo "original content here" > "$TEST_TMPDIR/test.txt"
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest share "test file" --attach "$TEST_TMPDIR/test.txt" > /dev/null
# Read the shared file
SHARED_FILE=$(ls "$CHANNEL_PATH/shared/files/"*.txt 2>/dev/null | head -1)
CONTENT=$(cat "$SHARED_FILE")
assert_eq "$CONTENT" "original content here"
teardown_test_channel

echo "--- share: file size limit enforced ---"
setup_test_channel
# Create a file > 10MB
dd if=/dev/zero of="$TEST_TMPDIR/big.bin" bs=1048576 count=11 2>/dev/null
RESULT=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host share "big file" --attach "$TEST_TMPDIR/big.bin" 2>&1 || true)
assert_contains "$RESULT" "10MB"
teardown_test_channel

echo "--- share: multiple files in one channel ---"
setup_test_channel
echo "file1" > "$TEST_TMPDIR/a.txt"
echo "file2" > "$TEST_TMPDIR/b.txt"
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host share "first" --attach "$TEST_TMPDIR/a.txt" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host share "second" --attach "$TEST_TMPDIR/b.txt" > /dev/null
MANIFEST_LINES=$(wc -l < "$CHANNEL_PATH/shared/manifest.jsonl" | tr -d ' ')
assert_eq "$MANIFEST_LINES" "2"
FILE_COUNT=$(ls "$CHANNEL_PATH/shared/files/" | wc -l | tr -d ' ')
assert_eq "$FILE_COUNT" "2"
teardown_test_channel

echo "--- share: poll returns attachment info ---"
setup_test_channel
echo "shared content" > "$TEST_TMPDIR/shared.md"
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host share "doc" --attach "$TEST_TMPDIR/shared.md" > /dev/null
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" host 0)
assert_contains "$RESULT" '"skill":"share"'
assert_contains "$RESULT" "file_id"
assert_contains "$RESULT" "shared.md"
teardown_test_channel

print_results
