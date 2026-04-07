#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- python3 check: scripts have python3 check ---"
assert_contains "$(cat "$SCRIPTS/listener-continuous.sh")" "command -v python3"
assert_contains "$(cat "$SCRIPTS/archive.sh")" "command -v python3"
assert_contains "$(cat "$SCRIPTS/history.sh")" "command -v python3"

print_results
