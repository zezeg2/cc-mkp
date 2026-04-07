#!/bin/bash
# check-messages.sh — Read new messages from a continuous listener's output file
#
# Usage: check-messages.sh <output_file> <last_processed_line>
# Returns: New message batches and status changes since last_processed_line
#          Outputs the new line count as the last line: PROCESSED_THROUGH: <number>
#
# Example:
#   ./check-messages.sh /tmp/listener-output.txt 0

set -euo pipefail

OUTPUT_FILE="$1"
LAST_PROCESSED="${2:-0}"

if [ ! -f "$OUTPUT_FILE" ]; then
  echo "NO_OUTPUT"
  exit 0
fi

TOTAL_LINES=$(wc -l < "$OUTPUT_FILE" | tr -d ' ')

if [ "$TOTAL_LINES" -le "$LAST_PROCESSED" ]; then
  echo "NO_NEW"
  echo "PROCESSED_THROUGH: $LAST_PROCESSED"
  exit 0
fi

# Extract new lines
tail -n +$((LAST_PROCESSED + 1)) "$OUTPUT_FILE"
echo "PROCESSED_THROUGH: $TOTAL_LINES"
