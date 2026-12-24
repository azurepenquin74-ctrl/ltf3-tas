'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const { execFile, spawn } = require('child_process');
const { URL } = require('url');

const root = __dirname;
const port = Number(process.env.PORT || 8788);

// Automatic shutdown for launcher-spawned native servers (p58). The launcher
// writes LTF3_SERVER_AUTO_EXIT_MS into the generated start-server-<port>.cmd.
// A manually started server (Open LTF3 TAS.cmd / node server.js) has no such
// env var and keeps running as before. The watchdog exits once the native game
// has stopped polling/posting for the idle window AND no control-panel SSE
// client is connected (also idle for the window). Health/static requests are
// deliberately not counted as activity, so launcher probes cannot keep an
// abandoned server alive.
const AUTO_EXIT_IDLE_MS = (() => {
  const raw = process.env.LTF3_SERVER_AUTO_EXIT_MS;
  if (raw === undefined || raw === null || String(raw).trim() === '') return 0;
  const n = Number(raw);
  if (!Number.isFinite(n) || n <= 0) return 0;
  return Math.max(1000, Math.min(3600000, Math.floor(n)));
})();
const AUTO_EXIT_STARTUP_MS = (() => {
  const n = Number(process.env.LTF3_SERVER_AUTO_EXIT_STARTUP_MS);
  return (Number.isFinite(n) && n > 0) ? Math.max(1000, Math.min(3600000, Math.floor(n))) : 60000;
})();
const autoExitStartedAt = Date.now();
let autoExitEverSeen = false;
let autoExitLastPanelAt = 0;
let autoExitLastGameAt = 0;
let autoExitShuttingDown = false;
let autoExitTimer = null;
const mime = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.swf': 'application/x-shockwave-flash',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.map': 'application/json; charset=utf-8',
};

function safeResolve(urlPath) {
  const decoded = decodeURIComponent(urlPath.split('?')[0]);
  const rel = decoded === '/' ? '/web/index.html' : decoded;
  const full = path.resolve(root, '.' + rel);
  if (!full.startsWith(root)) return null;
  return full;
}

// Simple TAS HTTP bridge state (per client id)
const tasBridges = new Map();
function getTasBridge(cid) {
  const id = String(cid || 'default').replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 64) || 'default';
  let b = tasBridges.get(id);
  if (!b) { b = { cmdQueue: [], state: null, stateAt: 0 }; tasBridges.set(id, b); }
  return b;
}

// Native Steam Ruffle bridge sessions. The native SWF (running inside Steam's
// ruffle_desktop.exe) polls /api/native/poll and POSTs state/results/events
// with plain-text bodies (no JSON parser needed in AS3); the browser TAS UI
// subscribes to /api/native/events (SSE) and sends commands through /api/tas/cmd
// with {name,args,reqId}. Commands and results are matched by reqId.
const nativeSessions = new Map();
function getNativeSession(cid) {
  const id = String(cid || 'native').replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 64) || 'native';
  let s = nativeSessions.get(id);
  if (!s) {
    s = { id, clients: new Set(), state: null, stateAt: 0, lastPollAt: 0, lastStateAt: 0, lastResultAt: 0, lastEventAt: 0 };
    nativeSessions.set(id, s);
  }
  return s;
}
function nativeEmit(session, event, data) {
  const payload = 'event: ' + event + '\ndata: ' + JSON.stringify(data) + '\n\n';
  for (const res of Array.from(session.clients)) {
    try { res.write(payload); } catch (_) { session.clients.delete(res); }
  }
}
// Long-poll waiters: native SWF keeps one GET /api/native/poll?wait=<ms>
// open; when /api/tas/cmd enqueues a command we wake the matching waiter
// immediately instead of waiting for the next fixed 20 ms poll timer. This
// cuts native command round-trips from ~60-100 ms to near-localhost latency.
const nativePollWaiters = new Set();
function nativeDrainCommands(cid) {
  const b = getTasBridge(cid);
  const cmds = b.cmdQueue.splice(0, b.cmdQueue.length);
  const lines = [];
  for (let i = 0; i < cmds.length; i++) {
    const cmd = cmds[i];
    if (!cmd || !cmd.name) continue;
    const reqId = cmd.reqId != null ? String(cmd.reqId) : ('auto' + Date.now() + '_' + i);
    const args = Array.isArray(cmd.args) ? cmd.args : (cmd.args === undefined ? [] : [cmd.args]);
    const fields = [reqId, String(cmd.name)].concat(args.map((a) => (a === undefined || a === null) ? '' : String(a)));
    lines.push(fields.map((f) => encodeURIComponent(f)).join('~'));
  }
  return lines;
}
function notePanelActivity() {
  autoExitEverSeen = true;
  autoExitLastPanelAt = Date.now();
}
function noteNativeActivity() {
  autoExitEverSeen = true;
  autoExitLastGameAt = Date.now();
}
function nativeRespondPoll(waiter, lines) {
  if (!waiter || waiter.done) return;
  waiter.done = true;
  try { clearTimeout(waiter.timer); } catch (_) {}
  nativePollWaiters.delete(waiter);
  try {
    const session = getNativeSession(waiter.cid);
    session.lastPollAt = Date.now();
    noteNativeActivity();
  } catch (_) {}
  try {
    if (!waiter.res.writableEnded) {
      waiter.res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-cache' });
      waiter.res.end(lines || '');
    }
  } catch (_) {}
}
function nativeWakePollers(cid) {
  try {
    const key = getNativeSession(cid).id;
    const waiters = Array.from(nativePollWaiters).filter((w) => w.cid === key);
    for (let i = 0; i < waiters.length; i++) {
      const lines = nativeDrainCommands(cid);
      if (!lines.length) break;
      nativeRespondPoll(waiters[i], lines.join('\n'));
    }
  } catch (_) {}
}

