#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
TOTAL_PASS=0; TOTAL_FAIL=0
for test_file in test_*.sh; do
  echo "=== ${test_file} ==="
  if bash "$test_file"; then
    TOTAL_PASS=$((TOTAL_PASS+1))
  else
    TOTAL_FAIL=$((TOTAL_FAIL+1))
  fi
  echo
done
echo "=== SUMMARY ==="
echo "Test files: $((TOTAL_PASS+TOTAL_FAIL)) | Passed: ${TOTAL_PASS} | Failed: ${TOTAL_FAIL}"
exit $TOTAL_FAIL
