#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- bidirectional: TTL decrements each turn ---"
setup_test_channel
# Host starts chat with TTL=3
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "start" --auto --ttl 3 > /dev/null
# Guest auto-replies with TTL=2
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest chat "reply1" --auto --ttl 2 > /dev/null
# Host auto-replies with TTL=1
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "reply2" --auto --ttl 1 > /dev/null
# Verify TTL values
TTL1=$(head -1 "$CHANNEL_PATH/host.jsonl" | python3 -c "import sys,json; print(json.load(sys.stdin)['ttl'])")
TTL2=$(head -1 "$CHANNEL_PATH/guest.jsonl" | python3 -c "import sys,json; print(json.load(sys.stdin)['ttl'])")
TTL3=$(sed -n '2p' "$CHANNEL_PATH/host.jsonl" | python3 -c "import sys,json; print(json.load(sys.stdin)['ttl'])")
assert_eq "$TTL1" "3"
assert_eq "$TTL2" "2"
assert_eq "$TTL3" "1"
teardown_test_channel

echo "--- bidirectional: TTL=0 stops the loop ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "msg" --auto --ttl 1 > /dev/null
# Next would be TTL=0 — should be rejected
RESULT=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest chat "stop" --auto --ttl 0 2>&1 || true)
assert_contains "$RESULT" "TTL exhausted"
teardown_test_channel

echo "--- bidirectional: mix auto and manual ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "auto" --auto --ttl 5 > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "manual" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host chat "auto2" --auto --ttl 4 > /dev/null
# 2 auto messages total, manual not counted
AUTO_COUNT=$(grep -c '"auto":true' "$CHANNEL_PATH/host.jsonl" 2>/dev/null || echo 0)
MANUAL_COUNT=$(grep -c '"auto":false' "$CHANNEL_PATH/guest.jsonl" 2>/dev/null || echo 0)
assert_eq "$AUTO_COUNT" "2"
assert_eq "$MANUAL_COUNT" "1"
teardown_test_channel

echo "--- bidirectional: seq is per-sender ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "h1" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "g1" > /dev/null
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "h2" > /dev/null
H_SEQ=$(sed -n '2p' "$CHANNEL_PATH/host.jsonl" | python3 -c "import sys,json; print(json.load(sys.stdin)['seq'])")
G_SEQ=$(head -1 "$CHANNEL_PATH/guest.jsonl" | python3 -c "import sys,json; print(json.load(sys.stdin)['seq'])")
assert_eq "$H_SEQ" "1"
assert_eq "$G_SEQ" "0"
teardown_test_channel

print_results