const NATIVE_NUM_KEYS = new Set([
  'frame', 'rawTicks', 'clock', 'speedMultiplier', 'dayFrame', 'dayReadyFrame',
  'totalDays', 'totalPlayTime', 'totalGamesStarted', 'cash', 'day', 'plannerCount', 'plannerIndex',
  'rngCalls', 'lastCmd',
]);
const NATIVE_BOOL_KEYS = new Set([
  'cutsceneActive', 'gamePaused', 'dayActive', 'dayReady', 'plannerActive',
]);
function parseNativeStateBody(body) {
  const out = {};
  for (const part of String(body || '').split('&')) {
    if (!part) continue;
    const eq = part.indexOf('=');
    const k = eq < 0 ? part : part.slice(0, eq);
    const raw = eq < 0 ? '' : part.slice(eq + 1);
    let v;
    try { v = decodeURIComponent(raw); } catch (_) { v = raw; }
    if (NATIVE_NUM_KEYS.has(k)) { const n = Number(v); out[k] = Number.isFinite(n) ? n : 0; }
    else if (NATIVE_BOOL_KEYS.has(k)) out[k] = (v === '1' || v === 'true');
    else out[k] = v;
  }
  return out;
}

function readBody(req) {
  return new Promise((resolve) => {
    let data = '';
    req.on('data', (c) => { data += c; if (data.length > 1024 * 1024) req.destroy(); });
    req.on('end', () => resolve(data));
    req.on('error', () => resolve(data));
  });
}

function sendJson(res, obj) {
  const body = JSON.stringify(obj);
  res.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-cache' });
  res.end(body);
}

