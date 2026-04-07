#!/bin/bash
# send.sh — Send a message through a channel
#
# Usage: send.sh <channel_path> <sender: host|guest> <skill> <content> [in_reply_to] [attachment_paths...]
#
# Examples:
#   ./send.sh <path> host ask "Send me the API spec"
#   ./send.sh <path> guest tell "Done" msg-001
#   ./send.sh <path> host share "Type definition" "" ./src/types/user.ts

set -euo pipefail

CHANNEL_PATH="$1"
SENDER="$2"       # "host" or "guest"
SKILL="$3"

# Validate skill
VALID_SKILLS="ask tell chat chat:end share review delegate debate debate:end"
SKILL_VALID=false
for valid in $VALID_SKILLS; do
  if [ "$SKILL" = "$valid" ]; then
    SKILL_VALID=true
    break
  fi
done
if [ "$SKILL_VALID" = false ]; then
  echo "ERROR: Invalid skill '$SKILL'. Valid: $VALID_SKILLS"
  exit 1
fi

# Atomic append helper (uses flock if available)
append_with_lock() {
  local file="$1"
  local content="$2"
  if command -v flock &> /dev/null; then
    (
      flock -x 200
      echo "$content" >> "$file"
    ) 200>"${file}.lock"
  else
    echo "$content" >> "$file"
  fi
}

CONTENT="$4"
IN_REPLY_TO="${5:-}"
shift 5 2>/dev/null || shift $#

# Remaining args are attachment file paths
set +u
ATTACHMENT_PATHS=("$@")
set -u

# Check channel exists
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "ERROR: Channel not found"
  exit 1
fi

# Generate message ID
MSG_ID="msg-$(date +%s)-$(head -c 4 /dev/urandom | xxd -p)"
TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# Escape content for JSON
ESCAPED_CONTENT=$(echo "$CONTENT" | python3 -c "import sys,json; print(json.dumps(sys.stdin.read().strip()))")

# Process attachments
ATTACHMENTS_JSON="[]"
if [ ${#ATTACHMENT_PATHS[@]} -gt 0 ]; then
  ATTACHMENTS_JSON="["
  FIRST=true
  for filepath in "${ATTACHMENT_PATHS[@]}"; do
    # Skip empty strings and non-path arguments
    [ -z "$filepath" ] && continue
    [[ "$filepath" != /* && "$filepath" != ./* && "$filepath" != ../* && "$filepath" != ~/* ]] && continue

    if [ ! -f "$filepath" ]; then
      echo "WARNING: File not found: $filepath"
      continue
    fi

    # Check file size (10MB limit)
    FILE_SIZE=$(stat -f%z "$filepath" 2>/dev/null || stat -c%s "$filepath" 2>/dev/null)
    if [ "$FILE_SIZE" -gt 10485760 ]; then
      echo "ERROR: File exceeds 10MB limit: $filepath"
      exit 1
    fi

    # Check total channel storage (50MB limit)
    if [ -d "${CHANNEL_PATH}/shared/files" ]; then
      TOTAL_SIZE=$(du -sk "${CHANNEL_PATH}/shared/files" 2>/dev/null | cut -f1)
      TOTAL_SIZE_BYTES=$((TOTAL_SIZE * 1024))
      if [ $((TOTAL_SIZE_BYTES + FILE_SIZE)) -gt 52428800 ]; then
        echo "ERROR: Channel storage limit exceeded (max 50MB)"
        exit 1
      fi
    fi

    FILENAME=$(basename "$filepath")
    FILE_ID="f-$(date +%s)-$(head -c 4 /dev/urandom | xxd -p)"
    MIME=$(file --mime-type -b "$filepath")

    # Copy to shared storage
    cp "$filepath" "${CHANNEL_PATH}/shared/files/${FILE_ID}_${FILENAME}"

    # Append to manifest
    append_with_lock "${CHANNEL_PATH}/shared/manifest.jsonl" \
      "{\"id\":\"${FILE_ID}\",\"filename\":\"${FILENAME}\",\"from\":\"${SENDER}\",\"timestamp\":\"${TIMESTAMP}\",\"description\":${ESCAPED_CONTENT},\"mime\":\"${MIME}\",\"size\":${FILE_SIZE}}"

    if [ "$FIRST" = true ]; then
      FIRST=false
    else
      ATTACHMENTS_JSON+=","
    fi
    ATTACHMENTS_JSON+="{\"file_id\":\"${FILE_ID}\",\"filename\":\"${FILENAME}\"}"
  done
  ATTACHMENTS_JSON+="]"
fi

# Build in_reply_to field
REPLY_FIELD="null"
if [ -n "$IN_REPLY_TO" ]; then
  REPLY_FIELD="\"${IN_REPLY_TO}\""
fi

# Build and append message
MESSAGE="{\"id\":\"${MSG_ID}\",\"timestamp\":\"${TIMESTAMP}\",\"skill\":\"${SKILL}\",\"content\":${ESCAPED_CONTENT},\"in_reply_to\":${REPLY_FIELD},\"attachments\":${ATTACHMENTS_JSON}}"

append_with_lock "${CHANNEL_PATH}/${SENDER}.jsonl" "$MESSAGE"

echo "$MSG_ID"
