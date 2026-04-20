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

# Dashboard static files are served from ../dashboard/ relative to this script.
# Each request reads files fresh from disk (no-cache headers) for hot reload.


class DashboardHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass  # Suppress request logging

    def do_GET(self):
        parsed = urlparse(self.path)

        # Dashboard directory (HTML/CSS/JS)
        DASHBOARD_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'dashboard')

        if parsed.path == '/' or parsed.path == '/index.html':
            self._serve_file(os.path.join(DASHBOARD_DIR, 'index.html'), 'text/html; charset=utf-8')

        elif parsed.path == '/static/style.css':
            self._serve_file(os.path.join(DASHBOARD_DIR, 'style.css'), 'text/css; charset=utf-8')

        elif parsed.path == '/static/app.js':
            self._serve_file(os.path.join(DASHBOARD_DIR, 'app.js'), 'application/javascript; charset=utf-8')

        elif parsed.path.startswith('/static/vendor/'):
            filename = parsed.path.replace('/static/vendor/', '')
            # Whitelist allowed files to prevent path traversal
            if filename not in ['marked.min.js', 'highlight.min.js', 'highlight-theme.css']:
                self.send_response(404)
                self.end_headers()
                return
            filepath = os.path.join(DASHBOARD_DIR, 'vendor', filename)
            content_type = {
                '.js': 'application/javascript; charset=utf-8',
                '.css': 'text/css; charset=utf-8'
            }.get(os.path.splitext(filename)[1], 'application/octet-stream')
            self._serve_file(filepath, content_type)

        elif parsed.path.startswith('/api/file/'):
            file_id = parsed.path.replace('/api/file/', '')
            # Sanitize: only allow alphanumeric, hyphen, underscore, dot
            import re
            if not re.match(r'^[a-zA-Z0-9_.-]+$', file_id):
                self.send_response(400)
                self.end_headers()
                return

            # Find file in shared/files/ directory
            shared_dir = os.path.join(CHANNEL_PATH, 'shared', 'files')
            if not os.path.isdir(shared_dir):
                self.send_response(404)
                self.end_headers()
                return

            # file_id in manifest is like "f-xxx" and actual filename is "f-xxx_original.md"
            # Find matching file
            matched = None
            for f in os.listdir(shared_dir):
                if f.startswith(file_id + '_'):
                    matched = f
                    break

            if not matched:
                self.send_response(404)
                self.end_headers()
                return

            filepath = os.path.join(shared_dir, matched)
            # Sanity check: ensure resolved path is still inside shared_dir
            if not os.path.realpath(filepath).startswith(os.path.realpath(shared_dir)):
                self.send_response(403)
                self.end_headers()
                return

            self.send_response(200)
            self.send_header('Content-Type', 'text/plain; charset=utf-8')
            self.send_header('Cache-Control', 'no-cache')
            self.send_header('X-Filename', matched.split('_', 1)[1] if '_' in matched else matched)
            self.end_headers()
            with open(filepath, 'rb') as f:
                self.wfile.write(f.read())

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

    def _serve_file(self, filepath, content_type):
        if not os.path.exists(filepath):
            self.send_response(404)
            self.end_headers()
            return
        self.send_response(200)
        self.send_header('Content-Type', content_type)
        self.send_header('Cache-Control', 'no-cache, no-store, must-revalidate')
        self.send_header('Pragma', 'no-cache')
        self.send_header('Expires', '0')
        self.end_headers()
        with open(filepath, 'rb') as f:
            self.wfile.write(f.read())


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
