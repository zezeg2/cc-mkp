# Manual Test Guide: Agent Communicate

Test the agent-communicate plugin with two real Claude Code sessions.

## Prerequisites

- Two terminal windows
- Claude Code CLI installed

## Setup

Both terminals should load the plugin:

```bash
claude --plugin-dir /path/to/cc-mkp/plugins/agent-communicate
```

Or if installed in the marketplace, it loads automatically.

## Test Steps

### 1. Open Channel (Terminal A)

```
/open --role backend --description "Backend API development"
```

Expected output:
```
Channel ch-XXXXXX opened.
Run `/enter ch-XXXXXX` in the other session.
Role: backend
```

Note the channel ID.

### 2. Join Channel (Terminal B)

```
/enter ch-XXXXXX --role frontend --description "Frontend app development"
```

Expected output:
```
Joined channel ch-XXXXXX.
Partner: backend (Backend API development)
```

Terminal A should receive a notification: "Connected"

### 3. Test tell (Terminal B → A)

In Terminal B, say:
```
Tell the backend session that I need the user API endpoint list.
```

Terminal A should receive: a message with the request.

### 4. Test ask (Terminal A → B)

In Terminal A, say:
```
Ask the frontend session what UI framework they are using.
```

Terminal A should block and wait for a response.
Terminal B should receive the question and respond.
Terminal A should receive the response.

### 5. Check Status

In either terminal:
```
/status
```

Expected output:
```
Active channels:
ch-XXXXXX [connected] host:backend ↔ guest:frontend
```

### 6. Close Channel (Terminal A)

```
/close
```

Expected output in Terminal A:
```
Channel ch-XXXXXX closed.
```

Terminal B should receive: "Channel closed" notification.

## Troubleshooting

- **Channel not found**: Verify the channel ID matches exactly
- **No messages received**: Check that the listener subagent is running in background
- **Timeout on ask**: The partner may not have responded within the timeout period
- **Channel already connected**: Only one guest can join a channel

## Success Criteria

- [ ] Channel opens and generates unique ID
- [ ] Second session joins successfully
- [ ] Host receives connection notification
- [ ] tell messages deliver without blocking
- [ ] ask messages block and receive responses
- [ ] /status shows active channel
- [ ] /close deletes channel and notifies partner
