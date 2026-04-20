let debugMode = false;
let lastMessageCount = 0;
let channelClosed = false;
let consecutiveErrors = 0;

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

// Recursive setTimeout (more reliable than setInterval in background tabs)
async function pollLoop() {
  await poll();
  if (!channelClosed) setTimeout(pollLoop, 1000);
}

// Attach debug toggle via addEventListener
document.getElementById('debugToggle').addEventListener('click', toggleDebug);

// Kick off immediately
pollLoop();

// Resume polling when tab becomes visible (in case of background throttling)
document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'visible' && !channelClosed) {
    poll();  // immediate refresh on focus
  }
});
