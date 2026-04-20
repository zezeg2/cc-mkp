#!/usr/bin/env python3
"""
Channel Dashboard — Real-time message monitor for agent-communicate channels.

Usage: dashboard.py <channel_path> [port]
Opens a web browser showing live message feed from the channel.
Auto-terminates when the channel directory is deleted (channel closed).
"""

import http.server
import json
import os
import sys
import threading
import time
import webbrowser
import socketserver
from pathlib import Path
from urllib.parse import urlparse, parse_qs

CHANNEL_PATH = None
PORT = None

DASHBOARD_HTML = r"""<!DOCTYPE html>
<html lang="ko">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Agent Communicate — Channel Monitor</title>
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    body {
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, monospace;
      background: #1a1a2e;
      color: #e0e0e0;
      height: 100vh;
      display: flex;
      flex-direction: column;
    }
    header {
      background: #16213e;
      padding: 12px 20px;
      display: flex;
      justify-content: space-between;
      align-items: center;
      border-bottom: 1px solid #0f3460;
    }
    header h1 {
      font-size: 14px;
      color: #e94560;
      font-weight: 600;
    }
    .channel-info {
      font-size: 12px;
      color: #888;
    }
    .controls {
      display: flex;
      gap: 10px;
      align-items: center;
    }
    .toggle-btn {
      background: #0f3460;
      color: #e0e0e0;
      border: 1px solid #e94560;
      padding: 4px 12px;
      border-radius: 4px;
      cursor: pointer;
      font-size: 12px;
      font-family: inherit;
    }
    .toggle-btn.active {
      background: #e94560;
      color: white;
    }
    .status {
      font-size: 11px;
      padding: 3px 8px;
      border-radius: 10px;
      background: #0a4d2e;
      color: #4ade80;
    }
    .status.closed {
      background: #4d0a0a;
      color: #f87171;
    }
    #messages {
      flex: 1;
      overflow-y: auto;
      padding: 16px 20px;
    }
    .message {
      margin-bottom: 12px;
      padding: 10px 14px;
      border-radius: 8px;
      max-width: 85%;
      word-wrap: break-word;
      white-space: pre-wrap;
    }
    .message.host {
      background: #1e3a5f;
      border-left: 3px solid #3b82f6;
      margin-right: auto;
    }
    .message.guest {
      background: #3a1e5f;
      border-left: 3px solid #a855f7;
      margin-left: auto;
    }
    .msg-header {
      display: flex;
      justify-content: space-between;
      margin-bottom: 4px;
      font-size: 11px;
      color: #888;
    }
    .msg-role {
      font-weight: 600;
    }
    .msg-role.host { color: #3b82f6; }
    .msg-role.guest { color: #a855f7; }
    .msg-skill {
      background: #333;
      padding: 1px 6px;
      border-radius: 3px;
      font-size: 10px;
    }
    .msg-content {
      font-size: 13px;
      line-height: 1.5;
    }
    .msg-meta {
      margin-top: 6px;
      font-size: 10px;
      color: #666;
      display: none;
    }
    .msg-meta.visible {
      display: block;
    }
    .msg-meta span {
      margin-right: 10px;
    }
    .msg-attachment {
      margin-top: 4px;
      font-size: 11px;
      color: #f59e0b;
    }
    .msg-reply {
      font-size: 11px;
      color: #6b7280;
      margin-top: 2px;
    }
    .empty-state {
      text-align: center;
      color: #555;
      margin-top: 100px;
      font-size: 14px;
    }
    footer {
      background: #16213e;
      padding: 8px 20px;
      border-top: 1px solid #0f3460;
      font-size: 11px;
      color: #555;
      display: flex;
      justify-content: space-between;
    }
  </style>
</head>
<body>
  <header>
    <div>
      <h1>Agent Communicate</h1>
      <span class="channel-info" id="channelInfo">Loading...</span>
    </div>
    <div class="controls">
      <button class="toggle-btn" id="debugToggle" onclick="toggleDebug()">Debug</button>
      <span class="status" id="status">Connected</span>
    </div>
  </header>

  <div id="messages">
    <div class="empty-state" id="emptyState">Waiting for messages...</div>
  </div>

  <footer>
    <span id="msgCount">0 messages</span>
    <span id="lastUpdate">—</span>
  </footer>

  <script>
    let debugMode = false;
    let lastMessageCount = 0;
    let channelClosed = false;

    function toggleDebug() {
      debugMode = !debugMode;
      document.getElementById('debugToggle').classList.toggle('active', debugMode);
      document.querySelectorAll('.msg-meta').forEach(el => {
        el.classList.toggle('visible', debugMode);
      });
    }

    function formatTime(timestamp) {
      if (!timestamp) return '';
      return timestamp.substring(11, 19);
    }

    function makeEl(tag, className, text) {
      const el = document.createElement(tag);
      if (className) el.className = className;
      if (text !== undefined) el.textContent = text;
      return el;
    }

    function renderMessage(msg) {
      const role = msg._from || msg.role || 'unknown';
      const skill = msg.skill || '?';
      const content = msg.content || '';
      const time = formatTime(msg.timestamp);
      const attachments = msg.attachments || [];
      const replyTo = msg.in_reply_to;

      const msgDiv = makeEl('div', 'message ' + role);

      // Header
      const header = makeEl('div', 'msg-header');
      const leftSpan = document.createElement('span');
      const roleSpan = makeEl('span', 'msg-role ' + role, role);
      const spaceText = document.createTextNode(' ');
      const skillSpan = makeEl('span', 'msg-skill', skill);
      leftSpan.appendChild(roleSpan);
      leftSpan.appendChild(spaceText);
      leftSpan.appendChild(skillSpan);
      header.appendChild(leftSpan);
      header.appendChild(makeEl('span', null, time));
      msgDiv.appendChild(header);

      // Content
      msgDiv.appendChild(makeEl('div', 'msg-content', content));

      // Reply-to
      if (replyTo) {
        msgDiv.appendChild(makeEl('div', 'msg-reply', '\u21a9 ' + replyTo));
      }

      // Attachments
      for (const att of attachments) {
        if (att && att.filename) {
          msgDiv.appendChild(makeEl('div', 'msg-attachment', '\uD83D\uDCCE ' + att.filename));
        }
      }

      // Debug meta
      const meta = makeEl('div', 'msg-meta' + (debugMode ? ' visible' : ''));
      meta.appendChild(makeEl('span', null, 'seq:' + (msg.seq !== undefined ? msg.seq : '?')));
      meta.appendChild(makeEl('span', null, 'id:' + (msg.id || '?')));
      if (msg.auto !== undefined) meta.appendChild(makeEl('span', null, 'auto:' + msg.auto));
      if (msg.ttl !== undefined && msg.ttl !== null) meta.appendChild(makeEl('span', null, 'ttl:' + msg.ttl));
      if (msg.chain) meta.appendChild(makeEl('span', null, 'chain:' + JSON.stringify(msg.chain)));
      msgDiv.appendChild(meta);

      return msgDiv;
    }

    async function poll() {
      if (channelClosed) return;

      try {
        const res = await fetch('/api/messages', { cache: 'no-store' });
        if (!res.ok) throw new Error('HTTP ' + res.status);
        const data = await res.json();

        if (data.status === 'closed') {
          channelClosed = true;
          document.getElementById('status').textContent = 'Closed';
          document.getElementById('status').className = 'status closed';
          return;
        }

        // Update channel info
        if (data.meta) {
          const host = data.meta.host ? data.meta.host.role : '?';
          const guest = data.meta.guest ? data.meta.guest.role : '?';
          document.getElementById('channelInfo').textContent =
            data.meta.id + ' | ' + host + ' \u2194 ' + guest;
        }

        // Render messages if count changed
        if (data.messages && data.messages.length !== lastMessageCount) {
          lastMessageCount = data.messages.length;
          const container = document.getElementById('messages');
          const emptyState = document.getElementById('emptyState');

          if (data.messages.length === 0) {
            if (emptyState) emptyState.style.display = 'block';
          } else {
            if (emptyState) emptyState.style.display = 'none';
            // Remove all children EXCEPT emptyState (which stays hidden)
            Array.from(container.children).forEach(child => {
              if (child.id !== 'emptyState') container.removeChild(child);
            });
            data.messages.forEach(msg => container.appendChild(renderMessage(msg)));
            container.scrollTop = container.scrollHeight;
          }

          document.getElementById('msgCount').textContent = data.messages.length + ' messages';
        }

        document.getElementById('lastUpdate').textContent =
          'Updated: ' + new Date().toLocaleTimeString();

        // Success: restore Connected state (recovers from temporary disconnect UI)
        consecutiveErrors = 0;
        const statusEl = document.getElementById('status');
        if (statusEl.textContent !== 'Connected') {
          statusEl.textContent = 'Connected';
          statusEl.className = 'status';
        }
      } catch (e) {
        consecutiveErrors++;
        console.warn('[dashboard] fetch failed (' + consecutiveErrors + '):', e.message);
        // Only mark disconnected after 10 consecutive failures (~10s)
        if (consecutiveErrors >= 10 && !channelClosed) {
          document.getElementById('status').textContent = 'Disconnected';
          document.getElementById('status').className = 'status closed';
          channelClosed = true;
        } else if (consecutiveErrors < 10) {
          document.getElementById('status').textContent = 'Reconnecting...';
        }
      }
    }

    let consecutiveErrors = 0;

    // Recursive setTimeout (more reliable than setInterval in background tabs)
    async function pollLoop() {
      await poll();
      if (!channelClosed) setTimeout(pollLoop, 1000);
    }

    // Kick off immediately
    pollLoop();

    // Resume polling when tab becomes visible (in case of background throttling)
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'visible' && !channelClosed) {
        poll();  // immediate refresh on focus
      }
    });
  </script>
</body>
</html>
"""


class DashboardHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass  # Suppress request logging

    def do_GET(self):
        parsed = urlparse(self.path)

        if parsed.path == '/' or parsed.path == '/index.html':
            self.send_response(200)
            self.send_header('Content-Type', 'text/html; charset=utf-8')
            self.send_header('Cache-Control', 'no-cache, no-store, must-revalidate')
            self.send_header('Pragma', 'no-cache')
            self.send_header('Expires', '0')
            self.end_headers()
            self.wfile.write(DASHBOARD_HTML.encode('utf-8'))

        elif parsed.path == '/api/messages':
            self.send_response(200)
            self.send_header('Content-Type', 'application/json; charset=utf-8')
            self.send_header('Cache-Control', 'no-cache')
            self.end_headers()

            if not os.path.isdir(CHANNEL_PATH):
                self.wfile.write(json.dumps({'status': 'closed'}).encode('utf-8'))
                return

            # Read meta
            meta = {}
            meta_path = os.path.join(CHANNEL_PATH, 'meta.json')
            if os.path.exists(meta_path):
                try:
                    with open(meta_path) as f:
                        meta = json.load(f)
                except Exception:
                    pass

            # Read and merge messages
            messages = []
            for role in ['host', 'guest']:
                jsonl_path = os.path.join(CHANNEL_PATH, f'{role}.jsonl')
                if os.path.exists(jsonl_path):
                    with open(jsonl_path) as f:
                        for line in f:
                            line = line.strip()
                            if line:
                                try:
                                    msg = json.loads(line)
                                    msg['_from'] = role
                                    messages.append(msg)
                                except json.JSONDecodeError:
                                    continue

            messages.sort(key=lambda x: x.get('timestamp', ''))

            response = {
                'status': 'active',
                'meta': meta,
                'messages': messages
            }
            self.wfile.write(json.dumps(response, ensure_ascii=False).encode('utf-8'))

        else:
            self.send_response(404)
            self.end_headers()


