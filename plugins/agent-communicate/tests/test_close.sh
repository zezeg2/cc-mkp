#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- close: host can close channel ---"
setup_test_channel
# project_root is TEST_TMPDIR; archives land at TEST_TMPDIR/.claude/agent-communicate/archives
ARCHIVE_DIR="${TEST_TMPDIR}/.claude/agent-communicate/archives"
RESULT=$(bash "$SCRIPTS/close.sh" "$CHANNEL_PATH" host)
assert_contains "$RESULT" "closed"
# Channel should be deleted
assert_eq "$([ -d "$CHANNEL_PATH" ] && echo exists || echo gone)" "gone"
# Archive should exist
assert_file_exists "$ARCHIVE_DIR/ch-test01/meta.json"
assert_file_exists "$ARCHIVE_DIR/ch-test01/messages.jsonl"
teardown_test_channel

echo "--- close: guest cannot close channel ---"
setup_test_channel
RESULT=$(bash "$SCRIPTS/close.sh" "$CHANNEL_PATH" guest 2>&1 || true)
assert_contains "$RESULT" "Only the host"
# Channel should still exist
assert_eq "$([ -d "$CHANNEL_PATH" ] && echo exists || echo gone)" "exists"
teardown_test_channel

echo "--- close: sends notification before closing ---"
setup_test_channel
ARCHIVE_DIR="${TEST_TMPDIR}/.claude/agent-communicate/archives"
bash "$SCRIPTS/close.sh" "$CHANNEL_PATH" host > /dev/null
# Check archive has the close notification
MSGS=$(cat "$ARCHIVE_DIR/ch-test01/messages.jsonl" 2>/dev/null)
assert_contains "$MSGS" "종료"
teardown_test_channel

echo "--- close: archives messages ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "hello" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "world" > /dev/null
ARCHIVE_DIR="${TEST_TMPDIR}/.claude/agent-communicate/archives"
bash "$SCRIPTS/close.sh" "$CHANNEL_PATH" host > /dev/null
# Archive should have messages (hello + world + close notification)
MSG_COUNT=$(wc -l < "$ARCHIVE_DIR/ch-test01/messages.jsonl" | tr -d ' ')
assert_eq "$([ $MSG_COUNT -ge 3 ] && echo ok)" "ok"
teardown_test_channel

echo "--- close: error on missing channel ---"
RESULT=$(bash "$SCRIPTS/close.sh" "/tmp/nonexistent-$$" host 2>&1 || true)
assert_contains "$RESULT" "ERROR"

print_results
