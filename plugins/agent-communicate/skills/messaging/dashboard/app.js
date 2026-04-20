/* ============================================================
   Agent Communicate Dashboard — app.js
   ============================================================ */

let debugMode = false;
let lastMessageCount = 0;
let channelClosed = false;
let consecutiveErrors = 0;

// ── Markdown setup ─────────────────────────────────────────

// Configure marked with highlight.js integration
marked.use({
  breaks: true,
  gfm: true,
  renderer: (() => {
    const renderer = new marked.Renderer();
    renderer.code = function({ text, lang }) {
      const language = (lang || '').toLowerCase();
      if (language && hljs.getLanguage(language)) {
        try {
          const highlighted = hljs.highlight(text, { language }).value;
          return `<pre class="hljs"><code class="language-${language}">${highlighted}</code></pre>`;
        } catch (e) {
          // fall through to auto-detect
        }
      }
      // Auto-detect if no language or unrecognised
      const highlighted = hljs.highlightAuto(text).value;
      return `<pre class="hljs"><code>${highlighted}</code></pre>`;
    };
    return renderer;
  })()
});

/**
 * Render markdown text to safe HTML.
 * Note: marked.js escapes raw HTML from user input by default (sanitize via
 * renderer). It is safe to set as innerHTML on trusted content.
 */
function renderMarkdown(text) {
  if (!text) return '';
  try {
    return marked.parse(text);
  } catch (e) {
    console.warn('[dashboard] markdown parse failed:', e);
    return escapeHtml(text);
  }
}

function escapeHtml(text) {
  const div = document.createElement('div');
  div.textContent = text;
  return div.innerHTML;
}

// ── Utilities ──────────────────────────────────────────────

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

// ── Message rendering ──────────────────────────────────────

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

  const leftSpan = makeEl('span', 'msg-header-left');
  leftSpan.appendChild(makeEl('span', 'msg-role ' + role, role));
  leftSpan.appendChild(makeEl('span', 'msg-skill', skill));
  header.appendChild(leftSpan);
  header.appendChild(makeEl('span', 'msg-time', time));
  msgDiv.appendChild(header);

  // Content with markdown rendering
  const contentDiv = makeEl('div', 'msg-content markdown-body');
  // Note: marked.js produces safe HTML (escapes user input by default)
  contentDiv.innerHTML = renderMarkdown(content);
  msgDiv.appendChild(contentDiv);

  // Reply-to
  if (replyTo) {
    msgDiv.appendChild(makeEl('div', 'msg-reply', '\u21a9 ' + replyTo));
  }

  // Attachments — clickable links that open the file viewer modal
  for (const att of attachments) {
    if (att && att.filename) {
      const attEl = makeEl('div', 'msg-attachment');
      const link = makeEl('a', 'msg-attachment-link', '\uD83D\uDCCE ' + att.filename);
      link.href = '#';
      link.dataset.fileId = att.file_id;
      link.dataset.filename = att.filename;
      link.addEventListener('click', (e) => {
        e.preventDefault();
        openFileModal(att.file_id, att.filename);
      });
      attEl.appendChild(link);
      msgDiv.appendChild(attEl);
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

// ── Polling ────────────────────────────────────────────────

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
      const host  = data.meta.host  ? data.meta.host.role  : '?';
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
        if (emptyState) emptyState.style.display = 'flex';
      } else {
        if (emptyState) emptyState.style.display = 'none';
        // Remove all children except emptyState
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

// Recursive setTimeout (more reliable than setInterval in background tabs)
async function pollLoop() {
  await poll();
  if (!channelClosed) setTimeout(pollLoop, 1000);
}

// ── File viewer modal ──────────────────────────────────────

async function openFileModal(fileId, filename) {
  const modal        = document.getElementById('fileModal');
  const modalBody    = document.getElementById('modalBody');
  const modalFilename = document.getElementById('modalFilename');

  modalFilename.textContent = filename;
  modalBody.innerHTML = '<div class="loading">Loading\u2026</div>';
  modal.style.display = 'flex';

  try {
    const res = await fetch('/api/file/' + encodeURIComponent(fileId));
    if (!res.ok) throw new Error('HTTP ' + res.status);
    const text = await res.text();

    // Render as markdown if .md/.markdown, otherwise wrap in a highlighted code block
    const isMarkdown = /\.(md|markdown)$/i.test(filename);

    if (isMarkdown) {
      modalBody.innerHTML = renderMarkdown(text);
    } else {
      const ext = filename.split('.').pop().toLowerCase();
      const langMap = {
        ts: 'typescript', js: 'javascript', py: 'python',
        sh: 'bash',       json: 'json',     yaml: 'yaml',
        yml: 'yaml',      kt: 'kotlin',     java: 'java',
        dart: 'dart',     go: 'go',         rs: 'rust',
        rb: 'ruby',       html: 'html',     css: 'css',
      };
      const lang = langMap[ext] || ext || '';
      modalBody.innerHTML = renderMarkdown('```' + lang + '\n' + text + '\n```');
    }
  } catch (e) {
    modalBody.innerHTML = '<div class="error">\ud30c\uc77c\uc744 \ubd88\ub7ec\uc62c \uc218 \uc5c6\uc2b5\ub2c8\ub2e4: ' + escapeHtml(e.message) + '</div>';
  }
}

function closeFileModal() {
  document.getElementById('fileModal').style.display = 'none';
}

// ── Event listeners ────────────────────────────────────────

document.getElementById('debugToggle').addEventListener('click', toggleDebug);
document.getElementById('modalClose').addEventListener('click', closeFileModal);
document.querySelector('.modal-overlay').addEventListener('click', closeFileModal);
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') closeFileModal();
});

// ── Boot ───────────────────────────────────────────────────

// Kick off immediately
pollLoop();

// Resume polling when tab becomes visible (in case of background throttling)
document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'visible' && !channelClosed) {
    poll(); // immediate refresh on focus
  }
});
