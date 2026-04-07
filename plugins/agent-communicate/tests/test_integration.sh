#!/bin/bash
source "$(dirname "$0")/helpers.sh"

echo "=== Full lifecycle integration test ==="

# 1. Setup — simulate /open
CHANNELS_ROOT=$(mktemp -d)
CHANNEL_ID="ch-integ1"
CHANNEL_PATH="${CHANNELS_ROOT}/${CHANNEL_ID}"
mkdir -p "${CHANNEL_PATH}/heartbeat" "${CHANNEL_PATH}/shared/files"
touch "${CHANNEL_PATH}/host.jsonl" "${CHANNEL_PATH}/guest.jsonl" "${CHANNEL_PATH}/shared/manifest.jsonl"
echo "{\"id\":\"${CHANNEL_ID}\",\"status\":\"open\",\"host\":{\"role\":\"backend\"},\"guest\":null}" > "${CHANNEL_PATH}/meta.json"
date +%s > "${CHANNEL_PATH}/heartbeat/host"

echo "--- 1. Channel created ---"
assert_file_exists "${CHANNEL_PATH}/meta.json"

# 2. Simulate /enter
python3 -c "
import json
with open('${CHANNEL_PATH}/meta.json') as f: d=json.load(f)
d['guest']={'role':'frontend'}
d['status']='connected'
with open('${CHANNEL_PATH}/meta.json','w') as f: json.dump(d,f,separators=(',',':'))
"
date +%s > "${CHANNEL_PATH}/heartbeat/guest"

echo "--- 2. Guest joined ---"
assert_contains "$(cat "${CHANNEL_PATH}/meta.json")" '"status":"connected"'

# 3. Guest sends tell
MSG_ID=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "Connected")
echo "--- 3. Guest sent tell (${MSG_ID}) ---"
assert_not_empty "$MSG_ID"

# 4. Host polls, receives message
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" guest 0)
echo "--- 4. Host polls guest.jsonl ---"
assert_contains "$RESULT" "Connected"

# 5. Host sends ask
ASK_ID=$(bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" host ask "What API framework?")
echo "--- 5. Host sent ask (${ASK_ID}) ---"

# 6. Guest polls, receives ask
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" host 0)
echo "--- 6. Guest polls host.jsonl ---"
assert_contains "$RESULT" "What API framework?"

# 7. Guest replies with in_reply_to
bash "$SCRIPTS/send.sh" "$CHANNEL_PATH" guest tell "Express.js" --reply-to "$ASK_ID" > /dev/null
echo "--- 7. Guest replied ---"

# 8. Host polls, receives reply
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" guest 1)
echo "--- 8. Host polls for reply ---"
assert_contains "$RESULT" "Express.js"
assert_contains "$RESULT" "$ASK_ID"

# 9. Heartbeat
bash "$SCRIPTS/heartbeat.sh" "$CHANNEL_PATH" host
bash "$SCRIPTS/heartbeat.sh" "$CHANNEL_PATH" guest
echo "--- 9. Heartbeats updated ---"

# 10. Close — delete channel
rm -rf "$CHANNEL_PATH"
echo "--- 10. Channel closed ---"
assert_eq "$([ -d "$CHANNEL_PATH" ] && echo exists || echo gone)" "gone"

# 11. Poll returns CHANNEL_CLOSED
RESULT=$(bash "$SCRIPTS/poll.sh" "$CHANNEL_PATH" host 0)
echo "--- 11. Poll after close ---"
assert_eq "$RESULT" "CHANNEL_CLOSED"

# Cleanup
rm -rf "$CHANNELS_ROOT"

print_results
