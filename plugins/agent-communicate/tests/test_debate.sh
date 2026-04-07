#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- debate: message with DEBATE_LOOP in content ---"
setup_test_channel
MSG_ID=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host debate "DEBATE_LOOP:3
Should we use JWT or session-based auth?")
assert_not_empty "$MSG_ID"
MSG=$(cat "$CHANNEL_PATH/host.jsonl")
assert_contains "$MSG" '"skill":"debate"'
assert_contains "$MSG" "DEBATE_LOOP:3"
assert_contains "$MSG" "JWT"
teardown_test_channel

echo "--- debate: debate:end message ---"
setup_test_channel
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest "debate:end" "Summary: JWT was chosen for stateless architecture" > /dev/null
MSG=$(cat "$CHANNEL_PATH/guest.jsonl")
assert_contains "$MSG" '"skill":"debate:end"'
assert_contains "$MSG" "Summary"
teardown_test_channel

echo "--- debate: full debate flow simulation ---"
setup_test_channel
# Round 0: Host initiates debate
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host debate "DEBATE_LOOP:3
JWT vs Session auth?" > /dev/null
# Round 1: Guest responds
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest debate "JWT is better for microservices" > /dev/null
# Round 2: Host counter-argues
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host debate "Sessions are simpler for monoliths" > /dev/null
# Round 3: Guest final + end
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest "debate:end" "Final summary: context-dependent choice" > /dev/null

HOST_MSGS=$(wc -l < "$CHANNEL_PATH/host.jsonl" | tr -d ' ')
GUEST_MSGS=$(wc -l < "$CHANNEL_PATH/guest.jsonl" | tr -d ' ')
assert_eq "$HOST_MSGS" "2"
assert_eq "$GUEST_MSGS" "2"

# Verify all messages are valid JSON
while IFS= read -r line; do
  echo "$line" | python3 -m json.tool > /dev/null 2>&1
  assert_eq "$?" "0"
done < "$CHANNEL_PATH/host.jsonl"
while IFS= read -r line; do
  echo "$line" | python3 -m json.tool > /dev/null 2>&1
  assert_eq "$?" "0"
done < "$CHANNEL_PATH/guest.jsonl"

teardown_test_channel

print_results
