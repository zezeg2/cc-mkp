#!/bin/bash
PLUGIN_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPTS="${PLUGIN_ROOT}/skills/messaging/scripts"
TEST_TMPDIR=""

setup_test_channel() {
  TEST_TMPDIR=$(mktemp -d)
  CHANNEL_PATH="${TEST_TMPDIR}/ch-test01"
  mkdir -p "${CHANNEL_PATH}/heartbeat"
  mkdir -p "${CHANNEL_PATH}/shared/files"
  touch "${CHANNEL_PATH}/host.jsonl"
  touch "${CHANNEL_PATH}/guest.jsonl"
  touch "${CHANNEL_PATH}/shared/manifest.jsonl"
  echo "{\"id\":\"ch-test01\",\"status\":\"connected\",\"project_root\":\"${TEST_TMPDIR}\",\"host\":{\"role\":\"test-host\"},\"guest\":{\"role\":\"test-guest\"}}" > "${CHANNEL_PATH}/meta.json"
  date +%s > "${CHANNEL_PATH}/heartbeat/host"
  date +%s > "${CHANNEL_PATH}/heartbeat/guest"
  echo "0" > "${CHANNEL_PATH}/watcher-state-host"
  echo "0" > "${CHANNEL_PATH}/watcher-state-guest"
}

teardown_test_channel() {
  [ -n "$TEST_TMPDIR" ] && rm -rf "$TEST_TMPDIR"
}

PASS=0; FAIL=0
assert_eq() {
  if [ "$1" = "$2" ]; then
    PASS=$((PASS+1))
  else
    FAIL=$((FAIL+1))
    echo "  FAIL: expected '$2', got '$1'"
    echo "  at: ${BASH_SOURCE[1]}:${BASH_LINENO[0]}"
  fi
}

assert_contains() {
  if echo "$1" | grep -qFe "$2"; then
    PASS=$((PASS+1))
  else
    FAIL=$((FAIL+1))
    echo "  FAIL: '$1' does not contain '$2'"
    echo "  at: ${BASH_SOURCE[1]}:${BASH_LINENO[0]}"
  fi
}

assert_file_exists() {
  if [ -f "$1" ]; then
    PASS=$((PASS+1))
  else
    FAIL=$((FAIL+1))
    echo "  FAIL: file '$1' does not exist"
    echo "  at: ${BASH_SOURCE[1]}:${BASH_LINENO[0]}"
  fi
}

assert_not_empty() {
  if [ -n "$1" ]; then
    PASS=$((PASS+1))
  else
    FAIL=$((FAIL+1))
    echo "  FAIL: value is empty"
    echo "  at: ${BASH_SOURCE[1]}:${BASH_LINENO[0]}"
  fi
}

print_results() {
  echo "  Results: ${PASS} passed, ${FAIL} failed"
  return $FAIL
}