const server = http.createServer(async (req, res) => {
  try {
    const u = new URL(req.url, `http://${req.headers.host || '127.0.0.1'}`);
    if (u.pathname === '/api/health') {
      return sendJson(res, { ok: true, native: true, focus: true, autorun: true, autoExit: AUTO_EXIT_IDLE_MS > 0, node: process.version });
    }
    if (u.pathname === '/api/tas/poll') {
      // SWF polls for commands; return and clear queue
      const b = getTasBridge(u.searchParams.get('cid'));
      const cmds = b.cmdQueue.splice(0, b.cmdQueue.length);
      return sendJson(res, { cmds });
    }
    if (u.pathname === '/api/tas/state' || u.pathname === '/data') {
      const b = getTasBridge(u.searchParams.get('cid'));
      if (req.method === 'POST') {
        const body = await readBody(req);
        try { b.state = JSON.parse(body); b.stateAt = Date.now(); }
        catch (_) { b.state = { raw: body }; b.stateAt = Date.now(); }
        return sendJson(res, { ok: true });
      }
      // fallback: if this cid has no state, return default cid state (for minimal SWF bridge).
      // Only relay a real bridge state object: the patched SWF's Steam-fallback POST to /data
      // stores the literal 1 under the default cid, and relaying that to a fresh cid made the
      // web UI think a new page was already bridge-connected before its SWF booted.
      if (b.state == null) {
        const d = getTasBridge('default');
        if (d.state != null && typeof d.state === 'object') return sendJson(res, { ok: true, state: d.state, at: d.stateAt });
      }
      return sendJson(res, { ok: true, state: b.state, at: b.stateAt });
    }
    if (u.pathname === '/api/tas/cmd' && req.method === 'POST') {
      const body = await readBody(req);
      const cid = u.searchParams.get('cid');
      const b = getTasBridge(cid);
      let queued = false;
      try {
        const cmd = JSON.parse(body);
        if (cmd && cmd.name) { b.cmdQueue.push(cmd); queued = true; }
      } catch (_) {}
      if (queued) nativeWakePollers(cid);
      return sendJson(res, { ok: true, queued: b.cmdQueue.length });
    }
    if (u.pathname === '/api/native/poll') {
      // Native SWF polls for commands. Plain text: one command per line,
      // fields separated by '~', each field encodeURIComponent'd:
      //   reqId~name~arg0~arg1...
      // With &wait=<ms> (new SWF), hold the GET open until a command arrives
      // or the wait expires, then respond immediately. Without wait=, respond
      // at once (backward compatible with an already-running older SWF).
      const cid = u.searchParams.get('cid');
      const session = getNativeSession(cid);
      session.lastPollAt = Date.now();
      noteNativeActivity();
      const waitMs = Math.max(0, Math.min(2500, Number(u.searchParams.get('wait')) || 0));
      const lines = nativeDrainCommands(cid);
      if (lines.length || waitMs <= 0) {
        session.lastPollAt = Date.now();
        res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-cache' });
        res.end(lines.join('\n'));
        return;
      }
      const waiter = { cid: session.id, res, done: false, timer: null };
      waiter.timer = setTimeout(() => nativeRespondPoll(waiter, ''), waitMs);
      nativePollWaiters.add(waiter);
      res.on('close', () => {
        if (!waiter.done) {
          waiter.done = true;
          try { clearTimeout(waiter.timer); } catch (_) {}
          nativePollWaiters.delete(waiter);
        }
      });
      return;
    }
    if (u.pathname === '/api/native/state' && req.method === 'POST') {
      const cid = u.searchParams.get('cid');
      const session = getNativeSession(cid);
      const body = await readBody(req);
      const state = parseNativeStateBody(body);
      session.state = state;
      session.stateAt = Date.now();
      session.lastStateAt = session.stateAt;
      noteNativeActivity();
      nativeEmit(session, 'state', state);
      res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-cache' });
      res.end('ok');
      return;
    }
    if (u.pathname === '/api/native/result' && req.method === 'POST') {
      const cid = u.searchParams.get('cid');
      const session = getNativeSession(cid);
      const reqId = String(u.searchParams.get('reqId') || '');
      const body = await readBody(req);
      session.lastResultAt = Date.now();
      noteNativeActivity();
      nativeEmit(session, 'result', { reqId, value: body });
      res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-cache' });
      res.end('ok');
      return;
    }
    if (u.pathname === '/api/native/event' && req.method === 'POST') {
      const cid = u.searchParams.get('cid');
      const session = getNativeSession(cid);
      const body = await readBody(req);
      session.lastEventAt = Date.now();
      noteNativeActivity();
      // A POST may batch several event lines separated by '\n' (screen, day,
      // cut ... in queue order); emit each as its own SSE event.
      const lines = String(body || '').split(/\r?\n/).filter((l) => l.length > 0);
      if (!lines.length) lines.push('');
      for (let i = 0; i < lines.length; i++) nativeEmit(session, 'event', { raw: lines[i] });
      res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-cache' });
      res.end('ok');
      return;
    }
    if (u.pathname === '/api/native/autorun' && req.method === 'GET') {
      // Launcher auto-run import for the Max bonus preset: LTF3TASSteam.exe
      // writes Run/autorun-<cid>.json (+ .settings / .planner raw files) when
      // the user imports settings/planner; the control panel fetches it here.
      const cid = String(u.searchParams.get('cid') || '').replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 64);
      if (!cid) return sendJson(res, { ok: false, error: 'missing cid' });
      const localBase = process.env.LOCALAPPDATA || path.join(process.env.USERPROFILE || '', 'AppData', 'Local');
      const runDir = path.join(localBase, 'LTF3TAS', 'SteamNative', 'Run');
      const metaPath = path.join(runDir, 'autorun-' + cid + '.json');
      if (!fs.existsSync(metaPath)) return sendJson(res, { ok: false, error: 'no auto-run config for cid ' + cid });
      try {
        const meta = JSON.parse(fs.readFileSync(metaPath, 'utf8'));
        const out = { ok: true, cid, autoRun: meta.autoRun !== false };
        if (meta.settings) {
          const sp = path.join(runDir, 'autorun-' + cid + '.settings');
          out.settingsText = fs.existsSync(sp) ? fs.readFileSync(sp, 'utf8') : '';
        }
        if (meta.planner) {
          const pp = path.join(runDir, 'autorun-' + cid + '.planner');
          out.plannerText = fs.existsSync(pp) ? fs.readFileSync(pp, 'utf8') : '';
        }
        if (typeof meta.settingsFile === 'string') out.settingsFile = meta.settingsFile;
        if (typeof meta.plannerFile === 'string') out.plannerFile = meta.plannerFile;
        return sendJson(res, out);
      } catch (e) {
        return sendJson(res, { ok: false, error: String((e && e.message) || e) });
      }
    }
    if (u.pathname === '/api/native/focus' && req.method === 'POST') {
      // Bring the native Steam Ruffle window for this cid to the foreground.
      // The launcher helper finds the visible window whose title contains
      // [<cid>] (LTF3_WINDOW_TITLE) and restores/foregrounds it.
      const cid = String(u.searchParams.get('cid') || '').replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 64);
      if (!cid) return sendJson(res, { ok: false, focused: false, code: 2, error: 'missing cid' });
      const helper = path.join(root, 'launcher', 'LTF3TASSteam.exe');
      if (!fs.existsSync(helper)) return sendJson(res, { ok: false, focused: false, code: 2, error: 'LTF3TASSteam.exe helper not found' });
      execFile(helper, ['--focus', cid], { windowsHide: true, timeout: 5000 }, (err) => {
        let code = 0;
        if (err) code = (typeof err.code === 'number') ? err.code : 1;
        const out = { ok: code === 0, focused: code === 0, code };
        if (code === 2) out.error = 'native game window not found for cid ' + cid;
        else if (code === 3) out.error = 'native game window found but foreground not confirmed';
        else if (code !== 0) out.error = 'focus helper failed (code ' + code + ')';
        sendJson(res, out);
      });
      return;
    }
    if (u.pathname === '/api/native/record/stream' && req.method === 'GET') {
      // Native-window capture stream for Attempt Batch video recording.
      // Spawns tools/native-capture/NativeCapture.exe for this cid and relays
      // its framed JPEG output (uint32 len + uint32 ms + JPEG bytes) straight
      // to the control panel. Closing the request/response kills the helper.
      const cid = String(u.searchParams.get('cid') || '').replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 64);
      if (!cid) { res.writeHead(400, { 'Content-Type': 'text/plain; charset=utf-8' }); res.end('missing cid'); return; }
      const fpsRaw = Number(u.searchParams.get('fps') || 65);
      const fps = Math.max(5, Math.min(120, Math.round(Number.isFinite(fpsRaw) ? fpsRaw : 65)));
      const helper = path.join(root, 'tools', 'native-capture', 'NativeCapture.exe');
      if (!fs.existsSync(helper)) {
        res.writeHead(501, { 'Content-Type': 'text/plain; charset=utf-8' });
        res.end('native capture helper not found: ' + helper);
        return;
      }
      res.writeHead(200, {
        'Content-Type': 'application/octet-stream',
        'Cache-Control': 'no-cache, no-transform',
        'Connection': 'close',
        'X-Accel-Buffering': 'no',
      });
      try { if (typeof res.flushHeaders === 'function') res.flushHeaders(); } catch (_) {}
      const child = spawn(helper, ['--cid', cid, '--fps', String(fps), '--width', '960', '--quality', '72'], {
        windowsHide: true,
        stdio: ['ignore', 'pipe', 'pipe'],
      });
      const killHelper = () => { try { if (child && child.exitCode === null) child.kill(); } catch (_) {} };
      let childErr = '';
      child.stderr.on('data', (d) => { childErr = (childErr + d.toString()).slice(-2000); });
      child.on('error', () => { try { res.end(); } catch (_) {} });
      child.on('exit', () => { try { if (!res.writableEnded) res.end(); } catch (_) {} });
      child.stdout.on('error', killHelper);
      child.stdout.pipe(res);
      req.on('aborted', killHelper);
      req.on('close', killHelper);
      res.on('close', killHelper);
      res.on('error', killHelper);
      return;
    }
    if (u.pathname === '/api/native/events') {
      // Server-Sent Events stream consumed by the browser control panel.
      const cid = u.searchParams.get('cid');
      const session = getNativeSession(cid);
      res.writeHead(200, {
        'Content-Type': 'text/event-stream; charset=utf-8',
        'Cache-Control': 'no-cache, no-transform',
        'Connection': 'keep-alive',
        'X-Accel-Buffering': 'no',
      });
      res.write('retry: 1000\n\n');
      res.write('event: hello\ndata: ' + JSON.stringify({ cid: session.id, hasState: !!session.state }) + '\n\n');
      if (session.state) {
        res.write('event: state\ndata: ' + JSON.stringify(session.state) + '\n\n');
      }
      session.clients.add(res);
      notePanelActivity();
      const keepalive = setInterval(() => {
        try { res.write(': keepalive\n\n'); } catch (_) { try { clearInterval(keepalive); } catch (_) {} }
      }, 15000);
      const cleanup = () => {
        try { clearInterval(keepalive); } catch (_) {}
        const had = session.clients.delete(res);
        if (had) autoExitLastPanelAt = Date.now();
      };
      req.on('close', cleanup);
      res.on('close', cleanup);
      req.on('error', cleanup);
      res.on('error', cleanup);
      return;
    }
    const file = safeResolve(u.pathname);
    if (!file) { res.writeHead(403); res.end('Forbidden'); return; }
    fs.stat(file, (err, st) => {
      if (err || !st.isFile()) { res.writeHead(404); res.end('Not found'); return; }
      const ext = path.extname(file).toLowerCase();
      res.writeHead(200, {
        'Content-Type': mime[ext] || 'application/octet-stream',
        'Cache-Control': 'no-cache',
      });
      fs.createReadStream(file).on('error', () => { try { res.destroy(); } catch (_) {} }).pipe(res);
    });
  } catch (e) {
    try { res.writeHead(500); res.end('Server error'); } catch (_) {}
  }
});

