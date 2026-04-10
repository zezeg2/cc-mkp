#!/bin/bash
# send.sh — Send a message through a channel
#
# Usage: send.sh <channel_path> <sender: host|guest> <skill> <content> [flags...]
#
# Flags:
#   --reply-to <msg_id>   Set in_reply_to field
#   --auto                Mark message as auto-generated
#   --ttl <n>             Set TTL (requires --auto)
#   --attach <filepath>   Attach a file (repeatable)
#   --chain-id <id>       Set chain identifier
#   --chain-step <n>      Set chain step number
#
# Examples:
#   ./send.sh <path> host ask "Send me the API spec"
#   ./send.sh <path> guest tell "Done" --reply-to msg-001
#   ./send.sh <path> host share "Type definition" --attach ./src/types/user.ts

set -euo pipefail

# Check python3 availability
if ! command -v python3 &> /dev/null; then
  echo "ERROR: python3 is required but not found" >&2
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

# Parse arguments — supports three calling conventions:
#   1. Positional:    send.sh <path> <sender> <skill> "content" [--flags...]
#   2. Mixed:         send.sh <path> <sender> <skill> --content "content" [--flags...]
#   3. All flags:     send.sh --channel <path> --sender host --skill chat --content "text" [--flags...]
#
# Detection: if $1 starts with "--", parse everything as flags.
#            Otherwise, first 3 are positional, rest are flags.

CHANNEL_PATH=""
SENDER=""
SKILL=""
CONTENT=""
IN_REPLY_TO=""
AUTO=false
TTL=""
ATTACHMENT_PATHS=()
CHAIN_ID=""
CHAIN_STEP=""

if [[ "${1:-}" == --* ]]; then
  # All flags mode
  :
else
  # First 3 positional
  CHANNEL_PATH="$1"
  SENDER="$2"
  SKILL="$3"
  shift 3
  # If $1 (was $4) is not a flag, treat as content
  if [ $# -gt 0 ] && [[ "$1" != --* ]]; then
    CONTENT="$1"
    shift
  fi
fi

# Parse remaining flags
while [ $# -gt 0 ]; do
  case "$1" in
    --channel)    CHANNEL_PATH="$2"; shift 2 ;;
    --sender)     SENDER="$2"; shift 2 ;;
    --skill)      SKILL="$2"; shift 2 ;;
    --content)    CONTENT="$2"; shift 2 ;;
    --reply-to)   IN_REPLY_TO="$2"; shift 2 ;;
    --auto)       AUTO=true; shift ;;
    --ttl)        TTL="$2"; shift 2 ;;
    --attach)     ATTACHMENT_PATHS+=("$2"); shift 2 ;;
    --chain-id)   CHAIN_ID="$2"; shift 2 ;;
    --chain-step) CHAIN_STEP="$2"; shift 2 ;;
    *)            shift ;;
  esac
done

# Validate required fields
if [ -z "$CHANNEL_PATH" ]; then
  echo "ERROR: Channel path required (positional arg 1 or --channel)"
  exit 1
fi
if [ -z "$SENDER" ]; then
  echo "ERROR: Sender required (positional arg 2 or --sender)"
  exit 1
fi
if [ -z "$SKILL" ]; then
  echo "ERROR: Skill required (positional arg 3 or --skill)"
  exit 1
fi
if [ -z "$CONTENT" ]; then
  echo "ERROR: Content required (positional arg 4 or --content)"
  exit 1
fi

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

# Check channel exists
if [ ! -d "$CHANNEL_PATH" ]; then
  echo "ERROR: Channel not found"
  exit 1
fi

# Auto-calculate seq
SEQ=$(wc -l < "${CHANNEL_PATH}/${SENDER}.jsonl" 2>/dev/null | tr -d ' ')
[ -z "$SEQ" ] && SEQ=0

# TTL and auto validation
if [ "$AUTO" = true ]; then
  # Default TTL if not specified
  [ -z "$TTL" ] && TTL=10

  # Reject TTL=0
  if [ "$TTL" = "0" ]; then
    echo "ERROR: TTL exhausted (0)"
    exit 1
  fi

  # Hard ceiling: max auto messages per channel (default 50, configurable via AGENT_COMM_MAX_AUTO)
  AUTO_COUNT=0
  for f in "$CHANNEL_PATH/host.jsonl" "$CHANNEL_PATH/guest.jsonl"; do
    if [ -f "$f" ]; then
      FILE_AUTO=$(grep -c '"auto":true' "$f" 2>/dev/null) || FILE_AUTO=0
      AUTO_COUNT=$((AUTO_COUNT + FILE_AUTO))
    fi
  done
  MAX_AUTO="${AGENT_COMM_MAX_AUTO:-50}"
  if [ "$AUTO_COUNT" -ge "$MAX_AUTO" ]; then
    echo "ERROR: Auto message ceiling reached (${MAX_AUTO} per channel)"
    exit 1
  fi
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

# Build auto and ttl JSON values
AUTO_JSON="false"
[ "$AUTO" = true ] && AUTO_JSON="true"
TTL_JSON="null"
[ -n "$TTL" ] && TTL_JSON="$TTL"

# Build chain JSON value
CHAIN_JSON="null"
if [ -n "$CHAIN_ID" ]; then
  CHAIN_JSON="{\"id\":\"${CHAIN_ID}\",\"step\":${CHAIN_STEP:-0}}"
fi

# Build and append message
MESSAGE="{\"id\":\"${MSG_ID}\",\"seq\":${SEQ},\"timestamp\":\"${TIMESTAMP}\",\"skill\":\"${SKILL}\",\"content\":${ESCAPED_CONTENT},\"in_reply_to\":${REPLY_FIELD},\"auto\":${AUTO_JSON},\"ttl\":${TTL_JSON},\"chain\":${CHAIN_JSON},\"attachments\":${ATTACHMENTS_JSON}}"

append_with_lock "${CHANNEL_PATH}/${SENDER}.jsonl" "$MESSAGE"

echo "$MSG_ID"
