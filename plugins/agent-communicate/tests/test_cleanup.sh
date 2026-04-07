#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "--- cleanup: removes expired channel ---"
TMPROOT=$(mktemp -d)
CH="${TMPROOT}/ch-expired"
mkdir -p "$CH/heartbeat"
echo "1000000000" > "$CH/heartbeat/host"
echo "1000000000" > "$CH/heartbeat/guest"
bash "$SCRIPTS/cleanup.sh" "$TMPROOT"
assert_eq "$([ -d "$CH" ] && echo exists || echo gone)" "gone"
rm -rf "$TMPROOT"

echo "--- cleanup: keeps fresh channel ---"
TMPROOT=$(mktemp -d)
CH="${TMPROOT}/ch-fresh"
mkdir -p "$CH/heartbeat"
date +%s > "$CH/heartbeat/host"
date +%s > "$CH/heartbeat/guest"
bash "$SCRIPTS/cleanup.sh" "$TMPROOT"
assert_eq "$([ -d "$CH" ] && echo exists || echo gone)" "exists"
rm -rf "$TMPROOT"

echo "--- cleanup: keeps if one heartbeat fresh ---"
TMPROOT=$(mktemp -d)
CH="${TMPROOT}/ch-partial"
mkdir -p "$CH/heartbeat"
echo "1000000000" > "$CH/heartbeat/host"
date +%s > "$CH/heartbeat/guest"
bash "$SCRIPTS/cleanup.sh" "$TMPROOT"
assert_eq "$([ -d "$CH" ] && echo exists || echo gone)" "exists"
rm -rf "$TMPROOT"

echo "--- cleanup: no-op on empty dir ---"
TMPROOT=$(mktemp -d)
bash "$SCRIPTS/cleanup.sh" "$TMPROOT"
assert_eq "$?" "0"
rm -rf "$TMPROOT"

echo "--- cleanup: no-op on missing dir ---"
bash "$SCRIPTS/cleanup.sh" "/tmp/nonexistent-$$"
assert_eq "$?" "0"

print_results