process.on('uncaughtException', (e) => { console.error('[server] uncaughtException', e && (e.stack || e.message || e)); });
process.on('unhandledRejection', (e) => { console.error('[server] unhandledRejection', e && (e.stack || e.message || e)); });

const host = process.env.HOST || '127.0.0.1';
server.on('error', (e) => {
  if (e && e.code === 'EADDRINUSE') {
    console.error(`[server] Port ${port} is already in use. Another server is likely already running: http://${host}:${port}/`);
    process.exit(1);
  }
  console.error('[server] error', e && (e.stack || e.message || e));
});
function autoExitShutdown(reason) {
  if (autoExitShuttingDown) return;
  autoExitShuttingDown = true;
  try { console.log('[server] auto-exit: ' + reason + ' (idle ' + AUTO_EXIT_IDLE_MS + ' ms)'); } catch (_) {}
  try { if (autoExitTimer) clearInterval(autoExitTimer); } catch (_) {}
  try { server.close(() => process.exit(0)); } catch (_) { process.exit(0); }
  setTimeout(() => {
    try { if (typeof server.closeAllConnections === 'function') server.closeAllConnections(); } catch (_) {}
    process.exit(0);
  }, 1000);
}

function nativeAutoExitTick() {
  if (!AUTO_EXIT_IDLE_MS || autoExitShuttingDown) return;
  const now = Date.now();
  let hasPanel = false;
  for (const s of nativeSessions.values()) {
    if (s.clients && s.clients.size > 0) { hasPanel = true; break; }
  }
  if (hasPanel) autoExitLastPanelAt = now;
  if (!autoExitEverSeen) {
    if (now - autoExitStartedAt >= AUTO_EXIT_STARTUP_MS) {
      autoExitShutdown('no control panel or native game connected within startup grace');
    }
    return;
  }
  const panelIdle = !hasPanel && (now - autoExitLastPanelAt >= AUTO_EXIT_IDLE_MS);
  const gameIdle = (now - autoExitLastGameAt >= AUTO_EXIT_IDLE_MS);
  if (panelIdle && gameIdle) autoExitShutdown('control panel and game window are closed');
}

server.listen(port, host, () => {
  console.log(`ltf3-tas serving http://${host}:${port}/`);
  console.log(`SWF: /swf/LtF3_tas_beta.swf (Steam 1.3.1)`);
  if (AUTO_EXIT_IDLE_MS > 0) {
    console.log(`[server] auto-exit enabled: idle ${AUTO_EXIT_IDLE_MS} ms, startup grace ${AUTO_EXIT_STARTUP_MS} ms`);
    autoExitTimer = setInterval(nativeAutoExitTick, 1000);
  }
});