def check_channel_alive():
    """Background thread: shut down server when channel is deleted."""
    while True:
        time.sleep(3)
        if not os.path.isdir(CHANNEL_PATH):
            print(f"\nChannel closed. Dashboard shutting down.")
            os._exit(0)


def main():
    global CHANNEL_PATH, PORT

    if len(sys.argv) < 2:
        print("Usage: dashboard.py <channel_path> [port]")
        sys.exit(1)

    CHANNEL_PATH = sys.argv[1]
    PORT = int(sys.argv[2]) if len(sys.argv) > 2 else 0  # 0 = auto-assign

    if not os.path.isdir(CHANNEL_PATH):
        print(f"ERROR: Channel not found: {CHANNEL_PATH}")
        sys.exit(1)

    # Start channel watcher thread
    watcher = threading.Thread(target=check_channel_alive, daemon=True)
    watcher.start()

    # Start HTTP server
    class ThreadedHTTPServer(socketserver.ThreadingMixIn, socketserver.TCPServer):
        daemon_threads = True
        allow_reuse_address = True

    with ThreadedHTTPServer(("127.0.0.1", PORT), DashboardHandler) as httpd:
        actual_port = httpd.server_address[1]
        channel_id = os.path.basename(CHANNEL_PATH)
        url = f"http://127.0.0.1:{actual_port}"

        print(f"Dashboard for {channel_id}: {url}")
        print(f"Press Ctrl+C to stop (auto-closes when channel closes)")

        # Open browser
        webbrowser.open(url)

        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print("\nDashboard stopped.")


if __name__ == '__main__':
    main()
