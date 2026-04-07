#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- chain: --chain-id and --chain-step in message ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host review "review this code" --chain-id chain-abc --chain-step 0 > /dev/null
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"chain":'
assert_contains "$MSG" '"id":"chain-abc"'
assert_contains "$MSG" '"step":0'
teardown_test_channel

echo "--- chain: no chain fields when not specified ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host tell "no chain" > /dev/null
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"chain":null'
teardown_test_channel

echo "--- chain: chain with auto and ttl ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host delegate "fix the bug" --auto --ttl 5 --chain-id chain-xyz --chain-step 1 > /dev/null
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"auto":true'
assert_contains "$MSG" '"ttl":5'
assert_contains "$MSG" '"chain":'
assert_contains "$MSG" '"id":"chain-xyz"'
teardown_test_channel

print_results
