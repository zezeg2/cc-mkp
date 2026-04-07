#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- poll interval: listener-continuous uses env var ---"
assert_contains "$(cat "$SCRIPTS/listener-continuous.sh")" "AGENT_COMM_POLL_INTERVAL"

echo "--- poll interval: listener-continuous uses env var (verified) ---"
assert_contains "$(cat "$SCRIPTS/listener-continuous.sh")" "AGENT_COMM_POLL_INTERVAL"

print_results
