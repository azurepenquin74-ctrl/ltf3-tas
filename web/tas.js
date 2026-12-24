(() => {
  'use strict';

  // Optional WebGL preserveDrawingBuffer for screenshot/review capture. Forcing
  // preserveDrawingBuffer on Ruffle's WebGL canvas by default disables fast
  // buffer-swap paths and is a major source of browser/GPU lag, so it is OFF
  // unless explicitly requested before the SWF loads (URL ?preserveWebgl=1 or
  // localStorage ltf3_tas_preserve_webgl='1' from the Capture compatibility
  // checkbox). Normal TAS playback/planner runs keep the fast WebGL default.
  const tasPreserveWebgl = (() => {
    try {
      const q = new URL(location.href).searchParams.get('preserveWebgl');
      if (q !== null) return q === '1' || q === 'true' || q === 'on';
      return localStorage.getItem('ltf3_tas_preserve_webgl') === '1';
    } catch (_) { return false; }
  })();
  window.__tasPreserveWebglBuffer = tasPreserveWebgl;
  if (tasPreserveWebgl) {
    try {
      const _origGetContext = HTMLCanvasElement.prototype.getContext;
      HTMLCanvasElement.prototype.getContext = function(type, opts) {
        if (type === 'webgl' || type === 'webgl2' || type === 'experimental-webgl') {
          opts = Object.assign({}, opts || {}, { preserveDrawingBuffer: true });
        }
        return _origGetContext.call(this, type, opts);
      };
    } catch (_) {}
  }

  function tasPerfOption(key, dflt) {
    try {
      const q = new URL(location.href).searchParams.get(key);
      if (q !== null && q !== '') return q;
      const v = localStorage.getItem('ltf3_tas_perf_' + key);
      if (v !== null && v !== '') return v;
    } catch (_) {}
    return dflt;
  }

  // Ruffle rendering / FPS options: the right-sidebar Rendering & FPS Options
  // panel and the top-row Performance controls share one persisted option
  // state (localStorage ltf3_tas_render_options_v1; legacy ltf3_tas_perf_* and
  // URL query params are migrated/overridden on load). Backend/quality apply
  // on the next SWF load; scalePct applies immediately (below 100% keeps the
  // 960x600 display size via CSS transform while rendering fewer pixels).
  const RENDER_OPTIONS_STORAGE_KEY = 'ltf3_tas_render_options_v1';
  const RENDER_BACKENDS = ['auto', 'webgpu', 'wgpu-webgl', 'webgl', 'canvas'];
  const RENDER_QUALITIES = ['auto', 'low', 'medium', 'high', 'best'];
  function normalizeRenderOptions(raw) {
    const r = (raw && typeof raw === 'object') ? raw : {};
    let backend = String(r.backend !== undefined ? r.backend : (r.preferredRenderer !== undefined ? r.preferredRenderer : 'auto')).trim().toLowerCase();
    if (RENDER_BACKENDS.indexOf(backend) < 0) backend = 'auto';
    let quality = String(r.quality !== undefined ? r.quality : 'auto').trim().toLowerCase();
    if (RENDER_QUALITIES.indexOf(quality) < 0) quality = 'auto';
    let pct = Number(r.scalePct);
    if (!Number.isFinite(pct) || pct <= 0) pct = 100;
    pct = Math.max(25, Math.min(200, Math.round(pct)));
    return { backend, quality, scalePct: pct };
  }
  function loadRenderOptions() {
    let raw = null;
    try { raw = localStorage.getItem(RENDER_OPTIONS_STORAGE_KEY); } catch (_) {}
    let base = {};
    if (raw) {
      try { base = JSON.parse(raw); } catch (_) { base = {}; }
    } else {
      const pctRaw = Number(tasPerfOption('renderScale', ''));
      const rndRaw = String(tasPerfOption('renderer', '') || '').trim().toLowerCase();
      if (Number.isFinite(pctRaw) && pctRaw > 0) base.scalePct = Math.round(pctRaw * 100);
      if (rndRaw) base.backend = rndRaw;
      base.quality = tasPerfOption('quality', 'auto');
    }
    try {
      const qs = new URL(location.href).searchParams;
      if (qs.get('renderScale') !== null && Number(qs.get('renderScale')) > 0) base.scalePct = Math.round(Number(qs.get('renderScale')) * 100);
      if (qs.get('renderer')) base.backend = qs.get('renderer');
      if (qs.get('quality')) base.quality = qs.get('quality');
    } catch (_) {}
    return normalizeRenderOptions(base);
  }
  let renderOptions = loadRenderOptions();
  // Desktop launcher GPU profiles (gfx URL param, set by LTF3TASLauncher.exe).
  // The actual native API is chosen by Edge's launch flags; the page only
  // reports the selected profile and probes the browser's actual WebGL/WebGPU
  // GPU info so the result is visible in #renderStatus / rendererInfo().
  const TAS_GFX_PROFILES = {
    auto: 'Auto (Edge default ANGLE D3D11 + Ruffle WGPU over WebGL)',
    vulkan: 'Vulkan (ANGLE Vulkan + Ruffle WGPU over WebGL)',
    dx12: 'DirectX 12 (ANGLE D3D11on12 + Ruffle WGPU over WebGL)',
    d3d11: 'DirectX 11 (ANGLE D3D11 + Ruffle WGPU over WebGL)',
    d3d11on12: 'DirectX 11 on 12 (ANGLE D3D11on12 + Ruffle WGPU over WebGL)',
    warp: 'DirectX 11 WARP software (ANGLE D3D11 WARP + Ruffle WGPU over WebGL)',
    swiftshader_gl: 'SwiftShader WebGL software (ANGLE SwiftShader + Ruffle WGPU over WebGL)',
    steam_vulkan: 'Native Steam Ruffle - Vulkan (wgpu Vulkan)',
    steam_dx12: 'Native Steam Ruffle - DirectX 12 (wgpu DX12)',
    steam_gl: 'Native Steam Ruffle - OpenGL (wgpu GL)',
    steam_default: 'Native Steam Ruffle - Steam default backend (wgpu)',
    steam_dx12_warp: 'Native Steam Ruffle - DirectX 12 WARP software (wgpu DX12 CPU)'
  };
  function tasGfxProfileId() {
    try { return String(new URL(location.href).searchParams.get('gfx') || '').trim().toLowerCase(); } catch (_) { return ''; }
  }
  function tasGfxProfileLabel() {
    const id = tasGfxProfileId();
    if (!id) return '';
    return TAS_GFX_PROFILES[id] || id;
  }
  const browserGpuInfo = { webglRenderer: '', webglVendor: '', webgpuAdapter: null, webgpuError: '', probed: false };
  function probeBrowserGpuInfo() {
    try {
      const c = document.createElement('canvas');
      let gl = null;
      try { gl = c.getContext('webgl2') || c.getContext('webgl'); } catch (_) { gl = null; }
      if (gl) {
        try {
          const ext = gl.getExtension('WEBGL_debug_renderer_info');
          browserGpuInfo.webglRenderer = String(ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER) || '');
          browserGpuInfo.webglVendor = String(ext ? gl.getParameter(ext.UNMASKED_VENDOR_WEBGL) : gl.getParameter(gl.VENDOR) || '');
        } catch (_) {}
        try { const lose = gl.getExtension('WEBGL_lose_context'); if (lose) lose.loseContext(); } catch (_) {}
      }
    } catch (_) {}
    browserGpuInfo.probed = true;
    try {
      if (navigator.gpu && typeof navigator.gpu.requestAdapter === 'function') {
        navigator.gpu.requestAdapter().then(ad => {
          if (!ad) { browserGpuInfo.webgpuError = 'no adapter'; }
          else {
            const inf = ad.info || {};
            browserGpuInfo.webgpuAdapter = {
              vendor: String(inf.vendor || ''), architecture: String(inf.architecture || ''),
              device: String(inf.device || ''), description: String(inf.description || ''),
              isFallbackAdapter: !!inf.isFallbackAdapter
            };
          }
          try { renderRenderingUi(); } catch (_) {}
        }).catch(e => { browserGpuInfo.webgpuError = String((e && e.message) || e || 'adapter failed'); try { renderRenderingUi(); } catch (_) {} });
      } else {
        browserGpuInfo.webgpuError = 'navigator.gpu unavailable';
      }
    } catch (e) { browserGpuInfo.webgpuError = String((e && e.message) || e); }
  }
  function saveRenderOptions(patch) {
    renderOptions = normalizeRenderOptions(Object.assign({}, renderOptions, patch || {}));
    try { localStorage.setItem(RENDER_OPTIONS_STORAGE_KEY, JSON.stringify(renderOptions)); } catch (_) {}
    try { localStorage.setItem('ltf3_tas_perf_renderScale', String(renderOptions.scalePct / 100)); } catch (_) {}
    try {
      if (renderOptions.backend === 'auto') localStorage.removeItem('ltf3_tas_perf_renderer');
      else localStorage.setItem('ltf3_tas_perf_renderer', renderOptions.backend);
    } catch (_) {}
    return Object.assign({}, renderOptions);
  }
  const ruffleRenderInfo = { usedRenderer: '', errors: [] };
  try {
    const captureRuffleConsole = (args) => {
      try {
        if (!args || !args.length) return;
        const text = Array.prototype.map.call(args, a => (typeof a === 'string') ? a : ((a && a.message) ? String(a.message) : '')).join(' ');
        if (!text) return;
        const mUsed = /Used renderer:\s*([^\s)]+)/i.exec(text);
        if (mUsed && mUsed[1]) ruffleRenderInfo.usedRenderer = mUsed[1];
        if (/Error creating .*renderer/i.test(text) || /Ruffle requires hardware acceleration/i.test(text) || /Render backend does not support/i.test(text) || (/Error dispatching event/i.test(text) && /Render backend/i.test(text)) || /renderer.*(?:failed|error)/i.test(text)) {
          const clean = text.replace(/%c/g, ' ').replace(/color:[^ ]*.*$/i, '').replace(/\s+/g, ' ').trim().slice(0, 280);
          if (clean && ruffleRenderInfo.errors.indexOf(clean) < 0 && ruffleRenderInfo.errors.length < 8) ruffleRenderInfo.errors.push(clean);
        }
      } catch (_) {}
    };
    for (const level of ['log', 'warn', 'error']) {
      const orig = console[level];
      if (typeof orig !== 'function') continue;
      console[level] = function() {
        captureRuffleConsole(arguments);
        try { return orig.apply(console, arguments); } catch (_) { return undefined; }
      };
    }
  } catch (_) {}
  function tasRenderScaleValue() {
    const ro = normalizeRenderOptions(renderOptions);
    return ro.scalePct / 100;
  }
  // Native Steam Ruffle mode (LTF3TASSteam.exe): the browser page is only the
  // TAS control panel; the game runs in Steam's native ruffle_desktop.exe
  // window and talks to server.js through /api/native/*. URL:
  //   /?native=1&nativeCid=<cid>&gfx=steam_vulkan
  const nativeModeMeta = (() => {
    try {
      const u = new URL(location.href);
      const cid = String(u.searchParams.get('nativeCid') || '').replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 64);
      const on = u.searchParams.get('native') === '1' || !!cid;
      return { on, cid: cid || 'native' };
    } catch (_) { return { on: false, cid: 'native' }; }
  })();
  const nativeMode = !!nativeModeMeta.on;
  const tasCid = nativeMode ? nativeModeMeta.cid : (() => { try { const u = new URL(location.href); const forced = u.searchParams.get('bfcid'); if (forced) return String(forced).replace(/[^a-zA-Z0-9_-]/g,'').slice(0,64) || 'worker'; const k='ltf3-tas-cid'; let v=sessionStorage.getItem(k); if(!v){ v='c'+Math.random().toString(36).slice(2,10)+Date.now().toString(36); sessionStorage.setItem(k,v); } return v; } catch(_) { return 'c'+Math.random().toString(36).slice(2,10); } })();
  function tasApi(path) { const sep = path.includes('?') ? '&' : '?'; return path + sep + 'cid=' + encodeURIComponent(tasCid); }
  let swfUrl = '/swf/LtF3_tas_beta.swf?v=1.3.1hook1&cid=' + encodeURIComponent(tasCid); // default: modded Steam release 1.3.1 SWF (PatchBridgeCmd bridge: onEachSecond EI heartbeat). Original 1.3.1 is available via "Load Original Steam 1.3.1 SWF".
  const $ = (id) => document.getElementById(id);
  const statusEl = $('status');
  const frameEl = $('frameCounter');
  const timeEl = $('timeCounter');
  const modeEl = $('mode');
  const inputCountEl = $('inputCount');
  const inputLogEl = $('inputLog');
  const tasOverlayEl = $('tasOverlay');
  const tasOverlayFrameEl = $('tasOverlayFrame');
  const tasOverlayTimeEl = $('tasOverlayTime');
  const showTasOverlayEl = $('showTasOverlay');
  const bfResultsEl = $('bfResults');
  const bridgeStatusEl = $('bridgeStatus');
  const stateLogEl = $('stateLog');
  const rngCallsEl = $('rngCalls');

  let player = null;
  let ruffleApi = null;
  let playing = false;
  let recording = false;
  let replaying = false;
  let bruteForcing = false;
  let frame = 0;
  let lastTick = 0;
  let rafId = 0;
  let inputEvents = []; // {frame,type,code,key}
  let replayCursor = 0;
  let replayEvents = [];
  let replayDoneResolve = null;
  let savestates = new Map(); // slot -> {name, data:ArrayBuffer|base64, kind}
  let baselineState = null;
  let bfAbort = false;
  let bridgeAvailable = false;
  let bridgeMode = null; // 'ei' | 'http' | 'swf' | 'native'
  // Native Steam Ruffle bridge state (SSE from server.js + /api/native/*).
  let nativeConnected = false;
  let nativeState = null;
  let nativeEventSource = null;
  let nativeReqSeq = 0;
  const nativePending = new Map();
  let nativeLastFrameSeen = -1;
  let nativeLastCutscene = null;
  let nativeLastRawTicks = -1;
// Rolling native accepted-frame timeline (frame + page arrival wall) used to
// evaluate the burned-in TAS timer at the actual native-window capture time
// instead of decode/paint time (the capture pipeline can lag by a few frames).
const nativeFrameHistory = [];
function nativeRecordFrameHistory(frame, wall) {
  const n = Number(frame);
  if (!Number.isFinite(n) || n < 0) return;
  const w = Number.isFinite(Number(wall)) ? Number(wall) : performance.now();
  if (nativeFrameHistory.length) {
    const last = nativeFrameHistory[nativeFrameHistory.length - 1];
    if (n < last.frame) nativeFrameHistory.length = 0;
    else if (n === last.frame) return;
  }
  nativeFrameHistory.push({ frame: n, wall: w });
  if (nativeFrameHistory.length > 4096) nativeFrameHistory.splice(0, nativeFrameHistory.length - 4096);
}
function nativeFrameAtPerf(perf) {
  const t = Number(perf);
  if (!nativeFrameHistory.length || !Number.isFinite(t)) return null;
  let lo = 0, hi = nativeFrameHistory.length - 1, ans = null;
  while (lo <= hi) {
    const mid = (lo + hi) >> 1;
    if (nativeFrameHistory[mid].wall <= t + 1.5) { ans = nativeFrameHistory[mid].frame; lo = mid + 1; }
    else hi = mid - 1;
  }
  return ans;
}
  let nativeOptionsSig = '';
  let bridgePoll = 0;
  let frameSync = false;
  let frameSyncBusy = false;
  let recordNextFrame = 0;
  let dayActive = false;
  let dayReady = false;
  let dayFrame = -1;
  let dayReadyFrame = -1;
  let lastDayReadyFrame = -1;
  let dayLauncher = '';
  let lastBridgeState = null;
  let spaceEntryRecord = null;
  // Attempt batch state (Run N Attempts): fresh save per run, exact
  // first-cutscene -> space-entry timing, summary stats, best-run WebM video.
  let attemptBatchRunning = false;
  let attemptBatchStopRequested = false;
  let attemptBatchState = null;
  let attemptBatchBestVideoBlob = null;
  let attemptBatchBestVideoUrl = '';
  let attemptBatchBestVideoMeta = null;
  let attemptBatchBestVideoFrameTimes = [];
  let attemptBatchBestVideoSeekSeq = 0;
  let attemptBatchFrameCaptureHook = null;
  let tasOverlayFallbackAnchorFrame = null;
  let tasOverlayFallbackAnchorWall = null;
  // Configurable TAS overlay stop-after-N-space-entries timer (default 1 =
  // freeze at the first space entry; 0 = never freeze; 2+ spans mid-plan STARTs
  // in the same planner run so relay runs (several Story goals) time from the
  // first goal's cutscene to the Nth space entry).
  const TAS_OVERLAY_STOP_SPACES_KEY = 'ltf3_tas_overlay_stop_spaces_v1';
  let tasOverlayStopSpaces = 1;
  let tasOverlaySpanAnchorFrame = null;
  let tasOverlaySpanAnchorWall = null;
  let tasOverlaySpanEntries = [];
  let tasOverlayLastState = { active: false, frozen: false, frameStamp: -1, frames: 0, ms: 0, anchorFrame: null, anchorWall: null, frameText: 'Frame: 0', timeText: 'Time: 0:00.000', spaceEntries: 0, stopAfterSpaceEntries: 1, frozenEntryIndex: 0 };
  loadTasOverlayStopSpaces();
  // Event-driven SWF/planner waiters: frame, heartbeat, cutscene, screen, day,
  // cutsceneFinish, startMacro, visibility, planner events. Used instead of
  // wall-clock polling for action handoffs (START, END, DAY completion, day
  // return to shop, menu frame waits).
  const tasEventWaiters = new Set();
  let tasEventSeq = 0;
  let tasSwfScreen = '';
  let tasSwfScreenMode = '';
  let tasSwfScreenCash = null;
  let tasSwfScreenDay = null;
  let tasSwfScreenSwfFrame = null;
  let tasSwfScreenTick = -1;
  let tasSwfScreenMeta = { dayPhase: '', dayActive: false, dayReady: false, dayError: '' };
  let tasLastDayRaw = '';
  let tasLastDayState = null;
  let tasLastDayTick = -1;
  let tasLastDayEventSeq = 0;
  let tasRunPhases = { active: false, cutsceneStart: null, cutsceneSkip: null, cutsceneEnd: null, firstShopAction: null, endCommand: null, dayStart: null, launcherFire: null, spaceEntry: null };
  let tasRunFirstCutsceneRec = null;
  let lastAppliedRequestedSpeed = '';
  let traceRecording = false;
  let traceFrames = [];
  const traceStatusEl = () => $('traceStatus');
  function traceSetStatus(msg) { const el = traceStatusEl(); if (el) el.textContent = msg; }
  function traceSample(st) {
    if (!traceRecording || !st) return;
    const p = st.player || {};
    traceFrames.push({
      t: Date.now(),
      frame: st.frame ?? null,
      inGame: !!st.inGame,
      inShop: !!st.inShop,
      dayIndex: st.dayIndex ?? null,
      dayStatsLogged: !!st.dayStatsLogged,
      x: p.x ?? null,
      y: p.y ?? null,
      vx: p.vx ?? p.velX ?? null,
      vy: p.vy ?? p.velY ?? null,
      speed: p.speed ?? st.maxSpeed ?? null,
      alt: p.altitude ?? st.maxAltitude ?? null,
      distance: p.distance ?? st.maxDistanceRight ?? null,
      launcherAngleActual: st.launcherAngleActual ?? null,
      launcherAngleTarget: st.launcherAngleTarget ?? null,
      pilotRotation: st.pilotRotation ?? null,
    });
    if (traceFrames.length % 100 === 0) traceSetStatus('trace: ' + traceFrames.length + ' samples');
  }
  function startTrace() { traceFrames = []; traceRecording = true; traceSetStatus('trace: recording'); setStatus('Trace recording started.'); }
  function stopTrace() { traceRecording = false; traceSetStatus('trace: stopped (' + traceFrames.length + ')'); setStatus('Trace stopped (' + traceFrames.length + ' samples).'); }
  function exportTrace() {
    const payload = { meta: { exportedAt: new Date().toISOString(), cid: tasCid, swfUrl }, frames: traceFrames };
    const blob = new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = 'ltf3-trace-' + Date.now() + '.json';
    a.click();
    URL.revokeObjectURL(a.href);
    traceSetStatus('trace: exported (' + traceFrames.length + ')');
  }
  let recordDayArmed = false;
  let recordDayStarted = false;
  let recordWaitForPlanner = false;
  let recordAnchorFrame = -1;
  let recordAnchorKind = 'manual';

  function setStatus(msg) { statusEl.textContent = msg; }
  function setMode(msg) { modeEl.textContent = msg; }
  function fps() { return Math.max(1, Number($('fps').value) || 30); }
  function frameMs() { return 1000 / fps(); }

  function formatTimeMs(ms) {
    const totalMs = Math.max(0, Number(ms) || 0);
    const msPart = Math.floor(totalMs % 1000);
    const totalSec = Math.floor(totalMs / 1000);
    const s = totalSec % 60;
    const m = Math.floor(totalSec / 60) % 60;
    const h = Math.floor(totalSec / 3600);
    const sec = String(s).padStart(2, '0');
    const milli = String(msPart).padStart(3, '0');
    return (h > 0 ? (h + ':' + String(m).padStart(2, '0')) : String(m)) + ':' + sec + '.' + milli;
  }

  function formatTasTime(frames) {
    return formatTimeMs(Math.max(0, Number(frames) || 0) * (1000 / 30));
  }

  function tasOverlayCurrentFrame() {
    try { return Number(csStats.perFrameActive ? csStats.frame : csNowFrame()) || 0; } catch (_) { return Number(csStats.frame) || 0; }
  }
  function tasOverlayStopSpacesClamp(v) {
    const n = Number(v);
    if (!Number.isFinite(n)) return 1;
    return Math.max(0, Math.min(99, Math.trunc(n)));
  }
  function loadTasOverlayStopSpaces() {
    let n = 1;
    try {
      const raw = localStorage.getItem(TAS_OVERLAY_STOP_SPACES_KEY);
      if (raw !== null && raw !== '' && Number.isFinite(Number(raw))) n = tasOverlayStopSpacesClamp(Number(raw));
    } catch (_) {}
    tasOverlayStopSpaces = n;
    return n;
  }
  function setTasOverlayStopSpaces(v, opts) {
    const o = opts || {};
    const n = tasOverlayStopSpacesClamp(v);
    tasOverlayStopSpaces = n;
    try {
      if (o.syncInput !== false) {
        const el = $('tasOverlayStopSpaces');
        if (el && String(el.value) !== String(n)) el.value = String(n);
      }
    } catch (_) {}
    try { if (o.persist !== false) localStorage.setItem(TAS_OVERLAY_STOP_SPACES_KEY, String(n)); } catch (_) {}
    if (o.update !== false) { try { updateTasOverlay(); } catch (_) {} }
    return n;
  }
  function tasOverlaySpanPreservedForStarts() {
    // Default 1 = per-START timer that freezes at that START's first space
    // entry (existing behavior). 2+ or 0 = one overlay span across mid-plan
    // STARTs so relay runs time from the first goal's cutscene to the Nth
    // space entry.
    return tasOverlayStopSpaces !== 1;
  }
  function tasOverlayAnchor() {
    try {
      // Dedicated overlay span anchor (first cutscene of the whole planner run
      // for multi-space spans, or of the current START/attempt for the default
      // stop-after-1 behavior).
      if (tasOverlaySpanAnchorFrame !== null && tasOverlaySpanAnchorWall !== null &&
          Number.isFinite(Number(tasOverlaySpanAnchorFrame)) && Number.isFinite(Number(tasOverlaySpanAnchorWall))) {
        return { frame: Number(tasOverlaySpanAnchorFrame), wall: Number(tasOverlaySpanAnchorWall), kind: 'run-cutscene' };
      }
      if (plannerTiming && plannerTiming.cutsceneAnchorFrame !== null && plannerTiming.cutsceneAnchorFrame !== undefined &&
          plannerTiming.cutsceneAnchorWall !== null && plannerTiming.cutsceneAnchorWall !== undefined &&
          Number.isFinite(Number(plannerTiming.cutsceneAnchorFrame)) && Number.isFinite(Number(plannerTiming.cutsceneAnchorWall))) {
        return { frame: Number(plannerTiming.cutsceneAnchorFrame), wall: Number(plannerTiming.cutsceneAnchorWall), kind: 'run-cutscene' };
      }
      if (plannerTiming && plannerTiming.active) return null;
      if (tasOverlayFallbackAnchorFrame !== null && tasOverlayFallbackAnchorWall !== null &&
          Number.isFinite(Number(tasOverlayFallbackAnchorFrame)) && Number.isFinite(Number(tasOverlayFallbackAnchorWall))) {
        return { frame: Number(tasOverlayFallbackAnchorFrame), wall: Number(tasOverlayFallbackAnchorWall), kind: 'first-cutscene' };
      }
    } catch (_) {}
    return null;
  }
  function tasOverlayTimerValues(nowMs, frameOverride, captureTimeCheck) {
    const now = Number.isFinite(Number(nowMs)) ? Number(nowMs) : performance.now();
    const hasFrameOverride = frameOverride !== undefined && frameOverride !== null && Number.isFinite(Number(frameOverride));
    const stamp = hasFrameOverride ? Math.max(0, Math.trunc(Number(frameOverride))) : tasOverlayCurrentFrame();
    const a = tasOverlayAnchor();
    const limit = tasOverlayStopSpaces;
    const entryCount = tasOverlaySpanEntries.length;
    if (captureTimeCheck && a && Number.isFinite(Number(a.wall)) && now < Number(a.wall) - 1.5) {
      return {
        active: false,
        frozen: false,
        frameStamp: stamp,
        frames: 0,
        ms: 0,
        anchorFrame: a.frame,
        anchorWall: a.wall,
        anchorKind: a.kind,
        spaceEntries: entryCount,
        stopAfterSpaceEntries: limit,
        frozenEntryIndex: 0,
        frameText: 'Frame: 0',
        timeText: 'Time: 0:00.000',
      };
    }
    // Freeze the overlay at the exact Nth space-entry frame/time (default
    // N = 1 = first space entry; N = 0 keeps counting). Each recorder call from
    // SpaceIndicator stores frame/wall in tasOverlaySpanEntries; when the
    // configured count is reached the timer stops counting up and shows that
    // entry's final value (live DOM overlay and Attempt Batch burned-in video).
    // For capture-time evaluation, frames captured before that space entry
    // still show the running timer even if painted after the event arrived.
    if (limit > 0 && entryCount >= limit) {
      const ent = tasOverlaySpanEntries[limit - 1];
      const allowFreeze = !captureTimeCheck || (ent && Number.isFinite(Number(ent.wall)) && now >= Number(ent.wall) - 1.5);
      let frozen = null;
      if (ent && allowFreeze) {
        const seFrame = Number(ent.frame);
        const seWall = Number(ent.wall);
        if (a && Number.isFinite(seFrame) && Number.isFinite(seWall)) {
          frozen = { frames: Math.max(0, seFrame - a.frame), ms: Math.max(0, seWall - a.wall) };
        } else if (Number.isFinite(Number(ent.relFrame)) && Number.isFinite(Number(ent.relMs))) {
          frozen = { frames: Math.max(0, Number(ent.relFrame)), ms: Math.max(0, Number(ent.relMs)) };
        }
      }
      if (frozen) {
        return {
          active: true,
          frozen: true,
          frameStamp: stamp,
          frames: frozen.frames,
          ms: frozen.ms,
          anchorFrame: a ? a.frame : null,
          anchorWall: a ? a.wall : null,
          anchorKind: a ? a.kind : ((ent && ent.anchorKind) || ''),
          spaceEntries: entryCount,
          stopAfterSpaceEntries: limit,
          frozenEntryIndex: limit,
          frameText: 'Frame: ' + frozen.frames,
          timeText: 'Time: ' + formatTimeMs(frozen.ms),
        };
      }
    }
    if (!a) {
      return { active: false, frozen: false, frameStamp: stamp, frames: 0, ms: 0, anchorFrame: null, anchorWall: null, frameText: 'Frame: 0', timeText: 'Time: 0:00.000', spaceEntries: entryCount, stopAfterSpaceEntries: limit, frozenEntryIndex: 0 };
    }
    const frames = Math.max(0, stamp - a.frame);
    const ms = Math.max(0, now - a.wall);
    return {
      active: true,
      frozen: false,
      frameStamp: stamp,
      frames,
      ms,
      anchorFrame: a.frame,
      anchorWall: a.wall,
      anchorKind: a.kind,
      spaceEntries: entryCount,
      stopAfterSpaceEntries: limit,
      frozenEntryIndex: 0,
      frameText: 'Frame: ' + frames,
      timeText: 'Time: ' + formatTimeMs(ms),
    };
  }
  function resetTasOverlaySpaceEntries() {
    tasOverlaySpanEntries = [];
    try { updateTasOverlay(); } catch (_) {}
  }
  function resetTasOverlayRunAnchor() {
    tasOverlayFallbackAnchorFrame = null;
    tasOverlayFallbackAnchorWall = null;
    tasOverlaySpanAnchorFrame = null;
    tasOverlaySpanAnchorWall = null;
    tasOverlaySpanEntries = [];
    try { updateTasOverlay(); } catch (_) {}
  }
  function tasOverlayResetForBatchAttempt() {
    try {
      plannerTiming.cutsceneAnchorWall = null;
      plannerTiming.cutsceneAnchorFrame = null;
      plannerTiming.cutsceneBaselineIndex = csStats.totals.seen;
    } catch (_) {}
    tasResetRunPhases(false);
    resetTasOverlayRunAnchor();
  }
  let tasOverlayLastHidden = null;
  function updateTasOverlay(nowMs) {
    const show = !!(showTasOverlayEl && showTasOverlayEl.checked);
    if (tasOverlayEl && tasOverlayLastHidden !== show) {
      tasOverlayEl.hidden = !show;
      tasOverlayLastHidden = show;
    }
    const v = tasOverlayTimerValues(nowMs);
    tasOverlayLastState = v;
    if (!show) return v;
    if (tasOverlayFrameEl && tasOverlayFrameEl.textContent !== v.frameText) tasOverlayFrameEl.textContent = v.frameText;
    if (tasOverlayTimeEl && tasOverlayTimeEl.textContent !== v.timeText) tasOverlayTimeEl.textContent = v.timeText;
    return v;
  }
  function drawTasOverlayOnCanvas(ctx, canvasW, canvasH, values, scale) {
    try {
      if (!ctx || !values || values.active === false || !(canvasW > 0) || !(canvasH > 0)) return;
      const s = (Number(scale) > 0) ? Number(scale) : 1;
      const margin = Math.round(10 * s);
      const padX = Math.round(10 * s);
      const padY = Math.round(8 * s);
      const fontSize = Math.max(10, Math.round(14 * s));
      const lineH = Math.max(12, Math.round(fontSize * 1.4));
      const frameText = 'Frame: ' + (Number(values.frames) || 0);
      const timeText = 'Time: ' + formatTimeMs(Number(values.ms) || 0);
      ctx.save();
      ctx.textBaseline = 'top';
      ctx.font = fontSize + 'px Consolas, monospace';
      const tw = Math.max(ctx.measureText(frameText).width, ctx.measureText(timeText).width);
      const boxW = Math.max(Math.round(180 * s) + padX * 2, Math.ceil(tw) + padX * 2);
      const boxH = lineH * 2 + padY * 2;
      ctx.fillStyle = 'rgba(0,0,0,0.72)';
      ctx.fillRect(margin, margin, Math.min(boxW, canvasW - margin), boxH);
      ctx.strokeStyle = 'rgba(124,252,144,0.35)';
      ctx.lineWidth = Math.max(1, Math.round(s));
      ctx.strokeRect(margin + 0.5, margin + 0.5, Math.min(boxW, canvasW - margin) - 1, boxH - 1);
      ctx.fillStyle = '#7CFC90';
      ctx.font = fontSize + 'px Consolas, monospace';
      ctx.fillText(frameText, margin + padX, margin + padY);
      ctx.fillText(timeText, margin + padX, margin + padY + lineH);
      ctx.restore();
    } catch (_) {}
  }

  function tasResetRunPhases(active) {
    tasRunPhases = {
      active: !!active,
      cutsceneStart: null,
      cutsceneSkip: null,
      cutsceneEnd: null,
      firstShopAction: null,
      endCommand: null,
      dayStart: null,
      launcherFire: null,
      spaceEntry: null,
    };
    tasRunFirstCutsceneRec = null;
  }
  function tasSnapshotRunPhases(anchorFrame, spaceFrame) {
    const src = tasRunPhases || {};
    const numOrNull = (v) => (v !== null && v !== undefined && Number.isFinite(Number(v))) ? Number(v) : null;
    const phases = {
      cutsceneStart: numOrNull(src.cutsceneStart),
      cutsceneSkip: numOrNull(src.cutsceneSkip),
      cutsceneEnd: numOrNull(src.cutsceneEnd),
      firstShopAction: numOrNull(src.firstShopAction),
      endCommand: numOrNull(src.endCommand),
      dayStart: numOrNull(src.dayStart),
      launcherFire: numOrNull(src.launcherFire),
      spaceEntry: numOrNull(src.spaceEntry),
    };
    const anchor = numOrNull(anchorFrame) !== null ? numOrNull(anchorFrame) : phases.cutsceneStart;
    if (phases.cutsceneStart === null && anchor !== null) phases.cutsceneStart = anchor;
    const sf = numOrNull(spaceFrame);
    if (phases.spaceEntry === null && sf !== null) phases.spaceEntry = sf;
    const phaseOffsets = {};
    for (const k of Object.keys(phases)) {
      phaseOffsets[k] = (phases[k] !== null && anchor !== null) ? (phases[k] - anchor) : null;
    }
    return { anchorFrame: anchor, phases, phaseOffsets };
  }
  function tasEmitEvent(type, data) {
    tasEventSeq++;
    if (!tasEventWaiters.size) return null;
    const ev = Object.assign({ type, seq: tasEventSeq, frame: csStats.frame, wall: performance.now() }, data || {});
    for (const w of Array.from(tasEventWaiters)) {
      try { w.onEvent(ev); } catch (_) {}
    }
    return ev;
  }
  function waitForTasEvent(types, predicate, timeoutMs, immediateFn) {
    const list = Array.isArray(types) ? types : (types ? [types] : []);
    const match = (ev) => {
      if (list.length && list.indexOf(ev.type) < 0) return false;
      if (typeof predicate === 'function') {
        try { return !!predicate(ev); } catch (_) { return false; }
      }
      return true;
    };
    return new Promise((resolve) => {
      if (typeof immediateFn === 'function') {
        try {
          const v = immediateFn();
          if (v !== undefined && v !== false && v !== null) {
            resolve({ ok: true, immediate: true, value: v, event: null });
            return;
          }
        } catch (_) {}
      }
      let done = false;
      let timer = 0;
      const cleanup = () => {
        tasEventWaiters.delete(waiter);
        if (timer) { try { clearTimeout(timer); } catch (_) {} timer = 0; }
      };
      const waiter = {
        onEvent(ev) {
          if (done) return;
          if (!match(ev)) return;
          done = true;
          cleanup();
          resolve({ ok: true, event: ev });
        },
      };
      tasEventWaiters.add(waiter);
      const ms = Number(timeoutMs);
      if (Number.isFinite(ms) && ms > 0) {
        timer = setTimeout(() => {
          if (done) return;
          done = true;
          cleanup();
          resolve({ ok: false, timeout: true, event: null });
        }, ms);
      }
    });
  }
  // SWF -> JS push events registered by patched MainMenu.tasNotifyEvents()
  // on Main.guiTickSignal: screen changes and day-driver transitions arrive at
  // the SWF tick where they happen instead of JS polling TAS_shop/TAS_day.
  window.tasSwfScreenEvent = function(screen, tick, dayPhase, dayActive, dayReady, dayError, mode, swfFrame, cash, day) {
    try {
      const prev = tasSwfScreen;
      tasSwfScreen = String(screen == null ? '' : screen);
      if (tasSwfScreen !== 'endgame') packScreenAwaitingContinue = false;
      if (mode !== undefined && mode !== null) tasSwfScreenMode = String(mode);
      if (cash !== undefined && cash !== null && Number.isFinite(Number(cash))) tasSwfScreenCash = Number(cash);
      if (day !== undefined && day !== null && Number.isFinite(Number(day))) tasSwfScreenDay = Number(day);
      tasSwfScreenSwfFrame = (swfFrame !== undefined && swfFrame !== null && Number.isFinite(Number(swfFrame))) ? Number(swfFrame) : null;
      if (tasSwfScreen !== prev) { try { requestSwfFastApply(); } catch (_) {} }
      tasSwfScreenTick = Number(tick);
      tasSwfScreenMeta = {
        dayPhase: String(dayPhase == null ? '' : dayPhase),
        dayActive: String(dayActive) === '1' || dayActive === true,
        dayReady: String(dayReady) === '1' || dayReady === true,
        dayError: String(dayError == null ? '' : dayError),
      };
      try {
        if (tasRunPhases && tasRunPhases.active && tasSwfScreen === 'game' && prev !== 'game' && tasRunPhases.dayStart === null) {
          tasRunPhases.dayStart = csStats.frame;
        }
      } catch (_) {}
      tasEmitEvent('screen', {
        screen: tasSwfScreen,
        prevScreen: prev,
        tick: tasSwfScreenTick,
        dayPhase: tasSwfScreenMeta.dayPhase,
        dayActive: tasSwfScreenMeta.dayActive,
        dayReady: tasSwfScreenMeta.dayReady,
        dayError: tasSwfScreenMeta.dayError,
        mode: tasSwfScreenMode,
        swfFrame: (swfFrame !== undefined && swfFrame !== null && Number.isFinite(Number(swfFrame))) ? Number(swfFrame) : null,
        cash: tasSwfScreenCash,
        day: tasSwfScreenDay,
      });
      if (tasSwfScreen === 'shop' && !window.__tasPlannerRunning && !window.__tasPlannerArmed) {
        setTimeout(() => { try { refreshDayStates({ silent: true }); } catch (_) {} }, 150);
      }
    } catch (_) {}
  };
  window.tasSwfDayEvent = function(rawState, tick) {
    try {
      const raw = String(rawState == null ? '' : rawState);
      const parsed = parseShopResult(raw);
      const fields = parsed.fields || {};
      tasLastDayRaw = raw;
      tasLastDayState = parsed;
      tasLastDayTick = Number(tick);
      tasLastDayEventSeq++;
      try {
        if (tasRunPhases && tasRunPhases.active && fields.phase === 'complete' && tasRunPhases.launcherFire === null) {
          tasRunPhases.launcherFire = csStats.frame;
        }
      } catch (_) {}
      tasEmitEvent('day', { raw, ok: parsed.ok, msg: parsed.msg, fields, tick: tasLastDayTick });
    } catch (_) {}
  };
  // Accurate shop input driver completion (browser ExternalInterface push or
  // native "shop" event). Resolves the pending runAccurateShopSequence waiter.
  const tasShopSeqPending = new Map();
  let tasShopSeqCounter = 0;
  let tasLastShopSeqTrace = '';
  window.tasSwfShopEvent = function(seqId, result, trace, swfFrame) {
    try {
      const id = String(seqId == null ? '' : seqId);
      const res = String(result == null ? '' : result);
      const tr = String(trace == null ? '' : trace);
      tasLastShopSeqTrace = tr;
      const finish = tasShopSeqPending.get(id);
      if (finish) { tasShopSeqPending.delete(id); finish({ seqId: id, result: res, trace: tr, swfFrame }); }
      tasEmitEvent('shopseq', { seqId: id, result: res, trace: tr });
    } catch (_) {}
  };

  // =========================================================================
  // Native Steam Ruffle bridge (separate native ruffle_desktop.exe window)
  // =========================================================================
  function nativeDec(value) {
    try { return decodeURIComponent(String(value == null ? '' : value)); } catch (_) { return String(value == null ? '' : value); }
  }
  function nativeCall(name, ...args) {
    if (!nativeMode) return Promise.resolve('');
    const reqId = 'n' + (++nativeReqSeq).toString(36) + '_' + Date.now().toString(36);
    return new Promise((resolve) => {
      let settled = false;
      const finish = (val) => {
        if (settled) return;
        settled = true;
        try { clearTimeout(timer); } catch (_) {}
        nativePending.delete(reqId);
        resolve(val === undefined || val === null ? '' : String(val));
      };
      const timer = setTimeout(() => finish('err|msg=Native bridge timeout (' + name + ')'), 20000);
      nativePending.set(reqId, finish);
      const payload = JSON.stringify({ name: String(name), args: (args || []).map(a => (a === undefined || a === null) ? '' : String(a)), reqId });
      fetch(tasApi('/api/tas/cmd'), { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: payload })
        .catch(() => finish('err|msg=Native bridge HTTP send failed (' + name + ')'));
    });
  }
  function nativeFocusGame() {
    // Ask the local server + LTF3TASSteam.exe --focus helper to restore and
    // foreground this session's native Steam Ruffle window (title contains
    // [<cid>]). Called when Run / Run Attempt Batch is pressed so the native
    // game comes to the front automatically instead of staying behind Edge.
    if (!nativeMode) return Promise.resolve(null);
    try {
      return fetch('/api/native/focus?cid=' + encodeURIComponent(tasCid), { method: 'POST', cache: 'no-store' })
        .then(async (r) => {
          let j = null;
          try { j = await r.json(); } catch (_) { j = null; }
          if (!j || typeof j !== 'object') {
            j = { ok: false, focused: false, code: r.status, error: r.status === 404 ? 'local TAS server is outdated (missing /api/native/focus); close this launcher/game and start the latest LTF3TASSteam.exe so it uses a fresh server port' : ('HTTP ' + r.status) };
          }
          try { window.__tasLastFocusResult = j; } catch (_) {}
          if (!j.ok) {
            try { setStatus('Native window focus failed: ' + (j.error || ('code ' + j.code))); } catch (_) {}
          }
          return j;
        })
        .catch((e) => {
          const j = { ok: false, focused: false, code: 1, error: String((e && e.message) || e || 'focus request failed') };
          try { window.__tasLastFocusResult = j; } catch (_) {}
          return j;
        });
    } catch (_) { return Promise.resolve(null); }
  }
  function nativeSyncOptions(force) {
    if (!nativeMode) return;
    const autoSkip = !!($('autoSkipCutscenes')?.checked && $('predictiveSkip')?.checked);
    let fast = false;
    try { fast = shouldApplyFastSettings(); } catch (_) { fast = false; }
    const fd = (Number.isFinite(swfFixedDelta) && swfFixedDelta > 0) ? swfFixedDelta : 0;
    const sig = (autoSkip ? '1' : '0') + '|' + (fast ? '1' : '0') + '|' + String(fd);
    const changed = sig !== nativeOptionsSig;
    nativeOptionsSig = sig;
    if (!nativeConnected) return;
    if (!force && !changed) return;
    nativeCall('TAS_nativeOptions', autoSkip ? '1' : '0', fast ? '1' : '0', String(fd)).catch(() => {});
  }
  function nativeApplyCutsceneFlag(cs) {
    cs = !!cs;
    swfState.cutsceneActive = cs;
    if (nativeLastCutscene === null) {
      nativeLastCutscene = cs;
      if (cs) { try { csOnTransition(true, 'native'); } catch (_) {} }
    } else if (cs !== nativeLastCutscene) {
      nativeLastCutscene = cs;
      try { csOnTransition(cs, 'native'); } catch (_) {}
    }
  }
  function nativeApplyState(st) {
    if (!st || typeof st !== 'object') return;
    const now = performance.now();
    const wasConnected = nativeConnected;
    nativeConnected = true;
    swfLastHeartbeat = Date.now();
    nativeState = Object.assign({}, nativeState || {}, st);
    const f = Number(st.frame);
    if (Number.isFinite(f)) {
      // Native events can arrive ahead of a state POST (events carry the SWF
      // frame at which they were queued; p38 batching made their delivery
      // independent of the state POST). Only advance on a newer frame; ignore
      // stale lower state frames so they cannot roll csStats.frame/the TAS
      // overlay backwards. Accept a real SWF frame-counter reset (new SWF
      // starts near 0) so a restarted native process is still picked up.
      let frameUpdate = '';
      if (nativeLastFrameSeen < 0 || f > nativeLastFrameSeen) frameUpdate = 'advance';
      else if (f < nativeLastFrameSeen && f <= 2 && nativeLastFrameSeen > 10) frameUpdate = 'reset';
      if (frameUpdate) {
        if (frameUpdate === 'reset') {
          try { csStats.current = null; } catch (_) {}
          nativeLastCutscene = null;
          nativeFrameHistory.length = 0;
        }
        nativeLastFrameSeen = f;
        csStats.frame = f;
        csStats.perFrameActive = true;
        frame = f;
        swfState.frame = f;
        nativeRecordFrameHistory(f, now);
        const rawTicks = Number(st.rawTicks);
        if (Number.isFinite(rawTicks) && rawTicks >= 0) {
          if (nativeLastRawTicks >= 0 && rawTicks >= nativeLastRawTicks) csStats.rawAddFrameCalls += (rawTicks - nativeLastRawTicks);
          else csStats.rawAddFrameCalls = rawTicks;
          nativeLastRawTicks = rawTicks;
        }
        const cs = !!st.cutsceneActive;
        nativeApplyCutsceneFlag(cs);
        try { lagOnAcceptedFrame(now, cs); } catch (_) {}
        flushSwfFrameWaiters();
        if (f % 60 === 0) { try { renderCsUi(); } catch (_) {} }
        try { tasEmitEvent('frame', { cutsceneActive: cs }); } catch (_) {}
        try { if (showTasOverlayEl && showTasOverlayEl.checked) updateTasOverlay(now); } catch (_) {}
      }
    }
    if (st.speedMultiplier !== undefined && st.speedMultiplier !== null) {
      const sm = Number(st.speedMultiplier);
      if (Number.isFinite(sm) && sm > 0) swfState.speedMultiplier = sm;
    }
    if (st.gamePaused !== undefined && st.gamePaused !== null) {
      const wasPaused = swfState.gamePaused;
      swfState.gamePaused = !!st.gamePaused;
      if (swfState.gamePaused !== wasPaused) lagStats.lastWall = 0;
    }
    if (st.cutsceneActive !== undefined && st.cutsceneActive !== null) {
      const cs = !!st.cutsceneActive;
      swfState.cutsceneActive = cs;
      csStats.lastHeartbeatWall = now;
      csStats.lastHeartbeatUiFrame = csStats.uiFrame;
    }
    if (st.totalDays !== undefined && st.totalDays !== null) { swfState.totalDays = Number(st.totalDays) || 0; swfState.days = swfState.totalDays; }
    if (st.totalPlayTime !== undefined && st.totalPlayTime !== null) swfState.realTime = Number(st.totalPlayTime) || 0;
    if (st.totalGamesStarted !== undefined && st.totalGamesStarted !== null) swfState.totalGamesStarted = Number(st.totalGamesStarted) || 0;
    swfState.sig = 1;
    // Keep day driver fields in sync (same fields set by window.add/tasDayCall
    // responses in the browser SWF bridge).
    if (st.dayActive !== undefined) dayActive = !!st.dayActive;
    if (st.dayReady !== undefined) dayReady = !!st.dayReady;
    if (st.dayFrame !== undefined) dayFrame = Number(st.dayFrame);
    if (st.dayReadyFrame !== undefined) dayReadyFrame = Number(st.dayReadyFrame);
    if (st.dayReadyFrame !== undefined && Number(st.dayReadyFrame) >= 0) lastDayReadyFrame = Number(st.dayReadyFrame);
    if (!dayActive) { dayReadyFrame = -1; dayReady = false; dayFrame = -1; }
    if (st.dayLauncher !== undefined) dayLauncher = String(st.dayLauncher);
    if (!wasConnected) {
      bridgeAvailable = true;
      bridgeMode = 'native';
      lastPackForceSpecSent = null;
      packScreenAwaitingContinue = false;
      lastUnlockedSyncKey = '';
      scrollTableState.allOrderFromSwf = { body: false, launcher: false, stage: false, boost: false };
      if (bridgeStatusEl) bridgeStatusEl.textContent = 'connected (steam-native)';
      swfFastBridgeSeen = true;
      const label = tasGfxProfileLabel() || 'Steam native backend';
      try { setStatus('Native Steam Ruffle connected: ' + label + ' (separate native game window).'); } catch (_) {}
      try { renderRenderingUi(); } catch (_) {}
      try { syncPerfUi(); } catch (_) {}
      try { nativeSyncOptions(true); } catch (_) {}
      try {
        setTimeout(() => { try { applyProfileSetup({ silent: true }).catch(() => {}); } catch (_) {} }, 200);
      } catch (_) {}
    }
    try { syncUi(false); } catch (_) {}
  }
  function nativeNoteEventFrame(nf) {
    // Native events carry the SWF frame at which they were queued. The state
    // POST/SSE can arrive a frame later; adopt the event's (monotonic) frame
    // before handlers run so screen/day timing and the TAS overlay use the
    // SWF's actual frame. Keep nativeLastFrameSeen in sync so a stale state
    // POST cannot roll the frame counter/overlay back, and refresh the overlay
    // immediately (events do not run nativeApplyState).
    const n = Number(nf);
    if (!Number.isFinite(n) || n < 0) return;
    if (n > csStats.frame) {
      csStats.frame = n;
      frame = n;
      swfState.frame = n;
      if (n > nativeLastFrameSeen) nativeLastFrameSeen = n;
      nativeRecordFrameHistory(n, performance.now());
      try { if (showTasOverlayEl && showTasOverlayEl.checked) updateTasOverlay(performance.now()); } catch (_) {}
    }
  }
  function nativeHandleEvent(raw) {
    const parts = String(raw || '').split('~');
    const kind = parts[0];
    if (kind === 'screen') {
      const screen = nativeDec(parts[1]);
      const tick = Number(parts[2] || 0) || 0;
      const phase = nativeDec(parts[3]);
      const active = parts[4] || '0';
      const ready = parts[5] || '0';
      const err = nativeDec(parts[6]);
      const mode = parts.length > 7 ? nativeDec(parts[7]) : '';
      const swfFrame = parts.length > 8 ? Number(parts[8]) : NaN;
      const cash = parts.length > 9 ? Number(parts[9]) : NaN;
      const day = parts.length > 10 ? Number(parts[10]) : NaN;
      try { window.__tasLastNativeEvent = { kind: 'screen', sf: swfFrame, screen, t: performance.now() }; } catch (_) {}
      try { if (Number.isFinite(swfFrame)) nativeNoteEventFrame(swfFrame); } catch (_) {}
      try { window.tasSwfScreenEvent(screen, tick, phase, active, ready, err, mode, swfFrame, cash, day); } catch (_) {}
    } else if (kind === 'day') {
      const tick = Number(parts[1] || 0) || 0;
      const dayRaw = nativeDec(parts[2]);
      const swfFrame = parts.length > 3 ? Number(parts[3]) : NaN;
      try { window.__tasLastNativeEvent = { kind: 'day', sf: swfFrame, t: performance.now() }; } catch (_) {}
      try { if (Number.isFinite(swfFrame)) nativeNoteEventFrame(swfFrame); } catch (_) {}
      try { window.tasSwfDayEvent(dayRaw, tick); } catch (_) {}
    } else if (kind === 'shop') {
      const seqId = nativeDec(parts[1]);
      const result = nativeDec(parts[2]);
      const trace = nativeDec(parts[3]);
      const swfFrame = parts.length > 4 ? Number(parts[4]) : NaN;
      try { window.__tasLastNativeEvent = { kind: 'shop', sf: swfFrame, seqId, t: performance.now() }; } catch (_) {}
      try { if (Number.isFinite(swfFrame)) nativeNoteEventFrame(swfFrame); } catch (_) {}
      try { window.tasSwfShopEvent(seqId, result, trace, swfFrame); } catch (_) {}
    } else if (kind === 'cut') {
      // Cutscene active/inactive edge pushed immediately (state POSTs can be
      // coalesced while one is in flight; a 1-frame skipped cutscene must
      // still reach JS so its anchor/duration and START detection are solid).
      const active = parts[1] === '1';
      const swfFrame = parts.length > 2 ? Number(parts[2]) : NaN;
      try { window.__tasLastNativeEvent = { kind: 'cut', sf: swfFrame, active, t: performance.now() }; } catch (_) {}
      try { if (Number.isFinite(swfFrame)) nativeNoteEventFrame(swfFrame); } catch (_) {}
      try {
        nativeApplyCutsceneFlag(active);
        swfState.cutsceneActive = !!active;
        csStats.lastHeartbeatWall = performance.now();
        csStats.lastHeartbeatUiFrame = csStats.uiFrame;
        try { tasEmitEvent('frame', { cutsceneActive: !!active }); } catch (_) {}
      } catch (_) {}
    } else if (kind === 'space') {
      const evFrame = Number(parts[1]);
      const evTick = Number(parts[2] || 0) || 0;
      const evMs = Number(parts[3] || 0) || 0;
      const evAlt = Number(parts[4]);
      const evThreshold = Number(parts[5]);
      const evSpeed = Number(parts[6]);
      const evAngle = Number(parts[7]);
      const evMode = nativeDec(parts[8]);
      try { tasRecordSpaceEntry(evAlt, evThreshold, evTick, evMs, evSpeed, evAngle, evMode, Number.isFinite(evFrame) ? evFrame : csStats.frame); } catch (_) {}
    }
  }
  function nativeConnect() {
    if (!nativeMode) return;
    if (nativeEventSource) { try { nativeEventSource.close(); } catch (_) {} nativeEventSource = null; }
    if (bridgePoll) { clearInterval(bridgePoll); bridgePoll = 0; }
    if (bridgeStatusEl) bridgeStatusEl.textContent = 'connecting (steam-native)...';
    setStatus('Waiting for native Steam Ruffle (separate Steam-native game window)...');
    try {
      nativeEventSource = new EventSource('/api/native/events?cid=' + encodeURIComponent(tasCid));
    } catch (e) {
      setStatus('Native bridge EventSource failed: ' + String((e && e.message) || e));
      return;
    }
    nativeEventSource.addEventListener('state', (ev) => {
      try {
        const wasConnected = nativeConnected;
        nativeApplyState(JSON.parse(ev.data));
        if (!wasConnected && nativeConnected) { try { renderRenderingUi(); } catch (_) {} }
      } catch (_) {}
    });
    nativeEventSource.addEventListener('result', (ev) => {
      try {
        const d = JSON.parse(ev.data);
        const fn = nativePending.get(String(d.reqId || ''));
        if (fn) fn(d.value);
      } catch (_) {}
    });
    nativeEventSource.addEventListener('event', (ev) => {
      try { const d = JSON.parse(ev.data); nativeHandleEvent(d.raw); } catch (_) {}
    });
    nativeEventSource.onerror = () => {
      if (!nativeConnected && bridgeStatusEl) bridgeStatusEl.textContent = 'waiting for native Steam Ruffle... (stream reconnecting)';
    };
  }

  let syncUiLastWall = 0;
  let syncUiLastFrameText = null;
  let syncUiLastTimeText = null;
  let syncUiLastInputCount = null;
  let syncUiLastInputJson = null;
  let syncUiLastInputLogLen = -1;
  function syncUi(force) {
    const now = performance.now();
    // The legacy rAF loop called this at 30 Hz; throttle DOM writes (the
    // per-frame frame/time readouts are also pushed by bridge events) to
    // 10 Hz unless forced, and never re-stringify unchanged inputs.
    if (!force && now - syncUiLastWall < 100) return;
    syncUiLastWall = now;
    const fTxt = String(frame);
    if (syncUiLastFrameText !== fTxt) { if (frameEl) frameEl.textContent = fTxt; syncUiLastFrameText = fTxt; }
    if (timeEl) {
      const tTxt = formatTasTime(frame);
      if (syncUiLastTimeText !== tTxt) { timeEl.textContent = tTxt; syncUiLastTimeText = tTxt; }
    }
    const cnt = String(inputEvents.length);
    if (syncUiLastInputCount !== cnt) { if (inputCountEl) inputCountEl.textContent = cnt; syncUiLastInputCount = cnt; }
    if (inputLogEl && !inputLogEl.matches(':focus')) {
      // Only stringify when the input list may have changed (or is being
      // recorded/replayed); steady planner flight with no inputs skips it.
      if (syncUiLastInputJson === null || syncUiLastInputLogLen !== inputEvents.length || recording || replaying) {
        const j = JSON.stringify(inputEvents, null, 2);
        if (j !== syncUiLastInputJson) { inputLogEl.value = j; syncUiLastInputJson = j; }
        syncUiLastInputLogLen = inputEvents.length;
      }
    }
    if (showTasOverlayEl && showTasOverlayEl.checked) updateTasOverlay();
    else if (tasOverlayEl && tasOverlayLastHidden !== false) updateTasOverlay();
  }

  // SWF->JS bridge (ExternalInterface.call from patched SWF). The SWF calls window.add(sig,...)
  // as a heartbeat and receives the next queued command as return value.
  const swfCmdQueue = [];
  let swfLastHeartbeat = 0;
  let swfState = { sig: 0, gamePaused: false, days: null, totalDays: null, realTime: null, cutsceneActive: null, totalGamesStarted: null, lastCmd: 0, frame: null, speedMultiplier: 1 };
  // Per-frame TAS_setSpeed bridge (PatchFrameBridge v6): SWF calls window.addSpeed()
  // each enterFrameTick and receives the next pending multiplier (or 0 for none).
  let pendingSpeedMultiplier = null;
  let swfSpeedBridgeSeen = false;
  let lastUsedSaveSlot = null;
  // Per-frame fixed-delta request (PatchFrameBridge v7): SWF DeltaTimer.tickTimer
  // returns this constant when > 0 instead of the real-time frame delta.
  let swfFixedDelta = 0;
  let swfFixedBridgeSeen = false;

  // ---------------------------------------------------------------------------
  // Cutscene frame counter
  //
  // Purpose: prove (or disprove) that cutscene skipping happens on the first
  // available frame, and measure how long detection/skip actually takes.
  //
  // Two detection sources:
  //  - Per-frame (preferred): patched SWF calls window.addFrame(csActive) from
  //    Main.enterFrameTick every frame (PatchFrameBridge). Detection latency is
  //    then 0 frames by construction: the first addFrame call that observes
  //    csActive=true IS the cutscene's first frame as seen by JS, and the
  //    Escape dispatch below happens inside that same call.
  //  - Heartbeat fallback (older SWFs): window.add (onEachSecond, 1/sec) is the
  //    only source, so detection can lag up to ~1s (~65 game frames). The
  //    counter records that lag honestly (source='heartbeat', frames measured
  //    in UI RAF frames + heartbeat ticks) instead of pretending otherwise.
  //
  // Per cutscene we record: start frame, first-Escape frame (framesToFirstEscape),
  // total Escape attempts, end frame/duration, heartbeat seq at start/end.
  // firstFrameSkip := the first Escape was dispatched on the very frame the
  // cutscene was first observed (framesToFirstEscape === 0).
  // ---------------------------------------------------------------------------
  const csStats = {
    frame: 0,               // deduplicated SWF frame counter (addFrame mode)
    uiFrame: 0,             // JS RAF counter (fallback timing + liveness)
    rawAddFrameCalls: 0,
    heartbeats: 0,
    lastAddFrameAt: 0,      // performance.now() of last addFrame call
    lastAddFrameWall: 0,    // performance.now() of last counted frame (dedup)
    perFrameActive: false,  // true once addFrame has been seen recently
    current: null,          // active cutscene record
    records: [],            // finished cutscene records
    lastHeartbeatWall: 0,   // performance.now() of previous window.add heartbeat
    lastHeartbeatUiFrame: 0,
    gateSkips: 0,           // duplicate enterFrameTick calls dropped by window.addTickGate
    pendingEscape: null,    // predictive Escape dispatched before the cutscene record existed {frame, wall, source}
    predictiveHold: false,  // predictive Escape keydown currently held (awaiting release at cutscene end)
    totals: { seen: 0, skipped: 0, firstFrameSkips: 0, unskipped: 0, framesToFirstEscapeSum: 0, maxFramesToFirstEscape: 0, durationFramesSum: 0, maxDurationFrames: 0, escapesSent: 0, detectionLagMsSum: 0, maxDetectionLagMs: 0, detectionLagSamples: 0 },
  };
  // ---------------------------------------------------------------------------
  // Frame Lag Tracker (web-side, uses accepted SWF frame timestamps)
  // Measures wall time between consecutive accepted game frames (after the SWF
  // tick gate dedupes Ruffle's duplicate enterFrameTick calls per rendered
  // frame) and compares each interval to the expected game frame budget.
  // Normal game screens run at Global.defaultFramerate = 65 fps (15.38 ms);
  // cutscene screens set stage.frameRate = 24 (41.67 ms). Paused/hidden-tab
  // gaps are skipped so menu pauses are not reported as lag.
  // ---------------------------------------------------------------------------
  const lagStats = {
    targetFps: 65,
    cutsceneFps: 24,
    frames: 0,          // accepted SWF frames since reset (includes first baseline)
    samples: 0,         // measured frame intervals
    lagFrames: 0,       // intervals longer than expected budget
    severeFrames: 0,    // intervals longer than 2x budget
    totalMs: 0,
    totalBudgetMs: 0,
    totalExcessMs: 0,
    maxMs: 0,
    maxBudgetMs: 0,
    maxFrame: 0,
    lastMs: 0,
    lastBudgetMs: 0,
    lastWall: 0,
    lastCutsceneActive: false,
    skippedPaused: 0,
    skippedHidden: 0,
    recent: [],
    maxRecent: 50,
    lastUiAt: 0,
  };
  function lagExpectedFps(cutsceneActive) {
    const target = Number(lagStats.targetFps);
    const fps = cutsceneActive ? Number(lagStats.cutsceneFps) : target;
    return (Number.isFinite(fps) && fps > 0) ? fps : 65;
  }
  function lagFormatMs(v) {
    return (Number.isFinite(v) ? v : 0).toFixed(2);
  }
  function lagReset() {
    lagStats.frames = 0;
    lagStats.samples = 0;
    lagStats.lagFrames = 0;
    lagStats.severeFrames = 0;
    lagStats.totalMs = 0;
    lagStats.totalBudgetMs = 0;
    lagStats.totalExcessMs = 0;
    lagStats.maxMs = 0;
    lagStats.maxBudgetMs = 0;
    lagStats.maxFrame = 0;
    lagStats.lastMs = 0;
    lagStats.lastBudgetMs = 0;
    lagStats.lastWall = 0;
    lagStats.lastCutsceneActive = false;
    lagStats.skippedPaused = 0;
    lagStats.skippedHidden = 0;
    lagStats.recent = [];
    lagStats.lastUiAt = 0;
    renderLagUi();
  }
  function lagOnAcceptedFrame(now, cutsceneActive) {
    lagStats.frames++;
    if (document.hidden) {
      lagStats.lastWall = 0;
      lagStats.skippedHidden++;
      return;
    }
    if (swfState.gamePaused) {
      lagStats.lastWall = 0;
      lagStats.skippedPaused++;
      return;
    }
    const cs = !!cutsceneActive;
    const prev = lagStats.lastWall;
    lagStats.lastWall = now;
    if (!prev) { lagStats.lastCutsceneActive = cs; return; } // first frame establishes the baseline interval
    const dt = now - prev;
    if (!(dt > 0)) { lagStats.lastCutsceneActive = cs; return; }
    // The interval just measured was rendered using the previous frame's
    // screen state (cutscene 24 fps screen rate vs normal 65 fps rate).
    const prevCs = lagStats.lastCutsceneActive;
    lagStats.lastCutsceneActive = cs;
    const fps = lagExpectedFps(prevCs);
    const budget = 1000 / fps;
    lagStats.samples++;
    lagStats.totalMs += dt;
    lagStats.totalBudgetMs += budget;
    lagStats.lastMs = dt;
    lagStats.lastBudgetMs = budget;
    if (dt > lagStats.maxMs) {
      lagStats.maxMs = dt;
      lagStats.maxBudgetMs = budget;
      lagStats.maxFrame = csStats.frame;
    }
    if (dt > budget) {
      lagStats.lagFrames++;
      const over = dt - budget;
      lagStats.totalExcessMs += over;
      if (dt > budget * 2) lagStats.severeFrames++;
      lagStats.recent.push({
        frame: csStats.frame,
        ms: dt,
        budget,
        over,
        ratio: dt / budget,
        cutscene: prevCs,
        speed: Number(swfState.speedMultiplier) || 1,
      });
      if (lagStats.recent.length > lagStats.maxRecent) lagStats.recent.shift();
    }
    if (now - lagStats.lastUiAt >= 1000) {
      lagStats.lastUiAt = now;
      renderLagUi();
    }
  }
  let lagUiLastBudgetText = null;
  let lagUiLastStatsText = null;
  let lagUiLastLogText = null;
  function renderLagUi() {
    try {
      const budgetEl = $('lagBudget');
      if (budgetEl) {
        const bt = 'budget: ' + lagFormatMs(1000 / lagStats.targetFps) + ' ms @ ' + lagStats.targetFps + ' fps (cutscene ' + lagFormatMs(1000 / lagStats.cutsceneFps) + ' ms @ ' + lagStats.cutsceneFps + ' fps)';
        if (lagUiLastBudgetText !== bt) { budgetEl.textContent = bt; lagUiLastBudgetText = bt; }
      }
      const el = $('lagStats');
      if (el) {
        const s = lagStats.samples;
        const avgMs = s ? lagStats.totalMs / s : 0;
        const avgBudget = s ? lagStats.totalBudgetMs / s : 0;
        const avgFps = avgMs > 0 ? 1000 / avgMs : 0;
        const lagPct = s ? (lagStats.lagFrames / s) * 100 : 0;
        const st =
          `mode: ${csMode()} | accepted SWF frames: ${lagStats.frames} | measured intervals: ${s} | target: ${lagStats.targetFps} fps normal / ${lagStats.cutsceneFps} fps cutscene\n` +
          `avg frame: ${lagFormatMs(avgMs)} ms (${avgFps > 0 ? avgFps.toFixed(2) : '-'} fps) | avg budget: ${lagFormatMs(avgBudget)} ms | last: ${s ? lagFormatMs(lagStats.lastMs) + ' ms / ' + lagFormatMs(lagStats.lastBudgetMs) + ' ms' : '-'}\n` +
          `OVER-BUDGET frames: ${lagStats.lagFrames} (${lagPct.toFixed(2)}%) | severe >2x budget: ${lagStats.severeFrames} | total excess: ${lagFormatMs(lagStats.totalExcessMs)} ms | worst: ${s ? lagFormatMs(lagStats.maxMs) + ' ms (frame ' + lagStats.maxFrame + ', budget ' + lagFormatMs(lagStats.maxBudgetMs) + ' ms, x' + (lagStats.maxMs / Math.max(0.0001, lagStats.maxBudgetMs)).toFixed(2) + ')' : '-'}\n` +
          `skipped paused frames: ${lagStats.skippedPaused} | skipped hidden-tab frames: ${lagStats.skippedHidden} | recent lag entries kept: ${lagStats.recent.length}/${lagStats.maxRecent}`;
        if (lagUiLastStatsText !== st) { el.textContent = st; lagUiLastStatsText = st; }
      }
      const log = $('lagLog');
      if (log) {
        const lt = lagStats.recent.map(r =>
          `frame=${r.frame} dt=${lagFormatMs(r.ms)}ms budget=${lagFormatMs(r.budget)}ms over=+${lagFormatMs(r.over)}ms x${r.ratio.toFixed(2)} cutscene=${r.cutscene ? 1 : 0} speed=${r.speed}`
        ).join('\n');
        if (lagUiLastLogText !== lt) { log.value = lt; lagUiLastLogText = lt; log.scrollTop = log.scrollHeight; }
      }
    } catch (_) {}
  }
  // ---------------------------------------------------------------------------
  // Planner Action Timing panel
  // Each planner line records accepted SWF frame duration, wall ms and elapsed
  // time since the first cutscene frame of the run (anchor = first cutscene
  // record opened after plan start; fallback planner start for runs with no
  // cutscene). DAY lines are expanded into launcher fire, time during day,
  // flight duration, abort trigger/press frames, and day results (cash + flight
  // duration). Also exposed via window.tas.plannerTiming().
  // ---------------------------------------------------------------------------
  const plannerTiming = {
    active: false,
    entries: [],
    dayCounter: 0,
    sessionStartWall: 0,
    sessionStartFrame: 0,
    cutsceneBaselineIndex: 0,
    cutsceneAnchorWall: null,
    cutsceneAnchorFrame: null,
    sessionSeq: 0,
  };
  // Last recorded final DAY whose shop-return watcher is still pending.
  // Cleared when the watcher finishes or when space entry ends the day.
  let lastPendingDayTiming = null;
  function plannerTimingAnchor() {
    if (plannerTiming.cutsceneAnchorWall !== null && plannerTiming.cutsceneAnchorFrame !== null) {
      return { wall: plannerTiming.cutsceneAnchorWall, frame: plannerTiming.cutsceneAnchorFrame, kind: 'cutscene' };
    }
    return { wall: plannerTiming.sessionStartWall || performance.now(), frame: plannerTiming.sessionStartFrame || 0, kind: 'planner' };
  }
  function ptMs(ms) {
    const v = Number(ms);
    if (!Number.isFinite(v)) return '? ms';
    return (v >= 100 ? Math.round(v) : (Math.round(v * 10) / 10)) + ' ms';
  }
  function ptElapsedText(wall, frame) {
    const a = plannerTimingAnchor();
    const ms = Math.max(0, wall - a.wall);
    const f = frame - a.frame;
    const suffix = a.kind === 'cutscene' ? 'since first cutscene frame' : 'since planner start';
    return { ms, frames: f, kind: a.kind, text: ptMs(ms) + ' ' + suffix + ' (frame +' + f + ')' };
  }
  function ptElapsedMsOnly(wall) {
    const a = plannerTimingAnchor();
    const suffix = a.kind === 'cutscene' ? 'since first cutscene frame' : 'since planner start';
    return ptMs(Math.max(0, wall - a.wall)) + ' ' + suffix;
  }
  function spaceEntrySummary(rec) {
    if (!rec || !rec.seen) return 'Space entry: not reached';
    const f = Number(rec.frame);
    let s = 'Space entry: frame #' + (Number.isFinite(f) && f >= 0 ? f : '?');
    if (Number.isFinite(Number(rec.relFrame)) && rec.anchorFrame !== null && rec.anchorFrame !== undefined) {
      const label = rec.anchorKind === 'cutscene' ? 'since first cutscene frame' : 'since planner start';
      s += ' (+' + rec.relFrame + ' ' + label + ', ' + ptMs(rec.relMs) + ')';
    }
    const alt = Number(rec.alt), thr = Number(rec.threshold);
    if (Number.isFinite(alt) && Number.isFinite(thr)) s += ' | alt ' + Math.round(alt) + ' >= ' + Math.round(thr);
    if (rec.swfTick !== undefined && Number.isFinite(Number(rec.swfTick))) s += ' | SWF tick ' + rec.swfTick;
    s += ' | SpaceStage started';
    return s;
  }
  function renderSpaceEntryUi() {
    try {
      const el = $('spaceEntryStatus');
      if (el) {
        el.textContent = spaceEntrySummary(spaceEntryRecord);
        el.title = spaceEntryRecord
          ? JSON.stringify(spaceEntryRecord)
          : 'Records the exact SWF frame when SpaceIndicator triggers GameEngine.toSpaceMiniGame() (space entry / SpaceStage start).';
      }
    } catch (_) {}
  }
  function resetSpaceEntryLocal() {
    spaceEntryRecord = null;
    window.__tasSpaceEntry = null;
    renderSpaceEntryUi();
    try { updateTasOverlay(); } catch (_) {}
  }
  async function clearSpaceEntry(opts) {
    const o = opts || {};
    resetSpaceEntryLocal();
    resetTasOverlaySpaceEntries();
    renderPlannerTimingUi();
    if (hasBridge()) {
      try { await tasSpaceCall('clear', '', '', ''); } catch (_) {}
    }
    if (!o.silent) setStatus('Space entry record cleared.');
  }
  function plannerTimingBegin(opts) {
    const o = opts || {};
    plannerTiming.sessionSeq = (plannerTiming.sessionSeq || 0) + 1;
    lastPendingDayTiming = null;
    plannerTiming.active = true;
    // Mid-plan START lines keep earlier relay sections in the timing list
    // (preserveEntries) so the panel/estimate covers the whole run instead of
    // only the last goal.
    if (!o.preserveEntries) plannerTiming.entries = [];
    plannerTiming.dayCounter = 0;
    plannerTiming.sessionStartWall = performance.now();
    plannerTiming.sessionStartFrame = csStats.frame;
    plannerTiming.cutsceneBaselineIndex = csStats.totals.seen;
    plannerTiming.cutsceneAnchorWall = null;
    plannerTiming.cutsceneAnchorFrame = null;
    tasResetRunPhases(true);
    resetSpaceEntryLocal();
    if (o.preserveOverlaySpan) {
      // Multi-goal overlay span (stop-after-N space entries, N != 1): keep the
      // overlay anchor and recorded space-entry list across mid-plan STARTs.
      try { updateTasOverlay(); } catch (_) {}
    } else {
      resetTasOverlayRunAnchor();
    }
    renderPlannerTimingUi();
  }
  function plannerTimingReset() {
    plannerTiming.sessionSeq = (plannerTiming.sessionSeq || 0) + 1;
    lastPendingDayTiming = null;
    plannerTiming.active = false;
    plannerTiming.entries = [];
    plannerTiming.dayCounter = 0;
    plannerTiming.sessionStartWall = 0;
    plannerTiming.sessionStartFrame = 0;
    plannerTiming.cutsceneBaselineIndex = csStats.totals.seen;
    plannerTiming.cutsceneAnchorWall = null;
    plannerTiming.cutsceneAnchorFrame = null;
    tasResetRunPhases(false);
    resetSpaceEntryLocal();
    resetTasOverlayRunAnchor();
    renderPlannerTimingUi();
  }
  function ptNum(v) {
    if (v === undefined || v === null || v === '') return null;
    const n = Number(v);
    return Number.isFinite(n) ? n : null;
  }
  function plannerTimingPopulateDay(rec, d) {
    const anchor = plannerTimingAnchor();
    const children = [];
    const ds = d.finalDayState || null;
    const swfNow = ds ? ptNum(ds.swfNow) : null;
    const statePerfNow = ptNum(d.statePerfNow);
    const swfToPerf = (swfMs) => {
      if (!ds || swfMs === null || swfMs < 0 || swfNow === null || statePerfNow === null) return null;
      return statePerfNow - (swfNow - swfMs);
    };
    // All child "frames" are accepted SWF frames, matching the top-level
    // planner action durations (and partitioning the DAY entry: setup + fire +
    // flight + return = durationFrames). _tasTickClock values are simulation
    // ticks (they can run 2-3x faster than accepted SWF frames under fast
    // speed), so they are shown separately as "game ticks", never "frames".
    const dayReadyF = ds ? ptNum(ds.dayReadyF) : null;
    const dayDoneF = ds ? ptNum(ds.dayDoneF) : null;
    const takeoffF = ds ? ptNum(ds.takeoffF) : null;
    const resultF = ds ? ptNum(ds.resultF) : null;
    const abortTrigF = ds ? ptNum(ds.abortTrigF) : null;
    const abortPressF = ds ? ptNum(ds.abortPressF) : null;
    const dayReadyTick = ds ? ptNum(ds.dayReadyTick) : null;
    const dayDoneTick = ds ? ptNum(ds.dayDoneTick) : null;
    const dayReadyMs = ds ? ptNum(ds.dayReadyMs) : null;
    const dayDoneMs = ds ? ptNum(ds.dayDoneMs) : null;
    const dayStart = Number.isFinite(Number(rec.startFrame)) ? Number(rec.startFrame) : null;
    const dayEnd = Number.isFinite(Number(rec.endFrame)) ? Number(rec.endFrame) : null;
    let swfBase = null;
    if (Number.isFinite(Number(d.launcherEndFrame)) && dayDoneF !== null) swfBase = Number(d.launcherEndFrame) - dayDoneF;
    const swfFToTimeline = (f) => (swfBase !== null && f !== null && f >= 0) ? f + swfBase : null;
    let cursor = dayStart;
    const advanceCursorTo = (target) => {
      if (cursor === null || target === null) return null;
      const limit = dayEnd !== null ? dayEnd : target;
      const t = Math.max(cursor, Math.min(limit, target));
      const gap = t - cursor;
      cursor = t;
      return gap;
    };
    let launcherFireFrames = null;
    if (dayReadyF !== null && dayDoneF !== null && dayReadyF >= 0 && dayDoneF >= dayReadyF) {
      launcherFireFrames = dayDoneF - dayReadyF;
      const fireTicks = (dayReadyTick !== null && dayDoneTick !== null && dayReadyTick >= 0 && dayDoneTick >= dayReadyTick) ? dayDoneTick - dayReadyTick : null;
      const ms = (dayReadyMs !== null && dayDoneMs !== null && dayReadyMs >= 0 && dayDoneMs >= dayReadyMs) ? dayDoneMs - dayReadyMs : null;
      const firedPerf = swfToPerf(dayDoneMs);
      const readyTl = swfFToTimeline(dayReadyF);
      const readyGap = readyTl !== null ? Math.max(0, advanceCursorTo(readyTl)) : null;
      if (readyGap !== null && readyGap > 0) {
        children.push({ key: 'daySetup', label: 'day setup', frames: readyGap, ms: null, text: 'day setup before launcher ready: ' + readyGap + ' frame' + (readyGap === 1 ? '' : 's') });
      }
      const launcherMode = ds ? String(ds.mode || '') : '';
      const launcherAuto = !ds || launcherMode === 'none' || (launcherMode === 'click' && Number(ds.clicks || 0) <= 0);
      let txt = 'launcher fire: ' + launcherFireFrames + ' frame' + (launcherFireFrames === 1 ? '' : 's');
      if (fireTicks !== null && fireTicks !== launcherFireFrames) txt += ' (' + fireTicks + ' game tick' + (fireTicks === 1 ? '' : 's') + ')';
      if (ms !== null) txt += ' (' + ptMs(ms) + ')';
      if (firedPerf !== null) {
        const how = launcherFireFrames === 0 ? (launcherAuto ? 'auto-fired at ready ' : 'fired on ready frame ') : 'fired ';
        txt += ', ' + how + 'at ' + ptElapsedMsOnly(firedPerf);
      }
      children.push({ key: 'launcher', label: 'launcher fire', frames: launcherFireFrames, gameTicks: fireTicks, gameFrames: fireTicks, ms, elapsedMs: firedPerf !== null ? Math.max(0, firedPerf - anchor.wall) : null, text: txt });
      const doneTl = swfFToTimeline(dayDoneF);
      if (doneTl !== null) advanceCursorTo(doneTl);
    } else if (dayReadyTick !== null && dayDoneTick !== null && dayReadyTick >= 0 && dayDoneTick >= dayReadyTick) {
      // Older SWF (no accepted-frame fields): keep the data but label ticks honestly.
      const ticks = dayDoneTick - dayReadyTick;
      const ms = (dayReadyMs !== null && dayDoneMs !== null && dayReadyMs >= 0 && dayDoneMs >= dayReadyMs) ? dayDoneMs - dayReadyMs : null;
      const firedPerf = swfToPerf(dayDoneMs);
      let txt = 'launcher fire: ' + ticks + ' game tick' + (ticks === 1 ? '' : 's') + (ms !== null ? ' (' + ptMs(ms) + ')' : '');
      if (firedPerf !== null) txt += ', fired at ' + ptElapsedMsOnly(firedPerf);
      children.push({ key: 'launcher', label: 'launcher fire', frames: null, gameTicks: ticks, gameFrames: ticks, ms, elapsedMs: firedPerf !== null ? Math.max(0, firedPerf - anchor.wall) : null, text: txt });
    } else if (Number.isFinite(d.launcherEndFrame) && Number.isFinite(d.launcherStartFrame)) {
      const frames = Math.max(0, d.launcherEndFrame - d.launcherStartFrame);
      const ms = Math.max(0, d.launcherEndWall - d.launcherStartWall);
      const el = ptElapsedText(d.launcherEndWall, d.launcherEndFrame);
      launcherFireFrames = frames;
      children.push({ key: 'launcher', label: 'launcher fire', frames, ms, elapsedMs: el.ms, elapsedFrames: el.frames, text: 'launcher fire: ' + frames + ' frame' + (frames === 1 ? '' : 's') + ' (' + ptMs(ms) + '), fired at ' + el.text });
      if (cursor !== null) cursor = Math.max(cursor, Math.min(dayEnd !== null ? dayEnd : d.launcherEndFrame, d.launcherEndFrame));
    } else {
      children.push({ key: 'launcher', label: 'launcher fire', pending: !!rec.pendingDay, text: 'launcher fire: ' + (rec.pendingDay ? 'pending...' : 'not completed') });
    }
    const takeoffTick = ds ? ptNum(ds.takeoff) : null;
    const takeoffMs = ds ? ptNum(ds.takeoffMs) : null;
    const resultTick = ds ? ptNum(ds.resultFrame) : null;
    const resultMs = ds ? ptNum(ds.resultMs) : null;
    const abortTrigTick = ds ? ptNum(ds.abortTrigFrame) : null;
    const abortTrigMs = ds ? ptNum(ds.abortTrigMs) : null;
    let abortPressTick = ds ? ptNum(ds.abortPressFrame) : null;
    let abortPressMs = ds ? ptNum(ds.abortPressMs) : null;
    if ((abortPressTick === null || abortPressTick < 0) && ds) {
      abortPressTick = ptNum(ds.abortRegFrame);
      abortPressMs = ptNum(ds.abortRegMs);
    }
    // Optional launch->takeoff gap (accepted SWF frames).
    const takeoffTl = swfFToTimeline(takeoffF);
    if (cursor !== null && takeoffTl !== null && takeoffTl > cursor) {
      const gap = advanceCursorTo(takeoffTl);
      if (gap !== null && gap > 0) {
        children.push({ key: 'takeoffGap', label: 'takeoff delay', frames: gap, text: 'launch-to-takeoff delay: ' + gap + ' frame' + (gap === 1 ? '' : 's') });
      }
    }
    const takeoffCursor = cursor;
    if (d.dayReachedSpace || rec.dayReachedSpace) {
      const sRaw = d.spaceFrame !== undefined && d.spaceFrame !== null ? d.spaceFrame : (spaceEntryRecord && spaceEntryRecord.seen ? spaceEntryRecord.frame : null);
      const sf = Number.isFinite(Number(sRaw)) ? Number(sRaw) : null;
      let flightToSpaceFrames = null;
      if (takeoffCursor !== null && dayEnd !== null && dayEnd >= takeoffCursor) flightToSpaceFrames = dayEnd - takeoffCursor;
      const spaceTick = spaceEntryRecord && Number.isFinite(Number(spaceEntryRecord.swfTick)) ? Number(spaceEntryRecord.swfTick) : null;
      const flightTicks = (takeoffTick !== null && takeoffTick >= 0 && spaceTick !== null && spaceTick >= takeoffTick) ? spaceTick - takeoffTick : null;
      const flightMs = (spaceEntryRecord && Number.isFinite(Number(spaceEntryRecord.wall)) && Number.isFinite(d.launcherEndWall)) ? Math.max(0, Number(spaceEntryRecord.wall) - d.launcherEndWall) : null;
      if (flightToSpaceFrames !== null || flightTicks !== null) {
        let txt = 'flight to space: ' + (flightToSpaceFrames !== null ? (flightToSpaceFrames + ' frame' + (flightToSpaceFrames === 1 ? '' : 's')) : '? frames');
        if (flightTicks !== null && flightTicks !== flightToSpaceFrames) txt += ' (' + flightTicks + ' game tick' + (flightTicks === 1 ? '' : 's') + ')';
        if (flightMs !== null) txt += ' (' + ptMs(flightMs) + ')';
        children.push({ key: 'flightToSpace', label: 'flight to space', frames: flightToSpaceFrames, gameTicks: flightTicks, gameFrames: flightTicks, ms: flightMs, text: txt });
      }
      let txt = 'day reached space';
      if (sf !== null) txt += ' (SpaceStage started at SWF frame #' + sf + ')';
      children.push({ key: 'dayReachedSpace', label: 'day reached space', frame: sf, text: txt });
      rec.children = children;
      return;
    }
    let flightFrames = null;
    let flightGameFrames = null;
    let flightMs = null;
    let resultPerf = null;
    const resultTl = swfFToTimeline(resultF);
    if (resultF !== null && resultF >= 0 && takeoffF !== null && takeoffF >= 0 && resultF >= takeoffF) {
      flightFrames = resultF - takeoffF;
      if (takeoffTick !== null && resultTick !== null && takeoffTick >= 0 && resultTick >= takeoffTick) flightGameFrames = resultTick - takeoffTick;
      if (takeoffMs !== null && resultMs !== null && takeoffMs >= 0 && resultMs >= 0 && resultMs >= takeoffMs) flightMs = resultMs - takeoffMs;
      resultPerf = swfToPerf(resultMs);
      let txt = 'flight duration: ' + flightFrames + ' frame' + (flightFrames === 1 ? '' : 's');
      if (flightGameFrames !== null && flightGameFrames !== flightFrames) txt += ' (' + flightGameFrames + ' game tick' + (flightGameFrames === 1 ? '' : 's') + ')';
      if (flightMs !== null) txt += ' (' + ptMs(flightMs) + ')';
      if (resultPerf !== null) txt += ' - result at ' + ptElapsedMsOnly(resultPerf);
      children.push({ key: 'flight', label: 'flight duration', frames: flightFrames, gameTicks: flightGameFrames, gameFrames: flightGameFrames, ms: flightMs, elapsedMs: resultPerf !== null ? Math.max(0, resultPerf - anchor.wall) : null, text: txt });
      if (resultTl !== null) advanceCursorTo(resultTl);
    } else if (takeoffTick !== null && resultTick !== null && takeoffTick >= 0 && resultTick >= 0 && resultTick >= takeoffTick) {
      // Older SWF fallback: real raw tick delta, clearly labelled as game ticks.
      flightGameFrames = resultTick - takeoffTick;
      if (takeoffMs !== null && resultMs !== null && takeoffMs >= 0 && resultMs >= 0 && resultMs >= takeoffMs) flightMs = resultMs - takeoffMs;
      resultPerf = swfToPerf(resultMs);
      let txt = 'flight duration: ' + flightGameFrames + ' game tick' + (flightGameFrames === 1 ? '' : 's') + (flightMs !== null ? ' (' + ptMs(flightMs) + ')' : '');
      if (resultPerf !== null) txt += ' - result at ' + ptElapsedMsOnly(resultPerf);
      children.push({ key: 'flight', label: 'flight duration', frames: null, gameTicks: flightGameFrames, gameFrames: flightGameFrames, ms: flightMs, elapsedMs: resultPerf !== null ? Math.max(0, resultPerf - anchor.wall) : null, text: txt });
    } else {
      const pendingFlight = !!rec.pendingDay && !(ds && ds.abortEn === '0');
      children.push({ key: 'flight', label: 'flight duration', pending: pendingFlight, text: 'flight duration: ' + (pendingFlight ? 'pending...' : (ds && ds.abortEn === '0' ? 'no flight result recorded' : 'not available')) });
    }
    // Remaining accepted frames after the result (or after launch when no
    // result frame was recorded) through the end of this DAY entry.
    if (cursor !== null && dayEnd !== null && dayEnd > cursor) {
      const frames = dayEnd - cursor;
      if (resultTl !== null) {
        const ms = (Number.isFinite(d.shopReturnWall) && resultPerf !== null) ? Math.max(0, d.shopReturnWall - resultPerf) : null;
        const el = ptElapsedText(d.shopReturnWall, dayEnd);
        children.push({ key: 'returnToShop', label: 'return to shop', frames, ms, elapsedMs: el.ms, elapsedFrames: el.frames, text: 'result -> shop return: ' + frames + ' frame' + (frames === 1 ? '' : 's') + (ms !== null ? ' (' + ptMs(ms) + ')' : '') + ', ended at ' + el.text });
        cursor = dayEnd;
      } else {
        const ms = (Number.isFinite(d.shopReturnWall) && Number.isFinite(d.launcherEndWall)) ? Math.max(0, d.shopReturnWall - d.launcherEndWall) : null;
        const el = ptElapsedText(d.shopReturnWall, dayEnd);
        children.push({ key: 'flight', label: 'flight duration', frames, ms, elapsedMs: el.ms, elapsedFrames: el.frames, text: 'flight duration (launcher -> shop return, no result frame): ' + frames + ' frame' + (frames === 1 ? '' : 's') + (ms !== null ? ' (' + ptMs(ms) + ')' : '') + ', ended at ' + el.text });
        cursor = dayEnd;
      }
    }
    const abortRelSwf = (abortTrigF !== null && abortTrigF >= 0 && takeoffF !== null && takeoffF >= 0 && abortTrigF >= takeoffF) ? abortTrigF - takeoffF : null;
    if (abortTrigTick !== null && abortTrigTick >= 0) {
      const relTicks = takeoffTick !== null ? abortTrigTick - takeoffTick : null;
      const relMs = (takeoffMs !== null && abortTrigMs !== null && takeoffMs >= 0 && abortTrigMs >= 0) ? abortTrigMs - takeoffMs : null;
      const trigPerf = swfToPerf(abortTrigMs);
      let txt = 'abort triggered: ' + (abortRelSwf !== null ? ('+' + abortRelSwf + ' frame' + (abortRelSwf === 1 ? '' : 's') + ' after takeoff') : (relTicks !== null ? ('+' + relTicks + ' game tick' + (relTicks === 1 ? '' : 's') + ' after takeoff') : ('game tick ' + abortTrigTick)));
      txt += ' (game tick ' + abortTrigTick + ')';
      if (trigPerf !== null) txt += ' - ' + ptElapsedMsOnly(trigPerf);
      if (relMs !== null) txt += ', ' + ptMs(relMs) + ' after takeoff';
      children.push({ key: 'abortTriggered', label: 'abort triggered', frame: abortRelSwf !== null ? abortRelSwf : relTicks, frames: abortRelSwf, gameTicks: relTicks, gameTick: abortTrigTick, ms: relMs, elapsedMs: trigPerf !== null ? Math.max(0, trigPerf - anchor.wall) : null, text: txt });
    } else {
      children.push({ key: 'abortTriggered', label: 'abort triggered', pending: !!rec.pendingDay && ds && ds.abortEn === '1', text: 'abort triggered: ' + (ds && ds.abortEn === '0' ? 'not enabled' : (rec.pendingDay ? 'pending...' : 'not triggered')) });
    }
    const abortPressRelSwf = (abortPressF !== null && abortPressF >= 0 && takeoffF !== null && takeoffF >= 0 && abortPressF >= takeoffF) ? abortPressF - takeoffF : null;
    if (abortPressTick !== null && abortPressTick >= 0) {
      const relTicks = takeoffTick !== null ? abortPressTick - takeoffTick : null;
      const relMs = (takeoffMs !== null && abortPressMs !== null && takeoffMs >= 0 && abortPressMs >= 0) ? abortPressMs - takeoffMs : null;
      const pressPerf = swfToPerf(abortPressMs);
      let txt = 'abort pressed: ' + (abortPressRelSwf !== null ? ('+' + abortPressRelSwf + ' frame' + (abortPressRelSwf === 1 ? '' : 's') + ' after takeoff') : (relTicks !== null ? ('+' + relTicks + ' game tick' + (relTicks === 1 ? '' : 's') + ' after takeoff') : ('game tick ' + abortPressTick)));
      txt += ' (game tick ' + abortPressTick + ')';
      if (pressPerf !== null) txt += ' - ' + ptElapsedMsOnly(pressPerf);
      if (relMs !== null) txt += ', ' + ptMs(relMs) + ' after takeoff';
      children.push({ key: 'abortPressed', label: 'abort pressed', frame: abortPressRelSwf !== null ? abortPressRelSwf : relTicks, frames: abortPressRelSwf, gameTicks: relTicks, gameTick: abortPressTick, ms: relMs, elapsedMs: pressPerf !== null ? Math.max(0, pressPerf - anchor.wall) : null, text: txt });
    } else {
      children.push({ key: 'abortPressed', label: 'abort pressed', pending: !!rec.pendingDay && ds && ds.abortEn === '1', text: 'abort pressed: ' + (ds && ds.abortEn === '0' ? 'not enabled' : (rec.pendingDay ? 'pending...' : 'not pressed')) });
    }
    if (Number.isFinite(d.cashAfter)) {
      const cashBefore = Number.isFinite(d.cashBefore) ? d.cashBefore : null;
      const gain = cashBefore !== null ? d.cashAfter - cashBefore : null;
      let txt = 'day results: cash ' + (cashBefore !== null ? ('$' + cashBefore + ' -> ') : '') + '$' + d.cashAfter + (gain !== null ? ' (' + (gain >= 0 ? '+' : '') + '$' + gain + ')' : '');
      if (Number.isFinite(d.dayAfter) && Number.isFinite(d.dayBefore)) txt += ', day ' + d.dayBefore + ' -> ' + d.dayAfter;
      children.push({ key: 'results', label: 'day results', cashBefore, cashAfter: d.cashAfter, gain, flightFrames, flightGameFrames, flightMs, text: txt });
    } else {
      children.push({ key: 'results', label: 'day results', pending: !!rec.pendingDay, text: 'day results: ' + (rec.pendingDay ? 'waiting for flight result and return to shop...' : 'not available') });
    }
    rec.children = children;
  }
  function plannerTimingRecordDay(action, entry) {
    const d = action.dayData || {};
    const endFrame = (d.hasMoreLines && Number.isFinite(d.shopReturnFrame)) ? d.shopReturnFrame : (Number.isFinite(d.launcherEndFrame) ? d.launcherEndFrame : csStats.frame);
    const endWall = (d.hasMoreLines && Number.isFinite(d.shopReturnWall)) ? d.shopReturnWall : (Number.isFinite(d.launcherEndWall) ? d.launcherEndWall : performance.now());
    const el = ptElapsedText(endWall, endFrame);
    const rec = {
      type: 'day',
      index: plannerTiming.entries.length + 1,
      label: 'DAY ' + (d.dayNum || (plannerTiming.dayCounter + 1)),
      line: action.line,
      dayNum: d.dayNum || null,
      ok: !!entry.ok,
      status: entry.ok ? (entry.status || '') : (entry.msg || ''),
      startFrame: action.startFrame,
      startWall: action.startWall,
      endFrame,
      durationFrames: Math.max(0, endFrame - action.startFrame),
      durationMs: Math.max(0, endWall - action.startWall),
      elapsedMs: el.ms,
      elapsedFrames: el.frames,
      anchorKind: el.kind,
      children: [],
      pendingDay: !!entry.ok && !d.hasMoreLines,
    };
    plannerTimingPopulateDay(rec, d);
    plannerTiming.entries.push(rec);
    if (rec.pendingDay) {
      const seq = plannerTiming.sessionSeq;
      lastPendingDayTiming = { rec, d, seq };
      startLastDayTimingWatcher(rec, d, seq);
    }
    renderPlannerTimingUi();
    return rec;
  }
  function plannerTimingMarkDayReachedSpace(spaceRec) {
    const p = lastPendingDayTiming;
    if (!p || !p.rec || !p.rec.pendingDay) return;
    if (p.seq !== plannerTiming.sessionSeq) { lastPendingDayTiming = null; return; }
    const d = p.d || {};
    const sr = spaceRec || (spaceEntryRecord && spaceEntryRecord.seen ? spaceEntryRecord : {});
    d.dayReachedSpace = true;
    if (Number.isFinite(Number(sr.frame))) d.spaceFrame = Number(sr.frame);
    else if (Number.isFinite(Number(csStats.frame))) d.spaceFrame = Number(csStats.frame);
    if (Number.isFinite(Number(sr.wall))) d.spaceWall = Number(sr.wall);
    if (Number.isFinite(Number(sr.relFrame))) d.spaceRelFrame = Number(sr.relFrame);
    if (Number.isFinite(Number(sr.relMs))) d.spaceRelMs = Number(sr.relMs);
    p.rec.pendingDay = false;
    p.rec.dayReachedSpace = true;
    // A DAY that reaches space ends at the exact space-entry frame: extend its
    // top-level duration so the flight is counted in the planner total and the
    // launcher + flight children partition the whole DAY.
    const spaceFrame = Number.isFinite(Number(sr.frame)) ? Number(sr.frame) : (Number.isFinite(Number(csStats.frame)) ? Number(csStats.frame) : null);
    const spaceWall = Number.isFinite(Number(sr.wall)) ? Number(sr.wall) : performance.now();
    if (spaceFrame !== null && Number.isFinite(Number(p.rec.startFrame)) && spaceFrame >= Number(p.rec.startFrame)) {
      p.rec.endFrame = spaceFrame;
      p.rec.durationFrames = Math.max(0, spaceFrame - Number(p.rec.startFrame));
      p.rec.durationMs = Math.max(0, spaceWall - Number(p.rec.startWall || 0));
      const el = ptElapsedText(spaceWall, spaceFrame);
      p.rec.elapsedMs = el.ms;
      p.rec.elapsedFrames = el.frames;
      p.rec.anchorKind = el.kind;
    }
    lastPendingDayTiming = null;
    plannerTimingPopulateDay(p.rec, d);
    renderPlannerTimingUi();
  }
  async function startLastDayTimingWatcher(rec, d, seq) {
    const t0 = Date.now();
    const cleanTok = (window.__tasCleanPathState && window.__tasCleanPathState.active) ? window.__tasCleanPathState.token : null;
    const clearCleanOnce = async () => {
      if (cleanTok != null) { try { await clearCleanPathRng({ token: cleanTok }); } catch (_) {} }
    };
    const diyTok = (window.__tasDiyFullPowerState && window.__tasDiyFullPowerState.active) ? window.__tasDiyFullPowerState.token : null;
    const clearDiyOnce = async () => {
      if (diyTok != null) { try { await clearDiyFullPowerRng({ token: diyTok }); } catch (_) {} }
    };
    while (Date.now() - t0 < 180000 && seq === plannerTiming.sessionSeq) {
      await new Promise(r => setTimeout(r, 100));
      if (seq !== plannerTiming.sessionSeq || !rec.pendingDay) return;
      let dp;
      try { dp = parseShopResult(await tasDayCall('state', '', '', '')); } catch (_) { continue; }
      if (!dp.ok) continue;
      const f = dp.fields || {};
      const scr = String(f.screen || '');
      if (scr === 'space' || (spaceEntryRecord && spaceEntryRecord.seen)) {
        await clearCleanOnce();
        await clearDiyOnce();
        plannerTimingMarkDayReachedSpace(spaceEntryRecord && spaceEntryRecord.seen ? spaceEntryRecord : { frame: csStats.frame, wall: performance.now() });
        return;
      }
      if (scr !== 'shop' && scr !== 'endgame') continue;
      let sp;
      try { sp = parseShopResult(await tasShopCall('state', '', '', '')); } catch (_) { continue; }
      if (!sp.ok || String((sp.fields || {}).screen || '') !== scr) continue;
      if (scr === 'endgame') {
        let pk;
        try { pk = parseShopResult(await tasPackCall('state', '', '', '')); } catch (_) { continue; }
        if (!pk.ok || String((pk.fields || {}).active || '') !== '1') continue;
      }
      const spf = sp.fields || {};
      d.shopReturnFrame = csStats.frame;
      d.shopReturnWall = performance.now();
      d.cashAfter = Number(spf.cash);
      d.dayAfter = Number(spf.day);
      d.finalDayState = f;
      d.statePerfNow = performance.now();
      rec.pendingDay = false;
      if (lastPendingDayTiming && lastPendingDayTiming.rec === rec) lastPendingDayTiming = null;
      const el = ptElapsedText(d.shopReturnWall, d.shopReturnFrame);
      rec.endFrame = d.shopReturnFrame;
      rec.durationFrames = Math.max(0, rec.endFrame - rec.startFrame);
      rec.durationMs = Math.max(0, d.shopReturnWall - rec.startWall);
      rec.elapsedMs = el.ms;
      rec.elapsedFrames = el.frames;
      rec.anchorKind = el.kind;
      await clearCleanOnce();
      await clearDiyOnce();
      plannerTimingPopulateDay(rec, d);
      renderPlannerTimingUi();
      return;
    }
    if (!rec.pendingDay) return;
    await clearCleanOnce();
    await clearDiyOnce();
    rec.pendingDay = false;
    if (lastPendingDayTiming && lastPendingDayTiming.rec === rec) lastPendingDayTiming = null;
    plannerTimingPopulateDay(rec, d);
    renderPlannerTimingUi();
  }
  function plannerTimingRecordAction(action, entry) {
    if (action.kind === 'day' && action.dayData) return plannerTimingRecordDay(action, entry);
    const overrideFrame = Number(action.timingEndFrameOverride);
    const overrideWall = Number(action.timingEndWallOverride);
    const endFrame = Number.isFinite(overrideFrame) ? overrideFrame : csStats.frame;
    const endWall = Number.isFinite(overrideWall) ? overrideWall : performance.now();
    const el = ptElapsedText(endWall, endFrame);
    const rec = {
      type: 'action',
      index: plannerTiming.entries.length + 1,
      label: action.line,
      line: action.line,
      ok: !!entry.ok,
      status: entry.ok ? (entry.status || '') : (entry.msg || ''),
      startFrame: action.startFrame,
      startWall: action.startWall,
      endFrame,
      durationFrames: Math.max(0, endFrame - action.startFrame),
      durationMs: Math.max(0, endWall - action.startWall),
      elapsedMs: el.ms,
      elapsedFrames: el.frames,
      anchorKind: el.kind,
      children: [],
    };
    if (action.shopRealisticPlan) {
      const rp = action.shopRealisticPlan;
      let txt = 'simulated input: ' + (rp.steps || []).join(' -> ');
      if (rp.scrollExtraFrames) txt += ' (+' + rp.scrollExtraFrames + ' scroll frame' + (rp.scrollExtraFrames === 1 ? '' : 's') + ' from Shop Scroll Table)';
      rec.children.push({ key: 'shopRealistic', text: txt });
    }
    if (action.shopAccurate) {
      const sa = action.shopAccurate;
      const tr = String(sa.trace || '');
      const steps = tr ? tr.split(';').filter(Boolean) : [];
      rec.shopAccurate = { op: sa.op || '', trace: tr, seqId: sa.seqId || '' };
      const txt = 'input sequence: ' + (steps.length ? steps.join(' -> ') : '(no input events)');
      rec.children.push({ key: 'shopInputSequence', text: txt });
    }
    if (action.inputPackingSort) {
      const s = action.inputPackingSort;
      rec.inputPackingSort = Object.assign({}, s);
      const fromMode = s.from || 'price';
      const toMode = s.to || s.mode || fromMode;
      const clicks = Math.max(0, Number(s.clicks) || 0);
      const sortTxt = clicks > 0
        ? ('sort button click' + (clicks === 1 ? '' : 's') + ' ' + clicks + 'x (' + fromMode + ' -> ' + toMode + ')')
        : ('sort mode ' + toMode + ' already active');
      const rowNum = Number(s.row) || 0;
      const rowTxt = rowNum > 0
        ? ('row ' + rowNum + (rowNum <= SHOP_SCROLL_VISIBLE_ROWS ? ' (visible)' : ' (still needs scroll)'))
        : 'not in the unlocked list';
      const scrollFrames = Math.max(0, Number(s.scrollFrames) || 0);
      const baseScroll = Math.max(0, Number(s.baselineScrollFrames) || 0);
      const scrollTxt = scrollFrames + ' scroll frame' + (scrollFrames === 1 ? '' : 's');
      const baseScrollTxt = baseScroll + ' in price order';
      const save = Math.max(0, Number(s.baselineFrames) || 0) - Math.max(0, Number(s.frames) || 0);
      const saveTxt = save > 0
        ? (' (' + save + ' frame' + (save === 1 ? '' : 's') + ' saved)')
        : (save < 0 ? (' (+' + (-save) + ' frame' + (save === -1 ? '' : 's') + ')') : ' (no frame saving on this line)');
      rec.children.push({
        key: 'inputPackingSort',
        text: 'input packing: sort option - ' + sortTxt + '; ' + (s.itemName || s.itemId || 'item') + ' ' + rowTxt + ', ' + scrollTxt + ' vs ' + baseScrollTxt + saveTxt,
      });
    }
    if (action.inputPacking) {
      const pk = action.inputPacking;
      rec.inputPacking = {
        groupLines: pk.groupLines,
        groupFrames: pk.groupFrames,
        groupNormalFrames: pk.groupNormalFrames,
        normalFrames: pk.normalFrames,
        allocFrames: pk.allocFrames,
        kind: pk.kind,
        slot: pk.slot,
      };
      rec.children.push({
        key: 'inputPacking',
        text: 'input packing: ' + pk.groupLines + ' line group completes in ' + pk.groupFrames + ' frame' + (pk.groupFrames === 1 ? '' : 's') + ' instead of ' + pk.groupNormalFrames + ' (this line accounts for ' + pk.allocFrames + ' frame' + (pk.allocFrames === 1 ? '' : 's') + ')' + (pk.carrySell ? ' [carry-over quick sell: single Ctrl+click]' : ''),
      });
    }
    if (action.inputPackingSolo) {
      rec.inputPackingSolo = {
        kind: action.inputPackingSolo.kind,
        frames: action.inputPackingSolo.frames,
        normalFrames: action.inputPackingSolo.normalFrames,
      };
      if (action.inputPackingSolo.kind === 'quickSell') {
        rec.children.push({
          key: 'inputPackingQuickSell',
          text: 'input packing: same-frame Ctrl double-click quick sell (' + action.inputPackingSolo.frames + ' frame vs ' + action.inputPackingSolo.normalFrames + ')',
        });
      } else if (action.inputPackingSolo.kind === 'quickMultiInput') {
        const s = action.inputPackingSolo;
        const actName = String(s.action || 'upgrade').toLowerCase();
        const isDg = actName === 'downgrade';
        rec.inputPackingSolo.action = actName;
        rec.inputPackingSolo.levelsPerFrame = s.levelsPerFrame || 1;
        rec.inputPackingSolo.panelOpen = !!s.panelOpen;
        const modeTxt = s.panelOpen
          ? (isDg ? ' with scroll-wheel down + side UpgradeBar - button' : ' with scroll wheel + quick arrow + side UpgradeBar + button')
          : (isDg ? ' with scroll-wheel down only' : ' with scroll wheel + quick arrow');
        rec.children.push({
          key: 'inputPackingMultiInput',
          text: 'input packing: multi-input numeric ' + actName + ' (up to ' + (s.levelsPerFrame || 1) + ' level' + ((s.levelsPerFrame || 1) === 1 ? '' : 's') + '/frame' + modeTxt + '; ' + s.normalFrames + ' -> ' + s.frames + ' frame' + (s.frames === 1 ? '' : 's') + ')',
        });
      }
    }
    if (action.inputPackingEndOverlap) {
      rec.inputPackingEndOverlap = {
        pressedFrame: action.inputPackingEndOverlap.pressedFrame,
        savedFrames: action.inputPackingEndOverlap.savedFrames || 1,
      };
      rec.children.push({
        key: 'inputPackingEndOverlap',
        text: 'input packing: first Ready/Enter pressed on the previous shop line\'s final input frame (shop input first, Enter second; ' + (action.inputPackingEndOverlap.savedFrames || 1) + ' frame saved)',
      });
    }
    plannerTiming.entries.push(rec);
    renderPlannerTimingUi();
    return rec;
  }
  function renderPlannerTimingUi() {
    try {
      const statsEl = $('plannerTimingStats');
      const logEl = $('plannerTimingLog');
      if (statsEl) {
        const a = plannerTimingAnchor();
        const anchorText = (plannerTiming.cutsceneAnchorWall !== null)
          ? ('first cutscene frame #' + plannerTiming.cutsceneAnchorFrame)
          : ('planner start frame #' + plannerTiming.sessionStartFrame + ' (no cutscene yet)');
        const dayCount = plannerTiming.entries.filter(e => e.type === 'day').length;
        const totalFrames = plannerTiming.entries.reduce((a, e) => a + Math.max(0, Number(e.durationFrames) || 0), 0);
        const totalMs = plannerTiming.entries.reduce((a, e) => a + Math.max(0, Number(e.durationMs) || 0), 0);
        let statsText = 'session: ' + (plannerTiming.active ? 'active' : 'idle') + ' | actions: ' + plannerTiming.entries.length + ' | DAY entries: ' + dayCount + ' | total: ' + totalFrames + 'f (' + ptMs(totalMs) + ') | elapsed anchor: ' + anchorText;
        if (spaceEntryRecord && spaceEntryRecord.seen) {
          let se = 'frame #' + (Number.isFinite(Number(spaceEntryRecord.frame)) ? spaceEntryRecord.frame : '?');
          if (Number.isFinite(Number(spaceEntryRecord.relFrame))) se += ' (+' + spaceEntryRecord.relFrame + 'f, ' + ptMs(spaceEntryRecord.relMs) + ')';
          statsText += ' | space entry: ' + se;
        }
        statsEl.textContent = statsText;
      }
      if (logEl) {
        const lines = [];
        for (const rec of plannerTiming.entries) {
          const dur = rec.durationFrames === 0
            ? (rec.inputPacking
              ? '0 frames (packed, no extra frames) (' + ptMs(rec.durationMs) + ')'
              : '0 frames (<1 frame, sub-frame callback) (' + ptMs(rec.durationMs) + ')')
            : (rec.durationFrames + (rec.durationFrames === 1 ? ' frame (' : ' frames (') + ptMs(rec.durationMs) + ')');
          const el = ptMs(rec.elapsedMs) + (rec.anchorKind === 'cutscene' ? ' since first cutscene frame' : ' since planner start') + ' (frame +' + rec.elapsedFrames + ')';
          let head = '#' + rec.index + ' ' + rec.label + ' - ' + dur + ' [' + el + ']';
          if (!rec.ok) head += ' [FAILED' + (rec.status ? ': ' + rec.status : '') + ']';
          if (rec.dayReachedSpace) head += ' [reached space]';
          else if (rec.pendingDay) head += ' [day in progress...]';
          if (rec.inputPacking) head += ' [packed ' + rec.inputPacking.groupLines + ' lines: ' + rec.inputPacking.groupFrames + 'f total vs ' + rec.inputPacking.groupNormalFrames + 'f]';
          if (rec.inputPackingEndOverlap) head += ' [END overlap: -' + (rec.inputPackingEndOverlap.savedFrames || 1) + 'f]';
          lines.push(head);
          for (const ch of (rec.children || [])) lines.push('    ' + ch.text);
        }
        if (spaceEntryRecord && spaceEntryRecord.seen) {
          if (lines.length) lines.push('');
          let txt = 'SPACE ENTRY (SpaceStage start) - frame #' + (Number.isFinite(Number(spaceEntryRecord.frame)) ? spaceEntryRecord.frame : '?');
          if (Number.isFinite(Number(spaceEntryRecord.relFrame)) && spaceEntryRecord.anchorFrame !== null && spaceEntryRecord.anchorFrame !== undefined) {
            const label = spaceEntryRecord.anchorKind === 'cutscene' ? 'since first cutscene frame' : 'since planner start';
            txt += ' | +' + spaceEntryRecord.relFrame + ' ' + label + ' (' + ptMs(spaceEntryRecord.relMs) + ')';
          }
          const alt = Number(spaceEntryRecord.alt), thr = Number(spaceEntryRecord.threshold);
          if (Number.isFinite(alt) && Number.isFinite(thr)) txt += ' | alt ' + Math.round(alt) + ' >= ' + Math.round(thr);
          lines.push(txt);
        }
        logEl.value = lines.join('\n');
        logEl.scrollTop = logEl.scrollHeight;
      }
      try { renderSplitGeneratorFromTiming(); } catch (_) {}
    } catch (_) {}
  }
  // ---------------------------------------------------------------------------
  // Human Split Generator panel
  // Turns the latest completed Planner Action Timing run into human splits for
  // a target wall-clock time. Baseline time is nominal accepted-SWF frame time
  // (65 fps normal game frames, 24 fps cutscene frames); lost/burned frames are
  // costed as normal 65 fps frames so the frame budget is deterministic and the
  // planned cumulative splits always stay inside the target. Burned frames are
  // distributed deterministically by largest remainder over split measures:
  // unweighted = max(1, TAS split frames), weighted = that x editable weight.
  // ---------------------------------------------------------------------------
  const SPLIT_NORMAL_FPS = 65;
  const SPLIT_CUTSCENE_FPS = 24;
  const SPLIT_NORMAL_FRAME_MS = 1000 / SPLIT_NORMAL_FPS;
  const SPLIT_CUTSCENE_FRAME_MS = 1000 / SPLIT_CUTSCENE_FPS;
  const SPLIT_TIME_EPS_MS = 1e-7;
  const splitGenerator = {
    signature: null,
    meta: [],
    weights: {},
    lastResult: null,
    lastError: '',
  };
  function parseSplitTargetTime(raw) {
    let s = (raw === null || raw === undefined) ? '' : String(raw).trim().toLowerCase();
    if (!s) return { ok: false, error: 'Enter a target time (for example 5.000, 0:05.000, or 0:00:05.000).' };
    s = s.replace(/,/g, '').replace(/^(?:sub|under)\s+/, '').trim();
    if (s.startsWith('<=')) s = s.slice(2).trim();
    else if (s.startsWith('<')) s = s.slice(1).trim();
    s = s.replace(/\s*(?:seconds?|secs?|s)$/i, '').trim();
    const fracMs = (f) => (f ? Number('0.' + f) * 1000 : 0);
    let ms = null, m;
    if ((m = /^(\d+(?:\.\d+)?)$/.exec(s))) {
      ms = Number(m[1]) * 1000;
    } else if ((m = /^(\d+):(\d{1,2})(?:\.(\d+))?$/.exec(s))) {
      const min = Number(m[1]), sec = Number(m[2]);
      if (sec >= 60) return { ok: false, error: 'Target time seconds must be below 60 in m:ss format.' };
      ms = (min * 60 + sec) * 1000 + fracMs(m[3]);
    } else if ((m = /^(\d+):(\d{1,2}):(\d{1,2})(?:\.(\d+))?$/.exec(s))) {
      const h = Number(m[1]), min = Number(m[2]), sec = Number(m[3]);
      if (min >= 60 || sec >= 60) return { ok: false, error: 'Target time minutes/seconds must be below 60 in h:mm:ss format.' };
      ms = (h * 3600 + min * 60 + sec) * 1000 + fracMs(m[4]);
    } else {
      return { ok: false, error: 'Enter target time as seconds (5.000) or m:ss.mmm (0:05.000), or h:mm:ss.mmm.' };
    }
    if (!Number.isFinite(ms) || !(ms > 0)) return { ok: false, error: 'Target time must be greater than zero.' };
    return { ok: true, ms, text: formatTimeMs(ms), raw: String(raw) };
  }
  function splitKeyFor(rec, i) {
    const n = Number(rec && rec.index);
    return (Number.isFinite(n) && n > 0) ? String(Math.trunc(n)) : String((i || 0) + 1);
  }
  function splitKindLabel(rec) {
    const label = String((rec && (rec.label || rec.line)) || '').trim();
    if (rec && rec.type === 'day') return 'DAY';
    if (/^START\b/i.test(label)) return 'START';
    if (/^open\s+pack\b/i.test(label)) return 'open pack';
    if (/^(END|READY|NEXT\s+DAY)\b/i.test(label)) return 'END/Ready';
    if (/^(body|launcher|stage\s*\d+|boost\s*\d+)\s+(buy|sell|upgrade|downgrade|copy)\b/i.test(label)) return 'shop input';
    return 'action';
  }
  function splitHeuristicWeight(rec) {
    const k = splitKindLabel(rec);
    if (k === 'shop input') return 2.0;
    if (k === 'END/Ready') return 1.5;
    if (k === 'open pack') return 1.5;
    if (k === 'DAY') return 1.0;
    if (k === 'START') return 0.5;
    return 1.0;
  }
  function splitTimingSourceValue() {
    return ($('splitTimingSource') && String($('splitTimingSource').value || '').toLowerCase() === 'best') ? 'best' : 'live';
  }
  function attemptBatchBestAttemptForTiming() {
    const st = attemptBatchState;
    if (!st || !Array.isArray(st.attempts)) return null;
    let best = null;
    for (const a of st.attempts) {
      if (a && a.ok && Number.isFinite(Number(a.ms)) && attemptBatchAttemptIsBetter(a, best)) best = a;
    }
    return best;
  }
  function getSplitTimingSourceData(sourceSel) {
    const src = (sourceSel === 'best') ? 'best' : 'live';
    if (src === 'best') {
      const best = attemptBatchBestAttemptForTiming();
      if (!best) return { ok: false, source: 'best', error: 'No timed Attempt Batch best run yet. Run Attempt Batch first, or select Latest planner timing.' };
      const timing = best.timing;
      if (!timing || !Array.isArray(timing.entries) || !timing.entries.length) {
        return { ok: false, source: 'best', attemptIndex: best.index, error: 'Best Attempt Batch run #' + best.index + ' has no planner action timing snapshot. Re-run Attempt Batch with this build to capture per-attempt timing.' };
      }
      const snapshot = cloneAttemptBatchTimingSnapshot(timing);
      if (!snapshot || !Array.isArray(snapshot.entries) || !snapshot.entries.length) {
        return { ok: false, source: 'best', attemptIndex: best.index, error: 'Best Attempt Batch run #' + best.index + ' timing snapshot could not be read.' };
      }
      const spaceEntry = snapshot.spaceEntry || null;
      const timelineOpts = {
        entries: snapshot.entries,
        anchorFrame: snapshot.anchorFrame,
        anchorKind: snapshot.anchorKind || 'cutscene',
        anchorWall: snapshot.anchorWall,
        spaceEntry,
        runEndWall: (spaceEntry && Number.isFinite(Number(spaceEntry.wall))) ? Number(spaceEntry.wall) : null,
        cutsceneIntervals: Array.isArray(snapshot.cutsceneIntervals) ? snapshot.cutsceneIntervals : [],
        recordedWallMs: (snapshot.recordedWallMs !== null && snapshot.recordedWallMs !== undefined && Number.isFinite(Number(snapshot.recordedWallMs)))
          ? Number(snapshot.recordedWallMs)
          : (Number.isFinite(Number(best.ms)) ? Number(best.ms) : null),
      };
      return {
        ok: true, source: 'best', attempt: best, attemptIndex: best.index, attemptMs: best.ms, attemptFrames: best.frames,
        label: 'Best Attempt Batch run #' + best.index,
        entries: snapshot.entries,
        namespace: 'best:' + best.index + ':' + Number(best.ms) + ':' + Number(best.frames) + ':' + snapshot.entries.length + ':' + (snapshot.capturedWall || 0),
        timelineOpts,
        computeMeta: { source: 'best', sourceAttemptIndex: best.index, sourceAttemptMs: best.ms, sourceAttemptFrames: best.frames },
      };
    }
    return {
      ok: true, source: 'live', label: 'Latest Planner Action Timing',
      entries: plannerTiming.entries || [],
      namespace: 'live',
      timelineOpts: {},
      computeMeta: { source: 'live', sourceAttemptIndex: null, sourceAttemptMs: null, sourceAttemptFrames: null },
    };
  }
  function collectSplitCutsceneIntervals(override) {
    const raw = [];
    if (Array.isArray(override)) {
      for (const item of override) raw.push(item);
    } else {
      for (const rec of (csStats.records || [])) raw.push(rec);
      const cur = csStats.current;
      if (cur) {
        const s = Number(cur.startFrame);
        const e = (cur.endFrame !== null && cur.endFrame !== undefined && Number.isFinite(Number(cur.endFrame))) ? Number(cur.endFrame) : Number(csStats.frame);
        raw.push({ startFrame: s, endFrame: e });
      }
    }
    const arr = [];
    for (const item of raw) {
      let s = NaN, e = NaN;
      if (Array.isArray(item)) { s = Number(item[0]); e = Number(item[1]); }
      else if (item) {
        s = Number(item.startFrame !== undefined ? item.startFrame : item.start);
        e = Number(item.endFrame !== undefined ? item.endFrame : item.end);
      }
      if (Number.isFinite(s) && Number.isFinite(e) && e > s) arr.push([s, e]);
    }
    arr.sort((a, b) => (a[0] - b[0]) || (a[1] - b[1]));
    const merged = [];
    for (const seg of arr) {
      if (merged.length && seg[0] <= merged[merged.length - 1][1]) merged[merged.length - 1][1] = Math.max(merged[merged.length - 1][1], seg[1]);
      else merged.push(seg.slice());
    }
    return merged;
  }
  function splitCutsceneFramesInRange(start, end, intervals) {
    let n = 0;
    for (const seg of (intervals || [])) {
      const lo = Math.max(start, seg[0]);
      const hi = Math.min(end, seg[1]);
      if (hi > lo) n += (hi - lo);
    }
    return Math.min(Math.max(0, end - start), Math.max(0, n));
  }
  function buildSplitTimeline(opts) {
    const o = opts || {};
    const usingLive = !Array.isArray(o.entries);
    const entries = usingLive ? (plannerTiming.entries || []) : o.entries;
    if (!entries.length) return { ok: false, error: 'No planner action timing entries yet. Run a planner plan first.' };
    for (let i = 0; i < entries.length; i++) {
      const r = entries[i];
      if (r && r.ok === false) {
        return { ok: false, error: 'Planner timing entry #' + (r.index || (i + 1)) + ' failed' + ((r.label || r.line) ? ' (' + String(r.label || r.line).slice(0, 80) + ')' : '') + '; generate splits from a completed run.' };
      }
    }
    const last = entries[entries.length - 1];
    const liveSpace = (usingLive && spaceEntryRecord && spaceEntryRecord.seen) ? spaceEntryRecord : null;
    const spaceRec = (o.spaceEntry !== undefined) ? o.spaceEntry : liveSpace;
    if (last && last.pendingDay && !(spaceRec && spaceRec.seen)) {
      return { ok: false, error: 'Final DAY is still in progress; wait for space entry/day results before generating splits.' };
    }
    let anchorFrame = NaN, anchorKind = '';
    if (o.anchorFrame !== undefined && o.anchorFrame !== null && o.anchorFrame !== '' && Number.isFinite(Number(o.anchorFrame))) {
      anchorFrame = Number(o.anchorFrame);
      anchorKind = o.anchorKind || 'cutscene';
    } else if (usingLive) {
      if (plannerTiming.cutsceneAnchorFrame !== null && plannerTiming.cutsceneAnchorFrame !== undefined && Number.isFinite(Number(plannerTiming.cutsceneAnchorFrame))) {
        anchorFrame = Number(plannerTiming.cutsceneAnchorFrame);
        anchorKind = 'cutscene';
      } else {
        anchorFrame = Number(plannerTiming.sessionStartFrame);
        anchorKind = 'planner';
      }
    } else {
      anchorFrame = Number(entries[0] && entries[0].startFrame);
      anchorKind = o.anchorKind || 'planner';
    }
    if (!Number.isFinite(anchorFrame)) return { ok: false, error: 'Run timing has no valid anchor frame; cannot generate splits.' };
    if (o.anchorKind) anchorKind = o.anchorKind;
    let runEndFrame = NaN;
    if (o.runEndFrame !== undefined && o.runEndFrame !== null && o.runEndFrame !== '' && Number.isFinite(Number(o.runEndFrame))) runEndFrame = Number(o.runEndFrame);
    else if (spaceRec && spaceRec.seen && Number.isFinite(Number(spaceRec.frame))) runEndFrame = Number(spaceRec.frame);
    else if (last && Number.isFinite(Number(last.endFrame))) runEndFrame = Number(last.endFrame);
    if (!Number.isFinite(runEndFrame)) return { ok: false, error: 'Run timing has no valid end frame; cannot generate splits.' };
    if (runEndFrame < anchorFrame) return { ok: false, error: 'Run end frame #' + runEndFrame + ' is before anchor frame #' + anchorFrame + '.' };
    const intervals = (o.cutsceneIntervals !== undefined)
      ? collectSplitCutsceneIntervals(o.cutsceneIntervals)
      : (usingLive ? collectSplitCutsceneIntervals(null) : []);
    const entryWalls = Array.isArray(o.entryWallsMs) ? o.entryWallsMs : null;
    const rawWallEndFor = (rec, i) => {
      if (entryWalls && Number.isFinite(Number(entryWalls[i]))) return Number(entryWalls[i]);
      if (rec && Number.isFinite(Number(rec.endWall))) return Number(rec.endWall);
      if (rec && Number.isFinite(Number(rec.startWall)) && Number.isFinite(Number(rec.durationMs))) return Number(rec.startWall) + Number(rec.durationMs);
      return NaN;
    };
    let anchorWall = NaN, runEndWall = NaN;
    if (o.anchorWall !== undefined && o.anchorWall !== null && Number.isFinite(Number(o.anchorWall))) anchorWall = Number(o.anchorWall);
    else if (usingLive) {
      if (anchorKind === 'cutscene' && plannerTiming.cutsceneAnchorWall !== null && plannerTiming.cutsceneAnchorWall !== undefined && Number.isFinite(Number(plannerTiming.cutsceneAnchorWall))) anchorWall = Number(plannerTiming.cutsceneAnchorWall);
      else if (Number.isFinite(Number(plannerTiming.sessionStartWall))) anchorWall = Number(plannerTiming.sessionStartWall);
    }
    if (o.runEndWall !== undefined && o.runEndWall !== null && Number.isFinite(Number(o.runEndWall))) runEndWall = Number(o.runEndWall);
    else if (usingLive && spaceRec && spaceRec.seen && Number.isFinite(Number(spaceRec.wall))) runEndWall = Number(spaceRec.wall);
    else if (usingLive && spaceRec && spaceRec.seen && Number.isFinite(Number(spaceRec.relMs)) && Number.isFinite(anchorWall)) runEndWall = anchorWall + Number(spaceRec.relMs);
    else if (usingLive && last) {
      const lw = rawWallEndFor(last, entries.length - 1);
      if (Number.isFinite(lw)) runEndWall = lw;
    }
    const wallModeOk = Number.isFinite(anchorWall) && Number.isFinite(runEndWall) && runEndWall >= anchorWall;
    const wallSegs = [];
    let wallComplete = wallModeOk;
    let prevWall = anchorWall;
    const splits = [];
    let prev = anchorFrame;
    let cumCut = 0;
    for (let i = 0; i < entries.length; i++) {
      const rec = entries[i] || {};
      const isLast = i === entries.length - 1;
      const rawEndNum = Number(rec.endFrame);
      const rawEnd = Number.isFinite(rawEndNum) ? rawEndNum : prev;
      let boundary;
      if (isLast) boundary = Math.max(prev, runEndFrame);
      else boundary = Math.max(prev, Math.min(runEndFrame, rawEnd));
      if (boundary > runEndFrame) boundary = Math.max(prev, runEndFrame);
      const frames = Math.max(0, boundary - prev);
      const cutsceneFrames = splitCutsceneFramesInRange(prev, boundary, intervals);
      const normalFrames = Math.max(0, frames - cutsceneFrames);
      const nominalMs = cutsceneFrames * SPLIT_CUTSCENE_FRAME_MS + normalFrames * SPLIT_NORMAL_FRAME_MS;
      let wallMs = null;
      if (wallModeOk) {
        let wEnd = null;
        if (isLast) wEnd = runEndWall;
        else {
          const rawW = rawWallEndFor(rec, i);
          if (Number.isFinite(rawW)) wEnd = Math.max(prevWall, Math.min(runEndWall, rawW));
        }
        if (wEnd !== null && Number.isFinite(wEnd)) {
          wallMs = Math.max(0, wEnd - prevWall);
          prevWall = wEnd;
        } else {
          wallComplete = false;
        }
      }
      wallSegs.push(wallMs);
      const key = splitKeyFor(rec, i);
      const indexNum = Number(rec.index);
      const children = Array.isArray(rec.children)
        ? rec.children.map(ch => (ch && ch.text !== undefined && ch.text !== null) ? String(ch.text) : '').filter(Boolean)
        : [];
      splits.push({
        key,
        index: (Number.isFinite(indexNum) && indexNum > 0) ? Math.trunc(indexNum) : (i + 1),
        label: String(rec.label || rec.line || ('action ' + (i + 1))),
        line: String(rec.line || rec.label || ''),
        type: String(rec.type || 'action'),
        kind: splitKindLabel(rec),
        heuristicWeight: splitHeuristicWeight(rec),
        startFrame: prev,
        endFrame: boundary,
        frames,
        cutsceneFrames,
        normalFrames,
        nominalMs,
        wallMs: null,
        cumulativeFrames: boundary - anchorFrame,
        cumulativeNominalMs: 0,
        cumulativeWallMs: null,
        children,
        dayReachedSpace: !!rec.dayReachedSpace,
      });
      cumCut += cutsceneFrames;
      prev = boundary;
    }
    let cumulativeNominalMs = 0;
    let cumulativeFrames = 0;
    for (const s of splits) {
      cumulativeNominalMs += s.nominalMs;
      cumulativeFrames += s.frames;
      s.cumulativeFrames = cumulativeFrames;
      s.cumulativeNominalMs = cumulativeNominalMs;
    }
    const baselineFrames = runEndFrame - anchorFrame;
    const baselineCutsceneFrames = Math.min(baselineFrames, cumCut);
    const baselineNormalFrames = Math.max(0, baselineFrames - baselineCutsceneFrames);
    const baselineNominalMs = cumulativeNominalMs;
    const requestedWall = (o.recordedWallMs !== undefined && o.recordedWallMs !== null && Number.isFinite(Number(o.recordedWallMs))) ? Math.max(0, Number(o.recordedWallMs)) : null;
    let recordedWallMs = requestedWall;
    if (recordedWallMs === null) {
      if (wallComplete) recordedWallMs = Math.max(0, runEndWall - anchorWall);
      else if (spaceRec && spaceRec.seen && Number.isFinite(Number(spaceRec.relMs))) recordedWallMs = Math.max(0, Number(spaceRec.relMs));
    }
    if (recordedWallMs !== null && Number.isFinite(recordedWallMs)) {
      let segs = wallComplete ? wallSegs.slice() : [];
      let sumSeg = segs.reduce((a, b) => a + (Number.isFinite(b) ? b : 0), 0);
      if (!wallComplete || !(sumSeg > 0)) {
        const totalNom = splits.reduce((a, s) => a + s.nominalMs, 0);
        segs = (totalNom > 0)
          ? splits.map(s => recordedWallMs * s.nominalMs / totalNom)
          : splits.map(() => recordedWallMs / Math.max(1, splits.length));
        sumSeg = segs.reduce((a, b) => a + b, 0);
      }
      if (sumSeg > 0 && Math.abs(sumSeg - recordedWallMs) > 1e-6) {
        const kScale = recordedWallMs / sumSeg;
        segs = segs.map(v => v * kScale);
      }
      let cumW = 0;
      for (let i = 0; i < splits.length; i++) {
        splits[i].wallMs = Math.max(0, Number(segs[i]) || 0);
        cumW += splits[i].wallMs;
        splits[i].cumulativeWallMs = cumW;
      }
    } else {
      recordedWallMs = null;
      for (const s of splits) { s.wallMs = null; s.cumulativeWallMs = null; }
    }
    return {
      ok: true, usingLive, entries, splits, intervals, anchorFrame, anchorKind, runEndFrame,
      spaceEntry: spaceRec || null, noSpace: !(spaceRec && spaceRec.seen),
      baselineFrames, baselineCutsceneFrames, baselineNormalFrames, baselineNominalMs, recordedWallMs,
      anchorWall: Number.isFinite(anchorWall) ? anchorWall : null,
      runEndWall: Number.isFinite(runEndWall) ? runEndWall : null,
    };
  }
  function splitMaxBurnFramesForCost(diffMs, frameCostMs, strict) {
    const cost = Number(frameCostMs);
    if (!(Number.isFinite(cost) && cost > 0)) return { feasible: false, frames: 0 };
    if (strict) {
      if (!(diffMs > SPLIT_TIME_EPS_MS)) return { feasible: false, frames: 0 };
      const r = diffMs / cost;
      let k = Math.floor(r);
      const nearest = Math.round(r);
      const tol = 1e-9 * Math.max(1, r);
      if (nearest >= 1 && Math.abs(r - nearest) <= tol) k = nearest - 1;
      if (k < 0) k = 0;
      return { feasible: true, frames: k };
    }
    if (diffMs < -SPLIT_TIME_EPS_MS) return { feasible: false, frames: 0 };
    if (diffMs <= SPLIT_TIME_EPS_MS) return { feasible: true, frames: 0 };
    const r = diffMs / cost;
    let k = Math.floor(r);
    const nearest = Math.round(r);
    const tol = 1e-9 * Math.max(1, r);
    if (Math.abs(r - nearest) <= tol) k = nearest;
    if (k < 0) k = 0;
    return { feasible: true, frames: k };
  }
  function splitMaxBurnFrames(diffMs, strict) {
    return splitMaxBurnFramesForCost(diffMs, SPLIT_NORMAL_FRAME_MS, strict);
  }
  function allocateSplitBurnBudget(total, measures) {
    const n = measures.length;
    const out = new Array(n).fill(0);
    if (!n || total <= 0) return out;
    const clean = measures.map(m => (Number.isFinite(m) && m > 0) ? m : 0);
    let sum = clean.reduce((a, b) => a + b, 0);
    let use = clean;
    if (!(sum > 0)) { use = clean.map(() => 1); sum = n; }
    let used = 0;
    const fracs = [];
    for (let i = 0; i < n; i++) {
      const raw = (total * use[i]) / sum;
      const base = Math.floor(raw);
      out[i] = base;
      used += base;
      fracs.push({ i, frac: raw - base });
    }
    let rem = Math.max(0, total - used);
    const cand = fracs.filter(x => use[x.i] > 0).sort((a, b) => (b.frac - a.frac) || (a.i - b.i));
    for (let k = 0; rem > 0; k++, rem--) {
      if (cand.length) out[cand[k % cand.length].i]++;
      else out[k % n]++;
    }
    return out;
  }
  function splitResolveWeight(split, i, o) {
    let raw;
    if (Array.isArray(o.weights)) raw = o.weights[i];
    else if (o.weights && Object.prototype.hasOwnProperty.call(o.weights, split.key)) raw = o.weights[split.key];
    else if (!Array.isArray(o.entries)) raw = splitGenerator.weights[split.key];
    if (raw === undefined || raw === null || raw === '') return split.heuristicWeight;
    const n = Number(raw);
    return (Number.isFinite(n) && n >= 0) ? n : split.heuristicWeight;
  }
  function computeHumanSplits(opts) {
    const o = opts || {};
    const targetInput = (o.target !== undefined) ? o.target : (($('splitTarget') && $('splitTarget').value) || '5.000');
    const strict = (o.strict !== undefined) ? !!o.strict : ($('splitStrict') ? !!$('splitStrict').checked : true);
    const weighted = (o.weighted !== undefined) ? !!o.weighted : ($('splitWeighted') ? !!$('splitWeighted').checked : false);
    let basisRaw = String(o.basis !== undefined ? o.basis : (($('splitBasis') && $('splitBasis').value) || 'recorded')).trim().toLowerCase();
    if (basisRaw === 'wall' || basisRaw === 'actual' || basisRaw === 'recorded-wall' || basisRaw === 'recorded_wall') basisRaw = 'recorded';
    else if (basisRaw === 'native' || basisRaw === 'nominal-native' || basisRaw === 'nominal_native') basisRaw = 'nominal';
    const requestedBasis = (basisRaw === 'nominal') ? 'nominal' : 'recorded';
    const parsedTarget = parseSplitTargetTime(targetInput);
    if (!parsedTarget.ok) return { ok: false, error: parsedTarget.error, targetError: true };
    const timeline = buildSplitTimeline(o);
    if (!timeline.ok) return { ok: false, error: timeline.error, timelineError: true };
    const targetMs = parsedTarget.ms;
    const source = (o.source === 'best') ? 'best' : ((o.source === 'live') ? 'live' : (Array.isArray(o.entries) ? 'custom' : 'live'));
    const sourceAttemptIndex = (o.sourceAttemptIndex !== null && o.sourceAttemptIndex !== undefined && Number.isFinite(Number(o.sourceAttemptIndex))) ? Number(o.sourceAttemptIndex) : null;
    const sourceAttemptMs = (o.sourceAttemptMs !== null && o.sourceAttemptMs !== undefined && Number.isFinite(Number(o.sourceAttemptMs))) ? Number(o.sourceAttemptMs) : null;
    const sourceAttemptFrames = (o.sourceAttemptFrames !== null && o.sourceAttemptFrames !== undefined && Number.isFinite(Number(o.sourceAttemptFrames))) ? Number(o.sourceAttemptFrames) : null;
    let sourceDesc;
    if (source === 'best') {
      sourceDesc = 'Best Attempt Batch run #' + (sourceAttemptIndex !== null ? sourceAttemptIndex : '?');
      if (sourceAttemptFrames !== null || sourceAttemptMs !== null) {
        const bits = [];
        if (sourceAttemptFrames !== null) bits.push(sourceAttemptFrames + ' frames');
        if (sourceAttemptMs !== null) bits.push(formatTimeMs(sourceAttemptMs) + ' wall');
        sourceDesc += ' (' + bits.join(', ') + ')';
      }
    } else if (source === 'live') {
      sourceDesc = 'Latest Planner Action Timing';
    } else {
      sourceDesc = 'Custom timing entries';
    }
    const nominalMs = timeline.baselineNominalMs;
    const recordedMs = (Number.isFinite(timeline.recordedWallMs) && timeline.recordedWallMs > 0) ? timeline.recordedWallMs : null;
    let basisUsed = requestedBasis;
    let basisFallback = false;
    if (basisUsed === 'recorded' && (recordedMs === null || !(timeline.baselineFrames > 0))) {
      basisUsed = 'nominal';
      basisFallback = true;
    }
    const baselineMs = (basisUsed === 'recorded') ? recordedMs : nominalMs;
    const frameCostMs = (basisUsed === 'recorded') ? (recordedMs / timeline.baselineFrames) : SPLIT_NORMAL_FRAME_MS;
    const diffMs = targetMs - baselineMs;
    const budgetInfo = splitMaxBurnFramesForCost(diffMs, frameCostMs, strict);
    const feasible = budgetInfo.feasible;
    const maxBurnFrames = feasible ? budgetInfo.frames : 0;
    const burnBudget = feasible ? maxBurnFrames : 0;
    const splits = timeline.splits.map((s, i) => {
      const weight = weighted ? splitResolveWeight(s, i, o) : 1.0;
      const basisSegmentMs = (basisUsed === 'recorded') ? s.wallMs : s.nominalMs;
      const basisCumulativeMs = (basisUsed === 'recorded') ? s.cumulativeWallMs : s.cumulativeNominalMs;
      return Object.assign({}, s, {
        weight,
        weightedMode: weighted,
        measure: Math.max(1, s.frames) * weight,
        basisSegmentMs,
        basisCumulativeMs,
        sharePct: 0, burnFrames: 0, cumulativeBurnFrames: 0, splitFrames: 0, splitMs: 0,
      });
    });
    let measures = splits.map(s => s.measure);
    let fallbackUniform = false;
    let measureSum = measures.reduce((a, b) => a + (Number.isFinite(b) && b > 0 ? b : 0), 0);
    if (!(measureSum > 0)) {
      fallbackUniform = true;
      measures = splits.map(() => 1);
      measureSum = splits.length;
      for (const s of splits) s.measure = 1;
    }
    const burnAlloc = allocateSplitBurnBudget(burnBudget, measures);
    let cumulativeBurn = 0;
    for (let i = 0; i < splits.length; i++) {
      const s = splits[i];
      s.sharePct = measureSum > 0 ? (s.measure / measureSum) * 100 : 0;
      s.burnFrames = burnAlloc[i] || 0;
      cumulativeBurn += s.burnFrames;
      s.cumulativeBurnFrames = cumulativeBurn;
      s.splitFrames = s.cumulativeFrames + cumulativeBurn;
      s.splitMs = s.basisCumulativeMs + cumulativeBurn * frameCostMs;
    }
    const allocatedBurnFrames = cumulativeBurn;
    const finalFrames = timeline.baselineFrames + allocatedBurnFrames;
    const finalMs = baselineMs + allocatedBurnFrames * frameCostMs;
    const spareMs = targetMs - finalMs;
    const relation = strict ? '<' : '<=';
    const strictLabel = strict ? 'strict sub' : 'at or under';
    const nextFrameMs = baselineMs + (burnBudget + 1) * frameCostMs;
    const atTarget = Math.abs(diffMs) <= SPLIT_TIME_EPS_MS;
    const shortfallMs = feasible ? 0 : Math.max(0, baselineMs - targetMs);
    const lines = [];
    const nominalTxt = timeline.baselineFrames + 'f = ' + formatTimeMs(nominalMs) + ' native nominal (' + timeline.baselineNormalFrames + 'f @' + SPLIT_NORMAL_FPS + 'fps + ' + timeline.baselineCutsceneFrames + 'f @' + SPLIT_CUTSCENE_FPS + 'fps cutscene)';
    const recordedTxt = recordedMs !== null ? (timeline.baselineFrames + 'f = ' + formatTimeMs(recordedMs) + ' recorded wall (avg ' + (recordedMs / Math.max(1, timeline.baselineFrames)).toFixed(3) + ' ms/frame)') : '';
    let baselineTxt;
    if (basisUsed === 'recorded') {
      baselineTxt = recordedTxt + ' [basis recorded wall]; ' + nominalTxt;
    } else if (basisFallback) {
      baselineTxt = nominalTxt + ' [basis native nominal; recorded wall unavailable -> recorded basis fell back to nominal]' + (recordedTxt ? '; ' + recordedTxt : '');
    } else {
      baselineTxt = nominalTxt + ' [basis native nominal' + (recordedTxt ? '; ' + recordedTxt : '') + ']';
    }
    lines.push('HUMAN SPLITS - target ' + relation + ' ' + formatTimeMs(targetMs) + ' (' + strictLabel + ')');
    lines.push('Timing source: ' + sourceDesc);
    lines.push('TAS baseline: ' + baselineTxt);
    lines.push('Run span: ' + (timeline.anchorKind === 'cutscene' ? 'first cutscene' : 'planner start') + ' frame #' + timeline.anchorFrame + ' -> ' + (timeline.spaceEntry && timeline.spaceEntry.seen ? 'space entry frame #' + timeline.runEndFrame : 'last action end frame #' + timeline.runEndFrame) + ' (' + timeline.baselineFrames + ' frames)' + (timeline.noSpace ? ' [no space entry recorded; run end = last action end]' : ''));
    const costLabel = (basisUsed === 'recorded')
      ? ('recorded average ' + frameCostMs.toFixed(3) + ' ms/frame')
      : ('native ' + SPLIT_NORMAL_FPS + ' fps = ' + SPLIT_NORMAL_FRAME_MS.toFixed(3) + ' ms/frame');
    if (feasible) {
      const nextRel = strict ? (nextFrameMs < targetMs ? '<' : '>=') : (nextFrameMs <= targetMs ? '<=' : '>');
      const fw = maxBurnFrames === 1 ? 'frame' : 'frames';
      const nfw = (maxBurnFrames + 1) === 1 ? 'frame' : 'frames';
      lines.push('FRAME BUDGET: player can lose ' + maxBurnFrames + ' ' + fw + ' to the TAS (' + formatTimeMs(maxBurnFrames * frameCostMs) + ' at ' + costLabel + '); ' + (maxBurnFrames + 1) + ' ' + nfw + ' would be ' + formatTimeMs(nextFrameMs) + ' (' + nextRel + ' target).');
      lines.push('Distribution: ' + (weighted ? 'weighted (risk = max(1, TAS frames) x editable weight' + (fallbackUniform ? '; all weights were 0 -> uniform fallback' : '') + ')' : 'unweighted (risk = max(1, TAS frames); all weights 1.0)') + ' | allocated ' + allocatedBurnFrames + '/' + maxBurnFrames + ' burned frames | planned final ' + formatTimeMs(finalMs) + ' (' + relation + ' target, ' + formatTimeMs(Math.max(0, spareMs)) + ' spare)');
    } else {
      const why = atTarget ? ('TAS baseline is exactly at target' + (strict ? '; strict sub needs the TAS to be faster' : '')) : ('TAS baseline is ' + formatTimeMs(shortfallMs) + ' above target');
      lines.push('FRAME BUDGET: 0 frames can be lost - ' + why + '. No burned frames allocated; target is not met by this TAS timing.');
      lines.push('Distribution: ' + (weighted ? 'weighted (not applied; no burn budget)' : 'unweighted (not applied; no burn budget)') + ' | allocated 0 burned frames | final = TAS baseline ' + formatTimeMs(finalMs));
    }
    const basisCumLabel = basisUsed === 'recorded' ? 'recorded' : 'nominal';
    lines.push('');
    for (const s of splits) {
      lines.push('#' + s.index + ' ' + s.label + ' - TAS ' + s.frames + ' frame' + (s.frames === 1 ? '' : 's') + ' (' + formatTimeMs(s.basisSegmentMs) + ') | burn ' + s.burnFrames + 'f | split ' + s.splitFrames + 'f at ' + formatTimeMs(s.splitMs) + ' [cumulative burn ' + s.cumulativeBurnFrames + 'f]');
      lines.push('    weight x' + Number(s.weight).toFixed(2) + ' (' + s.kind + (weighted ? ', applied' : ', unweighted') + ') | risk ' + (Math.round(s.measure * 100) / 100) + ' | share ' + s.sharePct.toFixed(1) + '% | TAS cum ' + s.cumulativeFrames + 'f (' + formatTimeMs(s.basisCumulativeMs) + ' ' + basisCumLabel + ')');
      for (const ch of s.children) lines.push('    ' + ch);
    }
    lines.push('');
    lines.push('FINAL: ' + finalFrames + 'f = ' + formatTimeMs(finalMs) + ' ' + (basisUsed === 'recorded' ? 'recorded-wall basis' : 'native nominal basis') + ' (' + relation + ' ' + formatTimeMs(targetMs) + (feasible ? '; burn budget ' + maxBurnFrames + 'f' : '; target not met') + ')');
    return {
      ok: true, targetInput: parsedTarget.raw, targetMs, targetText: formatTimeMs(targetMs), targetRelation: relation,
      strict, relation, weighted, fallbackUniform, basis: requestedBasis, basisUsed, basisFallback, frameCostMs,
      source, sourceAttemptIndex, sourceAttemptMs, sourceAttemptFrames, sourceDesc,
      feasible, maxBurnFrames, burnBudget, allocatedBurnFrames, nextFrameMs, atTarget, shortfallMs, spareMs,
      baselineFrames: timeline.baselineFrames, baselineMs, baselineNominalMs: nominalMs,
      baselineNormalFrames: timeline.baselineNormalFrames, baselineCutsceneFrames: timeline.baselineCutsceneFrames,
      recordedWallMs: recordedMs, anchorFrame: timeline.anchorFrame, anchorKind: timeline.anchorKind,
      anchorWall: timeline.anchorWall, runEndFrame: timeline.runEndFrame, runEndWall: timeline.runEndWall,
      noSpace: timeline.noSpace, spaceEntry: timeline.spaceEntry, finalFrames, finalMs, splits, text: lines.join('\n'),
    };
  }
  function renderSplitGeneratorFromTiming() {
    try {
      const sourceSel = splitTimingSourceValue();
      const src = getSplitTimingSourceData(sourceSel);
      const entries = src.ok ? (src.entries || []) : [];
      const tl = src.ok ? buildSplitTimeline(src.timelineOpts || {}) : { ok: false, error: src.error };
      const sourceShort = src.ok ? (src.source === 'best' ? ('best batch #' + src.attemptIndex) : 'latest timing') : (sourceSel === 'best' ? 'best batch' : 'latest timing');
      const sourceNote = $('splitSourceNote');
      if (sourceNote) {
        if (src.ok) {
          let txt = 'Timing source: ' + src.label;
          if (src.source === 'best' && src.attempt) {
            txt += ' - ' + (Number.isFinite(Number(src.attempt.frames)) ? src.attempt.frames + 'f, ' : '') + formatTimeMs(src.attempt.ms) + ' recorded wall';
          }
          txt += tl.ok ? (' | ' + tl.splits.length + ' timing entries') : (' | ' + (tl.error || 'unavailable'));
          sourceNote.textContent = txt;
        } else {
          sourceNote.textContent = 'Timing source: Best Attempt Batch run | ' + (src.error || 'unavailable');
        }
      }
      const liveSpace = (spaceEntryRecord && spaceEntryRecord.seen) ? spaceEntryRecord : null;
      const liveAnchorSig = (plannerTiming.cutsceneAnchorFrame !== null && plannerTiming.cutsceneAnchorFrame !== undefined) ? plannerTiming.cutsceneAnchorFrame : plannerTiming.sessionStartFrame;
      const sourceSig = !src.ok ? ('ERR:' + (src.error || '')) : (src.source === 'best'
        ? [src.namespace, src.attemptIndex, src.attemptMs, src.attemptFrames]
        : [liveAnchorSig, liveSpace ? liveSpace.frame : null, liveSpace ? liveSpace.relFrame : null]);
      const sig = JSON.stringify([
        sourceSel, sourceSig,
        entries.map(e => [e.index, e.type || '', e.label || e.line || '', e.line || '', e.endFrame, e.ok ? 1 : 0, e.dayReachedSpace ? 1 : 0, e.pendingDay ? 1 : 0, Array.isArray(e.children) ? e.children.length : 0, e.startFrame, e.startWall, e.durationMs]),
      ]);
      if (splitGenerator.signature === sig) return;
      const oldMetaByKey = {};
      for (const m of splitGenerator.meta) oldMetaByKey[m.key] = m;
      const framesByKey = {};
      if (tl.ok) for (const s of tl.splits) framesByKey[s.key] = s.frames;
      const meta = entries.map((rec, i) => {
        const key = splitKeyFor(rec, i);
        const indexNum = Number(rec.index);
        const label = String(rec.label || rec.line || ('action ' + (i + 1)));
        const kind = splitKindLabel(rec);
        const heuristic = splitHeuristicWeight(rec);
        const old = oldMetaByKey[key];
        let weight = heuristic;
        if (old && old.label === label && old.kind === kind) {
          const oldW = Number(splitGenerator.weights[key]);
          if (Number.isFinite(oldW) && oldW >= 0) weight = oldW;
        }
        return {
          key,
          index: (Number.isFinite(indexNum) && indexNum > 0) ? Math.trunc(indexNum) : (i + 1),
          label, kind, heuristicWeight: heuristic, weight,
          frames: framesByKey[key] !== undefined ? framesByKey[key] : Math.max(0, Number(rec.durationFrames) || 0),
        };
      });
      const newWeights = {};
      for (const m of meta) newWeights[m.key] = m.weight;
      splitGenerator.signature = sig;
      splitGenerator.meta = meta;
      splitGenerator.weights = newWeights;
      splitGenerator.lastResult = null;
      splitGenerator.lastError = '';
      const logEl = $('splitLog');
      if (logEl) logEl.value = '';
      renderSplitWeightRows();
      updateSplitWeightRowsState();
      const statsEl = $('splitStats');
      if (statsEl) {
        if (!src.ok) {
          statsEl.textContent = 'splits: idle | source: ' + sourceShort + ' | ' + (src.error || 'unavailable');
        } else if (!entries.length) {
          statsEl.textContent = 'splits: idle | source: ' + sourceShort + ' | no planner timing entries yet';
        } else if (tl.ok) {
          const tasPrev = (Number.isFinite(tl.recordedWallMs) && tl.recordedWallMs > 0)
            ? (formatTimeMs(tl.recordedWallMs) + ' recorded wall (native nominal ' + formatTimeMs(tl.baselineNominalMs) + ')')
            : (formatTimeMs(tl.baselineNominalMs) + ' native nominal');
          statsEl.textContent = 'splits: idle | source: ' + sourceShort + ' | ' + tl.splits.length + ' split' + (tl.splits.length === 1 ? '' : 's') + ' ready | TAS ' + tl.baselineFrames + 'f = ' + tasPrev + (tl.noSpace ? ' (no space entry; last action end)' : '');
        } else {
          statsEl.textContent = 'splits: idle | source: ' + sourceShort + ' | ' + entries.length + ' timing entr' + (entries.length === 1 ? 'y' : 'ies') + ' | ' + (tl.error || 'ready');
        }
      }
    } catch (_) {}
  }
  function renderSplitWeightRows() {
    const wrap = $('splitWeights');
    if (!wrap) return;
    wrap.textContent = '';
    const meta = splitGenerator.meta || [];
    if (!meta.length) {
      const span = document.createElement('span');
      span.className = 'muted small';
      span.textContent = 'No split weights available for the selected timing source.';
      wrap.appendChild(span);
      return;
    }
    for (const m of meta) {
      const row = document.createElement('label');
      row.className = 'split-weight-row';
      row.title = '#' + m.index + ' ' + m.label + ' (' + m.kind + ') - heuristic ' + m.heuristicWeight.toFixed(2) + 'x; share uses max(1, TAS frames) x weight.';
      const name = document.createElement('span');
      name.className = 'split-weight-name';
      name.textContent = '#' + m.index + ' ' + m.label;
      const input = document.createElement('input');
      input.type = 'number';
      input.min = '0';
      input.step = '0.1';
      input.value = String(splitGenerator.weights[m.key] !== undefined ? splitGenerator.weights[m.key] : m.heuristicWeight);
      input.dataset.splitKey = m.key;
      input.addEventListener('input', () => {
        const v = Number(input.value);
        if (Number.isFinite(v) && v >= 0) {
          splitGenerator.weights[m.key] = v;
          m.weight = v;
          updateSplitWeightRowsState();
        }
      });
      input.addEventListener('change', () => {
        let v = Number(input.value);
        if (!Number.isFinite(v) || v < 0) v = m.heuristicWeight;
        splitGenerator.weights[m.key] = v;
        m.weight = v;
        input.value = String(v);
        updateSplitWeightRowsState();
        autoRegenerateSplitsIfShown();
      });
      const x = document.createElement('span');
      x.textContent = 'x';
      const share = document.createElement('span');
      share.className = 'split-weight-share';
      share.dataset.splitShare = m.key;
      share.textContent = '0.0%';
      row.appendChild(name);
      row.appendChild(input);
      row.appendChild(x);
      row.appendChild(share);
      wrap.appendChild(row);
    }
  }
  function updateSplitWeightRowsState() {
    const weighted = !!($('splitWeighted') && $('splitWeighted').checked);
    const meta = splitGenerator.meta || [];
    const measures = meta.map(m => {
      const w = weighted ? Number(splitGenerator.weights[m.key]) : 1.0;
      const wt = (Number.isFinite(w) && w >= 0) ? w : 0;
      return Math.max(1, Number(m.frames) || 0) * wt;
    });
    const sum = measures.reduce((a, b) => a + b, 0);
    const shares = (sum > 0) ? measures.map(m => (m / sum) * 100) : (meta.length ? measures.map(() => 100 / meta.length) : []);
    const wrap = $('splitWeights');
    if (wrap) {
      for (const inp of wrap.querySelectorAll('input[data-split-key]')) {
        inp.disabled = !weighted;
        const idx = meta.findIndex(m => m.key === inp.dataset.splitKey);
        if (idx >= 0) inp.title = (weighted ? 'Weighted distribution ON: ' : 'Weighted distribution OFF (weights disabled): ') + '#' + meta[idx].index + ' ' + meta[idx].label + ' | heuristic ' + meta[idx].heuristicWeight.toFixed(2) + 'x';
      }
      for (const el of wrap.querySelectorAll('[data-split-share]')) {
        const idx = meta.findIndex(m => m.key === el.dataset.splitShare);
        el.textContent = (idx >= 0 && shares[idx] !== undefined) ? (shares[idx].toFixed(1) + '%') : '-';
      }
    }
    const note = $('splitWeightsNote');
    if (note) note.textContent = weighted
      ? 'Weighted ON: burn frames are shared by max(1, TAS frames) x editable weight. Edit weights and click Generate Splits (committing a weight also regenerates current splits).'
      : 'Weighted OFF: shares are proportional to max(1, TAS frames); tick Weighted distribution to apply editable weights.';
  }
  function renderSplitGeneratorResultUi(res) {
    const statsEl = $('splitStats');
    const logEl = $('splitLog');
    if (!res || !res.ok) {
      const msg = (res && res.error) || 'Unknown split error';
      if (statsEl) statsEl.textContent = 'splits: error | ' + msg;
      if (logEl) { logEl.value = 'SPLIT GENERATION ERROR: ' + msg; logEl.scrollTop = 0; }
      return;
    }
    if (statsEl) {
      let tasTxt;
      if (res.basisUsed === 'recorded') tasTxt = formatTimeMs(res.baselineMs) + ' recorded wall (native nominal ' + formatTimeMs(res.baselineNominalMs) + ')';
      else if (Number.isFinite(res.recordedWallMs) && res.recordedWallMs > 0) tasTxt = formatTimeMs(res.baselineNominalMs) + ' nominal (recorded wall ' + formatTimeMs(res.recordedWallMs) + ')';
      else tasTxt = formatTimeMs(res.baselineNominalMs) + ' nominal';
      let s = 'splits: ' + res.splits.length + ' | TAS ' + res.baselineFrames + 'f = ' + tasTxt + ' | target ' + res.relation + ' ' + formatTimeMs(res.targetMs);
      if (res.feasible) s += ' | can lose ' + res.maxBurnFrames + 'f | final ' + formatTimeMs(res.finalMs) + ' (' + formatTimeMs(Math.max(0, res.spareMs)) + ' spare)';
      else s += ' | target NOT met by TAS' + (res.atTarget ? ' (at target)' : ' (+' + formatTimeMs(res.shortfallMs) + ' over)') + ' | no burn frames';
      s += ' | ' + (res.weighted ? 'weighted' : 'unweighted') + ' | ' + (res.basisUsed === 'recorded' ? 'recorded basis' : (res.basisFallback ? 'nominal basis (recorded unavailable)' : 'nominal basis'));
      let srcTag;
      if (res.source === 'best') srcTag = 'best batch #' + (res.sourceAttemptIndex !== null && res.sourceAttemptIndex !== undefined ? res.sourceAttemptIndex : '?') + (res.sourceAttemptFrames !== null && res.sourceAttemptFrames !== undefined ? ' (' + res.sourceAttemptFrames + 'f)' : '');
      else if (res.source === 'live') srcTag = 'latest timing';
      else srcTag = res.source || 'custom';
      s += ' | source: ' + srcTag;
      statsEl.textContent = s;
    }
    if (logEl) { logEl.value = res.text; logEl.scrollTop = 0; }
  }
  function generateHumanSplits(opts) {
    const o = opts || {};
    const synthetic = Array.isArray(o.entries);
    const isLiveUi = !synthetic;
    const target = o.target !== undefined ? o.target : (($('splitTarget') && $('splitTarget').value) || '5.000');
    const strict = o.strict !== undefined ? !!o.strict : ($('splitStrict') ? !!$('splitStrict').checked : true);
    const weighted = o.weighted !== undefined ? !!o.weighted : ($('splitWeighted') ? !!$('splitWeighted').checked : false);
    const basis = o.basis !== undefined ? o.basis : (($('splitBasis') && $('splitBasis').value) || 'recorded');
    let res;
    if (synthetic) {
      res = computeHumanSplits(Object.assign({}, o, {
        target, strict, weighted, basis,
        source: o.source !== undefined ? String(o.source) : 'custom',
      }));
    } else {
      const requestedSource = o.source !== undefined
        ? (String(o.source).toLowerCase() === 'best' ? 'best' : 'live')
        : splitTimingSourceValue();
      const src = getSplitTimingSourceData(requestedSource);
      if (!src.ok) {
        res = { ok: false, error: src.error || 'Timing source unavailable.', sourceError: true, source: requestedSource, sourceAttemptIndex: src.attemptIndex || null };
      } else {
        const computeOpts = Object.assign({}, src.timelineOpts || {}, o, { target, strict, weighted, basis }, src.computeMeta || {});
        if (src.timelineOpts && Array.isArray(src.timelineOpts.entries)) computeOpts.entries = src.timelineOpts.entries;
        res = computeHumanSplits(computeOpts);
      }
    }
    const updateUi = o.updateUi !== undefined ? !!o.updateUi : isLiveUi;
    if (updateUi) {
      splitGenerator.lastResult = res.ok ? res : null;
      splitGenerator.lastError = res.ok ? '' : (res.error || 'Unknown split error');
      renderSplitGeneratorResultUi(res);
    }
    return res;
  }
  function autoRegenerateSplitsIfShown() {
    if (!splitGenerator.lastResult) return;
    generateHumanSplits();
  }
  function csNowFrame() { return csStats.perFrameActive ? csStats.frame : csStats.uiFrame; }
  function csMode() { return csStats.perFrameActive ? 'per-frame SWF' : '1s heartbeat (fallback)'; }
  function csLogLine(rec) {
    const dur = rec.endFrame === null || rec.endFrame === undefined ? '…' : String(rec.endFrame - rec.startFrame);
    const durMs = rec.durationMs === null || rec.durationMs === undefined ? '…' : Math.round(rec.durationMs) + 'ms';
    const hbLag = rec.heartbeatLag === null || rec.heartbeatLag === undefined ? '…' : rec.heartbeatLag;
    if (rec.source === 'per-frame') {
      const ffe = rec.firstEscapeFrame === null || rec.firstEscapeFrame === undefined ? '—' : String(rec.firstEscapeFrame - rec.startFrame);
      const verdict = rec.firstEscapeFrame !== null && rec.firstEscapeFrame !== undefined && rec.firstEscapeFrame === rec.startFrame ? 'FIRST-FRAME' : (rec.skipped ? 'ended-after-escape' : 'ended-no-skip');
      return `#${rec.index} [per-frame] startFrame=${rec.startFrame} firstEscape=+${ffe}f attempts=${rec.escapes} dur=${dur}f (${durMs}) hbLag=${hbLag} ${verdict}`;
    }
    // Heartbeat mode: the cutscene actually started somewhere in the interval
    // since the previous heartbeat, so first-escape latency is only bounded
    // above by the detection lag. Never claim FIRST-FRAME here.
    const lagMs = rec.detectionLagMs === null || rec.detectionLagMs === undefined ? '…' : Math.round(rec.detectionLagMs) + 'ms';
    const lagF = rec.detectionLagUiFrames === null || rec.detectionLagUiFrames === undefined ? '…' : rec.detectionLagUiFrames;
    const verdict = rec.escapes > 0 ? 'escape-sent-at-detection' : 'ended-no-skip';
    return `#${rec.index} [heartbeat] detectedUiFrame=${rec.startFrame} detectionLag≤${lagMs}(≤${lagF}ui-f) attempts=${rec.escapes} dur=${dur}ui-f (${durMs}) hbLag=${hbLag} ${verdict}`;
  }
  function renderCsUi() {
    try {
      const el = $('csStats');
      if (el) {
        const t = csStats.totals;
        const cur = csStats.current;
        const pfSeen = csStats.records.filter(r => r.source === 'per-frame').length + (cur && cur.source === 'per-frame' ? 1 : 0);
        const avgFFE = pfSeen ? (t.framesToFirstEscapeSum / pfSeen).toFixed(1) : '—';
        const avgLag = t.detectionLagSamples ? Math.round(t.detectionLagMsSum / t.detectionLagSamples) : '—';
        el.textContent =
          `mode: ${csMode()} | SWF frame: ${csStats.frame} (raw calls ${csStats.rawAddFrameCalls}, gated dup ticks ${csStats.gateSkips}) | UI frame: ${csStats.uiFrame} | heartbeats: ${csStats.heartbeats}\n` +
          `cutscenes seen: ${t.seen} | ended after Escape: ${t.skipped} | FIRST-FRAME skips: ${t.firstFrameSkips} (per-frame mode only) | ended w/o escape: ${t.unskipped}\n` +
          `detection lag (heartbeat mode): avg ≤${avgLag}ms max ≤${Math.round(t.maxDetectionLagMs)}ms | frames-to-first-Escape (per-frame): avg ${avgFFE} max ${t.maxFramesToFirstEscape} | duration: avg ${t.seen ? Math.round(t.durationFramesSum / Math.max(1, t.seen)) : '—'}f max ${t.maxDurationFrames}f | Escapes sent: ${t.escapesSent}` +
          (cur ? `\nIN CUTSCENE #${cur.index} since frame ${cur.startFrame} (${csNowFrame() - cur.startFrame}f ago, escapes=${cur.escapes})` : '\nno cutscene active');
      }
      const log = $('csLog');
      if (log) {
        const lines = csStats.records.slice(-40).map(csLogLine);
        if (csStats.current) lines.push(csLogLine(csStats.current) + ' (active)');
        log.value = lines.join('\n');
        log.scrollTop = log.scrollHeight;
      }
    } catch (_) {}
  }
  function csReset() {
    csStats.records = [];
    csStats.current = null;
    csStats.gateSkips = 0;
    csStats.totals = { seen: 0, skipped: 0, firstFrameSkips: 0, unskipped: 0, framesToFirstEscapeSum: 0, maxFramesToFirstEscape: 0, durationFramesSum: 0, maxDurationFrames: 0, escapesSent: 0, detectionLagMsSum: 0, maxDetectionLagMs: 0, detectionLagSamples: 0 };
    resetTasOverlayRunAnchor();
    renderCsUi();
  }
  function csOnTransition(csActive, source) {
    const now = performance.now();
    const frame = csNowFrame();
    if (csActive === true && !csStats.current) {
      const rec = {
        index: csStats.totals.seen + 1,
        source,
        startFrame: frame,
        startWall: now,
        startHeartbeat: csStats.heartbeats,
        // How long ago the previous heartbeat/addFrame proved "no cutscene":
        // the true start is somewhere in (now-lag, now]. Per-frame: ~0 (same tick).
        detectionLagMs: (source === 'per-frame' || source === 'native') ? 0 : (csStats.lastHeartbeatWall ? now - csStats.lastHeartbeatWall : null),
        detectionLagUiFrames: source === 'per-frame' ? 0 : (csStats.lastHeartbeatWall ? csStats.uiFrame - csStats.lastHeartbeatUiFrame : null),
        firstEscapeFrame: null,
        firstEscapeWall: null,
        escapes: 0,
        endFrame: null,
        durationMs: null,
        heartbeatLag: null,
        skipped: false,
      };
      if (rec.detectionLagMs !== null && rec.detectionLagMs !== undefined) {
        csStats.totals.detectionLagMsSum += rec.detectionLagMs;
        csStats.totals.detectionLagSamples++;
        if (rec.detectionLagMs > csStats.totals.maxDetectionLagMs) csStats.totals.maxDetectionLagMs = rec.detectionLagMs;
      }
      // Planner timing anchor: first cutscene frame opened after the planner
      // session began (for START runs the boot-logo cutscene baseline is
      // reset after waitForTitleReady so the Story intro is the anchor).
      try {
        if (plannerTiming.active && plannerTiming.cutsceneAnchorWall === null && rec.index > plannerTiming.cutsceneBaselineIndex) {
          plannerTiming.cutsceneAnchorWall = rec.startWall;
          plannerTiming.cutsceneAnchorFrame = rec.startFrame;
          if (tasOverlaySpanAnchorFrame === null || tasOverlaySpanAnchorWall === null) {
            tasOverlaySpanAnchorFrame = rec.startFrame;
            tasOverlaySpanAnchorWall = rec.startWall;
          }
          tasRunFirstCutsceneRec = rec;
          if (tasRunPhases) {
            tasRunPhases.cutsceneStart = rec.startFrame;
            tasRunPhases.active = true;
          }
        } else if (!plannerTiming.active && tasOverlayFallbackAnchorFrame === null) {
          tasOverlayFallbackAnchorFrame = rec.startFrame;
          tasOverlayFallbackAnchorWall = rec.startWall;
        }
      } catch (_) {}
      // Adopt a predictive Escape dispatched just after the launch click
      // (queued behind the mouse events, pumped in this same tick): it was
      // sent before this record existed, so stamp it as the first escape on
      // the detection frame itself.
      if (csStats.pendingEscape && frame - csStats.pendingEscape.frame <= 3) {
        rec.firstEscapeFrame = rec.startFrame;
        rec.firstEscapeWall = csStats.pendingEscape.wall;
        rec.firstEscapeSource = csStats.pendingEscape.source;
        rec.predictive = true;
        rec.escapes++;
      } else if ((source === 'per-frame' || source === 'native') && $('predictiveSkip')?.checked && $('autoSkipCutscenes')?.checked) {
        // PatchFrameBridge v3 SWF: the splice dispatches Input.esc itself
        // later in this same tick (after this EI call returns, before
        // guiTick). Stamp that dispatch as the first escape attempt; the JS
        // reactive escape below is then suppressed (rec.predictive) to avoid
        // a stray Escape landing in the shop after a successful 1f skip.
        rec.firstEscapeFrame = rec.startFrame;
        rec.firstEscapeWall = now;
        rec.firstEscapeSource = 'swf-predictive';
        rec.predictive = true;
        rec.escapes++;
      }
      csStats.pendingEscape = null;
      csStats.current = rec;
      csStats.totals.seen++;
      renderCsUi();
      tasEmitEvent('cutscene', { active: true, rec, frame });
      // First-available-frame skip: dispatch Escape as early as possible.
      // NOTE: csOnTransition runs inside a SWF->JS ExternalInterface call
      // (mid-tick, Ruffle core locked); dispatching DOM keyboard events
      // synchronously there fails with "Unable to lock Ruffle core" and the
      // event is dropped. Deferring to a macrotask runs immediately after
      // the current tick completes - before the next frame renders - and
      // the counter stamps the Escape with the frame counter at dispatch
      // time (still the detection frame, since no new tick has run yet).
      const autoSkip = !!$('autoSkipCutscenes')?.checked;
      if (autoSkip && !rec.predictive) {
        const src = source;
        setTimeout(() => {
          try {
            // One Escape per cutscene: skip if the watcher already sent one
            // or the cutscene ended before this macrotask ran.
            if (csStats.current !== rec || rec.escapes > 0) return;
            sendEscapeTracked(src);
          } catch (_) {}
        }, 0);
      }
    } else if (csActive === false && csStats.current) {
      const rec = csStats.current;
      rec.endFrame = frame;
      rec.durationMs = now - rec.startWall;
      rec.heartbeatLag = csStats.heartbeats - rec.startHeartbeat;
      rec.skipped = rec.escapes > 0;
      const dur = Math.max(0, rec.endFrame - rec.startFrame);
      csStats.totals.durationFramesSum += dur;
      if (dur > csStats.totals.maxDurationFrames) csStats.totals.maxDurationFrames = dur;
      if (rec.firstEscapeFrame !== null && rec.firstEscapeFrame !== undefined) {
        const ffe = Math.max(0, rec.firstEscapeFrame - rec.startFrame);
        // frames-to-first-escape is only meaningful in per-frame mode; in
        // heartbeat mode the true start predates detection by up to the
        // detection lag (reported separately, never as +0f).
        if (rec.source === 'per-frame' || rec.source === 'native') {
          csStats.totals.framesToFirstEscapeSum += ffe;
          if (ffe > csStats.totals.maxFramesToFirstEscape) csStats.totals.maxFramesToFirstEscape = ffe;
          if (ffe === 0) csStats.totals.firstFrameSkips++;
        }
      }
      if (rec.skipped) csStats.totals.skipped++; else csStats.totals.unskipped++;
      csStats.records.push(rec);
      csStats.current = null;
      if (rec === tasRunFirstCutsceneRec) {
        try {
          if (tasRunPhases) {
            tasRunPhases.cutsceneSkip = (rec.firstEscapeFrame !== null && rec.firstEscapeFrame !== undefined) ? rec.firstEscapeFrame : null;
            tasRunPhases.cutsceneEnd = (rec.endFrame !== null && rec.endFrame !== undefined) ? rec.endFrame : frame;
          }
        } catch (_) {}
        tasRunFirstCutsceneRec = null;
      }
      // Release a predictive Escape hold now that the cutscene is gone
      // (deferred: we are inside a SWF tick here, core is locked).
      if (csStats.predictiveHold) {
        csStats.predictiveHold = false;
        setTimeout(() => { try { sendEscapeUpTracked('predictive-release'); } catch (_) {} }, 0);
      }
      renderCsUi();
      tasEmitEvent('cutscene', { active: false, rec, frame });
    }
  }
  // Escape key handling, per SWF code (lbg.inputmanager.InputCommand):
  // signalCommandDown fires only on the not-down -> down transition inside
  // doCommandDown(); keyup merely clears state (signalCommandUp, which
  // Cutscene does not listen to). So a tap (down+up in one pumped batch)
  // triggers fine and release timing does not matter for the trigger -
  // but a keydown pumped *before* Cutscene.added() registers its addOnce
  // listener is missed, and a still-held Escape will not re-fire (already
  // down). Predictive dispatch therefore sends a fresh keydown queued
  // behind the launch click and holds it until the cutscene ends.
  function dispatchEscapeKey(type) {
    try {
      if (player && player.focus) player.focus();
      dispatchSynthetic({ type, code: 'Escape', key: 'Escape' });
    } catch (_) {
      try { dispatchSynthetic({ type, code: 'Escape', key: 'Escape' }); } catch (_) {}
    }
  }
  function sendEscapeDownTracked(source) {
    dispatchEscapeKey('down');
    csStats.totals.escapesSent++;
    const rec = csStats.current;
    if (rec) {
      if (rec.firstEscapeFrame === null || rec.firstEscapeFrame === undefined) {
        rec.firstEscapeFrame = csNowFrame();
        rec.firstEscapeWall = performance.now();
        rec.firstEscapeSource = source || 'unknown';
      }
      rec.escapes++;
    } else if (source && String(source).startsWith('predictive')) {
      csStats.pendingEscape = { frame: csNowFrame(), wall: performance.now(), source };
    }
  }
  function sendEscapeUpTracked(source) {
    dispatchEscapeKey('up');
  }
  function sendEscapeTracked(source) {
    sendEscapeDownTracked(source);
    sendEscapeUpTracked(source);
  }
  function predictiveEscapeDown() {
    sendEscapeDownTracked('predictive-hold');
    csStats.predictiveHold = true;
    // Failsafe release if no cutscene ever appears (click missed, mode has
    // no intro cutscene, ...): never leave Escape held into menus/shop.
    setTimeout(() => {
      if (csStats.predictiveHold) {
        csStats.predictiveHold = false;
        try { sendEscapeUpTracked('predictive-timeout'); } catch (_) {}
      }
    }, 3000);
  }
  // Per-frame fast-settings gate (PatchFrameBridge v4): the SWF calls
  // window.addFast() every frame; truthy -> the splice sets the stock
  // fast-settings options on ProfileState.instance and calls
  // Main.applyRenderQuality(). Idempotent per frame, so fast settings are
  // applied from the first frame after the JS asks for them (they are
  // implied by auto-skip cutscenes or the Fast settings checkbox), instead
  // of waiting on the 1 Hz heartbeat command queue.
  // Per-rendered-frame tick gate (PatchFrameBridge v8): Ruffle calls
  // Main.enterFrameTick 2-5 times inside the same browser task/frame
  // (ENTER_FRAME + RENDER and duplicate ENTER_FRAME registrations added by
  // Main.resumeGame). The SWF splice calls window.addTickGate() at the top of
  // enterFrameTick and returns immediately when it gets 1. A microtask reopens
  // the gate as soon as the current JS task (one Ruffle rendered frame) ends,
  // so every painted frame ticks the game exactly once regardless of how many
  // event listeners/invalidations fire. Old JS without this function returns
  // undefined -> 0 -> SWF behaves as before.
  let tickGateOpen = true;
  window.addTickGate = function() {
    if (tickGateOpen) {
      tickGateOpen = false;
      try {
        if (typeof queueMicrotask === 'function') queueMicrotask(() => { tickGateOpen = true; });
        else Promise.resolve().then(() => { tickGateOpen = true; });
      } catch (_) { tickGateOpen = true; }
      return 0;
    }
    csStats.gateSkips++;
    return 1;
  };
  // Tracks the deferred SWF cutscene finish (screen load) call scheduled when
  // addFrame() observes a fast-skipped cutscene end. Planner steps await this
  // before querying the shop/game so they never run in the one-frame gap
  // between the cutscene disappearing and the next screen being constructed.
  let cutsceneFinishPromise = Promise.resolve('ok|ran=0');
  function scheduleCutsceneFinish() {
    cutsceneFinishPromise = new Promise(resolve => {
      const finish = (v) => {
        resolve(v);
        try { tasEmitEvent('cutsceneFinish', { value: v }); } catch (_) {}
      };
      setTimeout(() => {
        try {
          Promise.resolve(tasCutsceneFinishCall('run')).then(r => finish(r), e => finish('err|msg=' + String((e && e.message) || e)));
        } catch (e) { finish('err|msg=' + String((e && e.message) || e)); }
      }, 0);
    });
    return cutsceneFinishPromise;
  }
  async function waitCutsceneFinish() {
    try { await cutsceneFinishPromise; } catch (_) {}
  }
  let swfFastBridgeSeen = false;
  let swfFastApplied = false;
  let swfFastReapplyRequested = true;
  function requestSwfFastApply() {
    if (nativeMode) { try { nativeSyncOptions(true); } catch (_) {} return; }
    try { if (shouldApplyFastSettings()) swfFastReapplyRequested = true; } catch (_) {}
  }
  // The SWF hot path calls addFast() every tick and applies all fast-setting
  // fields + Main.applyRenderQuality() when truthy. Returning true every frame
  // re-wrote stage.quality/render settings continuously and was a large
  // per-frame lag source. Apply once when requested, then only again on
  // explicit request / screen change / profile load.
  window.addFast = function() {
    swfFastBridgeSeen = true;
    let want = false;
    try { want = shouldApplyFastSettings(); } catch (_) { want = false; }
    if (!want) {
      swfFastApplied = false;
      swfFastReapplyRequested = false;
      return false;
    }
    if (swfFastApplied && !swfFastReapplyRequested) return false;
    swfFastApplied = true;
    swfFastReapplyRequested = false;
    try { window.__tasFastApplyCount = (window.__tasFastApplyCount || 0) + 1; } catch (_) {}
    return true;
  };
  // Exact accepted-frame waiters resolved from window.addFrame (no polling
  // overshoot when frames arrive close together). Target is an absolute
  // csStats.frame value.
  const swfFrameWaiters = [];
  function waitSwfFrameAtLeast(targetFrame) {
    const target = Math.max(0, Math.floor(Number(targetFrame) || 0));
    if (csStats.frame >= target) return Promise.resolve(true);
    if (!csStats.perFrameActive) {
      const missing = Math.max(0, target - csStats.frame);
      return new Promise(res => setTimeout(() => res(false), missing * 100));
    }
    return new Promise(res => { swfFrameWaiters.push({ target, resolve: res }); });
  }
  function flushSwfFrameWaiters() {
    for (let i = swfFrameWaiters.length - 1; i >= 0; i--) {
      const w = swfFrameWaiters[i];
      if (csStats.frame >= w.target) {
        swfFrameWaiters.splice(i, 1);
        try { w.resolve(true); } catch (_) {}
      }
    }
  }
  // Per-frame SWF -> JS report (PatchFrameBridge): called from
  // Main.enterFrameTick every frame with (!Main.speedChangeAllowed).
  // enterFrameTick is registered for both ENTER_FRAME and RENDER, so calls can
  // arrive twice per rendered frame microseconds apart; dedupe within 3ms.
  window.addFrame = function(cutsceneActive, speedMultiplier) {
    if (speedMultiplier !== undefined && speedMultiplier !== null) {
      const sm = Number(speedMultiplier);
      if (Number.isFinite(sm) && sm > 0) swfState.speedMultiplier = sm;
    }
    // Return value gates the SWF-side predictive dispatch (PatchFrameBridge
    // v3+): when it is truthy the splice dispatches Input.esc.signalCommandDown
    // itself in that same tick. EDGE-TRIGGERED: only the tick that first
    // observes a cutscene (false -> true transition) returns 1; every later
    // active tick returns 0. Previously every armed tick returned true, so the
    // splice dispatched Escape again on every active tick; once Cutscene's
    // addOnce listener was consumed, the extra dispatches reached
    // ShopEngine/GameEngine escPressed -> Main.showOptionsMenu() and the game
    // landed in the options/settings menu after skipping the intro cutscene.
    // Same-tick duplicate calls (ENTER_FRAME/RENDER within 3 ms) never
    // advance the frame counter twice, but they DO still process a changed
    // cutsceneActive value: a cutscene can be added between the two calls in
    // the same rendered frame, and swallowing that false->true edge used to
    // leave swfState.cutsceneActive=true with no record and no skip token,
    // so the intro cutscene was never detected or skipped (stuck on SKIP).
    const swfDispatchArmed = !!($('autoSkipCutscenes')?.checked && $('predictiveSkip')?.checked);
    csStats.rawAddFrameCalls++;
    const now = performance.now();
    csStats.lastAddFrameAt = now;
    csStats.perFrameActive = true;
    const dup = !!(csStats.lastAddFrameWall && now - csStats.lastAddFrameWall < 3);
    const lagCs = (cutsceneActive !== undefined && cutsceneActive !== null) ? !!cutsceneActive : !!swfState.cutsceneActive;
    if (!dup) {
      csStats.lastAddFrameWall = now;
      csStats.frame++;
      swfState.frame = csStats.frame;
      if (attemptBatchFrameCaptureHook) {
        try { attemptBatchFrameCaptureHook(now); } catch (_) {}
      }
      lagOnAcceptedFrame(now, lagCs);
      flushSwfFrameWaiters();
    }
    let dispatchToken = 0;
    if (cutsceneActive !== undefined && cutsceneActive !== null) {
      const cs = !!cutsceneActive;
      const prev = swfState.cutsceneActive;
      if (cs !== prev) {
        swfState.cutsceneActive = cs;
        csOnTransition(cs, 'per-frame');
        // Single SWF-side dispatch on the edge that opens a cutscene only.
        if (cs === true && swfDispatchArmed) dispatchToken = 1;
        // Fast-skip path (Cutscene.as): the finish callback (screen load) is
        // held in SWF-side pending storage so the cutscene record can close
        // on this frame before the next screen is built. We are still inside
        // the SWF->JS ExternalInterface call, so defer to a macrotask before
        // calling back into the SWF.
        if (cs === false) scheduleCutsceneFinish();
      }
      // No JS-side retry Escape: once endCutscene has run, another Escape
      // would leak past the consumed addOnce reader into ShopEngine /
      // GameEngine escPressed (options menu). The first edge dispatch is the
      // only one needed; the SWF splice re-checks !speedChangeAllowed live
      // before dispatching, so a token can never fire outside a live cutscene.
      if (!dup && csStats.frame % 60 === 0) renderCsUi();
    }
    if (!dup && showTasOverlayEl && showTasOverlayEl.checked) {
      try { updateTasOverlay(performance.now()); } catch (_) {}
    }
    if (!dup) {
      try { tasEmitEvent('frame', { cutsceneActive: (cutsceneActive !== undefined && cutsceneActive !== null) ? !!cutsceneActive : !!swfState.cutsceneActive }); } catch (_) {}
    }
    return dispatchToken;
  };
  // Exact space-entry recorder (SpaceIndicator.as -> MainMenu.tasNoteSpaceEntry
  // -> ExternalInterface "tasNoteSpaceEntry"). Called synchronously from inside
  // the SWF game tick, right after GameEngine.toSpaceMiniGame() started the
  // stock SpaceStage. window.addFrame() already incremented csStats.frame at
  // the top of this same SWF tick, so csStats.frame is the exact frame the
  // penguin reaches space / the space entry (SpaceStage) starts. Returning the
  // frame lets the SWF store it too for TAS_space("state").
  function tasRecordSpaceEntry(alt, threshold, tick, swfMs, speed, angle, mode, frameOverride) {
    let recordedFrame = csStats.frame;
    try {
      const now = performance.now();
      let a = null;
      if (plannerTiming.cutsceneAnchorWall !== null && plannerTiming.cutsceneAnchorFrame !== null) {
        a = { wall: plannerTiming.cutsceneAnchorWall, frame: plannerTiming.cutsceneAnchorFrame, kind: 'cutscene' };
      } else if (plannerTiming.active && plannerTiming.sessionStartWall) {
        a = { wall: plannerTiming.sessionStartWall, frame: plannerTiming.sessionStartFrame, kind: 'planner' };
      }
      const fr = (frameOverride !== undefined && frameOverride !== null && Number.isFinite(Number(frameOverride))) ? Number(frameOverride) : csStats.frame;
      recordedFrame = fr;
      if (fr > csStats.frame) { csStats.frame = fr; nativeLastFrameSeen = fr; frame = fr; swfState.frame = fr; }
      try {
        if (tasRunPhases && tasRunPhases.active && tasRunPhases.spaceEntry === null) {
          tasRunPhases.spaceEntry = fr;
        }
      } catch (_) {}
      const rec = {
        seen: true,
        frame: fr,
        wall: now,
        alt: Number(alt),
        threshold: Number(threshold),
        swfTick: Number(tick),
        swfMs: Number(swfMs),
        speed: Number(speed),
        angle: Number(angle),
        mode: String(mode || ''),
        anchorKind: a ? a.kind : '',
        anchorFrame: a ? a.frame : null,
        relFrame: a ? (fr - a.frame) : null,
        relMs: a ? Math.max(0, now - a.wall) : null,
        stageStarted: true,
        source: 'SpaceIndicator.onAltChange->GameEngine.toSpaceMiniGame',
      };
      spaceEntryRecord = rec;
      window.__tasSpaceEntry = rec;
      // Overlay timer span records (counted independently of spaceEntryRecord
      // so mid-plan STARTs of a preserved multi-goal span do not reset it).
      tasOverlaySpanEntries.push({
        frame: fr,
        wall: now,
        relFrame: rec.relFrame,
        relMs: rec.relMs,
        anchorKind: rec.anchorKind,
      });
      if (tasOverlaySpanEntries.length > 256) tasOverlaySpanEntries.shift();
      try { updateTasOverlay(); } catch (_) {}
      try { tasEmitEvent('space', { frame: fr, relFrame: rec.relFrame, relMs: rec.relMs, seen: true }); } catch (_) {}
      try { plannerTimingMarkDayReachedSpace(rec); } catch (_) {}
      try { renderSpaceEntryUi(); } catch (_) {}
      try { renderPlannerTimingUi(); } catch (_) {}
      try {
        const relTxt = (a && Number.isFinite(rec.relFrame))
          ? (' (+' + rec.relFrame + (a.kind === 'cutscene' ? ' since first cutscene frame, ' : ' since planner start, ') + ptMs(rec.relMs) + ')')
          : '';
        setStatus('Space entry recorded at SWF frame #' + fr + relTxt + ' - alt ' + Math.round(rec.alt) + ' >= ' + Math.round(rec.threshold) + '; SpaceStage started.');
      } catch (_) {}
    } catch (_) {}
    return recordedFrame;
  }
  window.tasNoteSpaceEntry = function(alt, threshold, tick, swfMs, speed, angle, mode) {
    return tasRecordSpaceEntry(alt, threshold, tick, swfMs, speed, angle, mode, csStats.frame);
  };
  // Per-frame speed request (PatchFrameBridge v6): SWF applies the returned
  // positive multiplier directly to Main._deltaTurboMult (same value as the
  // game's turbo 1.45 / slow-mo 0.33), or does nothing on 0/undefined.
  window.addSpeed = function() {
    swfSpeedBridgeSeen = true;
    if (pendingSpeedMultiplier === null || pendingSpeedMultiplier === undefined) return 0;
    const v = Number(pendingSpeedMultiplier);
    pendingSpeedMultiplier = null;
    return (Number.isFinite(v) && v > 0) ? v : 0;
  };
  // Per-frame fixed delta (PatchFrameBridge v7): return >0 to force DeltaTimer
  // to return that constant (game-frame units; 60/65 = native 65fps step),
  // or 0 to use the normal real-time DeltaTimer.
  window.addFixedDelta = function() {
    swfFixedBridgeSeen = true;
    return (Number.isFinite(swfFixedDelta) && swfFixedDelta > 0) ? swfFixedDelta : 0;
  };
  window.add = function(sig, gamePaused, totalDays, totalPlayTime, cutsceneActive, totalGamesStarted) {
    swfLastHeartbeat = Date.now();
    csStats.heartbeats++;
    // Per-frame mode expires if addFrame stops arriving (old SWF / paused).
    if (csStats.lastAddFrameAt && performance.now() - csStats.lastAddFrameAt > 2500) csStats.perFrameActive = false;
    swfState.sig = sig|0;
    const wasPaused = swfState.gamePaused;
    swfState.gamePaused = !!gamePaused;
    if (swfState.gamePaused !== wasPaused) lagStats.lastWall = 0;
    // SWF sends (sig, paused, stats.totalDays, stats.totalPlayTime, cutsceneActive=!Main.speedChangeAllowed)
    if (totalDays !== undefined && totalDays !== null) swfState.totalDays = Number(totalDays);
    if (totalPlayTime !== undefined && totalPlayTime !== null) swfState.realTime = Number(totalPlayTime);
    if (cutsceneActive !== undefined && cutsceneActive !== null) {
      const cs = !!cutsceneActive;
      const prev = swfState.cutsceneActive;
      // Heartbeat-mode transition detection only when per-frame is inactive.
      // In per-frame mode addFrame() is the authoritative cutscene edge
      // source; the 1 Hz heartbeat must NOT touch swfState.cutsceneActive, or
      // it can overwrite the value between the cutscene end and the next
      // addFrame() call and swallow the true->false transition (record stays
      // open forever / skip missed).
      if (!csStats.perFrameActive) {
        swfState.cutsceneActive = cs;
        if (cs !== prev) csOnTransition(cs, 'heartbeat');
      }
      csStats.lastHeartbeatWall = performance.now();
      csStats.lastHeartbeatUiFrame = csStats.uiFrame;
    }
    if (totalGamesStarted !== undefined && totalGamesStarted !== null) swfState.totalGamesStarted = Number(totalGamesStarted);
    if (bridgeMode !== 'swf') {
      bridgeAvailable = true;
      bridgeMode = 'swf';
      if (bridgeStatusEl) bridgeStatusEl.textContent = 'connected (SWF)';
      if (isBridgeBootStatus()) setStatus('Bridge connected (SWF->JS heartbeat)');
      // Apply custom unlocks / refresh scroll table once the SWF callbacks are live.
      setTimeout(() => { try { applyProfileSetup({ silent: true }).catch(() => {}); } catch (_) {} }, 0);
    }
    const cmd = swfCmdQueue.length ? swfCmdQueue.shift() : 0;
    let cmdNum = 0;
    if (typeof cmd === 'number') cmdNum = cmd;
    else if (cmd && typeof cmd === 'object') {
      if (cmd.name === 'TAS_pause') cmdNum = 1;
      else if (cmd.name === 'TAS_play' || cmd.name === 'TAS_resume') cmdNum = 2;
      else if (cmd.name === 'TAS_step') cmdNum = 3;
      else if (cmd.name === 'TAS_applyFastSettings') cmdNum = 4;
      else if (cmd.name === 'TAS_start') cmdNum = 5;
      else if (cmd.name === 'TAS_end') cmdNum = 6;
      else if (cmd.name === 'TAS_day') cmdNum = 7;
      else if (cmd.name === 'TAS_skipCutscene') cmdNum = 8;
      else cmdNum = 0;
    }
    swfState.lastCmd = cmdNum;
    // Post heartbeat state to server (throttled; always post on command)
    try {
      const now = Date.now();
      if (cmdNum !== 0 || !window.__tasLastPost || (now - window.__tasLastPost) > 250) {
        window.__tasLastPost = now;
        fetch(tasApi('/api/tas/state'), { method:'POST', headers:{'Content-Type':'application/json'},
          body: JSON.stringify({ bridgeInfo:{name:'LTF3 TAS Bridge (beta SWF->JS)', version:2}, heartbeat: now, sig: sig, gamePaused: !!gamePaused, totalDays: swfState.totalDays, totalPlayTime: swfState.realTime, cutsceneActive: swfState.cutsceneActive, totalGamesStarted: swfState.totalGamesStarted, swfFrame: csStats.frame, uiFrame: csStats.uiFrame, cutsceneMode: csMode(), cutscene: { seen: csStats.totals.seen, skipped: csStats.totals.skipped, firstFrameSkips: csStats.totals.firstFrameSkips, maxFramesToFirstEscape: csStats.totals.maxFramesToFirstEscape, maxDurationFrames: csStats.totals.maxDurationFrames, escapesSent: csStats.totals.escapesSent, active: !!csStats.current }, mode:'swf-ei', lastCmd: cmdNum, q: swfCmdQueue.length }) }).catch(()=>{});
      }
    } catch (_) {}
    try { tasEmitEvent('heartbeat', {}); } catch (_) {}
    return cmdNum;
  };

  function hasBridge() {
    if (nativeMode) return nativeConnected;
    return bridgeAvailable || (Date.now() - swfLastHeartbeat < 5000);
  }

  async function httpBridgeCall(name, ...args) {
    // Commands are posted to server queue; SWF polls and applies them.
    // For state/info queries, read from server state.
    if (name === 'TAS_getState' || name === 'TAS_getInfo') {
      try {
        const r = await fetch(tasApi('/api/tas/state'), { cache: 'no-store' });
        const j = await r.json();
        if (name === 'TAS_getInfo') return j.state && j.state.bridgeInfo ? j.state.bridgeInfo : (j.state ? { name: 'LTF3 TAS Bridge', version: 1 } : null);
        return j.state || null;
      } catch (_) { return null; }
    }
    try {
      await fetch(tasApi('/api/tas/cmd'), {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name, args }),
      });
    } catch (_) {}
    return true;
  }

  const NATIVE_LEGACY_BRIDGE_CMDS = { TAS_pause: 1, TAS_resume: 1, TAS_play: 1, TAS_step: 1, TAS_applyFastSettings: 1, TAS_setFixedDelta: 1, TAS_nativeOptions: 1 };
  function callBridge(name, ...args) {
    if (nativeMode || bridgeMode === 'native') {
      const n = String(name || '');
      if (n === 'TAS_applyFastSettings') { try { nativeSyncOptions(true); } catch (_) {} }
      if (NATIVE_LEGACY_BRIDGE_CMDS[n]) return nativeCall(n, ...args);
      return undefined;
    }
    // If SWF heartbeat is active, always queue for SWF (it can only receive via return value).
    if (bridgeMode === 'swf' || (Date.now() - swfLastHeartbeat < 5000)) {
      swfCmdQueue.push({ name, args });
      return undefined;
    }
    if (bridgeMode === 'ei' && player && typeof player.callExternalInterface === 'function') {
      try { return player.callExternalInterface(name, ...args); } catch (e) { return undefined; }
    }
    if (bridgeMode === 'http') {
      httpBridgeCall(name, ...args);
      return undefined;
    }
    return undefined;
  }

  async function callBridgeAsync(name, ...args) {
    if (nativeMode || bridgeMode === 'native') {
      const n = String(name || '');
      if (n === 'TAS_getState') return nativeState ? Object.assign({}, nativeState) : null;
      if (n === 'TAS_getInfo') return { name: 'LTF3 TAS Steam Native Bridge', version: 3, native: true, state: nativeState ? Object.assign({}, nativeState) : null };
      if (n === 'TAS_applyFastSettings') { try { nativeSyncOptions(true); } catch (_) {} }
      if (NATIVE_LEGACY_BRIDGE_CMDS[n]) return await nativeCall(n, ...args);
      return undefined;
    }
    if (bridgeMode === 'swf' || (Date.now() - swfLastHeartbeat < 5000)) {
      swfCmdQueue.push({ name, args });
      return true;
    }
    if (bridgeMode === 'ei' && player && typeof player.callExternalInterface === 'function') {
      try { return player.callExternalInterface(name, ...args); } catch (e) { return undefined; }
    }
    if (bridgeMode === 'http') return await httpBridgeCall(name, ...args);
    return undefined;
  }

  // Request a game simulation speed multiplier (1 normal, 1.45 fast-forward,
  // 0.33 slow-mo). With the SWF frame bridge, the next Main.enterFrameTick
  // consumes it via window.addSpeed(); legacy EI/HTTP modes use TAS_setSpeed.
  function tasSetGameSpeed(v) {
    const n = Number(v);
    if (!Number.isFinite(n) || n <= 0) return false;
    if (nativeMode) return false;
    if (bridgeMode === 'swf' || (Date.now() - swfLastHeartbeat < 5000)) {
      pendingSpeedMultiplier = n;
      return true;
    }
    tasSetGameSpeed(n);
    return false;
  }

  async function detectBridge() {
    bridgeAvailable = false;
    bridgeMode = null;
    // Try ExternalInterface first
    for (let i = 0; i < 20; i++) {
      try {
        if (player && typeof player.callExternalInterface === 'function') {
          const info = player.callExternalInterface('TAS_getInfo');
          const bname = info && (info.name || (info.bridgeInfo && info.bridgeInfo.name));
          if (bname) {
            bridgeAvailable = true;
            bridgeMode = 'ei';
            bridgeStatusEl.textContent = 'connected (EI)';
            setStatus('Bridge connected: ' + bname);
            refreshBridgeState();
            applyProfileSetup({ silent: true }).catch(() => {});
            applyPilot().catch(() => {});
            applyAbort().catch(() => {});
            return true;
          }
        }
      } catch (_) {}
      await sleep(250);
    }
    // Fallback: HTTP polling bridge (SWF posts state to server)
    for (let i = 0; i < 120; i++) {
      try {
        // If SWF->JS heartbeat already arrived, keep SWF mode (it carries commands).
        if (bridgeMode === 'swf' || (Date.now() - swfLastHeartbeat < 5000)) {
          bridgeAvailable = true; bridgeMode = 'swf';
          bridgeStatusEl.textContent = 'connected (SWF)';
          if (isBridgeBootStatus()) setStatus('Bridge connected (SWF->JS heartbeat)');
          refreshBridgeState();
          applyProfileSetup({ silent: true }).catch(() => {});
          return true;
        }
        const r = await fetch(tasApi('/api/tas/state'), { cache: 'no-store' });
        const j = await r.json();
        if (j && j.state) {
          // If this state was posted by SWF heartbeat, use SWF mode
          if (j.state.mode === 'swf-ei') {
            bridgeAvailable = true; bridgeMode = 'swf';
            bridgeStatusEl.textContent = 'connected (SWF)';
            if (isBridgeBootStatus()) setStatus('Bridge connected (SWF->JS heartbeat)');
            refreshBridgeState();
            applyProfileSetup({ silent: true }).catch(() => {});
            return true;
          }
          bridgeAvailable = true;
          bridgeMode = 'http';
          bridgeStatusEl.textContent = 'connected (HTTP)';
          setStatus('Bridge connected: HTTP polling');
          refreshBridgeState();
          applyProfileSetup({ silent: true }).catch(() => {});
          applyPilot().catch(() => {});
          applyAbort().catch(() => {});
          return true;
        }
        if (j && j.ok && !j.state) {
          bridgeStatusEl.textContent = 'server ok, waiting for SWF...';
        }
      } catch (_) {
        bridgeStatusEl.textContent = 'waiting for server...';
      }
      await sleep(500);
    }
    bridgeStatusEl.textContent = 'not available (retrying...)';
    return false;
  }

  function beginManualRecordSession(message) {
    recordWaitForPlanner = false;
    recordAnchorKind = 'manual';
    recordAnchorFrame = frame + 1;
    recordDayStarted = true;
    recordNextFrame = 0;
    setStatus(message);
  }

  function updateReplayAlignment(st) {
    const el = $('replayAlignment');
    if (!el) return;
    const applied = Array.isArray(st.inputLog)
      ? st.inputLog.filter((e) => e && typeof e.rel === 'number' && e.rel >= 0 && (e.source === 'sched' || e.source === 'day'))
      : [];
    if (!applied.length) { el.textContent = 'not checked'; return; }
    let timeline = [];
    try { timeline = JSON.parse(inputLogEl.value || '[]'); } catch (_) {}
    const expected = expandReplayEvents(timeline).filter((e) => e.dayRelative === true);
    if (!expected.length) { el.textContent = 'no day-relative Timeline events'; return; }
    for (let i = 0; i < applied.length; i++) {
      const a = applied[i];
      const e = expected[i];
      if (!e || a.rel !== Number(e.frame) || a.code !== dayVirtualKey(e) || Boolean(a.down) !== (e.type === 'down')) {
        el.textContent = `MISMATCH at ${i}: recorded ${e ? e.frame : '?'} -> applied ${a.rel}`;
        return;
      }
    }
    el.textContent = `OK ${applied.length}/${expected.length} inputs`;
  }

  function applyBridgeState(st, quiet = false) {
    if (!st) return;
    lastBridgeState = st;
    traceSample(st);
    bridgeAvailable = true;
    if (!quiet) bridgeStatusEl.textContent = (nativeMode || bridgeMode === 'native') ? 'connected (steam-native)' : ('connected (' + (bridgeMode === 'ei' ? 'EI' : 'HTTP') + ')');
    if (typeof st.frame === 'number') frame = st.frame;
    if (typeof st.dayActive === 'boolean') dayActive = st.dayActive;
    if (typeof st.dayReady === 'boolean') dayReady = st.dayReady;
    if (typeof st.dayFrame === 'number') dayFrame = st.dayFrame;
    if (typeof st.dayReadyFrame === 'number') dayReadyFrame = st.dayReadyFrame;
    if (dayReadyFrame >= 0) lastDayReadyFrame = dayReadyFrame;
    if (!dayActive) {
      dayReadyFrame = -1;
      dayReady = false;
      dayFrame = -1;
    }
    if (typeof st.dayLauncher === 'string') dayLauncher = st.dayLauncher;
    if (recording && recordWaitForPlanner && dayActive && dayReady && dayReadyFrame >= 0) {
      recordWaitForPlanner = false;
      recordAnchorKind = 'planner';
      recordAnchorFrame = dayReadyFrame;
      recordDayStarted = true;
      recordNextFrame = 0;
      setStatus('Recording DAY inputs from launcher-ready frame');
    } else if (recording && recordWaitForPlanner && st.plannerActive === false && st.plannerCount > 0 && st.plannerIndex >= st.plannerCount) {
      beginManualRecordSession('Planner already finished; recording from current frame as day start');
    } else if (recording && recordAnchorKind === 'planner' && recordDayStarted && !dayActive) {
      recordDayStarted = false;
      setStatus('DAY finished; launcher inputs captured');
    }
    if (rngCallsEl) rngCallsEl.textContent = String(st.rngCalls ?? '-');
    if (stateLogEl && !stateLogEl.matches(':focus')) stateLogEl.value = JSON.stringify(st, null, 2);
    updateReplayAlignment(st);
    updatePlannerStatus(st);
    updateAngleStatus(st);
    // Apply START-requested speed using the game's stock F/G speed keys:
    // F toggleTurbo() => _deltaTurboMult 1.45 (+ extra ticks when >1),
    // G toggleSloMo() => 0.33, normal => 1.
    if (st && typeof st.requestedSpeed === 'string' && st.requestedSpeed !== lastAppliedRequestedSpeed) {
      lastAppliedRequestedSpeed = st.requestedSpeed;
      const rs = st.requestedSpeed.toLowerCase();
      const speedEl = document.getElementById('speed');
      if (speedEl) { speedEl.value = '1'; }
      try { if (player) player.playbackRate = 1; } catch (_) {}
      if (hasBridge()) {
        applyStartSpeed(rs).catch(() => {});
      } else {
        setStatus('START speed requested: ' + rs + ' (bridge not connected)');
      }
    }
    updateAbortStatus(st);
    syncUi();
  }

  function normalizeTasAttemptStart(st) {
    if (!st) return st;
    try {
      // User-requested anchor: first shop frame, minus 1 to emulate a 1-frame skipped starting cutscene.
      if (tasAttemptShopStartFrame < 0) {
        const f = Number(st.frame);
        if (st.inShop && Number.isFinite(f) && f >= 0 && (tasAttemptArmFrame < 0 || f >= tasAttemptArmFrame)) {
          tasAttemptShopStartFrame = f;
        }
      }
      if (tasAttemptShopStartFrame >= 0) {
        return Object.assign({}, st, { tasAttemptStartFrame: tasAttemptShopStartFrame - 1, _startFrameSource: 'shopFrame-1' });
      }
      // Fallback: START cutscene-begin frame from planner log.
      const logs = Array.isArray(st.plannerLog) ? st.plannerLog : [];
      let found = -1;
      for (let i = 0; i < logs.length; i++) {
        const m = String(logs[i] || '').match(/START: cutscene began frame=(\d+)/);
        if (m) {
          const f = Number(m[1]);
          if (Number.isFinite(f) && f >= 0) found = f;
        }
      }
      if (found >= 0) {
        st = Object.assign({}, st, { tasAttemptStartFrame: found, _startFrameSource: 'plannerLog' });
      }
    } catch (_) {}
    return st;
  }

  async function refreshBridgeState() {
    let st = null;
    if (nativeMode || bridgeMode === 'native') {
      st = nativeState ? Object.assign({}, nativeState) : null;
      st = normalizeTasAttemptStart(st);
      applyBridgeState(st, true);
      renderTasAttempt(st);
      return;
    }
    if (bridgeMode === 'ei' && player && typeof player.callExternalInterface === 'function') {
      try { st = player.callExternalInterface('TAS_getState'); } catch (_) {}
    } else if (bridgeMode === 'http') {
      try {
        const r = await fetch(tasApi('/api/tas/state'), { cache: 'no-store' });
        const j = await r.json();
        st = j.state || null;
      } catch (_) {}
    }
    st = normalizeTasAttemptStart(st);
    // Prefer shop-frame anchor per user: first shop frame, minus 1 (emulates 1-frame skipped cutscene).
    if (st && tasAttemptShopStartFrame < 0) {
      const f = Number(st.frame);
      if (st.inShop && Number.isFinite(f) && f >= 0 && (tasAttemptArmFrame < 0 || f >= tasAttemptArmFrame)) {
        tasAttemptShopStartFrame = f;
      }
    }
    if (st && tasAttemptShopStartFrame >= 0) {
      st = Object.assign({}, st, { tasAttemptStartFrame: tasAttemptShopStartFrame - 1, _startFrameSource: 'shopFrame-1' });
    }
    applyBridgeState(st);
    renderTasAttempt(st);
    if (st && (st.tasAttemptActive || (tasReviewRecording && st.tasAttemptEndFrame >= 0))) {
      const wasRecording = tasReviewRecording;
      tasReviewRecording = !!st.tasAttemptActive || tasReviewRecording;
      if (!tasReviewRaf) captureReviewFrame(st);
      if (!st.tasAttemptActive && st.tasAttemptEndFrame >= 0) {
        // Grab one last frame before stopping.
        if (wasRecording || tasReviewRecording) { try { captureReviewFrame(st, true); } catch (_) {} }
        tasReviewRecording = false;
        stopTasReviewCapture();
        const pos = $('tasReviewPos');
        if (pos && ($('tasReviewImage')?.style.display === 'none' || !$('tasReviewImage')?.style.display)) {
          pos.textContent = `review: ${tasReviewFrames.length} frames recorded`;
        }
        if (wasRecording) setStatus(`TAS attempt finished. Recorded ${tasReviewFrames.length} frames. Click Review TAS Attempt to inspect.`);
      }
    }
  }

  async function syncBridgeFrame() {
    if (!hasBridge() || frameSyncBusy) return;
    if (nativeMode || bridgeMode === 'native') {
      const st = nativeState ? Object.assign({}, nativeState) : null;
      applyBridgeState(st, true);
      renderTasAttempt(st);
      return;
    }
    frameSyncBusy = true;
    try {
      let st = null;
      if (bridgeMode === 'ei' && player && typeof player.callExternalInterface === 'function') {
        try { st = player.callExternalInterface('TAS_getState'); } catch (_) {}
      } else if (bridgeMode === 'http') {
        const r = await fetch(tasApi('/api/tas/state'), { cache: 'no-store' });
        const j = await r.json();
        st = j.state || null;
      }
      applyBridgeState(st, true);
      renderTasAttempt(st);
      if (st && (st.tasAttemptActive || (tasReviewRecording && st.tasAttemptEndFrame >= 0))) {
        const wasRecording = tasReviewRecording;
        tasReviewRecording = !!st.tasAttemptActive || tasReviewRecording;
        if (!tasReviewRaf) captureReviewFrame(st);
        if (!st.tasAttemptActive && st.tasAttemptEndFrame >= 0) {
          if (wasRecording || tasReviewRecording) { try { captureReviewFrame(st, true); } catch (_) {} }
          tasReviewRecording = false;
          stopTasReviewCapture();
          const pos = $('tasReviewPos');
          if (pos && ($('tasReviewImage')?.style.display === 'none' || !$('tasReviewImage')?.style.display)) {
            pos.textContent = `review: ${tasReviewFrames.length} frames recorded`;
          }
          if (wasRecording) setStatus(`TAS attempt finished. Recorded ${tasReviewFrames.length} frames. Click Review TAS Attempt to inspect.`);
        }
      }
    } catch (_) {}
    frameSyncBusy = false;
  }

  async function readBridgeState() {
    if (nativeMode || bridgeMode === 'native') {
      return normalizeTasAttemptStart(nativeState ? Object.assign({}, nativeState) : null);
    }
    if (bridgeMode === 'ei' && player && typeof player.callExternalInterface === 'function') {
      try { return normalizeTasAttemptStart(player.callExternalInterface('TAS_getState')); } catch (_) { return null; }
    }
    if (bridgeMode === 'http') {
      try {
        const r = await fetch(tasApi('/api/tas/state'), { cache: 'no-store' });
        const j = await r.json();
        return normalizeTasAttemptStart(j.state || null);
      } catch (_) { return null; }
    }
    return null;
  }

  async function waitForSequence(prevSeq, timeoutMs = 3000) {
    const t0 = performance.now();
    while (performance.now() - t0 < timeoutMs) {
      const st = await readBridgeState();
      if (st && typeof st.sequenceId === 'number' && st.sequenceId > prevSeq) return st;
      await sleep(50);
    }
    return await readBridgeState();
  }

  async function setFrameSync(on) {
    frameSync = !!on;
    if (hasBridge()) await callBridgeAsync('TAS_setFrameSync', frameSync);
  }

  async function waitForBridge(timeoutMs = 10000) {
    if (hasBridge()) return true;
    const t0 = performance.now();
    while (performance.now() - t0 < timeoutMs) {
      if (hasBridge()) return true;
      await sleep(50);
    }
    return false;
  }

  function readRenderOptionsFromUi() {
    return normalizeRenderOptions({
      backend: $('renderBackend') ? $('renderBackend').value : renderOptions.backend,
      quality: $('renderQuality') ? $('renderQuality').value : renderOptions.quality,
      scalePct: $('renderScalePct') ? $('renderScalePct').value : renderOptions.scalePct,
    });
  }
  function syncRenderOptionControls() {
    try {
      renderOptions = normalizeRenderOptions(renderOptions);
      if ($('renderBackend')) $('renderBackend').value = renderOptions.backend;
      if ($('renderQuality')) $('renderQuality').value = renderOptions.quality;
      if ($('renderScalePct')) $('renderScalePct').value = String(renderOptions.scalePct);
    } catch (_) {}
  }
  function applyPlayerRenderSize() {
    const ro = normalizeRenderOptions(renderOptions);
    const pct = ro.scalePct;
    const s = pct / 100;
    const w = Math.max(1, Math.round(960 * s));
    const h = Math.max(1, Math.round(600 * s));
    try {
      if (player) {
        player.style.width = w + 'px';
        player.style.height = h + 'px';
        if (s < 0.999) {
          player.style.transform = 'scale(' + (1 / s) + ')';
          player.style.transformOrigin = 'top left';
        } else {
          player.style.transform = '';
          player.style.transformOrigin = '';
        }
        player.style.maxWidth = '100%';
      }
      const pc = $('playerContainer');
      if (pc) {
        pc.style.width = (s < 0.999 ? 960 : w) + 'px';
        pc.style.height = (s < 0.999 ? 600 : h) + 'px';
        pc.style.maxWidth = '100%';
      }
      const wrap = $('playerWrap');
      if (wrap) wrap.style.minHeight = Math.min(480, s < 0.999 ? 600 : h) + 'px';
      const ov = $('tasOverlay');
      if (ov && wrap && pc) {
        const cr = pc.getBoundingClientRect();
        const wr = wrap.getBoundingClientRect();
        ov.style.left = Math.max(0, Math.round(cr.left - wr.left + 10)) + 'px';
        ov.style.top = Math.max(0, Math.round(cr.top - wr.top + 10)) + 'px';
      }
      window.__tasRenderScale = s;
    } catch (_) {}
    try { setTimeout(() => { try { renderRenderingUi(); syncPerfUi(); } catch (_) {} }, 250); } catch (_) {}
    return { pct, w, h };
  }
  function applyPlayerRenderScale(scale) {
    const n = Number(scale);
    if (!Number.isFinite(n)) return tasRenderScaleValue();
    saveRenderOptions({ scalePct: n * 100 });
    applyPlayerRenderSize();
    syncPerfUi();
    return tasRenderScaleValue();
  }
  function renderRenderingUi() {
    try {
      const ro = normalizeRenderOptions(renderOptions);
      const targetW = Math.round(960 * ro.scalePct / 100);
      const targetH = Math.round(600 * ro.scalePct / 100);
      let canvasTxt = 'no canvas yet';
      try {
        const p = player || document.querySelector('ruffle-player');
        const c = p && p.shadowRoot && p.shadowRoot.querySelector('canvas');
        if (c) {
          const r = c.getBoundingClientRect();
          canvasTxt = 'canvas ' + c.width + 'x' + c.height;
          if (Math.abs(r.width - c.width) > 1 || Math.abs(r.height - c.height) > 1) {
            canvasTxt += ' (displayed ' + Math.round(r.width) + 'x' + Math.round(r.height) + ')';
          }
        }
      } catch (_) {}
      let appliedTxt = 'not loaded yet';
      try {
        const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
        const lc = api && api.loadedConfig;
        if (lc) {
          appliedTxt = 'renderer=' + (lc.preferredRenderer || 'auto') + ', quality=' + (lc.quality || 'auto') + ', frameRate=' + (lc.frameRate || 'SWF') + ', wmode=' + (lc.wmode || 'window');
        }
      } catch (_) {}
      const used = ruffleRenderInfo.usedRenderer || 'not reported yet';
      const errShown = ruffleRenderInfo.errors.slice(0, 2);
      const errTxt = errShown.length ? (errShown.join(' | ') + (ruffleRenderInfo.errors.length > 2 ? ' (+' + (ruffleRenderInfo.errors.length - 2) + ' more)' : '')) : 'none';
      const platform = 'WebGPU ' + ((typeof navigator !== 'undefined' && navigator.gpu) ? 'available' : 'unavailable');
      const unsupportedBackend = (used === 'webgl' || used === 'canvas');
      const gfxLabel = tasGfxProfileLabel();
      let webgpuTxt = 'not probed';
      if (browserGpuInfo.webgpuAdapter) {
        const wa = browserGpuInfo.webgpuAdapter;
        webgpuTxt = [wa.vendor, wa.architecture, wa.device, wa.isFallbackAdapter ? 'fallback/software' : ''].filter(Boolean).join(' ') || 'adapter present';
      } else if (browserGpuInfo.webgpuError) webgpuTxt = browserGpuInfo.webgpuError;
      const lines = nativeMode ? [
        'Steam native mode: the game runs in a separate Steam ruffle_desktop.exe window using native wgpu (not browser WebGL/ANGLE).',
        'native backend: ' + (gfxLabel || 'Steam native backend') + ' | native bridge: ' + (nativeConnected ? ('connected, frame ' + csStats.frame + ', screen ' + ((nativeState && nativeState.screen) || '?')) : 'waiting for native game...'),
        'browser Rendering & FPS Options (renderer/quality/size below) apply only to the browser Ruffle player and are not used by the Steam-native window; choose Vulkan / DirectX 12 / OpenGL in LTF3TASSteam.exe instead.',
        'steam-native bridge: /api/native/poll + /api/native/state + /api/native/events (SSE); launch FlashVars -Pnative=1 -Pcid=... -Pbridge=...; frame counter, fixed delta and cutscene skip run inside the native SWF.'
      ] : [
        'selected: renderer=' + ro.backend + (ro.backend === 'auto' ? ' (Ruffle auto)' : '') + ' | quality=' + ro.quality + (ro.quality === 'auto' ? ' (game/Ruffle default)' : '') + ' | size=' + ro.scalePct + '% (' + targetW + 'x' + targetH + ' target; ' + canvasTxt + ')',
        'loaded SWF config: ' + appliedTxt + ' | actual Ruffle renderer: ' + used + ' | platform: ' + platform,
        'renderer fallback/error log: ' + errTxt + (unsupportedBackend ? ' [unsupported backend warning: direct WebGL/Canvas 2D do not support BitmapData.draw for this game in this Ruffle build and stall START/menu transitions; use Auto, WGPU over WebGL, or WebGPU.]' : ''),
        'desktop launch profile: ' + (gfxLabel || 'not set (browser/default launch)'),
        'browser GPU: WebGL=' + (browserGpuInfo.webglRenderer || 'not probed') + (browserGpuInfo.webglVendor ? ' [' + browserGpuInfo.webglVendor + ']' : '') + ' | WebGPU=' + webgpuTxt,
        'Renderer and quality apply on next Load/Reload SWF; render size applies immediately. Use Fast settings (or Antialiasing Off) for in-game low stage quality; measure FPS with the Frame Lag Tracker.'
      ];
      const el = $('renderStatus');
      if (el) el.textContent = lines.join('\n');
    } catch (_) {}
  }
  function ensurePlayer() {
    if (player) return player;
    const ruffle = window.RufflePlayer?.newest();
    if (!ruffle) throw new Error('Ruffle not found. Check /web/ruffle/ruffle.js');
    player = ruffle.createPlayer();
    player.style.width = '960px';
    player.style.height = '600px';
    $('playerContainer').innerHTML = '';
    $('playerContainer').appendChild(player);
    ruffleApi = player.ruffle ? player.ruffle() : player;
    applyPlayerRenderSize();
    return player;
  }

  function destroyPlayerForSeedReload() {
    try { if (bridgePoll) { clearInterval(bridgePoll); bridgePoll = 0; } } catch (_) {}
    try { if (rafId) { cancelAnimationFrame(rafId); rafId = 0; } } catch (_) {}
    try {
      if (player && player.parentNode) player.parentNode.removeChild(player);
      else if ($('playerContainer')) $('playerContainer').innerHTML = '';
    } catch (_) {}
    player = null;
    ruffleApi = null;
    bridgeAvailable = false;
    bridgeMode = null;
  }

  // Parse the optional Ruffle native seed field (EFFECTIVE only while Force
  // RNG is checked). Returns {active, seed, fakeMs, error}. Web Ruffle's clock
  // is millisecond-granular, so only seeds divisible by 8 are reachable.
  function parseRuffleSeedConfig(apply) {
    const raw = String($('ruffleSeed')?.value || '').trim();
    if (!raw || /^(auto|off|none|clock)$/i.test(raw)) return { active: false };
    const force = !!$('forceRng')?.checked;
    if (!force) return { active: false, ignoredNoForce: true };
    let n;
    if (/^0x[0-9a-f]+$/i.test(raw)) n = parseInt(raw.slice(2), 16);
    else if (/^\d+$/.test(raw)) n = Number(raw);
    else return { active: false, error: 'Ruffle seed must be decimal or 0x hex' };
    if (!Number.isFinite(n) || n < 0 || n > 0xffffffff) {
      return { active: false, error: 'Ruffle seed must be in 0..0xFFFFFFFF (unsigned 32-bit)' };
    }
    const u = n >>> 0;
    if ((u & 7) !== 0) {
      const down = (u & ~7) >>> 0;
      const up = ((u + 7) & ~7) >>> 0;
      return {
        active: false,
        error: 'Ruffle web seeds must be multiples of 8 (millisecond clock); nearest valid: ' +
          down + ' (0x' + down.toString(16) + ') or ' + up + ' (0x' + up.toString(16) + ')'
      };
    }
    const harness = window.RuffleSeedHarness;
    if (!harness || typeof harness.setSeed !== 'function') {
      return { active: false, error: 'Ruffle seed harness missing (web/ruffle-seed.js)' };
    }
    if (!apply) {
      const ms = harness.seedToMs(u);
      return { active: true, dryRun: true, seed: u, fakeMs: ms };
    }
    const applied = harness.setSeed(u);
    if (!applied || !applied.ok) return { active: false, error: applied?.error || 'Ruffle seed rejected' };
    return { active: true, seed: u, fakeMs: applied.fakeMs };
  }

  function tasPerfStore(key, value) {
    try {
      if (value === null || value === undefined || value === '') localStorage.removeItem('ltf3_tas_perf_' + key);
      else localStorage.setItem('ltf3_tas_perf_' + key, String(value));
    } catch (_) {}
  }
  function syncPerfUi() {
    try {
      const ro = normalizeRenderOptions(renderOptions);
      const scale = ro.scalePct / 100;
      const sel = $('perfRenderScale');
      if (sel) {
        const val = String(scale);
        const has = Array.prototype.some.call(sel.options || [], o => String(o.value) === val);
        if (has) { if (String(sel.value) !== val) sel.value = val; }
        else if (sel.value !== '') sel.value = '';
      }
      const rSel = $('perfRenderer');
      if (rSel) {
        const mode = ro.backend;
        const norm = (mode === 'webgpu' || mode === 'wgpu-webgl' || mode === 'webgl') ? mode : 'auto';
        if (String(rSel.value) !== norm) rSel.value = norm;
      }
      const cap = $('preserveWebglBuffer');
      if (cap) cap.checked = !!window.__tasPreserveWebglBuffer;
      const st = $('perfStatus');
      if (st) {
        const capOn = !!window.__tasPreserveWebglBuffer;
        st.textContent = 'render ' + ro.scalePct + '% | renderer ' + ro.backend + ' | quality ' + ro.quality + (capOn ? ' | preserve WebGL buffer ON (slower)' : ' | capture compat off');
      }
      syncRenderOptionControls();
    } catch (_) {}
  }
  function syncRuffleSeedUi() {
    const inp = $('ruffleSeed');
    const note = $('ruffleSeedNote');
    if (!inp) return;
    const force = !!$('forceRng')?.checked;
    inp.disabled = !force;
    const raw = String(inp.value || '').trim();
    let text = 'Leave blank for the stock wall-clock Ruffle seed.';
    if (!force) {
      text = 'Requires Force RNG; applies on Load SWF.';
    } else if (!raw || /^(auto|off|none|clock)$/i.test(raw)) {
      text = 'Auto: Ruffle seeds from the current wall clock (stock).';
    } else {
      const cfg = parseRuffleSeedConfig(false);
      if (cfg.error) text = cfg.error;
      else if (cfg.active) {
        const hx = '0x' + (cfg.seed >>> 0).toString(16);
        const statusNote = (window.__tasRuffleSeedApplied === ('seed:' + (cfg.seed >>> 0))) ? 'active now' : 'applies on next Load SWF';
        text = 'Seed ' + hx + ' (' + cfg.seed + ') -> fixed Date ms ' + cfg.fakeMs + '; ' + statusNote + '.';
      }
    }
    if (note) note.textContent = text;
  }

  async function loadSwf(url) {
    if (nativeMode) {
      if (url) swfUrl = url;
      if (bridgeStatusEl) bridgeStatusEl.textContent = nativeConnected ? 'connected (steam-native)' : 'waiting for native Steam Ruffle...';
      setStatus('Native Steam Ruffle mode: the game runs in the separate Steam ruffle_desktop.exe window; browser SWF loading is disabled. Restart LTF3TASSteam.exe to reconnect.');
      return;
    }
    if (url) swfUrl = url;
    lastPackForceSpecSent = null;
    packScreenAwaitingContinue = false;
    lastUnlockedSyncKey = '';
    maxBonusLoadFreshDone = false;
    maxBonusLoadFreshPromise = null;
    scrollTableState.allOrderFromSwf = { body: false, launcher: false, stage: false, boost: false };
    lastAppliedRequestedSpeed = '';
    ruffleRenderInfo.usedRenderer = '';
    ruffleRenderInfo.errors.length = 0;
    syncRenderOptionControls();
    // Seed config must be applied before Ruffle creates/loads the player so
    // the very first native ActionScript Math.random() sees the fixed clock.
    // Precedence: Force RNG off => stock wall-clock Ruffle seed (leftover text ignored).
    const seedCfg = parseRuffleSeedConfig(true);
    if (seedCfg.error) throw new Error(seedCfg.error);
    const seedKey = seedCfg.active ? ('seed:' + (seedCfg.seed >>> 0)) : 'off';
    const prevKey = window.__tasRuffleSeedApplied || 'off';
    if (seedCfg.active) {
      // A fresh Ruffle instance is needed so AvmRng is unseeded until the
      // first Math.random() call and picks up our fixed Date clock.
      if (prevKey !== seedKey || player) destroyPlayerForSeedReload();
    } else {
      try { window.RuffleSeedHarness?.clear?.(); } catch (_) {}
      if (prevKey !== 'off') destroyPlayerForSeedReload();
    }
    window.__tasRuffleSeedApplied = seedKey;
    syncRuffleSeedUi();
    try { const u = new URL(swfUrl, location.origin); if (!u.searchParams.get('cid')) u.searchParams.set('cid', tasCid); u.searchParams.set('_cb', String(Date.now())); swfUrl = u.pathname + u.search; } catch (_) {}
    $('swfLabel').textContent = swfUrl;
    ensurePlayer();
    applyPlayerRenderSize();
    bridgeAvailable = false;
    tickGateOpen = true;
    csStats.gateSkips = 0;
    lagReset();
    plannerTimingReset();
    swfFastBridgeSeen = false;
    swfFastApplied = false;
    swfFastReapplyRequested = true;
    swfSpeedBridgeSeen = false;
    swfFixedBridgeSeen = false;
    pendingSpeedMultiplier = null;
    swfState.speedMultiplier = 1;
    swfCmdQueue.length = 0; // stale commands belonged to the previous SWF instance
    bridgeStatusEl.textContent = 'connectingâ€¦';
    if (bridgePoll) { clearInterval(bridgePoll); bridgePoll = 0; }
    setStatus('Loading SWFâ€¦');
    const legacyPhysics = !!($('legacyPhysics') && $('legacyPhysics').checked);
    const config = {
      autoplay: 'on',
      unmuteOverlay: 'hidden',
      letterbox: 'on',
      contextMenu: 'on',
      logLevel: 'warn',
      warnOnUnsupportedContent: false,
      allowNetworking: 'all',
      allowScriptAccess: true,
      parameters: legacyPhysics ? { PoriginalBalance: '1', originalBalance: '1' } : {},
    };
    const ro = normalizeRenderOptions(renderOptions);
    if (ro.backend && ro.backend !== 'auto') config.preferredRenderer = ro.backend;
    if (ro.quality && ro.quality !== 'auto') config.quality = ro.quality;
    const cfgWmode = String(tasPerfOption('wmode', '') || '').trim().toLowerCase();
    if (cfgWmode && cfgWmode !== 'window' && cfgWmode !== 'auto') config.wmode = cfgWmode;
    const cfgScaleMode = String(tasPerfOption('scaleMode', '') || '').trim();
    if (cfgScaleMode && cfgScaleMode !== 'showAll') config.scale = cfgScaleMode;
    const p = ruffleApi.load({ url: swfUrl, ...config });
    if (p && typeof p.then === 'function') await p;
    try { applyPlayerRenderSize(); renderRenderingUi(); } catch (_) {}
    setTimeout(() => { try { renderRenderingUi(); } catch (_) {} }, 900);
    frame = 0;
    recordNextFrame = 0;
    dayActive = false;
    dayReady = false;
    dayFrame = -1;
    dayReadyFrame = -1;
    lastDayReadyFrame = -1;
    dayLauncher = '';
    recordDayArmed = false;
    recordDayStarted = false;
    recordWaitForPlanner = false;
    recordAnchorFrame = -1;
    recordAnchorKind = 'manual';
    lastTick = performance.now();
    playing = true;
    setStatus('SWF loaded (booting...). Bridge will connect when SWF is ready.');
    setMode(recording ? 'recording' : 'playing');
    startLoop();
    connectBridge();
  }

  // The SWF can take a long time to boot (large file under Ruffle), so keep
  // retrying until the bridge answers instead of giving up after one pass.
  // True while the status line still shows a boot/connection message (not a
  // run status). detectBridge/connectBridge can resolve up to 5 s after the
  // SWF heartbeat connected (EI probe loop sleeps 20x250 ms); their late
  // "Bridge connected" status must not clobber a running START's status.
  function isBridgeBootStatus() {
    const cur = statusEl?.textContent || '';
    return !cur || /Loading|Auto-load|Ready|connecting|Bridge connected|heartbeat/i.test(cur);
  }

  function connectBridge() {
    detectBridge().then((ok) => {
      if (ok) {
        if (bridgePoll) clearInterval(bridgePoll);
        bridgePoll = setInterval(refreshBridgeState, 500);
        if (isBridgeBootStatus()) setStatus('Bridge connected.');
        refreshBridgeState().catch(() => {});
      } else {
        const st = $('bridgeStatus');
        if (st && st.textContent !== 'connected (HTTP)') st.textContent = 'connecting... (retrying)';
        setTimeout(connectBridge, 2000);
      }
    }).catch(() => setTimeout(connectBridge, 2000));
  }

  function startLoop() {
    if (rafId) return;
    const tick = (now) => {
      rafId = requestAnimationFrame(tick);
      csStats.uiFrame++;
      if ((recording || replaying) && hasBridge()) syncBridgeFrame();
      if (!playing) { lastTick = now; return; }
      const dt = now - lastTick;
      const step = frameMs();
      if (dt >= step) {
        const steps = Math.min(5, Math.floor(dt / step));
        lastTick += steps * step;
        for (let i = 0; i < steps; i++) advanceFrame();
      }
    };
    rafId = requestAnimationFrame(tick);
  }

  function advanceFrame() {
    if (!hasBridge()) frame++;
    if (replaying) dispatchReplayForFrame(frame);
    syncUi();
  }

  function play() {
    if (!player) return;
    try { (player.ruffle ? player.ruffle() : player).play?.(); } catch {}
    playing = true;
    setMode(replaying ? 'replaying' : (recording ? 'recording' : 'playing'));
  }

  function pause() {
    if (!player) return;
    try { (player.ruffle ? player.ruffle() : player).pause?.(); } catch {}
    playing = false;
    setMode('paused');
  }

  async function frameAdvance() {
    if (!player) return;
    if (hasBridge()) {
      await callBridgeAsync('TAS_step', 1);
      await sleep(60);
      await refreshBridgeState();
      return;
    }
    const wasPlaying = playing;
    if (!wasPlaying) {
      play();
      await sleep(frameMs() + 8);
      pause();
    } else {
      const target = frame + 1;
      const t0 = performance.now();
      while (frame < target && performance.now() - t0 < 500) await sleep(5);
    }
  }

  function tasPause() {
    if (hasBridge()) { callBridge('TAS_pause'); setMode('tas-paused'); refreshBridgeState(); }
    pause();
  }
  function tasResume() {
    if (hasBridge()) { callBridge('TAS_resume'); setMode('playing'); refreshBridgeState(); }
    play();
  }
  async function tasStep(n) {
    if (!hasBridge()) return frameAdvance();
    if (bridgeMode === 'swf' || nativeMode) {
      // SWF bridge: no native step command yet; emulate by resume then pause.
      const steps = Math.max(1, n|0);
      for (let i = 0; i < steps; i++) {
        await callBridgeAsync('TAS_resume');
        await sleep(nativeMode ? 45 : 80);
        await callBridgeAsync('TAS_pause');
        await sleep(nativeMode ? 45 : 80);
      }
      refreshBridgeState();
      return;
    }
    callBridge('TAS_step', Math.max(1, n|0));
    setTimeout(refreshBridgeState, 40);
  }
  function setTasFixedDelta(enabled, delta) {
    const d = Number(delta);
    swfFixedDelta = (enabled && Number.isFinite(d) && d > 0) ? d : 0;
    if (nativeMode) {
      try { nativeSyncOptions(true); } catch (_) {}
      refreshBridgeState();
      return;
    }
    // The SWF frame bridge consumes swfFixedDelta every DeltaTimer tick via
    // window.addFixedDelta(); legacy bridge modes still use TAS_setFixedDelta.
    if (!(bridgeMode === 'swf' || (Date.now() - swfLastHeartbeat < 5000)) && hasBridge()) {
      callBridge('TAS_setFixedDelta', swfFixedDelta > 0 ? swfFixedDelta : false);
    }
    refreshBridgeState();
  }
  function setRng(enabled, seed) {
    if (!hasBridge()) return;
    callBridge('TAS_setRngEnabled', !!enabled);
    if (enabled) callBridge('TAS_setRngSeed', seed >>> 0);
    refreshBridgeState();
  }

  // Fast settings (SWF cmd 4) set ProfileState.optionEnableTransition=false
  // among others. With transitions on, every cutscene end pays the Transition
  // fade-out animation (~5 frames at the 24fps cutscene screen rate:
  // measured intro skip 7f with transitions on vs 2f with fast settings).
  // A TAS run wants both off, so enabling auto-skip cutscenes also implies
  // fast settings at START arm / start-done (delivered via the 1s heartbeat
  // command queue, well before the intro cutscene ends).
  function shouldApplyFastSettings() {
    return !!($('fastSettings')?.checked || $('autoSkipCutscenes')?.checked);
  }
  function applyFastSettings(force) {
    const on = !!$('fastSettings')?.checked;
    if (!on && !force) { setStatus('Fast settings not enabled (checkbox off).'); return; }
    if (nativeMode) {
      swfFastReapplyRequested = true;
      try { nativeSyncOptions(true); } catch (_) {}
      nativeCall('TAS_applyFastSettings').catch(() => {});
      setStatus('Fast settings applied to native Steam Ruffle: Quality=Potato (50%, antialiasing Off, low, effects/clouds Off), UI Animations=off, Screen Transitions=off, Confirm Save Deletion=off.');
      return;
    }
    // Primary path (PatchFrameBridge v4): window.addFast() is called by the
    // SWF every frame; truthy -> the splice applies the options + calls
    // Main.applyRenderQuality(). Request one application now (and on screen
    // changes / profile loads) instead of returning truthy every frame.
    // Fallback for older SWFs that never call addFast: queue ONE heartbeat cmd 4.
    swfFastReapplyRequested = true;
    if (!swfFastBridgeSeen) swfCmdQueue.push({ name: 'TAS_applyFastSettings', args: [] });
    setStatus('Fast settings applied: Quality=Potato (50%, antialiasing Off, low, effects/clouds Off), UI Animations=off, Screen Transitions=off, Confirm Save Deletion=off.');
  }

  // -------------------------------------------------------------------------
  // Planner preset: "Max bonus" - fresh stock profile once on load, no TAS
  // save-progress shortcuts. The profile is reset to a brand-new stock
  // ProfileState ONCE when the game/SWF loads with the preset active (blank
  // progress, empty premium cache, RP timer = load time); subsequent STARTs /
  // story runs keep the profile progress (bonus shop upgrades, BP, unlocks)
  // so the Max bonus category can complete all bonus shop upgrades over many
  // story runs. Disables TAS mechanisms that edit profile/bonus progress:
  //   - Unlock all items / Custom Unlock Settings (TAS_profile unlocks CSV)
  //   - legacy Unlock bonus shop & black market upgrades toggle
  //   - TAS over-level / Bonus shop Off profile edit controls
  //   - the TAS Registry unlock-key rewrite (restored by stockfresh)
  // Pack Planner card forcing is intentionally NOT disabled: forcing remains
  // available in the Max bonus preset as long as the forced formation is
  // validated as a stock-valid sequence that can happen in normal gameplay.
  // -------------------------------------------------------------------------
  const PLANNER_PRESET_STORAGE_KEY = 'ltf3_tas_preset_v1';
  let plannerPresetMaxBonus = false;
  let maxBonusLoadFreshDone = false;
  let maxBonusLoadFreshPromise = null;
  function maxBonusPresetActive() { return !!plannerPresetMaxBonus; }
  function updatePlannerPresetStatusText() {
    const st = $('plannerPresetStatus');
    if (!st) return;
    const fromUrl = !!(window.__tasPlannerPresetInit && window.__tasPlannerPresetInit.fromUrl);
    const src = fromUrl ? ' [launcher/URL]' : '';
    st.textContent = plannerPresetMaxBonus
      ? ('Max bonus preset ON' + src + ': loads a fresh stock profile once when the game loads (0 BP, 0 Sardines, fresh RP timer, first-time purchase bonus/tutorial gift reset); progress persists across STARTs/runs. TAS unlock/lock and bonus-shop/over-level edits are disabled. Pack Planner card forcing remains enabled for stock-valid formations.')
      : ('Preset off' + src + ': custom TAS profile setup.');
  }
  function syncPlannerPresetControlLocks() {
    const on = !!plannerPresetMaxBonus;
    const ids = ['unlockAllItems', 'btnCustomUnlock', 'unlockAllUpgrades', 'overlevelsOff', 'bonusShopOff',
      'overlevelsLevel', 'overlevelsPerCategory', 'overlevelsBody', 'overlevelsStage', 'overlevelsBoost', 'overlevelsBonus'];
    if (!on) {
      for (const id of ids) { const el = $(id); if (el) el.disabled = false; }
      try { syncOverlevelUi(); } catch (_) {}
      try { syncPackForceControls(); } catch (_) {}
      return;
    }
    try { syncOverlevelUi(); } catch (_) {}
    for (const id of ids) { const el = $(id); if (el) el.disabled = true; }
  }
  // Max bonus preset view of the Pack Planner table: a fresh stock
  // ProfileState has no item unlock keys, so every item-card / omega-fragment
  // item starts unowned. Until a run's live sync supplies actual progress,
  // pack odds and forced-formation validation use this fresh-stock state (so
  // e.g. forcing unowned item cards is accepted and only stock-valid card
  // sequences are allowed). Live sync after START / each pack still updates
  // the read-only table to the real game items owned at that point.
  function applyMaxBonusFreshPackView() {
    try {
      if (!customUnlockSettings) loadCustomUnlockSettings();
      for (const it of unlockableCatalogItems()) customUnlockSettings[it.id] = false;
      refreshScrollTableLocal();
      try { updateUnlockAllCheckbox(); } catch (_) {}
      try { updateCustomUnlockCount(); } catch (_) {}
      try { renderCustomUnlockList(); } catch (_) {}
      try { onPackPlannerUnlockOrStateChanged('preset-fresh'); } catch (_) {}
    } catch (_) {}
  }
  function restoreCustomUnlockViewAfterPreset() {
    try {
      customUnlockSettings = null;
      loadCustomUnlockSettings();
      refreshScrollTableLocal();
      try { updateUnlockAllCheckbox(); } catch (_) {}
      try { updateCustomUnlockCount(); } catch (_) {}
      try { renderCustomUnlockList(); } catch (_) {}
      try { onPackPlannerUnlockOrStateChanged('preset-off'); } catch (_) {}
    } catch (_) {}
  }
  function parsePlannerPresetUrlOverride() {
    try {
      const q = new URL(location.href).searchParams;
      let key = 'preset';
      let raw = q.get('preset');
      if (raw === null) { key = 'maxbonus'; raw = q.get('maxbonus'); }
      if (raw === null) { key = 'maxBonus'; raw = q.get('maxBonus'); }
      if (raw === null) { key = 'maxBonusPreset'; raw = q.get('maxBonusPreset'); }
      if (raw === null) return null;
      const s = String(raw).trim().toLowerCase();
      if (!s) return null;
      if (/^(maxbonus|max-bonus|max_bonus|bonus|max|on|true|1|yes|enabled)$/.test(s)) return { value: true, key: key, raw: s };
      if (/^(off|false|0|no|none|disabled|stock|custom)$/.test(s)) return { value: false, key: key, raw: s };
      return null;
    } catch (_) { return null; }
  }
  function initPlannerPresetUi() {
    let stored = '';
    try { stored = String(localStorage.getItem(PLANNER_PRESET_STORAGE_KEY) || ''); } catch (_) {}
    // The Steam launcher (LTF3TASSteam.exe) passes preset=maxbonus when its
    // "Max bonus preset" checkbox is checked and preset=off when unchecked, so
    // the launcher choice wins over any older saved control-panel setting for
    // this launch (also available to browser launches as ?preset=maxbonus|off,
    // or maxbonus=1/0).
    const urlOverride = parsePlannerPresetUrlOverride();
    const fromUrl = !!urlOverride;
    if (fromUrl) {
      plannerPresetMaxBonus = !!urlOverride.value;
      try { localStorage.setItem(PLANNER_PRESET_STORAGE_KEY, plannerPresetMaxBonus ? 'maxbonus' : ''); } catch (_) {}
    } else {
      plannerPresetMaxBonus = stored === 'maxbonus';
    }
    try {
      window.__tasPlannerPresetInit = {
        fromUrl: fromUrl,
        source: fromUrl ? 'url' : (stored === 'maxbonus' ? 'localStorage' : 'default'),
        urlKey: fromUrl ? urlOverride.key : '',
        urlRaw: fromUrl ? urlOverride.raw : '',
        active: !!plannerPresetMaxBonus
      };
    } catch (_) {}
    const cb = $('presetMaxBonus');
    if (cb) {
      cb.checked = plannerPresetMaxBonus;
      cb.onchange = () => setPlannerPresetMaxBonus(!!cb.checked);
    }
    if (plannerPresetMaxBonus) {
      const ids = ['unlockAllItems', 'unlockAllUpgrades', 'bonusShopOff', 'overlevelsOff'];
      for (const id of ids) { const el = $(id); if (el && el.type === 'checkbox') el.checked = false; }
      applyMaxBonusFreshPackView();
    }
    syncPlannerPresetControlLocks();
    updatePlannerPresetStatusText();
  }
  function setPlannerPresetMaxBonus(on, opts) {
    const was = !!plannerPresetMaxBonus;
    plannerPresetMaxBonus = !!on;
    try { localStorage.setItem(PLANNER_PRESET_STORAGE_KEY, plannerPresetMaxBonus ? 'maxbonus' : ''); } catch (_) {}
    if (plannerPresetMaxBonus) {
      if (!was) { maxBonusLoadFreshDone = false; maxBonusLoadFreshPromise = null; }
      // Force every TAS save-progress mutation control off before locking it.
      // Pack Planner force controls are intentionally left enabled: card
      // forcing is allowed in the preset when the formation is stock-valid.
      const offIds = ['unlockAllItems', 'unlockAllUpgrades', 'bonusShopOff', 'overlevelsOff'];
      for (const id of offIds) { const el = $(id); if (el && el.type === 'checkbox') el.checked = false; }
      try { updatePackForceStatus(validatePackForceFormation(packForceState), ''); } catch (_) {}
      try { applyMaxBonusFreshPackView(); } catch (_) {}
      if (!was && hasBridge()) {
        // Apply the one-time fresh-profile load reset immediately when the
        // preset is switched on while a game is already loaded.
        try { ensureMaxBonusFreshProfileForLoad().catch(() => {}); } catch (_) {}
      }
    } else {
      try { restoreCustomUnlockViewAfterPreset(); } catch (_) {}
    }
    const cb = $('presetMaxBonus');
    if (cb && cb.checked !== plannerPresetMaxBonus) cb.checked = plannerPresetMaxBonus;
    syncPlannerPresetControlLocks();
    updatePlannerPresetStatusText();
    if (!(opts && opts.silent)) {
      setStatus(plannerPresetMaxBonus
        ? 'Preset Max bonus enabled: loads a fresh stock profile once when the game loads (first-time purchase bonus/tutorial gift reset); progress persists across STARTs/runs. TAS unlock/lock and bonus-shop/over-level edits are disabled; Pack Planner card forcing remains available for stock-valid formations.'
        : 'Preset Max bonus disabled: custom TAS profile setup is active again.');
    }
  }
  async function resetStockProfileForMaxBonus() {
    if (!maxBonusPresetActive()) return { ok: true, skipped: true };
    // TAS_profile stockfresh clears the SWF CardOdds force config; invalidate
    // the JS spec cache so the next pack open / force re-apply sends any
    // enabled Pack Planner force config after the fresh profile reset.
    try { lastPackForceSpecSent = null; } catch (_) {}
    let raw = '';
    try { raw = await tasProfileCall('stockfresh', '', '', ''); } catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
    const p = parseShopResult(raw);
    if (!p.ok) return { ok: false, msg: p.msg || raw || 'TAS_profile stockfresh failed (rebuild the SWF with the Max bonus preset support)' };
    try { window.__tasMaxBonusLastReset = { raw, fields: p.fields || {}, at: Date.now() }; } catch (_) {}
    try { customUnlockSettings = null; loadCustomUnlockSettings(); } catch (_) {}
    try { refreshScrollTableLocal(); renderScrollTable(); } catch (_) {}
    return { ok: true, fields: p.fields || {}, raw };
  }
  // Max bonus resets the profile fresh ONCE per loaded game/SWF session, not
  // on every planner START: many story runs share the same profile so bonus
  // shop upgrades/BP/unlocks carry across runs. Called from applyProfileSetup
  // (bridge connect), preset toggle-on, and auto-run before the first plan.
  async function ensureMaxBonusFreshProfileForLoad(opts) {
    if (!maxBonusPresetActive()) return { ok: true, skipped: true };
    if (maxBonusLoadFreshDone) return { ok: true, already: true };
    if (!hasBridge()) return { ok: false, msg: 'bridge not connected' };
    if (maxBonusLoadFreshPromise) { try { return await maxBonusLoadFreshPromise; } catch (_) { return { ok: false, msg: 'fresh profile reset failed' }; } }
    maxBonusLoadFreshPromise = (async () => {
      let r = null;
      // ExternalInterface callbacks can briefly return nothing during SWF
      // boot (bridge heartbeat seen just before callbacks are callable).
      // Retry a few times while connected so the one-time fresh-profile reset
      // - including the first-time purchase bonus / PaidShop tutorial gift
      // state - is never skipped by a fast-connect race.
      for (let attempt = 0; attempt < 12; attempt++) {
        r = await resetStockProfileForMaxBonus();
        if (r && r.ok) break;
        if (!hasBridge()) break;
        await new Promise(res => setTimeout(res, 120 + attempt * 80));
      }
      if (r && r.ok) {
        try { window.__tasMaxBonusLoadResetError = ''; } catch (_) {}
        maxBonusLoadFreshDone = true;
        // Fresh stock ProfileState has no TAS unlock keys; sync the read-only
        // unlock table from the live game and re-apply an enabled Pack
        // Planner force config (stockfresh cleared CardOdds' force config).
        try { await syncUnlockTableFromGame({ silent: true }); } catch (_) {}
        try {
          if (!packForceLoaded) loadPackForceState();
          if (packForceState && packForceState.enabled) await applyPackForceToSwf({ silent: true });
        } catch (_) {}
        try {
          window.__tasMaxBonusLoadReset = { at: Date.now(), already: false, fields: r.fields || {}, raw: r.raw || '' };
        } catch (_) {}
      }
      return r;
    })();
    try { return await maxBonusLoadFreshPromise; } catch (_) { return { ok: false, msg: 'fresh profile reset failed' }; } finally { maxBonusLoadFreshPromise = null; }
  }

  let profileSetupRetryTimer = 0;
  let profileSetupRetryLeft = 0;
  async function applyProfileSetup(setupOpts) {
    const silent = !!(setupOpts && setupOpts.silent);
    const skipScrollRefresh = !!(setupOpts && setupOpts.skipScrollRefresh);
    const skipPackForce = !!(setupOpts && setupOpts.skipPackForce);
    if (!hasBridge()) {
      if (!silent) setStatus('Profile setup failed: bridge not connected');
      return { ok: false, msg: 'Bridge not connected' };
    }
    if (maxBonusPresetActive()) {
      // Max bonus preset: never call TAS_setupProfile / TAS_profile applyall /
      // unlocks / bonusupgrades / overlevelset here. Reset the profile to a
      // fresh stock state ONCE per loaded game/SWF (only on the first
      // applyProfileSetup after load); later STARTs/runs keep progress.
      try {
        const freshLoad = await ensureMaxBonusFreshProfileForLoad();
        if (freshLoad && freshLoad.ok === false) {
          try { window.__tasMaxBonusLoadResetError = freshLoad.msg || 'fresh stock profile reset failed'; } catch (_) {}
        }
      } catch (_) {}
      if (shouldApplyFastSettings()) {
        swfFastReapplyRequested = true;
        if (!swfFastBridgeSeen) swfCmdQueue.push({ name: 'TAS_applyFastSettings', args: [] });
      }
      if (!skipScrollRefresh) { try { await refreshScrollTableFromSwf(true); } catch (_) {} }
      if (!skipPackForce) { try { if (typeof applyPackForceToSwf === 'function') await applyPackForceToSwf({ silent: true }); } catch (_) {} }
      try { if (typeof testDisableObstaclesWindEnabled === 'function' && testDisableObstaclesWindEnabled()) await applyTestDisableObstaclesWind({ silent: true }); } catch (_) {}
      try { if (typeof applyAutoDayStatesSetting === 'function') await applyAutoDayStatesSetting({ silent: true }); } catch (_) {}
      if (!silent) setStatus('Profile setup (Max bonus preset): fresh stock profile loaded once on game load (first-time purchase bonus/tutorial gift reset; progress persists across STARTs/runs); TAS unlock/lock and bonus-shop/over-level edits are disabled; Pack Planner card forcing uses stock-valid formations.');
      setTimeout(refreshBridgeState, 200);
      return { ok: true, preset: 'maxbonus', skippedTasProfileEdits: true };
    }
    if (!customUnlockSettings) loadCustomUnlockSettings();
    const opts = {
      unlockAllItems: !!$('unlockAllItems')?.checked,
      unlockAllUpgrades: !!$('unlockAllUpgrades')?.checked,
    };
    try { callBridge('TAS_setupProfile', opts); } catch (_) {}
    if (shouldApplyFastSettings()) {
      swfFastReapplyRequested = true;
      if (!swfFastBridgeSeen) swfCmdQueue.push({ name: 'TAS_applyFastSettings', args: [] });
    }
    const unlockable = unlockableCatalogItems();
    const ids = customUnlockedIds();
    const csv = (ids.length === unlockable.length && unlockable.length > 0) ? 'ALL' : ids.join(',');
    if (!overlevelSettings) loadOverlevelSettings();
    const ovEff = effectiveOverlevelLevels();
    const ovSpec = overlevelSpecString(ovEff);
    const bonusOff = bonusShopOffEnabled();
    let bonusOk = false;
    let bonusMsg = '';
    let bonusMode = bonusOff ? 'Off' : 'On';
    let unlockMsg = '';
    let unlockOk = false;
    const modeArg = bonusOff ? 'Off' : 'On';
    // One SWF round-trip for overlevelset + bonusupgrades + unlocks (the new
    // combined `applyall` action). Older SWFs answer unknown-action and fall
    // back to the original three sequential calls.
    let braw = '';
    let mraw = '';
    let uraw = '';
    let combinedProfile = false;
    let prepCombined = false;
    const prepSlot = (setupOpts && setupOpts.prepSlot) ? Math.max(1, Math.min(6, Number(setupOpts.prepSlot) || 1)) : 0;
    try {
      let cRaw = '';
      if (prepSlot && nativeMode) {
        // Combined mid-plan START preparation: empty target save slot in memory
        // + clear TAS_space + applyall profile settings in one SWF callback.
        cRaw = await nativeCall('TAS_plannerPrepStart', String(prepSlot), ovSpec, modeArg, csv);
      } else {
        cRaw = await tasProfileCall('applyall', ovSpec, modeArg, csv);
      }
      const cpc = parseShopResult(cRaw);
      if (cpc.ok && cpc.fields && cpc.fields.action === 'applyall' && cpc.fields.ov !== undefined) {
        const dec = (v) => { try { return decodeURIComponent(String(v == null ? '' : v)); } catch (_) { return String(v == null ? '' : v); } };
        braw = dec(cpc.fields.ov);
        mraw = dec(cpc.fields.bu);
        uraw = dec(cpc.fields.un);
        combinedProfile = true;
        if (prepSlot && String(cpc.fields.prep || '') === '1') prepCombined = true;
      }
    } catch (_) {}
    if (!combinedProfile) {
      try { braw = await tasProfileCall('overlevelset', ovSpec, '', ''); } catch (e) { braw = ''; }
      try { mraw = await tasProfileCall('bonusupgrades', modeArg, '', ''); } catch (e) { mraw = ''; }
      try { uraw = await tasProfileCall('unlocks', csv, '', ''); } catch (e) { uraw = ''; }
    }
    try {
      const bp = parseShopResult(braw);
      bonusOk = bp.ok;
      if (bp.ok) {
        const bf = bp.fields || {};
        bonusMsg = 'On (completed bonus shop; overBody=' + (bf.overBody !== undefined ? bf.overBody : ovEff.body) + ' overStage=' + (bf.overStage !== undefined ? bf.overStage : ovEff.stage) + ' overBoost=' + (bf.overBoost !== undefined ? bf.overBoost : ovEff.boost) + ' overBonus=' + (bf.overBonus !== undefined ? bf.overBonus : ovEff.bonus) + ' avail=' + (bf.overBodyAvail !== undefined ? bf.overBodyAvail : ovEff.body * 10) + '/' + (bf.overStageAvail !== undefined ? bf.overStageAvail : ovEff.stage * 10) + '/' + (bf.overBoostAvail !== undefined ? bf.overBoostAvail : ovEff.boost * 10) + '/' + (bf.overBonusAvail !== undefined ? bf.overBonusAvail : ovEff.bonus * 10) + ')';
        const mp = parseShopResult(mraw);
        if (mp.ok) {
          const mf = mp.fields || {};
          bonusMode = mf.bonusUpgrades || modeArg;
          if (bonusOff) bonusMsg = 'Off (stock Bonus shop upgrades Off; all bonus shop buffs and over-levels disabled)';
          bonusMsg += ' | bonusUpgrades=' + bonusMode + ' overLevels=' + (mf.overLevels !== undefined ? mf.overLevels : '?') + ' bonusBuffs=' + (mf.bonusBuffs !== undefined ? mf.bonusBuffs : '?');
        } else {
          bonusOk = false;
          bonusMsg = 'overlevelset ok; bonusupgrades ' + (mp.msg || mraw || 'bridge unavailable');
        }
      } else {
        bonusMsg = bp.msg || braw || 'overlevel bridge unavailable';
      }
    } catch (e) {
      bonusMsg = String((e && e.message) || e);
    }
    try {
      const p = parseShopResult(uraw);
      unlockOk = p.ok;
      unlockMsg = p.ok
        ? (p.fields.all === '1' ? 'all unlockable items' : (p.fields.count || String(ids.length)) + ' item(s)')
        : (p.msg || uraw || 'unlock bridge unavailable');
    } catch (e) {
      unlockMsg = String((e && e.message) || e);
    }
    if (unlockOk) {
      profileSetupRetryLeft = 0;
      if (profileSetupRetryTimer) { clearTimeout(profileSetupRetryTimer); profileSetupRetryTimer = 0; }
    } else if (!profileSetupRetryTimer) {
      if (profileSetupRetryLeft <= 0) profileSetupRetryLeft = 20;
      profileSetupRetryTimer = setTimeout(() => {
        profileSetupRetryTimer = 0;
        profileSetupRetryLeft = Math.max(0, profileSetupRetryLeft - 1);
        if (hasBridge() && profileSetupRetryLeft > 0) applyProfileSetup({ silent: true }).catch(() => {});
      }, 400);
    }
    if (!skipScrollRefresh) { try { await refreshScrollTableFromSwf(true); } catch (_) {} }
    if (!skipPackForce) { try { if (typeof applyPackForceToSwf === 'function') await applyPackForceToSwf({ silent: true }); } catch (_) {} }
    try { if (typeof testDisableObstaclesWindEnabled === 'function' && testDisableObstaclesWindEnabled()) await applyTestDisableObstaclesWind({ silent: true }); } catch (_) {}
    try { if (typeof applyAutoDayStatesSetting === 'function') await applyAutoDayStatesSetting({ silent: true }); } catch (_) {}
    if (!silent) {
      setStatus('Profile setup applied (tutorials/modes unlocked, low-lag settings). custom unlocks=' + ids.length + '/' + unlockable.length + (unlockOk ? ' (' + unlockMsg + ')' : ' [SWF: ' + unlockMsg + ']') + ' bonusShopUpgrades=' + (bonusOk ? bonusMsg : '[SWF: ' + bonusMsg + ']') + ' bonusShopOff=' + bonusOff + ' overlevelsOff=' + ovEff.off + ' overlevelLevels=' + ovEff.body + '/' + ovEff.stage + '/' + ovEff.boost + '/' + ovEff.bonus + ' upgrades=' + !!opts.unlockAllUpgrades + ' fastSettings=' + !!$('fastSettings')?.checked);
    }
    setTimeout(refreshBridgeState, 200);
    return { ok: true, unlocked: ids.length, unlockOk, unlockMsg, bonusOk, bonusMsg, bonusMode, bonusShopOff: bonusOff, overlevelsOff: ovEff.off, overlevelLevels: { body: ovEff.body, stage: ovEff.stage, boost: ovEff.boost, bonus: ovEff.bonus }, prepCombined };
  }

  function updatePlannerStatus(st) {
    const el = $('plannerStatus');
    if (!el) return;
    if (!st) { el.textContent = 'idle'; return; }
    const active = !!st.plannerActive;
    const idx = st.plannerIndex ?? 0;
    const count = st.plannerCount ?? 0;
    const err = st.plannerError || '';
    if (err) el.textContent = 'error ' + idx + '/' + count + ': ' + err;
    else if (active) el.textContent = 'running ' + idx + '/' + count;
    else if (count > 0) el.textContent = 'loaded ' + idx + '/' + count;
    else el.textContent = 'idle';
  }

  function updateAngleStatus(st) {
    const el = $('dayAngleStatus');
    if (!el) return;
    if (!st || st.launcherAngleActual === null || st.launcherAngleActual === undefined || !Number.isFinite(Number(st.launcherAngleActual))) {
      el.textContent = 'actual -';
      return;
    }
    const actual = Number(st.launcherAngleActual);
    const hasTarget = st.launcherAngleTarget !== null && st.launcherAngleTarget !== undefined && Number.isFinite(Number(st.launcherAngleTarget));
    const target = hasTarget ? Number(st.launcherAngleTarget) : NaN;
    const targetText = hasTarget ? target.toFixed(1) + 'Â°' : 'off';
    const hasErr = st.launcherAngleError !== null && st.launcherAngleError !== undefined && Number.isFinite(Number(st.launcherAngleError));
    const err = hasErr ? Number(st.launcherAngleError) : NaN;
    const errText = hasErr ? ' Â· err ' + err.toFixed(1) + 'Â°' : '';
    const vel = Number(st.launcherAngleVel);
    const velText = Number.isFinite(vel) ? ' Â· v ' + vel.toFixed(2) : '';
    const fireIn = Number(st.launcherAngleFireIn);
    const fireText = Number.isFinite(fireIn) && fireIn >= 0 ? ' Â· fire in ' + fireIn : '';
    const settled = st.launcherAngleSettled ? ' Â· settled' : '';
    el.textContent = (st.launcherAngleActive ? 'live ' : '') + 'actual ' + actual.toFixed(1) + 'Â° Â· target ' + targetText + errText + velText + fireText + settled;
  }

  function updateAbortStatus(st) {
    const el = $('dayAbortStatus');
    if (!el) return;
    if (!st) { el.textContent = 'Frames after takeoff from the launcher. If too early, retries every frame until abort registers.'; return; }
    const enabled = !!st.abortEnabled;
    const after = Number(st.abortAfter);
    const phase = st.abortPhase || '';
    const reg = st.abortRegistered ? ' Â· registered' : '';
    const trig = st.abortTriggered ? ' Â· triggered' : '';
    const res = st.resultSeen ? (' Â· result@' + st.resultSeenFrame) : '';
    const stats = st.dayStats && st.dayStats.framesFromReady >= 0 ? (' Â· readyâ†’result ' + st.dayStats.framesFromReady + 'f') : '';
    if (!enabled && !phase) { el.textContent = 'Frames after takeoff from the launcher. If too early, retries every frame until abort registers.'; return; }
    el.textContent = (enabled ? 'armed after ' + (Number.isFinite(after) ? after : '?') : 'off') + (phase ? ' Â· ' + phase : '') + trig + reg + res + stats;
  }

  async function applyLauncherAngle() {
    if (!hasBridge()) { setStatus('Bridge not connected'); return; }
    const enabled = !!$('dayAngleEnabled')?.checked;
    const angle = Number($('dayAngle')?.value);
    if (enabled && !Number.isFinite(angle)) { setStatus('Enter a valid launch angle'); return; }
    await callBridge('TAS_setLauncherAngle', enabled ? angle : 'off');
    setStatus(enabled ? 'Auto-aim steering to ' + angle + 'Â° with real tilt inputs' : 'Launcher angle control disabled');
    setTimeout(refreshBridgeState, 100);
  }

  async function captureAimInputs() {
    if (!hasBridge()) { setStatus('Bridge not connected'); return; }
    const st = await callBridgeAsync('TAS_getState');
    const raw = Array.isArray(st && st.launcherAngleInputs) ? st.launcherAngleInputs : [];
    const events = raw
      .filter((e) => e && Number.isFinite(Number(e.rel)) && Number(e.rel) >= 0)
      .map((e) => ({ frame: Number(e.rel) | 0, type: e.down ? 'down' : 'up', key: Number(e.code) | 0 }))
      .sort((a, b) => a.frame - b.frame || (a.type === 'up' ? 1 : -1));
    if (!events.length) { setStatus('No auto-aim inputs captured yet'); return; }
    const el = $('dayEvents');
    if (el) el.value = JSON.stringify(events, null, 2);
    const enabledEl = $('dayAngleEnabled');
    if (enabledEl) enabledEl.checked = false;
    updateDayUi();
    setStatus('Captured ' + events.length + ' aim inputs; auto-aim is off for this DAY line');
  }

   // Boost selection: multi-checkboxes when present, otherwise the legacy
   // single select. Returns "all" or a digit string such as "13".
   function getPilotBoostValue() {
     const ids = ['dayPilotBoost1','dayPilotBoost2','dayPilotBoost3','dayPilotBoost4'];
     const els = ids.map((id) => $(id));
     if (els.some((el) => el)) {
       let out = '';
       els.forEach((el, i) => { if (el && el.checked) out += String(i + 1); });
       return out === '' ? 'all' : out;
     }
     return $('dayPilotBoostMask')?.value || 'all';
   }

   async function applyPilot() {
     if (!hasBridge()) { setStatus('Bridge not connected'); return; }
     const enabled = !!$('dayPilotEnabled')?.checked;
     if (!enabled) { await callBridge('TAS_clearPilot'); setStatus('Piloting disabled'); setTimeout(refreshBridgeState, 100); return; }
     const tiltRaw = $('dayPilotTilt')?.value;
     const tilt = tiltRaw === '' ? 0 : Number(tiltRaw);
     const boostStart = !!$('dayPilotBoostStart')?.checked;
     const maskSel = getPilotBoostValue();
     const mode = $('dayPilotBoostMode')?.value || 'tap';
     const dur = Number($('dayPilotBoostDur')?.value) || 20;
     const heightKRaw = $('dayPilotHeightK')?.value;
     const heightK = heightKRaw === '' ? NaN : Number(heightKRaw);
     const timeRaw = $('dayPilotTime')?.value;
     const time = timeRaw === '' ? -1 : Number(timeRaw);
     const fuel = !!$('dayPilotFuel')?.checked;
     const speedRaw = $('dayPilotSpeed')?.value;
     const speed = speedRaw === '' ? NaN : Number(speedRaw);
     const cfg = { enabled: true, tilt: Number.isFinite(tilt) ? tilt : 0, boostOnStart: boostStart, boosts: maskSel, boostMode: mode, boostDuration: dur };
     if (Number.isFinite(heightK)) cfg.heightK = heightK;
     if (Number.isFinite(time) && time >= 0) cfg.time = time;
     if (fuel) cfg.fuel = true;
     if (Number.isFinite(speed)) cfg.speed = speed;
     await callBridge('TAS_pilot', cfg);
     setStatus('Piloting applied');
     setTimeout(refreshBridgeState, 100);
   }
   async function clearPilot() {
     if (!hasBridge()) return;
     await callBridge('TAS_clearPilot');
     const el = $('dayPilotEnabled'); if (el) el.checked = false;
     setStatus('Piloting cleared');
     setTimeout(refreshBridgeState, 100);
   }

   async function applyAbort() {
     if (!hasBridge()) { return; }
     const enabled = !!$('dayAbortEnabled')?.checked;
     if (!enabled) { await callBridge('TAS_clearAbort'); setTimeout(refreshBridgeState, 100); return; }
     const after = Number($('dayAbortAfter')?.value);
     await callBridge('TAS_abort', { enabled: true, after: Number.isFinite(after) ? (after | 0) : 50 });
     setTimeout(refreshBridgeState, 100);
   }
  async function plannerLoadToBridge() {
    if (!hasBridge()) { setStatus('Bridge not connected'); return; }
    const text = $('plannerText')?.value || '';
    let payload = text;
    try {
      const t = text.trim();
      if (t.startsWith('{') || t.startsWith('[')) payload = JSON.parse(t);
    } catch (_) { payload = text; }
    await callBridge('TAS_loadDayPlanner', payload);
    setStatus('Day planner loaded');
    setTimeout(refreshBridgeState, 100);
  }

  // Planner speed control now uses the game's own stock speed keys instead of
  // writing Main._deltaTurboMult: F (keyCode 70) -> Input.fastForward ->
  // Main.toggleTurbo() = x1.45; G (keyCode 71) -> Input.slowMotion ->
  // Main.toggleSloMo() = x0.33; normal toggles off whichever is active.
  // Keys are delivered as synthetic DOM KeyboardEvents through the same
  // Ruffle input path as any other planner key.
  async function tapGameSpeedKey(letter) {
    const isSlow = String(letter).toLowerCase() === 'g';
    const code = isSlow ? 'KeyG' : 'KeyF';
    const key = isSlow ? 'g' : 'f';
    const keyCode = isSlow ? 71 : 70;
    try { if (player && player.focus) player.focus(); } catch (_) {}
    if (nativeMode) { await nativeTapKey(code, key, keyCode); return; }
    dispatchSynthetic({ type: 'down', code, key, keyCode, which: keyCode });
    dispatchSynthetic({ type: 'up', code, key, keyCode, which: keyCode });
  }

  async function applyStartSpeed(rs) {
    const s = String(rs || 'norm').toLowerCase();
    const mode = (s === 'fast' || s === 'ff') ? 'fast' : ((s === 'slow' || s === 'slowmo') ? 'slow' : 'norm');
    const target = mode === 'fast' ? 1.45 : (mode === 'slow' ? 0.33 : 1);
    if ($('speedSelect')) $('speedSelect').value = '1';
    try { if (player) player.playbackRate = 1; } catch (_) {}
    if (!hasBridge()) return false;
    const t0 = Date.now();
    for (let i = 0; i < 12; i++) {
      const cur = Number(swfState.speedMultiplier || 1);
      if (Math.abs(cur - target) < 0.01) {
        setStatus('START speed applied via game key: ' + mode + ' (live x' + cur + ')');
        return true;
      }
      let key = null;
      if (mode === 'fast') {
        if (cur <= 1.001) key = 'f'; else break;
      } else if (mode === 'slow') {
        if (cur >= 0.999) key = 'g'; else break;
      } else {
        if (cur > 1.009) key = 'f';
        else if (cur < 0.991) key = 'g';
        else return true;
      }
      if (key) await tapGameSpeedKey(key);
      if (csStats.perFrameActive) await waitSwfFrames(2, 1000);
      else await new Promise(r => setTimeout(r, 100));
      if (Date.now() - t0 > 3000) break;
    }
    const cur = Number(swfState.speedMultiplier || 1);
    const ok = Math.abs(cur - target) < 0.01;
    setStatus('START speed ' + mode + (ok ? ' applied via game key (live x' + cur + ')' : ' request incomplete (live x' + cur + ', target x' + target + ')'));
    return ok;
  }

  // Per-START RNG options: the planner START line can carry the same opt-ins
  // as the Day Planner RNG checkboxes, so a copied plan is self-contained:
  //   START 200k 1 fast forceRng cleanPath=all
  //   START 200k 1 fast cleanPath=1-10
  //   START 200k 1 fast obstacleRng=all diyFullPower=all
  //   START 200k 1 fast forceRng=off cleanPath=off
  // Values (default = on / all days when omitted): on/off/true/false/yes/no/1/0
  // for toggles; for cleanPath/diyFullPower a day spec (all, *, every, any, 1,
  // 1-5, 1,2,5, 1-3,5,7-9) or off. A day spec may follow with = (preferred),
  // :, or as the next token. Enabling obstacle/DIY RNG automatically enables
  // Force RNG for that START when forceRng was not explicitly given; an
  // explicit forceRng=off with obstacle/DIY on is a parse error.
  function startRngOptionsSummary(cfg) {
    if (!cfg) return '';
    const parts = [];
    const cleanOn = !!(cfg.cleanPath && cfg.cleanPath.enabled);
    const diyOn = !!(cfg.diyFullPower && cfg.diyFullPower.enabled);
    if (cfg.forceRng !== undefined) parts.push('forceRng=' + (cfg.forceRng ? 'on' : 'off'));
    else if (cleanOn || diyOn) parts.push('forceRng=on (auto)');
    if (cfg.cleanPath !== undefined) {
      parts.push('cleanPath=' + (cleanOn ? (cfg.cleanPath.label || cfg.cleanPath.raw || 'all') : 'off'));
    }
    if (cfg.diyFullPower !== undefined) {
      parts.push('diyFullPower=' + (diyOn ? (cfg.diyFullPower.label || cfg.diyFullPower.raw || 'all') : 'off'));
    }
    return parts.join(', ');
  }
  function normStartRngWord(s) {
    return String(s || '').toLowerCase().replace(/[-_]/g, '');
  }
  function parseStartRngBoolValue(v) {
    const s = String(v == null ? '' : v).trim().toLowerCase();
    if (s === '' || /^(on|true|1|yes|enable|enabled|force|forcerng)$/.test(s)) return true;
    if (/^(off|false|0|no|disable|disabled|none|clear)$/.test(s)) return false;
    return null;
  }
  function parseStartRngDayOption(val) {
    const s = String(val == null ? '' : val).trim().toLowerCase();
    if (s === '' || /^(on|true|1|yes|enable|enabled)$/.test(s)) {
      const spec = parseCleanDaySpec('all');
      return { enabled: true, raw: 'all', spec, label: spec.label };
    }
    if (/^(off|false|0|no|disable|disabled|none|clear)$/.test(s)) {
      return { enabled: false, raw: '', spec: null, label: 'off' };
    }
    let specRaw = s;
    const m = specRaw.match(/^(?:days|day|for)\s*=?\s*(.+)$/);
    if (m) specRaw = m[1].trim();
    const spec = parseCleanDaySpec(specRaw);
    if (!spec.ok) {
      return { error: 'invalid day list "' + String(val) + '": ' + spec.error + ' (or use off)' };
    }
    return { enabled: true, raw: spec.text, spec, label: spec.label };
  }
  function startRngSplitTok(tok) {
    const raw = String(tok || '');
    const m = raw.match(/^([^=:]+)[=:](.*)$/);
    if (!m) return { key: normStartRngWord(raw), hasVal: false, val: '' };
    return { key: normStartRngWord(m[1]), hasVal: true, val: m[2].trim().toLowerCase() };
  }
  function startRngKeyIsForce(k) { return k === 'forcerng' || k === 'rngforce'; }
  function startRngKeyIsClean(k) {
    return k === 'cleanpath' || k === 'rngclean' || k === 'obstaclerng' || k === 'rngobstacle' ||
      k === 'obstaclesrng' || k === 'rngobstacles' || k === 'obstacleclean' || k === 'cleanobstacles' || k === 'clean';
  }
  function startRngKeyIsDiy(k) {
    return k === 'diyfullpower' || k === 'diyfull' || k === 'diypower' || k === 'rngdiy' || k === 'diy';
  }
  function startRngSpecLooksLikeValue(tok) {
    const s = String(tok || '').trim().toLowerCase();
    if (!s) return false;
    if (/^(all|\*|every|any|on|off|true|false|yes|no|enable|enabled|disable|disabled|none|clear)$/.test(s)) return true;
    if (/^(days?|for)=/.test(s)) return true;
    return /^\d+(?:[-,]\d+)*$/.test(s);
  }
  // Identify a per-START RNG option clause starting at toks[i] (lowercase token
  // array). Returns {subject:'force'|'clean'|'diy', val, consumed} or null.
  // Shared by parseStartLine() and the planner START-line checkbox sync so both
  // agree on aliases and optional value words.
  function matchStartRngOptionToken(toks, i) {
    const cur = startRngSplitTok(toks[i]);
    const nxt = (i + 1 < toks.length) ? startRngSplitTok(toks[i + 1]) : null;
    let subject = '';
    let val;
    let consumed = 0;
    if (cur.key === 'force' && nxt && nxt.key === 'rng') {
      subject = 'force'; val = nxt.hasVal ? nxt.val : (cur.hasVal ? cur.val : undefined); consumed = 2;
    } else if (cur.key === 'rng' && nxt && nxt.key === 'force') {
      subject = 'force'; val = nxt.hasVal ? nxt.val : (cur.hasVal ? cur.val : undefined); consumed = 2;
    } else if (cur.key === 'clean' && nxt && nxt.key === 'path') {
      subject = 'clean'; val = nxt.hasVal ? nxt.val : (cur.hasVal ? cur.val : undefined); consumed = 2;
    } else if ((cur.key === 'obstacle' || cur.key === 'obstacles') && nxt && nxt.key === 'rng') {
      subject = 'clean'; val = nxt.hasVal ? nxt.val : (cur.hasVal ? cur.val : undefined); consumed = 2;
    } else if (cur.key === 'rng' && nxt && nxt.key === 'clean') {
      subject = 'clean'; val = nxt.hasVal ? nxt.val : (cur.hasVal ? cur.val : undefined); consumed = 2;
    } else if (cur.key === 'obstacle' && nxt && nxt.key === 'clean') {
      subject = 'clean'; val = nxt.hasVal ? nxt.val : (cur.hasVal ? cur.val : undefined); consumed = 2;
    } else if (cur.key === 'diy' && nxt && nxt.key === 'full' && i + 2 < toks.length && startRngSplitTok(toks[i + 2]).key === 'power') {
      const p3 = startRngSplitTok(toks[i + 2]);
      subject = 'diy'; val = p3.hasVal ? p3.val : (nxt.hasVal ? nxt.val : (cur.hasVal ? cur.val : undefined)); consumed = 3;
    } else if (cur.key === 'diy' && nxt && (nxt.key === 'full' || nxt.key === 'power')) {
      subject = 'diy'; val = nxt.hasVal ? nxt.val : (cur.hasVal ? cur.val : undefined); consumed = 2;
    } else if (cur.key === 'rng' && nxt && nxt.key === 'diy') {
      subject = 'diy'; val = nxt.hasVal ? nxt.val : (cur.hasVal ? cur.val : undefined); consumed = 2;
    } else if (cur.key === 'rng' && cur.hasVal && /^(force|forcerng|on|true|1|yes)$/.test(cur.val)) {
      subject = 'force'; val = 'on'; consumed = 1;
    } else if (cur.key === 'rng' && cur.hasVal && /^(clean|cleanpath|obstacle|obstacles|obstaclerng)$/.test(cur.val)) {
      subject = 'clean'; val = ''; consumed = 1;
    } else if ((cur.key === 'obstacle' || cur.key === 'obstacles') && cur.hasVal && /^(clean|cleanpath|rng|on|true|1|yes)$/.test(cur.val)) {
      subject = 'clean'; val = ''; consumed = 1;
    } else if (startRngKeyIsForce(cur.key)) {
      subject = 'force'; val = cur.hasVal ? cur.val : undefined; consumed = 1;
    } else if (startRngKeyIsClean(cur.key)) {
      subject = 'clean'; val = cur.hasVal ? cur.val : undefined; consumed = 1;
    } else if (startRngKeyIsDiy(cur.key)) {
      subject = 'diy'; val = cur.hasVal ? cur.val : undefined; consumed = 1;
    }
    if (!subject) return null;
    if (val === undefined && i + consumed < toks.length) {
      if (subject === 'force') {
        // Only consume an explicit boolean word for forceRng; leave bare
        // slot digits (1-6) and day-spec tokens for their own parsers so
        // START token order stays free (`START 200k forceRng 2 fast`).
        if (/^(on|off|true|false|yes|no|enable|enabled|disable|disabled|force)$/.test(toks[i + consumed])) {
          val = toks[i + consumed]; consumed++;
        }
      } else if (startRngSpecLooksLikeValue(toks[i + consumed])) {
        val = toks[i + consumed]; consumed++;
      }
    }
    return { subject, val, consumed };
  }
  function parseStartLine(line) {
    const toks = String(line || '').trim().split(/\s+/).slice(1).map(s => s.toLowerCase());
    const out = { slot: 1, modeKey: 'story', goalIdx: 1, speed: 'norm', rawLine: String(line || '').trim() };
    out.forceRng = undefined;
    out.cleanPath = undefined;
    out.diyFullPower = undefined;
    out.rngOptionTokens = [];
    const goals = { '200k': 1, '200000': 1, '500k': 2, '500000': 2, '1m': 3, '1000000': 3, '4m': 4, '4000000': 4 };
    let startModeGiven = false;
    for (let i = 0; i < toks.length; i++) {
      const t = toks[i];
      // Optional per-START RNG option tokens (parsed before the stock tokens).
      const rng = matchStartRngOptionToken(toks, i);
      if (rng) {
        i += rng.consumed - 1;
        if (rng.subject === 'force') {
          const b = parseStartRngBoolValue(rng.val);
          if (b === null) { out.error = 'forceRng expects on/off (got "' + rng.val + '")'; break; }
          out.forceRng = b;
          out.rngOptionTokens.push('forceRng=' + (b ? 'on' : 'off'));
        } else {
          const opt = parseStartRngDayOption(rng.val === undefined ? '' : rng.val);
          if (opt.error) { out.error = (rng.subject === 'clean' ? 'cleanPath ' : 'diyFullPower ') + opt.error; break; }
          if (rng.subject === 'clean') out.cleanPath = opt; else out.diyFullPower = opt;
          out.rngOptionTokens.push((rng.subject === 'clean' ? 'cleanPath=' : 'diyFullPower=') + (opt.enabled ? opt.label : 'off'));
        }
        continue;
      }
      if (t === 'fast' || t === 'ff' || t === 'fastforward' || t === 'turbo') out.speed = 'fast';
      else if (t === 'slow' || t === 'slowmo' || t === 'slomo') out.speed = 'slow';
      else if (t === 'norm' || t === 'normal') out.speed = 'norm';
      else if (/^slot[1-6]$/.test(t)) out.slot = Number(t.slice(4));
      else if (t === 'slot' && /^[1-6]$/.test(toks[i + 1] || '')) { out.slot = Number(toks[++i]); }
      else if (goals[t] !== undefined) { if (!startModeGiven) out.modeKey = 'story'; out.goalIdx = goals[t]; }
      else if (t === 'story') { out.modeKey = 'story'; startModeGiven = true; }
      else if (t === 'classic' || t === 'classicmode') { out.modeKey = 'classic'; startModeGiven = true; }
      else if (t === 'payload' || t === 'payloadmode') { out.modeKey = 'payload'; startModeGiven = true; }
      else if (t === 'sandbox') { out.modeKey = 'sandbox'; startModeGiven = true; }
      else if (/^[1-6]$/.test(t) && out.slot === 1 && toks.length > 1) out.slot = Number(t); // bare slot digit (3.4 style)
    }
    if (!out.error && out.forceRng === false) {
      const cleanOn = !!(out.cleanPath && out.cleanPath.enabled);
      const diyOn = !!(out.diyFullPower && out.diyFullPower.enabled);
      if (cleanOn || diyOn) out.error = 'forceRng=off conflicts with obstacle/DIY RNG manipulation (it requires Force RNG on)';
    }
    out.display = (out.modeKey === 'story' ? ['200k', '500k', '1M', '4M'][out.goalIdx - 1] : out.modeKey) + ' slot' + out.slot + ' ' + out.speed;
    out.rngSummary = startRngOptionsSummary(out);
    out.rngStatus = out.rngSummary ? (' | RNG options: ' + out.rngSummary) : '';
    return out;
  }

  // Auto-sync the Force RNG / Realistic obstacle RNG checkboxes into the first
  // planner START line so the START line records those opt-ins as tokens
  // (`forceRng`, `cleanPath=<valid day spec>`) as soon as the checkbox is
  // checked. Only the toggled option's clauses are rewritten; other START
  // tokens (including diyFullPower or aliases for the other option) are kept.
  // Unchecking removes the matching tokens again.
  function rewriteStartLineRngOption(line, subject, token) {
    const parts = String(line || '').trim().split(/\s+/).filter(Boolean);
    if (!parts.length) return String(line || '').trim();
    const head = parts[0];
    const rest = parts.slice(1);
    const low = rest.map(s => s.toLowerCase());
    const kept = [];
    for (let i = 0; i < rest.length;) {
      const m = matchStartRngOptionToken(low, i);
      if (m) {
        if (m.subject === subject) { i += m.consumed; continue; }
        for (let k = 0; k < m.consumed; k++) kept.push(rest[i + k]);
        i += m.consumed;
        continue;
      }
      kept.push(rest[i]);
      i++;
    }
    if (token) kept.push(String(token));
    return (head + (kept.length ? ' ' + kept.join(' ') : '')).trim();
  }
  function syncPlannerStartRngFromUi(which) {
    const ta = $('plannerText');
    if (!ta) return { ok: false, changed: false, reason: 'no planner text box' };
    let subject = '';
    let token = '';
    if (which === 'forceRng') {
      subject = 'force';
      token = !!$('forceRng')?.checked ? 'forceRng' : '';
    } else if (which === 'cleanPath') {
      subject = 'clean';
      const cfg = cleanPathUiConfig();
      if (cfg.enabled && cfg.valid) token = 'cleanPath=' + cfg.spec.text;
    } else {
      return { ok: false, changed: false, reason: 'unknown START RNG option' };
    }
    const raw = String(ta.value || '');
    const eol = raw.includes('\r\n') ? '\r\n' : '\n';
    const lines = raw.split(/\r?\n/);
    let idx = -1;
    for (let i = 0; i < lines.length; i++) {
      const t = String(lines[i] || '').trim();
      if (!t || t.startsWith('#') || t.startsWith('//')) continue;
      if (/^(?:START\s+FROM\s+HERE|START\s+HERE|FROM\s+HERE|RESUME\s+HERE)\s*(?:#.*|\/\/.*)?$/i.test(t)) continue;
      if (/^start(\s|$)/i.test(t)) { idx = i; break; }
    }
    if (idx < 0) {
      const res = { ok: false, changed: false, subject, token, reason: 'no START line in planner' };
      try { window.__tasPlannerStartRngSync = Object.assign({ at: Date.now() }, res); } catch (_) {}
      return res;
    }
    const oldLine = lines[idx];
    const newLine = rewriteStartLineRngOption(oldLine, subject, token);
    const changed = newLine !== oldLine;
    if (changed) {
      lines[idx] = newLine;
      ta.value = lines.join(eol);
      try { refreshPlannerRecommendations(); } catch (_) {}
    }
    const res = { ok: true, changed, subject, token, lineIndex: idx, line: newLine, reason: '' };
    try { window.__tasPlannerStartRngSync = Object.assign({ at: Date.now() }, res); } catch (_) {}
    return res;
  }

  // Realistic menu input: mouse click at a stage coordinate (SWF stage is 960x540).
  // Coordinates derived from beta5.6 FLA placements (button centers).
  const START_STAGE = { w: 960, h: 540 };
  const START_CLICK = {
    // Verified in headless Edge e2e (2026-12-14): PLAY text visual centre is stage ~(411,273);
    // the old FLA registration point (191.9,273.2) is left of the text and misses in practice.
    play: { x: 411, y: 273 },
    slotX: [72.35, 188.45, 304.55, 420.65, 536.75, 652.85], slotY: 272.4,
    // Mode buttons: visual centres measured from the mode-select screenshot
    // (stage coords via the letterbox mapping). The old FLA registration
    // points (256/453) are inconsistent: payload (453,164) actually lands on
    // Story's right edge and sandbox (453,285) on Classic's - verified in the
    // 2026-12-14 matrix test (payload stuck on goal screen, sandbox ran classic).
    story: { x: 367, y: 144 }, payload: { x: 602, y: 144 },
    classic: { x: 367, y: 288 }, sandbox: { x: 602, y: 288 },
    goalX: 358.85, goalY: [136.9, 218.8, 300.8, 382.8],
  };
  // Screen sampling for click verification: draw the Ruffle canvas to a
  // small 2d canvas (preserveDrawingBuffer is forced on at the top of this
  // file) and compare pixel arrays. Menu screens here have animated clouds,
  // so a no-click baseline already drifts a few % of pixels; a real screen
  // change (title->slots->mode->goal->cutscene/shop) changes far more.
  function sampleScreen() {
    try {
      const p = document.querySelector('ruffle-player');
      const c = p && p.shadowRoot && p.shadowRoot.querySelector('canvas');
      if (!c) return null;
      const snap = document.createElement('canvas');
      snap.width = 64; snap.height = 36;
      const ctx = snap.getContext('2d', { alpha: false });
      ctx.drawImage(c, 0, 0, snap.width, snap.height);
      return ctx.getImageData(0, 0, snap.width, snap.height).data;
    } catch (_) { return null; }
  }
  function screenDiffRatio(a, b) {
    if (!a || !b || a.length !== b.length) return null;
    let changed = 0;
    const pixels = a.length / 4;
    for (let i = 0; i < a.length; i += 4) {
      if (Math.abs(a[i] - b[i]) > 12 || Math.abs(a[i + 1] - b[i + 1]) > 12 || Math.abs(a[i + 2] - b[i + 2]) > 12) changed++;
    }
    return changed / pixels;
  }
  async function clickStageRaw(px, py, targetKind, mapping) {
    if (!player) throw new Error('player not ready');
    try { if (player.focus) player.focus(); } catch (_) {}
    // Dismiss Ruffle's splash/play overlay if present (autoplay policies can
    // leave it up in a real browser even though headless starts immediately),
    // and make sure the player is actually playing.
    try {
      const pb = player.shadowRoot && player.shadowRoot.querySelector('#play-button');
      if (pb && pb.getBoundingClientRect().width > 0) pb.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, composed: true }));
    } catch (_) {}
    try { const api = player.ruffle ? player.ruffle() : player; if (api && typeof api.play === 'function') api.play(); } catch (_) {}
    const rect = player.getBoundingClientRect();
    let cw, ch, ox, oy;
    if (mapping === 'stretch') {
      // Stage stretched to fill the element (non-uniform scale, no centering).
      cw = rect.width; ch = rect.height; ox = rect.left; oy = rect.top;
    } else {
      // Letterbox: uniform scale, content centered (previous behaviour).
      const scale = Math.min(rect.width / START_STAGE.w, rect.height / START_STAGE.h);
      cw = START_STAGE.w * scale; ch = START_STAGE.h * scale;
      ox = rect.left + (rect.width - cw) / 2; oy = rect.top + (rect.height - ch) / 2;
    }
    const cx = Math.round(ox + (px / START_STAGE.w) * cw);
    const cy = Math.round(oy + (py / START_STAGE.h) * ch);
    let target = player;
    let targetDesc = 'player';
    try {
      if (targetKind === 'canvas') {
        const canvas = player.shadowRoot && player.shadowRoot.querySelector('canvas');
        if (canvas) { target = canvas; targetDesc = 'canvas'; }
      } else if (targetKind === 'container') {
        const cont = player.shadowRoot && player.shadowRoot.querySelector('#container');
        if (cont) { target = cont; targetDesc = 'container'; }
      }
    } catch (_) {}
    const fire = (type, Ctor) => {
      try {
        target.dispatchEvent(new Ctor(type, { bubbles: true, cancelable: true, composed: true, clientX: cx, clientY: cy, button: 0, buttons: type.includes('down') ? 1 : 0, pointerId: 1, pointerType: 'mouse', isPrimary: true }));
      } catch (_) {}
    };
    fire('pointermove', PointerEvent); fire('mousemove', MouseEvent);
    await new Promise(r => setTimeout(r, 80));
    fire('pointerdown', PointerEvent); fire('mousedown', MouseEvent);
    await new Promise(r => setTimeout(r, 130));
    fire('pointerup', PointerEvent); fire('mouseup', MouseEvent); fire('click', MouseEvent);
    return { cx, cy, targetDesc, rect: { left: Math.round(rect.left), top: Math.round(rect.top), w: Math.round(rect.width), h: Math.round(rect.height) } };
  }
  // Verified click: dispatch, then confirm the screen actually changed.
  // The old blind version logged "clicked" unconditionally, which hid real
  // failures (hidden tab pausing rAF/Ruffle, play overlay, mapping mismatch
  // in a GPU window). Retries use alternate target/mapping; thresholds are
  // conservative (retry only on near-identical frames) so a click that
  // worked is never blindly repeated onto the next screen.
  async function clickStage(px, py, label, afterClick) {
    const wait = (ms) => new Promise(r => setTimeout(r, ms));
    // A hidden tab pauses rAF (and with it Ruffle's frame loop): clicks
    // dispatched then go nowhere. Wait for visibility (bounded).
    if (document.hidden) {
      setStatus('START input: tab is hidden - bring the TAS tab to front (Ruffle pauses while hidden)...');
      const t0 = Date.now();
      while (document.hidden && Date.now() - t0 < 60000) await wait(500);
    }
    const attempts = [
      { name: 'canvas+letterbox', targetKind: 'canvas', mapping: 'letterbox' },
      { name: 'canvas+stretch', targetKind: 'canvas', mapping: 'stretch' },
      { name: 'player+letterbox', targetKind: 'player', mapping: 'letterbox' },
      { name: 'container+letterbox', targetKind: 'container', mapping: 'letterbox' },
    ];
    const before = sampleScreen();
    let lastInfo = null;
    for (let ai = 0; ai < attempts.length; ai++) {
      const at = attempts[ai];
      lastInfo = await clickStageRaw(px, py, at.targetKind, at.mapping);
      // Synchronous post-click hook (same JS task as the mouse up/click).
      if (afterClick && ai === 0) { try { afterClick(); } catch (_) {} }
      await wait(1500);
      let after = sampleScreen();
      let ratio = screenDiffRatio(before, after);
      if (ratio !== null && ratio < 0.18) {
        // Maybe a slow transition: give it one more interval before retrying
        // (a retry click on the *next* screen could hit the wrong button).
        await wait(1500);
        after = sampleScreen();
        ratio = screenDiffRatio(before, after);
      }
      const pct = ratio === null ? '?' : Math.round(ratio * 100) + '%';
      try { console.log('[clickStage]', label, at.name, 'client', lastInfo.cx, lastInfo.cy, 'target', lastInfo.targetDesc, 'rect', JSON.stringify(lastInfo.rect), 'screenDiff', pct); } catch (_) {}
      if (ratio === null || ratio >= 0.02) {
        setStatus('START input: clicked ' + label + ' via ' + at.name + ' (stage ' + Math.round(px) + ',' + Math.round(py) + ', screenChange=' + pct + ')');
        return { verified: ratio !== null && ratio >= 0.18, ratio, attempt: at.name };
      }
      setStatus('START input: ' + label + ' click via ' + at.name + ' had no effect (screenChange=' + pct + ') - retrying differently...');
    }
    setStatus('START input: WARNING ' + label + ' click had no visible effect after all attempts (target ' + (lastInfo ? lastInfo.targetDesc : '?') + ' client ' + (lastInfo ? lastInfo.cx + ',' + lastInfo.cy : '?') + ' rect ' + (lastInfo ? JSON.stringify(lastInfo.rect) : '?') + '). Check: tab visible/focused? Manual mouse click on the game working?');
    return { verified: false, ratio: 0, attempt: 'none' };
  }

  // Fast settings are really in effect only when the JS wants them AND the
  // modded SWF has the per-frame addFast bridge (PatchFrameBridge v4).
  function swfFastActive() {
    return (nativeMode ? nativeConnected : swfFastBridgeSeen) && shouldApplyFastSettings();
  }

  // Wait n SWF frames using the per-frame frame counter (from addFrame).
  // Used instead of wall-clock sleeps after a menu key tap: with fast
  // settings (UI animations Off) TweenPos finishes every menu tween on the
  // next guiTick, so the next menu screen is live ~1-2 SWF frames later.
  async function waitSwfFrames(n, timeoutMs = 4000) {
    if (!csStats.perFrameActive) return false;
    const target = csStats.frame + Math.max(0, Math.floor(Number(n) || 0));
    if (csStats.frame >= target) return true;
    let timer = 0;
    const timeoutP = new Promise(resolve => {
      timer = setTimeout(() => resolve(false), Math.max(1, timeoutMs));
    });
    try {
      const ok = await Promise.race([
        waitSwfFrameAtLeast(target).then(() => true),
        timeoutP,
      ]);
      return !!ok && csStats.frame >= target;
    } finally {
      if (timer) { try { clearTimeout(timer); } catch (_) {} }
    }
  }

  // Minimum wait after a menu key tap before the next tap.
  //  - fast settings active: 2 SWF frames (~33 ms at 60 fps, the minimum).
  //    The key handler runs immediately (Ruffle processes DOM keyboard events
  //    synchronously), creating the close tween; the next SWF tick's guiTick
  //    finishes that tween at once (optionShopAnimation="Off") and creates the
  //    next menu + its key listener. csStats.frame advances at the START of a
  //    tick, so observing frame+2 means that tick (incl. guiTick) has completed.
  //  - fast settings off (both checkboxes off, or old SWF): the menu close
  //    tweens run their real durations (20-32 ticks) - wait ~48 frames.
  //  - no per-frame bridge at all (very old SWF): wall-clock fallback.
  async function waitMenuStep() {
    const fast = swfFastActive();
    if (csStats.perFrameActive) {
      await waitSwfFrames(fast ? 2 : 48, fast ? 4000 : 6000);
    } else {
      await new Promise(r => setTimeout(r, fast ? 300 : 1200));
    }
  }

  // Wait until the title screen is actually up: cutsceneActive (from the
  // per-frame splice, !Main.speedChangeAllowed) must be false and stable.
  // With fast settings (transitions + UI animations off) the title menu is
  // interactive on the frame the boot cutscene clears, so a short stability
  // window suffices (the old hardcoded 2 s pause is gone). Without fast
  // settings keep a 2 s window to ride out the Transition fade and menu
  // tweens. The boot logo cutscene is skipped with Escape while waiting
  // (paced; SWF-side predictive skip also fires when armed). If the browser
  // tab is hidden it waits and says so - Ruffle pauses in hidden tabs.
  async function waitForTitleReady(armed, timeoutMs = 90000) {
    const deadline = Date.now() + timeoutMs;
    let falseSince = 0;
    let falseFrame = -1;
    let lastEscape = 0;
    let hiddenStatusShown = false;
    // Event-driven: re-evaluated on SWF frame/cutscene/heartbeat/visibility
    // events instead of wall-clock polling. With fast settings + per-frame
    // tracking, 2 stable SWF frames replace the old 150 ms wall wait (which
    // paused ~8-10 frames between an open pack and the next START).
    const evaluate = () => {
      if (armed && window.__tasPlannerArmed && window.__tasPlannerArmed !== armed) throw new Error('START superseded');
      if (document.hidden && !nativeMode) {
        if (!hiddenStatusShown) {
          hiddenStatusShown = true;
          setStatus('START inputs: waiting for title screen... (tab hidden - bring the TAS tab to front; Ruffle pauses while hidden)');
        }
        return false;
      }
      hiddenStatusShown = false;
      const fast = swfFastActive();
      const cs = swfState.cutsceneActive;
      const fresh = (Date.now() - swfLastHeartbeat) < 3000;
      if (cs === false && fresh) {
        if (!falseSince) { falseSince = Date.now(); falseFrame = csStats.frame; }
        if (fast && csStats.perFrameActive) {
          if (falseFrame >= 0 && csStats.frame - falseFrame >= 1) return true;
        } else if (Date.now() - falseSince >= (fast ? 150 : 2000)) {
          return true;
        }
      } else if (cs === true) {
        falseSince = 0;
        falseFrame = -1;
        // Skip the boot logo cutscene sooner. When the SWF-side edge dispatch
        // is armed (auto-skip + predictive + per-frame bridge) it already
        // dispatches Input.esc exactly once per cutscene, so a JS Escape here
        // would be a redundant second Escape that can land after the cutscene
        // ended (e.g. on the title screen / shop -> options menu). Only fall
        // back to JS Escapes when the SWF splice isn't armed.
        const autoSkip = !!$('autoSkipCutscenes')?.checked;
        const swfHandlesSkip = !!(autoSkip && $('predictiveSkip')?.checked && csStats.perFrameActive);
        const alreadySkipped = !!(csStats.current && csStats.current.escapes > 0);
        if (autoSkip && !swfHandlesSkip && !alreadySkipped && Date.now() - lastEscape >= 80) {
          lastEscape = Date.now();
          try { sendEscapeTracked('title-wait'); } catch (_) {}
        }
      } else {
        falseSince = 0;
        falseFrame = -1;
      }
      return false;
    };
    while (Date.now() < deadline) {
      if (evaluate()) return true;
      const remain = Math.max(1, deadline - Date.now());
      const types = (document.hidden && !nativeMode) ? ['visibility', 'heartbeat', 'planner'] : ['frame', 'cutscene', 'heartbeat', 'visibility', 'planner'];
      const ev = await waitForTasEvent(types, null, remain);
      if (!ev.ok) break;
    }
    return false;
  }

  // Menu activation by keyboard (tools/keyboard-menus SWF patch): each menu
  // class registers a weak stage KEY_DOWN listener that calls the *same*
  // handler the mouse bounce signal calls, with the same button object -
  // identical activation path to a real click, delivered via the synthetic
  // keyboard path that demonstrably reaches the game (Escape skip). Synthetic
  // *mouse* events on the canvas worked in headless Edge but not in the
  // user's real browser (status logged clicks, game never responded), so the
  // macro no longer relies on mouse coordinates/targets at all.
  // Keys: Enter=Play, Digit1-6=slot, Q/W/A/S=Story/Payload/Classic/Sandbox,
  // Digit1-4=goal. Requires the keyboard-menus-patched modded SWF (default).
  async function nativeTapKey(code, key, keyCode) {
    // Native Steam Ruffle: wait for the SWF to acknowledge the tap so the next
    // menu step cannot outrun the native game's command delivery. The native
    // SWF handles TAS_keyTap as down+up in one command (same pumped batch as
    // the browser bridge's synchronous tap), so each key costs one HTTP
    // roundtrip instead of two.
    const kc = domCodeToKeyCode({ code, key, keyCode });
    if (!(kc > 0)) return false;
    try {
      await nativeCall('TAS_keyTap', String(kc));
      return true;
    } catch (_) { return false; }
  }
  async function tapKey(code, key, label) {
    try { if (player && player.focus) player.focus(); } catch (_) {}
    if (nativeMode) {
      await nativeTapKey(code, key, 0);
    } else {
      dispatchSynthetic({ type: 'down', code, key });
      dispatchSynthetic({ type: 'up', code, key });
    }
    setStatus('START input: key ' + label + ' (' + code + ')');
  }

  async function runStartMenuMacro(cfg, armed) {
    setStatus('START inputs: waiting for title screen...');
    await waitForTitleReady(armed);
    try {
      // Reset the planner timing cutscene anchor after the title is ready so
      // the boot logo cutscene is not mistaken for the run's first cutscene.
      plannerTiming.cutsceneBaselineIndex = csStats.totals.seen;
      plannerTiming.cutsceneAnchorWall = null;
      plannerTiming.cutsceneAnchorFrame = null;
      // A preserved multi-goal relay span keeps the first goal's overlay
      // anchor; a normal/leading START clears any boot-cutscene span anchor.
      if (!(armed && armed.preserveOverlaySpan)) {
        tasOverlaySpanAnchorFrame = null;
        tasOverlaySpanAnchorWall = null;
      }
      tasResetRunPhases(true);
    } catch (_) {}
    if (nativeMode) {
      // Native: one SWF-side frame-synced menu macro command (Play -> slot ->
      // mode -> [goal], spaced stepFrames SWF frames at the frame start, like
      // the browser waitMenuStep cadence) instead of four HTTP key round-trips
      // whose arrival jitter added frames to START.
      const nSlotKc = 48 + Math.max(1, Math.min(6, Number(cfg.slot) || 1));
      const nModeKeys = { story: ['KeyQ', 'q'], payload: ['KeyW', 'w'], classic: ['KeyA', 'a'], sandbox: ['KeyS', 's'] };
      const nMode = nModeKeys[cfg.modeKey] || nModeKeys.story;
      const nModeKc = domCodeToKeyCode({ code: nMode[0], key: nMode[1] });
      const nGoalKc = (cfg.modeKey === 'story') ? (48 + Math.max(1, Math.min(4, Number(cfg.goalIdx) || 1))) : 0;
      const nStepFrames = shouldApplyFastSettings() ? 1 : 48;
      setStatus('START inputs: Play -> slot ' + cfg.slot + ' -> ' + cfg.modeKey + (cfg.modeKey === 'story' ? (' -> goal ' + ['200k', '500k', '1M', '4M'][cfg.goalIdx - 1]) : '') + ' (native SWF menu macro)...');
      try {
        await nativeCall('TAS_nativeStartMenu', String(nSlotKc), String(nModeKc), String(nGoalKc), String(nStepFrames));
      } catch (_) {}
      setStatus('START inputs: menu sequence sent. Waiting for cutscene/game start...');
      if (armed) armed.macroDone = true;
      window.__tasStartMacroDone = true;
      try { tasEmitEvent('startMacro', { armed }); } catch (_) {}
      return;
    }
    // The old fixed 2000 ms sleeps between taps are gone: each key is followed
    // by waitMenuStep() which waits a few SWF frames (fast settings active:
    // UI tweens finish on the next guiTick, so the next menu is live within
    // 1-2 frames); 48 frames if fast settings are disabled.
    setStatus('START inputs: Play button...');
    await tapKey('Enter', 'Enter', 'Play');
    await waitMenuStep();
    setStatus('START inputs: save slot ' + cfg.slot + '...');
    await tapKey('Digit' + cfg.slot, String(cfg.slot), 'slot' + cfg.slot);
    await waitMenuStep();
    // Predictive cutscene skip is handled SWF-side (PatchFrameBridge v3):
    // the tick-start splice dispatches Input.esc.signalCommandDown itself
    // when JS's addFrame() return value arms it (autoSkip + predictiveSkip
    // checkboxes). JS-side predictive keydown after the launch click was
    // measured to make things Worse (8f): Ruffle dispatches DOM keyboard
    // events immediately, before the queued mouse click is pumped, so the
    // press fired before Cutscene.added() registered its esc listener and
    // the already-down guard then blocked the reactive retry. The SWF-side
    // dispatch runs after the click pump, inside the detection tick.
    const modeKeys = { story: ['KeyQ', 'q'], payload: ['KeyW', 'w'], classic: ['KeyA', 'a'], sandbox: ['KeyS', 's'] };
    const mk = modeKeys[cfg.modeKey] || modeKeys.story;
    setStatus('START inputs: mode ' + cfg.modeKey + '...');
    await tapKey(mk[0], mk[1], cfg.modeKey);
    await waitMenuStep();
    if (cfg.modeKey === 'story') {
      setStatus('START inputs: goal ' + ['200k', '500k', '1M', '4M'][cfg.goalIdx - 1] + '...');
      await tapKey('Digit' + cfg.goalIdx, String(cfg.goalIdx), 'goal' + cfg.goalIdx);
      // No wait after the launch tap: macroDone is set immediately and the
      // watcher latches the intro cutscene / totalGamesStarted change from
      // the frame-accurate records (baseline taken when START was armed).
    }
    setStatus('START inputs: menu sequence sent. Waiting for cutscene/game start...');
    if (armed) armed.macroDone = true;
    window.__tasStartMacroDone = true;
    try { tasEmitEvent('startMacro', { armed }); } catch (_) {}
  }

  async function skipCutsceneBurst() {
    // JS-side cutscene skip (works with Ruffle): send Escape a few times.
    try { if (player && player.focus) player.focus(); } catch (_) {}
    for (let i = 0; i < 8; i++) {
      sendEscapeTracked('manual-burst');
      await new Promise(r => setTimeout(r, 120));
    }
    // Also queue SWF-side stub command for future SWF handling.
    swfCmdQueue.push({ name: 'TAS_skipCutscene', args: [] });
  }

  // -------------------------------------------------------------------------
  // Shared shop item catalog, Custom Unlock Settings, editable Shop Scroll
  // Table, and realistic shop action timing helpers.
  // -------------------------------------------------------------------------
const SHOP_ITEM_CATALOG = [{"id":"emptyBody","name":"Empty","type":"body","cost":0,"unlockable":false,"maxLevel":0},{"id":"emptyLauncher","name":"Empty","type":"launcher","cost":0,"unlockable":false,"maxLevel":0},{"id":"emptyBoost","name":"Empty","type":"boost","cost":0,"unlockable":false,"maxLevel":0},{"id":"emptyStage","name":"Empty","type":"stage","cost":0,"unlockable":false,"maxLevel":0},{"id":"omegaPenguin","name":"Omega Penguin","type":"body","cost":20,"unlockable":true,"maxLevel":10},{"id":"crate","name":"Crate","type":"body","cost":20,"unlockable":false,"maxLevel":4},{"id":"trashCan","name":"Trash Can","type":"body","cost":12,"unlockable":false,"maxLevel":4},{"id":"glider","name":"Glider","type":"body","cost":35,"unlockable":true,"maxLevel":8},{"id":"jet","name":"Jet","type":"body","cost":750,"unlockable":false,"maxLevel":8},{"id":"inlineBody","name":"Pixels","type":"body","cost":500,"unlockable":false,"maxLevel":10},{"id":"thunderbird","name":"Thonderburd 1","type":"body","cost":1000,"unlockable":true,"maxLevel":8},{"id":"bullet","name":"The Bullet","type":"body","cost":1000,"unlockable":false,"maxLevel":4},{"id":"spearhead","name":"Spearhead","type":"body","cost":600,"unlockable":true,"maxLevel":4},{"id":"shuttle","name":"Space Shuttle","type":"body","cost":3500,"unlockable":false,"maxLevel":10},{"id":"omegaShuttle","name":"Omega Shuttle","type":"body","cost":50000,"unlockable":true,"maxLevel":10},{"id":"dodo","name":"Dodo","type":"body","cost":40,"unlockable":true,"maxLevel":10},{"id":"hedgehog","name":"Hedgehog Suit","type":"body","cost":100,"unlockable":true,"maxLevel":10},{"id":"rocketKit","name":"Rocket Kit","type":"body","cost":450,"unlockable":false,"maxLevel":8},{"id":"bigBird","name":"Big B.I.R.D.","type":"body","cost":5000,"unlockable":true,"maxLevel":10},{"id":"beerKeg","name":"Beer Keg","type":"body","cost":650,"unlockable":true,"maxLevel":8},{"id":"rocketeer","name":"Jetpack","type":"body","cost":1000,"unlockable":true,"maxLevel":10},{"id":"superman","name":"Hero Costume","type":"body","cost":4000,"unlockable":true,"maxLevel":10},{"id":"captainSupporter","name":"Capt. Supporter","type":"body","cost":3000,"unlockable":true,"maxLevel":10},{"id":"ejector","name":"Ejector Seat","type":"body","cost":160,"unlockable":false,"maxLevel":4},{"id":"escapePod","name":"Escape Pod","type":"body","cost":2000,"unlockable":false,"maxLevel":5},{"id":"elFuego","name":"El Fuego!","type":"body","cost":1000,"unlockable":true,"maxLevel":5},{"id":"volcano","name":"Volcano","type":"body","cost":1300,"unlockable":true,"maxLevel":10},{"id":"coil","name":"Coil","type":"launcher","cost":10,"unlockable":false,"maxLevel":6},{"id":"launchPad","name":"Launch Pad","type":"launcher","cost":2500,"unlockable":true,"maxLevel":8},{"id":"omegaCoil","name":"Omega Coil","type":"launcher","cost":50000,"unlockable":true,"maxLevel":10},{"id":"explosive","name":"Explosives","type":"launcher","cost":800,"unlockable":false,"maxLevel":8},{"id":"nuclearReactor","name":"Nuclear Reactor","type":"launcher","cost":5000,"unlockable":false,"maxLevel":10},{"id":"tiltCannon","name":"Tilt Cannon","type":"launcher","cost":80,"unlockable":false,"maxLevel":8},{"id":"bigBertha","name":"Big Bertha","type":"launcher","cost":5500,"unlockable":true,"maxLevel":10},{"id":"slingshot","name":"Slingshot","type":"launcher","cost":40,"unlockable":false,"maxLevel":6},{"id":"catapult","name":"Catapult","type":"launcher","cost":600,"unlockable":true,"maxLevel":8},{"id":"kickstarter","name":"\"Kick\" Starter","type":"launcher","cost":600,"unlockable":true,"maxLevel":8},{"id":"cannonPowder","name":"Powder Cannon","type":"launcher","cost":1000,"unlockable":false,"maxLevel":10},{"id":"steamLauncher","name":"Steamshot","type":"launcher","cost":1600,"unlockable":true,"maxLevel":10},{"id":"grenade","name":"Grenade","type":"launcher","cost":275,"unlockable":false,"maxLevel":8},{"id":"bazooka","name":"Bazooka","type":"launcher","cost":1900,"unlockable":true,"maxLevel":10},{"id":"russianRoulette","name":"Russian Roulette","type":"launcher","cost":350,"unlockable":false,"maxLevel":10},{"id":"ufo","name":"Alien Bait","type":"launcher","cost":4500,"unlockable":false,"maxLevel":10},{"id":"orbital","name":"Orbital Cannon","type":"launcher","cost":5000,"unlockable":true,"maxLevel":10},{"id":"auxiliaryRocket","name":"Auxiliary Rockets","type":"boost","cost":20,"unlockable":false,"maxLevel":4},{"id":"cashDrive","name":"Cash Drive","type":"boost","cost":25,"unlockable":true,"maxLevel":10},{"id":"gasCan","name":"Pressurized gas","type":"boost","cost":30,"unlockable":false,"maxLevel":6},{"id":"propellerBoost","name":"Propellers","type":"boost","cost":50,"unlockable":true,"maxLevel":4},{"id":"multiRocket","name":"Multi Rockets","type":"boost","cost":600,"unlockable":false,"maxLevel":10},{"id":"multiJump","name":"Multi Jumps","type":"boost","cost":1250,"unlockable":true,"maxLevel":10},{"id":"rocketBoost","name":"Rocket Boost","type":"boost","cost":2500,"unlockable":true,"maxLevel":10},{"id":"bellNozzle","name":"F1 Bell Nozzle","type":"boost","cost":4500,"unlockable":false,"maxLevel":10},{"id":"omegaBoosters","name":"Omega Boosters","type":"boost","cost":50000,"unlockable":true,"maxLevel":10},{"id":"miniHelpers","name":"Mini Helpers","type":"boost","cost":250,"unlockable":false,"maxLevel":10},{"id":"recurringBoost","name":"Bug-Drive","type":"boost","cost":900,"unlockable":true,"maxLevel":10},{"id":"steamBoost","name":"Steam Booster","type":"boost","cost":1250,"unlockable":true,"maxLevel":10},{"id":"fins","name":"Fins","type":"boost","cost":50,"unlockable":false,"maxLevel":10},{"id":"spinBooster","name":"Spin Booster","type":"boost","cost":50,"unlockable":false,"maxLevel":10},{"id":"dodgers","name":"Dodgers","type":"boost","cost":100,"unlockable":false,"maxLevel":10},{"id":"brickBoost","name":"The Brick","type":"boost","cost":10,"unlockable":true,"maxLevel":10},{"id":"omegaBrick","name":"The Omega Brick","type":"boost","cost":10000,"unlockable":true,"maxLevel":10},{"id":"balloonBoost","name":"Pingu Balloon","type":"boost","cost":5,"unlockable":true,"maxLevel":10},{"id":"extraFuel","name":"Fuel Canister","type":"boost","cost":150,"unlockable":true,"maxLevel":10},{"id":"fuelAdditive","name":"Fuel Additive","type":"boost","cost":150,"unlockable":true,"maxLevel":10},{"id":"slickSpray","name":"Slick Spray","type":"boost","cost":150,"unlockable":true,"maxLevel":10},{"id":"shield","name":"Repeller","type":"boost","cost":180,"unlockable":false,"maxLevel":10},{"id":"energyShield","name":"Shields","type":"boost","cost":350,"unlockable":true,"maxLevel":10},{"id":"moneyTurbine","name":"Money Turbine","type":"boost","cost":400,"unlockable":true,"maxLevel":10},{"id":"negativeMass","name":"Dark Matter","type":"boost","cost":800,"unlockable":true,"maxLevel":10},{"id":"balloon","name":"Balloon","type":"stage","cost":5,"unlockable":false,"maxLevel":4},{"id":"rodeo","name":"Rodeo","type":"stage","cost":1000,"unlockable":true,"maxLevel":10},{"id":"omegaBalloon","name":"Omega Balloon","type":"stage","cost":100000,"unlockable":true,"maxLevel":10},{"id":"omegaRocket","name":"Omega Rocket","type":"stage","cost":100000,"unlockable":true,"maxLevel":10},{"id":"balloonArray","name":"Balloon Array","type":"stage","cost":15,"unlockable":true,"maxLevel":10},{"id":"potatoStage","name":"Tater Reactor","type":"stage","cost":200,"unlockable":true,"maxLevel":8},{"id":"rocket","name":"Rocket","type":"stage","cost":90,"unlockable":false,"maxLevel":6},{"id":"diy","name":"The DIY","type":"stage","cost":90,"unlockable":true,"maxLevel":8},{"id":"vector","name":"Vector","type":"stage","cost":2500,"unlockable":true,"maxLevel":8},{"id":"monsterTruck","name":"Monster Engine","type":"stage","cost":2650,"unlockable":true,"maxLevel":10},{"id":"torpedo","name":"Torpedo","type":"stage","cost":5000,"unlockable":true,"maxLevel":10},{"id":"cruiseMissile","name":"Cruise Missile","type":"stage","cost":5500,"unlockable":true,"maxLevel":10},{"id":"shuttleReactor","name":"Shuttle Reactor","type":"stage","cost":6000,"unlockable":false,"maxLevel":10},{"id":"rcCopter","name":"RC Helicopter","type":"stage","cost":15,"unlockable":true,"maxLevel":4},{"id":"banshee","name":"Banshee","type":"stage","cost":1750,"unlockable":false,"maxLevel":10},{"id":"firework","name":"Fireworks","type":"stage","cost":75,"unlockable":false,"maxLevel":6},{"id":"rpg","name":"RPG","type":"stage","cost":600,"unlockable":false,"maxLevel":8},{"id":"pulseJet","name":"Pulse Jet","type":"stage","cost":400,"unlockable":false,"maxLevel":8},{"id":"ramJet","name":"Ram Jet","type":"stage","cost":3500,"unlockable":false,"maxLevel":10},{"id":"sonicBurst","name":"Sonic Burst","type":"stage","cost":400,"unlockable":false,"maxLevel":10},{"id":"sonicDrive","name":"Sonic Drive","type":"stage","cost":2400,"unlockable":true,"maxLevel":10},{"id":"dubstepDrive","name":"Dubstep Drive","type":"stage","cost":2800,"unlockable":true,"maxLevel":10},{"id":"solar","name":"Solar Turbine","type":"stage","cost":1400,"unlockable":true,"maxLevel":10}];
  const SHOP_ITEM_BY_ID = {};
  for (const _it of SHOP_ITEM_CATALOG) SHOP_ITEM_BY_ID[_it.id] = _it;
  const SHOP_SLOT_TYPES = ['body', 'launcher', 'stage', 'boost'];
  const SHOP_SCROLL_VISIBLE_ROWS = 6;
  const SHOP_SORT_MODES = ['price', 'name', 'magic'];
  const SHOP_ITEM_ORDER_INDEX = {};
  for (let _shopCatIdx = 0; _shopCatIdx < SHOP_ITEM_CATALOG.length; _shopCatIdx++) SHOP_ITEM_ORDER_INDEX[SHOP_ITEM_CATALOG[_shopCatIdx].id] = _shopCatIdx;
  const SHOP_UNLOCK_STORAGE_KEY = 'ltf3_tas_custom_unlocks_v1';
  const SHOP_SCROLL_STORAGE_KEY = 'ltf3_tas_scroll_overrides_v1';
  let customUnlockSettings = null;
  const scrollTableState = {
    lists: { body: [], launcher: [], stage: [], boost: [] },
    allOrder: { body: [], launcher: [], stage: [], boost: [] },
    sortOrders: {
      price: { body: [], launcher: [], stage: [], boost: [] },
      name: { body: [], launcher: [], stage: [], boost: [] },
      magic: { body: [], launcher: [], stage: [], boost: [] },
    },
    sortRows: { price: {}, name: {}, magic: {} },
    allOrderFromSwf: { body: false, launcher: false, stage: false, boost: false },
    unlocked: {},
    rows: {},
    autoScroll: {},
    overrides: {},
    loaded: false,
    source: 'none',
  };
  let lastUnlockedSyncKey = '';

  function shopNormName(s) { return String(s == null ? '' : s).toLowerCase().replace(/[^a-z0-9]/g, ''); }
  function shopSlotType(slot) {
    const s = String(slot || '').trim().toLowerCase();
    if (s.startsWith('stage')) return 'stage';
    if (s.startsWith('boost')) return 'boost';
    if (s.startsWith('body')) return 'body';
    if (s.startsWith('launcher')) return 'launcher';
    return s;
  }
  function shopTypeLabel(t) { return t ? (t.charAt(0).toUpperCase() + t.slice(1)) : ''; }
  function unlockableCatalogItems() { return SHOP_ITEM_CATALOG.filter(it => it.unlockable); }
  function loadCustomUnlockSettings() {
    const out = {};
    for (const it of unlockableCatalogItems()) out[it.id] = true;
    try {
      const raw = localStorage.getItem(SHOP_UNLOCK_STORAGE_KEY);
      if (raw) {
        const obj = JSON.parse(raw);
        if (obj && typeof obj === 'object') {
          for (const it of unlockableCatalogItems()) {
            if (Object.prototype.hasOwnProperty.call(obj, it.id)) out[it.id] = !!obj[it.id];
          }
        }
      }
    } catch (_) {}
    customUnlockSettings = out;
    return out;
  }
  function saveCustomUnlockSettings() {
    try { localStorage.setItem(SHOP_UNLOCK_STORAGE_KEY, JSON.stringify(customUnlockSettings || {})); } catch (_) {}
  }
  // Over-level bonus shop settings (TAS profile controls). The game's base
  // Bonus shop upgrades "Off" mode disables bonus buffs too; instead we keep
  // optionBonusUpgradesMode="On" (completed bonus shop; 20 non-over-level bonus
  // items maxed) and set the four over-level bonus shop items (Golden
  // Wrench=body/launcher, Hammer=stage, Pliers=boost, Scope=bonus) to chosen
  // levels: 0 disables over-levels for that category, 1..10 = 10..100
  // over-levels. #overlevelsOff forces all four categories to 0 while keeping
  // the completed bonus shop active.
  const OVERLEVEL_STORAGE_KEY = 'ltf3_tas_overlevel_settings_v1';
  const OVERLEVEL_CATS = ['body', 'stage', 'boost', 'bonus'];
  let overlevelSettings = null;
  function overlevelClamp(v) {
    const n = Math.floor(Number(v));
    if (!Number.isFinite(n) || n < 0) return 0;
    return n > 10 ? 10 : n;
  }
  function loadOverlevelSettings() {
    const out = { all: 10, perCategory: false, body: 10, stage: 10, boost: 10, bonus: 10 };
    try {
      const raw = localStorage.getItem(OVERLEVEL_STORAGE_KEY);
      if (raw) {
        const obj = JSON.parse(raw);
        if (obj && typeof obj === 'object') {
          out.all = overlevelClamp(obj.all !== undefined ? obj.all : 10);
          out.perCategory = !!obj.perCategory;
          for (const c of OVERLEVEL_CATS) out[c] = overlevelClamp(obj[c] !== undefined ? obj[c] : out.all);
        }
      }
    } catch (_) {}
    overlevelSettings = out;
    return out;
  }
  function saveOverlevelSettings() {
    try { localStorage.setItem(OVERLEVEL_STORAGE_KEY, JSON.stringify(overlevelSettings || {})); } catch (_) {}
  }
  function bonusShopOffEnabled() {
    return !!($('bonusShopOff') && $('bonusShopOff').checked);
  }
  function effectiveOverlevelLevels(s) {
    const off = !!($('overlevelsOff') && $('overlevelsOff').checked);
    const st = s || overlevelSettings || loadOverlevelSettings();
    if (off) return { off: true, perCategory: !!st.perCategory, all: 0, body: 0, stage: 0, boost: 0, bonus: 0 };
    if (st.perCategory) {
      return {
        off: false,
        perCategory: true,
        all: null,
        body: overlevelClamp(st.body),
        stage: overlevelClamp(st.stage),
        boost: overlevelClamp(st.boost),
        bonus: overlevelClamp(st.bonus),
      };
    }
    const a = overlevelClamp(st.all);
    return { off: false, perCategory: false, all: a, body: a, stage: a, boost: a, bonus: a };
  }
  function overlevelSpecString(eff) {
    return 'body=' + eff.body + ';stage=' + eff.stage + ';boost=' + eff.boost + ';bonus=' + eff.bonus;
  }
  function overlevelEffectiveSummary(eff) {
    if (eff.off) return 'off (all over-level bonus items level 0; completed bonus shop stays active)';
    if (eff.perCategory) {
      return 'body/launcher level ' + eff.body + ' (' + (eff.body * 10) + ' over-levels), stage level ' + eff.stage + ' (' + (eff.stage * 10) + ' over-levels), boost level ' + eff.boost + ' (' + (eff.boost * 10) + ' over-levels), bonus items level ' + eff.bonus + ' (' + (eff.bonus * 10) + ' over-levels)';
    }
    return 'all categories level ' + eff.all + ' (' + (eff.all * 10) + ' over-levels each)';
  }
  function syncOverlevelUi() {
    const s = overlevelSettings || loadOverlevelSettings();
    const bonusOff = bonusShopOffEnabled();
    const allEl = $('overlevelsLevel');
    const pcEl = $('overlevelsPerCategory');
    const wrap = $('overlevelsPerCategoryInputs');
    if (allEl) { allEl.value = String(s.all); allEl.disabled = bonusOff || !!(pcEl && pcEl.checked); }
    if (pcEl) { pcEl.checked = !!s.perCategory; pcEl.disabled = bonusOff; }
    for (const c of OVERLEVEL_CATS) {
      const el = $('overlevels' + c.charAt(0).toUpperCase() + c.slice(1));
      if (el) { el.value = String(s[c]); el.disabled = bonusOff || !s.perCategory; }
    }
    if (wrap) wrap.hidden = !s.perCategory;
    const statusEl = $('overlevelsStatus');
    if (statusEl) {
      if (bonusOff) {
        statusEl.textContent = 'Bonus shop upgrades: Off (stock Bonus shop upgrades Off; all bonus shop buffs and over-levels disabled).';
      } else {
        const eff = effectiveOverlevelLevels(s);
        statusEl.textContent = 'Over-level bonus levels: ' + overlevelEffectiveSummary(eff) + '; completed bonus shop (other 20 bonus items maxed, bonus buffs active).';
      }
    }
  }
  function initOverlevelUi() {
    loadOverlevelSettings();
    syncOverlevelUi();
    const offEl = $('overlevelsOff');
    const bonusOffEl = $('bonusShopOff');
    const allEl = $('overlevelsLevel');
    const pcEl = $('overlevelsPerCategory');
    if (bonusOffEl) {
      bonusOffEl.onchange = () => {
        syncOverlevelUi();
        if (hasBridge()) applyProfileSetup().catch(() => {});
        else setStatus('Bonus shop upgrades: ' + (bonusShopOffEnabled() ? 'Off (stock Off; bonus shop buffs and over-levels disabled)' : 'On (completed bonus shop)') + ' (will apply when the SWF bridge connects).');
      };
    }
    if (offEl) {
      offEl.onchange = () => {
        syncOverlevelUi();
        saveOverlevelSettings();
        if (hasBridge()) applyProfileSetup().catch(() => {});
        else setStatus('Over-level bonus levels: ' + overlevelEffectiveSummary(effectiveOverlevelLevels()) + ' (will apply when the SWF bridge connects).');
      };
    }
    if (allEl) {
      allEl.onchange = () => {
        const v = overlevelClamp(allEl.value);
        overlevelSettings.all = v;
        for (const c of OVERLEVEL_CATS) overlevelSettings[c] = v;
        allEl.value = String(v);
        if (v > 0 && offEl) offEl.checked = false;
        saveOverlevelSettings();
        syncOverlevelUi();
        if (hasBridge()) applyProfileSetup().catch(() => {});
        else setStatus('Over-level bonus levels: ' + overlevelEffectiveSummary(effectiveOverlevelLevels()) + ' (will apply when the SWF bridge connects).');
      };
    }
    if (pcEl) {
      pcEl.onchange = () => {
        overlevelSettings.perCategory = !!pcEl.checked;
        saveOverlevelSettings();
        syncOverlevelUi();
        if (hasBridge()) applyProfileSetup().catch(() => {});
        else setStatus('Over-level bonus levels: ' + overlevelEffectiveSummary(effectiveOverlevelLevels()) + ' (will apply when the SWF bridge connects).');
      };
    }
    for (const c of OVERLEVEL_CATS) {
      const el = $('overlevels' + c.charAt(0).toUpperCase() + c.slice(1));
      if (!el) continue;
      el.onchange = () => {
        const v = overlevelClamp(el.value);
        overlevelSettings[c] = v;
        el.value = String(v);
        if (v > 0 && offEl) offEl.checked = false;
        saveOverlevelSettings();
        syncOverlevelUi();
        if (hasBridge()) applyProfileSetup().catch(() => {});
        else setStatus('Over-level bonus levels: ' + overlevelEffectiveSummary(effectiveOverlevelLevels()) + ' (will apply when the SWF bridge connects).');
      };
    }
  }
  function customUnlockedIds() {
    return unlockableCatalogItems().filter(it => customUnlockSettings && customUnlockSettings[it.id]).map(it => it.id);
  }
  function updateUnlockAllCheckbox() {
    const el = $('unlockAllItems');
    if (!el) return;
    const all = unlockableCatalogItems();
    const count = all.filter(it => customUnlockSettings && customUnlockSettings[it.id]).length;
    el.checked = count === all.length && all.length > 0;
    el.indeterminate = count > 0 && count < all.length;
  }
  function updateCustomUnlockCount() {
    const el = $('customUnlockCount');
    if (!el) return;
    const all = unlockableCatalogItems();
    const count = all.filter(it => customUnlockSettings && customUnlockSettings[it.id]).length;
    el.textContent = count + ' / ' + all.length + ' unlockable items selected';
  }
  function renderCustomUnlockList() {
    const host = $('customUnlockList');
    if (!host) return;
    host.innerHTML = '';
    for (const typ of SHOP_SLOT_TYPES) {
      const items = unlockableCatalogItems().filter(it => it.type === typ);
      if (!items.length) continue;
      const h = document.createElement('h4');
      h.textContent = shopTypeLabel(typ) + 's';
      host.appendChild(h);
      for (const it of items) {
        const lab = document.createElement('label');
        lab.title = it.id;
        const cb = document.createElement('input');
        cb.type = 'checkbox';
        cb.dataset.unlockId = it.id;
        cb.checked = !!(customUnlockSettings && customUnlockSettings[it.id]);
        cb.addEventListener('change', () => {
          setCustomItemUnlocked(it.id, !!cb.checked, { source: 'modal' });
        });
        lab.appendChild(cb);
        const name = document.createElement('span');
        name.textContent = it.name;
        lab.appendChild(name);
        const cost = document.createElement('span');
        cost.className = 'unlock-cost';
        cost.textContent = '($' + it.cost + ')';
        lab.appendChild(cost);
        host.appendChild(lab);
      }
    }
    updateCustomUnlockCount();
  }
  function openCustomUnlockModal() {
    if (!customUnlockSettings) loadCustomUnlockSettings();
    renderCustomUnlockList();
    const ov = $('customUnlockOverlay');
    if (ov) ov.hidden = false;
  }
  function closeCustomUnlockModal() {
    const ov = $('customUnlockOverlay');
    if (ov) ov.hidden = true;
  }
  function setCustomItemUnlocked(id, checked, opts) {
    if (!customUnlockSettings) loadCustomUnlockSettings();
    const it = SHOP_ITEM_BY_ID[id];
    if (!it || !it.unlockable) return;
    customUnlockSettings[id] = !!checked;
    saveCustomUnlockSettings();
    updateUnlockAllCheckbox();
    updateCustomUnlockCount();
    if (!opts || opts.source !== 'modal') {
      const mcb = document.querySelector('#customUnlockList input[data-unlock-id="' + id + '"]');
      if (mcb) mcb.checked = !!checked;
    }
    if (!opts || opts.source !== 'table') {
      // table checkbox will be refreshed from applyProfileSetup response
    } else {
      // immediate local feedback while SWF applies
      scrollTableState.unlocked[id] = !!checked;
      refreshScrollTableLocal();
    }
    try { onPackPlannerUnlockOrStateChanged('table'); } catch (_) {}
    if (hasBridge()) applyProfileSetup({ silent: true }).catch(() => {});
    else updateScrollTableStatus('local settings (SWF not loaded)');
  }
  function setAllCustomUnlocks(checked) {
    for (const it of unlockableCatalogItems()) customUnlockSettings[it.id] = !!checked;
    saveCustomUnlockSettings();
    updateUnlockAllCheckbox();
    updateCustomUnlockCount();
    renderCustomUnlockList();
    refreshScrollTableLocalAndApply();
  }
  function loadScrollTableOverrides() {
    const out = {};
    try {
      const raw = localStorage.getItem(SHOP_SCROLL_STORAGE_KEY);
      if (raw) {
        const obj = JSON.parse(raw);
        if (obj && typeof obj === 'object') {
          for (const it of SHOP_ITEM_CATALOG) {
            const v = obj[it.id];
            if (!v || typeof v !== 'object') continue;
            const o = {};
            if (v.requiresScroll === true || v.requiresScroll === false) o.requiresScroll = v.requiresScroll;
            else o.requiresScroll = null;
            const n = Number(v.scrollFrames);
            o.scrollFrames = Number.isFinite(n) && n >= 0 ? Math.min(120, Math.round(n)) : 1;
            if (o.requiresScroll !== null || o.scrollFrames !== 1) out[it.id] = o;
          }
        }
      }
    } catch (_) {}
    scrollTableState.overrides = out;
  }
  function saveScrollTableOverrides() {
    try { localStorage.setItem(SHOP_SCROLL_STORAGE_KEY, JSON.stringify(scrollTableState.overrides || {})); } catch (_) {}
  }
  function fallbackAllShopIds(type) {
    return SHOP_ITEM_CATALOG.filter(it => it.type === type)
      .slice()
      .sort((a, b) => (a.cost - b.cost))
      .map(it => it.id);
  }
  function fallbackShopListIds(type) {
    return SHOP_ITEM_CATALOG.filter(it => it.type === type && (!it.unlockable || (customUnlockSettings && customUnlockSettings[it.id])))
      .slice()
      .sort((a, b) => (a.cost - b.cost))
      .map(it => it.id);
  }
  function normalizeShopSortMode(mode) {
    const m = String(mode == null ? '' : mode).trim().toLowerCase();
    return m === 'name' || m === 'magic' ? m : 'price';
  }
  function shopSortNextMode(mode) {
    const m = normalizeShopSortMode(mode);
    return m === 'price' ? 'name' : m === 'name' ? 'magic' : 'price';
  }
  function shopSortClickDistance(fromMode, toMode) {
    const from = normalizeShopSortMode(fromMode);
    const to = normalizeShopSortMode(toMode);
    let cur = from;
    let n = 0;
    while (cur !== to && n < 3) {
      cur = shopSortNextMode(cur);
      n++;
    }
    return cur === to ? n : 0;
  }
  function shopSortClickSteps(fromMode, clicks) {
    const out = [];
    let cur = normalizeShopSortMode(fromMode);
    const count = Math.max(0, Math.min(2, Number(clicks) || 0));
    for (let k = 0; k < count; k++) {
      const nxt = shopSortNextMode(cur);
      out.push('sort button click (' + cur + ' -> ' + nxt + ')');
      cur = nxt;
    }
    return out;
  }
  function shopNameCompare(a, b) {
    if (a.name < b.name) return -1;
    if (a.name > b.name) return 1;
    return 0;
  }
  function recomputeScrollTable() {
    for (const it of SHOP_ITEM_CATALOG) {
      const list = scrollTableState.lists[it.type] || [];
      const idx = list.indexOf(it.id);
      scrollTableState.rows[it.id] = idx;
      if (it.unlockable) scrollTableState.unlocked[it.id] = !!(customUnlockSettings && customUnlockSettings[it.id]);
      else scrollTableState.unlocked[it.id] = true;
      scrollTableState.autoScroll[it.id] = it.unlockable && !scrollTableState.unlocked[it.id] ? false : idx >= SHOP_SCROLL_VISIBLE_ROWS;
    }
    // Build the unlocked BuyBar item order for all three stock SortButton
    // modes. Price keeps the SWF shoplist order; name uses the stock
    // ScrollList.sortByName comparison; magic is ScrollList.sortByIndex
    // (RegistryEntry.index), which matches SHOP_ITEM_CATALOG/Registry order.
    const sortOrders = {
      price: { body: [], launcher: [], stage: [], boost: [] },
      name: { body: [], launcher: [], stage: [], boost: [] },
      magic: { body: [], launcher: [], stage: [], boost: [] },
    };
    const sortRows = { price: {}, name: {}, magic: {} };
    for (const typ of SHOP_SLOT_TYPES) {
      const priceIds = (scrollTableState.lists[typ] || []).slice();
      const priceSet = new Set(priceIds);
      const entries = SHOP_ITEM_CATALOG.filter(it => it.type === typ && priceSet.has(it.id));
      const nameIds = entries.slice().sort((a, b) => {
        const nc = shopNameCompare(a, b);
        if (nc !== 0) return nc;
        return (SHOP_ITEM_ORDER_INDEX[a.id] || 0) - (SHOP_ITEM_ORDER_INDEX[b.id] || 0);
      }).map(it => it.id);
      const magicIds = entries.slice().sort((a, b) => (SHOP_ITEM_ORDER_INDEX[a.id] || 0) - (SHOP_ITEM_ORDER_INDEX[b.id] || 0)).map(it => it.id);
      sortOrders.price[typ] = priceIds;
      sortOrders.name[typ] = nameIds;
      sortOrders.magic[typ] = magicIds;
      for (const mode of SHOP_SORT_MODES) {
        const ids = sortOrders[mode][typ];
        for (let k = 0; k < ids.length; k++) sortRows[mode][ids[k]] = k;
      }
    }
    scrollTableState.sortOrders = sortOrders;
    scrollTableState.sortRows = sortRows;
    scrollTableState.loaded = true;
  }
  function refreshScrollTableLocal() {
    for (const typ of SHOP_SLOT_TYPES) {
      scrollTableState.allOrder[typ] = fallbackAllShopIds(typ);
      scrollTableState.lists[typ] = fallbackShopListIds(typ);
    }
    scrollTableState.source = 'local';
    recomputeScrollTable();
    renderScrollTable();
    try { schedulePackOddsRefresh(); } catch (_) {}
  }
  function refreshScrollTableLocalAndApply() {
    refreshScrollTableLocal();
    if (hasBridge()) applyProfileSetup({ silent: true }).catch(() => {});
    else updateScrollTableStatus('local settings (SWF not loaded)');
  }
  function parseShopListCsv(raw) {
    return String(raw == null ? '' : raw).split(',').map(s => s.trim()).filter(Boolean);
  }
  async function refreshScrollTableFromSwf(silent, opts) {
    let gotAll = true;
    let gotOrder = true;
    const forceAll = !!(opts && opts.forceAll);
    // Unlocked lists: one combined SWF call (shoplistall) when available;
    // fall back to four per-type shoplist calls on older SWFs.
    let combinedLists = null;
    try {
      const rawCombined = await tasProfileCall('shoplistall', '', '', '');
      const pc = parseShopResult(rawCombined);
      if (pc.ok && pc.fields && pc.fields.action === 'shoplistall') {
        const anyType = SHOP_SLOT_TYPES.some(typ => pc.fields[typ] !== undefined);
        if (anyType) combinedLists = pc.fields;
      }
    } catch (_) {}
    for (const typ of SHOP_SLOT_TYPES) {
      if (combinedLists && combinedLists[typ] !== undefined) {
        scrollTableState.lists[typ] = parseShopListCsv(combinedLists[typ]);
        continue;
      }
      let raw = '';
      try { raw = await tasProfileCall('shoplist', typ, '', ''); } catch (_) { raw = ''; }
      const p = parseShopResult(raw);
      if (p.ok && p.fields && p.fields.ids !== undefined && String(p.fields.type || typ).toLowerCase() === typ) {
        scrollTableState.lists[typ] = parseShopListCsv(p.fields.ids);
      } else {
        gotAll = false;
        scrollTableState.lists[typ] = fallbackShopListIds(typ);
      }
    }
    // The all-items price order is static for a given SWF/Registry (it does
    // not depend on unlocks); fetch once via combined shoplistall all and
    // reuse unless a caller forces a refresh.
    const needAll = forceAll || SHOP_SLOT_TYPES.some(typ => !scrollTableState.allOrderFromSwf || !scrollTableState.allOrderFromSwf[typ]);
    if (needAll) {
      let combinedAll = null;
      try {
        const rawAllC = await tasProfileCall('shoplistall', 'all', '', '');
        const pac = parseShopResult(rawAllC);
        if (pac.ok && pac.fields && pac.fields.action === 'shoplistall') {
          if (SHOP_SLOT_TYPES.some(typ => pac.fields[typ] !== undefined)) combinedAll = pac.fields;
        }
      } catch (_) {}
      for (const typ of SHOP_SLOT_TYPES) {
        if (!forceAll && scrollTableState.allOrderFromSwf && scrollTableState.allOrderFromSwf[typ]) continue;
        if (combinedAll && combinedAll[typ] !== undefined) {
          const arr = parseShopListCsv(combinedAll[typ]);
          scrollTableState.allOrder[typ] = arr.length ? arr : fallbackAllShopIds(typ);
          scrollTableState.allOrderFromSwf[typ] = arr.length > 0;
          if (!arr.length) gotOrder = false;
          continue;
        }
        let rawAll = '';
        try { rawAll = await tasProfileCall('shoplist', typ, 'all', ''); } catch (_) { rawAll = ''; }
        const pa = parseShopResult(rawAll);
        if (pa.ok && pa.fields && pa.fields.ids !== undefined && String(pa.fields.type || typ).toLowerCase() === typ) {
          const arr = parseShopListCsv(pa.fields.ids);
          // include empty row entries if present in catalog but missing from SWF all list
          scrollTableState.allOrder[typ] = arr.length ? arr : fallbackAllShopIds(typ);
          scrollTableState.allOrderFromSwf[typ] = arr.length > 0;
          if (!arr.length) gotOrder = false;
        } else {
          gotOrder = false;
          scrollTableState.allOrder[typ] = fallbackAllShopIds(typ);
        }
      }
    }
    scrollTableState.source = gotAll && combinedLists ? 'swf' : (gotAll ? 'swf' : 'local');
    recomputeScrollTable();
    renderScrollTable();
    try { schedulePackOddsRefresh(); } catch (_) {}
    updateScrollTableStatus(silent ? null : 'refreshed from ' + (gotAll ? 'SWF' : 'local catalog (SWF shoplist unavailable)') + (gotOrder ? ' (game order)' : ' (local order)'));
    return gotAll;
  }
  async function syncUnlockTableFromGame(opts) {
    if (!hasBridge()) return { ok: false, msg: 'Bridge not connected' };
    let raw = '';
    try { raw = await tasProfileCall('unlocked', '', '', ''); } catch (e) { return { ok: false, msg: String((e && e.message) || e) }; }
    const p = parseShopResult(raw);
    if (!p.ok) return { ok: false, msg: p.msg || raw || 'unlocked query failed' };
    if (!customUnlockSettings) loadCustomUnlockSettings();
    const gameSet = new Set(String((p.fields && p.fields.ids) || '').split(',').map(s => s.trim()).filter(Boolean));
    const sortedIds = Array.from(gameSet).sort();
    const syncKey = sortedIds.join(',');
    let changed = 0;
    for (const it of unlockableCatalogItems()) {
      const g = gameSet.has(it.id);
      if (!!customUnlockSettings[it.id] !== g) { customUnlockSettings[it.id] = g; changed++; }
    }
    if (changed) {
      saveCustomUnlockSettings();
      updateUnlockAllCheckbox();
      updateCustomUnlockCount();
      renderCustomUnlockList();
    }
    const tableAlreadyCurrent = changed === 0 && lastUnlockedSyncKey === syncKey && scrollTableState.source === 'swf' && scrollTableState.loaded;
    if (!tableAlreadyCurrent) {
      try { refreshScrollTableLocal(); } catch (_) {}
      try { await refreshScrollTableFromSwf(true); } catch (_) {}
      lastUnlockedSyncKey = syncKey;
    }
    if (changed || !tableAlreadyCurrent) {
      try { onPackPlannerUnlockOrStateChanged('sync'); } catch (_) {}
    }
    if (!opts || opts.silent !== true) {
      setStatus('Unlock table synced to game flags (' + (changed ? changed + ' corrected' : 'already matched') + ', ' + gameSet.size + ' unlocked).');
    }
    return { ok: true, changed, unlocked: gameSet.size, ids: Array.from(gameSet) };
  }
  function orderedScrollCatalog(slotFilter) {
    const typeIdx = { body: 0, launcher: 1, stage: 2, boost: 3 };
    const orderIndex = (it) => {
      const arr = (scrollTableState.allOrder && scrollTableState.allOrder[it.type]) || [];
      const idx = arr.indexOf(it.id);
      return idx >= 0 ? idx : 10000 + SHOP_ITEM_CATALOG.indexOf(it);
    };
    return SHOP_ITEM_CATALOG.filter(it => !slotFilter || it.type === slotFilter).slice().sort((a, b) => {
      const dt = (typeIdx[a.type] ?? 9) - (typeIdx[b.type] ?? 9);
      if (dt !== 0) return dt;
      return orderIndex(a) - orderIndex(b);
    });
  }
  function updateScrollTableStatus(msg) {
    const el = $('scrollTableStatus');
    if (!el) return;
    if (msg) { el.textContent = msg; return; }
    const src = scrollTableState.source === 'swf' ? 'SWF unlocked list (game price order)' : 'local unlock settings (price order)';
    const needed = SHOP_ITEM_CATALOG.filter(it => effectiveItemNeedsScroll(it.id)).length;
    el.textContent = src + '; ' + needed + ' item(s) need scroll';
  }
  function getScrollOverride(id) {
    const o = scrollTableState.overrides && scrollTableState.overrides[id];
    const framesRaw = o ? Number(o.scrollFrames) : 1;
    return {
      requiresScroll: (o && (o.requiresScroll === true || o.requiresScroll === false)) ? o.requiresScroll : null,
      scrollFrames: Number.isFinite(framesRaw) && framesRaw >= 0 ? Math.min(120, Math.round(framesRaw)) : 1,
    };
  }
  function shopItemRowForMode(id, mode) {
    const m = normalizeShopSortMode(mode);
    const rowMap = scrollTableState.sortRows && scrollTableState.sortRows[m] ? scrollTableState.sortRows[m] : null;
    return rowMap && Object.prototype.hasOwnProperty.call(rowMap, id) ? Number(rowMap[id]) : -1;
  }
  function shopItemScrollPlanForMode(id, mode) {
    const m = normalizeShopSortMode(mode);
    const o = getScrollOverride(id);
    const rowIndex = shopItemRowForMode(id, m);
    let needsScroll;
    if (m === 'price') {
      needsScroll = o.requiresScroll !== null ? o.requiresScroll : !!scrollTableState.autoScroll[id];
    } else {
      // The editable table's Row/Use scroll overrides describe the price-sorted
      // BuyBar. In name/magic modes visibility comes from that mode's unlocked
      // row; an explicit "never scroll" override (requiresScroll=false) still
      // wins, and scrollFrames remains the duration when scrolling is needed.
      if (o.requiresScroll === false) needsScroll = false;
      else needsScroll = !(rowIndex >= 0 && rowIndex < SHOP_SCROLL_VISIBLE_ROWS);
    }
    return {
      mode: m,
      row: rowIndex >= 0 ? rowIndex + 1 : -1,
      rowIndex,
      visible: rowIndex >= 0 && rowIndex < SHOP_SCROLL_VISIBLE_ROWS,
      needsScroll: !!needsScroll,
      scrollFrames: needsScroll ? o.scrollFrames : 0,
      overrideRequiresScroll: o.requiresScroll,
      overrideScrollFrames: o.scrollFrames,
    };
  }
  function effectiveItemNeedsScroll(id, mode) {
    if (mode !== undefined && mode !== null && normalizeShopSortMode(mode) !== 'price') {
      return shopItemScrollPlanForMode(id, mode).needsScroll;
    }
    const o = getScrollOverride(id);
    if (o.requiresScroll !== null) return o.requiresScroll;
    return !!scrollTableState.autoScroll[id];
  }
  function itemScrollExtraFrames(id, mode) {
    if (!id) return 0;
    if (mode !== undefined && mode !== null && normalizeShopSortMode(mode) !== 'price') {
      return shopItemScrollPlanForMode(id, mode).scrollFrames;
    }
    if (!effectiveItemNeedsScroll(id)) return 0;
    return getScrollOverride(id).scrollFrames;
  }
  function renderScrollTable() {
    const body = $('scrollTableBody');
    if (!body) return;
    const slotFilter = ($('scrollTableSlot') && $('scrollTableSlot').value) || '';
    const onlyNeeded = !!($('scrollOnlyNeeded') && $('scrollOnlyNeeded').checked);
    body.innerHTML = '';
    for (const it of orderedScrollCatalog(slotFilter)) {
      if (slotFilter && it.type !== slotFilter) continue;
      const override = getScrollOverride(it.id);
      const auto = !!scrollTableState.autoScroll[it.id];
      const useScroll = override.requiresScroll !== null ? override.requiresScroll : auto;
      if (onlyNeeded && !useScroll) continue;
      const tr = document.createElement('tr');
      if (override.requiresScroll !== null) tr.className = 'override';
      const rowIdx = scrollTableState.rows[it.id];
      const unlocked = !!scrollTableState.unlocked[it.id];
      tr.title = it.id;
      const td = (text, cls) => { const c = document.createElement('td'); if (cls) c.className = cls; c.textContent = text; tr.appendChild(c); return c; };
      td(shopTypeLabel(it.type));
      const nameTd = td('');
      nameTd.appendChild(document.createTextNode(it.name + ' '));
      const idSpan = document.createElement('span'); idSpan.className = 'item-id'; idSpan.textContent = '(' + it.id + ')'; nameTd.appendChild(idSpan);
      td('$' + it.cost, 'num');
      const unlockTd = document.createElement('td');
      unlockTd.className = 'num ' + (it.unlockable ? (unlocked ? 'yes' : 'dim') : 'dim');
      if (it.unlockable) {
        const ucb = document.createElement('input');
        ucb.type = 'checkbox';
        ucb.checked = unlocked;
        ucb.dataset.unlockId = it.id;
        ucb.title = unlocked ? 'Unlocked in game - uncheck to lock via Custom Unlock Settings' : 'Locked in game - check to unlock via Custom Unlock Settings';
        if (maxBonusPresetActive()) {
          ucb.disabled = true;
          ucb.title = 'Max bonus preset: read-only live game unlock state (TAS unlock/lock edits disabled)';
        }
        ucb.addEventListener('change', () => {
          if (maxBonusPresetActive()) { ucb.checked = unlocked; return; }
          setCustomItemUnlocked(it.id, !!ucb.checked, { source: 'table' });
        });
        unlockTd.appendChild(ucb);
      } else {
        unlockTd.textContent = 'default';
      }
      tr.appendChild(unlockTd);
      td(rowIdx >= 0 ? String(rowIdx + 1) : '—', 'num');
      td(auto ? 'Yes' : 'No', 'num ' + (auto ? 'scroll-yes' : 'no'));
      const useTd = document.createElement('td');
      const cb = document.createElement('input'); cb.type = 'checkbox'; cb.checked = useScroll; cb.dataset.scrollUse = it.id;
      cb.title = override.requiresScroll !== null ? 'Manual override (auto=' + (auto ? 'Yes' : 'No') + ')' : 'Auto value; toggle to override';
      cb.addEventListener('change', () => {
        const cur = getScrollOverride(it.id);
        const autoNow = !!scrollTableState.autoScroll[it.id];
        const next = {};
        if (cb.checked === autoNow) next.requiresScroll = null;
        else next.requiresScroll = !!cb.checked;
        next.scrollFrames = cur.scrollFrames;
        if (next.requiresScroll === null && next.scrollFrames === 1) delete scrollTableState.overrides[it.id];
        else scrollTableState.overrides[it.id] = next;
        saveScrollTableOverrides();
        renderScrollTable();
        updateScrollTableStatus(null);
      });
      useTd.appendChild(cb); tr.appendChild(useTd);
      const frTd = document.createElement('td');
      const num = document.createElement('input'); num.type = 'number'; num.min = '0'; num.max = '120'; num.step = '1'; num.value = String(override.scrollFrames); num.dataset.scrollFrames = it.id;
      num.addEventListener('change', () => {
        const cur = getScrollOverride(it.id);
        const n = Number(num.value);
        const val = Number.isFinite(n) && n >= 0 ? Math.min(120, Math.round(n)) : 1;
        const next = { requiresScroll: cur.requiresScroll, scrollFrames: val };
        if (next.requiresScroll === null && next.scrollFrames === 1) delete scrollTableState.overrides[it.id];
        else scrollTableState.overrides[it.id] = next;
        saveScrollTableOverrides();
        renderScrollTable();
        updateScrollTableStatus(null);
      });
      frTd.appendChild(num); tr.appendChild(frTd);
      const actTd = document.createElement('td');
      if (override.requiresScroll !== null || override.scrollFrames !== 1) {
        const rb = document.createElement('button'); rb.type = 'button'; rb.className = 'mini-btn'; rb.textContent = 'Auto';
        rb.title = 'Clear manual override for this item';
        rb.addEventListener('click', () => {
          delete scrollTableState.overrides[it.id];
          saveScrollTableOverrides();
          renderScrollTable();
          updateScrollTableStatus(null);
        });
        actTd.appendChild(rb);
      }
      tr.appendChild(actTd);
      body.appendChild(tr);
    }
    updateScrollTableStatus(null);
  }
  function resetScrollTableOverrides() {
    scrollTableState.overrides = {};
    saveScrollTableOverrides();
    renderScrollTable();
    updateScrollTableStatus('edits reset (auto)');
  }
  function initUnlockAndScrollUi() {
    loadCustomUnlockSettings();
    loadScrollTableOverrides();
    updateUnlockAllCheckbox();
    renderCustomUnlockList();
    refreshScrollTableLocal();
    if ($('btnCustomUnlock')) $('btnCustomUnlock').onclick = () => openCustomUnlockModal();
    if ($('btnCustomUnlockClose')) $('btnCustomUnlockClose').onclick = () => closeCustomUnlockModal();
    if ($('btnCustomUnlockApply')) $('btnCustomUnlockApply').onclick = () => { applyProfileSetup().catch(() => {}); closeCustomUnlockModal(); };
    if ($('btnUnlockSelectAll')) $('btnUnlockSelectAll').onclick = () => setAllCustomUnlocks(true);
    if ($('btnUnlockSelectNone')) $('btnUnlockSelectNone').onclick = () => setAllCustomUnlocks(false);
    if ($('unlockAllItems')) {
      $('unlockAllItems').onchange = () => {
        setAllCustomUnlocks(!!$('unlockAllItems').checked);
      };
    }
    if ($('scrollTableSlot')) $('scrollTableSlot').onchange = () => renderScrollTable();
    if ($('scrollOnlyNeeded')) $('scrollOnlyNeeded').onchange = () => renderScrollTable();
    if ($('btnScrollTableRefresh')) $('btnScrollTableRefresh').onclick = () => { refreshScrollTableFromSwf(false).catch(() => {}); };
    if ($('btnScrollTableReset')) $('btnScrollTableReset').onclick = () => resetScrollTableOverrides();
    const ov = $('customUnlockOverlay');
    if (ov) ov.addEventListener('click', (ev) => { if (ev.target === ov) closeCustomUnlockModal(); });
  }
  // -------------------------------------------------------------------------
  // Pack Planner: base-game card catalog, chance simulation/report, force
  // formation validation, and UI controls. Forcing cards is opt-in (off by
  // default) because it changes stock pack contents.
  // -------------------------------------------------------------------------
  const PACK_ITEM_IDS = ["elFuego","hedgehog","rocketeer","superman","volcano","thunderbird","bigBertha","catapult","orbital","bazooka","steamLauncher","monsterTruck","rcCopter","solar","sonicDrive","torpedo","multiJump","propellerBoost","recurringBoost","rocketBoost","steamBoost","dubstepDrive","balloonBoost","extraFuel","moneyTurbine","negativeMass","potatoStage","spearhead","fuelAdditive","slickSpray"];
  const PACK_OMEGA_IDS = ["omegaBalloon","omegaBoosters","omegaBrick","omegaCoil","omegaRocket","omegaShuttle"];
  const PACK_HIGH_ODDS = {
    0: [],
    1: ["hedgehog","rocketeer","superman","balloonBoost","dubstepDrive","catapult","bazooka"],
    2: ["bigBertha","steamLauncher","propellerBoost","rcCopter","multiJump","steamBoost","slickSpray"],
    3: ["monsterTruck","rocketBoost","potatoStage","extraFuel","torpedo","recurringBoost","thunderbird","fuelAdditive"],
    4: ["elFuego","volcano","orbital","solar","negativeMass","sonicDrive","moneyTurbine","spearhead"],
  };
  const PACK_BP_VALUES = [10,25,50,100,150,250,500];
  const PACK_BP_THRESHOLDS = [0, Math.sqrt(10 * 25), Math.sqrt(25 * 50), Math.sqrt(50 * 100), Math.sqrt(100 * 150), Math.sqrt(150 * 250), Math.sqrt(250 * 500)];
  const PACK_FORCE_STORAGE_KEY = 'ltf3_tas_pack_force_v1';
  const PACK_OMEGA_NAMES = { omegaBalloon:'Omega Balloon', omegaBoosters:'Omega Boosters', omegaBrick:'Omega Brick', omegaCoil:'Omega Coil', omegaRocket:'Omega Rocket', omegaShuttle:'Omega Shuttle' };
  const PACK_CONSUMABLE_NAMES = { consumable1:'Earninator', consumable2:'Floatifier', consumable3:'Speedifier', consumable4:'Smashifier' };
  const PACK_RP_VALUES = { rp1:5, rp2:10, rp3:15, rp4:25, rp5:50 };
  const PACK_CARD_CATALOG = [];
  const PACK_CARD_BY_ID = {};
  function packCardCategory(id) {
    if (PACK_ITEM_IDS.indexOf(id) >= 0) return 'item';
    if (PACK_OMEGA_IDS.indexOf(id) >= 0) return 'omega';
    if (/^bp[0-6]$/.test(id)) return 'bp';
    if (/^consumable[1-4]$/.test(id)) return 'consumable';
    if (/^rp[1-5]$/.test(id)) return 'rp';
    return '';
  }
  function buildPackCardCatalog() {
    for (const id of PACK_ITEM_IDS) {
      const shop = SHOP_ITEM_BY_ID[id];
      const high = [1,2,3,4].filter(p => PACK_HIGH_ODDS[p].indexOf(id) >= 0);
      PACK_CARD_CATALOG.push({
        id, name: (shop && shop.name) || id, cat: 'item', catLabel: 'Item card',
        rule: high.length ? ('Item unlock · high-odds 8x in Pack ' + high.join(', ')) : 'Item unlock · standard 1x weight in all packs',
        effect: 'Permanently unlocks shop item ' + ((shop && shop.name) || id) + ' (' + id + '). Owned items are removed from future card pools; at most one copy per pack.',
        highPacks: high,
      });
    }
    for (const id of PACK_OMEGA_IDS) {
      const nm = PACK_OMEGA_NAMES[id] || id;
      PACK_CARD_CATALOG.push({
        id, name: nm + ' fragment', cat: 'omega', catLabel: 'Omega fragment',
        rule: 'Omega fragment · unique per pack · max 2 (<12 cards) or 3 (12-card pack)',
        effect: 'One of 3 fragments needed to unlock ' + nm + ' (' + id + '). Max 2 per pack below 12 cards, 3 in a 12-card pack; unlocked omegas leave the pool.',
        highPacks: [],
      });
    }
    for (let i = 0; i < PACK_BP_VALUES.length; i++) {
      const id = 'bp' + i;
      PACK_CARD_CATALOG.push({
        id, name: PACK_BP_VALUES[i] + ' Bonus Points', cat: 'bp', catLabel: 'Bonus Points',
        rule: 'BP budget roll · duplicates allowed',
        effect: 'Adds ' + PACK_BP_VALUES[i] + ' Bonus Points. Base budget mode rolls BP values around the pack BP budget; duplicates are possible.',
        highPacks: [],
      });
    }
    for (const id of Object.keys(PACK_CONSUMABLE_NAMES)) {
      PACK_CARD_CATALOG.push({
        id, name: PACK_CONSUMABLE_NAMES[id] + ' (Consumable)', cat: 'consumable', catLabel: 'Consumable',
        rule: 'Consumable slot · 25% each of 4 · duplicates allowed',
        effect: 'Adds 1 ' + PACK_CONSUMABLE_NAMES[id] + ' consumable. Each consumable slot picks one of the four consumables with 25% probability.',
        highPacks: [],
      });
    }
    for (const id of Object.keys(PACK_RP_VALUES)) {
      PACK_CARD_CATALOG.push({
        id, name: PACK_RP_VALUES[id] + ' Sardines (' + id + ')', cat: 'rp', catLabel: 'Steam RP card',
        rule: 'Steam login only · hours-since-last-RP odds · duplicates possible',
        effect: 'Adds ' + PACK_RP_VALUES[id] + ' Sardines. Base game only rolls RP cards when logged into Steam; odds depend on hours since last RP card.',
        highPacks: [],
      });
    }
    for (const c of PACK_CARD_CATALOG) PACK_CARD_BY_ID[c.id] = c;
  }
  buildPackCardCatalog();

  let packForceState = { enabled: false, pack: 1, count: 5, forced: [] };
  let packForceLoaded = false;
  let lastPackForceSpecSent = null;
  // True after a non-immediate planner open pack leaves a finished card screen
  // awaiting Continue; a following open pack line must auto-continue that pack
  // (so it cannot skip the initial TAS_pack("state") probe).
  let packScreenAwaitingContinue = false;
  let packOddsTimer = 0;
  let packOddsCache = { key: '', odds: null, stats: null };

  function packClampInt(v, lo, hi, dflt) {
    const n = Number(v);
    if (!Number.isFinite(n)) return dflt;
    return Math.max(lo, Math.min(hi, Math.trunc(n)));
  }
  const PACK_FINISH_DAY_MAX = 999;
  function getPackFinishDay() {
    const el = $('packFinishDay');
    return packClampInt(el ? el.value : 1, 1, PACK_FINISH_DAY_MAX, 1);
  }
  function syncPackFinishDayInput() {
    const el = $('packFinishDay');
    if (!el) return 1;
    const day = getPackFinishDay();
    if (String(el.value == null ? '' : el.value).trim() !== String(day)) el.value = String(day);
    return day;
  }
  function packConstrain(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
  function packInterp2(a, b, x0, x1, x, pow) {
    let p = x1 === x0 ? 1 : (x - x0) / (x1 - x0);
    p = Math.max(0, Math.min(1, p));
    return a + (b - a) * Math.pow(p, pow === undefined ? 1 : pow);
  }
  function packRunShareFor(days) {
    if (days <= 10) return packInterp2(0.25, 1, 2, 10, days, 1);
    return packInterp2(1, 3.5, 10, 100, days, 0.8);
  }
  function packClosestBpCard(value, maxValue) {
    if (value <= 0) return 0;
    let best = 0;
    for (let i = 1; i < PACK_BP_VALUES.length; i++) {
      if (PACK_BP_VALUES[i] > maxValue) break;
      if (Math.abs(Math.log(PACK_BP_VALUES[i] / value)) < Math.abs(Math.log(PACK_BP_VALUES[best] / value))) best = i;
    }
    return best;
  }
  function packMulberry32(seed) {
    let a = seed >>> 0;
    return function() {
      a = (a + 0x6D2B79F5) >>> 0;
      let t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  function packSlotLabel(p) {
    const n = Number(p);
    if (n === 0) return 'Mission pack (single pack, opens via slot 1)';
    if (n === 1) return 'Pack 1 (leftmost)';
    if (n === 4) return 'Pack 4 (rightmost)';
    return 'Pack ' + String(n || '?');
  }
  function packBudgetRangeForCount(n, day) {
    const rs0 = packRunShareFor(day);
    const rsMin = rs0 * 0.9;
    const rsMax = (rs0 + 0.35) * 1.1;
    const lift = 0.3 * packInterp2(1, 0, 2, 10, day, 1);
    const scale = 200 * Math.pow(n, 0.6);
    return [scale * (rsMin + lift), scale * (rsMax + lift)];
  }
  function packBpSingleBudgetFeasible(j, bmin, bmax) {
    for (let k = 0; k <= 6; k++) {
      const loB = k === 0 ? 0 : PACK_BP_VALUES[k] / 1.25;
      const hiB = k === 6 ? Infinity : PACK_BP_VALUES[k + 1] / 1.25;
      let bLo = Math.max(bmin, loB), bHi = Math.min(bmax, hiB);
      if (!(bLo <= bHi)) continue;
      if (j > k) continue;
      let lo, hi;
      if (k === 0) { lo = 0; hi = Infinity; }
      else if (j === 0) { lo = 0; hi = PACK_BP_THRESHOLDS[1]; }
      else if (j < k) { lo = PACK_BP_THRESHOLDS[j]; hi = PACK_BP_THRESHOLDS[j + 1]; }
      else { lo = PACK_BP_THRESHOLDS[j]; hi = Infinity; }
      if (lo > 0) bLo = Math.max(bLo, lo / 1.45);
      if (isFinite(hi)) bHi = Math.min(bHi, hi / 0.55);
      if (bLo <= bHi) return true;
    }
    return false;
  }
  function packBpFirstRollRegion(j, k) {
    if (k < 3) {
      if (j > k) return null;
      if (k === 0) return [0, Infinity];
      if (j === 0) return [0, PACK_BP_THRESHOLDS[1]];
      if (j < k) return [PACK_BP_THRESHOLDS[j], PACK_BP_THRESHOLDS[j + 1]];
      return [PACK_BP_THRESHOLDS[j], Infinity];
    }
    if (j < 3 || j > k) return null;
    if (j === 3) return [0, k === 3 ? Infinity : PACK_BP_THRESHOLDS[4]];
    if (j < k) return [PACK_BP_THRESHOLDS[j], PACK_BP_THRESHOLDS[j + 1]];
    return [PACK_BP_THRESHOLDS[j], Infinity];
  }
  function packBpIntersectZ(zLo, zHi, reg, loc4b) {
    if (!reg) return null;
    const lo = reg[0], hi = reg[1];
    let a = zLo, b = zHi;
    if (lo > 0) a = Math.max(a, lo * loc4b / 1.25);
    if (isFinite(hi)) b = Math.min(b, hi * loc4b / 0.8);
    if (a > b) return null;
    return [a, b];
  }
  function packBpZBudgetFeasible(bLo, bHi, zLo, zHi, hasZ) {
    if (!(bLo <= bHi)) return false;
    if (!hasZ) return true;
    if (!(zLo <= zHi)) return false;
    if (zLo > 0.45 * bHi + 1e-9) return false;
    if (isFinite(zHi) && zHi < 0.2 * bLo - 1e-9) return false;
    return true;
  }
  const packBpBudgetFeasCache = new Map();
  function packBpBudgetFormationFeasible(n, day, forcedCounts) {
    const forcedTotal = forcedCounts.reduce((a, b) => a + b, 0);
    if (forcedTotal === 0) return true;
    if (forcedTotal > n) return false;
    const cacheKey = n + '|' + day + '|' + forcedCounts.join(',');
    if (packBpBudgetFeasCache.has(cacheKey)) return packBpBudgetFeasCache.get(cacheKey);
    const result = (() => {
      const range = packBudgetRangeForCount(n, day);
      const Bmin = range[0], Bmax = range[1];
      if (n === 1) {
        for (let j = 0; j < 7; j++) {
          if (forcedCounts[j] > 0) return forcedCounts[j] <= 1 && packBpSingleBudgetFeasible(j, Bmin, Bmax);
        }
        return true;
      }
      const branchesLoc4b = n >= 4 ? [1, 2] : [1];
      const loc7Threshold = PACK_BP_VALUES[6] + PACK_BP_VALUES[0] * (n - 1);
      const canLoc7 = Bmax >= loc7Threshold;
      const segs = [];
      for (let k = 0; k <= 6; k++) {
        const loB = k === 0 ? 0 : PACK_BP_VALUES[k] / 0.6;
        const hiB = k === 6 ? Infinity : PACK_BP_VALUES[k + 1] / 0.6;
        segs.push({ k, loB, hiB });
      }
      const normalRegion = (j) => [j === 0 ? 0 : PACK_BP_THRESHOLDS[j], j === 6 ? Infinity : PACK_BP_THRESHOLDS[j + 1]];
      function elseCanDirect(j, s, rem, bHi) {
        if (j === 0) return true;
        return s + PACK_BP_THRESHOLDS[j] * rem / 1.45 <= bHi + 1e-9;
      }
      function futureCanProduce(branch, seg, nextI, s, bLo, bHi, zLo, zHi, targetJ) {
        for (let p = nextI; p < n; p++) {
          if (branch.loc7 && p === 0) {
            if (targetJ === 6) return true;
            continue;
          }
          if (!branch.loc7 && p < branch.loc4b) {
            const reg = packBpFirstRollRegion(targetJ, seg.k);
            const zr = packBpIntersectZ(zLo, zHi, reg, branch.loc4b);
            if (zr && zr[0] <= 0.45 * bHi + 1e-9 && (!isFinite(zr[1]) || zr[1] >= 0.2 * bLo - 1e-9)) return true;
            continue;
          }
          if (elseCanDirect(targetJ, s, n - p, bHi)) return true;
        }
        const last = n - 1;
        if (last >= nextI) {
          const raws = [];
          if (targetJ < 6) raws.push(targetJ + 1);
          if (targetJ === 1) raws.push(0);
          for (const a of raws) {
            if (branch.loc7 && last === 0) {
              if (a === 6) return true;
              continue;
            }
            if (!branch.loc7 && last < branch.loc4b) {
              const reg = packBpFirstRollRegion(a, seg.k);
              const zr = packBpIntersectZ(zLo, zHi, reg, branch.loc4b);
              if (zr && zr[0] <= 0.45 * bHi + 1e-9 && (!isFinite(zr[1]) || zr[1] >= 0.2 * bLo - 1e-9)) return true;
              continue;
            }
            if (elseCanDirect(a, s, 1, bHi)) return true;
          }
        }
        return false;
      }
      function dfs(branch, seg, i, s, bLo, bHi, zLo, zHi, counts) {
        if (!packBpZBudgetFeasible(bLo, bHi, zLo, zHi, branch.hasFirst)) return false;
        if (i === n) {
          let equalIdx = -1;
          for (let j = 0; j < 7; j++) if (counts[j] === n) { equalIdx = j; break; }
          const fin = counts.slice();
          if (equalIdx >= 0) { fin[equalIdx]--; fin[equalIdx > 0 ? equalIdx - 1 : 1]++; }
          for (let j = 0; j < 7; j++) if (fin[j] < forcedCounts[j]) return false;
          return true;
        }
        const remaining = n - i;
        let totalMissing = 0, missingExcludingAdjust = 0;
        for (let q = 0; q < 7; q++) {
          const miss = Math.max(0, forcedCounts[q] - counts[q]);
          totalMissing += miss;
          const adjCan = q <= 5 ? 1 : 0;
          missingExcludingAdjust += Math.max(0, miss - adjCan);
        }
        if (totalMissing > remaining + 1 || missingExcludingAdjust > remaining) return false;
        for (let j = 0; j < 7; j++) {
          if (forcedCounts[j] - counts[j] > 0 && !futureCanProduce(branch, seg, i, s, bLo, bHi, zLo, zHi, j)) return false;
        }
        let cands = [];
        if (branch.loc7 && i === 0) {
          cands = [6];
        } else if (!branch.loc7 && i < branch.loc4b) {
          for (let j = 0; j < 7; j++) if (packBpFirstRollRegion(j, seg.k)) cands.push(j);
        } else {
          cands = [0, 1, 2, 3, 4, 5, 6];
        }
        cands.sort((a, b) => ((forcedCounts[b] - counts[b]) > 0 ? 1 : 0) - ((forcedCounts[a] - counts[a]) > 0 ? 1 : 0));
        for (const j of cands) {
          let nbLo = bLo, nbHi = bHi, nzLo = zLo, nzHi = zHi;
          if (!branch.loc7 && i < branch.loc4b) {
            const res = packBpIntersectZ(zLo, zHi, packBpFirstRollRegion(j, seg.k), branch.loc4b);
            if (!res) continue;
            nzLo = res[0]; nzHi = res[1];
          } else {
            const rem = n - i;
            const reg = normalRegion(j);
            const lo = reg[0], hi = reg[1];
            if (lo > 0) nbLo = Math.max(nbLo, s + lo * rem / 1.45);
            if (isFinite(hi)) nbHi = Math.min(nbHi, s + hi * rem / 0.55);
            if (!(nbLo <= nbHi)) continue;
          }
          counts[j]++;
          if (dfs(branch, seg, i + 1, s + PACK_BP_VALUES[j], nbLo, nbHi, nzLo, nzHi, counts)) { counts[j]--; return true; }
          counts[j]--;
        }
        return false;
      }
      if (canLoc7) {
        const br = { loc4b: 1, loc7: true, hasFirst: false };
        const bLo = Math.max(Bmin, loc7Threshold), bHi = Bmax;
        if (bLo <= bHi) {
          const counts = [0, 0, 0, 0, 0, 0, 0];
          counts[6]++;
          if (dfs(br, { k: 0 }, 1, PACK_BP_VALUES[6], bLo, bHi, 0, Infinity, counts)) return true;
        }
      }
      for (const loc4b of branchesLoc4b) {
        const br = { loc4b, loc7: false, hasFirst: true };
        for (const seg of segs) {
          const bLo = Math.max(Bmin, seg.loB);
          const bHi = Math.min(Bmax, seg.hiB);
          if (!(bLo <= bHi)) continue;
          if (dfs(br, seg, 0, 0, bLo, bHi, 0, Infinity, [0, 0, 0, 0, 0, 0, 0])) return true;
        }
      }
      return false;
    })();
    packBpBudgetFeasCache.set(cacheKey, result);
    return result;
  }
  function packBpForcedSummary(counts) {
    const parts = [];
    for (let i = 0; i < 7; i++) if (counts[i] > 0) parts.push(counts[i] + 'x ' + PACK_BP_VALUES[i] + ' BP (bp' + i + ')');
    return parts.join(', ');
  }
  function packOwnedByTable(id) {
    return !!(customUnlockSettings && customUnlockSettings[id]);
  }
  function packUnownedListsForTable() {
    return {
      unownedItems: PACK_ITEM_IDS.filter(id => !packOwnedByTable(id)),
      unownedOmegas: PACK_OMEGA_IDS.filter(id => !packOwnedByTable(id)),
    };
  }
  function loadPackForceState() {
    const st = { enabled: false, pack: 1, count: 5, forced: [] };
    try {
      const raw = localStorage.getItem(PACK_FORCE_STORAGE_KEY);
      if (raw) {
        const obj = JSON.parse(raw);
        if (obj && typeof obj === 'object') {
          st.enabled = !!obj.enabled;
          st.pack = packClampInt(obj.pack, 0, 4, 1);
          st.count = packClampInt(obj.count, 1, 12, 5);
          if (Array.isArray(obj.forced)) {
            for (let i = 0; i < st.count; i++) {
              const v = obj.forced[i] == null ? '' : String(obj.forced[i]).trim();
              st.forced.push(v && v !== 'auto' && PACK_CARD_BY_ID[v] ? v : '');
            }
          }
        }
      }
    } catch (_) {}
    while (st.forced.length < st.count) st.forced.push('');
    if (st.forced.length > st.count) st.forced.length = st.count;
    packForceState = st;
    packForceLoaded = true;
    return st;
  }
  function savePackForceState() {
    try { localStorage.setItem(PACK_FORCE_STORAGE_KEY, JSON.stringify(packForceState)); } catch (_) {}
  }
  function packForceSpecString(st, enabledOverride) {
    const en = enabledOverride === undefined ? !!st.enabled : !!enabledOverride;
    const arr = [];
    for (let i = 0; i < st.count; i++) arr.push(String((st.forced && st.forced[i]) || '').trim());
    return (en ? '1' : '0') + ';' + String(st.pack) + ';' + String(st.count) + ';' + arr.join(',');
  }
  function validatePackForceFormation(st) {
    const state = st || packForceState;
    const count = packClampInt(state.count, 1, 12, 5);
    const forced = [];
    for (let i = 0; i < count; i++) {
      const raw = String((state.forced && state.forced[i]) || '').trim();
      forced.push(raw === 'auto' ? '' : raw);
    }
    const un = packUnownedListsForTable();
    const unownedItems = un.unownedItems;
    const unownedOmegas = un.unownedOmegas;
    const itemsLeft = unownedItems.length;
    const omegasLeft = unownedOmegas.length;
    const forcedItemIds = {};
    const forcedOmegaIds = {};
    const forcedBpCounts = [0, 0, 0, 0, 0, 0, 0];
    const currentFinishDay = getPackFinishDay();
    const dayOverride = state && state.day !== undefined ? state.day : (state && state.finishDay !== undefined ? state.finishDay : undefined);
    const day = dayOverride === undefined ? currentFinishDay : packClampInt(dayOverride, 1, PACK_FINISH_DAY_MAX, currentFinishDay);
    let fI = 0, fO = 0, fB = 0, fC = 0, fR = 0;
    for (let i = 0; i < count; i++) {
      const cid = forced[i];
      if (!cid) continue;
      if (PACK_ITEM_IDS.indexOf(cid) >= 0) {
        if (unownedItems.indexOf(cid) < 0) return { ok: false, msg: 'Item is already owned: ' + cid, forcedCount: 0 };
        if (forcedItemIds[cid]) return { ok: false, msg: 'Duplicate item card in one pack: ' + cid + ' (base game picks unique item cards per pack)', forcedCount: 0 };
        forcedItemIds[cid] = true; fI++;
      } else if (PACK_OMEGA_IDS.indexOf(cid) >= 0) {
        if (unownedOmegas.indexOf(cid) < 0) return { ok: false, msg: 'Omega item is already unlocked: ' + cid, forcedCount: 0 };
        if (forcedOmegaIds[cid]) return { ok: false, msg: 'Duplicate omega fragment in one pack: ' + cid + ' (base game picks unique omega cards per pack)', forcedCount: 0 };
        forcedOmegaIds[cid] = true; fO++;
      } else if (/^bp[0-6]$/.test(cid)) { fB++; forcedBpCounts[Number(cid.charAt(2))]++; }
      else if (/^consumable[1-4]$/.test(cid)) fC++;
      else if (/^rp[1-5]$/.test(cid)) fR++;
      else return { ok: false, msg: 'Unknown card id: ' + cid, forcedCount: 0 };
    }
    const itemCompBase = packInterp2(0.2, 0.75, 0, 18, itemsLeft, 1);
    let maxIAllowed = 0, minIAllowed = 0;
    if (itemsLeft > 1) {
      maxIAllowed = Math.min(itemsLeft, Math.max(1, Math.round(count * itemCompBase * 1.05)));
      minIAllowed = Math.min(itemsLeft, Math.max(1, Math.round(count * itemCompBase * 0.8)));
    } else if (itemsLeft === 1) {
      maxIAllowed = 1; minIAllowed = 1;
    }
    const capO = Math.min(omegasLeft, count >= 12 ? 3 : 2);
    if (fI > maxIAllowed) return { ok: false, msg: 'Too many item cards forced (' + fI + ') for ' + count + '-card pack; base game max is ' + maxIAllowed + ' with ' + itemsLeft + ' unowned item(s)' };
    if (fO > capO) return { ok: false, msg: 'Too many omega fragment cards forced (' + fO + ') for ' + count + '-card pack; base game max is ' + capO };
    if (fC > Math.min(2, count)) return { ok: false, msg: 'Too many consumable cards forced (' + fC + '); base game max is 2' };
    if (fR > Math.min(2, count)) return { ok: false, msg: 'Too many RP cards forced (' + fR + '); base game max is 2' };
    if (fI + fO + fB + fC + fR > count) return { ok: false, msg: 'Too many forced cards' };
    const bpBase = packInterp2(0.5, 0.2, 0, 18, itemsLeft, 1);
    let b0Min = Math.max(1, Math.round(count * bpBase * 0.7));
    let b0Max = Math.max(1, Math.round(count * bpBase * 1.1));
    if (b0Min > b0Max) b0Min = b0Max;
    let feasible = false;
    const budgetFailedCbs = new Set();
    const bpBudgetOkCache = new Map();
    const bpBudgetOkFor = (cB) => {
      if (fB <= 0) return true;
      if (!bpBudgetOkCache.has(cB)) bpBudgetOkCache.set(cB, packBpBudgetFormationFeasible(cB, day, forcedBpCounts));
      return bpBudgetOkCache.get(cB);
    };
    for (let cI = fI; cI <= count && cI <= itemsLeft && !feasible; cI++) {
      if (itemsLeft <= 0 && cI !== 0) continue;
      if (itemsLeft > 0 && (cI < minIAllowed || cI > maxIAllowed)) continue;
      for (let cO = fO; cO <= Math.min(omegasLeft, count >= 12 ? 3 : 2) && cO <= count && !feasible; cO++) {
        for (let cC = fC; cC <= Math.min(2, count) && !feasible; cC++) {
          for (let cR = fR; cR <= Math.min(2, count) && !feasible; cR++) {
            const cB = count - cI - cO - cC - cR;
            if (cB < fB || cB < 0) continue;
            for (let b0 = b0Min; b0 <= b0Max && !feasible; b0++) {
              if (b0 > cB) continue;
              const L = count - cI - b0;
              if (L < 0) continue;
              const loc6List = L <= 0 ? [0] : (L === 1 ? [1] : [1, 2]);
              for (const loc6 of loc6List) {
                let oCalc = L - loc6;
                if (oCalc < 0) oCalc = 0;
                const oCapTry = Math.min(omegasLeft, count >= 12 ? 3 : 2);
                if (oCalc > oCapTry) oCalc = oCapTry;
                if (oCalc === cO && cC <= Math.max(0, L - cO)) {
                  if (!bpBudgetOkFor(cB)) { budgetFailedCbs.add(cB); continue; }
                  feasible = true; break;
                }
              }
            }
          }
        }
      }
    }
    if (!feasible) {
      if (fB > 0 && budgetFailedCbs.size > 0) {
        return {
          ok: false,
          msg: 'Forced BP cards are not achievable with the BP budget for a ' + count + '-card pack on finish day ' + day + ' (forced BP: ' + packBpForcedSummary(forcedBpCounts) + '; BP cards in pack: ' + [...budgetFailedCbs].sort((a, b) => a - b).join('/') + '; unowned items=' + itemsLeft + ', unowned omegas=' + omegasLeft + '; raise Finish day or lower the forced BP values)',
          forcedCount: 0,
          finishDay: day,
          forcedBp: forcedBpCounts.slice(),
          budgetFailedBpCounts: [...budgetFailedCbs].sort((a, b) => a - b)
        };
      }
      return { ok: false, msg: 'Forced formation is not achievable in the base game for a ' + count + '-card pack (unowned items=' + itemsLeft + ', unowned omegas=' + omegasLeft + ', forced I/O/B/C/R=' + fI + '/' + fO + '/' + fB + '/' + fC + '/' + fR + ')', finishDay: day, forcedBp: forcedBpCounts.slice() };
    }
    const forcedCount = fI + fO + fB + fC + fR;
    return { ok: true, msg: '', forcedCount, counts: { i: fI, o: fO, b: fB, c: fC, r: fR }, unownedItems: itemsLeft, unownedOmegas: omegasLeft, maxItem: maxIAllowed, minItem: minIAllowed, maxOmega: capO, finishDay: day };
  }
  function packRpWeights(hours) {
    const h = Number(hours);
    if (!(h > 1)) return [7, 6, 3, 0, 0];
    if (h <= 4) return [2, 12, 10, 3, 0];
    if (h <= 8) return [0, 4, 6, 2, 0];
    if (h <= 12) return [0, 1, 4, 5, 1];
    if (h <= 24) return [0, 0, 2, 6, 2];
    if (h <= 48) return [0, 0, 2, 10, 3];
    return [0, 0, 0, 10, 3];
  }
  function packRpBucketLabel(hours) {
    const h = Number(hours);
    if (!(h > 1)) return '<= 1h';
    if (h <= 4) return '> 1h .. <= 4h';
    if (h <= 8) return '> 4h .. <= 8h';
    if (h <= 12) return '> 8h .. <= 12h';
    if (h <= 24) return '> 12h .. <= 24h';
    if (h <= 48) return '> 24h .. <= 48h';
    return '> 48h';
  }
  function packRpBaseOdds(hours, halved) {
    const h = Math.max(0, Number(hours) || 0);
    let odds = packInterp2(0.25, 1.5, 1, 36, h, 0.8, true);
    if (h < 1) odds = 0.05 + 0.2 * Math.max(0, h);
    if (halved) odds *= 0.5;
    return odds;
  }
  function packPickRpCard(hours, rand) {
    const w = packRpWeights(hours);
    let total = 0;
    for (const x of w) total += x;
    if (!(total > 0)) return 'rp3';
    let r = rand() * total;
    for (let i = 0; i < w.length; i++) {
      if (w[i] <= 0) continue;
      if (r < w[i]) return 'rp' + (i + 1);
      r -= w[i];
    }
    for (let i = w.length - 1; i >= 0; i--) if (w[i] > 0) return 'rp' + (i + 1);
    return 'rp3';
  }
  function getPackRpModelConfig() {
    const enabledEl = $('packRpModelEnabled');
    const hoursEl = $('packRpHours');
    const halvedEl = $('packRpHalved');
    const rawH = hoursEl ? Number(hoursEl.value) : 1;
    const hours = Number.isFinite(rawH) ? Math.max(0, Math.min(240, rawH)) : 1;
    return { enabled: !!(enabledEl && enabledEl.checked), hours, halved: !!(halvedEl && halvedEl.checked) };
  }
  function packSimulateOne(ctx, rand) {
    const count = ctx.count;
    const itemsLeft = ctx.unownedItems.length;
    const omegasLeft = ctx.unownedOmegas.length;
    const runShare = (packRunShareFor(ctx.day) + Math.pow(rand(), 3) * 0.35) * (0.9 + rand() * 0.2);
    const itemBase = packInterp2(0.2, 0.75, 0, 18, itemsLeft, 1);
    const itemComp = itemBase * (0.8 + rand() * 0.25);
    let itemCards = Math.round(count * itemComp);
    if (itemsLeft >= 1) itemCards = Math.max(1, itemCards);
    if (itemsLeft <= 0) itemCards = 0;
    const bpBase = packInterp2(0.5, 0.2, 0, 18, itemsLeft, 1);
    const bpComp = bpBase * (0.7 + rand() * 0.4);
    const bpCards = Math.max(1, Math.round(count * bpComp));
    const maxLoc6 = Math.round(0.6 + rand() * 1.1);
    const loc6 = packConstrain(count - itemCards - bpCards, 0, maxLoc6);
    const omegaCap = Math.min(omegasLeft, count >= 12 ? 3 : 2);
    const omegaCards = packConstrain(count - itemCards - bpCards - loc6, 0, omegaCap);
    const minRun = Math.min(2, runShare);
    const loc3 = Math.floor(minRun) + (rand() < minRun - Math.floor(minRun) ? 1 : 0);
    const loc4 = count - itemCards - bpCards - omegaCards;
    const consumableCards = packConstrain(loc3, 0, Math.max(0, loc4));
    const picked = [];
    const availItems = ctx.unownedItems.slice();
    const w = ctx.weightMap;
    for (let i = 0; i < itemCards && availItems.length > 0; i++) {
      let totalW = 0;
      for (const id of availItems) totalW += (w[id] || 1);
      let r = rand() * totalW;
      let chosen = availItems[availItems.length - 1];
      for (let j = 0; j < availItems.length; j++) {
        r -= (w[availItems[j]] || 1);
        if (r <= 0) { chosen = availItems[j]; break; }
      }
      picked.push(chosen);
      availItems.splice(availItems.indexOf(chosen), 1);
    }
    if (ctx.rpModel && ctx.rpModel.enabled) {
      const rpHours = Number(ctx.rpModel.hours);
      let rpOdds = packRpBaseOdds(rpHours, !!ctx.rpModel.halved);
      while (rpOdds > 0) {
        if (rand() <= rpOdds) picked.push(packPickRpCard(rpHours, rand));
        rpOdds -= 1;
      }
    }
    for (let i = 0; i < consumableCards; i++) {
      const r = rand();
      picked.push(r <= 0.25 ? 'consumable1' : (r <= 0.5 ? 'consumable2' : (r <= 0.75 ? 'consumable3' : 'consumable4')));
    }
    const availO = ctx.unownedOmegas.slice();
    for (let i = 0; i < omegaCards && availO.length > 0; i++) {
      const j = Math.floor(rand() * availO.length);
      picked.push(availO.splice(j, 1)[0]);
    }
    const needBp = Math.max(bpCards, count - picked.length);
    if (needBp > 0) {
      const lift = 0.3 * packInterp2(1, 0, 2, 10, ctx.day, 1);
      const budget = 200 * Math.pow(needBp, 0.6) * (runShare + lift);
      if (ctx.onBudget) ctx.onBudget(needBp, budget, runShare, lift);
      if (needBp === 1) {
        picked.push('bp' + packClosestBpCard(budget * (0.55 + rand() * 0.9), budget * 1.25));
      } else {
        let left = budget;
        const loc4b = needBp >= 4 && rand() < 0.5 ? 2 : 1;
        const loc5 = budget * (0.2 + rand() * 0.25);
        const arr = [];
        const loc7 = budget >= PACK_BP_VALUES[6] + PACK_BP_VALUES[0] * (needBp - 1) && rand() < 0.06;
        for (let i = 0; i < needBp; i++) {
          let idx = 0;
          if (loc7 && i === 0) idx = 6;
          else if (!loc7 && i < loc4b) {
            idx = packClosestBpCard(loc5 / loc4b * (0.8 + rand() * 0.45), budget * 0.6);
            if (PACK_BP_VALUES[3] <= budget * 0.6) idx = Math.max(idx, 3);
          } else {
            idx = packClosestBpCard(left / (needBp - i) * (0.55 + rand() * 0.9), Number.MAX_VALUE);
          }
          arr.push(idx);
          left -= PACK_BP_VALUES[idx];
        }
        let allSame = true;
        for (let i = 1; i < arr.length; i++) if (arr[i] !== arr[0]) { allSame = false; break; }
        if (allSame) arr[needBp - 1] += arr[needBp - 1] > 0 ? -1 : 1;
        for (const idx of arr) picked.push('bp' + idx);
      }
    }
    if (picked.length > count) {
      for (let i = 0; i < count; i++) {
        const j = i + Math.floor(rand() * (picked.length - i));
        const tmp = picked[i]; picked[i] = picked[j]; picked[j] = tmp;
      }
      return picked.slice(0, count);
    }
    return picked;
  }
  function computePackOdds(count, opts) {
    const days = packClampInt(opts && opts.day, 1, 999, 1);
    const rmIn = opts && opts.rpModel;
    const rpModel = { enabled: !!(rmIn && rmIn.enabled), hours: Math.max(0, Number(rmIn && rmIn.hours) || 0), halved: !!(rmIn && rmIn.halved) };
    const un = packUnownedListsForTable();
    const key = count + '|' + days + '|' + un.unownedItems.join(',') + '|' + un.unownedOmegas.join(',') + '|rp:' + (rpModel.enabled ? (rpModel.hours + ':' + (rpModel.halved ? '1' : '0')) : 'off');
    if (packOddsCache.key === key && packOddsCache.odds) return packOddsCache.odds;
    const trials = 4000;
    const odds = {};
    for (const c of PACK_CARD_CATALOG) odds[c.id] = { 0: 0, 1: 0, 2: 0, 3: 0, 4: 0, hits: 0 };
    const stats = { needBpCounts: {}, total: 0 };
    for (let pack = 0; pack <= 4; pack++) {
      const weightMap = {};
      for (const id of un.unownedItems) weightMap[id] = 1;
      for (const id of PACK_HIGH_ODDS[pack]) if (weightMap[id] !== undefined) weightMap[id] = 8;
      const ctx = {
        count, day: days, unownedItems: un.unownedItems, unownedOmegas: un.unownedOmegas, weightMap, rpModel,
        onBudget: (needBp) => { stats.needBpCounts[needBp] = (stats.needBpCounts[needBp] || 0) + 1; stats.total++; }
      };
      let hash = 2166136261 ^ (pack * 2654435761) ^ (count * 374761393) ^ (days * 668265263);
      for (const s of un.unownedItems) hash = Math.imul(hash ^ s.charCodeAt(0), 16777619);
      for (const s of un.unownedOmegas) hash = Math.imul(hash ^ s.charCodeAt(0), 16777619);
      if (rpModel.enabled) hash ^= Math.imul(Math.round(rpModel.hours * 100) + 101, 2654435761) ^ (rpModel.halved ? 0x9E3779B9 : 0);
      const rand = packMulberry32(hash >>> 0);
      const seenHit = {};
      for (let t = 0; t < trials; t++) {
        const cards = packSimulateOne(ctx, rand);
        const seen = {};
        for (const id of cards) {
          if (!seen[id]) { seen[id] = true; seenHit[id] = (seenHit[id] || 0) + 1; }
        }
      }
      for (const id of Object.keys(seenHit)) {
        if (odds[id]) { odds[id][pack] = (seenHit[id] / trials) * 100; odds[id].hits += seenHit[id]; }
      }
    }
    packOddsCache = { key, odds, fields: opts || {}, rpModel, stats };
    return odds;
  }
  function packBudgetInfoFor(count, day, rpModel) {
    const stats = packOddsCache.stats;
    const nums = [];
    if (stats && stats.needBpCounts) {
      for (const k of Object.keys(stats.needBpCounts)) {
        if (stats.needBpCounts[k] > 0) nums.push(Number(k));
      }
    }
    nums.sort((a, b) => a - b);
    if (!nums.length) return null;
    const rs0 = packRunShareFor(day);
    const rsMin = rs0 * 0.9;
    const rsMax = (rs0 + 0.35) * 1.1;
    const lift = 0.3 * packInterp2(1, 0, 2, 10, day, 1);
    const ranges = nums.map(n => {
      const scale = 200 * Math.pow(n, 0.6);
      return { cards: n, minBudget: scale * (rsMin + lift), maxBudget: scale * (rsMax + lift) };
    });
    return {
      count, finishDay: day, rpModel,
      needBpValues: nums, minNeedBp: nums[0], maxNeedBp: nums[nums.length - 1],
      runShareMin: rsMin, runShareMax: rsMax, lift, budgetsByNeedBp: ranges
    };
  }
  function renderPackBpBudgetInfo(count, day, rpModel) {
    const el = $('packBpBudgetInfo');
    if (!el) return;
    const info = packBudgetInfoFor(count, day, rpModel);
    if (!info) { el.textContent = ''; return; }
    const fmt = (v) => v >= 100 ? v.toFixed(0) : v.toFixed(1);
    const lines = [];
    lines.push('BP budget (finish day ' + info.finishDay + '): runShare ' + info.runShareMin.toFixed(3) + '–' + info.runShareMax.toFixed(3) + ', lift ' + info.lift.toFixed(3) + '.');
    lines.push('Pack BP cards: needs at least ' + info.minNeedBp + '; can support up to ' + info.maxNeedBp + '.');
    lines.push('Budget by BP card count: ' + info.budgetsByNeedBp.map(r => r.cards + ' → ' + fmt(r.minBudget) + '–' + fmt(r.maxBudget) + ' BP').join(' · ') + '.');
    el.textContent = lines.join('\n');
  }
  function packChanceCellText(cardId, pack, odds, rpEnabled) {
    const c = PACK_CARD_BY_ID[cardId];
    if (!c) return '-';
    if (c.cat === 'rp' && !rpEnabled) return 'Steam only';
    const v = odds && odds[cardId] ? Number(odds[cardId][pack]) : 0;
    if (!Number.isFinite(v) || v <= 0) return '0%';
    if (v < 0.1) return '<0.1%';
    return (v < 10 ? v.toFixed(1) : v.toFixed(0)) + '%';
  }
  function packForceSlotOptionsHtml(selected, includeAuto) {
    let html = includeAuto ? '<option value="">Auto (base random)</option>' : '';
    const groups = [
      ['item', 'Item cards (unlock shop items; unique per pack)'],
      ['omega', 'Omega fragments (unique per pack; max 2 or 3)'],
      ['bp', 'Bonus Points cards (duplicates allowed)'],
      ['consumable', 'Consumable cards (duplicates allowed)'],
      ['rp', 'Steam RP cards (duplicates allowed; Steam login in base game)'],
    ];
    for (const [cat, label] of groups) {
      html += '<optgroup label="' + label + '">';
      for (const c of PACK_CARD_CATALOG) {
        if (c.cat !== cat) continue;
        const sel = selected === c.id ? ' selected' : '';
        html += '<option value="' + c.id + '"' + sel + '>' + c.name + ' (' + c.id + ')</option>';
      }
      html += '</optgroup>';
    }
    return html;
  }
  function buildPackChanceTable() {
    const tbody = $('packChanceBody');
    if (!tbody) return;
    tbody.innerHTML = '';
    for (const c of PACK_CARD_CATALOG) {
      const tr = document.createElement('tr');
      tr.dataset.packCard = c.id;
      tr.title = c.effect;
      const tdCard = document.createElement('td');
      tdCard.textContent = c.name;
      const idSpan = document.createElement('span'); idSpan.className = 'item-id'; idSpan.textContent = ' (' + c.id + ')'; tdCard.appendChild(idSpan);
      tr.appendChild(tdCard);
      const tdCat = document.createElement('td');
      tdCat.textContent = c.catLabel;
      tr.appendChild(tdCat);
      const tdRule = document.createElement('td');
      tdRule.textContent = c.rule;
      tr.appendChild(tdRule);
      for (let p = 0; p <= 4; p++) {
        const td = document.createElement('td');
        td.className = 'num';
        td.dataset.packChance = c.id + ':' + p;
        td.textContent = '…';
        tr.appendChild(td);
      }
      const tdForce = document.createElement('td');
      const sel = document.createElement('select');
      sel.dataset.packForceCard = c.id;
      sel.title = 'Force this card into one slot of the selected Pack Planner pack';
      sel.addEventListener('change', () => {
        const slotNum = sel.value === '' ? 0 : Number(sel.value);
        for (let i = 0; i < packForceState.forced.length; i++) {
          if (packForceState.forced[i] === c.id) packForceState.forced[i] = '';
        }
        if (slotNum >= 1 && slotNum <= packForceState.count) packForceState.forced[slotNum - 1] = c.id;
        packForceStateChanged(true);
      });
      tdForce.appendChild(sel);
      tr.appendChild(tdForce);
      tbody.appendChild(tr);
    }
    syncPackForceControls();
  }
  function refreshPackOddsTable() {
    if (packOddsTimer) { clearTimeout(packOddsTimer); packOddsTimer = 0; }
    const tbody = $('packChanceBody');
    if (!tbody) return;
    if (!tbody.children.length) buildPackChanceTable();
    if (!packForceLoaded) loadPackForceState();
    if (!customUnlockSettings) loadCustomUnlockSettings();
    const count = packClampInt(packForceState.count, 1, 12, 5);
    const day = getPackFinishDay();
    const rpModel = getPackRpModelConfig();
    const odds = computePackOdds(count, { day, rpModel });
    for (const c of PACK_CARD_CATALOG) {
      for (let p = 0; p <= 4; p++) {
        const td = tbody.querySelector('td[data-pack-chance="' + c.id + ':' + p + '"]');
        if (td) td.textContent = packChanceCellText(c.id, p, odds, rpModel.enabled);
      }
    }
    const rpInfo = $('packRpModelInfo');
    if (rpInfo) {
      if (rpModel.enabled) {
        const w = packRpWeights(rpModel.hours);
        const base = packRpBaseOdds(rpModel.hours, rpModel.halved);
        const firstChance = base >= 1 ? '100%' : ((base * 100).toFixed(1) + '%');
        rpInfo.textContent = 'Steam RP model ON: effective hours=' + (Math.round(rpModel.hours * 100) / 100) + ' (' + packRpBucketLabel(rpModel.hours) + ' bucket), rpOdds=' + (Math.round(base * 1000) / 1000) + (rpModel.halved ? ' (x0.5)' : '') + ', first-roll chance=' + firstChance + ', weights rp1..rp5=' + w.join('/') + '.';
      } else {
        rpInfo.textContent = 'Steam RP model off: non-Steam browser shows RP cards as Steam only.';
      }
    }
    const note = $('packOddsNote');
    if (note) note.textContent = 'Estimated chance per pack for a ' + count + '-card pack, using the current Shop Scroll Table Unlocked checkboxes, day ' + day + ' runShare (Pack Planner finish day; higher values model a pack earned later in the run), default beta balance and ' + (rpModel.enabled ? ('Steam RP model ON (effective hours=' + (Math.round(rpModel.hours * 100) / 100) + ', bucket ' + packRpBucketLabel(rpModel.hours) + (rpModel.halved ? ', odds x0.5' : '') + '); RP cards are rolled with the base pickRpCards probabilities and can take/displace pack slots)') : 'non-Steam browser (RP cards are Steam-only in base game; enable Model Steam RP odds above for conditional chances)') + '. 4,000 deterministic pack rolls per column (+/-~1%).';
    try { renderPackBpBudgetInfo(count, day, rpModel); } catch (_) {}
    syncPackForceControls();
  }
  function schedulePackOddsRefresh() {
    if (packOddsTimer) return;
    packOddsTimer = setTimeout(() => { packOddsTimer = 0; try { refreshPackOddsTable(); } catch (_) {} }, 180);
  }
  function packForceSummary(st) {
    const s = st || packForceState;
    const parts = [];
    for (let i = 0; i < s.count; i++) {
      const id = String((s.forced && s.forced[i]) || '').trim();
      if (id) parts.push('slot' + (i + 1) + '=' + id);
    }
    return packSlotLabel(s.pack) + ', ' + s.count + ' card(s)' + (parts.length ? ', forced: ' + parts.join(' ') : ', no forced slots');
  }
  function updatePackForceStatus(validation, errMsg) {
    const st = packForceState;
    const v = validation || validatePackForceFormation(st);
    const statusEl = $('packForceStatus');
    if (statusEl) {
      statusEl.textContent = st.enabled
        ? ('force: ON · ' + packForceSummary(st) + (v.ok ? '' : ' · INVALID'))
        : 'force: off (stock packs)';
    }
    const valEl = $('packForceValidation');
    if (valEl) {
      if (errMsg) { valEl.textContent = errMsg; valEl.style.color = '#e0a030'; }
      else if (!st.enabled) {
        const any = (st.forced || []).some(x => x);
        valEl.textContent = any ? ('Force is off; formation is ' + (v.ok ? 'valid' : 'invalid: ' + v.msg) + '. Tick Enable forced cards to apply it.') : 'Force is off; packs use stock base-game rolls.';
        valEl.style.color = v.ok ? 'var(--muted)' : '#e0a030';
      } else if (v.ok) {
        valEl.textContent = 'Formation OK: base game can produce this (' + packForceSummary(st) + ').';
        valEl.style.color = '#7CFC90';
      } else {
        valEl.textContent = 'Invalid formation: ' + v.msg;
        valEl.style.color = '#ff7a7a';
      }
    }
    const warn = $('packForceWarning');
    if (warn) warn.hidden = !st.enabled;
  }
  function syncPackForceControls() {
    const st = packForceState;
    const count = packClampInt(st.count, 1, 12, 5);
    const slotHost = $('packForceSlots');
    if (slotHost) {
      const sig = String(count) + ':' + (st.forced || []).slice(0, count).join(',');
      if (slotHost.dataset.sig !== sig) {
        slotHost.dataset.sig = sig;
        slotHost.innerHTML = '';
        for (let i = 0; i < count; i++) {
          const lab = document.createElement('label');
          lab.textContent = 'Slot ' + (i + 1) + ' ';
          const sel = document.createElement('select');
          sel.dataset.packForceSlot = String(i);
          sel.innerHTML = packForceSlotOptionsHtml(String(st.forced[i] || ''), true);
          sel.addEventListener('change', () => {
            packForceState.forced[i] = sel.value || '';
            packForceStateChanged(true);
          });
          lab.appendChild(sel);
          slotHost.appendChild(lab);
        }
      } else {
        for (let i = 0; i < count; i++) {
          const sel = slotHost.querySelector('select[data-pack-force-slot="' + i + '"]');
          if (sel) sel.value = String(st.forced[i] || '');
        }
      }
    }
    const tbody = $('packChanceBody');
    if (tbody) {
      const rows = tbody.querySelectorAll('tr[data-pack-card]');
      for (const tr of rows) {
        const cardId = tr.dataset.packCard;
        const sel = tr.querySelector('select[data-pack-force-card]');
        if (!sel) continue;
        let opts = '<option value="">— not forced</option>';
        for (let i = 0; i < count; i++) opts += '<option value="' + (i + 1) + '">Force in Slot ' + (i + 1) + '</option>';
        sel.innerHTML = opts;
        let cur = '';
        for (let i = 0; i < count; i++) if (String(st.forced[i] || '') === cardId) { cur = String(i + 1); break; }
        sel.value = cur;
      }
    }
    const enabledEl = $('packForceEnabled');
    if (enabledEl && document.activeElement !== enabledEl) enabledEl.checked = !!st.enabled;
    const packEl = $('packForcePack');
    if (packEl && document.activeElement !== packEl) packEl.value = String(st.pack);
    const countEl = $('packForceCount');
    if (countEl && document.activeElement !== countEl) countEl.value = String(count);
  }
  async function applyPackForceConfigToSwf(st, opts) {
    const silent = !!(opts && opts.silent);
    const updateUi = !(opts && opts.updateUi === false);
    const v = validatePackForceFormation(st);
    if (updateUi) updatePackForceStatus(v, '');
    if (!hasBridge()) {
      if (!silent && updateUi) setStatus('Pack Planner force config not applied: bridge not connected');
      return { ok: !st.enabled || v.ok, disabled: !st.enabled || !v.ok, msg: 'Bridge not connected', validation: v };
    }
    const spec = packForceSpecString(st, !!st.enabled && v.ok);
    // Avoid a redundant SWF round-trip when the exact same force spec was
    // already applied (CardOdds static config persists across screens/saves;
    // cache resets on SWF load/native reconnect).
    if (!(opts && opts.force) && lastPackForceSpecSent === spec) {
      return { ok: !st.enabled || v.ok, disabled: !st.enabled || !v.ok, validation: v, fields: { cached: '1' }, raw: 'ok|cached=1' };
    }
    const raw = await tasPackCall('force', spec, '', '');
    const p = parseShopResult(raw);
    if (!p.ok) {
      lastPackForceSpecSent = null;
      const msg = p.msg || raw || 'TAS_pack force bridge unavailable';
      if (updateUi) updatePackForceStatus(v, 'SWF force bridge: ' + msg);
      if (!silent && updateUi) setStatus('Pack Planner force config failed: ' + msg);
      return { ok: false, disabled: true, msg, validation: v };
    }
    lastPackForceSpecSent = spec;
    return { ok: !st.enabled || v.ok, disabled: !st.enabled || !v.ok, validation: v, fields: p.fields, raw };
  }
  async function applyPackForceToSwf(opts) {
    if (!packForceLoaded) loadPackForceState();
    const silent = !!(opts && opts.silent);
    const st = packForceState;
    const res = await applyPackForceConfigToSwf(st, { silent, updateUi: true });
    if (!silent) {
      if (!res.fields) return res;
      const v = res.validation || validatePackForceFormation(st);
      if (!st.enabled) setStatus('Pack Planner force disabled (packs use stock base-game rolls).');
      else if (v.ok) setStatus('Pack Planner force applied: ' + packForceSummary(st));
      else setStatus('Pack Planner force NOT applied (formation invalid; stock packs): ' + v.msg);
    }
    return res;
  }
  function packForceStateChanged(applyToSwf, opts) {
    savePackForceState();
    updatePackForceStatus(validatePackForceFormation(packForceState), '');
    syncPackForceControls();
    if (applyToSwf) applyPackForceToSwf({ silent: true }).catch(() => {});
  }
  function onPackPlannerUnlockOrStateChanged(source) {
    if (!packForceLoaded) return;
    updatePackForceStatus(validatePackForceFormation(packForceState), '');
    syncPackForceControls();
    schedulePackOddsRefresh();
  }
  function clearPackForceFormation() {
    packForceState.enabled = false;
    packForceState.forced = [];
    for (let i = 0; i < packForceState.count; i++) packForceState.forced.push('');
    packForceStateChanged(true);
  }
  function buildPackLine() {
    if (!packForceLoaded) loadPackForceState();
    const st = packForceState;
    const count = packClampInt(st.count, 1, 12, 5);
    const forcePack = packClampInt(st.pack, 0, 4, 1);
    const slot = forcePack === 0 ? 1 : forcePack;
    const forced = [];
    for (let i = 0; i < count; i++) {
      const v = st.forced && st.forced[i] != null ? String(st.forced[i]).trim() : '';
      forced.push(v === 'auto' ? '' : v);
    }
    const cfg = { forceEnabled: !!st.enabled, forcePack, cardCount: count, forcedCards: forced };
    const immEl = $('packLineImmediateContinue');
    if (immEl && immEl.checked) cfg.immediateContinue = true;
    return 'open pack ' + slot + ' ' + JSON.stringify(cfg);
  }
  function addPackLine() {
    if (!packForceLoaded) loadPackForceState();
    if (packForceState.enabled) {
      const v = validatePackForceFormation(packForceState);
      if (!v.ok) throw new Error(v.msg || 'invalid forced formation');
    }
    const line = buildPackLine();
    const el = $('plannerText');
    if (!el) return;
    const current = el.value || '';
    el.value = current + (current && !current.endsWith('\n') ? '\n' : '') + line + '\n';
    try { refreshPlannerRecommendations(); } catch (_) {}
    setStatus('Added PACK line: ' + line);
  }
  function initPackPlannerUi() {
    if (!packForceLoaded) loadPackForceState();
    if (!customUnlockSettings) loadCustomUnlockSettings();
    const cb = $('packForceEnabled');
    if (cb) cb.addEventListener('change', () => { packForceState.enabled = !!cb.checked; packForceStateChanged(true); });
    const packEl = $('packForcePack');
    if (packEl) packEl.addEventListener('change', () => { packForceState.pack = packClampInt(packEl.value, 0, 4, 1); packForceStateChanged(true); });
    const countEl = $('packForceCount');
    if (countEl) {
      countEl.addEventListener('change', () => {
        const c = packClampInt(countEl.value, 1, 12, 5);
        countEl.value = String(c);
        packForceState.count = c;
        while (packForceState.forced.length < c) packForceState.forced.push('');
        if (packForceState.forced.length > c) packForceState.forced.length = c;
        packForceStateChanged(true);
        try { refreshPackOddsTable(); } catch (_) {}
      });
    }
    const finishDayEl = $('packFinishDay');
    if (finishDayEl) finishDayEl.addEventListener('change', () => {
      try {
        syncPackFinishDayInput();
        updatePackForceStatus(validatePackForceFormation(packForceState), '');
        refreshPackOddsTable();
      } catch (_) {}
    });
    const rpEnabledEl = $('packRpModelEnabled');
    if (rpEnabledEl) rpEnabledEl.addEventListener('change', () => { try { refreshPackOddsTable(); } catch (_) {} });
    const rpHoursEl = $('packRpHours');
    if (rpHoursEl) rpHoursEl.addEventListener('change', () => {
      const n = Number(rpHoursEl.value);
      rpHoursEl.value = String(Number.isFinite(n) ? Math.max(0, Math.min(240, n)) : 1);
      try { refreshPackOddsTable(); } catch (_) {}
    });
    const rpHalvedEl = $('packRpHalved');
    if (rpHalvedEl) rpHalvedEl.addEventListener('change', () => { try { refreshPackOddsTable(); } catch (_) {} });
    if ($('btnPackAddLine')) $('btnPackAddLine').onclick = () => { try { addPackLine(); } catch (e) { setStatus('PACK line failed: ' + ((e && e.message) || e)); } };
    if ($('packLineImmediateContinue')) $('packLineImmediateContinue').onchange = () => { setStatus('Pack line option: immediate continue ' + ($('packLineImmediateContinue').checked ? 'ON (line includes immediateContinue:true)' : 'OFF')); };
    if ($('btnPackForceApply')) $('btnPackForceApply').onclick = () => { applyPackForceToSwf({ silent: false }).catch(() => {}); };
    if ($('btnPackForceClear')) $('btnPackForceClear').onclick = () => { clearPackForceFormation(); setStatus('Pack Planner force cleared (stock packs).'); };
    if ($('btnPackReportCopy')) {
      $('btnPackReportCopy').onclick = () => {
        try {
          const txt = ($('packReportText')?.textContent || '') + '\n\n' + ($('packBpBudgetInfo')?.textContent || '') + '\n' + ($('packRpModelNote')?.textContent || '') + '\n' + ($('packRpModelInfo')?.textContent || '') + '\n' + ($('packOddsNote')?.textContent || '');
          navigator.clipboard?.writeText(txt);
          setStatus('Pack report copied.');
        } catch (_) {}
      };
    }
    syncPackForceControls();
    buildPackChanceTable();
    updatePackForceStatus(validatePackForceFormation(packForceState), '');
    schedulePackOddsRefresh();
  }
  window.tasPackInternals = {
    getForcedConfig: () => ({ enabled: !!packForceState.enabled, pack: Number(packForceState.pack), count: Number(packForceState.count), forced: packForceState.forced.slice(), spec: packForceSpecString(packForceState) }),
    validateForced: (st) => validatePackForceFormation(st || packForceState),
    applyForcedConfig: (opts) => applyPackForceToSwf(opts),
    setForceState: (patch) => {
      const p = patch || {};
      if (p.enabled !== undefined) packForceState.enabled = !!p.enabled;
      if (p.pack !== undefined) packForceState.pack = packClampInt(p.pack, 0, 4, 1);
      if (p.count !== undefined) {
        packForceState.count = packClampInt(p.count, 1, 12, 5);
        while (packForceState.forced.length < packForceState.count) packForceState.forced.push('');
        if (packForceState.forced.length > packForceState.count) packForceState.forced.length = packForceState.count;
      }
      if (Array.isArray(p.forced)) {
        for (let i = 0; i < packForceState.count; i++) {
          const v = p.forced[i] == null ? '' : String(p.forced[i]).trim();
          packForceState.forced[i] = v && v !== 'auto' && PACK_CARD_BY_ID[v] ? v : '';
        }
      }
      packForceStateChanged(p.apply !== false);
      return { enabled: packForceState.enabled, pack: packForceState.pack, count: packForceState.count, forced: packForceState.forced.slice(), validation: validatePackForceFormation(packForceState) };
    },
    odds: (rpOpts) => {
      let rm = getPackRpModelConfig();
      let day = getPackFinishDay();
      if (rpOpts && typeof rpOpts === 'object') {
        const enabled = rpOpts.enabled !== undefined ? !!rpOpts.enabled : ((rpOpts.hours !== undefined || rpOpts.halved !== undefined) ? true : rm.enabled);
        const hours = rpOpts.hours !== undefined ? Math.max(0, Math.min(240, Number(rpOpts.hours) || 0)) : rm.hours;
        const halved = rpOpts.halved !== undefined ? !!rpOpts.halved : rm.halved;
        rm = { enabled, hours, halved };
        if (rpOpts.day !== undefined) day = packClampInt(rpOpts.day, 1, PACK_FINISH_DAY_MAX, day);
        else if (rpOpts.finishDay !== undefined) day = packClampInt(rpOpts.finishDay, 1, PACK_FINISH_DAY_MAX, day);
      }
      return computePackOdds(packClampInt(packForceState.count, 1, 12, 5), { day, rpModel: rm });
    },
    refreshOdds: () => { refreshPackOddsTable(); return computePackOdds(packForceState.count, { day: getPackFinishDay(), rpModel: getPackRpModelConfig() }); },
    finishDay: () => getPackFinishDay(),
    setFinishDay: (v) => {
      const el = $('packFinishDay');
      if (el) el.value = String(packClampInt(v, 1, PACK_FINISH_DAY_MAX, 1));
      try { updatePackForceStatus(validatePackForceFormation(packForceState), ''); } catch (_) {}
      try { refreshPackOddsTable(); } catch (_) {}
      return getPackFinishDay();
    },
    rpWeights: (hours) => packRpWeights(hours),
    rpBaseOdds: (hours, halved) => packRpBaseOdds(hours, !!halved),
    rpModelConfig: () => getPackRpModelConfig(),
    budgetInfo: () => {
      const count = packClampInt(packForceState.count, 1, 12, 5);
      const day = getPackFinishDay();
      const rpModel = getPackRpModelConfig();
      computePackOdds(count, { day, rpModel });
      return packBudgetInfoFor(count, day, rpModel);
    },
    cardCatalog: () => PACK_CARD_CATALOG.map(c => Object.assign({}, c)),
  };

  function findShopItemByArg(type, arg) {
    const want = shopNormName(String(arg || '').trim());
    if (!want || want === 'nothing' || want === 'none' || want === 'empty') return null;
    const entries = SHOP_ITEM_CATALOG.filter(it => it.type === type && !it.id.startsWith('empty'));
    let best = null;
    for (const it of entries) {
      const en = shopNormName(it.name);
      const eid = shopNormName(it.id);
      if (en === want || eid === want) return it;
      if (!best && (en.indexOf(want) >= 0 || eid.indexOf(want) >= 0)) best = it;
    }
    return best;
  }
  function realisticShopTimingEnabled() {
    const el = $('realisticShopTimings');
    return el ? !!el.checked : true;
  }
  function inputPackingEnabled() {
    const el = $('inputPacking');
    return !!(el && el.checked);
  }
  function accurateShopInputsUiEnabled() {
    const el = $('accurateShopInputs');
    return el ? !!el.checked : false;
  }
  // Real UI click/scroll sequence mode (p46): requires Realistic shop timings
  // and is disabled while Input packing is checked (real input packing is a
  // later phase; packed plans keep the legacy simulated packing path).
  function accurateShopInputsEnabled() {
    return accurateShopInputsUiEnabled() && realisticShopTimingEnabled() && !inputPackingEnabled();
  }
  function shopAccurateOpForCmd(cmd) {
    const action = String(cmd && cmd.action || '').toLowerCase();
    if (action === 'buy') return 'buy';
    if (action === 'sell') {
      const rn = shopNormName(String(cmd && cmd.replace || '').trim());
      if (rn && rn !== 'nothing' && rn !== 'none' && rn !== 'empty') return 'swap';
      return 'sellquick';
    }
    if (action === 'upgrade' || action === 'downgrade' || action === 'copy') return action;
    return '';
  }
  // Input packing (opt-in via #inputPacking, requires Realistic shop timings):
  // pack consecutive shop commands into shared accepted SWF frames.
  //   - Slot quick actions (numeric/max upgrade/downgrade via stock scroll
  //     wheel / slot quick-arrow path) are UI-neutral on the slot grid. Each
  //     slot can do at most one quick step per frame (round); different slots
  //     can run in parallel rounds, so Stage 1 upgrade 2 + Stage 2 upgrade 2
  //     takes max(2,2)=2 frames instead of 4.
  //   - UI commands (buy/swap/copy) still need their own sequential frame
  //     windows (slot click -> item/replacement click + scroll frames, or the
  //     one-frame Shift+drag copy) and are never collapsed into each other.
  //     Their frames can be shared with slot quick actions on other slots, so
  //     Launcher buy coil + the two stage upgrades above takes max(2 host
  //     frames, 2 slot rounds)=2 frames.
  //   - Quick sells use the stock Ctrl+double-click path: two complete
  //     Ctrl+click pairs in one frame sell in 1 frame (instead of 2), and
  //     quick sells on different slots can share that frame. A direct sell
  //     immediately after a swap on the same slot carries over the swap's
  //     first Ctrl+click 500 ms window: it needs only one Ctrl+click on the
  //     replacement click frame (0 extra frames).
  //   - A host UI command and a slot quick command on the same slot are not
  //     packed together (state/UI dependency), so blocks split there.
  //   - When a shop block is immediately followed by END, the first Ready
  //     Enter is pressed on the last shop input frame (shop transaction first,
  //     Enter second); the shop block still records its normal frames, and
  //     END only needs the progress-screen Enter on the next frame (1 frame
  //     saved, END reports 1 frame + an END-overlap child note).
  //   - A group is only marked packed if its packed frame count is strictly
  //     less than the sum of its lines' normal realistic frames.
  function shopCanonSlotName(s) {
    let t = String(s == null ? '' : s).trim().toLowerCase().replace(/\s+/g, ' ');
    const m = t.match(/^(stage|boost)\s*([1-4])$/);
    if (m) return m[1] + ' ' + m[2];
    return t;
  }
  function shopLineIsDirectSell(cmd) {
    if (!cmd || String(cmd.action || '').toLowerCase() !== 'sell') return false;
    const rn = shopNormName(String(cmd.replace || '').trim());
    return !(rn && rn !== 'nothing' && rn !== 'none' && rn !== 'empty');
  }
  function shopLineIsSwapSell(cmd) {
    if (!cmd || String(cmd.action || '').toLowerCase() !== 'sell') return false;
    return !shopLineIsDirectSell(cmd);
  }
  function shopLineIsEndLine(line) {
    return /^(END|READY|NEXT DAY|NEXTDAY|END SHOP|DONE|START DAY)$/i.test(String(line || '').trim());
  }
  // "Save & Exit" planner line: stock OptionsMenu Save & Exit behavior
  // (save + return to the main menu). After a winning DAY it pre-arms the SWF
  // fast space exit so the game leaves SpaceStage/ending/credits/EndGameScreen
  // right after the space entry is recorded instead of waiting for the pack
  // screen (category rules only require reaching space, not opening the pack).
  function shopLineIsExitLine(line) {
    const s = String(line || '').trim().toLowerCase().replace(/[_-]+/g, ' ').replace(/\s+/g, ' ');
    return /^(?:save\s*(?:&|and)?\s*exit|saveexit|exit(?:\s+to)?(?:\s+(?:main\s+)?menu)?|return(?:\s+to)?(?:\s+(?:main\s+)?menu)?)$/.test(s);
  }
  function shopNextNonEmptyLineIndex(lines, startIdx) {
    const n = Array.isArray(lines) ? lines.length : 0;
    for (let k = Math.max(0, startIdx | 0); k < n; k++) {
      if (String(lines[k] == null ? '' : lines[k]).trim()) return k;
    }
    return -1;
  }
  function buildInputPackingPanelStates(lines) {
    const n = Array.isArray(lines) ? lines.length : 0;
    const out = new Array(n).fill(false);
    let panelOpen = false;
    for (let i = 0; i < n; i++) {
      out[i] = panelOpen;
      const raw = String(lines[i] == null ? '' : lines[i]).trim();
      if (!raw) continue;
      if (raw.startsWith('#') || raw.startsWith('//')) continue;
      if (/^START\b/i.test(raw) || shopLineIsEndLine(raw) || /^DAY\b/i.test(raw) || /^OPEN PACK\b/i.test(raw)) {
        panelOpen = false;
        continue;
      }
      if (/^(RNG|ANGLE|LAUNCH\s+ANGLE)\b/i.test(raw)) continue;
      const cmd = parseShopLine(raw);
      if (!cmd || cmd.error) continue;
      const act = String(cmd.action || '').toLowerCase();
      // Mirror the stock real-input UI transitions: buy item click, swap
      // replacement click and copy drop all end with UpgradeBar shown for the
      // target slot; direct quick sell opens/hides BuyBar (not UpgradeBar);
      // quick wheel/arrow upgrade/downgrade leave UpgradeBar closed if it was
      // closed (quickUpgradeBarCheck -> gotoMenuScreen) or keep/switch it if it
      // was already open.
      if (act === 'buy') {
        panelOpen = true;
      } else if (act === 'sell') {
        panelOpen = shopLineIsSwapSell(cmd);
      } else if (act === 'copy') {
        panelOpen = true;
      }
    }
    return out;
  }
  // Input packing sort-button option: BuyBar has a stock SortButton that cycles
  // ProfileState.shopSortMethod price -> name -> magic (registry/index) -> price
  // and ScrollList.updateSortMethod rebuilds the unlocked item list in the new
  // order. Build a per-line plan that may click the sort button during a buy /
  // swap replacement host window when the total sort clicks + resulting scroll
  // frames is strictly lower than keeping the current mode. Decisions are made
  // across all selection hosts in a run (so one sort click can pay off across
  // several later buys/swaps that share the new mode). Each sort click is
  // modeled as one extra host input frame, the same conservative rule as the
  // existing slot/item clicks; ties preserve the current mode (no needless
  // sort clicks). A mid-plan START resets the simulated mode to the fresh
  // profile's default "price" mode.
  function shopSelectionTargetForLine(cmd) {
    if (!cmd || cmd.error) return null;
    const action = String(cmd.action || '').toLowerCase();
    const type = shopSlotType(cmd.slot);
    if (action === 'buy') {
      const item = findShopItemByArg(type, cmd.item);
      return item ? { type, item, kind: 'buy' } : null;
    }
    if (action === 'sell') {
      const rn = shopNormName(String(cmd.replace || '').trim());
      if (!(rn && rn !== 'nothing' && rn !== 'none' && rn !== 'empty')) return null;
      const item = findShopItemByArg(type, cmd.replace);
      return item ? { type, item, kind: 'swap' } : null;
    }
    return null;
  }
  function buildShopSortPlans(lines, startIndex, initialSortMode) {
    const out = new Map();
    const n = Array.isArray(lines) ? lines.length : 0;
    if (!n) return out;
    const start = Math.max(0, Math.min(n, Number(startIndex) || 0));
    const initial = normalizeShopSortMode(initialSortMode);
    const segments = [];
    let seg = { startMode: initial, items: [] };
    for (let i = start; i < n; i++) {
      const raw = String(lines[i] == null ? '' : lines[i]).trim();
      if (!raw || raw.startsWith('#') || raw.startsWith('//')) continue;
      if (/^START\b/i.test(raw)) {
        segments.push(seg);
        seg = { startMode: 'price', items: [] };
        continue;
      }
      const cmd = parseShopLine(raw);
      if (!cmd || cmd.error) continue;
      const target = shopSelectionTargetForLine(cmd);
      if (!target) continue;
      // Locked items are not in the BuyBar list and will be rejected by
      // TAS_shop, so leave their timing untouched.
      if (shopItemRowForMode(target.item.id, 'price') < 0) continue;
      seg.items.push({ lineIndex: i, cmd, target });
    }
    segments.push(seg);
    for (const segment of segments) {
      if (!segment.items.length) continue;
      let states = {};
      states[segment.startMode] = { frames: 0, clicks: 0, path: [] };
      for (const cand of segment.items) {
        const itemId = cand.target.item.id;
        const nextStates = {};
        for (const prevMode of SHOP_SORT_MODES) {
          const st = states[prevMode];
          if (!st) continue;
          for (const targetMode of SHOP_SORT_MODES) {
            const clicks = shopSortClickDistance(prevMode, targetMode);
            const sp = shopItemScrollPlanForMode(itemId, targetMode);
            const nf = st.frames + clicks + sp.scrollFrames;
            const nc = st.clicks + clicks;
            const old = nextStates[targetMode];
            if (!old || nf < old.frames || (nf === old.frames && nc < old.clicks)) {
              nextStates[targetMode] = {
                frames: nf,
                clicks: nc,
                path: st.path.concat([{ mode: targetMode, from: prevMode, clicks, sp }]),
              };
            }
          }
        }
        states = nextStates;
      }
      let best = null;
      for (const mode of SHOP_SORT_MODES) {
        const st = states[mode];
        if (!st) continue;
        if (!best || st.frames < best.frames || (st.frames === best.frames && st.clicks < best.clicks)) best = st;
      }
      if (!best) continue;
      for (let k = 0; k < segment.items.length; k++) {
        const cand = segment.items[k];
        const step = best.path[k];
        const item = cand.target.item;
        const targetMode = step.mode;
        const clicks = step.clicks;
        const sp = step.sp;
        const baselineScrollFrames = itemScrollExtraFrames(item.id);
        const baselineFrames = 2 + baselineScrollFrames;
        const planFrames = 2 + clicks + sp.scrollFrames;
        if (clicks > 0 || sp.scrollFrames !== baselineScrollFrames) {
          out.set(cand.lineIndex, {
            itemId: item.id,
            itemName: item.name,
            itemType: cand.target.type,
            kind: cand.target.kind,
            from: step.from,
            to: targetMode,
            mode: targetMode,
            clicks,
            row: sp.row,
            visible: !!sp.visible,
            needsScroll: !!sp.needsScroll,
            scrollFrames: sp.scrollFrames,
            baselineScrollFrames,
            frames: planFrames,
            baselineFrames,
          });
        }
      }
    }
    return out;
  }
  // Multi-input quick upgrades/downgrades (Input packing): stock Slot.onWheel
  // and Slot quick-arrow click both call ShopEngine.upgradeItem(this)/
  // downgradeItem(this) synchronously with no per-frame cooldown. For upgrades
  // one frame can carry wheel-over-slot + quick-upgrade arrow = 2 levels, and
  // when UpgradeBar is open (slot/panel selected after a buy/swap/copy/upgrade/
  // downgrade line) also the side UpgradeBar + button = 3 levels. For
  // downgrades one frame can carry wheel-down over slot + side UpgradeBar -
  // button = 2 levels when UpgradeBar is open (wheel only = 1 level/frame
  // otherwise; the slot quick-downgrade art is not a clickable stock target in
  // probes). A multi-input plan is applied only when rounds < normalFrames.
  function shopMultiInputQuickPlan(cmd, baseRp, panelOpen) {
    if (!cmd || !baseRp) return null;
    const act = String(cmd.action || '').toLowerCase();
    if (act !== 'upgrade' && act !== 'downgrade') return null;
    const arg = String(cmd.item || '').trim().toLowerCase();
    const isMax = !arg || arg === 'max' || arg === 'full' || arg === 'all';
    if (isMax) return null;
    const n = Number(arg);
    if (!Number.isFinite(n) || n <= 0) return null;
    const levels = Math.min(200, Math.floor(n));
    const normalFrames = Math.max(0, Math.round(Number(baseRp.frames) || 0)) || levels;
    const perFrame = act === 'upgrade' ? (panelOpen ? 3 : 2) : (panelOpen ? 2 : 1);
    const rounds = Math.ceil(levels / perFrame);
    if (!(rounds > 0) || rounds >= normalFrames) return null;
    const steps = [];
    if (act === 'upgrade') {
      steps.push(panelOpen
        ? 'scroll-wheel over slot + slot quick-upgrade arrow click + side UpgradeBar + click (up to 3 levels/frame)'
        : 'scroll-wheel over slot + slot quick-upgrade arrow click (up to 2 levels/frame)');
    } else {
      steps.push(panelOpen
        ? 'scroll-wheel down over slot + side UpgradeBar - click (up to 2 levels/frame)'
        : 'scroll-wheel down over slot (1 level/frame)');
    }
    steps.push('x' + levels + ' level' + (levels === 1 ? '' : 's') + ' -> ' + rounds + ' frame' + (rounds === 1 ? '' : 's'));
    const plan = Object.assign({}, baseRp, {
      frames: rounds,
      baseFrames: normalFrames,
      steps,
      normalFrames,
      levelInputsPerFrame: perFrame,
      quickInputsPanelOpen: !!panelOpen,
      quickMultiInput: true,
    });
    return { plan, rounds, perFrame, levels, normalFrames, panelOpen: !!panelOpen };
  }
  function shopPackingBaseInfo(cmd, baseRp, opts) {
    if (!cmd || !baseRp) return null;
    const baseFrames = Math.max(0, Math.round(Number(baseRp.frames) || 0));
    if (!(baseFrames > 0)) return null;
    const action = String(cmd.action || '').toLowerCase();
    const slot = shopCanonSlotName(cmd.slot);
    // Sort-aware host plans keep their old price-order frame count in
    // baseRp.normalFrames for "vs unpacked" savings accounting; effective
    // hostFrames below use the optimized baseFrames.
    const normalFrames = baseRp.normalFrames !== undefined
      ? Math.max(0, Math.round(Number(baseRp.normalFrames) || 0))
      : baseFrames;
    const panelOpen = !!(opts && opts.panelOpen);
    const base = Object.assign({}, baseRp, { normalFrames });
    if (action === 'buy' || action === 'copy') {
      const slots = [slot];
      if (action === 'copy') {
        const tgt = shopCanonSlotName(cmd.replace);
        if (tgt) slots.push(tgt);
      }
      return { kind: 'host', slot, slots, hostFrames: baseFrames, effectiveFrames: baseFrames, normalFrames, rp: base, isSwap: false, isDirectSell: false, quickSell: false };
    }
    if (action === 'sell') {
      if (shopLineIsDirectSell(cmd)) {
        const effRp = Object.assign({}, base, {
          frames: 1,
          steps: ['ctrl+slot click 1 + ctrl+slot click 2 (quick sell, same frame)'],
          quickSellSameFrame: true,
        });
        return { kind: 'slot', slot, slots: [slot], rounds: 1, effectiveFrames: 1, normalFrames, rp: effRp, isSwap: false, isDirectSell: true, quickSell: true };
      }
      return { kind: 'host', slot, slots: [slot], hostFrames: baseFrames, effectiveFrames: baseFrames, normalFrames, rp: base, isSwap: true, isDirectSell: false, quickSell: false };
    }
    if (action === 'upgrade' || action === 'downgrade') {
      if (!Array.isArray(baseRp.steps) || !baseRp.steps.length) return null;
      if (/invalid amount/i.test(String(baseRp.steps[0] || ''))) return null;
      const arg = String(cmd.item || '').trim().toLowerCase();
      const isMax = !arg || arg === 'max' || arg === 'full' || arg === 'all';
      const multi = shopMultiInputQuickPlan(cmd, baseRp, panelOpen);
      if (multi) {
        return { kind: 'slot', slot, slots: [slot], rounds: multi.rounds, effectiveFrames: multi.rounds, normalFrames, rp: multi.plan, isSwap: false, isDirectSell: false, quickSell: false, quickMultiInput: true, levelInputsPerFrame: multi.perFrame, panelOpen };
      }
      const rounds = isMax ? 1 : Math.floor(Number(arg));
      if (!Number.isFinite(rounds) || rounds <= 0) return null;
      const rr = Math.min(200, rounds);
      return { kind: 'slot', slot, slots: [slot], rounds: rr, effectiveFrames: Math.min(baseFrames, rr), normalFrames, rp: base, isSwap: false, isDirectSell: false, quickSell: false, quickMultiInput: false, panelOpen };
    }
    return null;
  }
  function inputPackingSoloPlanIfAny(cmd, baseRp, opts) {
    if (!inputPackingEnabled() || !realisticShopTimingEnabled()) return null;
    if (shopLineIsDirectSell(cmd)) {
      const normalFrames = Math.max(0, Math.round(Number(baseRp && baseRp.frames) || 0));
      return Object.assign({}, baseRp, {
        frames: 1,
        steps: ['ctrl+slot click 1 + ctrl+slot click 2 (quick sell, same frame)'],
        quickSellSameFrame: true,
        normalFrames,
      });
    }
    const panelOpen = !!(opts && opts.panelOpen);
    const multi = shopMultiInputQuickPlan(cmd, baseRp, panelOpen);
    if (multi) {
      return Object.assign({}, multi.plan, {
        soloQuickMulti: true,
        normalFrames: multi.normalFrames,
      });
    }
    return null;
  }
  function buildInputPackingSchedule(lines, panelStates, sortPlans) {
    if (!inputPackingEnabled() || !realisticShopTimingEnabled()) return null;
    const n = Array.isArray(lines) ? lines.length : 0;
    if (!n) return null;
    const panelOpenByLine = Array.isArray(panelStates) ? panelStates : buildInputPackingPanelStates(lines);
    const parsed = new Array(n).fill(null);
    for (let i = 0; i < n; i++) {
      const line = String(lines[i] || '').trim();
      if (!line) continue;
      const cmd = parseShopLine(line);
      if (!cmd || cmd.error) continue;
      const sortPlan = sortPlans && typeof sortPlans.get === 'function' ? sortPlans.get(i) : null;
      const baseRp = realisticShopCommandPlan(cmd, sortPlan || null);
      const desc = shopPackingBaseInfo(cmd, baseRp, { panelOpen: !!panelOpenByLine[i] });
      if (!desc) continue;
      parsed[i] = { line, cmd, rp: baseRp, desc };
    }
    const schedule = new Map();
    let i = 0;
    while (i < n) {
      if (!parsed[i]) { i++; continue; }
      const group = [i];
      const descs = new Map([[i, parsed[i].desc]]);
      const firstD = parsed[i].desc;
      const hostSlots = new Set();
      const slotSlots = new Set();
      if (firstD.kind === 'host') {
        for (const s of (firstD.slots || [firstD.slot])) hostSlots.add(s);
      } else {
        slotSlots.add(firstD.slot);
      }
      let j = i + 1;
      while (j < n && parsed[j]) {
        const p = parsed[j];
        let d = p.desc;
        const prevIdx = group[group.length - 1];
        const prevP = parsed[prevIdx];
        const prevDesc = descs.get(prevIdx);
        if (d.isDirectSell && prevIdx === j - 1 && prevDesc && prevDesc.kind === 'host' && prevP && prevP.desc && prevP.desc.isSwap && prevDesc.slot === d.slot) {
          const carryRp = Object.assign({}, p.rp, {
            frames: 0,
            steps: ['single ctrl+slot click (carry-over quick sell, reuses previous swap Ctrl+click 500 ms window)'],
            carryOverQuickSell: true,
            normalFrames: Number(d.normalFrames) || Number(p.rp.frames) || 2,
          });
          d = Object.assign({}, d, { kind: 'carry', rounds: 0, carrySell: true, carryOf: prevIdx, effectiveFrames: 0, rp: carryRp, quickSell: true });
          descs.set(j, d);
          group.push(j);
          j++;
          continue;
        }
        if (d.kind === 'host') {
          const dslots = d.slots || [d.slot];
          if (dslots.some(s => slotSlots.has(s))) break;
          for (const s of dslots) hostSlots.add(s);
        } else {
          if (hostSlots.has(d.slot)) break;
          slotSlots.add(d.slot);
        }
        descs.set(j, d);
        group.push(j);
        j++;
      }
      if (group.length >= 2) {
        // Quick lines sharing frames with a UI host cannot rely on the side
        // UpgradeBar +/- button being available during the host's click/reveal
        // frames; use the conservative scroll-wheel + quick-arrow (or wheel
        // only downgrade) counts for slot lines in a host-containing block.
        const groupHasHost = group.some(idx => { const gd = descs.get(idx); return !!(gd && gd.kind === 'host'); });
        if (groupHasHost) {
          for (const idx of group) {
            const gd = descs.get(idx);
            if (gd && gd.kind === 'slot' && gd.panelOpen) {
              const gp = parsed[idx];
              const nd = shopPackingBaseInfo(gp.cmd, gp.rp, { panelOpen: false });
              if (nd) descs.set(idx, nd);
            }
          }
        }
        let normalFrames = 0;
        let hostFramesTotal = 0;
        const roundsBySlot = {};
        for (const idx of group) {
          let d = descs.get(idx);
          normalFrames += Number(d.normalFrames) || 0;
          if (d.kind === 'host') hostFramesTotal += Number(d.hostFrames) || 0;
          else if (d.kind === 'carry') { /* 0 extra frames: carried by its swap host */ }
          else {
            const sl = d.slot;
            roundsBySlot[sl] = (roundsBySlot[sl] || 0) + (Number(d.rounds) || 0);
          }
        }
        let maxSlotRounds = 0;
        for (const k of Object.keys(roundsBySlot)) maxSlotRounds = Math.max(maxSlotRounds, roundsBySlot[k]);
        const groupFrames = Math.max(hostFramesTotal, maxSlotRounds);
        if (groupFrames > 0 && groupFrames < normalFrames) {
          const nextIdx = shopNextNonEmptyLineIndex(lines, j);
          const groupEndsBeforeEnd = !!(nextIdx >= 0 && shopLineIsEndLine(lines[nextIdx]));
          const allocs = new Map();
          let remaining = groupFrames;
          if (groupEndsBeforeEnd) {
            const lastPos = group.length - 1;
            for (let pos = 0; pos < group.length; pos++) {
              const idx = group[pos];
              const d = descs.get(idx);
              if (pos === lastPos) {
                allocs.set(idx, Math.max(1, remaining));
                remaining = 0;
              } else {
                const eff = Math.max(0, Math.round(Number(d.effectiveFrames) || 0));
                const alloc = Math.min(eff, Math.max(0, remaining - 1));
                allocs.set(idx, alloc);
                remaining -= alloc;
              }
            }
          } else {
            for (const idx of group) {
              const d = descs.get(idx);
              const eff = Math.max(0, Math.round(Number(d.effectiveFrames) || 0));
              const alloc = Math.min(eff, remaining);
              allocs.set(idx, alloc);
              remaining -= alloc;
            }
          }
          for (const idx of group) {
            const p = parsed[idx];
            const d = descs.get(idx);
            schedule.set(idx, {
              groupLines: group.length,
              groupFrames,
              groupNormalFrames: normalFrames,
              normalFrames: Number(d.normalFrames) || Number(p.rp.frames) || 0,
              allocFrames: allocs.get(idx) || 0,
              kind: d.kind,
              slot: d.slot,
              rp: d.rp,
              endOverlap: groupEndsBeforeEnd,
              carrySell: d.kind === 'carry',
            });
          }
        }
      }
      i = j;
    }
    return schedule.size ? schedule : null;
  }
  function realisticShopCommandPlan(cmd, sortPlan) {
    const type = shopSlotType(cmd && cmd.slot);
    const action = String(cmd && cmd.action || '').toLowerCase();
    if (action === 'buy') {
      const item = findShopItemByArg(type, cmd.item);
      const baselineExtra = item ? itemScrollExtraFrames(item.id) : 0;
      const baselineFrames = 2 + baselineExtra;
      const buyMax = !!(cmd && cmd.buyMax);
      let extra = baselineExtra;
      let frames = baselineFrames;
      let steps;
      let sortInfo = null;
      if (sortPlan && item && sortPlan.itemId === item.id && (sortPlan.clicks > 0 || sortPlan.scrollFrames !== baselineExtra)) {
        extra = Math.max(0, Math.round(Number(sortPlan.scrollFrames) || 0));
        const sortSteps = shopSortClickSteps(sortPlan.from, sortPlan.clicks);
        steps = ['slot click', ...sortSteps];
        if (extra > 0) steps.push('scroll');
        steps.push(buyMax ? 'shift+item click (buy max)' : 'item click');
        frames = 2 + sortSteps.length + extra;
        sortInfo = {
          kind: 'buy', itemId: item.id, itemName: item.name, itemType: type,
          from: sortPlan.from, to: sortPlan.to, clicks: sortPlan.clicks,
          row: sortPlan.row, visible: !!sortPlan.visible, needsScroll: !!sortPlan.needsScroll,
          scrollFrames: extra, baselineScrollFrames: baselineExtra,
          frames, baselineFrames, sortSteps,
        };
      } else {
        steps = buyMax
          ? (extra > 0 ? ['slot click', 'scroll', 'shift+item click (buy max)'] : ['slot click', 'shift+item click (buy max)'])
          : (extra > 0 ? ['slot click', 'scroll', 'item click'] : ['slot click', 'item click']);
      }
      const out = { frames, baseFrames: 2, scrollExtraFrames: extra, itemId: item ? item.id : '', itemName: item ? item.name : String(cmd.item || ''), scroll: extra > 0, buyMax, steps };
      if (sortInfo) { out.normalFrames = baselineFrames; out.sortInfo = sortInfo; }
      return out;
    }
    if (action === 'sell') {
      const rn = shopNormName(String(cmd.replace || '').trim());
      if (rn && rn !== 'nothing' && rn !== 'none' && rn !== 'empty') {
        const item = findShopItemByArg(type, cmd.replace);
        const baselineExtra = item ? itemScrollExtraFrames(item.id) : 0;
        const baselineFrames = 2 + baselineExtra;
        let extra = baselineExtra;
        let frames = baselineFrames;
        let steps;
        let sortInfo = null;
        if (sortPlan && item && sortPlan.itemId === item.id && (sortPlan.clicks > 0 || sortPlan.scrollFrames !== baselineExtra)) {
          extra = Math.max(0, Math.round(Number(sortPlan.scrollFrames) || 0));
          const sortSteps = shopSortClickSteps(sortPlan.from, sortPlan.clicks);
          steps = ['ctrl+slot click', ...sortSteps];
          if (extra > 0) steps.push('scroll');
          steps.push('replacement click');
          frames = 2 + sortSteps.length + extra;
          sortInfo = {
            kind: 'swap', itemId: item.id, itemName: item.name, itemType: type,
            from: sortPlan.from, to: sortPlan.to, clicks: sortPlan.clicks,
            row: sortPlan.row, visible: !!sortPlan.visible, needsScroll: !!sortPlan.needsScroll,
            scrollFrames: extra, baselineScrollFrames: baselineExtra,
            frames, baselineFrames, sortSteps,
          };
        } else {
          steps = extra > 0 ? ['ctrl+slot click', 'scroll', 'replacement click'] : ['ctrl+slot click', 'replacement click'];
        }
        const out = { frames, baseFrames: 2, scrollExtraFrames: extra, itemId: item ? item.id : '', itemName: item ? item.name : String(cmd.replace || ''), scroll: extra > 0, steps };
        if (sortInfo) { out.normalFrames = baselineFrames; out.sortInfo = sortInfo; }
        return out;
      }
      return { frames: 2, baseFrames: 2, scrollExtraFrames: 0, itemId: '', itemName: '', scroll: false, steps: ['ctrl+slot click 1', 'ctrl+slot click 2 (quick sell)'] };
    }
    if (action === 'copy') {
      const target = String(cmd && cmd.replace || '').trim();
      return { frames: 1, baseFrames: 1, scrollExtraFrames: 0, itemId: '', itemName: '', scroll: false, steps: ['shift+drag copy -> ' + (target || '?')], copy: true, target };
    }
    if (action === 'upgrade' || action === 'downgrade') {
      const arg = String(cmd.item || '').trim().toLowerCase();
      const isMax = !arg || arg === 'max' || arg === 'full' || arg === 'all';
      if (isMax) return { frames: 1, baseFrames: 1, scrollExtraFrames: 0, itemId: '', itemName: '', scroll: false, steps: ['shift+quick ' + action + ' arrow click (all levels)'] };
      const n = Number(arg);
      if (Number.isFinite(n) && n > 0) {
        const clicks = Math.min(200, Math.floor(n));
        return { frames: clicks, baseFrames: clicks, scrollExtraFrames: 0, itemId: '', itemName: '', scroll: false, steps: ['quick ' + action + ' arrow click x' + clicks] };
      }
      return { frames: 1, baseFrames: 1, scrollExtraFrames: 0, itemId: '', itemName: '', scroll: false, steps: ['invalid amount'] };
    }
    return { frames: 1, baseFrames: 1, scrollExtraFrames: 0, itemId: '', itemName: '', scroll: false, steps: [] };
  }

  async function waitRealisticShopFrames(n) {
    const frames = Math.max(0, Math.round(Number(n) || 0));
    if (!frames) return false;
    if (csStats.perFrameActive) {
      const target = csStats.frame + frames;
      await waitSwfFrameAtLeast(target);
      return csStats.frame >= target;
    }
    await new Promise(r => setTimeout(r, frames * 100));
    return true;
  }
  async function waitUntilSwfFrame(targetFrame, timeoutMs) {
    const target = Number(targetFrame);
    if (!Number.isFinite(target) || !csStats.perFrameActive) return true;
    await waitSwfFrameAtLeast(target);
    return csStats.frame >= target;
  }

  // -------------------------------------------------------------------------
  // Beta shop bridge (TAS_shop callback registered by the patched MainMenu):
  //   player.callExternalInterface("TAS_shop", action, slot, arg1, arg2)
  // Returns "ok|key=value|..." or "err|msg=...".
  // Actions: state, slot, buy, sell, upgrade, downgrade, copy. The SWF-side
  // helper calls the same ShopEngine methods the stock shop buttons use
  // (gotoBuyBar/buyItem, directlySellItemInSlot/startItemSale, upgradeItem,
  // downgradeItem, duplicateItem), so cash/items/UI update exactly like real
  // clicks / Shift+drag copy.
  // -------------------------------------------------------------------------
  async function tasShopCall(action, slot, arg1, arg2) {
    try {
      if (nativeMode) return await nativeCall('TAS_shop', String(action || ''), String(slot || ''), String(arg1 || ''), String(arg2 || ''));
      // Ruffle exposes callExternalInterface on the API object from
      // player.ruffle(), not directly on the <ruffle-player> element.
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_shop', String(action || ''), String(slot || ''), String(arg1 || ''), String(arg2 || ''));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }

  function parseShopResult(raw) {
    const s = String(raw == null ? '' : raw);
    if (!s) return { ok: false, msg: 'SWF shop bridge returned nothing (load the modded SWF built with the shop bridge)', fields: {} };
    const parts = s.split('|');
    const head = parts[0];
    const fields = {};
    let msg = '';
    for (let i = 1; i < parts.length; i++) {
      const p = parts[i];
      const eq = p.indexOf('=');
      if (eq < 0) { msg += (msg ? '|' : '') + p; continue; }
      const k = p.slice(0, eq);
      const v = p.slice(eq + 1);
      if (k === 'msg') msg += (msg ? '|' : '') + v;
      else fields[k] = v;
    }
    return { ok: head === 'ok', msg, fields };
  }

  function parseShopLine(line) {
    const s = String(line || '').trim();
    if (!s) return null;
    let left = s, replace = '';
    const m = s.match(/->|=>/);
    if (m) {
      const idx = m.index;
      left = s.slice(0, idx).trim();
      replace = s.slice(idx + 2).trim();
    }
    const tokens = left.split(/\s+/).filter(Boolean);
    if (tokens.length < 2) return null;
    const validSlots = ['body', 'launcher', 'stage 1', 'stage 2', 'stage 3', 'stage 4', 'stage1', 'stage2', 'stage3', 'stage4', 'boost 1', 'boost 2', 'boost 3', 'boost 4', 'boost1', 'boost2', 'boost3', 'boost4'];
    const actions = ['buy', 'sell', 'upgrade', 'downgrade', 'copy'];
    let slot = tokens[0].toLowerCase();
    let actionIdx = 1;
    if ((slot === 'stage' || slot === 'boost') && tokens.length >= 3 && /^[1-4]$/.test(tokens[1])) {
      slot = slot + ' ' + tokens[1];
      actionIdx = 2;
    }
    if (!validSlots.includes(slot)) return { error: 'unknown slot "' + tokens[0] + '"' };
    if (actionIdx >= tokens.length) return { error: 'missing action' };
    const action = tokens[actionIdx].toLowerCase();
    if (!actions.includes(action)) return { error: 'unknown shop action "' + tokens[actionIdx] + '"' };
    let arg = tokens.slice(actionIdx + 1).join(' ');
    let buyMax = false;
    if (action === 'buy') {
      // Buy modifier: max|full|all (trailing canonical form:
      // "<slot> buy <item> max", e.g. "Launcher buy slingshot max";
      // leading form "<slot> buy max <item>" is also accepted).
      // Uses the game's stock Shift+click BuyBar path, which calls
      // ShopEngine.upgradeItem() with Shift held right after buyItem().
      const isMaxTok = (t) => ['max', 'full', 'all'].includes(String(t || '').toLowerCase());
      const atoks = arg.split(/\s+/).filter(Boolean);
      if (atoks.length && isMaxTok(atoks[atoks.length - 1])) {
        buyMax = true;
        atoks.pop();
        arg = atoks.join(' ');
      } else if (atoks.length > 1 && isMaxTok(atoks[0])) {
        buyMax = true;
        atoks.shift();
        arg = atoks.join(' ');
      }
      if (buyMax && !arg) return { error: 'buy max requires an item name (e.g. Launcher buy slingshot max)' };
    }
    if (action === 'copy') {
      // Copy syntax mirrors sell replacement: "<source slot> copy -> <target slot>"
      // (e.g. "Stage 1 copy -> Stage 2"). Copies the source item and its level
      // into an unlocked empty same-type target slot through the stock
      // ShopEngine.duplicateItem Shift+drag path.
      const tgtRaw = String(replace || '').trim();
      if (!tgtRaw) return { error: 'copy requires a target slot (e.g. Stage 1 copy -> Stage 2)' };
      if (arg) return { error: 'copy syntax is "<source slot> copy -> <target slot>"' };
      const tgtCanon = shopCanonSlotName(tgtRaw);
      if (!validSlots.includes(tgtRaw.toLowerCase()) && !validSlots.includes(tgtCanon)) return { error: 'copy target unknown slot "' + tgtRaw + '"' };
      if (shopCanonSlotName(slot) === tgtCanon) return { error: 'copy source and target slots must differ: ' + tgtCanon };
      replace = tgtCanon;
    }
    return { slot, action, item: arg, replace, buyMax };
  }

  function shopStatusFromParsed(cmd, p, raw) {
    if (!p.ok) return { ok: false, msg: p.msg || ('shop action failed (' + raw + ')') };
    const f = p.fields;
    let status = '';
    if (cmd.action === 'buy') {
      if (!f.already && (f.max === '1' || (cmd.buyMax && f.upgraded !== undefined))) {
        status = cmd.slot + ' buy ' + (f.name || f.id) + ' max OK (level ' + f.level + '/' + f.maxLevel + ', upgraded ' + f.upgraded + ', ' + (f.stopped || '') + ', cost $' + f.cost + ', upgrade cost $' + (f.upgradeCost !== undefined ? f.upgradeCost : '0') + ', cash $' + f.cash + ')';
      } else {
        status = cmd.slot + ' buy ' + (f.name || f.id) + ' OK (' + (f.already ? 'already equipped, ' : '') + 'level ' + f.level + ', cost $' + f.cost + ', cash $' + f.cash + ')';
      }
    } else if (cmd.action === 'sell') {
      if (f.name) status = cmd.slot + ' sell ' + (f.soldName || f.sold) + ' -> ' + f.name + ' OK (level ' + f.level + ', trade cost $' + f.cost + ', cash $' + f.cash + ')';
      else status = cmd.slot + ' sell ' + (f.soldName || f.sold) + ' OK (refund $' + f.refund + ', cash $' + f.cash + ')';
    } else if (cmd.action === 'copy') {
      const toName = f.to || cmd.replace || '';
      const srcLvl = f.sourceLevel !== undefined ? f.sourceLevel : f.level;
      status = cmd.slot + ' copy -> ' + toName + ' OK (' + (f.name || f.id) + ' level ' + f.level + '/' + f.maxLevel + ', copied from level ' + srcLvl + (f.partial === '1' ? ' partial (source level not fully affordable)' : '') + ', cost $' + f.cost + ', cash $' + f.cash + ')';
    } else if (cmd.action === 'upgrade' || cmd.action === 'downgrade') {
      status = cmd.slot + ' ' + cmd.action + ' OK (' + (f.name || f.id) + ' level ' + f.level + '/' + f.maxLevel + ', ' + (cmd.action === 'upgrade' ? 'upgraded ' : 'downgraded ') + f.upgraded + ', cash $' + f.cash + (f.stopped ? ', ' + f.stopped : '') + ')';
    } else {
      status = cmd.action + ' OK';
    }
    return { ok: true, status };
  }
  async function runShopPlannerCommand(cmd) {
    const arg1 = cmd.item || '';
    const arg2 = (cmd.action === 'sell' || cmd.action === 'copy') ? (cmd.replace || '') : (cmd.action === 'buy' && cmd.buyMax ? 'max' : '');
    try {
      if (tasRunPhases && tasRunPhases.active && tasRunPhases.firstShopAction === null) {
        tasRunPhases.firstShopAction = csStats.frame;
      }
    } catch (_) {}
    const raw = await tasShopCall(cmd.action, cmd.slot, arg1, arg2);
    const p = parseShopResult(raw);
    return shopStatusFromParsed(cmd, p, raw);
  }
  // Accurate shop input sequence bridge (TAS_shopInput): starts the SWF-side
  // real-input driver and waits for its completion event/trace.
  async function tasShopInputCall(seqId, spec) {
    try {
      if (nativeMode) return await nativeCall('TAS_shopInput', String(seqId || ''), String(spec || ''));
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_shopInput', String(seqId || ''), String(spec || ''));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }
  function cancelActiveShopSequence() {
    try {
      if (!hasBridge()) return;
      if (nativeMode) { nativeCall('TAS_shopInput', 'cancel', 'cancel').catch(() => {}); return; }
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (api && typeof api.callExternalInterface === 'function') api.callExternalInterface('TAS_shopInput', 'cancel', 'cancel');
    } catch (_) {}
  }
  async function runAccurateShopSequence(cmd, timeoutMs) {
    const op = shopAccurateOpForCmd(cmd);
    if (!op) return { ok: false, msg: 'Shop input sequence: unsupported action ' + String(cmd && cmd.action || '') };
    const enc = (v) => encodeURIComponent(String(v == null ? '' : v));
    const itemArg = op === 'swap' ? (cmd.replace || '') : ((op === 'buy' || op === 'upgrade' || op === 'downgrade') ? (cmd.item || '') : '');
    const spec = 'op=' + enc(op) + ';slot=' + enc(cmd.slot || '') + ';item=' + enc(itemArg) + ';replace=' + enc(cmd.replace || '') + ';max=' + ((op === 'buy' && cmd.buyMax) ? '1' : '0');
    const seqId = 's' + (++tasShopSeqCounter).toString(36) + '_' + Date.now().toString(36);
    let timer = 0;
    const doneP = new Promise((resolve) => {
      const finish = (val) => { try { clearTimeout(timer); } catch (_) {} tasShopSeqPending.delete(seqId); resolve(val); };
      tasShopSeqPending.set(seqId, finish);
      timer = setTimeout(() => {
        if (!tasShopSeqPending.has(seqId)) return;
        tasShopSeqPending.delete(seqId);
        resolve({ seqId, result: 'err|msg=Shop input sequence timeout (no completion event from SWF shop driver)', trace: tasLastShopSeqTrace || '' });
      }, Math.max(2000, Number(timeoutMs) || 15000));
    });
    try {
      if (tasRunPhases && tasRunPhases.active && tasRunPhases.firstShopAction === null) {
        tasRunPhases.firstShopAction = csStats.frame;
      }
    } catch (_) {}
    const startRaw = await tasShopInputCall(seqId, spec);
    const sp = parseShopResult(startRaw);
    if (!sp.ok) {
      const finish = tasShopSeqPending.get(seqId);
      if (finish) finish({ seqId, result: 'err|msg=' + (sp.msg || startRaw || 'TAS_shopInput failed'), trace: '' });
    }
    const done = await doneP;
    const raw = String(done && done.result || '');
    const tr = String(done && done.trace || '');
    tasLastShopSeqTrace = tr;
    const p = parseShopResult(raw);
    const out = shopStatusFromParsed(cmd, p, raw);
    out.trace = tr;
    out.seqId = seqId;
    out.op = op;
    out.raw = raw;
    return out;
  }

  // -------------------------------------------------------------------------
  // Beta DAY launcher-phase bridge (TAS_day callback registered by the patched
  // MainMenu):
  //   player.callExternalInterface("TAS_day", action, a, b, c)
  // Actions: begin(launcher, mode, params) / state / cancel / angle / release.
  // The SWF driver runs on Main.guiTickSignal, waits for launcher-ready
  // (GameEngine + player, no cutscene, player.enableTicking false, active
  // launcher matches), then feeds virtual keys via Input.pressVirtualKey /
  // releaseVirtualKey for the launcher modes none / click / special. Tilt
  // launchers (TiltCannon/BigBertha) get model-predictive auto-aim steering
  // when DAY config has angle=<num>. Pilot/boost and abort fields are parsed
  // but not executed yet (launcher part only).
  // -------------------------------------------------------------------------
  async function tasDayCall(action, a, b, c) {
    try {
      if (nativeMode) return await nativeCall('TAS_day', String(action || ''), String(a || ''), String(b || ''), String(c || ''));
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_day', String(action || ''), String(a || ''), String(b || ''), String(c || ''));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }

  function testDisableObstaclesWindEnabled() {
    return !!($('testDisableObstaclesWind') && $('testDisableObstaclesWind').checked);
  }
  async function applyTestDisableObstaclesWind(opts) {
    const o = opts || {};
    const on = testDisableObstaclesWindEnabled();
    const stEl = $('testDisableObstaclesWindStatus');
    if (!hasBridge()) {
      if (stEl) stEl.textContent = on ? 'will disable obstacles + wind when bridge connects' : 'stock obstacles/wind';
      return { ok: false, msg: 'bridge not connected', pending: true };
    }
    let raw = '';
    try { raw = await tasObstaclesCall(on ? 'testoff' : 'teston', '', '', '', '', ''); } catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
    const p = parseShopResult(raw);
    if (p.ok) {
      if (stEl) stEl.textContent = on ? 'obstacles + wind OFF (testing only, not TAS-valid)' : 'stock obstacles/wind';
      if (!o.silent) setStatus(on ? 'Testing mode: obstacles disabled + wind off (not TAS-valid; uncheck to restore stock).' : 'Testing mode off: stock obstacles and wind restored.');
    } else {
      const msg = p.msg || raw || 'unknown';
      if (stEl) stEl.textContent = 'apply failed: ' + msg;
      if (!o.silent) setStatus('Testing obstacles+wind toggle failed: ' + msg);
    }
    return p;
  }

  function rngForceEnabled() {
    return !!$('forceRng')?.checked;
  }

  // System 2 realistic clean-path obstacle RNG (SWF-side natural spawn
  // selection): obstacles keep the stock altitude-weighted type distribution,
  // subclass AI/flip/size randomness and normal spawn cadence. The SWF only
  // applies rejection sampling to the normal obstacleSpawn angle jitter draw:
  // a legal uniform draw is accepted when it gives enough lateral clearance
  // from the current travel segment for the player + this obstacle, otherwise
  // another normal uniform draw is taken. Every consumed value is in-range and
  // follows the stock distribution; no impossible values are queued/forced.
  // Clean mode is cleared when the day returns to the shop; the Day Planner
  // target-day list (or planner RNG clean days=... targets) stays configured
  // and re-arms automatically on each matching day.
  const CLEAN_PATH_STREAMS = ['obstacleType', 'obstacleSpawn', 'obstacleFlip', 'obstacleAI'];
  let cleanPathTokenSeq = 0;
  function cleanDaysCompactLabel(days) {
    const a = (Array.isArray(days) ? days.slice() : []).sort((x, y) => x - y);
    const out = [];
    let i = 0;
    while (i < a.length) {
      let j = i;
      while (j + 1 < a.length && a[j + 1] === a[j] + 1) j++;
      out.push(i === j ? String(a[i]) : (a[i] + '-' + a[j]));
      i = j + 1;
    }
    return out.join(',');
  }
  // Parse a day target spec: "1", "1,2,5", "1-5", "1-3,5,7-9", or
  // all/*/every/any. Returns {ok, all, days, daySet, text, label} or error.
  function parseCleanDaySpec(raw) {
    const src = String(raw == null ? '' : raw).trim();
    const low = src.toLowerCase();
    if (!src) return { ok: false, error: 'empty day list' };
    if (/^(all|\*|every|any)$/.test(low)) {
      return { ok: true, all: true, days: [], daySet: new Set(), text: 'all', label: 'all days' };
    }
    const days = new Set();
    const parts = low.split(/[,\s;]+/).filter(Boolean);
    if (!parts.length) return { ok: false, error: 'empty day list' };
    for (const part of parts) {
      let m = part.match(/^(\d+)-(\d+)$/);
      if (m) {
        let a = Number(m[1]), b = Number(m[2]);
        if (!Number.isFinite(a) || !Number.isFinite(b) || a < 1 || b < 1) return { ok: false, error: 'day numbers must be >= 1: "' + part + '"' };
        if (a > b) { const t = a; a = b; b = t; }
        if (b - a > 5000) return { ok: false, error: 'day range too large: "' + part + '"' };
        for (let d = a; d <= b; d++) days.add(d);
      } else if (/^\d+$/.test(part)) {
        const d = Number(part);
        if (!Number.isFinite(d) || d < 1) return { ok: false, error: 'day numbers must be >= 1: "' + part + '"' };
        days.add(d);
      } else {
        return { ok: false, error: 'bad day token "' + part + '" (use 1,2,5 or 1-10 or all)' };
      }
      if (days.size > 5000) return { ok: false, error: 'too many target days (max 5000)' };
    }
    const arr = Array.from(days).sort((x, y) => x - y);
    if (!arr.length) return { ok: false, error: 'empty day list' };
    const text = cleanDaysCompactLabel(arr);
    return { ok: true, all: false, days: arr, daySet: new Set(arr), text, label: text };
  }
  function cleanSpecMatchesDay(spec, dayNum) {
    if (!spec || !spec.ok) return false;
    if (spec.all) return true;
    const n = Number(dayNum);
    if (!Number.isFinite(n)) return false;
    return spec.daySet ? spec.daySet.has(Math.trunc(n)) : false;
  }
  function cleanPathUiConfig() {
    const enabled = !!($('cleanPathEnabled') && $('cleanPathEnabled').checked);
    const raw = String(($('cleanPathDay') && $('cleanPathDay').value) != null ? $('cleanPathDay').value : '').trim();
    const spec = parseCleanDaySpec(raw);
    return { enabled, raw, spec, valid: !!spec.ok };
  }
  function cleanPathUiMatchesDay(dayNum) {
    const cfg = cleanPathUiConfig();
    return cfg.enabled && cfg.valid && cleanSpecMatchesDay(cfg.spec, dayNum);
  }
  function plannerCleanTargetForDay(dayNum) {
    const ui = cleanPathUiConfig();
    if (ui.enabled && ui.valid && cleanSpecMatchesDay(ui.spec, dayNum)) {
      return { match: true, source: 'ui-day', label: ui.spec.label, spec: ui.spec };
    }
    const ps = window.__tasPlannerCleanSpec;
    if (ps && ps.spec && ps.spec.ok && cleanSpecMatchesDay(ps.spec, dayNum)) {
      return { match: true, source: 'planner-days', label: ps.spec.label, spec: ps.spec };
    }
    return { match: false };
  }
  function cleanPathStatsFromFields(f) {
    const x = f || {};
    const numOr = (v, d) => { const n = Number(v); return Number.isFinite(n) ? n : d; };
    const logProb = numOr(x.cleanLogProb, 0);
    const prob = numOr(x.cleanProb, Math.exp(logProb));
    return {
      cleanPath: String(x.cleanPath || '0') === '1',
      spawns: numOr(x.cleanSpawns, 0),
      rejected: numOr(x.cleanRejected, 0),
      draws: numOr(x.cleanDraws, 0),
      logProb,
      prob,
      estSeedsWeb: prob * 536870912,
      angleMin: numOr(x.cleanAngleMin, 0),
      angleMax: numOr(x.cleanAngleMax, 0),
      clearanceMin: numOr(x.cleanClearanceMin, 0)
    };
  }
  function updateCleanPathUi() {
    const el = $('cleanPathStatus');
    if (!el) return;
    const st = window.__tasCleanPathState;
    const ui = cleanPathUiConfig();
    const ps = window.__tasPlannerCleanSpec;
    const lastText = () => {
      const lr = window.__tasCleanPathLastResult;
      if (lr && Number.isFinite(Number(lr.spawns))) {
        return 'last day ' + (lr.day != null ? lr.day : '?') + ': spawns=' + lr.spawns + ', rejected=' + lr.rejected + ', draws=' + lr.draws + ', prob=' + Number(lr.prob || 0).toExponential(3);
      }
      return '';
    };
    if (st && st.active) {
      el.textContent = 'ARMED (realistic natural obstacle RNG) for day ' + (st.day != null ? st.day : '?') + (st.power4 ? ' (Smashifier)' : '') + ' [' + st.source + (st.targetLabel ? ', targets ' + st.targetLabel : '') + ']';
    } else if (ui.enabled) {
      if (!ui.valid) el.textContent = 'invalid target days "' + ui.raw + '": ' + ui.spec.error;
      else if (!rngForceEnabled()) el.textContent = 'target days ' + ui.spec.label + ' need Force RNG checked';
      else el.textContent = 'will arm at END/DAY for target days ' + ui.spec.label;
    } else if (ps && ps.spec) {
      if (!rngForceEnabled()) el.textContent = 'planner target days ' + ps.spec.label + ' need Force RNG checked';
      else el.textContent = 'planner target days ' + ps.spec.label + ' (will arm at matching END/DAY)';
    } else {
      const lt = lastText();
      el.textContent = lt ? ('off (' + lt + ')') : 'off';
    }
  }
  async function armCleanPathRng(opts) {
    const o = opts || {};
    if (!rngForceEnabled()) {
      return { ok: false, msg: 'Realistic obstacle RNG (clean path) requires the Force RNG checkbox (enable it; warning: forcing RNG can invalidate a TAS)' };
    }
    let power4 = false;
    try {
      const mr = parseShopResult(await tasObstaclesCall('meta', '', '', '', '', ''));
      if (mr.ok && String((mr.fields || {}).power4 || '') === '1') power4 = true;
    } catch (_) {}
    const onRes = parseShopResult(await tasObstaclesCall('clean', 'on', '', '', '', ''));
    if (!onRes.ok) return { ok: false, msg: 'realistic obstacle clean mode enable failed: ' + (onRes.msg || '') };
    const token = ++cleanPathTokenSeq;
    const day = (o.day != null && Number.isFinite(Number(o.day))) ? Math.trunc(Number(o.day)) : null;
    const recipe = {
      mode: 'realistic-natural-rejection',
      obstacleType: 'stock altitude-weighted draw (unforced)',
      obstacleAI: 'stock per-class draws (unforced)',
      obstacleFlip: 'stock draw (unforced)',
      obstacleSpawn: 'stock distance draw (unforced); angle draw rejection-sampled only for lateral clearance',
      clearanceMargin: 80,
      maxClearanceClampFrac: 0.85,
      maxTries: 64,
      impossibleValuesForced: false,
      suppression: false
    };
    window.__tasCleanPathState = {
      active: true, token, day, power4, source: String(o.source || 'planner'),
      targetLabel: o.targetLabel ? String(o.targetLabel) : null,
      mode: 'realistic', streams: CLEAN_PATH_STREAMS.slice(), specs: [],
      recipe, at: Date.now()
    };
    updateCleanPathUi();
    return { ok: true, token, day, power4, targetLabel: window.__tasCleanPathState.targetLabel, mode: 'realistic', recipe, fields: onRes.fields };
  }
  async function clearCleanPathRng(opts) {
    const o = opts || {};
    const st = window.__tasCleanPathState;
    if (!st || !st.active) return { ok: true, cleared: 0 };
    if (o.token != null && Number(o.token) !== Number(st.token)) return { ok: true, skipped: true, cleared: 0 };
    window.__tasCleanPathState = null;
    let stats = null;
    try {
      const r = parseShopResult(await tasObstaclesCall('clean', 'off', '', '', '', ''));
      if (r.ok) stats = cleanPathStatsFromFields(r.fields || {});
    } catch (_) {}
    if (stats) {
      window.__tasCleanPathLastResult = Object.assign({
        day: st.day, token: st.token, source: st.source, power4: st.power4,
        targetLabel: st.targetLabel || null, at: Date.now()
      }, stats);
      try { window.__tasCleanPathLastResult.mode = 'realistic'; } catch (_) {}
      if (!Array.isArray(window.__tasCleanPathHistory)) window.__tasCleanPathHistory = [];
      window.__tasCleanPathHistory.push(Object.assign({}, window.__tasCleanPathLastResult));
      if (window.__tasCleanPathHistory.length > 200) window.__tasCleanPathHistory.shift();
    }
    updateCleanPathUi();
    return { ok: true, cleared: 1, day: st.day, stats, lastResult: window.__tasCleanPathLastResult || null };
  }

  // The DIY full-power RNG option (SWF-side natural phase selection):
  // TheDIY.pickNewPhase() keeps the stock good/weak/bad phase weights and
  // draws the phase-type uniform value from the "diy" stream. In full-power
  // mode that draw is rejection-sampled: ordinary in-range uniform values are
  // taken until one lands in the stock good-phase band (_loc6_ <= goodWeight).
  // Every accepted phase is therefore a normal stock good phase (power
  // 0.95..1.05, duration 100..220 game frames, stock distribution), with no
  // direct phase/power override and no impossible values. Stats count phases,
  // accepted/rejected draws, power range and the natural probability product
  // (fpLogProb/fpProb). Mode is cleared when the day returns to the shop;
  // the UI target-day list (or planner RNG diy days=... targets) stays
  // configured and re-arms automatically on each matching day.
  const DIY_FULL_POWER_STREAMS = ['diy'];
  let diyFullPowerTokenSeq = 0;
  function diyFullPowerUiConfig() {
    const enabled = !!($('diyFullPowerEnabled') && $('diyFullPowerEnabled').checked);
    const raw = String(($('diyFullPowerDay') && $('diyFullPowerDay').value) != null ? $('diyFullPowerDay').value : '').trim();
    const spec = parseCleanDaySpec(raw);
    return { enabled, raw, spec, valid: !!spec.ok };
  }
  function plannerDiyFullPowerTargetForDay(dayNum) {
    const ui = diyFullPowerUiConfig();
    if (ui.enabled && ui.valid && cleanSpecMatchesDay(ui.spec, dayNum)) {
      return { match: true, source: 'ui-day', label: ui.spec.label, spec: ui.spec };
    }
    const ps = window.__tasPlannerDiySpec;
    if (ps && ps.spec && ps.spec.ok && cleanSpecMatchesDay(ps.spec, dayNum)) {
      return { match: true, source: 'planner-days', label: ps.spec.label, spec: ps.spec };
    }
    return { match: false };
  }
  function diyFullPowerStatsFromFields(f) {
    const x = f || {};
    const numOr = (v, d) => { const n = Number(v); return Number.isFinite(n) ? n : d; };
    const logProb = numOr(x.fpLogProb, 0);
    const prob = numOr(x.fpProb, Math.exp(logProb));
    return {
      fullPower: String(x.fullPower || '0') === '1',
      phases: numOr(x.fpPhases, 0),
      good: numOr(x.fpGood, 0),
      weak: numOr(x.fpWeak, 0),
      bad: numOr(x.fpBad, 0),
      draws: numOr(x.fpDraws, 0),
      rejected: numOr(x.fpRejected, 0),
      fallbacks: numOr(x.fpFallbacks, 0),
      logProb,
      prob,
      estSeedsWeb: prob * 536870912,
      powerMin: numOr(x.fpPowerMin, 0),
      powerMax: numOr(x.fpPowerMax, 0),
      lastPower: numOr(x.fpLastPower, 0),
      lastDuration: numOr(x.fpLastDuration, 0)
    };
  }
  function updateDiyFullPowerUi() {
    const el = $('diyFullPowerStatus');
    if (!el) return;
    const st = window.__tasDiyFullPowerState;
    const ui = diyFullPowerUiConfig();
    const ps = window.__tasPlannerDiySpec;
    const lastText = () => {
      const lr = window.__tasDiyFullPowerLastResult;
      if (lr && Number.isFinite(Number(lr.phases))) {
        return 'last day ' + (lr.day != null ? lr.day : '?') + ': phases=' + lr.phases + ', good=' + lr.good + ', rejected=' + lr.rejected + ', prob=' + Number(lr.prob || 0).toExponential(3);
      }
      return '';
    };
    if (st && st.active) {
      el.textContent = 'ARMED (The DIY full power, natural good phases) for day ' + (st.day != null ? st.day : '?') + ' [' + st.source + (st.targetLabel ? ', targets ' + st.targetLabel : '') + ']';
    } else if (ui.enabled) {
      if (!ui.valid) el.textContent = 'invalid target days "' + ui.raw + '": ' + ui.spec.error;
      else if (!rngForceEnabled()) el.textContent = 'target days ' + ui.spec.label + ' need Force RNG checked';
      else el.textContent = 'will arm at END/DAY for target days ' + ui.spec.label;
    } else if (ps && ps.spec) {
      if (!rngForceEnabled()) el.textContent = 'planner target days ' + ps.spec.label + ' need Force RNG checked';
      else el.textContent = 'planner target days ' + ps.spec.label + ' (will arm at matching END/DAY)';
    } else {
      const lt = lastText();
      el.textContent = lt ? ('off (' + lt + ')') : 'off';
    }
  }
  async function armDiyFullPowerRng(opts) {
    const o = opts || {};
    if (!rngForceEnabled()) {
      return { ok: false, msg: 'The DIY full power option requires the Force RNG checkbox (enable it; warning: forcing RNG can invalidate a TAS)' };
    }
    const onRes = parseShopResult(await tasRngCall('diyfull', 'on', '', ''));
    if (!onRes.ok) return { ok: false, msg: 'The DIY full power enable failed: ' + (onRes.msg || '') };
    const token = ++diyFullPowerTokenSeq;
    const day = (o.day != null && Number.isFinite(Number(o.day))) ? Math.trunc(Number(o.day)) : null;
    const recipe = {
      mode: 'natural-good-phase-rejection',
      stream: 'diy',
      phaseType: 'stock good/weak/bad weights kept; uniform type draw rejection-sampled until good-phase band',
      powerRange: '0.95..1.05 (stock good range, natural draw)',
      durationRange: '100..220 game frames (GOOD_DURATION * 0.5..1.1)',
      maxTries: 64,
      directPhaseOverride: false,
      impossibleValuesForced: false
    };
    window.__tasDiyFullPowerState = {
      active: true, token, day, source: String(o.source || 'planner'),
      targetLabel: o.targetLabel ? String(o.targetLabel) : null,
      mode: 'natural-good-phases', streams: DIY_FULL_POWER_STREAMS.slice(), recipe, at: Date.now()
    };
    updateDiyFullPowerUi();
    return { ok: true, token, day, targetLabel: window.__tasDiyFullPowerState.targetLabel, mode: 'natural-good-phases', recipe, fields: onRes.fields };
  }
  async function clearDiyFullPowerRng(opts) {
    const o = opts || {};
    const st = window.__tasDiyFullPowerState;
    if (!st || !st.active) return { ok: true, cleared: 0 };
    if (o.token != null && Number(o.token) !== Number(st.token)) return { ok: true, skipped: true, cleared: 0 };
    window.__tasDiyFullPowerState = null;
    let stats = null;
    try {
      const r = parseShopResult(await tasRngCall('diyfull', 'off', '', ''));
      if (r.ok) stats = diyFullPowerStatsFromFields(r.fields || {});
    } catch (_) {}
    if (stats) {
      window.__tasDiyFullPowerLastResult = Object.assign({
        day: st.day, token: st.token, source: st.source,
        targetLabel: st.targetLabel || null, at: Date.now()
      }, stats);
      try { window.__tasDiyFullPowerLastResult.mode = 'natural-good-phases'; } catch (_) {}
      if (!Array.isArray(window.__tasDiyFullPowerHistory)) window.__tasDiyFullPowerHistory = [];
      window.__tasDiyFullPowerHistory.push(Object.assign({}, window.__tasDiyFullPowerLastResult));
      if (window.__tasDiyFullPowerHistory.length > 200) window.__tasDiyFullPowerHistory.shift();
    }
    updateDiyFullPowerUi();
    return { ok: true, cleared: 1, day: st.day, stats, lastResult: window.__tasDiyFullPowerLastResult || null };
  }

  // -------------------------------------------------------------------------
  // Per-START RNG options (planner START tokens)
  // The START line's forceRng / cleanPath / diyFullPower tokens apply the same
  // UI checkbox + target-day settings a user would set manually, for that
  // START/save. Auto-applied values are remembered so (a) a later START in the
  // same plan that omits an option restores the user's previous manual UI
  // value for that new save, and (b) the next plannerRun/Attempt Batch attempt
  // starts from the user's manual checkbox state before applying its own
  // START options. If the user edits a checkbox manually while an auto value
  // is active, the manual edit is respected (not overwritten on restore).
  // -------------------------------------------------------------------------
  let startRngAutoState = null;
  function startRngOptionSnapshot() {
    return {
      forceRng: !!($('forceRng') && $('forceRng').checked),
      cleanPathEnabled: !!($('cleanPathEnabled') && $('cleanPathEnabled').checked),
      cleanPathDay: $('cleanPathDay') ? String($('cleanPathDay').value || '') : '',
      diyFullPowerEnabled: !!($('diyFullPowerEnabled') && $('diyFullPowerEnabled').checked),
      diyFullPowerDay: $('diyFullPowerDay') ? String($('diyFullPowerDay').value || '') : '',
    };
  }
  async function setForceRngUiChecked(on, opts) {
    const o = opts || {};
    const cb = $('forceRng');
    if (!cb) return { ok: false, msg: 'Force RNG checkbox not found' };
    const was = !!cb.checked;
    cb.checked = !!on;
    if (on) {
      if (!o.silent && !was) setStatus('Force RNG enabled - WARNING: forcing RNG can invalidate a TAS.' + (o.statusSuffix || ''));
    } else {
      // Same side effects as manually unchecking the Force RNG checkbox:
      // clear armed clean-path / DIY state and all SWF RNG streams/seeds.
      try { window.__tasArmedRandomDay = null; } catch (_) {}
      try { window.__tasCleanPathState = null; } catch (_) {}
      try { window.__tasPlannerCleanSpec = null; } catch (_) {}
      try { window.__tasDiyFullPowerState = null; } catch (_) {}
      try { window.__tasPlannerDiySpec = null; } catch (_) {}
      try { window.RuffleSeedHarness?.clear?.(); } catch (_) {}
      try { await tasRngCall('off', '', '', ''); } catch (_) {}
      if (!o.silent) setStatus('Force RNG disabled (SWF RNG streams cleared; using native Math.random).' + (o.statusSuffix || ''));
    }
    try { syncRuffleSeedUi(); } catch (_) {}
    try { updateCleanPathUi(); } catch (_) {}
    try { updateDiyFullPowerUi(); } catch (_) {}
    return { ok: true };
  }
  async function restoreStartRngOption(key, opts) {
    const o = opts || {};
    if (!startRngAutoState || !startRngAutoState[key]) return { restored: false };
    const rec = startRngAutoState[key];
    const snap = startRngOptionSnapshot();
    if (key === 'forceRng') {
      const currentlyAuto = (snap.forceRng === !!rec.appliedChecked);
      delete startRngAutoState[key];
      if (currentlyAuto && (snap.forceRng !== !!rec.prevChecked)) {
        await setForceRngUiChecked(!!rec.prevChecked, { silent: true });
        return { restored: true, value: !!rec.prevChecked };
      }
      return { restored: false };
    }
    if (key === 'cleanPath') {
      const currentlyAuto = (snap.cleanPathEnabled === !!rec.appliedEnabled && snap.cleanPathDay === String(rec.appliedDay == null ? '' : rec.appliedDay));
      delete startRngAutoState[key];
      if (currentlyAuto) {
        const cb = $('cleanPathEnabled');
        if (cb) cb.checked = !!rec.prevEnabled;
        const dayEl = $('cleanPathDay');
        if (dayEl) dayEl.value = String(rec.prevDay == null ? '' : rec.prevDay);
        try { updateCleanPathUi(); } catch (_) {}
        return { restored: true, enabled: !!rec.prevEnabled };
      }
      return { restored: false };
    }
    if (key === 'diyFullPower') {
      const currentlyAuto = (snap.diyFullPowerEnabled === !!rec.appliedEnabled && snap.diyFullPowerDay === String(rec.appliedDay == null ? '' : rec.appliedDay));
      delete startRngAutoState[key];
      if (currentlyAuto) {
        const cb = $('diyFullPowerEnabled');
        if (cb) cb.checked = !!rec.prevEnabled;
        const dayEl = $('diyFullPowerDay');
        if (dayEl) dayEl.value = String(rec.prevDay == null ? '' : rec.prevDay);
        try { updateDiyFullPowerUi(); } catch (_) {}
        return { restored: true, enabled: !!rec.prevEnabled };
      }
      return { restored: false };
    }
    return { restored: false };
  }
  async function restoreAutoStartRngOptions(opts) {
    if (!startRngAutoState) return { ok: true, restored: [] };
    const restored = [];
    if (startRngAutoState.cleanPath) {
      const r = await restoreStartRngOption('cleanPath', opts);
      if (r.restored) restored.push('cleanPath');
    }
    if (startRngAutoState.diyFullPower) {
      const r = await restoreStartRngOption('diyFullPower', opts);
      if (r.restored) restored.push('diyFullPower');
    }
    if (startRngAutoState.forceRng) {
      const r = await restoreStartRngOption('forceRng', opts);
      if (r.restored) restored.push('forceRng');
    }
    if (startRngAutoState && Object.keys(startRngAutoState).length === 0) startRngAutoState = null;
    return { ok: true, restored };
  }
  async function applyStartRngOptions(startCfg, opts) {
    const o = opts || {};
    const cfg = startCfg || {};
    if (cfg.error) return { ok: false, msg: cfg.error };
    const hasForce = cfg.forceRng !== undefined;
    const hasClean = cfg.cleanPath !== undefined;
    const hasDiy = cfg.diyFullPower !== undefined;
    const cleanOn = !!(hasClean && cfg.cleanPath && cfg.cleanPath.enabled);
    const diyOn = !!(hasDiy && cfg.diyFullPower && cfg.diyFullPower.enabled);
    let forceWanted = cfg.forceRng;
    let forceAutoForRng = false;
    if (forceWanted === false && (cleanOn || diyOn)) {
      return { ok: false, msg: 'forceRng=off conflicts with obstacle/DIY RNG manipulation (it requires Force RNG on)' };
    }
    if (forceWanted === undefined && (cleanOn || diyOn)) {
      forceWanted = true;
      forceAutoForRng = true;
    }
    const applyForce = hasForce || forceAutoForRng;
    if (startRngAutoState == null) startRngAutoState = {};
    // Reset previously auto-applied options that this START does not specify
    // back to the user's manual UI values (per-START/save scoping).
    if (!applyForce) await restoreStartRngOption('forceRng', { silent: true });
    if (!hasClean) await restoreStartRngOption('cleanPath', { silent: true });
    if (!hasDiy) await restoreStartRngOption('diyFullPower', { silent: true });
    const snap = startRngOptionSnapshot();
    if (applyForce) {
      if (!startRngAutoState.forceRng) startRngAutoState.forceRng = { prevChecked: !!snap.forceRng };
      startRngAutoState.forceRng.appliedChecked = !!forceWanted;
      await setForceRngUiChecked(!!forceWanted, { silent: true });
    }
    if (hasClean) {
      if (!startRngAutoState.cleanPath) startRngAutoState.cleanPath = { prevEnabled: !!snap.cleanPathEnabled, prevDay: snap.cleanPathDay };
      const dayEl = $('cleanPathDay');
      if (cfg.cleanPath.enabled && dayEl) dayEl.value = String(cfg.cleanPath.raw || 'all');
      const cb = $('cleanPathEnabled');
      if (cb) cb.checked = !!cfg.cleanPath.enabled;
      if (!cfg.cleanPath.enabled) {
        try { window.__tasPlannerCleanSpec = null; } catch (_) {}
        try { await clearCleanPathRng(); } catch (_) {}
      }
      startRngAutoState.cleanPath.appliedEnabled = !!cfg.cleanPath.enabled;
      startRngAutoState.cleanPath.appliedDay = dayEl ? String(dayEl.value || '') : '';
      try { updateCleanPathUi(); } catch (_) {}
    }
    if (hasDiy) {
      if (!startRngAutoState.diyFullPower) startRngAutoState.diyFullPower = { prevEnabled: !!snap.diyFullPowerEnabled, prevDay: snap.diyFullPowerDay };
      const dayEl = $('diyFullPowerDay');
      if (cfg.diyFullPower.enabled && dayEl) dayEl.value = String(cfg.diyFullPower.raw || 'all');
      const cb = $('diyFullPowerEnabled');
      if (cb) cb.checked = !!cfg.diyFullPower.enabled;
      if (!cfg.diyFullPower.enabled) {
        try { window.__tasPlannerDiySpec = null; } catch (_) {}
        try { await clearDiyFullPowerRng(); } catch (_) {}
      }
      startRngAutoState.diyFullPower.appliedEnabled = !!cfg.diyFullPower.enabled;
      startRngAutoState.diyFullPower.appliedDay = dayEl ? String(dayEl.value || '') : '';
      try { updateDiyFullPowerUi(); } catch (_) {}
    }
    if (startRngAutoState && Object.keys(startRngAutoState).length === 0) startRngAutoState = null;
    const summary = startRngOptionsSummary(cfg);
    const applied = {
      source: String(o.source || 'start'),
      line: cfg.rawLine || cfg.line || '',
      forceRng: forceWanted,
      forceRngAutoFromRngOption: forceAutoForRng,
      cleanPath: hasClean ? { enabled: !!cfg.cleanPath.enabled, raw: cfg.cleanPath.raw || '', label: cfg.cleanPath.label || '' } : null,
      diyFullPower: hasDiy ? { enabled: !!cfg.diyFullPower.enabled, raw: cfg.diyFullPower.raw || '', label: cfg.diyFullPower.label || '' } : null,
      summary,
      at: Date.now()
    };
    window.__tasStartRngOptions = applied;
    return { ok: true, applied: true, summary, forceRng: forceWanted, forceRngAuto: forceAutoForRng, cleanPath: applied.cleanPath, diyFullPower: applied.diyFullPower };
  }

  async function tasRngCall(action, a, b, c) {
    try {
      const act = String(action || '').trim().toLowerCase();
      // "Split" RNG handling: normal TAS runs use the stock native Math.random()
      // passthrough. Seeding/queueing/arming outcomes is only allowed while the
      // Force RNG checkbox is checked (explicit opt-in with TAS-invalidating warning).
      if ((act === 'seed' || act === 'queue' || act === 'arm') && !rngForceEnabled()) {
        return 'err|msg=Force RNG checkbox is off (enable it to force RNG; warning: can invalidate a TAS)';
      }
      if (nativeMode) return await nativeCall('TAS_rng', String(action || ''), String(a || ''), String(b || ''), String(c || ''));
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_rng', String(action || ''), String(a || ''), String(b || ''), String(c || ''));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }

  async function tasProfileCall(action, a, b, c) {
    try {
      if (nativeMode) return await nativeCall('TAS_profile', String(action || ''), String(a || ''), String(b || ''), String(c || ''));
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_profile', String(action || ''), String(a || ''), String(b || ''), String(c || ''));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }

  async function tasPackCall(action, a, b, c) {
    try {
      if (nativeMode) return await nativeCall('TAS_pack', String(action || ''), String(a == null ? '' : a), String(b == null ? '' : b), String(c == null ? '' : c));
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_pack', String(action || ''), String(a == null ? '' : a), String(b == null ? '' : b), String(c == null ? '' : c));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }

  async function tasSpaceCall(action, a, b, c) {
    try {
      if (nativeMode) return await nativeCall('TAS_space', String(action || ''), String(a == null ? '' : a), String(b == null ? '' : b), String(c == null ? '' : c));
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_space', String(action || ''), String(a == null ? '' : a), String(b == null ? '' : b), String(c == null ? '' : c));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }

  async function tasExitCall(action, a, b, c) {
    try {
      if (nativeMode) return await nativeCall('TAS_exit', String(action || ''), String(a == null ? '' : a), String(b == null ? '' : b), String(c == null ? '' : c));
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_exit', String(action || ''), String(a == null ? '' : a), String(b == null ? '' : b), String(c == null ? '' : c));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }

  async function tasSavesCall(action, a, b, c) {
    try {
      if (nativeMode) return await nativeCall('TAS_saves', String(action || ''), String(a == null ? '' : a), String(b == null ? '' : b), String(c == null ? '' : c));
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_saves', String(action || ''), String(a == null ? '' : a), String(b == null ? '' : b), String(c == null ? '' : c));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }

  async function tasCutsceneFinishCall(action) {
    try {
      if (nativeMode) return await nativeCall('TAS_cutsceneFinish', String(action || 'run'), '', '', '');
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_cutsceneFinish', String(action || 'run'), '', '', '');
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }

  // Delete Save confirmation preference ("Don't ask again") stored in
  // localStorage so it survives reloads. The custom modal replaces
  // window.confirm because native dialogs cannot host the opt-out checkbox.
  const DELETE_SAVE_NO_CONFIRM_KEY = 'ltf3_tas_delete_save_no_confirm';
  function getDeleteSaveNoConfirmPref() {
    try { return localStorage.getItem(DELETE_SAVE_NO_CONFIRM_KEY) === '1'; } catch (_) { return false; }
  }
  function syncDeleteSaveNoConfirmUi() {
    const on = getDeleteSaveNoConfirmPref();
    if ($('deleteSaveNoConfirm')) $('deleteSaveNoConfirm').checked = on;
  }
  function setDeleteSaveNoConfirmPref(on) {
    try {
      if (on) localStorage.setItem(DELETE_SAVE_NO_CONFIRM_KEY, '1');
      else localStorage.removeItem(DELETE_SAVE_NO_CONFIRM_KEY);
    } catch (_) {}
    syncDeleteSaveNoConfirmUi();
  }
  function confirmDeleteSaveWeb(slot, source) {
    return new Promise((resolve) => {
      if (getDeleteSaveNoConfirmPref()) { resolve(true); return; }
      const overlay = $('deleteConfirmOverlay');
      const okBtn = $('btnDeleteConfirmOk');
      const cancelBtn = $('btnDeleteConfirmCancel');
      const dontAsk = $('deleteConfirmDontAsk');
      if (!overlay || !okBtn || !cancelBtn) {
        resolve(window.confirm('Delete save slot ' + slot + ' (' + source + ') and return to the main menu?'));
        return;
      }
      const textEl = $('deleteConfirmText');
      if (textEl) textEl.textContent = 'Delete save slot ' + slot + ' (' + source + ') and return to the main menu?';
      if (dontAsk) dontAsk.checked = false;
      const cleanup = () => {
        overlay.hidden = true;
        okBtn.onclick = null;
        cancelBtn.onclick = null;
        overlay.onclick = null;
        document.removeEventListener('keydown', onKey, true);
      };
      const finish = (confirmed) => {
        cleanup();
        if (confirmed && dontAsk && dontAsk.checked) setDeleteSaveNoConfirmPref(true);
        resolve(!!confirmed);
      };
      const onKey = (e) => {
        if (e.key === 'Escape') { e.preventDefault(); finish(false); }
        else if (e.key === 'Enter') { e.preventDefault(); finish(true); }
      };
      okBtn.onclick = () => finish(true);
      cancelBtn.onclick = () => finish(false);
      overlay.onclick = (e) => { if (e.target === overlay) finish(false); };
      document.addEventListener('keydown', onKey, true);
      overlay.hidden = false;
      try { cancelBtn.focus(); } catch (_) {}
    });
  }

  async function deleteSaveAndReturnToMenu() {
    if (!hasBridge()) { setStatus('Delete save failed: bridge not connected (load the modded SWF first)'); return false; }
    let slot = null, source = '';
    try {
      const planText = $('plannerText') ? String($('plannerText').value || '') : '';
      const rawLines = planText.split(/\r?\n/).map(s => s.trim()).filter(s => s && !s.startsWith('#') && !s.startsWith('//'));
      const lines = applyStartFromHereMarker(rawLines).lines;
      const startLine = lines.find(l => /^start(\s|$)/i.test(l));
      if (startLine) {
        const cfg = parseStartLine(startLine);
        if (cfg && Number.isFinite(Number(cfg.slot)) && cfg.slot >= 1 && cfg.slot <= 6) {
          slot = Number(cfg.slot);
          source = 'planner START line';
        }
      }
    } catch (_) {}
    let swfState = null;
    try {
      const raw = await tasSavesCall('state', '', '', '');
      const pr = parseShopResult(raw);
      if (pr.ok) swfState = pr.fields || {};
    } catch (_) {}
    if (slot === null) {
      const used = swfState && swfState.used ? String(swfState.used).split(',').map(s => Number(s)) : [];
      const cur = swfState ? Number(swfState.currentSlot) : NaN;
      if (Number.isFinite(cur) && cur >= 1 && cur <= 6 && used.includes(cur)) {
        slot = cur; source = 'most recently used slot';
      } else if (lastUsedSaveSlot !== null && lastUsedSaveSlot >= 1 && lastUsedSaveSlot <= 6) {
        slot = lastUsedSaveSlot; source = 'last used slot';
      }
    }
    if (slot === null) {
      setStatus('Delete save failed: no save slot found (add a START line with slot 1-6 or load a save first)');
      return false;
    }
    const confirmed = await confirmDeleteSaveWeb(slot, source);
    if (!confirmed) {
      setStatus('Delete save cancelled.');
      return false;
    }
    if (window.__tasPlannerRunning || window.__tasPlannerArmed) {
      try { await plannerStop(); } catch (_) {}
    }
    const raw = await tasSavesCall('delete', String(slot), '', '');
    const pr = parseShopResult(raw);
    if (!pr.ok) {
      setStatus('Delete save failed: ' + (pr.msg || raw || 'unknown error'));
      return false;
    }
    lastUsedSaveSlot = null;
    try { window.__tasPlannerArmed = null; window.__tasPlannerLog = null; window.__tasPlannerRunning = false; window.__tasPlannerError = null; } catch (_) {}
    setStatus('Deleted save slot ' + slot + ' (' + source + ') and returned to main menu.');
    setTimeout(refreshBridgeState, 150);
    return true;
  }

  async function tasObstaclesCall(action, a, b, c, d, e) {
    try {
      if (nativeMode) return await nativeCall('TAS_obstacles', String(action || ''), String(a == null ? '' : a), String(b == null ? '' : b), String(c == null ? '' : c), String(d == null ? '' : d), String(e == null ? '' : e));
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_obstacles', String(action || ''), String(a == null ? '' : a), String(b == null ? '' : b), String(c == null ? '' : c), String(d == null ? '' : d), String(e == null ? '' : e));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (err) {
      return 'err|msg=' + String((err && err.message) || err);
    }
  }

  function normalizeDayLauncher(name) {
    let n = String(name == null ? '' : name).trim().toLowerCase().replace(/\s+/g, ' ');
    if (!n) return '';
    if (n === 'omega coil' || n === 'omegacoil') return 'coil';
    if (n === 'launch pad' || n === 'launchpad') return 'launchpad';
    if (n === 'empty' || n === 'emptylauncher') return 'emptylauncher';
    if (n === 'kick starter' || n === 'kickstarter' || n === 'kick') return 'catapult';
    if (n === 'tilt' || n === 'tilt cannon' || n === 'tiltcannon') return 'tiltcannon';
    if (n === 'big bertha' || n === 'bigbertha') return 'bigbertha';
    if (n === 'powder cannon' || n === 'cannonpowder' || n === 'powder') return 'cannonpowder';
    if (n === 'steamshot' || n === 'steam launcher' || n === 'steamlauncher') return 'steamlauncher';
    if (n === 'alien bait' || n === 'ufo') return 'ufo';
    if (n === 'orbital cannon' || n === 'orbitalcannon' || n === 'orbital') return 'orbital';
    if (n === 'russian roulette' || n === 'russianroulette' || n === 'roulette') return 'russianroulette';
    if (n === 'explosives' || n === 'explosive') return 'explosive';
    if (n === 'nuclear reactor' || n === 'nuclearreactor' || n === 'nuclear') return 'nuclearreactor';
    return n;
  }

  function parseDayBool(v, dflt) {
    if (v === undefined || v === null) return !!dflt;
    if (typeof v === 'boolean') return v;
    const s = String(v).trim().toLowerCase();
    if (s === '1' || s === 'true' || s === 'yes' || s === 'on' || s === 'all') return true;
    if (s === '0' || s === 'false' || s === 'no' || s === 'off' || s === 'none' || s === '') return false;
    return !!dflt;
  }

  function parseDayPilot(raw) {
    if (!raw || (raw.pilot === undefined && raw.dayPilot === undefined)) return null;
    let p = raw.pilot !== undefined ? raw.pilot : raw.dayPilot;
    if (typeof p === 'string') {
      const s = p.trim();
      if (!s) return {};
      if (s.startsWith('{')) {
        try { p = JSON.parse(s); } catch (_) { p = {}; }
      } else {
        const obj = {};
        for (const tok of s.split(/[\s,]+/).filter(Boolean)) {
          const eq = tok.indexOf('=');
          if (eq >= 1) obj[tok.slice(0, eq).toLowerCase()] = tok.slice(eq + 1);
          else obj[tok.toLowerCase()] = 'true';
        }
        p = obj;
      }
    }
    if (!p || typeof p !== 'object') return {};
    return p;
  }

  function parseDayAbort(raw) {
    const present = !!(raw && (raw.abort !== undefined || raw.abortAfter !== undefined || raw.abortEnabled !== undefined));
    let enabled = false, after = -1;
    if (!present) return { present: false, enabled: false, after: -1 };
    let ab = raw.abort;
    if (typeof ab === 'string') {
      const s = ab.trim();
      if (s.startsWith('{')) { try { ab = JSON.parse(s); } catch (_) { ab = s; } }
      else if (s !== '' && Number.isFinite(Number(s))) ab = Number(s);
      else ab = parseDayBool(s, false);
    }
    if (typeof ab === 'boolean') {
      enabled = ab;
      after = ab ? 50 : -1;
    } else if (typeof ab === 'number' && Number.isFinite(ab)) {
      enabled = true;
      after = Math.trunc(ab);
    } else if (ab && typeof ab === 'object') {
      enabled = ab.enabled !== undefined ? parseDayBool(ab.enabled, true) : true;
      const av = ab.after !== undefined ? ab.after : (ab.frame !== undefined ? ab.frame : (ab.frames !== undefined ? ab.frames : (enabled ? 50 : -1)));
      after = Math.trunc(Number(av));
      if (!Number.isFinite(after)) after = enabled ? 50 : -1;
    }
    if (raw.abortAfter !== undefined && raw.abortAfter !== null) {
      const n = Math.trunc(Number(raw.abortAfter));
      if (Number.isFinite(n)) { after = n; if (n >= 0) enabled = true; }
    }
    if (raw.abortEnabled !== undefined) enabled = parseDayBool(raw.abortEnabled, enabled);
    if (after < -1) after = -1;
    if (after < 0) enabled = false;
    return { present: true, enabled, after };
  }

  function appendDayPilotParams(parts, p) {
    if (p === null) return;
    const get = (a, b) => p[a] !== undefined ? p[a] : p[b];
    const enabled = p.enabled !== undefined ? parseDayBool(p.enabled, true) : true;
    parts.push('pilot=' + (enabled ? 1 : 0));
    const tiltV = get('tilt', 'target');
    if (tiltV !== undefined) {
      const tl = String(tiltV).trim().toLowerCase();
      if (tl === '' || tl === 'off' || tl === 'none' || tl === 'up') parts.push('ptilt=0');
      else { const n = Number(tiltV); parts.push('ptilt=' + (Number.isFinite(n) ? n : 0)); }
    }
    if (p.deadband !== undefined) { const n = Number(p.deadband); if (Number.isFinite(n)) parts.push('pdeadband=' + n); }
    const bsV = get('boostOnStart', 'boostStart');
    if (bsV !== undefined) parts.push('pbooststart=' + (parseDayBool(bsV, false) ? 1 : 0));
    const bmV = get('boosts', 'boostMask');
    if (bmV !== undefined) {
      const bl = String(bmV).trim().toLowerCase();
      let mask = 0;
      if (bl === '' || bl === 'all') mask = 15;
      else {
        if (bl.indexOf('1') >= 0) mask |= 1;
        if (bl.indexOf('2') >= 0) mask |= 2;
        if (bl.indexOf('3') >= 0) mask |= 4;
        if (bl.indexOf('4') >= 0) mask |= 8;
        if (mask === 0) { const nm = Number(bmV); mask = (Number.isFinite(nm) && nm > 0) ? (Math.trunc(nm) & 15) : 15; }
      }
      parts.push('pboostmask=' + mask);
    }
    if (p.boostMode !== undefined) parts.push('pboostmode=' + (String(p.boostMode).trim().toLowerCase() === 'hold' ? 'hold' : 'tap'));
    if (p.boostDuration !== undefined) {
      let d = Math.trunc(Number(p.boostDuration));
      if (!Number.isFinite(d)) d = 20;
      d = Math.max(1, Math.min(3600, d));
      parts.push('pboostdur=' + d);
    }
    const hkV = get('heightK', 'height');
    if (hkV !== undefined) {
      const hl = String(hkV).trim().toLowerCase();
      if (hl === '' || hl === 'off' || hl === 'none' || hl === 'nan') parts.push('pheightk=off');
      else { const n = Number(hkV); parts.push('pheightk=' + (Number.isFinite(n) ? n : 'off')); }
    }
    const tV = get('time', 'boostTime');
    if (tV !== undefined) {
      const tl = String(tV).trim().toLowerCase();
      if (tl === '' || tl === 'off' || tl === 'none' || tl === 'nan') parts.push('ptime=off');
      else { const n = Number(tV); parts.push('ptime=' + (Number.isFinite(n) ? Math.trunc(n) : 'off')); }
    }
    const fV = get('fuel', 'boostFuel');
    if (fV !== undefined) parts.push('pfuel=' + (parseDayBool(fV, false) ? 1 : 0));
    const sV = get('speed', 'speedThreshold');
    if (sV !== undefined) {
      const sl = String(sV).trim().toLowerCase();
      if (sl === '' || sl === 'off' || sl === 'none' || sl === 'nan') parts.push('pspeed=off');
      else { const n = Number(sV); parts.push('pspeed=' + (Number.isFinite(n) ? n : 'off')); }
    }
  }

  function parseDayLine(line) {
    const s = String(line || '').trim();
    const rest = s.replace(/^DAY\b/i, '').trim();
    if (!rest) return { error: 'DAY line missing config' };
    let raw = null;
    if (rest.startsWith('{')) {
      try { raw = JSON.parse(rest); } catch (e) { return { error: 'DAY bad JSON: ' + e.message }; }
      if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return { error: 'DAY JSON must be an object' };
    } else {
      raw = {};
      const mEv = rest.match(/\bevents\s*=/i);
      let main = rest;
      if (mEv) {
        main = rest.slice(0, mEv.index).trim();
        const evStr = rest.slice(mEv.index + mEv[0].length).trim();
        try { raw.events = JSON.parse(evStr); } catch (e) { return { error: 'DAY bad events JSON: ' + e.message }; }
      }
      const tokens = main.split(/\s+/).filter(Boolean);
      if (!tokens.length) return { error: 'DAY line missing launcher' };
      raw.launcher = tokens[0];
      let idx = 1;
      if (idx < tokens.length && tokens[idx].indexOf('=') < 0) { raw.mode = tokens[idx]; idx++; }
      for (; idx < tokens.length; idx++) {
        const tok = tokens[idx];
        const eq = tok.indexOf('=');
        if (eq > 0) {
          const k = tok.slice(0, eq).toLowerCase();
          let v = tok.slice(eq + 1);
          if (v === '' && idx + 1 < tokens.length && tokens[idx + 1].indexOf('=') < 0) v = tokens[++idx];
          raw[k] = v;
        }
      }
    }
    const cfg = {};
    cfg.launcherRaw = String(raw.launcher !== undefined ? raw.launcher : (raw.name !== undefined ? raw.name : '')).trim();
    cfg.launcher = normalizeDayLauncher(cfg.launcherRaw);
    const modeGiven = raw.mode !== undefined && raw.mode !== null && String(raw.mode).trim() !== '';
    cfg.mode = modeGiven ? (String(raw.mode).trim().toLowerCase() || 'none') : 'none';
    cfg.random = raw.random === true || /^(true|1|yes|on)$/i.test(String(raw.random !== undefined ? raw.random : ''));
    cfg.randomLauncherRaw = String(raw.randomLauncher !== undefined ? raw.randomLauncher : '').trim();
    cfg.randomLauncher = normalizeDayLauncher(cfg.randomLauncherRaw);
    if (cfg.mode === 'random') cfg.random = true;
    if (!['none', 'click', 'special', 'random'].includes(cfg.mode)) return { error: 'DAY unknown mode "' + raw.mode + '"' };
    if (cfg.random) {
      if (!cfg.randomLauncherRaw) cfg.randomLauncherRaw = cfg.launcherRaw;
      cfg.randomLauncher = normalizeDayLauncher(cfg.randomLauncherRaw);
      if (!cfg.randomLauncherRaw) return { error: 'DAY random requires randomLauncher (russianRoulette, explosive, nuclearReactor)' };
      if (!['russianroulette', 'explosive', 'nuclearreactor'].includes(cfg.randomLauncher)) return { error: 'DAY randomLauncher must be russianRoulette, explosive or nuclearReactor' };
      if (!cfg.launcherRaw) { cfg.launcherRaw = cfg.randomLauncherRaw; cfg.launcher = cfg.randomLauncher; }
      if (cfg.mode === 'random' || !modeGiven) cfg.mode = cfg.randomLauncher === 'russianroulette' ? 'click' : 'none';
      cfg.outcome = String(raw.outcome !== undefined && raw.outcome !== null ? raw.outcome : '').trim().toLowerCase() || 'killer';
      if (raw.cutscene !== undefined && raw.cutscene !== null) {
        const cs = String(raw.cutscene).trim().toLowerCase();
        if (cs === '' || cs === 'fastest' || cs === 'fast') cfg.cutscene = -1;
        else { const cn = Number(raw.cutscene); cfg.cutscene = Number.isFinite(cn) ? Math.trunc(cn) : -1; }
      } else cfg.cutscene = -1;
    }
    const intOr = (v, d) => { const n = Number(v); return Number.isFinite(n) ? Math.trunc(n) : d; };
    cfg.clicks = Math.max(0, intOr(raw.clicks, 1));
    cfg.offset = Math.max(0, intOr(raw.offset, 0));
    cfg.hold = Math.max(1, intOr(raw.hold, 1));
    let gap = intOr(raw.gap, 2);
    if (!Number.isFinite(gap) || gap < 1) gap = cfg.hold + 1;
    cfg.gap = gap;
    let key = intOr(raw.key, 90);
    if (!Number.isFinite(key) || key === 0 || key < -3 || key > 255) key = 90;
    cfg.key = key;
    let evs = [];
    if (raw.events !== undefined && raw.events !== null) {
      try { evs = normalizeDayEvents(raw.events); } catch (e) { return { error: e.message }; }
    }
    if (cfg.mode === 'special' && !evs.length) return { error: 'DAY special mode needs events' };
    cfg.events = [];
    if (cfg.mode === 'special') {
      for (const ev of evs) {
        if (ev.type === 'click') { cfg.events.push({ frame: ev.frame, type: 'down', key: ev.key }); cfg.events.push({ frame: ev.frame + 1, type: 'up', key: ev.key }); }
        else if (ev.type === 'hold') { const frames = Math.max(1, Number(ev.frames) || 1); cfg.events.push({ frame: ev.frame, type: 'down', key: ev.key }); cfg.events.push({ frame: ev.frame + frames, type: 'up', key: ev.key }); }
        else cfg.events.push({ frame: ev.frame, type: ev.type === 'up' ? 'up' : 'down', key: ev.key });
      }
      cfg.events.sort((a, b) => a.frame - b.frame || (a.type === 'up' ? 1 : -1));
    }
    cfg.angle = null;
    cfg.angleProvided = false;
    if (raw.angle !== undefined && raw.angle !== null) {
      cfg.angleProvided = true;
      const at = String(raw.angle).trim().toLowerCase();
      if (at !== '' && at !== 'off' && at !== 'none' && at !== 'clear' && at !== 'false' && at !== 'no') {
        const an = Number(raw.angle);
        if (!Number.isFinite(an)) return { error: 'DAY bad angle "' + raw.angle + '"' };
        cfg.angle = an;
      }
    }
    cfg.pilot = parseDayPilot(raw);
    cfg.abort = parseDayAbort(raw);
    cfg.hasPilot = cfg.pilot !== null;
    cfg.hasAbort = cfg.abort.present;
    const cleanRaw = raw.clean !== undefined ? raw.clean : (raw.cleanPath !== undefined ? raw.cleanPath : raw.rngClean);
    cfg.clean = false;
    if (cleanRaw !== undefined && cleanRaw !== null) {
      if (cleanRaw === true || cleanRaw === 1) cfg.clean = true;
      else {
        const cl = String(cleanRaw).trim().toLowerCase();
        if (cl === 'true' || cl === '1' || cl === 'yes' || cl === 'on' || cl === 'obstacles' || cl === 'path' || cl === 'clean' || cl === 'rng') cfg.clean = true;
        else if (cl !== '' && cl !== 'false' && cl !== '0' && cl !== 'no' && cl !== 'off' && cl !== 'none') return { error: 'DAY bad clean value "' + String(cleanRaw) + '"' };
      }
    }
    const diyRaw = raw.diy !== undefined ? raw.diy : (raw.diyFullPower !== undefined ? raw.diyFullPower : raw.rngDiy);
    cfg.diy = false;
    if (diyRaw !== undefined && diyRaw !== null) {
      if (diyRaw === true || diyRaw === 1) cfg.diy = true;
      else {
        const dl = String(diyRaw).trim().toLowerCase();
        if (dl === 'true' || dl === '1' || dl === 'yes' || dl === 'on' || dl === 'full' || dl === 'fullpower' || dl === 'good' || dl === 'diy') cfg.diy = true;
        else if (dl !== '' && dl !== 'false' && dl !== '0' && dl !== 'no' && dl !== 'off' && dl !== 'none') return { error: 'DAY bad diy value "' + String(diyRaw) + '"' };
      }
    }
    return { cfg };
  }

  function buildDayParts(cfg) {
    const parts = [];
    if (cfg.mode === 'click') {
      parts.push('clicks=' + cfg.clicks);
      parts.push('offset=' + cfg.offset);
      parts.push('hold=' + cfg.hold);
      parts.push('gap=' + cfg.gap);
      parts.push('key=' + cfg.key);
    }
    if (cfg.mode === 'special') parts.push('events=' + cfg.events.map(ev => ev.frame + ':' + ev.type + ':' + ev.key).join(','));
    const tilt = cfg.launcher === 'tiltcannon' || cfg.launcher === 'bigbertha';
    if (tilt && cfg.angleProvided) parts.push('angle=' + (cfg.angle !== null ? cfg.angle : 'off'));
    if (cfg.hasPilot) appendDayPilotParams(parts, cfg.pilot);
    if (cfg.hasAbort) {
      parts.push('abort=' + (cfg.abort.enabled ? 1 : 0));
      parts.push('abortAfter=' + (cfg.abort.enabled ? cfg.abort.after : -1));
    }
    return parts;
  }

  // Wait for a DAY whose next planner line is a Save & Exit: resolves as soon
  // as the space entry is recorded (winning flight) or the day returns to the
  // shop / End Game screen without reaching space.
  async function waitForDaySpaceOrReturn(timeoutMs = 180000) {
    const t0 = Date.now();
    const deadline = t0 + timeoutMs;
    const hasSpace = () => !!(spaceEntryRecord && spaceEntryRecord.seen);
    const curScreen = () => String(tasSwfScreen || (nativeMode && nativeState && nativeState.screen) || '').toLowerCase();
    if (hasSpace()) return { ok: true, kind: 'space' };
    if (curScreen() === 'shop') return { ok: true, kind: 'shop' };
    if (curScreen() === 'endgame') return { ok: true, kind: 'endgame' };
    let lastDay = '';
    while (Date.now() < deadline) {
      if (!window.__tasPlannerRunning) return { ok: false, msg: 'DAY wait cancelled (planner no longer running)' };
      const ev = await waitForTasEvent(['space', 'screen', 'day', 'planner'], (e) => {
        if (hasSpace()) return true;
        if (e.type === 'screen' && (e.screen === 'shop' || e.screen === 'endgame')) return true;
        return false;
      }, Math.max(1, deadline - Date.now()), () => {
        if (hasSpace()) return { type: 'space' };
        const s = curScreen();
        if (s === 'shop' || s === 'endgame') return { type: 'screen', screen: s };
        return null;
      });
      if (!window.__tasPlannerRunning) return { ok: false, msg: 'DAY wait cancelled (planner no longer running)' };
      if (hasSpace()) return { ok: true, kind: 'space' };
      const s = curScreen();
      if (s === 'shop') return { ok: true, kind: 'shop' };
      if (s === 'endgame') return { ok: true, kind: 'endgame' };
      if (!ev.ok) break;
      lastDay = ev.event && ev.event.type === 'day' ? String((ev.event.fields && ev.event.fields.phase) || '') : lastDay;
    }
    if (hasSpace()) return { ok: true, kind: 'space' };
    return { ok: false, msg: 'DAY launched but neither reached space nor returned to shop/End Game within ' + Math.round(timeoutMs / 1000) + 's' + (lastDay ? ' (dayPhase=' + lastDay + ')' : '') };
  }

  async function runDayPlannerCommand(line) {
    const parsed = parseDayLine(line);
    if (parsed.error) return { ok: false, msg: parsed.error };
    const cfg = parsed.cfg;
    let scr = '';
    if (nativeMode) {
      // Native: screen changes are pushed by the SWF; when the cached screen
      // is already 'game' (normally set by the END handoff's game event) no
      // TAS_shop state round-trip is needed to validate the DAY line.
      scr = String(tasSwfScreen || (nativeState && nativeState.screen) || '');
      if (scr !== 'game') {
        const stParsed = parseShopResult(await tasShopCall('state', '', '', ''));
        if (!stParsed.ok) return { ok: false, msg: stParsed.msg || 'TAS_shop bridge unavailable (load the modded SWF)' };
        scr = stParsed.fields.screen || '';
      }
    } else {
      const stParsed = parseShopResult(await tasShopCall('state', '', '', ''));
      if (!stParsed.ok) return { ok: false, msg: stParsed.msg || 'TAS_shop bridge unavailable (load the modded SWF)' };
      scr = stParsed.fields.screen || '';
    }
    if (scr !== 'game') return { ok: false, msg: 'DAY requires an active day/flight screen (current screen=' + (scr || 'unknown') + ')' };
    if (cfg.random) {
      if (!rngForceEnabled()) {
        return { ok: false, msg: 'DAY random requires the Force RNG checkbox (enable it to force RNG; warning: can invalidate a TAS)' };
      }
      const marker = window.__tasArmedRandomDay;
      const match = marker && marker.launcher === cfg.randomLauncher && marker.outcome === cfg.outcome && Number(marker.cutscene) === Number(cfg.cutscene) && (Date.now() - marker.at) < 120000;
      if (!match) {
        return { ok: false, msg: 'DAY random requires END immediately before this line so the RNG queue can be armed before the day/launcher loads (launcher cutscene/shuffle happen at day load)' };
      }
      window.__tasArmedRandomDay = null;
    }
    const parts = buildDayParts(cfg);
    let tilt = cfg.launcher === 'tiltcannon' || cfg.launcher === 'bigbertha';
    // END immediately before this DAY line pre-arms the DAY config in the SWF
    // before takeoff so the click frame is counted from engine/player spawn,
    // not from whenever JS's polling noticed the game screen (which varies by
    // a few ticks and slightly shifts flight outcome).
    const armedDay = window.__tasArmedDay;
    const armedLauncherOk = !!(armedDay && (
      armedDay.launcherRaw === cfg.launcherRaw ||
      (armedDay.autoResolvedLauncher && armedDay.originalLauncherRaw === cfg.launcherRaw)
    ));
    const armedPartsOk = !!(armedDay && (
      armedDay.parts === parts.join(';') ||
      (armedDay.autoResolvedLauncher && armedDay.originalParts === parts.join(';'))
    ));
    const armedMatch = !!(armedDay && armedLauncherOk && armedPartsOk && armedDay.mode === cfg.mode && (Date.now() - armedDay.at) < 120000);
    const dayEventSeqBefore = tasLastDayEventSeq;
    let last;
    if (armedMatch) {
      window.__tasArmedDay = null;
      if (armedDay.autoResolvedLauncher && armedDay.launcherRaw && armedDay.launcherRaw !== cfg.launcherRaw) {
        cfg.launcherRaw = armedDay.launcherRaw;
        cfg.launcher = normalizeDayLauncher(cfg.launcherRaw);
        tilt = cfg.launcher === 'tiltcannon' || cfg.launcher === 'bigbertha';
      }
      if (nativeMode) {
        // Event-driven native DAY: the day-driver events carry the full
        // TAS_day state. Use the latest event state when it belongs to the
        // current game screen, else let the day-event wait loop below catch
        // the next complete/error transition (no TAS_day state round-trip).
        const cf = (tasLastDayState && tasLastDayState.ok && String((tasLastDayState.fields || {}).screen || '') === 'game') ? (tasLastDayState.fields || {}) : null;
        last = { ok: true, fields: cf || {}, raw: tasLastDayRaw || '' };
      } else {
        last = parseShopResult(await tasDayCall('state', '', '', ''));
        if (!last.ok) return { ok: false, msg: last.msg || 'DAY state failed' };
      }
    } else {
      const cleanUiCfg = cleanPathUiConfig();
      if (cleanUiCfg.enabled && !cleanUiCfg.valid) {
        return { ok: false, msg: 'Realistic obstacle RNG day list invalid ("' + cleanUiCfg.raw + '"): ' + cleanUiCfg.spec.error };
      }
      const diyUiCfg = diyFullPowerUiConfig();
      if (diyUiCfg.enabled && !diyUiCfg.valid) {
        return { ok: false, msg: 'The DIY full power day list invalid ("' + diyUiCfg.raw + '"): ' + diyUiCfg.spec.error };
      }
      let cleanDayNum = null;
      let cleanTarget = null;
      let diyTarget = null;
      const planCleanSpec = window.__tasPlannerCleanSpec;
      const planDiySpec = window.__tasPlannerDiySpec;
      const wantDayLookup = !!(cfg.clean || cfg.diy || (cleanUiCfg.enabled && cleanUiCfg.valid) || (diyUiCfg.enabled && diyUiCfg.valid) || (planCleanSpec && planCleanSpec.spec && planCleanSpec.spec.ok) || (planDiySpec && planDiySpec.spec && planDiySpec.spec.ok));
      if (wantDayLookup) {
        try {
          const sp = parseShopResult(await tasShopCall('state', '', '', ''));
          if (sp.ok) {
            const d = Number((sp.fields || {}).day);
            if (Number.isFinite(d) && d >= 1) cleanDayNum = Math.trunc(d);
          }
        } catch (_) {}
      }
      if (cfg.clean) {
        cleanTarget = { match: true, source: 'day-line', label: cleanDayNum != null ? ('day ' + cleanDayNum) : null };
      } else if (cleanDayNum != null) {
        cleanTarget = plannerCleanTargetForDay(cleanDayNum);
      }
      if (cfg.diy) {
        diyTarget = { match: true, source: 'day-line', label: cleanDayNum != null ? ('day ' + cleanDayNum) : null };
      } else if (cleanDayNum != null) {
        diyTarget = plannerDiyFullPowerTargetForDay(cleanDayNum);
      }
      if (cleanTarget && cleanTarget.match) {
        const st = window.__tasCleanPathState;
        if (!(st && st.active && (st.day === cleanDayNum || st.day === null))) {
          const ar = await armCleanPathRng({ day: cleanDayNum, source: cleanTarget.source, targetLabel: cleanTarget.label });
          if (!ar.ok) return { ok: false, msg: ar.msg || 'realistic obstacle RNG arm failed' };
        }
      }
      if (diyTarget && diyTarget.match) {
        const st = window.__tasDiyFullPowerState;
        if (!(st && st.active && (st.day === cleanDayNum || st.day === null))) {
          const ar = await armDiyFullPowerRng({ day: cleanDayNum, source: diyTarget.source, targetLabel: diyTarget.label });
          if (!ar.ok) return { ok: false, msg: ar.msg || 'The DIY full power arm failed' };
        }
      }
      const beginRaw = await tasDayCall('begin', cfg.launcherRaw, cfg.mode, parts.join(';'));
      const begin = parseShopResult(beginRaw);
      if (!begin.ok) return { ok: false, msg: begin.msg || ('DAY begin failed (' + beginRaw + ')') };
      last = begin;
    }
    const dayResultFromFields = (f) => {
      const actual = f.actual || cfg.launcherRaw || '?';
      let detail = '';
      if (cfg.mode === 'click') detail = ' clicks=' + (f.clicks !== undefined ? f.clicks : cfg.clicks) + ' offset=' + (f.offset !== undefined ? f.offset : cfg.offset) + ' hold=' + (f.hold !== undefined ? f.hold : cfg.hold) + ' gap=' + (f.gap !== undefined ? f.gap : cfg.gap) + ' key=' + (f.key !== undefined ? f.key : cfg.key);
      else if (cfg.mode === 'special') detail = ' events=' + (f.events !== undefined ? f.events : cfg.events.length);
      if (tilt && cfg.angleProvided) detail += ' angle=' + (cfg.angle !== null ? cfg.angle : 'off') + (f.settled === '1' ? ' (settled)' : '');
      if (cfg.hasPilot) {
        const pe = cfg.pilot.enabled !== undefined ? parseDayBool(cfg.pilot.enabled, true) : true;
        detail += pe ? (' pilot=tilt' + (cfg.pilot.tilt !== undefined ? cfg.pilot.tilt : (cfg.pilot.target !== undefined ? cfg.pilot.target : 0)) + (cfg.pilot.boostOnStart || cfg.pilot.boostStart ? ',boostOnStart' : '')) : ' pilot=off';
      }
      if (cfg.hasAbort && cfg.abort.enabled) detail += ' abortAfter=' + cfg.abort.after;
      if (cfg.random) detail += ' random=' + cfg.randomLauncher + ' outcome=' + cfg.outcome + (cfg.randomLauncher === 'explosive' || cfg.randomLauncher === 'nuclearreactor' ? ' cutscene=' + cfg.cutscene : '');
      if (cfg.clean || (window.__tasCleanPathState && window.__tasCleanPathState.active)) detail += ' cleanPath=1';
      if (cfg.diy || (window.__tasDiyFullPowerState && window.__tasDiyFullPowerState.active)) detail += ' diyFullPower=1';
      return { ok: true, status: 'DAY OK: launcher=' + actual + ' mode=' + (f.mode || cfg.mode) + detail + ((cfg.hasPilot && (cfg.pilot.enabled === undefined || parseDayBool(cfg.pilot.enabled, true))) || (cfg.hasAbort && cfg.abort.enabled) ? ' (piloting/abort continue in flight)' : ''), dayFields: f };
    };
    const handleDayFields = (f) => {
      if (f.phase === 'complete') return dayResultFromFields(f);
      if (f.phase === 'error') return { ok: false, msg: f.error || 'DAY error' };
      return null;
    };
    let r0 = handleDayFields(last.fields || {});
    if (r0) return r0;
    // Catch a day event that arrived while the initial begin/state call was
    // resolving (the event callback stores tasLastDayState synchronously).
    if (tasLastDayEventSeq > dayEventSeqBefore && tasLastDayState) {
      if (!tasLastDayState.ok) return { ok: false, msg: tasLastDayState.msg || 'DAY state failed' };
      const raced = handleDayFields(tasLastDayState.fields || {});
      if (raced) return raced;
    }
    // Event-driven launcher wait: patched MainMenu pushes tasSwfDayEvent()
    // with the parsed TAS_day state whenever the day driver phase/ready/
    // flightDone/result changes. No 25 ms TAS_day state polling.
    const deadline = Date.now() + 60000;
    while (Date.now() < deadline) {
      const ev = await waitForTasEvent('day', (e) => {
        const f = (e.fields || {});
        return f.phase === 'complete' || f.phase === 'error';
      }, Math.max(1, deadline - Date.now()));
      if (!ev.ok) break;
      if (ev.event && !ev.event.ok) { try { await tasDayCall('cancel', '', '', ''); } catch (_) {} return { ok: false, msg: ev.event.msg || 'DAY state failed' }; }
      last = { ok: true, fields: ev.event.fields || {}, raw: ev.event.raw || '' };
      const res = handleDayFields(last.fields || {});
      if (res) return res;
    }
    try { await tasDayCall('cancel', '', '', ''); } catch (_) {}
    const f = last.fields || {};
    return { ok: false, msg: 'DAY timeout waiting for launcher (phase=' + (f.phase || '?') + ' screen=' + (f.screen || '?') + ' want=' + (f.want || '?') + ' actual=' + (f.actual || '?') + ')' };
  }

  // After a DAY line with more planner lines following it, wait for the flight
  // (abort/result/auto-advance handled by the SWF DAY driver) to finish and the
  // game to return to the shop before running the next line. Without this the
  // next shop command (Launcher sell, buy, etc.) ran immediately after the
  // launcher phase completed while still in flight and failed with
  // "Shop is not open".
  async function waitForDayReturnToShop(timeoutMs = 180000, opts = {}) {
    const t0 = Date.now();
    let screen = '';
    let dayPhase = '';
    let abortPhase = '';
    let abortTriggered = '';
    let flightDone = '';
    let resultSeen = '';
    let lastDiag = '';
    let reachedSpace = false;
    // Verify once (single state query, not a poll); normally called right after
    // the launcher completes so the flight is still running.
    const tryVerify = async () => {
      if (nativeMode) {
        // Native event-driven shop-return check: the SWF screen event carries
        // screen/mode/cash/day at the SWF frame of the transition, so when
        // the pushed screen is already shop this resolves immediately with
        // no TAS_day/TAS_shop state round-trips (browser does them via sync
        // EI, costing 0 frames; native round-trips here used to add 2-3
        // frames of idle shop time after every non-final DAY).
        const nscr = String(tasSwfScreen || (nativeState && nativeState.screen) || '');
        const nf = (tasLastDayState && tasLastDayState.fields) || {};
        screen = nscr;
        dayPhase = String(nf.phase || '');
        abortPhase = String(nf.abortPhase || '');
        abortTriggered = String(nf.abortTrig || '');
        flightDone = String(nf.flightDone || '');
        resultSeen = String(nf.resultSeen || '');
        if (nscr === 'space') { reachedSpace = true; return null; }
        if (nscr === 'shop') {
          return {
            ok: true, elapsedMs: Date.now() - t0, mode: String(tasSwfScreenMode || ''),
            cash: (tasSwfScreenCash !== null && tasSwfScreenCash !== undefined) ? String(tasSwfScreenCash) : '',
            day: (tasSwfScreenDay !== null && tasSwfScreenDay !== undefined) ? String(tasSwfScreenDay) : '',
            screen: 'shop',
            swfFrame: (tasSwfScreenSwfFrame !== null && tasSwfScreenSwfFrame !== undefined) ? Number(tasSwfScreenSwfFrame) : null,
          };
        }
        if (nscr !== 'endgame') return null;
        // endgame: the SWF only reports screen "endgame" once an EndGameScreen
        // instance exists (tasScreenState checks EndGameScreen.tasHasInstance /
        // loaded screens), and the screen event already carries mode/cash/day.
        // Return immediately instead of three sequential TAS_day("state") +
        // TAS_shop("state") + TAS_pack("state") round-trips that used to run
        // while the pack selection screen was already visible.
        return {
          ok: true,
          elapsedMs: Date.now() - t0,
          mode: String(tasSwfScreenMode || ''),
          cash: (tasSwfScreenCash !== null && tasSwfScreenCash !== undefined) ? String(tasSwfScreenCash) : '',
          day: (tasSwfScreenDay !== null && tasSwfScreenDay !== undefined) ? String(tasSwfScreenDay) : '',
          screen: 'endgame',
          endgame: true,
          swfFrame: (tasSwfScreenSwfFrame !== null && tasSwfScreenSwfFrame !== undefined) ? Number(tasSwfScreenSwfFrame) : null,
        };
      }
      const dp = parseShopResult(await tasDayCall('state', '', '', ''));
      if (!dp.ok) { lastDiag = dp.msg || 'day state failed'; return null; }
      const f = dp.fields || {};
      screen = f.screen || '';
      dayPhase = f.phase || '';
      abortPhase = f.abortPhase || '';
      abortTriggered = f.abortTrig || '';
      flightDone = f.flightDone || '';
      resultSeen = f.resultSeen || '';
      // Reaching space is the normal win path in Story mode: SpaceStage runs,
      // then the ending/credits cutscenes lead to the End Game pack screen
      // (screen=endgame). A game-ending DAY can be followed by `open pack`, so
      // keep waiting through space/game instead of failing the planner here.
      // (The DAY timing record is still marked [reached space] separately by
      // plannerTimingMarkDayReachedSpace when tasNoteSpaceEntry fires.)
      if (screen === 'space') {
        reachedSpace = true;
        return null;
      }
      if (screen !== 'shop' && screen !== 'endgame') return null;
      // Confirm the callback/screen is actually live before letting the
      // next planner line run (shop transaction or open pack).
      const sp = parseShopResult(await tasShopCall('state', '', '', ''));
      const sf = sp.fields || {};
      if (!sp.ok || String(sf.screen || '') !== screen) return null;
      if (screen === 'endgame') {
        // The screen-change event can arrive just as EndGameScreen starts
        // loading, before its pack instance reports active=1. Retry briefly
        // here instead of relying on another screen event (the screen stays
        // 'endgame', so none would arrive).
        let pk = parseShopResult(await tasPackCall('state', '', '', ''));
        for (let tries = 0; !(pk.ok && String((pk.fields || {}).active || '') === '1') && tries < 40; tries++) {
          await new Promise(r => setTimeout(r, 25));
          if (!window.__tasPlannerRunning) return null;
          const sp2 = parseShopResult(await tasShopCall('state', '', '', ''));
          if (!sp2.ok || String((sp2.fields || {}).screen || '') !== 'endgame') return null;
          pk = parseShopResult(await tasPackCall('state', '', '', ''));
        }
        if (pk.ok && String((pk.fields || {}).active || '') === '1') {
          return { ok: true, elapsedMs: Date.now() - t0, mode: sf.mode || '', cash: sf.cash || '', day: sf.day || '', screen: 'endgame', endgame: true };
        }
        return null;
      }
      return { ok: true, elapsedMs: Date.now() - t0, mode: sf.mode || '', cash: sf.cash || '', day: sf.day || '', screen: 'shop' };
    };
    if (!window.__tasPlannerRunning) return { ok: false, msg: 'DAY wait cancelled (planner no longer running)' };
    let r = await tryVerify();
    if (r) return r;
    // Event-driven wait: patched SWF pushes screen changes and day-driver
    // transitions; no 50 ms state polling while the flight/result finishes.
    const deadline = t0 + timeoutMs;
    while (Date.now() < deadline) {
      const ev = await waitForTasEvent(['screen', 'day', 'planner'],
        (e) => e.type === 'planner' ||
          (e.type === 'screen' && (e.screen === 'shop' || e.screen === 'endgame' || e.screen === 'space')) ||
          (e.type === 'day' && e.fields && (e.fields.screen === 'shop' || e.fields.screen === 'endgame' || e.fields.screen === 'space')),
        Math.max(1, deadline - Date.now()),
        () => ((tasSwfScreen === 'shop' || tasSwfScreen === 'endgame') ? { screen: tasSwfScreen } : null));
      if (!ev.ok) break;
      if (!window.__tasPlannerRunning) return { ok: false, msg: 'DAY wait cancelled (planner no longer running)' };
      if (ev.event && ev.event.type === 'planner') continue;
      r = await tryVerify();
      if (r) return r;
    }
    if (!window.__tasPlannerRunning) return { ok: false, msg: 'DAY wait cancelled (planner no longer running)' };
    return {
      ok: false,
      reachedSpace,
      msg: 'DAY launched' + (reachedSpace ? ' and reached space' : '') + ' but did not return to shop or End Game pack screen within ' + Math.round(timeoutMs / 1000) + 's (screen=' + (screen || '?') + ', dayPhase=' + (dayPhase || '?') + ', abortPhase=' + (abortPhase || '?') + ', abortTrig=' + (abortTriggered || '?') + ', resultSeen=' + (resultSeen || '?') + ', flightDone=' + (flightDone || '?') + (lastDiag ? ', ' + lastDiag : '') + ')',
    };
  }

  function packLineBool(v, dflt) {
    if (v === undefined || v === null) return dflt;
    if (typeof v === 'boolean') return v;
    const s = String(v).trim().toLowerCase();
    if (s === '1' || s === 'true' || s === 'yes' || s === 'on') return true;
    if (s === '0' || s === 'false' || s === 'no' || s === 'off' || s === '') return false;
    return dflt;
  }
  function parseOpenPackLine(line) {
    const s = String(line || '').trim();
    const m = s.match(/^open\s+pack(?:\s+(.*))?$/i);
    if (!m) return null;
    const rest = String(m[1] || '').trim();
    if (!rest) return { error: 'open pack <slot> requires slot 1-4 (1 = leftmost pack, 4 = rightmost)' };
    const brace = rest.indexOf('{');
    let slotStr = '';
    let tail = '';
    let jsonStr = '';
    if (brace >= 0) {
      slotStr = rest.slice(0, brace).trim();
      jsonStr = rest.slice(brace).trim();
    } else {
      const sp = rest.search(/\s/);
      if (sp < 0) slotStr = rest;
      else { slotStr = rest.slice(0, sp); tail = rest.slice(sp + 1).trim(); }
    }
    if (!/^[1-4]$/.test(slotStr)) return { error: 'open pack <slot> requires slot 1-4 (1 = leftmost pack, 4 = rightmost)' };
    const slot = Number(slotStr);
    let cfg = null;
    let immediate = false;
    if (jsonStr) {
      try { cfg = JSON.parse(jsonStr); } catch (e) { return { error: 'open pack JSON error: ' + ((e && e.message) || e) }; }
      if (!cfg || typeof cfg !== 'object' || Array.isArray(cfg)) return { error: 'open pack JSON must be an object' };
    } else if (tail) {
      const tl = tail.toLowerCase().replace(/[_-]+/g, ' ').replace(/\s+/g, ' ').trim();
      const norm = tl.replace(/\bimmediate\s+continue\b/g, '').replace(/\bimmediatecontinue\b/g, '').replace(/\bimmediate\b/g, '').trim();
      if (norm === '' && tl !== '') immediate = true;
      else return { error: 'open pack unknown options: ' + tail };
    }
    if (cfg) {
      const forceEnabled = packLineBool(cfg.forceEnabled !== undefined ? cfg.forceEnabled : cfg.enabled, false);
      const packRaw = cfg.forcePack !== undefined ? cfg.forcePack : (cfg.pack !== undefined ? cfg.pack : slot);
      const forcePack = packClampInt(packRaw, 0, 4, slot > 4 ? 1 : slot);
      const countRaw = cfg.cardCount !== undefined ? cfg.cardCount : (cfg.count !== undefined ? cfg.count : 5);
      const cardCount = packClampInt(countRaw, 1, 12, 5);
      const arr = Array.isArray(cfg.forcedCards) ? cfg.forcedCards : (Array.isArray(cfg.cards) ? cfg.cards : (Array.isArray(cfg.forced) ? cfg.forced : []));
      const forced = [];
      for (let i = 0; i < cardCount; i++) {
        const raw = arr[i] == null ? '' : String(arr[i]).trim();
        forced.push(raw === 'auto' ? '' : raw);
      }
      const immRaw = cfg.immediateContinue !== undefined ? cfg.immediateContinue : (cfg.immediate_continue !== undefined ? cfg.immediate_continue : (cfg.immediate !== undefined ? cfg.immediate : immediate));
      return {
        slot,
        hasLineConfig: true,
        immediateContinue: packLineBool(immRaw, false),
        forceConfig: { enabled: forceEnabled, pack: forcePack, count: cardCount, forced },
      };
    }
    return { slot, hasLineConfig: false, immediateContinue: !!immediate, forceConfig: null };
  }

  async function runPackOpenCommand(slot, opts) {
    const sleep = (ms) => new Promise(r => setTimeout(r, ms));
    if (!hasBridge()) return { ok: false, msg: 'Bridge not connected' };
    if (!packForceLoaded) loadPackForceState();
    const manual = !!(opts && opts.manual);
    // Planner open-pack lines run right after the day-return watcher already
    // reached the End Game screen, so waiting 15s for the screen is a failure
    // pause, not useful waiting; keep the long wait only for manual opens.
    const waitMs = (opts && Number.isFinite(Number(opts.waitMs))) ? Number(opts.waitMs) : (manual ? 15000 : 2500);
    const immediateContinue = !!(opts && opts.immediateContinue);
    const lineForce = opts && opts.forceConfig ? opts.forceConfig : null;
    const forceState = lineForce || packForceState;
    const isRunning = () => window.__tasPlannerRunning || manual;
    const armedAuto = !!(opts && opts.armedAuto);
    let immediateFastFields = null;
    const t0 = Date.now();
    const waitForActivePackState = async () => {
      while (Date.now() - t0 < waitMs) {
        const p = parseShopResult(await tasPackCall('state', '', '', ''));
        if (!p.ok) return { ok: false, msg: p.msg || 'TAS_pack bridge unavailable (load the modded SWF)' };
        const f = p.fields || {};
        if (String(f.active || '') === '1') return { ok: true, fields: f };
        if (!isRunning()) return { ok: false, msg: 'Pack wait cancelled (planner no longer running)' };
        // Planner open pack follows a DAY line. If that DAY returned to the shop
        // (non-winning/aborted run) there is no End Game screen to open, so fail
        // fast instead of polling until the timeout.
        if (!manual && Date.now() - t0 >= 150) {
          const scrNow = String(tasSwfScreen || (nativeMode && nativeState && nativeState.screen) || '').toLowerCase();
          if (scrNow === 'shop') {
            return { ok: false, msg: 'End Game pack screen is not open (finish a game first; current screen is shop)' };
          }
        }
        await sleep(10);
      }
      return { ok: false, msg: 'End Game pack screen is not open (finish a game first)' };
    };
    // Pre-armed SWF auto-open: when the planner armed this open pack line before
    // the DAY, the SWF End Game screen already ran opencontinue itself. Fetch
    // its stored result (pending while the first End Game timer tick has not
    // run yet); if nothing was armed/executed, fall back to the normal path.
    let armedAutoOpened = false;
    if (armedAuto && immediateContinue) {
      const tAuto = Date.now();
      while (Date.now() - tAuto < waitMs) {
        const aRaw = await tasPackCall('autoresult', '', '', '');
        const aStr = String(aRaw || '');
        if (aStr.indexOf('pending|') === 0) {
          if (!isRunning()) return { ok: false, msg: 'Pack wait cancelled (planner no longer running)' };
          await sleep(10);
          continue;
        }
        const ap = parseShopResult(aRaw);
        if (ap.ok && ap.fields && ap.fields.slot !== undefined) {
          immediateFastFields = ap.fields || {};
          try { window.__tasLastPackOpenContinue = aRaw; } catch (_) {}
          armedAutoOpened = true;
        }
        break;
      }
      if (!armedAutoOpened) {
        try { nativeCall('TAS_pack', 'cancelarm', '', '', '').catch(() => {}); } catch (_) {}
      }
    }
    // Planner immediateContinue right after a winning DAY: waitForDayReturnToShop
    // already returned on the EndGame screen event (the SWF only reports screen
    // "endgame" once an EndGameScreen instance exists) and the pack force config
    // is disabled, so skip the initial TAS_pack("state") round-trip and call the
    // combined opencontinue action directly. If the SWF rejects it (stale screen
    // event / not instantiated yet), probe state and retry below.
    let skipInitialStateProbe = false;
    let st = null;
    if (armedAutoOpened) {
      st = { active: '1', phase: 'select', missionPack: String(immediateFastFields.missionPack || '0') };
    } else {
      skipInitialStateProbe = immediateContinue && !manual && !packScreenAwaitingContinue && !forceState.enabled &&
        String(tasSwfScreen || (nativeMode && nativeState && nativeState.screen) || '').toLowerCase() === 'endgame';
      if (skipInitialStateProbe) {
        st = { active: '1', phase: 'select', missionPack: '0' };
      } else {
        const w = await waitForActivePackState();
        if (!w.ok) return { ok: false, msg: w.msg };
        st = w.fields;
      }
    }
    if (!armedAutoOpened) {
    let phase = String(st.phase || '');
    if (phase === 'opening' || phase === 'dealing' || phase === 'cards') {
      // A previous open pack line without immediate continue can leave the
      // card screen displayed (finalArmed=1). Continue that finished pack first
      // so a following open pack line can reach the next pack selection screen.
      const tPrev = Date.now();
      let dismissed = false;
      let nextReady = false;
      while (Date.now() - tPrev < 30000) {
        const pp = parseShopResult(await tasPackCall('state', '', '', ''));
        if (!pp.ok) return { ok: false, msg: pp.msg || 'pack state failed' };
        const pf = pp.fields || {};
        st = pf;
        if (String(pf.active || '') !== '1') break;
        const ph = String(pf.phase || '');
        if (ph === 'select' || ph === 'info') { nextReady = true; break; }
        if (ph === 'cards' && String(pf.finalArmed || '') === '1') {
          let cp = parseShopResult(await tasPackCall('continue', '', '', ''));
          for (let r = 0; !cp.ok && r < 40 && /temporarily disabled/i.test(String(cp.msg || '')); r++) {
            await sleep(25);
            cp = parseShopResult(await tasPackCall('continue', '', '', ''));
          }
          if (!cp.ok) return { ok: false, msg: 'Could not continue previous opened pack: ' + (cp.msg || 'unknown') };
          dismissed = true;
          await sleep(25);
          continue;
        }
        if (!isRunning()) return { ok: false, msg: 'Pack wait cancelled (planner no longer running)' };
        await sleep(25);
      }
      if (!nextReady) {
        return { ok: false, msg: dismissed ? 'Previous opened pack was continued but no next pack selection is available' : 'Previous pack is still opening/dealing; try again after cards are dealt' };
      }
    }
    phase = String(st.phase || '');
    if (phase === 'select' || phase === 'info') {
      const targetForcePack = String(st.missionPack || '') === '1' ? 0 : Number(slot);
      if (forceState.enabled) {
        // Max bonus preset read-only live unlock table: refresh from the game
        // before validating a forced formation so a valid sequence (e.g. later
        // packs after earlier unlocks) is checked against actual ownership.
        if (maxBonusPresetActive()) {
          try { await syncUnlockTableFromGame({ silent: true }); } catch (_) {}
        }
        if (Number(forceState.pack) === targetForcePack) {
          const v = validatePackForceFormation(forceState);
          if (!v.ok) return { ok: false, msg: 'Pack Planner forced formation rejected: ' + v.msg };
        }
      }
      let fres = null;
      if (lineForce) fres = await applyPackForceConfigToSwf(lineForce, { silent: true, updateUi: false });
      else fres = await applyPackForceToSwf({ silent: true });
      if (lineForce && fres && fres.ok === false) {
        return { ok: false, msg: 'Pack Planner force config failed: ' + (fres.msg || 'invalid force configuration') };
      }
      const openArg = immediateContinue ? '1' : '0';
      const callOpenContinue = async () => {
        // Fast combined open+generate+continue action (new SWF): one command
        // replaces open + state poll(s) + optional speed calls + continue.
        const raw = await tasPackCall('opencontinue', String(slot), '', '');
        try { window.__tasLastPackOpenContinue = raw; } catch (_) {}
        let c = parseShopResult(raw);
        if (c.ok) { immediateFastFields = c.fields || {}; return c; }
        const firstMsg = String(c.msg || '');
        if (/unknown pack action/i.test(firstMsg)) return c;
        for (let i = 0; !c.ok && i < 20 && /not ready/i.test(String(c.msg || '')); i++) {
          await sleep(10);
          const raw2 = await tasPackCall('opencontinue', String(slot), '', '');
          try { window.__tasLastPackOpenContinue = raw2; } catch (_) {}
          c = parseShopResult(raw2);
          if (c.ok) immediateFastFields = c.fields || {};
        }
        return c;
      };
      const openLegacyFallback = async () => {
        // Older SWF without opencontinue: fall back to the legacy open path.
        let c = parseShopResult(await tasPackCall('open', String(slot), openArg, ''));
        for (let i = 0; !c.ok && i < 20 && /not ready/i.test(String(c.msg || '')); i++) {
          await sleep(10);
          c = parseShopResult(await tasPackCall('open', String(slot), openArg, ''));
        }
        return c;
      };
      let op = null;
      if (immediateContinue) {
        op = await callOpenContinue();
        if (!op.ok && !immediateFastFields && /unknown pack action/i.test(String(op.msg || ''))) {
          op = await openLegacyFallback();
        } else if (!op.ok && !immediateFastFields && skipInitialStateProbe) {
          // The screen=endgame shortcut was stale or EndGameScreen was not
          // ready yet: probe TAS_pack state normally, then retry once.
          skipInitialStateProbe = false;
          const w2 = await waitForActivePackState();
          if (!w2.ok) return { ok: false, msg: w2.msg || op.msg || 'open pack failed' };
          st = w2.fields;
          const ph2 = String(st.phase || '');
          if (ph2 === 'opening' || ph2 === 'dealing' || ph2 === 'cards') {
            return { ok: false, msg: 'A pack is already selected/opening (phase=' + ph2 + ', selectedSlot=' + (st.selectedSlot || '?') + ')' };
          }
          if (ph2 !== 'select' && ph2 !== 'info') {
            return { ok: false, msg: 'End Game screen cannot open a pack now (phase=' + ph2 + ')' };
          }
          op = await callOpenContinue();
          if (!op.ok && !immediateFastFields && /unknown pack action/i.test(String(op.msg || ''))) {
            op = await openLegacyFallback();
          }
        }
      } else {
        op = parseShopResult(await tasPackCall('open', String(slot), openArg, ''));
        for (let i = 0; !op.ok && i < 60 && /not ready/i.test(String(op.msg || '')); i++) {
          await sleep(20);
          op = parseShopResult(await tasPackCall('open', String(slot), openArg, ''));
        }
      }
      if (!op.ok) return { ok: false, msg: op.msg || 'open pack failed' };
    } else if (phase === 'opening' || phase === 'dealing' || phase === 'cards') {
      return { ok: false, msg: 'A pack is already selected/opening (phase=' + phase + ', selectedSlot=' + (st.selectedSlot || '?') + ')' };
    } else {
      return { ok: false, msg: 'End Game screen cannot open a pack now (phase=' + phase + ')' };
    }
    }
    let last = null;
    let cont = null;
    if (immediateFastFields) {
      const ff = immediateFastFields;
      const leftNow = String(ff.left || '');
      const activeNow = (leftNow === '1' || Number(ff.boostersLeft || 0) > 0) ? '1' : '0';
      last = Object.assign({}, st, ff, {
        active: activeNow,
        selectedSlot: ff.selectedSlot !== undefined ? ff.selectedSlot : (st.selectedSlot || slot),
        lastPackSlot: ff.lastPackSlot !== undefined ? ff.lastPackSlot : st.lastPackSlot,
        missionPack: ff.missionPack !== undefined ? ff.missionPack : st.missionPack,
        lastCards: ff.lastCards !== undefined ? ff.lastCards : (ff.cards || ''),
        cardsGenerated: '1',
        finalArmed: '1',
      });
      cont = { ok: true, fields: ff };
    } else {
      const t1 = Date.now();
      let speedCalls = 0;
      while (Date.now() - t1 < 30000) {
        const p = parseShopResult(await tasPackCall('state', '', '', ''));
        if (!p.ok) return { ok: false, msg: p.msg || 'pack state failed' };
        const f = p.fields || {};
        last = f;
        if (String(f.active || '') !== '1') break;
        const phaseNow = String(f.phase || '');
        const finalArmed = String(f.finalArmed || '') === '1';
        if (immediateContinue) {
          // Wait for finalArmed too: if the SWF's immediate flag was consumed
          // before card generation, the cards still finish their normal deal
          // and TAS_pack continue only succeeds once finalArmed=1.
          if (Number(f.cardsGenerated || 0) > 0 && finalArmed) break;
        } else if (phaseNow === 'cards' && finalArmed) {
          break;
        }
        if (!immediateContinue && speedCalls < 12) { await tasPackCall('speed', '', '', ''); speedCalls++; }
        if (!isRunning()) return { ok: false, msg: 'Pack wait cancelled (planner no longer running)' };
        await sleep(immediateContinue ? 5 : 25);
      }
    }
    if (immediateContinue) {
      if (!last || String(last.active || '') !== '1' || Number(last.cardsGenerated || 0) <= 0) {
        return { ok: false, msg: 'Immediate-continue pack did not generate cards (phase=' + ((last && last.phase) || '?') + '; opencontinue=' + String((typeof window !== 'undefined' && window.__tasLastPackOpenContinue) || '') + ')' };
      }
    } else if (!last || String(last.active || '') !== '1' || String(last.phase || '') !== 'cards' || String(last.finalArmed || '') !== '1') {
      return { ok: false, msg: 'Pack cards did not finish dealing (phase=' + ((last && last.phase) || '?') + ')' };
    }
    const openedSlot = Number(last.selectedSlot || slot);
    const internalSlot = Number(last.lastPackSlot);
    const isMission = String(last.missionPack || '') === '1' || internalSlot === 0;
    const cards = String(last.lastCards || '');
    const forceApplied = String(last.forceApplied || '0');
    const forceError = String(last.forceError || '');
    if (immediateContinue && !immediateFastFields && !cont) {
      // Legacy SWF fallback: wait until the pack reports finalArmed=1 right
      // before continuing, and retry if the SWF still says the cards are
      // dealing / temporarily disabled.
      const contDeadline = Date.now() + 15000;
      let lastCf = null;
      while (Date.now() < contDeadline) {
        const cs = parseShopResult(await tasPackCall('state', '', '', ''));
        const cf = cs.fields || {};
        lastCf = cf;
        if (!cs.ok) { cont = { ok: false, msg: cs.msg || 'pack state failed' }; break; }
        if (String(cf.active || '') === '1' && Number(cf.cardsGenerated || 0) > 0 && String(cf.finalArmed || '') === '1') {
          cont = parseShopResult(await tasPackCall('continue', '', '', ''));
          if (cont.ok) break;
          if (!/temporarily disabled|still dealing/i.test(String(cont.msg || ''))) break;
        }
        await sleep(25);
      }
      if (!cont) cont = { ok: false, msg: 'Timed out waiting for pack cards to finish dealing (phase=' + ((lastCf && lastCf.phase) || '?') + ', active=' + ((lastCf && lastCf.active) || '?') + ', cardsGenerated=' + ((lastCf && lastCf.cardsGenerated) || '?') + ', finalArmed=' + ((lastCf && lastCf.finalArmed) || '?') + ', leftScreen=' + ((lastCf && lastCf.leftScreen) || '?') + ')' };
    }
    const boostersLeft = immediateContinue && cont && cont.ok ? cont.fields.boostersLeft : last.boostersLeft;
    const left = immediateContinue && cont && cont.ok ? cont.fields.left : '';
    try { await syncUnlockTableFromGame({ silent: true }); } catch (_) {}
    const result = { ok: true, slot: Number(slot), openedSlot, internalSlot, isMission, cards, forceApplied, forceError, boostersLeft, left, immediateContinue: !!immediateContinue, continued: !!immediateContinue, awaitingContinue: !immediateContinue };
    if (immediateContinue && cont && cont.ok && String(left) === '1') {
      // Event-driven menu wait (no repeated TAS_shop state round-trips).
      const w = await waitForTasEvent('screen', (ev) => ev.screen === 'menu', 5000,
        () => (tasSwfScreen === 'menu' ? { screen: 'menu' } : null));
      if (w.ok) {
        result.screen = 'menu';
      } else {
        try {
          const sp = parseShopResult(await tasShopCall('state', '', '', ''));
          if (sp.ok) {
            const screenNow = String((sp.fields || {}).screen || '');
            if (screenNow) result.screen = screenNow;
          }
        } catch (_) {}
      }
    }
    if (immediateContinue && (!cont || !cont.ok)) { result.ok = false; result.msg = 'Pack opened but continue failed: ' + ((cont && cont.msg) || 'unknown'); return result; }
    if (immediateContinue) packScreenAwaitingContinue = false;
    else packScreenAwaitingContinue = true;
    if (forceError) {
      result.ok = false;
      result.msg = 'Forced card formation was not applied: ' + forceError + ' (base random cards were used: ' + (cards || '?') + ')';
      return result;
    }
    const packLabel = isMission ? ('mission pack (internal slot 0, opened via slot ' + String(slot) + ')') : ('Pack ' + String(slot));
    const parts = [];
    parts.push('OPEN PACK ' + String(slot) + ' OK: ' + packLabel);
    parts.push('cards=' + (cards || '?'));
    parts.push('forced=' + (forceApplied === '1' ? 'applied' : 'no'));
    if (boostersLeft !== undefined && boostersLeft !== '') parts.push('boostersLeft=' + boostersLeft);
    if (immediateContinue) {
      if (left !== undefined && left !== '') parts.push('left=' + left);
      parts.push('immediateContinue=1');
      if (result.screen) parts.push('screen=' + result.screen);
    } else {
      parts.push('continued=0');
      parts.push('awaitingContinue=1');
    }
    result.status = parts.join(' | ');
    return result;
  }

  // END: leave the shop and start the day using the game's own Ready/Takeoff
  // keyboard path (Input.readyAbort = Enter): ShopMenuScreen.onReadyClick2 in
  // the shop -> ProgressScreen BtnScreen.onTakeoff2 -> game engine. Sandbox
  // goes straight from shop to the sandbox game; other modes go through the
  // progress (takeoff) screen, so we press Enter once in the shop, wait for
  // the progress screen via TAS_shop("state"), then press Enter again.
  function plannerPressEnterKey() {
    if (nativeMode) {
      // Native: one TAS_keyTap command (down+up) instead of two queued key
      // commands; waitScreen() still gates on the SWF screen event.
      try { nativeTapKey('Enter', 'Enter', 0); } catch (_) {}
      return;
    }
    try { if (player && player.focus) player.focus(); } catch (_) {}
    dispatchSynthetic({ type: 'down', code: 'Enter', key: 'Enter' });
    dispatchSynthetic({ type: 'up', code: 'Enter', key: 'Enter' });
  }
  async function plannerPrepareEndNextDay(lines, endIndex) {
    // If the next planner line after END is a random-launcher DAY, arm its
    // RNG queue BEFORE the game engine/launcher is constructed on load
    // (Explosive/Nuclear cutscene choice and Russian Roulette bullet shuffle
    // happen during launcher construction).
    const nextLineRaw = (Array.isArray(lines) ? lines : []).slice((endIndex | 0) + 1).map(s => String(s || '').trim()).find(Boolean);
    if (nextLineRaw && /^DAY\b/i.test(nextLineRaw)) {
      const np = parseDayLine(nextLineRaw);
      if (!np.error && np.cfg.random) {
        if (!rngForceEnabled()) {
          return { ok: false, msg: 'Force RNG checkbox is off: cannot arm forced random outcomes for the next DAY (warning: forcing RNG can invalidate a TAS)' };
        }
        const armP = parseShopResult(await tasRngCall('arm', np.cfg.randomLauncher, np.cfg.outcome, String(np.cfg.cutscene)));
        if (!armP.ok) return { ok: false, msg: armP.msg || 'RNG arm failed' };
        window.__tasArmedRandomDay = { launcher: np.cfg.randomLauncher, outcome: np.cfg.outcome, cutscene: np.cfg.cutscene, at: Date.now() };
      }
      if (!np.error) {
        // Pre-arm the DAY config while still in the shop: tasDayTick then
        // waits for the engine/player to spawn and counts the click offset
        // from that deterministic point, instead of from whenever JS notices
        // the game screen after takeoff.
        // A DAY line written as {"launcher":"emptyLauncher","mode":"none"}
        // is the generic no-input/auto-launch template; if the shop has a
        // real launcher equipped (e.g. Coil bought earlier in the plan),
        // resolve that actual id now instead of failing the SWF's strict
        // expected-launcher check after takeoff.
        let dayCfg = np.cfg;
        let autoResolvedLauncher = false;
        const originalLauncherRaw = np.cfg.launcherRaw;
        const originalParts = buildDayParts(np.cfg).join(';');
        if (np.cfg.mode === 'none' && np.cfg.launcher === 'emptylauncher' && !nativeMode) {
          try {
            const sl = parseShopResult(await tasShopCall('slot', 'launcher', '', ''));
            if (sl.ok) {
              const actId = String((sl.fields || {}).id || '').trim();
              const actNorm = normalizeDayLauncher(actId);
              if (actId && actNorm && actNorm !== 'emptylauncher') {
                dayCfg = Object.assign({}, np.cfg, { launcherRaw: actId, launcher: actNorm });
                autoResolvedLauncher = true;
              }
            }
          } catch (_) {}
        }
        // Native: the SWF resolves an emptyLauncher+none template to the
        // equipped launcher itself inside tasDayTick (no shop-slot round-trip
        // needed here), and TAS_nativeBeginDayEnter arms the DAY config and
        // dispatches the Ready/Enter tap in the same command (the native SWF
        // auto-presses Enter again when ProgressScreen appears). That removes
        // both prep round-trips and the JS progress->game round-trip from the
        // END handoff. Browser keeps the synchronous EI slot lookup + begin +
        // DOM Enter path unchanged.
        const premParts = buildDayParts(dayCfg);
        const beginRaw = nativeMode
          ? await nativeCall('TAS_nativeBeginDayEnter', dayCfg.launcherRaw, dayCfg.mode, premParts.join(';'))
          : await tasDayCall('begin', dayCfg.launcherRaw, dayCfg.mode, premParts.join(';'));
        const pre = parseShopResult(beginRaw);
        if (!pre.ok) return { ok: false, msg: pre.msg || 'DAY pre-arm failed' };
        const preEnterSent = !!(nativeMode && pre.fields.enter === '1');
        window.__tasArmedDay = { launcherRaw: dayCfg.launcherRaw, originalLauncherRaw, originalParts, autoResolvedLauncher, mode: dayCfg.mode, parts: premParts.join(';'), at: Date.now() };
        const cleanUiCfg = cleanPathUiConfig();
        if (cleanUiCfg.enabled && !cleanUiCfg.valid) {
          window.__tasArmedDay = null;
          return { ok: false, msg: 'Realistic obstacle RNG day list invalid ("' + cleanUiCfg.raw + '"): ' + cleanUiCfg.spec.error };
        }
        const diyUiCfg = diyFullPowerUiConfig();
        if (diyUiCfg.enabled && !diyUiCfg.valid) {
          window.__tasArmedDay = null;
          return { ok: false, msg: 'The DIY full power day list invalid ("' + diyUiCfg.raw + '"): ' + diyUiCfg.spec.error };
        }
        const planCleanSpec = window.__tasPlannerCleanSpec;
        const planDiySpec = window.__tasPlannerDiySpec;
        let shopDayNum = null;
        let cleanTarget = null;
        let diyTarget = null;
        const wantCleanLookup = !!(np.cfg.clean || np.cfg.diy || (cleanUiCfg.enabled && cleanUiCfg.valid) || (diyUiCfg.enabled && diyUiCfg.valid) || (planCleanSpec && planCleanSpec.spec && planCleanSpec.spec.ok) || (planDiySpec && planDiySpec.spec && planDiySpec.spec.ok));
        if (wantCleanLookup) {
          try {
            const sp = parseShopResult(await tasShopCall('state', '', '', ''));
            if (sp.ok) {
              const d = Number((sp.fields || {}).day);
              if (Number.isFinite(d) && d >= 1) shopDayNum = Math.trunc(d);
            }
          } catch (_) {}
        }
        if (np.cfg.clean) {
          cleanTarget = { match: true, source: 'day-line', label: shopDayNum != null ? ('day ' + shopDayNum) : null };
        } else if (shopDayNum != null) {
          cleanTarget = plannerCleanTargetForDay(shopDayNum);
        }
        if (np.cfg.diy) {
          diyTarget = { match: true, source: 'day-line', label: shopDayNum != null ? ('day ' + shopDayNum) : null };
        } else if (shopDayNum != null) {
          diyTarget = plannerDiyFullPowerTargetForDay(shopDayNum);
        }
        if (cleanTarget && cleanTarget.match) {
          const ar = await armCleanPathRng({ day: shopDayNum, source: cleanTarget.source, targetLabel: cleanTarget.label });
          if (!ar.ok) {
            window.__tasArmedDay = null;
            return { ok: false, msg: ar.msg || 'realistic obstacle RNG arm failed' };
          }
        }
        if (diyTarget && diyTarget.match) {
          const ar = await armDiyFullPowerRng({ day: shopDayNum, source: diyTarget.source, targetLabel: diyTarget.targetLabel || diyTarget.label });
          if (!ar.ok) {
            window.__tasArmedDay = null;
            return { ok: false, msg: ar.msg || 'The DIY full power arm failed' };
          }
        }
        return { ok: true, enterSent: preEnterSent };
      }
    }
    return { ok: true };
  }
  async function plannerEndCommand(opts) {
    const options = opts || {};
    const pressEnter = plannerPressEnterKey;
    const readState = async () => {
      const raw = await tasShopCall('state', '', '', '');
      const p = parseShopResult(raw);
      const f = p.fields || {};
      return {
        ok: p.ok, msg: p.msg, screen: (f.screen || ''), mode: (f.mode || ''),
        tutorialShop: f.tutorialShop === '1',
        tutorialBox: uiSafeDecode(f.tutorialBox || ''),
        tutorialAuto: uiSafeDecode(f.tutorialAuto || ''),
        tutorialAutoBusy: f.tutorialAutoBusy === '1',
        tutorialAutoDone: f.tutorialAutoDone === '1',
        tutorialGift: f.tutorialGift === '1'
      };
    };
    if (nativeMode) {
      // Native fast END handoff: the SWF screen event carries screen+mode and
      // the native SWF auto-presses Enter when ProgressScreen appears (armed by
      // the shop Ready Enter tap, including the one sent inside
      // TAS_nativeBeginDayEnter). So JS needs no TAS_shop state round-trips
      // and no progress->game round-trip: one Enter tap + the two SWF screen
      // transitions, exactly like the browser path's synchronous dispatch.
      let screen = String(tasSwfScreen || (nativeState && nativeState.screen) || '');
      let mode = String(tasSwfScreenMode || '');
      const waitNativeGame = async (timeoutMs) => {
        if (tasSwfScreen === 'game') return { screen: 'game', mode: String(tasSwfScreenMode || mode) };
        const deadline = Date.now() + timeoutMs;
        while (Date.now() < deadline) {
          const res = await waitForTasEvent('screen', (ev) => ev.screen === 'game', Math.max(1, deadline - Date.now()),
            () => (tasSwfScreen === 'game' ? { screen: 'game', mode: String(tasSwfScreenMode || mode) } : null));
          if (!res.ok) return { screen: String(tasSwfScreen || screen), mode: String(tasSwfScreenMode || mode), timeout: true };
          if (res.immediate) {
            const v = res.value || {};
            return { screen: 'game', mode: String(v.mode || tasSwfScreenMode || mode) };
          }
          const ev = res.event || {};
          if (ev.mode) mode = String(ev.mode);
          if (tasSwfScreenMode) mode = String(tasSwfScreenMode);
          return { screen: 'game', mode };
        }
        return { screen: String(tasSwfScreen || screen), mode: String(tasSwfScreenMode || mode), timeout: true };
      };
      if (!screen) {
        const st0 = await readState();
        if (!st0.ok) return { ok: false, msg: st0.msg || 'TAS_shop bridge unavailable (load the modded SWF)' };
        screen = st0.screen; mode = st0.mode || mode;
      }
      if (screen === 'shop' || screen === 'progress') {
        // firstEnterDone: the Ready Enter was already tapped (input packing
        // END overlap or TAS_nativeBeginDayEnter); the SWF auto-Enter handles
        // ProgressScreen. Otherwise tap Enter now via TAS_keyTap: the SWF
        // dispatches it to the current screen and arms auto-Enter when in shop.
        if (!options.firstEnterDone) pressEnter();
        const w = await waitNativeGame(20000);
        if (w.timeout) return { ok: false, msg: 'END timed out waiting for takeoff to start the day (screen=' + w.screen + ')' };
        screen = w.screen; mode = w.mode || mode;
      }
      if (screen !== 'game') return { ok: false, msg: 'END: expected shop or progress screen, found ' + (screen || 'unknown') };
      return { ok: true, status: 'END OK: left shop and started day (screen=' + screen + ', mode=' + (mode || '?') + ')' };
    }
    let st = await readState();
    if (!st.ok) return { ok: false, msg: st.msg || 'TAS_shop bridge unavailable (load the modded SWF)' };
    let screen = st.screen, mode = st.mode;
    // Event-driven screen wait: no 25 ms TAS_shop state polling. The patched
    // SWF pushes MainMenu.tasNotifyEvents() screen changes synchronously from
    // the GUI tick, and we read state once when the target screen arrives.
    const waitScreen = async (targets, timeoutMs) => {
      const deadline = Date.now() + timeoutMs;
      let cur = await readState();
      if (!cur.ok) return { screen, mode, error: cur.msg };
      screen = cur.screen || screen;
      mode = cur.mode || mode;
      if (targets.includes(screen)) return { screen, mode };
      while (Date.now() < deadline) {
        const res = await waitForTasEvent('screen', (ev) => targets.includes(ev.screen), Math.max(1, deadline - Date.now()));
        if (!res.ok) break;
        const post = await readState();
        if (!post.ok) return { screen: String(res.event.screen || screen), mode, error: post.msg };
        screen = post.screen || String(res.event.screen || screen);
        if (post.mode) mode = post.mode;
        if (targets.includes(screen)) return { screen, mode };
      }
      return { screen, mode, timeout: true };
    };
    const tutorialPending = (st) => !!(st && st.ok && (st.screen === 'tutorial' || st.tutorialShop || st.tutorialBox === 'consumable' || st.tutorialAutoBusy));
    const waitTutorialSettled = async (timeoutMs) => {
      const deadline = Date.now() + timeoutMs;
      let st = await readState();
      while (Date.now() < deadline) {
        if (st.ok) {
          if (st.tutorialAuto === 'error') return Object.assign({}, st, { error: 'auto-tutorial error' });
          const busy = tutorialPending(st);
          if (!busy && (st.screen === 'progress' || st.screen === 'game')) return st;
          if (!busy && st.screen !== 'progress' && st.screen !== 'game' && st.screen !== 'other') return st;
        }
        await sleep(25);
        st = await readState();
      }
      return st;
    };
    if (screen === 'shop') {
      // With input packing END overlap, the first Ready Enter was already
      // pressed on the previous shop line's final input frame; just wait for
      // the progress/game screen event without pressing Enter in the shop again.
      if (!options.firstEnterDone) pressEnter();
      const w = await waitScreen(['progress', 'game', 'tutorial'], 8000);
      if (w.error) return { ok: false, msg: 'END state query failed: ' + w.error };
      if (w.timeout) return { ok: false, msg: 'END timed out waiting for shop Ready transition (screen=' + w.screen + ')' };
      screen = w.screen; mode = w.mode;
    }
    // First-time purchase bonus tutorial: the SWF auto-finisher recognizes the
    // StoryProgressScreen "consumable" TutorialBox and completes it via the
    // real PaidShopTutorial first-free consumable purchase. Wait for it to
    // finish and return to the progress screen before pressing Enter for takeoff.
    if (screen === 'progress' || screen === 'tutorial' || screen === 'other') {
      let tst = await readState();
      if (tst.ok && tutorialPending(tst)) {
        const tw = await waitTutorialSettled(20000);
        if (tw && tw.error) return { ok: false, msg: 'END tutorial wait failed: ' + tw.error };
        if (tw && tw.ok) { screen = tw.screen || screen; if (tw.mode) mode = tw.mode; }
      } else if (tst.ok && tst.screen === 'other') {
        // Transition progress -> tutorial/other may not have registered the
        // tutorial shop yet; give the auto-finisher a brief chance to resolve.
        const tw = await waitTutorialSettled(3000);
        if (tw && tw.ok && tw.screen && tw.screen !== 'other') { screen = tw.screen; if (tw.mode) mode = tw.mode; }
      }
    }
    if (screen === 'progress') {
      // The screen event means ProgressScreen is live and no tutorial is
      // pending; press Enter directly for takeoff.
      const pre = await readState();
      if (pre.ok) { screen = pre.screen || screen; if (pre.mode) mode = pre.mode; }
      if (tutorialPending(pre)) {
        const tw = await waitTutorialSettled(20000);
        if (tw && tw.error) return { ok: false, msg: 'END tutorial wait failed: ' + tw.error };
        if (tw && tw.ok) { screen = tw.screen || screen; if (tw.mode) mode = tw.mode; }
      }
      if (screen === 'shop') return { ok: false, msg: 'END: unexpectedly back in shop before takeoff' };
      if (screen !== 'game') {
        pressEnter();
        const w = await waitScreen(['game'], 8000);
        if (w.error) return { ok: false, msg: 'END state query failed: ' + w.error };
        if (w.timeout) return { ok: false, msg: 'END timed out waiting for takeoff to start the day (screen=' + w.screen + ')' };
        screen = w.screen; mode = w.mode;
      }
    }
    if (screen !== 'game') return { ok: false, msg: 'END: expected shop or progress screen, found ' + (screen || 'unknown') };
    const fin = await readState();
    if (fin.ok) { screen = fin.screen || screen; if (fin.mode) mode = fin.mode; }
    if (screen !== 'game') return { ok: false, msg: 'END: unexpectedly left game screen before takeoff (screen=' + screen + ')' };
    return { ok: true, status: 'END OK: left shop and started day (screen=' + screen + ', mode=' + (mode || '?') + ')' };
  }

  // =========================================================================
  // Extended menu commands: bonus shop, black market, My Purchases, codes,
  // Sardine->BP conversion, bought Booster Pack opening (TAS_uiInput driver).
  // All of these execute the real SWF UI handlers click-by-click / wheel notch
  // by wheel notch through the per-frame SWF driver; frame costs are the
  // driver's actual ticks (no direct stock transactions or artificial waits).
  // =========================================================================
  const BONUS_SHOP_SLOTS = [
    { id: 'bonusMoney', name: 'Boost Income' },
    { id: 'bonusInterest', name: 'Money Interest' },
    { id: 'bonusLaunchPower', name: 'Premium Spring' },
    { id: 'bonusStagePower', name: 'Turbocompressor' },
    { id: 'bonusBoostPower', name: 'Potentiometer' },
    { id: 'bonusStageFuel', name: 'Improved Fuel' },
    { id: 'bonusBoostFuel', name: 'Fuel Compression' },
    { id: 'bonusDrag', name: 'Aerodynamics' },
    { id: 'bonusWind', name: 'Counter-winds' },
    { id: 'bonusImpact', name: 'Spring-Plating' },
    { id: 'bonusBetterStart', name: 'Secret Ingredient' },
    { id: 'bonusLessObstacles', name: 'Traffic Control' },
    { id: 'bonusOverBodiesAndLaunchers', name: 'The Golden Wrench' },
    { id: 'bonusOverStages', name: 'The Golden Hammer' },
    { id: 'bonusOverBoosts', name: 'The Golden Pliers' },
    { id: 'bonusOver', name: 'The Golden Scope' },
    { id: 'bonusSpeed', name: 'Polishing' },
    { id: 'bonusGravity', name: 'My lil black hole' },
    { id: 'bonusBpPerDay', name: 'Fidelity Card' },
    { id: 'bonusVCR', name: 'VCR' },
    { id: 'bonusPowerEarninator', name: 'Earninator Booster' },
    { id: 'bonusPowerFloatifier', name: 'Floatifier Booster' },
    { id: 'bonusPowerSpeedifier', name: 'Speedifier Booster' },
    { id: 'bonusPowerSmashifier', name: 'Smashifier Booster' },
  ];
  // ad = ShopHintScreen monitor advertisement id from BlackMarketAds.forSale()
  // (these are the only items the monitor can advertise with a purchase popup).
  const BLACK_MARKET_ITEMS = [
    { key: 'booster', label: 'Booster packs', swf: 'booster pack', ad: 'booster', names: ['booster', 'boosters', 'booster pack', 'booster packs', 'pack', 'packs', 'cards', 'card pack'] },
    { key: 'powerpack', label: 'Power pack', swf: 'power pack', ad: 'power-pack', names: ['power pack', 'power packs', 'powerpack', 'power-pack'] },
    { key: 'items', label: 'Extra items', swf: 'extra items', ad: 'items', names: ['extra items', 'extra item', 'items', 'extraitems'] },
    { key: 'upgrades', label: 'Extended upgrades', swf: 'extended upgrades', ad: 'upgrades', names: ['extended upgrades', 'extended upgrade', 'upgrades', 'upgrade', 'extra upgrades'] },
    { key: 'cheats', label: 'Cheat options', swf: 'cheat options', ad: 'cheats', names: ['cheat options', 'cheat option', 'cheats', 'cheat', 'cheatoptions'] },
    { key: 'timewarp', label: 'Time warp', swf: 'time warp', ad: 'time-warp', names: ['time warp', 'timewarp', 'warp', 'fast forward', 'fastforward'] },
    { key: 'autopilot', label: 'Autopilot routines', swf: 'autopilot routines', ad: 'autopilot', names: ['autopilot routines', 'autopilot routine', 'autopilot', 'routines', 'programs', 'flight programs'] },
    { key: 'bundle', label: 'Best value bundle', swf: 'bundle', ad: 'bundle', names: ['bundle', 'the bundle', 'best value bundle', 'best value', 'extras bundle'] },
    { key: 'consumable1', label: 'Earninator', swf: 'earninator', ad: 'power1', names: ['earninator', 'earinators', 'earninator booster', 'power1', 'consumable1'] },
    { key: 'consumable2', label: 'Floatifier', swf: 'floatifier', ad: 'power2', names: ['floatifier', 'floatifiers', 'floatifier booster', 'power2', 'consumable2'] },
    { key: 'consumable3', label: 'Speedifier', swf: 'speedifier', ad: 'power3', names: ['speedifier', 'speedifiers', 'speedifier booster', 'power3', 'consumable3'] },
    { key: 'consumable4', label: 'Smashifier', swf: 'smashifier', ad: 'power4', names: ['smashifier', 'smashifiers', 'smashifier booster', 'power4', 'consumable4'] },
    { key: 'bonuspoints', label: 'Bonus points (100 BP)', swf: 'bonus points', ad: 'bonus-points', names: ['bonus points', 'bonus point', 'bp', 'bps', 'points'] },
  ];
  function resolveBonusShopSlotArg(arg) {
    const want = shopNormName(arg);
    if (!want) return null;
    let best = null, count = 0;
    for (const it of BONUS_SHOP_SLOTS) {
      const idn = shopNormName(it.id), nm = shopNormName(it.name);
      const shortId = idn.startsWith('bonus') ? idn.slice(5) : idn;
      if (nm === want || idn === want || shortId === want) return it;
      if (nm.indexOf(want) >= 0 || idn.indexOf(want) >= 0 || shortId.indexOf(want) >= 0) { best = it; count++; }
    }
    return count === 1 ? best : null;
  }
  function resolveBlackMarketItemArg(arg) {
    const want = shopNormName(arg);
    if (!want) return null;
    for (const it of BLACK_MARKET_ITEMS) {
      if (shopNormName(it.key) === want) return it;
      for (const n of it.names) if (shopNormName(n) === want) return it;
    }
    return null;
  }
  // Planner speed commands: toggle (or explicitly set) the game's stock
  // Time Warp speed modes with the real F/G keys (Input.fastForward ->
  // Main.toggleTurbo x1.45 / off; Input.slowMotion -> Main.toggleSloMo x0.33 /
  // off). No direct writes to Main._deltaTurboMult are performed.
  function parseSpeedPlannerCommand(line) {
    const s = String(line || '').trim();
    if (!s) return null;
    let m;
    // Toggle forms (no leading "speed"): fast forward / ff / turbo / fast,
    // slowmo / slow motion / slomo / slow, normal / norm [speed].
    if ((m = s.match(/^(?:toggle\s+)?(?:fast[\s-]*forward|fastforward|ff|turbo|fast)$/i))) {
      return { type: 'speed', action: 'toggle', kind: 'fast', label: 'Fast forward' };
    }
    if ((m = s.match(/^(?:toggle\s+)?(?:slow[\s-]*mo(?:tion)?|slowmo|slomo|slow|slow-mo|slow motion)$/i))) {
      return { type: 'speed', action: 'toggle', kind: 'slow', label: 'Slow motion' };
    }
    if ((m = s.match(/^(?:toggle\s+)?(?:normal|norm)(?:[\s-]*speed)?$/i))) {
      return { type: 'speed', action: 'toggle', kind: 'normal', label: 'Normal speed' };
    }
    // Explicit "speed <mode>" forms set the live multiplier to the target.
    m = s.match(/^speed\s+(fast(?:[\s-]*forward)?|ff|turbo|slow(?:[\s-]*mo(?:tion)?)?|slomo|normal|norm|off|reset)$/i);
    if (m) {
      const tok = m[1].toLowerCase().replace(/[\s-]+/g, '');
      if (/^(fast|fastforward|ff|turbo)$/.test(tok)) return { type: 'speed', action: 'set', kind: 'fast', label: 'Fast forward' };
      if (/^(slow|slowmo|slowmotion|slomo)$/.test(tok)) return { type: 'speed', action: 'set', kind: 'slow', label: 'Slow motion' };
      return { type: 'speed', action: 'set', kind: 'normal', label: 'Normal speed' };
    }
    return null;
  }

  async function runSpeedPlannerCommand(cmd) {
    const kind = String((cmd && cmd.kind) || 'normal').toLowerCase();
    const action = String((cmd && cmd.action) || 'toggle').toLowerCase() === 'set' ? 'set' : 'toggle';
    const waitMs = (ms) => new Promise((r) => setTimeout(r, ms));
    const fmtSpd = (v) => 'x' + String(Number(Number(v).toFixed(2)));
    let st = null;
    try { st = await tasUiStateCall(); } catch (e) { st = { ok: false, msg: String((e && e.message) || e) }; }
    if (!st || !st.ok) return { ok: false, msg: (st && st.msg) || 'SWF state unavailable for speed command' };
    const f = st.fields || {};
    if (String(f.boughtTimeWarp || '0') !== '1') {
      return { ok: false, msg: 'Fast forward / slow motion requires the Time Warp upgrade from the Black Market (boughtTimeWarp=0; run "buy time warp" first)' };
    }
    const readSpeed = () => {
      let v = Number(swfState.speedMultiplier);
      if (!Number.isFinite(v) || v <= 0) v = 1;
      return v;
    };
    const waitChange = async (prev, timeoutMs = 1500) => {
      const t0 = Date.now();
      while (Date.now() - t0 < timeoutMs) {
        const cur = readSpeed();
        if (Math.abs(cur - prev) > 0.01) return cur;
        await waitMs(25);
      }
      return readSpeed();
    };
    const before = readSpeed();
    let cur = before;
    const keysUsed = [];
    const press = async (letter) => {
      await tapGameSpeedKey(letter);
      keysUsed.push(String(letter).toUpperCase());
      const next = await waitChange(cur, 1500);
      const changed = Math.abs(next - cur) > 0.01;
      if (changed) cur = next;
      return changed;
    };
    const scr = String(f.screen || '');
    if (action === 'toggle') {
      let key = '';
      if (kind === 'fast') key = 'f';
      else if (kind === 'slow') key = 'g';
      else if (cur > 1.009) key = 'f';
      else if (cur < 0.991) key = 'g';
      if (!key) {
        return {
          ok: true,
          status: 'NORMAL SPEED OK: already ' + fmtSpd(cur) + ' (no key needed) | screen=' + scr,
          fields: { speedBefore: String(before), speedAfter: String(cur), key: '', action: 'toggle', kind }
        };
      }
      const changed = await press(key);
      if (!changed) {
        return { ok: false, msg: 'Speed key ' + key.toUpperCase() + ' had no effect (live speed remains ' + fmtSpd(cur) + '; a cutscene/dialog/text focus may be blocking speed changes)' };
      }
      let label = '';
      if (kind === 'fast') label = cur > 1.001 ? 'FAST FORWARD OK' : 'FAST FORWARD OFF OK';
      else if (kind === 'slow') label = cur < 0.999 ? 'SLOW MOTION OK' : 'SLOW MOTION OFF OK';
      else label = 'NORMAL SPEED OK';
      const fn = key === 'f' ? 'toggleTurbo' : 'toggleSloMo';
      return {
        ok: true,
        status: label + ': ' + fmtSpd(before) + ' -> ' + fmtSpd(cur) + ' (key ' + key.toUpperCase() + ', stock ' + fn + ') | screen=' + scr,
        fields: { speedBefore: String(before), speedAfter: String(cur), key: key.toUpperCase(), action: 'toggle', kind }
      };
    }
    const target = kind === 'fast' ? 1.45 : (kind === 'slow' ? 0.33 : 1);
    let guard = 0;
    while (Math.abs(cur - target) >= 0.01 && guard < 4) {
      guard++;
      let key = '';
      if (kind === 'fast') key = cur <= 1.001 ? 'f' : '';
      else if (kind === 'slow') key = cur >= 0.999 ? 'g' : '';
      else key = cur > 1.009 ? 'f' : (cur < 0.991 ? 'g' : '');
      if (!key) break;
      const changed = await press(key);
      if (!changed) break;
    }
    if (Math.abs(cur - target) >= 0.01) {
      return { ok: false, msg: 'SPEED ' + kind.toUpperCase() + ' failed: wanted ' + fmtSpd(target) + ', live ' + fmtSpd(cur) + ' (keys=' + (keysUsed.join('') || 'none') + ')' };
    }
    const label = kind === 'fast' ? 'FAST FORWARD OK' : (kind === 'slow' ? 'SLOW MOTION OK' : 'NORMAL SPEED OK');
    return {
      ok: true,
      status: label + ': ' + fmtSpd(before) + ' -> ' + fmtSpd(cur) + ' (keys=' + (keysUsed.join('') || 'none') + ', stock speed keys) | screen=' + scr,
      fields: { speedBefore: String(before), speedAfter: String(cur), keys: keysUsed.join(''), action: 'set', kind }
    };
  }

  // Planner REWIND command: restore a day save state (full profile snapshot
  // captured by the SWF auto day-state option) and reopen the shop for that
  // day. Syntax: REWIND <day> | REWIND DAY <day> | REWIND LAST (aliases
  // RESTORE). Later-day snapshots are discarded by the SWF so replaying from
  // here records fresh branches.
  function parseRewindPlannerCommand(line) {
    const s = String(line || '').trim();
    if (!s) return null;
    const m = s.match(/^(?:REWIND|RESTORE)\b(?:\s+(?:TO\s+)?(?:DAY\s*)?(\d+|LAST|LATEST|NEWEST|PREV))?$/i);
    if (!m) return null;
    const arg = m[1] ? String(m[1]).toLowerCase() : 'last';
    if (/^\d+$/.test(arg)) {
      const day = Number(arg);
      if (!Number.isFinite(day) || day < 1) return { error: 'REWIND needs a day number >= 1 or LAST' };
      return { type: 'rewind', arg: String(Math.trunc(day)), day: Math.trunc(day) };
    }
    return { type: 'rewind', arg: 'last', day: 0 };
  }
  async function runRewindPlannerCommand(cmd) {
    if (cmd && cmd.error) return { ok: false, msg: cmd.error };
    const r = await restoreDayState(cmd && cmd.arg ? cmd.arg : 'last', { fromPlanner: true });
    if (!r || !r.ok) return { ok: false, msg: (r && r.msg) || 'rewind failed' };
    const st = r.state || {};
    return {
      ok: true,
      status: 'REWIND OK: restored day ' + r.day + ' save state (shop reopened; later day states cleared) | ' + (st.count || 0) + ' day state(s) saved | screen=' + (st.screen || 'shop'),
      fields: { day: String(r.day) },
    };
  }

  function parseExtendedPlannerCommand(line) {
    const s = String(line || '').trim();
    if (!s) return null;
    let m;
    if ((m = s.match(/^open\s+(?:bp|bonus(?:\s+points?)?)\s+shop$/i))) return { type: 'openbp' };
    if ((m = s.match(/^leave\s+(?:bp|bonus(?:\s+points?)?)\s+shop$/i))) return { type: 'leavebonus' };
    if (/^open\s+black\s*market$/i.test(s)) return { type: 'openbm' };
    if (/^open\s+(?:my\s+)?purchases$/i.test(s)) return { type: 'openpurchases' };
    if (/^leave\s+black\s*market$/i.test(s)) return { type: 'leaveblack' };
    if (/^leave\s+(?:my\s+)?purchases$/i.test(s)) return { type: 'leavepurchases' };
    if (/^upgrade\b/i.test(s)) {
      m = s.match(/^upgrade\s+(.+?)\s+(max|full|all|\d+)\s*$/i);
      if (!m) return { type: 'error', error: 'upgrade syntax: upgrade <bonus shop slot> <times|max> (e.g. upgrade boost income max)' };
      const slotRaw = m[1].trim();
      const amtTok = m[2].toLowerCase();
      const slotInfo = resolveBonusShopSlotArg(slotRaw);
      if (!slotInfo) {
        const names = BONUS_SHOP_SLOTS.map(it => it.name + ' (' + it.id + ')').join(', ');
        return { type: 'error', error: 'Unknown bonus shop slot "' + slotRaw + '". Use a bonus shop item name or id: ' + names };
      }
      return { type: 'bpupgrade', slotRaw, slotId: slotInfo.id, slotName: slotInfo.name, amountTok: ['max', 'full', 'all'].includes(amtTok) ? 'max' : amtTok };
    }
    if (/^enter\s+code\b/i.test(s)) {
      m = s.match(/^enter\s+code\s*:?\s*(.*)$/i);
      const code = m ? m[1].trim() : '';
      if (!code) return { type: 'error', error: 'enter code syntax: enter code: <code>' };
      if (code.toLowerCase() === 'stefan') return { type: 'error', error: 'The "stefan" code is only a game-quitting easter egg, not a reward code; enter code does not support it.' };
      return { type: 'entercode', code };
    }
    if (/^buy\b/i.test(s)) {
      m = s.match(/^buy\s+(.+)$/i);
      if (!m) return { type: 'error', error: 'buy syntax: buy <black market item> [count]' };
      let rest = m[1].trim();
      let count = 1;
      const toks = rest.split(/\s+/).filter(Boolean);
      let countExplicit = false;
      if (toks.length > 1 && /^\d+$/.test(toks[toks.length - 1])) {
        count = Number(toks[toks.length - 1]);
        countExplicit = true;
        toks.pop();
        rest = toks.join(' ');
      }
      const itemInfo = resolveBlackMarketItemArg(rest);
      if (!itemInfo) {
        const names = BLACK_MARKET_ITEMS.map(it => it.label).join(', ');
        return { type: 'error', error: 'Unknown black market item "' + rest + '". Available items: ' + names };
      }
      if (count < 1) return { type: 'error', error: 'buy count must be a positive whole number' };
      const isConsumable = /^consumable[1-4]$/.test(itemInfo.key);
      if (countExplicit && !isConsumable && count !== 1) return { type: 'error', error: 'buy count is only supported for black market consumables (earninator/floatifier/speedifier/smashifier)' };
      if (itemInfo.key === 'bonuspoints' && countExplicit) return { type: 'error', error: 'Use "buy bonus points" for the minimum 100 BP purchase or "convert <sardines> sardines to bp" to choose the Sardine amount.' };
      return { type: 'buy', key: itemInfo.key, label: itemInfo.label, swfItem: itemInfo.swf, ad: itemInfo.ad || '', count: isConsumable ? Math.min(50, count) : 1 };
    }
    if (/^convert\b/i.test(s)) {
      m = s.match(/^convert\s+(\d+)\s+sardines?\s+(?:to|into)\s+bp(?:\s+points?)?$/i);
      if (!m) return { type: 'error', error: 'convert syntax: convert <sardines> sardines to bp' };
      const n = Number(m[1]);
      if (!Number.isFinite(n) || n < 4) return { type: 'error', error: 'convert needs at least 4 Sardines (4 Sardines = 100 BP)' };
      return { type: 'convert', sardines: Math.floor(n) };
    }
    if (/^leave\b/i.test(s)) return null;
    return null;
  }
  function parseBlackMarketPackLine(line) {
    const s = String(line || '').trim();
    const m = s.match(/^open\s+pack(?:\s+(.*))?$/i);
    if (!m) return null;
    const rest = String(m[1] || '').trim();
    if (!rest) return { slot: 1, slotExplicit: false, repeat: 0, error: '' };
    if (rest.charAt(0) === '{') {
      try {
        const cfg = JSON.parse(rest);
        if (!cfg || typeof cfg !== 'object' || Array.isArray(cfg)) return { error: 'open pack (black market) JSON must be an object' };
        let slot = 1, slotExplicit = false;
        if (cfg.slot !== undefined) { slot = Number(cfg.slot); slotExplicit = true; }
        if (!Number.isInteger(slot) || slot < 1 || slot > 4) return { error: 'open pack (black market) slot must be 1-4' };
        const repRaw = cfg.repeat !== undefined ? cfg.repeat : (cfg.another !== undefined ? cfg.another : (cfg.buyAnother !== undefined ? cfg.buyAnother : 0));
        const repeat = Number(repRaw);
        if (!Number.isInteger(repeat) || repeat < 0 || repeat > 99) return { error: 'open pack (black market) repeat must be 0-99' };
        return { slot, slotExplicit, repeat, error: '' };
      } catch (e) { return { error: 'open pack (black market) JSON error: ' + ((e && e.message) || e) }; }
    }
    const toks = rest.split(/\s+/).filter(Boolean);
    let slot = 1, slotExplicit = false, repeat = 0;
    let i = 0;
    if (/^[1-4]$/.test(toks[0])) { slot = Number(toks[0]); slotExplicit = true; i = 1; }
    while (i < toks.length) {
      const t = toks[i].toLowerCase();
      if (t === 'repeat' || t === 'another' || t === 'again') {
        i++;
        const nRaw = toks[i];
        if (!/^\d+$/.test(String(nRaw || ''))) return { error: 'open pack (black market) ' + t + ' needs a count 0-99 (number of additional packs bought with Buy Another Pack)' };
        const n = Number(nRaw);
        if (n > 99) return { error: 'open pack (black market) repeat must be 0-99' };
        repeat = n;
        i++;
        continue;
      }
      return { error: 'open pack (black market) syntax: open pack [1-4] [repeat N] (N = additional packs via Buy Another Pack)' };
    }
    return { slot, slotExplicit, repeat, error: '' };
  }
  async function tasUiInputCall(seqId, spec) {
    try {
      if (nativeMode) return await nativeCall('TAS_uiInput', String(seqId || ''), String(spec || ''));
      const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
      if (!api || typeof api.callExternalInterface !== 'function') return 'err|msg=SWF player not available';
      let r = api.callExternalInterface('TAS_uiInput', String(seqId || ''), String(spec || ''));
      if (r && typeof r.then === 'function') r = await r;
      return (r === undefined || r === null) ? '' : String(r);
    } catch (e) {
      return 'err|msg=' + String((e && e.message) || e);
    }
  }
  function uiSafeDecode(v) {
    const s = String(v == null ? '' : v);
    if (s.indexOf('%') < 0) return s;
    try { return decodeURIComponent(s); } catch (_) { return s; }
  }
  function uiNormFields(fields) {
    const out = {};
    if (!fields) return out;
    for (const k of Object.keys(fields)) out[k] = uiSafeDecode(fields[k]);
    return out;
  }
  async function tasUiStateCall() {
    let raw = '';
    try { raw = await tasUiInputCall('state', 'op=state'); } catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
    const p = parseShopResult(raw);
    return { ok: p.ok, msg: uiSafeDecode(p.msg || ''), fields: uiNormFields(p.fields || {}), raw };
  }
  async function runUiSequenceSpec(spec, timeoutMs, label) {
    const seqId = 'u' + (++tasShopSeqCounter).toString(36) + '_' + Date.now().toString(36);
    let timer = 0;
    const doneP = new Promise((resolve) => {
      const finish = (val) => { try { clearTimeout(timer); } catch (_) {} tasShopSeqPending.delete(seqId); resolve(val); };
      tasShopSeqPending.set(seqId, finish);
      timer = setTimeout(() => {
        if (!tasShopSeqPending.has(seqId)) return;
        tasShopSeqPending.delete(seqId);
        resolve({ seqId, result: 'err|msg=' + label + ' timeout (no completion event from SWF UI driver)', trace: '' });
      }, Math.max(1000, Number(timeoutMs) || 20000));
    });
    const startRaw = await tasUiInputCall(seqId, spec);
    const sp = parseShopResult(startRaw);
    if (!sp.ok) {
      const finish = tasShopSeqPending.get(seqId);
      if (finish) finish({ seqId, result: 'err|msg=' + (uiSafeDecode(sp.msg || '') || startRaw || 'TAS_uiInput failed'), trace: '' });
    }
    const done = await doneP;
    const raw = String(done && done.result || '');
    const tr = String(done && done.trace || '');
    tasLastShopSeqTrace = tr;
    try { window.__tasLastUiTrace = tr; } catch (_) {}
    const p = parseShopResult(raw);
    return { ok: p.ok, msg: uiSafeDecode(p.msg || ''), fields: uiNormFields(p.fields || {}), raw, trace: tr, seqId, label };
  }
  function uiStatusLine(ok, status) { return { ok: !!ok, status: status || '', msg: ok ? '' : (status || '') }; }
  async function runExtendedUiCommand(cmd, ctx) {
    const uictx = ctx || {};
    const enc = (v) => encodeURIComponent(String(v == null ? '' : v));
    const fail = (r) => ({ ok: false, msg: (r && (r.msg || r.raw)) || 'command failed', fields: (r && r.fields) || {}, trace: (r && r.trace) || '' });
    if (cmd.type === 'openbp') {
      const r = await runUiSequenceSpec('op=openbp', 12000, 'open bp shop');
      if (!r.ok) return fail(r);
      const f = r.fields;
      return { ok: true, status: 'OPEN BP SHOP OK' + (f.already === '1' ? ' (already open)' : '') + ' | screen=' + (f.screen || 'bonusshop'), fields: f, trace: r.trace };
    }
    if (cmd.type === 'leavebonus') {
      const r = await runUiSequenceSpec('op=leavebonus', 12000, 'leave bonus shop');
      if (!r.ok) return fail(r);
      const f = r.fields;
      return { ok: true, status: 'LEAVE BONUS SHOP OK' + (f.already === '1' ? ' (already out)' : '') + ' | screen=' + (f.screen || 'shop'), fields: f, trace: r.trace };
    }
    if (cmd.type === 'bpupgrade') {
      const r = await runUiSequenceSpec('op=bpupgrade;slot=' + enc(cmd.slotId || cmd.slotRaw) + ';amount=' + enc(cmd.amountTok), 20000, 'upgrade ' + cmd.slotRaw + ' ' + cmd.amountTok);
      if (!r.ok) return fail(r);
      const f = r.fields;
      return { ok: true, status: 'UPGRADE ' + (f.name || cmd.slotName || cmd.slotRaw) + ' OK: upgraded ' + (f.upgraded || '0') + ' -> level ' + (f.level || '?') + '/' + (f.maxLevel || '?') + ' (cost ' + (f.cost || '0') + ' BP, BP left ' + (f.bp || '0') + ', stopped=' + (f.stopped || 'requested') + ', ' + (f.ticks || '0') + 'f)', fields: f, trace: r.trace, screen: 'bonusshop' };
    }
    if (cmd.type === 'openbm') {
      let spec = 'op=openbm';
      if (uictx.forceBuyAd) spec += ';buyAd=' + enc(uictx.forceBuyAd);
      const r = await runUiSequenceSpec(spec, 15000, 'open black market');
      if (!r.ok) return fail(r);
      const f = r.fields;
      let offerNote = '';
      if (f.offerOpen === '1' && f.forcedAd) {
        offerNote = ' (forced monitor ad ' + f.forcedAd + ' -> popup ' + (f.popup || '?') + ' ready; next buy uses the popup menu)';
      } else if (f.rejectedOffer) {
        const adTxt = (f.ad && f.ad !== 'black-market') ? ' for ad ' + f.ad : '';
        offerNote = ' (rejected advertised-item popup ' + f.rejectedOffer + adTxt + ')';
      } else if (f.closedOffer) {
        offerNote = ' (closed random offer dialog ' + f.closedOffer + ')';
      }
      const from = f.from ? ' | from=' + f.from : '';
      return { ok: true, status: 'OPEN BLACK MARKET OK' + (f.already === '1' ? ' (already open)' : '') + offerNote + from + ' | screen=' + (f.screen || 'blackmarket'), fields: f, trace: r.trace, screen: 'blackmarket' };
    }
    if (cmd.type === 'openpurchases') {
      const r = await runUiSequenceSpec('op=openpurchases', 15000, 'open my purchases');
      if (!r.ok) return fail(r);
      const f = r.fields;
      const from = f.from ? ' | from=' + f.from : '';
      return { ok: true, status: 'OPEN MY PURCHASES OK' + (f.already === '1' ? ' (already open)' : '') + from + ' | screen=' + (f.screen || 'purchases'), fields: f, trace: r.trace, screen: 'purchases' };
    }
    if (cmd.type === 'leavepurchases') {
      const r = await runUiSequenceSpec('op=leavepurchases', 15000, 'leave my purchases');
      if (!r.ok) return fail(r);
      const f = r.fields;
      return { ok: true, status: 'LEAVE MY PURCHASES OK | screen=' + (f.screen || 'shop'), fields: f, trace: r.trace, screen: f.screen || '' };
    }
    if (cmd.type === 'leaveblack') {
      const r = await runUiSequenceSpec('op=leaveblack', 15000, 'leave black market');
      if (!r.ok) return fail(r);
      const f = r.fields;
      return { ok: true, status: 'LEAVE BLACK MARKET OK' + (f.already === '1' ? ' (already out)' : '') + ' | screen=' + (f.screen || 'shop'), fields: f, trace: r.trace, screen: f.screen || '' };
    }
    if (cmd.type === 'entercode') {
      const r = await runUiSequenceSpec('op=entercode;code=' + enc(cmd.code), 30000, 'enter code');
      const codeScreen = (r.fields && r.fields.screen) ? r.fields.screen : ((r.fields && r.fields.codeSource === 'purchases') ? 'purchases' : 'menu');
      if (!r.ok) {
        const f = r.fields || {};
        const msg = r.msg || 'Code redemption failed';
        return { ok: false, msg, fields: f, trace: r.trace, screen: (f.screen || codeScreen) };
      }
      const f = r.fields;
      const codeFrom = f.codeSource ? ' | from=' + f.codeSource : '';
      return { ok: true, status: 'ENTER CODE "' + cmd.code + '" OK: ' + (f.message || f.title || 'reward given') + ' (BP ' + (f.bpBefore || '?') + ' -> ' + (f.bpAfter || '?') + ', Sardines ' + (f.sardinesBefore || '?') + ' -> ' + (f.sardinesAfter || '?') + ', reward keys ' + (f.rewardKeysBefore || '?') + ' -> ' + (f.rewardKeysAfter || '?') + ', unlock keys ' + (f.unlockKeysBefore || '?') + ' -> ' + (f.unlockKeysAfter || '?') + (Number(f.dialogsClosed || 0) > 0 ? ', closed ' + f.dialogsClosed + ' reward dialog(s)' : '') + ')' + codeFrom + ' | screen=' + (f.screen || codeScreen), fields: f, trace: r.trace, screen: (f.screen || codeScreen) };
    }
    if (cmd.type === 'buy') {
      let spec = 'op=buy;item=' + enc(cmd.swfItem) + ';count=' + String(cmd.count || 1);
      if (uictx.offerPopup) spec += ';offer=1' + (uictx.offerAd ? ';offerAd=' + enc(uictx.offerAd) : '');
      const r = await runUiSequenceSpec(spec, 45000, 'buy ' + cmd.label);
      if (!r.ok) return fail(r);
      const f = r.fields;
      const viaPart = f.via ? ' | via=' + f.via : '';
      if (f.key === 'booster' || f.screen === 'boosterpack') {
        return { ok: true, status: 'BUY ' + cmd.label + ' OK: entered Booster Pack screen (price ' + (f.pendingCost || '30') + ' Sardines is charged when the pack opens; use "open pack [1-4] [repeat N]" next)' + viaPart, fields: f, trace: r.trace, screen: 'boosterpack' };
      }
      const countPart = cmd.count > 1 ? (' x' + cmd.count) : '';
      const bpPart = (f.key === 'bonuspoints' || f.bp) ? ((f.key === 'bonuspoints' ? ' -> +' + (f.bp || '100') + ' BP' : '') + ' (BP ' + (f.bpBefore || '?') + ' -> ' + (f.bpAfter || '?') + ')') : '';
      return { ok: true, status: 'BUY ' + cmd.label + countPart + ' OK: spent ' + (f.spent || '?') + ' Sardines (Sardines ' + (f.sardinesBefore || '?') + ' -> ' + (f.sardinesAfter || '?') + ')' + bpPart + (Number(f.dialogsClosed || 0) > 0 ? ' | closed ' + f.dialogsClosed + ' purchase dialog(s)' : '') + viaPart + ' | screen=' + (f.screen || 'blackmarket'), fields: f, trace: r.trace, screen: 'blackmarket' };
    }
    if (cmd.type === 'convert') {
      const r = await runUiSequenceSpec('op=convert;sardines=' + String(cmd.sardines), 30000, 'convert ' + cmd.sardines + ' sardines to bp');
      if (!r.ok) return fail(r);
      const f = r.fields;
      const unspent = Number(f.unspent || 0);
      return { ok: true, status: 'CONVERT OK: spent ' + (f.spent || '?') + ' Sardines -> +' + (f.bp || '?') + ' BP (requested ' + cmd.sardines + ' Sardines, unspent ' + unspent + (unspent > 0 ? ' [black market slider only offers 100..5000 BP in 100 BP steps then 7500/10000/15000/25000/50000/100000 BP]' : '') + '; Sardines ' + (f.sardinesBefore || '?') + ' -> ' + (f.sardinesAfter || '?') + ', BP ' + (f.bpBefore || '?') + ' -> ' + (f.bpAfter || '?') + ')', fields: f, trace: r.trace, screen: 'blackmarket' };
    }
    return { ok: false, msg: 'Unsupported extended command type: ' + String(cmd.type || '') };
  }
  async function runBlackMarketPackCommand(cmd) {
    const enc = (v) => encodeURIComponent(String(v == null ? '' : v));
    if (!packForceLoaded) loadPackForceState();
    if (packForceState && packForceState.enabled && maxBonusPresetActive()) {
      // Validate bought-pack forced cards against the fresh save's live
      // unlock table (the Max bonus preset keeps it read-only/in sync).
      try { await syncUnlockTableFromGame({ silent: true }); } catch (_) {}
    }
    const slot = cmd.slotExplicit ? cmd.slot : (packForceState && packForceState.enabled ? Math.max(1, Math.min(4, Number(packForceState.pack) || 1)) : cmd.slot);
    if (packForceState && packForceState.enabled) {
      const v = validatePackForceFormation(packForceState);
      if (!v.ok) return { ok: false, msg: 'Pack Planner forced formation rejected: ' + v.msg };
    }
    try {
      const fres = await applyPackForceConfigToSwf(packForceState, { silent: true, updateUi: true });
      if (packForceState && packForceState.enabled && fres && fres.ok === false) return { ok: false, msg: 'Pack Planner force config failed: ' + (fres.msg || 'invalid force configuration') };
    } catch (_) {}
    const st0 = await tasUiStateCall();
    if (!st0.ok) return { ok: false, msg: st0.msg || 'SWF UI state unavailable' };
    const f0 = st0.fields || {};
    const alreadyOnBooster = String(f0.boosterPack || '') === '1';
    const inBlackMarket = String(f0.blackMarket || '') === '1';
    if (!alreadyOnBooster) {
      if (!inBlackMarket) return { ok: false, msg: 'open pack (black market) requires the black market or a bought Booster Pack screen (current screen: ' + (f0.screen || '?') + ')' };
      if (String(f0.dialog || '') !== '') return { ok: false, msg: 'A black market dialog is already open (' + f0.dialog + ')' };
      const buyRes = await runUiSequenceSpec('op=buy;item=' + enc('booster pack') + ';count=1', 30000, 'buy booster pack');
      if (!buyRes.ok) return { ok: false, msg: buyRes.msg || buyRes.raw || 'Could not buy booster pack', fields: buyRes.fields || {}, trace: buyRes.trace || '' };
      if (String((buyRes.fields || {}).screen || '') !== 'boosterpack') return { ok: false, msg: 'Booster Pack screen did not open after buying a booster pack', fields: buyRes.fields || {}, trace: buyRes.trace || '' };
    }
    const timeout = Math.min(180000, 30000 + Math.max(0, cmd.repeat) * 14000);
    const res = await runUiSequenceSpec('op=bmpack;slot=' + String(slot) + ';repeat=' + String(cmd.repeat), timeout, 'open pack (black market)');
    if (!res.ok) return { ok: false, msg: res.msg || res.raw || 'open pack (black market) failed', fields: res.fields || {}, trace: res.trace || '' };
    const f = res.fields || {};
    try { await syncUnlockTableFromGame({ silent: true }); } catch (_) {}
    const cards = String(f.cards || '');
    const cardCounts = String(f.cardCounts || '');
    const forceApplied = String(f.forceApplied || '');
    const forceError = String(f.forceError || '');
    let cardText = '';
    if (cards) {
      const packs = cards.split('/');
      cardText = packs.length === 1 ? (' | cards=' + cards) : (' | packs=' + packs.map((c, i) => '[' + c + ']').join(' '));
    }
    const rep = Number(cmd.repeat || 0);
    return {
      ok: true,
      status: 'OPEN PACK (black market) OK: slot ' + slot + ' | opened ' + (f.packs || '?') + ' pack(s)' + (rep > 0 ? ' (' + rep + ' via Buy Another Pack)' : '') + (cardCounts ? ' | counts=' + cardCounts : '') + cardText + (forceApplied ? ' | forceApplied=' + forceApplied : '') + (forceError ? ' | forceError=' + forceError : '') + ' | spent ' + (f.spent || '?') + ' Sardines (Sardines ' + (f.sardinesBefore || '?') + ' -> ' + (f.sardinesAfter || '?') + ') | ' + (f.ticks || '?') + 'f',
      fields: f, trace: res.trace || '', screen: 'blackmarket',
    };
  }

  async function runPlannerLines(lines, fromStart) {
    const remaining = Array.isArray(lines) ? lines.slice() : [];
    if (!remaining.length) { setStatus(fromStart ? 'Planner: no remaining lines after START.' : 'Planner: no lines to run.'); return; }
    const results = [];
    const resultsPushRaw = results.push.bind(results);
    let currentAction = null;
    results.push = function(entry) {
      if (currentAction && !currentAction.done) {
        currentAction.done = true;
        try { plannerTimingRecordAction(currentAction, entry); } catch (_) {}
        currentAction = null;
      }
      return resultsPushRaw(entry);
    };
    window.__tasPlannerLog = results;
    window.__tasPlannerError = null;
    window.__tasPlannerRunning = true;
    const inputPackUsable = inputPackingEnabled() && realisticShopTimingEnabled();
    const inputPackPanelStates = inputPackUsable ? buildInputPackingPanelStates(remaining) : null;
    // Sorting is an opt-in input-packing optimization: it needs the SWF's
    // actual starting shopSortMethod (the BuyBar sort button cycles a profile
    // setting that persists in saves). Older SWFs without the state "sort"
    // field keep the original price-order scroll timing.
    let inputPackSortActive = false;
    let inputPackSortMode = 'price';
    let inputPackSortPlans = new Map();
    let inputPackSchedule = null;
    if (inputPackUsable) {
      try {
        // Native: the SWF already pushes sort in its per-frame state POST, so
        // use the cached value to avoid an extra HTTP round-trip (browser uses
        // a synchronous ExternalInterface TAS_shop state call).
        let rawSort = '';
        if (nativeMode && nativeState && nativeState.sort !== undefined && nativeState.sort !== null) {
          rawSort = String(nativeState.sort).trim().toLowerCase();
        } else {
          const spSort = parseShopResult(await tasShopCall('state', '', '', ''));
          const sfs = spSort.ok ? (spSort.fields || {}) : {};
          rawSort = String(sfs.sort == null ? '' : sfs.sort).trim().toLowerCase();
        }
        if (rawSort === 'price' || rawSort === 'name' || rawSort === 'magic') {
          inputPackSortActive = true;
          inputPackSortMode = rawSort;
        }
      } catch (_) {}
    }
    const refreshInputPackPlan = (startIdx, sortMode) => {
      if (!inputPackUsable) return;
      inputPackSortPlans = inputPackSortActive ? buildShopSortPlans(remaining, startIdx, sortMode) : new Map();
      inputPackSchedule = buildInputPackingSchedule(remaining, inputPackPanelStates, inputPackSortPlans);
    };
    refreshInputPackPlan(0, inputPackSortMode);
    let lastStatus = '';
    let plannerEndOverlapState = null;
    let plannerUiMode = '';
    // Set when an open black market line left a forced monitor-offer purchase
    // popup open for the immediately following buy line (Force RNG checked).
    let popupOfferPending = null;
    try {
      for (let i = 0; i < remaining.length; i++) {
        const line = String(remaining[i] || '').trim();
        if (!line) continue;
        await waitCutsceneFinish();
        currentAction = { line, startFrame: csStats.frame, startWall: performance.now(), done: false };
        if (/^start(\s|$)/i.test(line)) {
          // Mid-plan START: after an immediate-continue open pack the game is
          // back at the main menu; run the same stock menu macro / cutscene
          // watcher as a leading START, then continue with the next lines.
          const startCfg = parseStartLine(line);
          const startMode = startCfg.display;
          if (startCfg.error) {
            const em = 'START: ' + startCfg.error;
            window.__tasPlannerError = em; results.push({ line, ok: false, msg: em }); setStatus('Planner: ' + line + ' failed: ' + em);
            return;
          }
          if (!hasBridge()) {
            const em = 'START: bridge not connected';
            window.__tasPlannerError = em; results.push({ line, ok: false, msg: em }); setStatus('Planner: ' + line + ' failed: ' + em); return;
          }
          setStatus('Planner: START ' + startMode + ': preparing new save from main menu...' + (startCfg.rngStatus || ''));
          try { if (shouldApplyFastSettings()) applyFastSettings(true); } catch (_) {}
          let prevLineWasOpenPack = false;
          for (let pk = i - 1; pk >= 0; pk--) {
            const ps = String(remaining[pk] || '').trim();
            if (!ps) continue;
            prevLineWasOpenPack = /^open\s+pack\b/i.test(ps) || shopLineIsExitLine(ps);
            break;
          }
          const preserveOverlaySpan = tasOverlaySpanPreservedForStarts();
          // Mid-plan START reuses the planner save slot from the previous block;
          // clear it first so the stock New Game slot select does not stop on
          // its "Overwrite?" question box. Native/current SWFs empty the slot
          // (and clear TAS_space + apply profile settings) in one combined
          // TAS_plannerPrepStart round-trip; older SWFs use the TAS_saves
          // delete + menu reload path.
          const slotNum = Math.max(1, Math.min(6, Number(startCfg.slot) || 1));
          const prepReset = await plannerResetForNewStart({ afterOpenPack: prevLineWasOpenPack, preserveOverlaySpan, prepSlot: slotNum });
          if (!prepReset || prepReset.ok === false) {
            const em = 'START preparation failed: ' + ((prepReset && prepReset.msg) || 'unknown');
            window.__tasPlannerError = em; results.push({ line, ok: false, msg: em }); setStatus('Planner: ' + line + ' failed: ' + em);
            return;
          }
          // Per-save START RNG options apply to this save (CHECKING the
          // Force RNG / obstacle RNG / DIY checkboxes and day inputs or
          // restoring the user's manual values for options omitted on this
          // START). Applied after plannerResetForNewStart cleared prior active
          // clean-path/DIY state so the new save keeps its own settings.
          const rngApply = await applyStartRngOptions(startCfg, { source: 'mid-start' });
          if (!rngApply.ok) {
            const em = 'START: ' + (rngApply.msg || 'RNG options failed');
            window.__tasPlannerError = em; results.push({ line, ok: false, msg: em }); setStatus('Planner: ' + line + ' failed: ' + em);
            return;
          }
          const prepCombined = !!(prepReset && prepReset.prepCombined);
          if (!prepCombined) {
            const del = await attemptBatchDeleteSlotAndWaitMenu(slotNum);
            if (!del.ok) {
              const em = 'START could not clear save slot ' + slotNum + ' before new game: ' + (del.msg || 'delete failed');
              window.__tasPlannerError = em; results.push({ line, ok: false, msg: em }); setStatus('Planner: ' + line + ' failed: ' + em);
              return;
            }
          }
          setStatus('Planner: ' + line + ' ...');
          const sr = await plannerRunStartWatcher(line, startCfg, { remaining: [], preserveOverlaySpan, preserveTimingEntries: true });
          if (!sr.ok) {
            const em = sr.msg || 'START failed';
            if (!sr.cancelled) {
              window.__tasPlannerError = em; results.push({ line, ok: false, msg: em }); setStatus('Planner: ' + line + ' failed: ' + em);
              return;
            }
            window.__tasPlannerError = em; results.push({ line, ok: false, msg: em }); setStatus('Planner: ' + em);
            return;
          }
          // plannerRunStartWatcher recorded the START action timing entry; mark
          // the loop action done so the results wrapper does not record it again.
          if (currentAction) currentAction.done = true;
          currentAction = null;
          const st = sr.status || ('START OK: ' + startMode + ' ' + (sr.speed || 'norm'));
          results.push({ line, ok: true, status: st });
          lastStatus = st;
          plannerUiMode = 'shop';
          // A new save starts with the stock default price sort mode. Refresh
          // the remaining sort/schedule plan before the next shop block.
          inputPackSortMode = 'price';
          refreshInputPackPlan(i + 1, inputPackSortMode);
          setStatus('Planner: ' + st);
          continue;
        }
        if (shopLineIsEndLine(line)) {
          const prevEndOverlap = (plannerEndOverlapState && plannerEndOverlapState.targetIndex === i) ? plannerEndOverlapState : null;
          if (plannerEndOverlapState && plannerEndOverlapState.targetIndex === i) plannerEndOverlapState = null;
          try {
            if (tasRunPhases && tasRunPhases.active && tasRunPhases.endCommand === null) {
              tasRunPhases.endCommand = currentAction ? currentAction.startFrame : csStats.frame;
            }
          } catch (_) {}
          setStatus('Planner: END -> leaving shop and starting day...');
          if (prevEndOverlap && prevEndOverlap.error) {
            const em = prevEndOverlap.error;
            window.__tasPlannerError = em;
            results.push({ line, ok: false, msg: em });
            setStatus('Planner: END failed: ' + em);
            return;
          }
          let prepEnterSent = false;
          if (!prevEndOverlap) {
            const prep = await plannerPrepareEndNextDay(remaining, i);
            if (!prep.ok) {
              const em = prep.msg || 'END pre-arm failed';
              window.__tasPlannerError = em;
              results.push({ line, ok: false, msg: em });
              setStatus('Planner: END failed: ' + em);
              return;
            }
            prepEnterSent = !!prep.enterSent;
          }
          const endPreEntered = !!(prevEndOverlap && prevEndOverlap.preEntered) || prepEnterSent;
          if (prevEndOverlap && prevEndOverlap.preEntered && currentAction) {
            currentAction.inputPackingEndOverlap = { pressedFrame: prevEndOverlap.pressedFrame, savedFrames: 1 };
          }
          const r = await plannerEndCommand(endPreEntered ? { firstEnterDone: true } : null);
          if (!r.ok) {
            window.__tasArmedDay = null;
            try { await clearCleanPathRng(); } catch (_) {}
            try { await clearDiyFullPowerRng(); } catch (_) {}
            window.__tasPlannerError = r.msg;
            results.push({ line, ok: false, msg: r.msg });
            setStatus('Planner: ' + line + ' failed: ' + r.msg);
            return;
          }
          results.push({ line, ok: true, status: r.status });
          lastStatus = r.status;
          setStatus('Planner: ' + r.status);
          continue;
        }
        if (/^DAY\b/i.test(line)) {
          setStatus('Planner: ' + line.slice(0, 80) + ' ...');
          let dayPreFields = {};
          if (nativeMode && nativeState && nativeState.day !== undefined && nativeState.cash !== undefined) {
            // Native: day/cash are pushed every frame in the native state, so
            // no TAS_shop state round-trip is needed just to label the DAY.
            dayPreFields = { day: nativeState.day, cash: nativeState.cash };
          } else {
            const dayPreShop = parseShopResult(await tasShopCall('state', '', '', ''));
            dayPreFields = dayPreShop.ok ? (dayPreShop.fields || {}) : {};
          }
          const dayPreNum = Number(dayPreFields.day);
          const dayNum = (Number.isFinite(dayPreNum) && dayPreNum > 0) ? Math.trunc(dayPreNum) : (plannerTiming.dayCounter + 1);
          if (Number.isFinite(dayNum) && dayNum > plannerTiming.dayCounter) plannerTiming.dayCounter = dayNum;
          if (currentAction) {
            currentAction.kind = 'day';
            currentAction.dayData = {
              dayNum,
              dayBefore: Number.isFinite(Number(dayPreFields.day)) ? Number(dayPreFields.day) : dayNum,
              cashBefore: Number.isFinite(Number(dayPreFields.cash)) ? Number(dayPreFields.cash) : null,
              launcherStartFrame: currentAction.startFrame,
              launcherStartWall: currentAction.startWall,
              launcherEndFrame: null,
              launcherEndWall: null,
              hasMoreLines: false,
              shopReturnFrame: null,
              shopReturnWall: null,
              cashAfter: null,
              dayAfter: null,
              finalDayState: null,
              statePerfNow: null,
              waitFailed: null,
            };
          }
          let nextDayLineIdx = -1;
          let nextDayLineText = '';
          for (let k = i + 1; k < remaining.length; k++) {
            const t = String(remaining[k] || '').trim();
            if (t && !t.startsWith('#') && !t.startsWith('//')) { nextDayLineIdx = k; nextDayLineText = t; break; }
          }
          const nextLineIsExit = nextDayLineIdx >= 0 && shopLineIsExitLine(nextDayLineText);
          // Pre-arm the next line's immediateContinue open pack in the SWF
          // before launching the DAY. If this DAY reaches space and opens the
          // End Game screen, the SWF auto-runs the armed open+continue on the
          // first End Game timer tick instead of waiting for a JS bridge
          // round-trip while the pack selection screen is visible. Armed only
          // for disabled force configs (CardOdds config already applied/cached);
          // canceled below on a non-endgame return or planner cleanup.
          let armedPackPlan = null;
          try {
            if (nativeMode && hasBridge() && !packScreenAwaitingContinue) {
              let nextPackIdx = -1;
              for (let k = i + 1; k < remaining.length; k++) {
                const t = String(remaining[k] || '').trim();
                if (t && !t.startsWith('#') && !t.startsWith('//')) { nextPackIdx = k; break; }
              }
              if (nextPackIdx >= 0 && /^open\s+pack\b/i.test(String(remaining[nextPackIdx] || '').trim())) {
                const nextPackParsed = parseOpenPackLine(String(remaining[nextPackIdx]).trim());
                if (nextPackParsed && !nextPackParsed.error && nextPackParsed.immediateContinue) {
                  if (!packForceLoaded) loadPackForceState();
                  const nextForce = nextPackParsed.hasLineConfig ? nextPackParsed.forceConfig : packForceState;
                  if (nextForce && !nextForce.enabled) {
                    let fres = null;
                    try { fres = await applyPackForceConfigToSwf(nextForce, { silent: true, updateUi: false }); } catch (_) { fres = null; }
                    if (!fres || fres.ok !== false) {
                      const armRaw = await tasPackCall('armopen', String(nextPackParsed.slot), '1', '');
                      const armP = parseShopResult(armRaw);
                      if (armP.ok && String(armP.fields.armed || '') === '1') {
                        armedPackPlan = { lineIndex: nextPackIdx, slot: Number(nextPackParsed.slot) };
                        window.__tasArmedPackOpen = armedPackPlan;
                      }
                    }
                  }
                }
              }
            }
          } catch (_) { armedPackPlan = null; }
          // If the next planner line is Save & Exit, pre-arm the SWF fast space
          // exit: as soon as SpaceIndicator records reaching space, the SWF
          // returns to the main menu at the start of the next frame (skipping
          // SpaceStage, ending/credits cutscenes, EndGameScreen and pack open).
          let armedSpaceExit = false;
          if (nextLineIsExit && nativeMode && hasBridge()) {
            try {
              // "nosave" skips the explicit pre-transition Main.saveGame(): the
              // main menu's own MainMenuController.onAdded immediately calls
              // Main.saveGame() after loadMainMenu, so the persisted state is
              // identical and the exit frame avoids the duplicate disk write.
              const exRaw = await tasExitCall('arm', 'nosave', '', '');
              const exP = parseShopResult(exRaw);
              if (exP.ok && String(exP.fields.armed || '') === '1') {
                armedSpaceExit = true;
                window.__tasArmedSpaceExit = { dayLineIndex: i, exitLineIndex: nextDayLineIdx };
              }
            } catch (_) { armedSpaceExit = false; }
          }
          const r = await runDayPlannerCommand(line);
          if (r.ok && r.dayFields && currentAction && currentAction.dayData) {
            currentAction.dayData.finalDayState = r.dayFields;
            currentAction.dayData.statePerfNow = performance.now();
          }
          if (currentAction && currentAction.dayData) {
            currentAction.dayData.launcherEndFrame = csStats.frame;
            currentAction.dayData.launcherEndWall = performance.now();
          }
          if (!r.ok) {
            if (armedPackPlan) {
              try { nativeCall('TAS_pack', 'cancelarm', '', '', '').catch(() => {}); } catch (_) {}
              if (window.__tasArmedPackOpen === armedPackPlan) window.__tasArmedPackOpen = null;
            }
            if (armedSpaceExit) {
              try { nativeCall('TAS_exit', 'cancelarm', '', '', '').catch(() => {}); } catch (_) {}
              if (window.__tasArmedSpaceExit && window.__tasArmedSpaceExit.dayLineIndex === i) window.__tasArmedSpaceExit = null;
            }
            try { await clearCleanPathRng(); } catch (_) {}
            try { await clearDiyFullPowerRng(); } catch (_) {}
            window.__tasPlannerError = r.msg;
            results.push({ line, ok: false, msg: r.msg });
            setStatus('Planner: ' + line.slice(0, 80) + ' failed: ' + r.msg);
            return;
          }
          const moreLinesAfterDay = remaining.slice(i + 1).some(s => {
            const t = String(s || '').trim();
            return t && !t.startsWith('#') && !t.startsWith('//');
          });
          let fastExitHandled = false;
          if (moreLinesAfterDay) {
            if (currentAction && currentAction.dayData) currentAction.dayData.hasMoreLines = true;
            if (nextLineIsExit && armedSpaceExit) {
              // The next line is Save & Exit: wait only for the space entry (or a
              // non-winning shop/End Game return). A winning flight's SWF auto
              // exit runs at the start of the next SWF frame.
              setStatus('Planner: DAY launched; waiting for space entry for fast Save & Exit...');
              const fo = await waitForDaySpaceOrReturn();
              if (!fo.ok) {
                try { nativeCall('TAS_exit', 'cancelarm', '', '', '').catch(() => {}); } catch (_) {}
                if (window.__tasArmedSpaceExit && window.__tasArmedSpaceExit.dayLineIndex === i) window.__tasArmedSpaceExit = null;
                window.__tasPlannerError = fo.msg;
                results.push({ line, ok: false, msg: fo.msg });
                setStatus('Planner: DAY wait failed: ' + fo.msg);
                return;
              }
              if (fo.kind === 'space') {
                const sr = spaceEntryRecord || {};
                if (currentAction && currentAction.dayData) {
                  const d = currentAction.dayData;
                  d.dayReachedSpace = true;
                  if (Number.isFinite(Number(sr.frame))) { d.spaceFrame = Number(sr.frame); d.shopReturnFrame = Number(sr.frame); }
                  if (Number.isFinite(Number(sr.wall))) { d.spaceWall = Number(sr.wall); d.shopReturnWall = Number(sr.wall); }
                }
                try { await clearCleanPathRng(); } catch (_) {}
                try { await clearDiyFullPowerRng(); } catch (_) {}
                setStatus('Planner: ' + r.status + ' (reached space; fast Save & Exit armed)');
                fastExitHandled = true;
              } else {
                // Non-winning return (shop/endgame): drop the arm and fall back
                // to the normal day-return bookkeeping; the Save & Exit line
                // then exits from wherever the game is.
                try { nativeCall('TAS_exit', 'cancelarm', '', '', '').catch(() => {}); } catch (_) {}
                if (window.__tasArmedSpaceExit && window.__tasArmedSpaceExit.dayLineIndex === i) window.__tasArmedSpaceExit = null;
                armedSpaceExit = false;
              }
            }
            if (!fastExitHandled) {
            setStatus('Planner: DAY launched; waiting for flight/abort result and return to shop before next line...');
            const wr = await waitForDayReturnToShop();
            if ((!wr.ok || wr.screen !== 'endgame') && armedPackPlan) {
              // Non-winning DAY returned to the shop: drop the pre-armed open.
              try { nativeCall('TAS_pack', 'cancelarm', '', '', '').catch(() => {}); } catch (_) {}
              if (window.__tasArmedPackOpen === armedPackPlan) window.__tasArmedPackOpen = null;
            }
            try { await clearCleanPathRng(); } catch (_) {}
            try { await clearDiyFullPowerRng(); } catch (_) {}
            if (!wr.ok) {
              if (currentAction && currentAction.dayData) {
                currentAction.dayData.waitFailed = wr.msg || 'DAY wait failed';
                if (wr.reachedSpace) {
                  currentAction.dayData.dayReachedSpace = true;
                  const sr = spaceEntryRecord || {};
                  if (Number.isFinite(Number(sr.frame))) currentAction.dayData.spaceFrame = Number(sr.frame);
                }
              }
              window.__tasPlannerError = wr.msg;
              results.push({ line, ok: false, msg: wr.msg });
              setStatus('Planner: DAY wait failed: ' + wr.msg);
              return;
            }
            if (currentAction && currentAction.dayData) {
              const d = currentAction.dayData;
              d.hasMoreLines = true;
              const wrFrame = (nativeMode && wr.swfFrame !== null && wr.swfFrame !== undefined && Number.isFinite(Number(wr.swfFrame))) ? Number(wr.swfFrame) : csStats.frame;
              d.shopReturnFrame = wrFrame;
              d.shopReturnWall = performance.now();
              d.cashAfter = Number.isFinite(Number(wr.cash)) ? Number(wr.cash) : null;
              d.dayAfter = Number.isFinite(Number(wr.day)) ? Number(wr.day) : null;
              if (nativeMode) {
                // No round-trip after shop return: use the complete TAS_day
                // state already pushed by the day events (or the launcher-
                // completion state r.dayFields) for the timing children.
                const nf = (tasLastDayState && tasLastDayState.ok && tasLastDayState.fields) ? tasLastDayState.fields : null;
                const useF = (nf && String(nf.phase || '') === 'complete') ? nf : (r.dayFields || nf || null);
                if (useF) {
                  d.finalDayState = useF;
                  d.statePerfNow = performance.now();
                }
              } else {
                try {
                  const stAfter = parseShopResult(await tasDayCall('state', '', '', ''));
                  if (stAfter.ok) {
                    d.finalDayState = stAfter.fields || null;
                    d.statePerfNow = performance.now();
                  }
                } catch (_) {}
              }
            }
            setStatus('Planner: ' + r.status + (wr.screen === 'endgame'
              ? ' (reached End Game pack screen in ' + (wr.elapsedMs / 1000).toFixed(1) + 's; day=' + (wr.day || '?') + ')'
              : ' (returned to shop in ' + (wr.elapsedMs / 1000).toFixed(1) + 's; day=' + (wr.day || '?') + ')'));
            }
          } else {
            if (armedSpaceExit) {
              try { nativeCall('TAS_exit', 'cancelarm', '', '', '').catch(() => {}); } catch (_) {}
              if (window.__tasArmedSpaceExit && window.__tasArmedSpaceExit.dayLineIndex === i) window.__tasArmedSpaceExit = null;
            }
            setStatus('Planner: ' + r.status);
          }
          results.push({ line, ok: true, status: r.status });
          lastStatus = r.status;
          continue;
        }
        if (/^RNG\b/i.test(line)) {
          const rest = line.replace(/^RNG\b/i, '').trim();
          const low = rest.toLowerCase();
          let pr = null;
          if (/^clean(?:\s|$)/i.test(rest)) {
            const cleanArg = rest.replace(/^clean\b/i, '').trim();
            if (/^(off|clear)$/i.test(cleanArg)) {
              window.__tasPlannerCleanSpec = null;
              const cr = await clearCleanPathRng();
              const st = 'RNG clean OK: off (cleared=' + (cr.cleared || 0) + ', planner day targets cleared)';
              results.push({ line, ok: true, status: st }); lastStatus = st; setStatus('Planner: ' + st); continue;
            }
            if (!rngForceEnabled()) {
              const m = 'Realistic obstacle RNG (clean path) requires the Force RNG checkbox (enable it; warning: forcing RNG can invalidate a TAS)';
              window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
            }
            let dayNum = null;
            try {
              const sp = parseShopResult(await tasShopCall('state', '', '', ''));
              if (sp.ok) { const d = Number((sp.fields || {}).day); if (Number.isFinite(d) && d >= 1) dayNum = Math.trunc(d); }
            } catch (_) {}
            if (!cleanArg) {
              // Bare RNG clean: arm only the current/upcoming day (legacy).
              window.__tasPlannerCleanSpec = null;
              const ar = await armCleanPathRng({ day: dayNum, source: 'planner-line' });
              if (!ar.ok) {
                const m = ar.msg || 'realistic obstacle RNG arm failed';
                window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
              }
              const st = 'RNG clean OK: armed day=' + (dayNum != null ? dayNum : '?') + ' (realistic natural obstacle RNG: stock weighted types/AI/flip/cadence + in-range angle clearance rejection; no forced impossible values)';
              results.push({ line, ok: true, status: st }); lastStatus = st; setStatus('Planner: ' + st); continue;
            }
            let specRaw = null;
            let mSpec = cleanArg.match(/^(?:days|day|for)\s*=?\s*(.+)$/i);
            if (/^(all|\*|every|any)$/i.test(cleanArg)) specRaw = 'all';
            else if (mSpec) specRaw = mSpec[1].trim();
            if (specRaw != null) {
              const spec = parseCleanDaySpec(specRaw);
              if (!spec.ok) {
                const m = 'RNG clean bad day list "' + specRaw + '": ' + spec.error;
                window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
              }
              if (dayNum == null) {
                const m = 'RNG clean days=' + spec.label + ' needs the live shop/game day state';
                window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
              }
              if (!spec.all && spec.days.length === 1 && !cleanSpecMatchesDay(spec, dayNum)) {
                const m = 'RNG clean day=' + spec.days[0] + ' mismatch: current/upcoming day is ' + dayNum;
                window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
              }
              window.__tasPlannerCleanSpec = { spec, raw: specRaw, label: spec.label, at: Date.now() };
              let st;
              if (cleanSpecMatchesDay(spec, dayNum)) {
                const ar = await armCleanPathRng({ day: dayNum, source: 'planner-days', targetLabel: spec.label });
                if (!ar.ok) {
                  const m = ar.msg || 'realistic obstacle RNG arm failed';
                  window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
                }
                st = 'RNG clean OK: armed day=' + dayNum + (!spec.all && spec.days.length === 1 ? '' : (' for target days=' + spec.label)) + ' (realistic natural obstacle RNG: stock weighted types/AI/flip/cadence + in-range angle clearance rejection; no forced impossible values)';
              } else {
                st = 'RNG clean OK: scheduled target days=' + spec.label + ' (current day=' + dayNum + ' not targeted; will arm at matching END/DAY for each target day)';
              }
              results.push({ line, ok: true, status: st }); lastStatus = st; setStatus('Planner: ' + st); continue;
            }
            const m = 'RNG clean: unknown form "' + cleanArg + '" (use RNG clean, RNG clean day=N, RNG clean days=1-5, RNG clean all, RNG clean off)';
            window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
          }
          if (/^diy(?:\s|$)/i.test(rest)) {
            const diyArg = rest.replace(/^diy\b/i, '').trim();
            if (/^(off|clear)$/i.test(diyArg)) {
              window.__tasPlannerDiySpec = null;
              const cr = await clearDiyFullPowerRng();
              const st = 'RNG diy OK: off (cleared=' + (cr.cleared || 0) + ', planner day targets cleared)';
              results.push({ line, ok: true, status: st }); lastStatus = st; setStatus('Planner: ' + st); continue;
            }
            if (!rngForceEnabled()) {
              const m = 'The DIY full power option requires the Force RNG checkbox (enable it; warning: forcing RNG can invalidate a TAS)';
              window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
            }
            let diyDayNum = null;
            try {
              const sp = parseShopResult(await tasShopCall('state', '', '', ''));
              if (sp.ok) { const d = Number((sp.fields || {}).day); if (Number.isFinite(d) && d >= 1) diyDayNum = Math.trunc(d); }
            } catch (_) {}
            if (!diyArg) {
              window.__tasPlannerDiySpec = null;
              const ar = await armDiyFullPowerRng({ day: diyDayNum, source: 'planner-line' });
              if (!ar.ok) {
                const m = ar.msg || 'The DIY full power arm failed';
                window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
              }
              const st = 'RNG diy OK: armed day=' + (diyDayNum != null ? diyDayNum : '?') + ' (The DIY full power: stock good/weak/bad weights + uniform diy-stream phase-type draw rejection-sampled into the stock good band; power 0.95-1.05, duration 100-220 frames, no direct phase/power override)';
              results.push({ line, ok: true, status: st }); lastStatus = st; setStatus('Planner: ' + st); continue;
            }
            let specRaw = null;
            let mSpec = diyArg.match(/^(?:days|day|for)\s*=?\s*(.+)$/i);
            if (/^(all|\*|every|any)$/i.test(diyArg)) specRaw = 'all';
            else if (mSpec) specRaw = mSpec[1].trim();
            if (specRaw != null) {
              const spec = parseCleanDaySpec(specRaw);
              if (!spec.ok) {
                const m = 'RNG diy bad day list "' + specRaw + '": ' + spec.error;
                window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
              }
              if (diyDayNum == null) {
                const m = 'RNG diy days=' + spec.label + ' needs the live shop/game day state';
                window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
              }
              if (!spec.all && spec.days.length === 1 && !cleanSpecMatchesDay(spec, diyDayNum)) {
                const m = 'RNG diy day=' + spec.days[0] + ' mismatch: current/upcoming day is ' + diyDayNum;
                window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
              }
              window.__tasPlannerDiySpec = { spec, raw: specRaw, label: spec.label, at: Date.now() };
              let st;
              if (cleanSpecMatchesDay(spec, diyDayNum)) {
                const ar = await armDiyFullPowerRng({ day: diyDayNum, source: 'planner-days', targetLabel: spec.label });
                if (!ar.ok) {
                  const m = ar.msg || 'The DIY full power arm failed';
                  window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
                }
                st = 'RNG diy OK: armed day=' + diyDayNum + (!spec.all && spec.days.length === 1 ? '' : (' for target days=' + spec.label)) + ' (The DIY full power: stock good/weak/bad weights + uniform diy-stream phase-type draw rejection-sampled into the stock good band; power 0.95-1.05, duration 100-220 frames, no direct phase/power override)';
              } else {
                st = 'RNG diy OK: scheduled target days=' + spec.label + ' (current day=' + diyDayNum + ' not targeted; will arm at matching END/DAY for each target day)';
              }
              results.push({ line, ok: true, status: st }); lastStatus = st; setStatus('Planner: ' + st); continue;
            }
            const m = 'RNG diy: unknown form "' + diyArg + '" (use RNG diy, RNG diy day=N, RNG diy days=1-5, RNG diy all, RNG diy off)';
            window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
          }
          if (!rest || low === 'off' || low === 'clear') {
            try { await clearCleanPathRng(); } catch (_) {}
            try { await clearDiyFullPowerRng(); } catch (_) {}
            pr = parseShopResult(await tasRngCall('off', '', '', ''));
            if (!pr.ok) { const m = pr.msg || 'RNG off failed'; window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return; }
            const st = 'RNG OK: off';
            results.push({ line, ok: true, status: st }); lastStatus = st; setStatus('Planner: ' + st); continue;
          }
          let mSeed = rest.match(/^seed\s*(?:=\s*)?(\d+)(?:\s+(\S+))?$/i);
          if (mSeed) {
            if (!rngForceEnabled()) {
              const m = 'Force RNG checkbox is off (enable it to seed RNG; warning: can invalidate a TAS)';
              window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
            }
            pr = parseShopResult(await tasRngCall('seed', mSeed[1], mSeed[2] || '', ''));
            if (!pr.ok) { const m = pr.msg || 'RNG seed failed'; window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return; }
            const st = 'RNG OK: seed=' + pr.fields.seed + (pr.fields.stream ? ' stream=' + pr.fields.stream : ' streams=all');
            results.push({ line, ok: true, status: st }); lastStatus = st; setStatus('Planner: ' + st); continue;
          }
          let mQ = rest.match(/^queue\s+(\S+)\s+(.+)$/i);
          if (mQ) {
            if (!rngForceEnabled()) {
              const m = 'Force RNG checkbox is off (enable it to queue forced RNG values; warning: can invalidate a TAS)';
              window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return;
            }
            pr = parseShopResult(await tasRngCall('queue', mQ[1], mQ[2], ''));
            if (!pr.ok) { const m = pr.msg || 'RNG queue failed'; window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return; }
            const st = 'RNG OK: stream=' + pr.fields.stream + ' queue=' + pr.fields.queue;
            results.push({ line, ok: true, status: st }); lastStatus = st; setStatus('Planner: ' + st); continue;
          }
          pr = parseShopResult(await tasRngCall('state', rest, '', ''));
          if (!pr.ok) { const m = pr.msg || 'RNG state failed'; window.__tasPlannerError = m; results.push({ line, ok: false, msg: m }); setStatus('Planner: ' + line + ' failed: ' + m); return; }
          const fields = Object.keys(pr.fields).filter(k => k !== 'seedAll' && k !== 'baseSeed').map(k => k + '=' + pr.fields[k]).join(', ');
          const st = 'RNG state: ' + (fields || 'no streams') + ' (seedAll=' + pr.fields.seedAll + ' baseSeed=' + pr.fields.baseSeed + ')';
          results.push({ line, ok: true, status: st }); lastStatus = st; setStatus('Planner: ' + st); continue;
        }
        if (/^(?:launch\s+)?angle(?:\s|$)/i.test(line)) {
          const val = line.replace(/^(?:launch\s+)?angle/i, '').trim();
          const p = parseShopResult(await tasDayCall('angle', val || 'off', '', ''));
          if (!p.ok) {
            const m = p.msg || 'ANGLE failed (no response from TAS_day bridge)';
            window.__tasPlannerError = m;
            results.push({ line, ok: false, msg: m });
            setStatus('Planner: ' + line + ' failed: ' + m);
            return;
          }
          const ang = p.fields.angle || 'off';
          const status = ang === 'off' ? 'ANGLE OK: auto-aim off' : 'ANGLE OK: target=' + ang + ' (auto-aim active for tilt launchers)';
          results.push({ line, ok: true, status });
          lastStatus = status;
          setStatus('Planner: ' + status);
          continue;
        }
        if (shopLineIsExitLine(line)) {
          setStatus('Planner: ' + line + ': returning to main menu (Save & Exit)...');
          const armedExit = window.__tasArmedSpaceExit || null;
          if (nativeMode && hasBridge()) {
            if (armedExit) {
              // Fast space exit was armed on the previous DAY. If it already
              // ran, tasSwfScreen is menu; otherwise wait for the menu screen
              // event (typically 1-2 SWF frames after the space entry).
              if (String(tasSwfScreen || '').toLowerCase() !== 'menu') {
                const w = await waitForTasEvent('screen', ev => ev.screen === 'menu', 5000,
                  () => (String(tasSwfScreen || '').toLowerCase() === 'menu' ? { screen: 'menu' } : null));
                if (!w.ok && String(tasSwfScreen || '').toLowerCase() !== 'menu') {
                  try { await tasExitCall('cancelarm', '', '', ''); } catch (_) {}
                  const raw2 = await tasExitCall('saveexit', 'nosave', '', '');
                  const p2 = parseShopResult(raw2);
                  if (!p2.ok) {
                    const em = p2.msg || raw2 || 'Save & Exit failed';
                    window.__tasPlannerError = em; results.push({ line, ok: false, msg: em });
                    setStatus('Planner: ' + line + ' failed: ' + em); return;
                  }
                  await waitForTasEvent('screen', ev => ev.screen === 'menu', 5000,
                    () => (String(tasSwfScreen || '').toLowerCase() === 'menu' ? { screen: 'menu' } : null));
                }
              }
            } else if (String(tasSwfScreen || '').toLowerCase() !== 'menu') {
              const raw = await tasExitCall('saveexit', 'nosave', '', '');
              const p = parseShopResult(raw);
              if (!p.ok) {
                const em = p.msg || raw || 'Save & Exit failed';
                window.__tasPlannerError = em; results.push({ line, ok: false, msg: em });
                setStatus('Planner: ' + line + ' failed: ' + em); return;
              }
              await waitForTasEvent('screen', ev => ev.screen === 'menu', 5000,
                () => (String(tasSwfScreen || '').toLowerCase() === 'menu' ? { screen: 'menu' } : null));
            }
            if (String(tasSwfScreen || '').toLowerCase() !== 'menu') {
              // Verify once with TAS_exit state fallback if the menu screen
              // event was missed; if still not on the menu, run explicit exit.
              let stRaw = '';
              try { stRaw = await tasExitCall('state', '', '', ''); } catch (_) {}
              const sP = parseShopResult(stRaw);
              if (!(sP.ok && String(sP.fields.screen || '') === 'menu')) {
                try { await tasExitCall('saveexit', 'nosave', '', ''); } catch (_) {}
                await waitForTasEvent('screen', ev => ev.screen === 'menu', 5000,
                  () => (String(tasSwfScreen || '').toLowerCase() === 'menu' ? { screen: 'menu' } : null));
              }
            }
          } else {
            try { await tasExitCall('saveexit', 'nosave', '', ''); } catch (_) {}
            await waitForTasEvent('screen', ev => ev.screen === 'menu', 2500,
              () => (String(tasSwfScreen || '').toLowerCase() === 'menu' ? { screen: 'menu' } : null));
          }
          if (window.__tasArmedSpaceExit === armedExit) window.__tasArmedSpaceExit = null;
          const exitStatus = 'SAVE EXIT OK: main menu' + (armedExit ? ' (fast space exit)' : '');
          results.push({ line, ok: true, status: exitStatus });
          lastStatus = exitStatus;
          setStatus('Planner: ' + exitStatus);
          continue;
        }
        const rewindCmd = parseRewindPlannerCommand(line);
        if (rewindCmd) {
          if (rewindCmd.error) {
            window.__tasPlannerError = rewindCmd.error;
            results.push({ line, ok: false, msg: rewindCmd.error });
            setStatus('Planner: ' + line + ' failed: ' + rewindCmd.error);
            return;
          }
          setStatus('Planner: ' + line + ' ... (restoring day save state)');
          let rr = null;
          try { rr = await runRewindPlannerCommand(rewindCmd); }
          catch (e) { rr = { ok: false, msg: String((e && e.message) || e) }; }
          if (!rr || !rr.ok) {
            const rem = (rr && rr.msg) || 'rewind failed';
            window.__tasPlannerError = rem;
            results.push({ line, ok: false, msg: rem });
            setStatus('Planner: ' + line + ' failed: ' + rem);
            return;
          }
          plannerUiMode = 'shop';
          inputPackSortMode = 'price';
          refreshInputPackPlan(i + 1, inputPackSortMode);
          results.push({ line, ok: true, status: rr.status });
          lastStatus = rr.status;
          setStatus('Planner: ' + rr.status);
          continue;
        }
        const speedCmd = parseSpeedPlannerCommand(line);
        if (speedCmd) {
          setStatus('Planner: ' + line + ' ... (stock speed key)');
          let sr = null;
          try { sr = await runSpeedPlannerCommand(speedCmd); }
          catch (e) { sr = { ok: false, msg: String((e && e.message) || e) }; }
          if (!sr || !sr.ok) {
            const sem = (sr && sr.msg) || 'speed command failed';
            window.__tasPlannerError = sem;
            results.push({ line, ok: false, msg: sem });
            setStatus('Planner: ' + line + ' failed: ' + sem);
            return;
          }
          results.push({ line, ok: true, status: sr.status });
          lastStatus = sr.status;
          setStatus('Planner: ' + sr.status);
          continue;
        }
        const extCmd = parseExtendedPlannerCommand(line);
        if (extCmd) {
          if (extCmd.type === 'error') {
            const em = extCmd.error || ('Invalid command: ' + line);
            window.__tasPlannerError = em;
            results.push({ line, ok: false, msg: em });
            setStatus('Planner: ' + line + ' failed: ' + em);
            return;
          }
          const extCtx = { forceBuyAd: '', offerPopup: false, offerAd: '', nextBuyKey: '' };
          if (extCmd.type === 'openbm') {
            popupOfferPending = null;
            // Look ahead one planner line: if the next line is buy <advertisable
            // item> and Force RNG is checked, runUiSequenceSpec forces the shop
            // monitor ad to that item so the offer popup can be used directly.
            if (i + 1 < remaining.length) {
              const nextExt = parseExtendedPlannerCommand(String(remaining[i + 1] || '').trim());
              if (nextExt && nextExt.type === 'buy' && nextExt.ad) {
                extCtx.nextBuyKey = nextExt.key;
                if (rngForceEnabled()) extCtx.forceBuyAd = nextExt.ad;
              }
            }
          } else if (extCmd.type === 'buy') {
            const pendingHere = !!(popupOfferPending && popupOfferPending.index === i && popupOfferPending.key === extCmd.key);
            if (pendingHere) {
              extCtx.offerPopup = true;
              extCtx.offerAd = popupOfferPending.ad || '';
            }
            popupOfferPending = null;
          } else {
            popupOfferPending = null;
          }
          setStatus('Planner: ' + line + ' ... (real menu inputs)');
          const r = await runExtendedUiCommand(extCmd, extCtx);
          if (!r || !r.ok) {
            const em = (r && r.msg) || 'command failed';
            window.__tasPlannerError = em;
            results.push({ line, ok: false, msg: em });
            setStatus('Planner: ' + line + ' failed: ' + em);
            return;
          }
          if (extCmd.type === 'openbm' && r.fields && r.fields.offerOpen === '1' && i + 1 < remaining.length) {
            const nextExt2 = parseExtendedPlannerCommand(String(remaining[i + 1] || '').trim());
            if (nextExt2 && nextExt2.type === 'buy' && nextExt2.key === extCtx.nextBuyKey) {
              popupOfferPending = { index: i + 1, key: nextExt2.key, ad: r.fields.ad || extCtx.forceBuyAd || '' };
            }
          }
          results.push({ line, ok: true, status: r.status });
          lastStatus = r.status;
          if (r.screen) plannerUiMode = String(r.screen);
          else if (extCmd.type === 'leaveblack' || extCmd.type === 'leavepurchases' || extCmd.type === 'leavebonus') plannerUiMode = '';
          setStatus('Planner: ' + r.status);
          continue;
        }
        if (/^open\s+pack(?:\s|$)/i.test(line)) {
          let useBmPack = plannerUiMode === 'blackmarket' || plannerUiMode === 'boosterpack';
          if (!useBmPack && !plannerUiMode) {
            const ust = await tasUiStateCall();
            if (ust.ok) {
              const uf = ust.fields || {};
              plannerUiMode = String(uf.screen || '');
              if (plannerUiMode === 'blackmarket' || plannerUiMode === 'boosterpack') useBmPack = true;
            }
          }
          if (useBmPack) {
            const bmParsed = parseBlackMarketPackLine(line);
            if (!bmParsed || bmParsed.error) {
              const em = (bmParsed && bmParsed.error) || ('Invalid open pack line: ' + line);
              window.__tasPlannerError = em;
              results.push({ line, ok: false, msg: em });
              setStatus('Planner: ' + line + ' failed: ' + em);
              return;
            }
            setStatus('Planner: ' + line + ' ... (black market real pack inputs)');
            const r = await runBlackMarketPackCommand(bmParsed);
            if (!r.ok) {
              const em = r.msg || 'open pack (black market) failed';
              window.__tasPlannerError = em;
              results.push({ line, ok: false, msg: em });
              setStatus('Planner: ' + line + ' failed: ' + em);
              return;
            }
            results.push({ line, ok: true, status: r.status });
            lastStatus = r.status;
            plannerUiMode = 'blackmarket';
            refreshInputPackPlan(i + 1, inputPackSortMode);
            setStatus('Planner: ' + r.status);
            continue;
          }
        }
        const openPackParsed = parseOpenPackLine(line);
        if (openPackParsed) {
          if (openPackParsed.error) {
            const em = openPackParsed.error;
            window.__tasPlannerError = em;
            results.push({ line, ok: false, msg: em });
            setStatus('Planner: ' + line + ' failed: ' + em);
            return;
          }
          const slot = openPackParsed.slot;
          setStatus('Planner: open pack ' + slot + (openPackParsed.immediateContinue ? ' (immediate continue)' : '') + ' ...');
          const armedPlan = window.__tasArmedPackOpen;
          const useArmedAuto = !!(armedPlan && armedPlan.lineIndex === i && Number(armedPlan.slot) === Number(slot));
          if (armedPlan && armedPlan.lineIndex === i) window.__tasArmedPackOpen = null;
          const r = await runPackOpenCommand(slot, {
            forceConfig: openPackParsed.hasLineConfig ? openPackParsed.forceConfig : null,
            immediateContinue: openPackParsed.immediateContinue,
            armedAuto: useArmedAuto,
          });
          if (!r.ok) {
            window.__tasPlannerError = r.msg;
            results.push({ line, ok: false, msg: r.msg });
            setStatus('Planner: ' + line + ' failed: ' + r.msg);
            return;
          }
          results.push({ line, ok: true, status: r.status });
          lastStatus = r.status;
          // Opening a pack can unlock new items (changing name/magic rows and
          // the unlocked BuyBar lists); re-plan the remaining shop blocks with
          // the updated table.
          refreshInputPackPlan(i + 1, inputPackSortMode);
          setStatus('Planner: ' + r.status);
          continue;
        }
        const shopCmd = parseShopLine(line);
        if (shopCmd) {
          if (shopCmd.error) {
            window.__tasPlannerError = shopCmd.error;
            results.push({ line, ok: false, msg: shopCmd.error });
            setStatus('Planner: ' + line + ' failed: ' + shopCmd.error);
            return;
          }
          setStatus('Planner: ' + line + ' ...');
          if (accurateShopInputsEnabled()) {
            const accurateOp = shopAccurateOpForCmd(shopCmd);
            if (currentAction) currentAction.shopAccurate = { op: accurateOp, trace: '', seqId: '' };
            setStatus('Planner: ' + line + ' ... (real shop inputs)');
            const ra = await runAccurateShopSequence(shopCmd, 15000);
            if (currentAction && currentAction.shopAccurate) {
              currentAction.shopAccurate.op = accurateOp;
              currentAction.shopAccurate.trace = ra.trace || '';
              currentAction.shopAccurate.seqId = ra.seqId || '';
            }
            if (!ra.ok && !window.__tasPlannerRunning) { setStatus('Planner stopped.'); return; }
            if (!ra.ok) {
              window.__tasPlannerError = ra.msg;
              results.push({ line, ok: false, msg: ra.msg });
              setStatus('Planner: ' + line + ' failed: ' + ra.msg);
              return;
            }
            results.push({ line, ok: true, status: ra.status });
            lastStatus = ra.status;
            setStatus('Planner: ' + ra.status);
            continue;
          }
          const packInfo = inputPackSchedule ? inputPackSchedule.get(i) : null;
          const sortPlan = inputPackSortPlans ? inputPackSortPlans.get(i) : null;
          const baseRp = realisticShopCommandPlan(shopCmd, sortPlan || null);
          const soloPackOpts = { panelOpen: !!(inputPackPanelStates && inputPackPanelStates[i]) };
          const soloPackRp = packInfo ? null : inputPackingSoloPlanIfAny(shopCmd, baseRp, soloPackOpts);
          const rp = packInfo ? packInfo.rp : (soloPackRp || baseRp);
          const rpNormalFrames = Number(packInfo ? packInfo.normalFrames : (rp.normalFrames !== undefined ? rp.normalFrames : rp.frames)) || 0;
          const realisticOn = realisticShopTimingEnabled() && rpNormalFrames > 0;
          const lineFrames = packInfo ? packInfo.allocFrames : rp.frames;
          const lineStartFrame = currentAction ? currentAction.startFrame : csStats.frame;
          const nextLineIdx = shopNextNonEmptyLineIndex(remaining, i + 1);
          const endOverlapEligible = !!(inputPackingEnabled() && realisticShopTimingEnabled() && nextLineIdx >= 0 && shopLineIsEndLine(remaining[nextLineIdx]));
          // Native: send the stock shop transaction immediately and overlap its
          // HTTP round-trip with the simulated click-sequence frame waits below;
          // the line still ends on its exact lineStartFrame+lineFrames target
          // frame, so realistic shop timing matches the browser's sync-EI path
          // instead of overshooting by one frame for the round-trip.
          const nativeShopPromise = nativeMode ? runShopPlannerCommand(shopCmd) : null;
          let nativeTargetCapture = null;
          if (realisticOn) {
            if (currentAction) {
              currentAction.shopRealisticPlan = rp;
              if (rp && rp.sortInfo) currentAction.inputPackingSort = rp.sortInfo;
              if (packInfo) currentAction.inputPacking = packInfo;
              else if (soloPackRp) {
                if (soloPackRp.quickSellSameFrame) currentAction.inputPackingSolo = { kind: 'quickSell', frames: rp.frames, normalFrames: rpNormalFrames };
                else if (soloPackRp.quickMultiInput) currentAction.inputPackingSolo = { kind: 'quickMultiInput', action: shopCmd.action, frames: rp.frames, normalFrames: rpNormalFrames, levelsPerFrame: rp.levelInputsPerFrame, panelOpen: !!rp.quickInputsPanelOpen };
              }
            }
            const packNote = packInfo ? (' packed ' + lineFrames + 'f of ' + packInfo.groupFrames + 'f group vs ' + packInfo.groupNormalFrames + 'f') : '';
            setStatus('Planner: ' + line + ' ... (realistic ' + rp.frames + 'f' + packNote + ': ' + rp.steps.join(' -> ') + ')');
            // Simulate the equivalent click/key sequence: wait up to the final
            // input frame, execute the stock transaction, then let the final
            // rendered frame land so the recorded duration is exactly
            // lineFrames (packed groups allocate shared frames across lines).
            if (lineFrames > 0) {
              await waitRealisticShopFrames(Math.max(0, lineFrames - 1));
              if (!window.__tasPlannerRunning) { window.__tasPlannerError = 'Planner stopped.'; return; }
            }
            if (nativeMode) {
              // Native legacy simulated timings: start observing the planned
              // target frame now (concurrently with the already-sent native
              // transaction and any END/DAY pre-arm) so bridge round-trip
              // latency is not counted as simulated player input frames.
              // Execution order below is unchanged (transaction -> overlap
              // pre-arm/Enter -> final target frame).
              const targetFrame = lineStartFrame + Math.max(0, lineFrames);
              if (lineFrames > 0) {
                nativeTargetCapture = waitUntilSwfFrame(targetFrame, Math.max(8000, lineFrames * 1000))
                  .then(() => ({ frame: targetFrame, wall: performance.now() }));
              } else {
                nativeTargetCapture = Promise.resolve({ frame: targetFrame, wall: performance.now() });
              }
            }
          }
          const r = nativeShopPromise ? await nativeShopPromise : await runShopPlannerCommand(shopCmd);
          if (r.ok && endOverlapEligible) {
            // Input packing END overlap: shop input first, then Ready/Enter in
            // the same accepted SWF frame. The shop line still waits through
            // its final rendered frame, which is now the progress screen; END
            // then only needs the progress-screen Enter (1 frame saved).
            const prep = await plannerPrepareEndNextDay(remaining, nextLineIdx);
            if (!prep.ok) {
              plannerEndOverlapState = { targetIndex: nextLineIdx, error: prep.msg || 'END pre-arm failed', preEntered: false, prepared: false };
            } else {
              try {
                if (tasRunPhases && tasRunPhases.active && tasRunPhases.endCommand === null) tasRunPhases.endCommand = csStats.frame;
              } catch (_) {}
              if (!prep.enterSent) plannerPressEnterKey();
              plannerEndOverlapState = { targetIndex: nextLineIdx, error: '', preEntered: true, prepared: true, pressedFrame: csStats.frame };
            }
          }
          if (realisticOn && lineFrames > 0 && !nativeTargetCapture) {
            await waitUntilSwfFrame(lineStartFrame + lineFrames, Math.max(8000, lineFrames * 1000));
          }
          if (nativeTargetCapture) {
            const cap = await nativeTargetCapture;
            if (currentAction && cap && Number.isFinite(Number(cap.frame))) {
              currentAction.timingEndFrameOverride = Number(cap.frame);
              currentAction.timingEndWallOverride = Number.isFinite(Number(cap.wall)) ? Number(cap.wall) : performance.now();
            }
          }
          if (!r.ok) {
            window.__tasPlannerError = r.msg;
            results.push({ line, ok: false, msg: r.msg });
            setStatus('Planner: ' + line + ' failed: ' + r.msg);
            return;
          }
          results.push({ line, ok: true, status: r.status });
          lastStatus = r.status;
          if (sortPlan && sortPlan.to) inputPackSortMode = sortPlan.to;
          setStatus('Planner: ' + r.status);
          continue;
        }
        // Other commands are not implemented in beta bridge yet.
        setStatus('Planner: command not implemented in beta yet: ' + line);
        if (currentAction && !currentAction.done) {
          currentAction.done = true;
          try { plannerTimingRecordAction(currentAction, { ok: false, msg: 'not implemented' }); } catch (_) {}
          currentAction = null;
        }
      }
      if (lastStatus) setStatus('Planner: finished remaining lines (beta): ' + lastStatus);
      else setStatus('Planner: finished remaining lines (beta stubs).');
    } finally {
      window.__tasPlannerRunning = false;
      if (window.__tasArmedPackOpen) {
        window.__tasArmedPackOpen = null;
        try { if (nativeMode && hasBridge()) nativeCall('TAS_pack', 'cancelarm', '', '', '').catch(() => {}); } catch (_) {}
      }
      if (window.__tasArmedSpaceExit) {
        window.__tasArmedSpaceExit = null;
        try { if (nativeMode && hasBridge()) nativeCall('TAS_exit', 'cancelarm', '', '', '').catch(() => {}); } catch (_) {}
      }
      try { setTimeout(() => { if (!window.__tasPlannerRunning && !window.__tasPlannerArmed) refreshDayStates({ silent: true }); }, 150); } catch (_) {}
    }
  }

  // Shared START sequence for the leading planner START and for a mid-plan
  // START line (e.g. `open pack 1 {...immediateContinue:true}` -> `start 500k
  // fast` -> next block). Starts a fresh save from the main menu via the
  // stock keyboard menu macro, waits for the new game/cutscene to finish, then
  // resolves with the start result; the caller continues with the next lines.
  async function plannerRunStartWatcher(startLine, startCfg, opts) {
    const o = opts || {};
    const rs = startCfg.speed || 'norm';
    const startMode = startCfg.display;
    try { if ($('speedSelect')) $('speedSelect').value = '1'; if (player) player.playbackRate = 1; } catch (_) {}
    setStatus('START ' + startMode + ': bridge connected, ' + (rs === 'fast' || rs === 'ff' ? 'fast-forward (F key after start)' : (rs === 'slow' || rs === 'slowmo' ? 'slow-mo (G key after start)' : 'normal speed')) + '.' + (startCfg.rngStatus || ''));
    if (bridgeMode !== 'swf' && !nativeMode) return { ok: false, msg: 'START requires the modded SWF frame bridge (load the modded SWF)' };
    // Apply the requested START speed with the stock F/G speed keys BEFORE
    // starting the save/menu macro. The new game inherits the SWF's turbo/
    // slo-mo multiplier, so after the intro cutscene applyStartSpeed() sees
    // the target already active and does not pay its 2-frame post-cutscene
    // wait. Only spend the 1-frame settle if the current live multiplier is
    // not already the requested target (it normally persists across saves).
    try {
      const spTarget = (rs === 'fast' || rs === 'ff') ? 1.45 : ((rs === 'slow' || rs === 'slowmo') ? 0.33 : 1);
      const spCur = Number(swfState.speedMultiplier || 1);
      if (!Number.isFinite(spCur) || Math.abs(spCur - spTarget) >= 0.01) {
        if (csStats.perFrameActive) await waitSwfFrames(1, 1000);
      }
    } catch (_) {}
    try { await applyStartSpeed(rs); } catch (_) {}
    plannerTimingBegin({ preserveOverlaySpan: !!o.preserveOverlaySpan, preserveEntries: !!o.preserveTimingEntries });
    const startActionTiming = { line: startLine, startFrame: csStats.frame, startWall: performance.now(), done: false };
    const remaining = Array.isArray(o.remaining) ? o.remaining.slice() : [];
    const armed = { mode: startMode, speed: rs, line: startLine, at: Date.now(), remaining: remaining, cfg: startCfg, macroDone: false, preserveOverlaySpan: !!o.preserveOverlaySpan };
    window.__tasLastStart = armed;
    window.__tasPlannerArmed = armed;
    window.__tasStartMacroDone = false;
    setStatus('START ' + startMode + ' armed; sending menu inputs (Play -> slot -> mode -> goal)...');
    try { runStartMenuMacro(startCfg, armed).catch(e => setStatus('START menu inputs failed: ' + e.message)); } catch (e) { setStatus('START menu inputs failed: ' + e.message); }
    return await new Promise((resolve) => {
      (async () => {
        const armAt = Date.now();
        const deadline = armAt + 20 * 60 * 1000;
        const startPlay = Number(swfState.realTime || 0);
        let startDays = swfState.totalDays;
        let startGames = swfState.totalGamesStarted;
        let seenInc = 0;
        let skipBursts = 0;
        let seenCutscene = false;
        let lastRt = startPlay;
        let lastSkipEscapeAt = 0;
        // Cutscene-counter ground truth at arm time. The watcher is now
        // event-driven (SWF frame/cutscene/heartbeat/screen/startMacro
        // events) instead of a 100 ms setTimeout poll, so sub-frame
        // cutscenes are still caught by the per-frame records.
        const csBaselineSeen = csStats.totals.seen;
        while (Date.now() < deadline) {
          if (!window.__tasPlannerArmed || window.__tasPlannerArmed !== armed) { resolve({ ok: false, cancelled: true, msg: 'START cancelled' }); return; }
          const rt = Number(swfState.realTime || 0);
          const paused = !!swfState.gamePaused;
          const elapsedMs = Date.now() - armAt;
          const daysChanged = (startDays !== null && swfState.totalDays !== null && Number(swfState.totalDays) !== Number(startDays));
          const ticking = !paused && rt > lastRt;
          const csActive = swfState.cutsceneActive;
          const macroDone = !!armed.macroDone;
          if (macroDone && csActive === true) seenCutscene = true;
          if (csStats.totals.seen > csBaselineSeen) seenCutscene = true;
          const postArmCutsceneEnded = csStats.records.some(r => r.index > csBaselineSeen && r.endFrame !== null && r.endFrame !== undefined);
          const cutsceneFinished = macroDone && seenCutscene && (csActive === false || postArmCutsceneEnded) && (postArmCutsceneEnded || csActive === false);

          // JS-side Escape fallback is used only when the SWF predictive
          // skip path is unavailable; throttle by wall time and rec.escapes.
          const autoSkip = !!$('autoSkipCutscenes')?.checked;
          const swfHandlesSkip = !!(autoSkip && $('predictiveSkip')?.checked && csStats.perFrameActive);
          const liveCs = !!(csStats.current && (csStats.current.escapes || 0) === 0);
          const shouldSkip = autoSkip && !swfHandlesSkip && liveCs && elapsedMs > 500 && skipBursts < 600 && (Date.now() - lastSkipEscapeAt >= 80);
          if (shouldSkip) {
            try {
              sendEscapeTracked('watcher');
              lastSkipEscapeAt = Date.now();
              skipBursts++;
            } catch (_) {}
          }

          // NOTE: totalPlayTime ticks in menus too, so ticking is diagnostic
          // only; kept to record the original stats counter.
          if (ticking && rt > startPlay + 1) seenInc++;
          if (ticking) lastRt = rt;
          if (!macroDone) {
            if (startGames === null || startGames === undefined) startGames = swfState.totalGamesStarted;
            if (startDays === null || startDays === undefined) startDays = swfState.totalDays;
          }
          const gamesChanged = (startGames !== null && startGames !== undefined && swfState.totalGamesStarted !== null && swfState.totalGamesStarted !== undefined && Number(swfState.totalGamesStarted) !== Number(startGames));
          const isStory = !startCfg || startCfg.modeKey === 'story';
          const nonStoryScreenDone = macroDone && !isStory && tasSwfScreen === 'game';
          // Precise signals only, and only after the menu macro has sent its clicks:
          // - Story: intro cutscene seen after macro, then cleared (shop reached);
          //   totalGamesStarted increments at new-game creation (before cutscene).
          // - Non-Story: screen=game event or totalGamesStarted change.
          // Do not use a totalDays change here: after a mid-plan save-slot
          // clear (open pack -> new START) the heartbeat can update totalDays
          // just after the macro, which falsely looked like a started Story
          // game before the intro cutscene/shop load. Story always plays its
          // intro cutscene; non-Story completes via screen=game / games start.
          const startDone = macroDone && (cutsceneFinished || (gamesChanged && isStory && seenCutscene && csActive === false) || (gamesChanged && isStory && tasSwfScreen === 'shop') || (gamesChanged && !isStory) || nonStoryScreenDone);
          if (startDone) {
            const rngNote = (startCfg && startCfg.rngStatus) || '';
            setStatus('START ' + startMode + ': game start detected (gamesChanged=' + gamesChanged + ', csSeen=' + seenCutscene + '). Applied skip+settings; continuing planner (' + armed.remaining.length + ' lines left)...' + rngNote);
            try { if (shouldApplyFastSettings()) applyFastSettings(true); } catch (_) {}
            window.__tasPlannerArmed = null;
            // Fast-skipped cutscenes defer the next screen construction by a
            // macrotask; let it finish before applying the speed key or
            // querying the shop.
            await waitCutsceneFinish();
            try { await applyStartSpeed(rs); } catch (_) {}
            try {
              plannerTimingRecordAction(startActionTiming, { ok: true, status: 'START complete' });
            } catch (_) {}
            resolve({ ok: true, cfg: startCfg, mode: startMode, speed: rs, line: startLine, status: 'START OK: ' + startMode + ' (game started)' + rngNote });
            return;
          }
          const remain = Math.max(1, deadline - Date.now());
          const ev = await waitForTasEvent(['frame', 'cutscene', 'cutsceneFinish', 'heartbeat', 'screen', 'startMacro', 'visibility', 'planner'], null, remain);
          if (!ev.ok) break;
        }
        if (window.__tasPlannerArmed === armed) {
          setStatus('START ' + startMode + ': timed out waiting for mode start.');
          window.__tasPlannerArmed = null;
        }
        resolve({ ok: false, msg: 'timed out waiting for mode start (START ' + startMode + ')' });
      })();
    });
  }

  // Reset per-run planner/RNG state the same way plannerRun does before its
  // leading START. Used by mid-plan START lines so a second save starts clean.
  async function plannerResetForNewStart(opts) {
    const o = opts || {};
    const prepSlot = o.prepSlot ? Math.max(1, Math.min(6, Number(o.prepSlot) || 1)) : 0;
    const presetStart = maxBonusPresetActive();
    // Max bonus: the fresh stock profile reset happens once on game load (see
    // ensureMaxBonusFreshProfileForLoad), NOT on each START, so progress from
    // previous story runs (bonus shop upgrades/BP/unlocks) is preserved.
    try { await clearCleanPathRng(); } catch (_) {}
    try { await clearDiyFullPowerRng(); } catch (_) {}
    try {
      window.__tasPlannerCleanSpec = null;
      window.__tasCleanPathHistory = [];
      window.__tasCleanPathLastResult = null;
      window.__tasPlannerDiySpec = null;
      window.__tasDiyFullPowerHistory = [];
      window.__tasDiyFullPowerLastResult = null;
    } catch (_) {}
    try { updateCleanPathUi(); updateDiyFullPowerUi(); } catch (_) {}
    try {
      resetSpaceEntryLocal();
      if (!prepSlot) await tasSpaceCall('clear', '', '', '');
    } catch (_) {}
    if (!o.preserveOverlaySpan) { try { resetTasOverlayRunAnchor(); } catch (_) {} }
    // applyFastSettings is already requested by the mid-plan START branch.
    // After an immediately preceding open pack / Save & Exit the unlock table
    // is already current, so skip the duplicate unlocked HTTP call. In the
    // Max bonus preset there is no per-START profile reset (the fresh stock
    // profile is loaded once on game load), but still refresh the live unlock
    // table even after open pack so Pack Planner forced-card validation uses
    // the current save's actual owned items.
    if (!o.afterOpenPack || presetStart) { try { await syncUnlockTableFromGame({ silent: true }); } catch (_) {} }
    let prepCombined = false;
    try {
      const pr = await applyProfileSetup({ silent: true, skipScrollRefresh: true, skipPackForce: true, prepSlot });
      prepCombined = !!(pr && pr.prepCombined);
    } catch (_) {}
    if (prepSlot && !prepCombined) {
      try { await tasSpaceCall('clear', '', '', ''); } catch (_) {}
    }
    return { ok: true, prepCombined };
  }

  // Planner START FROM HERE marker: when a line is `START FROM HERE` (aliases
  // `START HERE`, `FROM HERE`, `RESUME HERE`), everything up to and including
  // the first marker is ignored and the planner plays only the lines after it.
  // The remaining first line decides whether the plan runs a START menu macro
  // or executes directly against the current live state (e.g. after Rewind).
  function applyStartFromHereMarker(lines) {
    const src = Array.isArray(lines) ? lines.slice() : [];
    for (let k = 0; k < src.length; k++) {
      const t = String(src[k] || '').trim();
      if (/^(?:START\s+FROM\s+HERE|START\s+HERE|FROM\s+HERE|RESUME\s+HERE)\s*(?:#.*|\/\/.*)?$/i.test(t)) {
        const after = src.slice(k + 1);
        if (!after.length) {
          return { lines: [], used: true, skipped: k + 1, markerLine: t, error: 'START FROM HERE has no planner lines after it' };
        }
        return { lines: after, used: true, skipped: k + 1, markerLine: t, error: '' };
      }
    }
    return { lines: src, used: false, skipped: 0, markerLine: '', error: '' };
  }

  async function plannerRun(opts) {
    if (nativeMode) { try { nativeFocusGame(); } catch (_) {} }
    const options = opts || {};
    const tasAttempt = !!options.tasAttempt;
    const review = !!options.review;
    const planText = $('plannerText') ? String($('plannerText').value || '') : '';
    const rawLines = planText.split(/\r?\n/).map(s => s.trim()).filter(s => s && !s.startsWith('#') && !s.startsWith('//'));
    const marker = applyStartFromHereMarker(rawLines);
    const lines = marker.lines;
    try {
      window.__tasStartFromHere = marker.used
        ? { used: true, skipped: marker.skipped, markerLine: marker.markerLine, remainingLines: lines.length, at: Date.now() }
        : { used: false, skipped: 0, markerLine: '', remainingLines: lines.length, at: Date.now() };
    } catch (_) {}
    if (marker.error) {
      const em = marker.error;
      try { window.__tasPlannerArmed = null; window.__tasPlannerRunning = false; } catch (_) {}
      window.__tasPlannerError = em;
      window.__tasPlannerLog = [{ line: marker.markerLine || 'START FROM HERE', ok: false, msg: em }];
      setStatus('Planner: ' + em);
      return;
    }
    if (marker.used) {
      try { setStatus('Planner: START FROM HERE at line ' + marker.skipped + '; skipping to ' + lines[0] + ' (' + (lines.length - 1) + ' line(s) follow)...'); } catch (_) {}
    }
    const firstLine = lines[0] || '';
    const startsWithStart = /^start(\s|$)/i.test(firstLine);
    // Restore any RNG checkboxes auto-applied by a previous planner START so
    // each Run starts from the user's manual UI state; this plan's START line
    // then applies its own per-save RNG options (if any).
    try { await restoreAutoStartRngOptions({ silent: true }); } catch (_) {}
    let startMode = '';
    let startSpeed = '';
    let startCfg = null;
    if (startsWithStart) {
      startCfg = parseStartLine(firstLine);
      if (startCfg.error) {
        const em = 'START: ' + startCfg.error;
        try { window.__tasPlannerArmed = null; window.__tasPlannerRunning = false; } catch (_) {}
        window.__tasPlannerError = em;
        window.__tasPlannerLog = [{ line: firstLine, ok: false, msg: em }];
        setStatus('Planner: ' + em);
        return;
      }
      startMode = startCfg.display;
      startSpeed = startCfg.speed;
      const rngNote = startCfg.rngStatus || '';
      lastUsedSaveSlot = startCfg.slot;
      if (!hasBridge()) { setStatus('START: bridge not connected (load the SWF first).'); return; }
      // Apply fast settings if requested (or implied by auto-skip: transitions
      // off is what makes the cutscene skip land in ~2f instead of ~7f).
      if (shouldApplyFastSettings()) {
        try { applyFastSettings(true); } catch (_) {}
      }
      setStatus(((tasAttempt || review) ? 'TAS attempt: ' : '') + 'START ' + startMode + ': launching new save from main menu with realistic inputs (Play -> slot -> mode -> goal). Cutscene will be auto-skipped if enabled.' + rngNote);
    }
    if (!hasBridge()) { setStatus('Bridge not connected'); return; }
    // Drop any leftover clean-path obstacle / DIY full-power RNG state from a stopped run.
    try { await clearCleanPathRng(); } catch (_) {}
    try { await clearDiyFullPowerRng(); } catch (_) {}
    try {
      window.__tasPlannerCleanSpec = null;
      window.__tasCleanPathHistory = [];
      window.__tasCleanPathLastResult = null;
      window.__tasPlannerDiySpec = null;
      window.__tasDiyFullPowerHistory = [];
      window.__tasDiyFullPowerLastResult = null;
    } catch (_) {}
    try { updateCleanPathUi(); updateDiyFullPowerUi(); } catch (_) {}
    // Apply the leading START line's per-save RNG options AFTER clearing any
    // leftover active clean-path/DIY state above, so its checkbox + target-day
    // settings survive for this save's END/DAY lines.
    if (startsWithStart) {
      const rngApply = await applyStartRngOptions(startCfg, { source: 'leading-start' });
      if (!rngApply.ok) {
        const em = 'START: ' + (rngApply.msg || 'RNG options failed');
        try { window.__tasPlannerArmed = null; window.__tasPlannerRunning = false; } catch (_) {}
        window.__tasPlannerError = em;
        window.__tasPlannerLog = [{ line: firstLine, ok: false, msg: em }];
        setStatus('Planner: ' + em);
        return;
      }
    }
    // Each planner run starts a fresh TAS attempt: clear the previous space
    // entry marker locally and in the SWF (the next real SpaceIndicator trigger
    // records the new exact frame).
    try { resetSpaceEntryLocal(); await tasSpaceCall('clear', '', '', ''); } catch (_) {}
    try { resetTasOverlayRunAnchor(); } catch (_) {}
    // A planner START always launches a new save. Clear the target save slot
    // first so an existing save in that slot does not trigger the stock New
    // Game "Overwrite?" question box (which the keyboard menu macro cannot
    // answer); same preparation Attempt Batch performs.
    if (startsWithStart) {
      // Max bonus preset does NOT reset on START: the profile is reset fresh
      // once on game/SWF load and persists across story runs (only the target
      // new-game save slot is cleared here).
      const slotNum = Math.max(1, Math.min(6, Number(startCfg && startCfg.slot) || 1));
      const del = await attemptBatchDeleteSlotAndWaitMenu(slotNum);
      if (!del.ok) {
        const em = 'START could not clear save slot ' + slotNum + ' before new game: ' + (del.msg || 'delete failed');
        setStatus(em);
        return;
      }
    }
    // Apply Custom Unlock Settings and refresh the editable Shop Scroll Table
    // from the SWF's live unlocked/sorted BuyBar lists before START (or before
    // direct planner lines), so realistic scrolling timings match this run.
    // For START, first verify the table against the game's actual unlock flags
    // (this picks up items unlocked naturally by a pack) and correct the table
    // to match the game before applying the settings.
    if (startsWithStart) {
      try { await syncUnlockTableFromGame({ silent: true }); } catch (_) {}
    }
    try { await applyProfileSetup({ silent: true }); } catch (_) {}
    // Without a leading START line, run the planner lines directly against
    // whatever state the game is in right now (e.g. a save loaded manually
    // through the normal menus, or the shop reached in a previous run).
    // Shop buy/sell/copy/upgrade/downgrade and END query the live SWF state via
    // TAS_shop, so they do not depend on START having created the save.
    if (!startsWithStart) {
      window.__tasPlannerArmed = null;
      plannerTimingBegin();
      try { if (shouldApplyFastSettings()) applyFastSettings(true); } catch (_) {}
      await runPlannerLines(lines, false);
      return;
    }
    // Ensure save/settings (e.g. fast-forward) are ready before starting the save file.
    if (startsWithStart) {
      const rs = startSpeed || 'norm';
      const rngNote = startCfg.rngStatus || '';
      try { if ($('speedSelect')) $('speedSelect').value = '1'; if (player) player.playbackRate = 1; } catch (_) {}
      setStatus('START ' + startMode + ': bridge connected, ' + (rs === 'fast' || rs === 'ff' ? 'fast-forward (F key after start)' : (rs === 'slow' || rs === 'slowmo' ? 'slow-mo (G key after start)' : 'normal speed')) + '.' + rngNote);
      // Beta SWF / native Steam Ruffle bridge: arm START and wait for player to
      // select a mode, then continue planner (native mode drives the same
      // frame bridge over /api/native/* and delivers keys via TAS_key).
      if (bridgeMode === 'swf' || nativeMode) {
        // Apply the requested START speed with the stock F/G speed keys BEFORE
        // starting the save/menu macro. The new game inherits the SWF's turbo/
        // slo-mo multiplier, so after the intro cutscene applyStartSpeed() sees
        // the target already active and does not pay its 2-frame post-cutscene
        // wait. Any pre-apply settle frames happen before the run's first
        // cutscene anchor, and Run vs Attempt Batch now score the same frame
        // count regardless of the SWF's prior speed state. One frame is allowed
        // first so swfState.speedMultiplier reflects the latest live value.
        try { if (csStats.perFrameActive) await waitSwfFrames(1, 1000); } catch (_) {}
        try { await applyStartSpeed(rs); } catch (_) {}
        plannerTimingBegin();
        const startActionTiming = { line: firstLine, startFrame: csStats.frame, startWall: performance.now(), done: false };
        const armed = { mode: startMode, speed: rs, line: firstLine, at: Date.now(), remaining: lines.slice(1), cfg: startCfg, macroDone: false, rngStatus: startCfg.rngStatus || '' };
        window.__tasLastStart = armed;
        window.__tasPlannerArmed = armed;
        window.__tasStartMacroDone = false;
        setStatus('START ' + startMode + ' armed; sending menu inputs (Play -> slot -> mode -> goal)...' + (startCfg.rngStatus || ''));
        try { runStartMenuMacro(startCfg, armed).catch(e => setStatus('START menu inputs failed: ' + e.message)); } catch (e) { setStatus('START menu inputs failed: ' + e.message); }
        (async () => {
          const armAt = Date.now();
          const deadline = armAt + 20 * 60 * 1000;
          const startPlay = Number(swfState.realTime || 0);
          let startDays = swfState.totalDays;
          let startGames = swfState.totalGamesStarted;
          let seenInc = 0;
          let skipBursts = 0;
          let seenCutscene = false;
          let lastRt = startPlay;
          let lastSkipEscapeAt = 0;
          // Cutscene-counter ground truth at arm time. The watcher is now
          // event-driven (SWF frame/cutscene/heartbeat/screen/startMacro
          // events) instead of a 100 ms setTimeout poll, so sub-frame
          // cutscenes are still caught by the per-frame records.
          const csBaselineSeen = csStats.totals.seen;
          while (Date.now() < deadline) {
            if (!window.__tasPlannerArmed || window.__tasPlannerArmed !== armed) return;
            const rt = Number(swfState.realTime || 0);
            const paused = !!swfState.gamePaused;
            const elapsedMs = Date.now() - armAt;
            const daysChanged = (startDays !== null && swfState.totalDays !== null && Number(swfState.totalDays) !== Number(startDays));
            const ticking = !paused && rt > lastRt;
            const csActive = swfState.cutsceneActive;
            const macroDone = !!armed.macroDone;
            if (macroDone && csActive === true) seenCutscene = true;
            if (csStats.totals.seen > csBaselineSeen) seenCutscene = true;
            const postArmCutsceneEnded = csStats.records.some(r => r.index > csBaselineSeen && r.endFrame !== null && r.endFrame !== undefined);
            const cutsceneFinished = macroDone && seenCutscene && (csActive === false || postArmCutsceneEnded) && (postArmCutsceneEnded || csActive === false);

            // JS-side Escape fallback is used only when the SWF predictive
            // skip path is unavailable; throttle by wall time and rec.escapes.
            const autoSkip = !!$('autoSkipCutscenes')?.checked;
            const swfHandlesSkip = !!(autoSkip && $('predictiveSkip')?.checked && csStats.perFrameActive);
            const liveCs = !!(csStats.current && (csStats.current.escapes || 0) === 0);
            const shouldSkip = autoSkip && !swfHandlesSkip && liveCs && elapsedMs > 500 && skipBursts < 600 && (Date.now() - lastSkipEscapeAt >= 80);
            if (shouldSkip) {
              try {
                sendEscapeTracked('watcher');
                lastSkipEscapeAt = Date.now();
                skipBursts++;
              } catch (_) {}
            }

            // NOTE: totalPlayTime ticks in menus too, so ticking is diagnostic
            // only; kept to record the original stats counter.
            if (ticking && rt > startPlay + 1) seenInc++;
            if (ticking) lastRt = rt;
            if (!macroDone) {
              if (startGames === null || startGames === undefined) startGames = swfState.totalGamesStarted;
              if (startDays === null || startDays === undefined) startDays = swfState.totalDays;
            }
            const gamesChanged = (startGames !== null && startGames !== undefined && swfState.totalGamesStarted !== null && swfState.totalGamesStarted !== undefined && Number(swfState.totalGamesStarted) !== Number(startGames));
            const isStory = !startCfg || startCfg.modeKey === 'story';
            const nonStoryScreenDone = macroDone && !isStory && tasSwfScreen === 'game';
            // Precise signals only, and only after the menu macro has sent its clicks:
            // - Story: intro cutscene seen after macro, then cleared (shop reached);
            //   totalGamesStarted increments at new-game creation (before cutscene).
            // - Non-Story: screen=game event or totalGamesStarted change.
            // - totalDays change with no cutscene active (shop/day already running).
            const startDone = macroDone && (cutsceneFinished || (gamesChanged && isStory && seenCutscene && csActive === false) || (gamesChanged && isStory && tasSwfScreen === 'shop') || (gamesChanged && !isStory) || nonStoryScreenDone || (daysChanged && csActive === false));
            if (startDone) {
              setStatus('START ' + startMode + ': game start detected (gamesChanged=' + gamesChanged + ', csSeen=' + seenCutscene + '). Applied skip+settings; continuing planner (' + armed.remaining.length + ' lines left)...' + ((startCfg && startCfg.rngStatus) || ''));
              try { if (shouldApplyFastSettings()) applyFastSettings(true); } catch (_) {}
              window.__tasPlannerArmed = null;
              // Fast-skipped cutscenes defer the next screen construction by a
              // macrotask; let it finish before applying the speed key or
              // querying the shop.
              await waitCutsceneFinish();
              try { await applyStartSpeed(rs); } catch (_) {}
              try {
                plannerTimingRecordAction(startActionTiming, { ok: true, status: 'START complete' });
              } catch (_) {}
              // Continue remaining lines (shop/END via TAS_shop; DAY still stub).
              await runPlannerLines(armed.remaining, true);
              return;
            }
            const remain = Math.max(1, deadline - Date.now());
            const ev = await waitForTasEvent(['frame', 'cutscene', 'cutsceneFinish', 'heartbeat', 'screen', 'startMacro', 'visibility', 'planner'], null, remain);
            if (!ev.ok) break;
          }
          if (window.__tasPlannerArmed === armed) {
            setStatus('START ' + startMode + ': timed out waiting for mode start.');
            window.__tasPlannerArmed = null;
          }
        })();
        return;
      }
    }
    const frameStepRecord = !!($('tasFrameStepRecord') && $('tasFrameStepRecord').checked);
    const captureFromRel = Math.max(0, parseInt(($('tasCaptureFromRel') && $('tasCaptureFromRel').value) || '0', 10) || 0);
    if (tasAttempt) {
      tasReviewFrames = [];
      tasReviewIndex = -1;
      tasReviewRecording = true;
      tasReviewSeq = 0;
      tasAttemptArmFrame = -1;
      tasAttemptShopStartFrame = -1;
      const pos = $('tasReviewPos'); if (pos) pos.textContent = 'review: recording...';
      const img = $('tasReviewImage'); if (img) { img.style.display = 'none'; img.src = ''; }
      // Force normal playback speed during recording so frame sampling can keep up.
      // (Harness playback speed only; does not change sim outcomes.)
      tasReviewPrevSpeed = ($('speedSelect') && $('speedSelect').value) ? $('speedSelect').value : '1';
      try { if ($('speedSelect')) $('speedSelect').value = '1'; if (player) player.playbackRate = 1; } catch (_) {}
      try { await setFrameSync(false); } catch (_) {} // defensive: ensure normal playback
      try { await callBridge('TAS_startTasAttempt'); } catch (_) {}
      try { const _arm = await readBridgeState(); const _af = Number(_arm && _arm.frame); if (Number.isFinite(_af)) tasAttemptArmFrame = _af; } catch (_) {}
      renderTasAttempt({ active: true, startFrame: -1, endFrame: -1, log: [] });
      if (!frameStepRecord && captureFromRel <= 0) startTasReviewCapture();
    }
    await plannerLoadToBridge();

    // Hybrid: run normally until captureFromRel, then frame-step capture every sim frame.
    if (tasAttempt && !frameStepRecord && captureFromRel > 0) {
      await callBridge('TAS_startDayPlanner');
      setStatus(`TAS attempt running (waiting for rel ${captureFromRel} to start exact frame capture)...`);
      // Wait until threshold
      let guard = 0;
      while (tasReviewRecording && guard++ < 200000) {
        const st = await readBridgeState();
        if (st) {
          lastBridgeState = st;
          applyBridgeState(st, true);
          renderTasAttempt(st);
          const startF = Number(st.tasAttemptStartFrame);
          const frameNum = Number(st.frame);
          const relNow = (Number.isFinite(startF) && startF >= 0 && Number.isFinite(frameNum)) ? (frameNum - startF) : -1;
          if (relNow >= captureFromRel) break;
          if (!st.tasAttemptActive && Number(st.tasAttemptEndFrame) >= 0) { tasReviewRecording = false; break; }
        }
        await sleep(50);
      }
      if (!tasReviewRecording) {
        stopTasReviewCapture();
        if (tasReviewPrevSpeed != null) { try { if ($('speedSelect')) $('speedSelect').value = String(tasReviewPrevSpeed); if (player) player.playbackRate = Number(tasReviewPrevSpeed) || 1; } catch (_) {} tasReviewPrevSpeed = null; }
        setStatus('TAS attempt ended before capture threshold.');
        setTimeout(refreshBridgeState, 100);
        return;
      }
      // Switch to exact frame-step capture
      try { await setFrameSync(true); } catch (_) {}
      setStatus(`TAS attempt frame-stepping from rel ${captureFromRel} (recording every sim frame)...`);
      let lastFrame = NaN;
      let idle = 0;
      while (tasReviewRecording && guard++ < 1000000) {
        try { await callBridgeAsync('TAS_step', 1); } catch (_) { break; }
        const st = await readBridgeState();
        if (!st) { if (idle++ > 200) break; await sleep(10); continue; }
        lastBridgeState = st;
        const frameNum = Number(st.frame);
        if (Number.isFinite(frameNum) && frameNum !== lastFrame) {
          lastFrame = frameNum;
          captureReviewFrame(st, true);
        }
        // Update UI sparingly to reduce overhead.
        if (guard % 10 === 0) { applyBridgeState(st, true); renderTasAttempt(st); }
        const attemptDone = !st.tasAttemptActive && Number(st.tasAttemptEndFrame) >= 0;
        // Exact space-entry trigger while frame-stepping.
        const alt = Number(st.altitude); const finishH = Number(st.finishHeight ?? st.spaceAltitude ?? st.targetAltitude);
        const relNow2 = (Number.isFinite(Number(st.tasAttemptStartFrame))) ? (Number(st.frame) - Number(st.tasAttemptStartFrame)) : -1;
        if (!attemptDone && Number.isFinite(alt) && Number.isFinite(finishH) && finishH > 100 && alt >= finishH && relNow2 > 30) {
          try { await callBridge('TAS_stopTasAttempt'); } catch (_) {}
          lastBridgeState = Object.assign({}, st, { tasAttemptEndFrame: Number(st.frame), _logicalEndFrame: Number(st.frame), _logicalEndNote: 'space entry (altitude trigger)' });
          captureReviewFrame(lastBridgeState, true);
          applyBridgeState(lastBridgeState, true); renderTasAttempt(lastBridgeState);
          break;
        }
        if (attemptDone) {
          captureReviewFrame(st, true);
          applyBridgeState(st, true); renderTasAttempt(st);
          break;
        }
        if (!st.plannerActive && !st.tasAttemptActive) { idle++; if (idle > 120) break; } else { idle = 0; }
      }
      tasReviewRecording = false;
      stopTasReviewCapture();
      try { await setFrameSync(false); } catch (_) {}
      if (tasReviewPrevSpeed != null) { try { if ($('speedSelect')) $('speedSelect').value = String(tasReviewPrevSpeed); if (player) player.playbackRate = Number(tasReviewPrevSpeed) || 1; } catch (_) {} tasReviewPrevSpeed = null; }
      const endState = lastBridgeState || {};
      const startF = Number(endState.tasAttemptStartFrame);
      const rawEndF = Number(endState.tasAttemptEndFrame);
      const logicalEndF = Number(endState._logicalEndFrame);
      const endF = (Number.isFinite(logicalEndF) && logicalEndF > 0) ? logicalEndF : rawEndF;
      const totalGameFrames = (Number.isFinite(startF) && startF >= 0 && Number.isFinite(endF) && endF >= 0) ? (endF - startF + 1) : null;
      const pos = $('tasReviewPos');
      if (pos && ($('tasReviewImage')?.style.display === 'none' || !$('tasReviewImage')?.style.display)) pos.textContent = `review: ${tasReviewFrames.length} frames recorded`;
      if (totalGameFrames != null) setStatus(`TAS attempt finished. Recorded ${tasReviewFrames.length} exact frames (from rel ${captureFromRel}). Game frame span: ${totalGameFrames}. Click Review TAS Attempt to inspect.`);
      else setStatus(`TAS attempt finished. Recorded ${tasReviewFrames.length} exact frames. Click Review TAS Attempt to inspect.`);
      setTimeout(refreshBridgeState, 100);
      return;
    }

    if (tasAttempt && frameStepRecord) {
      // Exact frame-by-frame capture. Slower, but records every sim frame.
      try { await setFrameSync(true); } catch (_) {}
      await callBridge('TAS_startDayPlanner');
      setStatus('TAS attempt running (frame-step recording, exact)...');
      let lastFrame = NaN;
      let guard = 0;
      let idle = 0;
      while (tasReviewRecording && guard++ < 1000000) {
        try { await callBridgeAsync('TAS_step', 1); } catch (_) { break; }
        const st = await readBridgeState();
        if (!st) { if (idle++ > 200) break; await sleep(10); continue; }
        lastBridgeState = st;
        applyBridgeState(st, true);
        renderTasAttempt(st);
        const frameNum = Number(st.frame);
        if (Number.isFinite(frameNum) && frameNum !== lastFrame) {
          lastFrame = frameNum;
          const fromRel = Math.max(0, parseInt(($('tasCaptureFromRel') && $('tasCaptureFromRel').value) || '0', 10) || 0);
          const relNow = (Number.isFinite(Number(st.tasAttemptStartFrame))) ? (frameNum - Number(st.tasAttemptStartFrame)) : frameNum;
          if (fromRel <= 0 || relNow >= fromRel) captureReviewFrame(st, true);
        }
        // Exact space-entry trigger (ASL): altitude >= finishHeight
        const alt = Number(st.altitude); const finishH = Number(st.finishHeight ?? st.spaceAltitude ?? st.targetAltitude);
        const relNow2 = (Number.isFinite(Number(st.tasAttemptStartFrame))) ? (Number(st.frame) - Number(st.tasAttemptStartFrame)) : -1;
        if (Number.isFinite(alt) && Number.isFinite(finishH) && finishH > 100 && alt >= finishH && relNow2 > 30) {
          try { await callBridge('TAS_stopTasAttempt'); } catch (_) {}
          lastBridgeState = Object.assign({}, st, { tasAttemptEndFrame: Number(st.frame), _logicalEndFrame: Number(st.frame), _logicalEndNote: 'space entry (altitude trigger)' });
          captureReviewFrame(lastBridgeState, true);
          applyBridgeState(lastBridgeState, true); renderTasAttempt(lastBridgeState);
          break;
        }
        const attemptDone = !st.tasAttemptActive && Number(st.tasAttemptEndFrame) >= 0;
        if (attemptDone) {
          const rawEnd = Number(st.tasAttemptEndFrame);
          const startF = Number(st.tasAttemptStartFrame);
          const offset = Math.max(0, parseInt(($('tasEndOffsetFrames') && $('tasEndOffsetFrames').value) || '90', 10) || 0);
          if (Number.isFinite(rawEnd) && Number.isFinite(startF) && (rawEnd - startF) > offset + 30) {
            st._logicalEndFrame = rawEnd - offset;
          }
          captureReviewFrame(st, true);
          break;
        }
        if (!st.plannerActive && !st.tasAttemptActive) { idle++; if (idle > 120) break; } else { idle = 0; }
        if (guard % 100 === 0) await sleep(0);
      }
      tasReviewRecording = false;
      stopTasReviewCapture();
      try { await setFrameSync(false); } catch (_) {}
      if (tasReviewPrevSpeed != null) {
        try { if ($('speedSelect')) $('speedSelect').value = String(tasReviewPrevSpeed); if (player) player.playbackRate = Number(tasReviewPrevSpeed) || 1; } catch (_) {}
        tasReviewPrevSpeed = null;
      }
      const endState = lastBridgeState || {};
      const startF = Number(endState.tasAttemptStartFrame);
      const rawEndF = Number(endState.tasAttemptEndFrame);
      const logicalEndF = Number(endState._logicalEndFrame);
      const endF = (Number.isFinite(logicalEndF) && logicalEndF > 0) ? logicalEndF : rawEndF;
      const totalGameFrames = (Number.isFinite(startF) && startF >= 0 && Number.isFinite(endF) && endF >= 0) ? (endF - startF + 1) : null;
      const pos = $('tasReviewPos');
      if (pos && ($('tasReviewImage')?.style.display === 'none' || !$('tasReviewImage')?.style.display)) pos.textContent = `review: ${tasReviewFrames.length} frames recorded`;
      if (totalGameFrames != null) setStatus(`TAS attempt finished. Recorded ${tasReviewFrames.length}/${totalGameFrames} game frames. Click Review TAS Attempt to inspect.`);
      else setStatus(`TAS attempt finished. Recorded ${tasReviewFrames.length} frames. Click Review TAS Attempt to inspect.`);
      setTimeout(refreshBridgeState, 100);
      return;
    }

    await callBridge('TAS_startDayPlanner');
    setStatus(tasAttempt ? 'TAS attempt running (recording frames at 1x)...' : 'Day planner running');
    setTimeout(refreshBridgeState, 100);
  }

  // -------------------------------------------------------------------------
  // Attempt Batch: run the planner from a fresh START save N times, measure
  // first-cutscene-frame -> exact space-entry time (wall ms + SWF frames) for
  // each attempt, compute average/min/max/range/best, and keep a WebM video
  // recording of the best run only for human verification.
  // -------------------------------------------------------------------------
  function cloneAttemptBatchTimingSnapshot(snap) {
    if (!snap || typeof snap !== 'object') return null;
    try { return JSON.parse(JSON.stringify(snap)); } catch (_) { return null; }
  }
  function capturePlannerTimingSnapshot(spaceRecOverride) {
    try {
      const entries = JSON.parse(JSON.stringify(plannerTiming.entries || []));
      if (!entries.length) return null;
      const cutFrame = plannerTiming.cutsceneAnchorFrame;
      const cutWall = plannerTiming.cutsceneAnchorWall;
      const useCut = cutFrame !== null && cutFrame !== undefined && Number.isFinite(Number(cutFrame));
      const anchorFrame = useCut
        ? Number(cutFrame)
        : (Number.isFinite(Number(plannerTiming.sessionStartFrame)) ? Number(plannerTiming.sessionStartFrame) : (Number.isFinite(Number(entries[0] && entries[0].startFrame)) ? Number(entries[0].startFrame) : 0));
      const anchorWall = (useCut && cutWall !== null && cutWall !== undefined && Number.isFinite(Number(cutWall)))
        ? Number(cutWall)
        : (Number.isFinite(Number(plannerTiming.sessionStartWall)) ? Number(plannerTiming.sessionStartWall) : null);
      const sr = spaceRecOverride || (spaceEntryRecord && spaceEntryRecord.seen ? spaceEntryRecord : null);
      const space = (sr && sr.seen) ? Object.assign({}, sr) : null;
      const recordedWallMs = (space && Number.isFinite(Number(space.relMs))) ? Number(space.relMs) : null;
      return {
        entries,
        anchorFrame,
        anchorKind: useCut ? 'cutscene' : 'planner',
        anchorWall,
        spaceEntry: space,
        cutsceneIntervals: collectSplitCutsceneIntervals(null),
        recordedWallMs,
        capturedWall: performance.now(),
      };
    } catch (_) { return null; }
  }
  function attemptBatchSnapshot() {
    const st = attemptBatchState || {};
    const attempts = Array.isArray(st.attempts)
      ? st.attempts.map(a => Object.assign({}, a,
          a.video ? { video: Object.assign({}, a.video) } : {},
          a.phases ? { phases: Object.assign({}, a.phases) } : {},
          a.phaseOffsets ? { phaseOffsets: Object.assign({}, a.phaseOffsets) } : {},
          a.timing ? { timing: cloneAttemptBatchTimingSnapshot(a.timing) } : {}))
      : [];
    return {
      running: !!attemptBatchRunning,
      stopRequested: !!attemptBatchStopRequested,
      count: Number(st.count || 0),
      currentAttempt: Number(st.currentAttempt || 0),
      slot: Number(st.slot || 0),
      timeoutSec: Number(st.timeoutSec || 0),
      videoFps: Number(st.videoFps || 0),
      startedWall: st.startedWall || 0,
      finishedWall: st.finishedWall || 0,
      aborted: !!st.aborted,
      error: st.error || '',
      attempts,
      summary: st.summary ? Object.assign({}, st.summary) : null,
      report: st.report || '',
      bestVideo: attemptBatchBestVideoUrl ? Object.assign({}, attemptBatchBestVideoMeta, {
        frameTimesMs: Array.isArray(attemptBatchBestVideoMeta && attemptBatchBestVideoMeta.frameTimesMs) ? attemptBatchBestVideoMeta.frameTimesMs.slice() : [],
        url: attemptBatchBestVideoUrl,
      }) : null,
      bestVideoError: st.bestVideoError || '',
      recordVideo: !!st.recordVideo,
    };
  }
  function publishAttemptBatchState() {
    try { window.__tasAttemptBatch = attemptBatchSnapshot(); } catch (_) {}
  }
  function attemptBatchBestVideoFilename() {
    const idx = attemptBatchBestVideoMeta && attemptBatchBestVideoMeta.attemptIndex ? attemptBatchBestVideoMeta.attemptIndex : 1;
    const ts = attemptBatchBestVideoMeta && attemptBatchBestVideoMeta.timestamp ? attemptBatchBestVideoMeta.timestamp : Date.now();
    return 'ltf3-best-attempt-' + idx + '-' + ts + '.webm';
  }
  // Minimal WebM/Matroska block-timestamp reader for MediaRecorder blobs.
  // It returns the exact per-frame timestamps (ms) of video track 1 so the
  // best-run video's frame-advance controls can seek to each recorded frame
  // without guessing a constant FPS (manual capture is variable-frame-rate,
  // one frame per real game frame).
  function parseAttemptBatchWebmFrameTimes(bytes) {
    const out = { frameTimesMs: [], videoFrames: 0 };
    try {
      if (!bytes || !bytes.length) return out;
      const times = [];
      let clusterTime = 0;
      const containers = {
        0x1A45DFA3: 1, 0x18538067: 1, 0x1549A966: 1, 0x1654AE6B: 1, 0xAE: 1,
        0xE0: 1, 0xE1: 1, 0x1F43B675: 1, 0x1C53BB6B: 1, 0x114D9B74: 1,
        0x1254C367: 1, 0xA0: 1,
      };
      function readId(pos) {
        if (pos < 0 || pos >= bytes.length) return null;
        const b = bytes[pos];
        if (!b) return null;
        let len = 1;
        if ((b & 0x80) === 0) {
          if ((b & 0x40) !== 0) len = 2;
          else if ((b & 0x20) !== 0) len = 3;
          else if ((b & 0x10) !== 0) len = 4;
          else return null;
        }
        if (pos + len > bytes.length) return null;
        let id = 0;
        for (let i = 0; i < len; i++) id = id * 256 + bytes[pos + i];
        return { id, len };
      }
      function readSize(pos) {
        if (pos < 0 || pos >= bytes.length) return null;
        const b = bytes[pos];
        if (!b) return null;
        let len = 1;
        let mask = 0x80;
        while (len <= 8 && (b & mask) === 0) { len++; mask >>= 1; }
        if (len > 8 || pos + len > bytes.length) return null;
        let val = b & (mask - 1);
        let allOnes = (val === mask - 1);
        for (let i = 1; i < len; i++) {
          const c = bytes[pos + i];
          val = val * 256 + c;
          if (c !== 0xFF) allOnes = false;
        }
        return { val, len, unknown: allOnes };
      }
      function readUint(dataPos, dataEnd) {
        let v = 0;
        for (let i = dataPos; i < dataEnd && i < dataPos + 8; i++) v = v * 256 + bytes[i];
        return v;
      }
      function pushBlock(dataPos, dataEnd) {
        const tr = readSize(dataPos);
        if (!tr || dataPos + tr.len > dataEnd) return;
        if (tr.val !== 1) return; // video track
        const tcPos = dataPos + tr.len;
        if (tcPos + 2 > dataEnd) return;
        let tc = (bytes[tcPos] << 8) | bytes[tcPos + 1];
        if (tc > 32767) tc -= 65536;
        const t = clusterTime + tc;
        times.push(t < 0 ? 0 : t);
      }
      function parseRange(start, end, depth) {
        if (depth > 8) return;
        if (end > bytes.length) end = bytes.length;
        let pos = start;
        while (pos + 2 <= end) {
          const idv = readId(pos);
          if (!idv) break;
          const szv = readSize(pos + idv.len);
          if (!szv) break;
          const dataPos = pos + idv.len + szv.len;
          if (dataPos > end) break;
          let dataEnd = szv.unknown ? end : Math.min(bytes.length, dataPos + szv.val);
          if (dataEnd > end) dataEnd = end;
          const id = idv.id;
          if (id === 0xE7) {
            clusterTime = readUint(dataPos, dataEnd);
          } else if (id === 0xA3 || id === 0xA1) {
            pushBlock(dataPos, dataEnd);
          } else if (id === 0x18538067 && szv.unknown) {
            parseRange(dataPos, end, depth + 1);
          } else if (id === 0x1F43B675 && szv.unknown) {
            // MediaRecorder writes unknown-size Clusters and may append
            // further unknown-size Clusters as the recording grows (usually
            // after ~101 blocks). Scan this cluster's children until the next
            // top-level element, then CONTINUE at that element so later
            // clusters are parsed too. Stopping after the first cluster used
            // to report only 101 video frames.
            let p = dataPos;
            while (p + 2 <= end) {
              const nidv = readId(p);
              if (!nidv) { p = end; break; }
              const nid = nidv.id;
              if (nid === 0x1F43B675 || nid === 0x1C53BB6B || nid === 0x1254C367 ||
                  nid === 0x114D9B74 || nid === 0x1549A966 || nid === 0x1654AE6B || nid === 0x18538067) break;
              const nszv = readSize(p + nidv.len);
              if (!nszv) { p = end; break; }
              const ndata = p + nidv.len + nszv.len;
              if (ndata > end) { p = end; break; }
              const nend = nszv.unknown ? end : Math.min(end, ndata + nszv.val);
              if (nid === 0xE7) {
                clusterTime = readUint(ndata, nend);
              } else if (nid === 0xA3 || nid === 0xA1) {
                pushBlock(ndata, nend);
              } else if (nid === 0xA0) {
                parseRange(ndata, nend, depth + 1);
              }
              if (nszv.unknown) { p = end; break; }
              p = ndata + nszv.val;
            }
            if (p >= end) break;
            if (p <= pos) { pos = end; break; }
            pos = p;
            continue;
          } else if (containers[id]) {
            if (!szv.unknown) {
              parseRange(dataPos, dataEnd, depth + 1);
            }
          }
          if (szv.unknown) break;
          pos = dataPos + szv.val;
        }
      }
      parseRange(0, bytes.length, 0);
      times.sort((a, b) => a - b);
      out.frameTimesMs = times;
      out.videoFrames = times.length;
    } catch (_) {}
    return out;
  }
  function attemptBatchVideoFrameCount() {
    const t = attemptBatchBestVideoFrameTimes;
    if (Array.isArray(t) && t.length) return t.length;
    const m = attemptBatchBestVideoMeta;
    const vf = Number(m && m.videoFrames);
    return Number.isFinite(vf) && vf > 0 ? Math.floor(vf) : 0;
  }
  function attemptBatchVideoIndexAtMs(ms) {
    const t = attemptBatchBestVideoFrameTimes;
    if (!Array.isArray(t) || !t.length) return -1;
    const target = Number(ms);
    if (!Number.isFinite(target) || target <= 0) return 0;
    let lo = 0, hi = t.length - 1, ans = 0;
    while (lo <= hi) {
      const mid = (lo + hi) >> 1;
      if (t[mid] <= target + 0.5) { ans = mid; lo = mid + 1; } else hi = mid - 1;
    }
    return ans;
  }
  function attemptBatchVideoSeekTargetMs(idx) {
    const t = attemptBatchBestVideoFrameTimes;
    if (!Array.isArray(t) || !t.length) return 0;
    const i = Math.max(0, Math.min(t.length - 1, idx));
    if (i < t.length - 1) {
      const a = Number(t[i]) || 0;
      const b = Number(t[i + 1]) || (a + 1);
      return Math.max(0, a + Math.max(0.5, (b - a) * 0.5));
    }
    // Last frame: stay just after its timestamp; the last block persists to end.
    const a = Number(t[i]) || 0;
    return a + 1;
  }
  function renderAttemptBatchVideoFrameControls() {
    try {
      const row = $('batchVideoFrameControls');
      if (!row) return;
      const hasVideo = !!attemptBatchBestVideoUrl;
      row.style.display = hasVideo ? 'flex' : 'none';
      const prev = $('btnBatchVideoPrevFrame');
      const next = $('btnBatchVideoNextFrame');
      const status = $('batchVideoFrameStatus');
      const meta = attemptBatchBestVideoMeta || {};
      const times = attemptBatchBestVideoFrameTimes;
      const hasTimeline = Array.isArray(times) && times.length > 0;
      const v = $('batchBestVideo');
      const curMs = v ? Math.max(0, (Number(v.currentTime) || 0) * 1000) : 0;
      const fps = Number(meta.fps) || Number(meta.requestedFps) || 1;
      const idx = hasVideo ? (hasTimeline ? attemptBatchVideoIndexAtMs(curMs) : Math.max(0, Math.floor(curMs * fps / 1000 + 1e-9))) : -1;
      const count = hasTimeline ? times.length : (Number(meta.videoFrames) || 0);
      if (prev) prev.disabled = !hasVideo || idx <= 0;
      if (next) next.disabled = !hasVideo || (count > 0 ? idx >= count - 1 : false);
      if (status) {
        if (!hasVideo) {
          status.textContent = 'frame -/-';
        } else {
          let txt = 'frame ' + (idx + 1) + '/' + (count > 0 ? count : '?') + ' | t=' + (curMs / 1000).toFixed(3) + 's';
          if (hasTimeline) {
            txt += ' | ' + times.length + ' video frames';
            if (meta.captureMode === 'game-frame') {
              txt += ' (every real game frame 1:1; ' + (Number(meta.capturedGameFrames) || 0) + ' game frames captured)';
            } else if (meta.captureMode === 'native-window') {
              txt += ' (native Steam Ruffle window capture; ' + (Number(meta.capturedGameFrames) || 0) + ' frames captured)';
            } else {
              txt += ' (fixed ' + (Number(meta.requestedFps) || 0) + ' fps fallback)';
            }
            if (Number(meta.fps) > 0) txt += ', ' + meta.fps + ' fps avg';
          } else if (Number(meta.fps) > 0) {
            txt += ' | ' + meta.fps + ' fps';
          }
          status.textContent = txt;
        }
      }
    } catch (_) {}
  }
  function attemptBatchWaitVideoSeek(v) {
    return new Promise(resolve => {
      if (!v) { resolve(); return; }
      let done = false;
      const finish = () => {
        if (done) return;
        done = true;
        try { v.removeEventListener('seeked', finish); } catch (_) {}
        resolve();
      };
      try { v.addEventListener('seeked', finish); } catch (_) {}
      setTimeout(finish, 500);
    });
  }
  async function stepAttemptBatchVideoFrame(delta) {
    const v = $('batchBestVideo');
    if (!v || !attemptBatchBestVideoUrl) {
      setStatus('No best-run video available for frame advance.');
      return { ok: false, msg: 'no best-run video available', frameIndex: -1, frameCount: 0 };
    }
    const step = delta < 0 ? -1 : 1;
    try { v.pause(); } catch (_) {}
    const times = attemptBatchBestVideoFrameTimes;
    const meta = attemptBatchBestVideoMeta || {};
    if (Array.isArray(times) && times.length > 0) {
      const curMs = Math.max(0, (Number(v.currentTime) || 0) * 1000);
      const idx = attemptBatchVideoIndexAtMs(curMs);
      const nextIdx = Math.max(0, Math.min(times.length - 1, idx + step));
      if (nextIdx === idx) {
        renderAttemptBatchVideoFrameControls();
        return {
          ok: true,
          atEnd: step > 0 && idx >= times.length - 1,
          atStart: step < 0 && idx <= 0,
          frameIndex: idx,
          frameCount: times.length,
          frameMs: Number(times[idx]) || 0,
          currentTime: Number(v.currentTime) || 0,
          captureMode: meta.captureMode || '',
        };
      }
      const targetMs = attemptBatchVideoSeekTargetMs(nextIdx);
      const seekP = attemptBatchWaitVideoSeek(v);
      try { v.currentTime = Math.max(0, targetMs / 1000); } catch (_) {}
      await seekP;
      const actualMs = Math.max(0, (Number(v.currentTime) || 0) * 1000);
      const actualIdx = attemptBatchVideoIndexAtMs(actualMs);
      renderAttemptBatchVideoFrameControls();
      return {
        ok: true,
        frameIndex: actualIdx,
        frameCount: times.length,
        targetFrameIndex: nextIdx,
        frameMs: Number(times[actualIdx]) || 0,
        targetMs,
        currentTime: Number(v.currentTime) || 0,
        captureMode: meta.captureMode || '',
      };
    }
    // Fallback for videos without a parsed frame timeline (or non-WebM):
    // step by the reported average/nominal FPS and let seeked update status.
    const fps = Math.max(1, Number(meta.fps) || Number(meta.requestedFps) || 65);
    let dur = NaN;
    try { if (Number.isFinite(v.duration) && v.duration > 0) dur = v.duration; } catch (_) {}
    let t = (Number(v.currentTime) || 0) + step / fps;
    if (t < 0) t = 0;
    if (Number.isFinite(dur) && t > dur) t = dur;
    const seekP = attemptBatchWaitVideoSeek(v);
    try { v.currentTime = t; } catch (_) {}
    await seekP;
    renderAttemptBatchVideoFrameControls();
    return {
      ok: true,
      fallback: true,
      frameIndex: attemptBatchVideoIndexAtMs((Number(v.currentTime) || 0) * 1000),
      frameCount: 0,
      targetMs: t * 1000,
      currentTime: Number(v.currentTime) || 0,
      captureMode: meta.captureMode || '',
    };
  }
  function clearAttemptBatchBestVideoUi() {
    if (attemptBatchBestVideoUrl) { try { URL.revokeObjectURL(attemptBatchBestVideoUrl); } catch (_) {} }
    attemptBatchBestVideoUrl = '';
    attemptBatchBestVideoBlob = null;
    attemptBatchBestVideoMeta = null;
    attemptBatchBestVideoFrameTimes = [];
    attemptBatchBestVideoSeekSeq++;
    const v = $('batchBestVideo');
    if (v) {
      try { v.pause(); } catch (_) {}
      v.removeAttribute('src');
      v.style.display = 'none';
      delete v.dataset.attemptIndex;
      try { v.load(); } catch (_) {}
    }
    const dl = $('btnBatchDownloadBest');
    if (dl) dl.disabled = true;
    const meta = $('batchBestMeta');
    if (meta) meta.textContent = 'best run: none';
    renderAttemptBatchVideoFrameControls();
  }
  function setAttemptBatchBestVideo(videoInfo, attempt) {
    if (attemptBatchBestVideoUrl) { try { URL.revokeObjectURL(attemptBatchBestVideoUrl); } catch (_) {} }
    attemptBatchBestVideoUrl = '';
    attemptBatchBestVideoBlob = null;
    attemptBatchBestVideoMeta = null;
    attemptBatchBestVideoFrameTimes = [];
    attemptBatchBestVideoSeekSeq++;
    if (videoInfo && videoInfo.blob && videoInfo.bytes > 0) {
      attemptBatchBestVideoBlob = videoInfo.blob;
      attemptBatchBestVideoUrl = URL.createObjectURL(videoInfo.blob);
      const times = Array.isArray(videoInfo.frameTimesMs) ? videoInfo.frameTimesMs.slice() : [];
      attemptBatchBestVideoFrameTimes = times;
      attemptBatchBestVideoMeta = {
        attemptIndex: attempt.index,
        mime: videoInfo.mime || videoInfo.blob.type || 'video/webm',
        bytes: videoInfo.bytes,
        durationMs: Number(videoInfo.durationMs) || 0,
        fps: Number(videoInfo.fps) || 0,
        captureMode: videoInfo.captureMode || 'fixed-fps',
        requestedFps: Number(videoInfo.requestedFps) || 0,
        videoFrames: Number(videoInfo.videoFrames) || times.length || 0,
        capturedGameFrames: Number(videoInfo.capturedGameFrames) || 0,
        droppedFrames: Number(videoInfo.droppedFrames) || 0,
        firstGameFrame: Number.isFinite(Number(videoInfo.firstGameFrame)) ? Number(videoInfo.firstGameFrame) : null,
        lastGameFrame: Number.isFinite(Number(videoInfo.lastGameFrame)) ? Number(videoInfo.lastGameFrame) : null,
        requestTimesMs: Array.isArray(videoInfo.requestTimesMs) ? videoInfo.requestTimesMs.slice() : [],
        frameSpanMs: Number(videoInfo.frameSpanMs) || 0,
        frameTimesMs: times,
        tasOverlay: !!videoInfo.tasOverlay,
        timestamp: attempt.timestamp || Date.now(),
        url: attemptBatchBestVideoUrl,
        filename: '',
      };
      attemptBatchBestVideoMeta.filename = attemptBatchBestVideoFilename();
    }
    const v = $('batchBestVideo');
    if (v) {
      if (attemptBatchBestVideoUrl) {
        v.src = attemptBatchBestVideoUrl;
        v.style.display = 'block';
        v.dataset.attemptIndex = String(attempt.index);
        try { v.load(); } catch (_) {}
      } else {
        try { v.pause(); } catch (_) {}
        v.removeAttribute('src');
        v.style.display = 'none';
        delete v.dataset.attemptIndex;
        try { v.load(); } catch (_) {}
      }
    }
    const dl = $('btnBatchDownloadBest');
    if (dl) dl.disabled = !attemptBatchBestVideoUrl;
    const meta = $('batchBestMeta');
    if (meta) {
      const msTxt = Number.isFinite(attempt.ms) ? (attempt.ms.toFixed(1) + ' ms') : 'no time';
      const frTxt = Number.isFinite(attempt.frames) ? (attempt.frames + ' frames') : 'frames ?';
      if (attemptBatchBestVideoMeta) {
        const bv = attemptBatchBestVideoMeta;
        const capTxt = bv.captureMode === 'game-frame'
          ? ('game-frame 1:1 (' + bv.videoFrames + ' video frames, ' + bv.capturedGameFrames + ' game frames captured)')
          : (bv.captureMode === 'native-window'
            ? ('native window capture (' + bv.videoFrames + ' video frames, ' + bv.capturedGameFrames + ' frames captured)')
            : ('fixed-fps fallback (' + bv.requestedFps + ' fps requested, ' + bv.videoFrames + ' video frames)'));
        meta.textContent = 'best run: #' + attempt.index + ' - ' + msTxt + ' (' + frTxt + ') | video kept: ' + bv.bytes + ' bytes ' + bv.mime + ' (@' + (bv.fps || 0) + 'fps, ' + capTxt + ', ' + Math.round(bv.durationMs) + ' ms recorded)';
      } else {
        meta.textContent = 'best run: #' + attempt.index + ' - ' + msTxt + ' (' + frTxt + ') | video not recorded';
      }
    }
    renderAttemptBatchVideoFrameControls();
  }
  function attemptBatchEnsureUi() {
    const countEl = $('batchCount');
    const timeoutEl = $('batchTimeoutSec');
    const videoEl = $('batchRecordVideo');
    const fpsEl = $('batchVideoFps');
    const count = Math.max(1, Math.min(999, Math.floor(Number(countEl && countEl.value) || 1)));
    const timeoutSec = Math.max(5, Math.min(3600, Number(timeoutEl && timeoutEl.value) || 300));
    const videoFps = Math.max(5, Math.min(240, Math.floor(Number(fpsEl && fpsEl.value) || 65)));
    return { count, timeoutSec, recordVideo: videoEl ? !!videoEl.checked : true, videoFps };
  }
  function getRuffleCanvasForBatch() {
    try {
      const p = document.querySelector('ruffle-player');
      const sr = p && p.shadowRoot;
      return (sr && sr.querySelector('canvas')) || null;
    } catch (_) { return null; }
  }
  async function startNativeAttemptBatchRecorder(fps) {
    let ac = null;
    let reader = null;
    let stream = null;
    let track = null;
    let rec = null;
    let active = false;
    let wakeDraw = null;
    try {
      if (!window.MediaRecorder) return { ok: false, msg: 'MediaRecorder unavailable' };
      const capFps = Math.max(5, Math.min(120, Math.round(Number(fps) || 65)));
      // Bring the native game window forward so the capture helper can use
      // the fast foreground StretchBlt path.
      try { await nativeFocusGame(); } catch (_) {}
      ac = new AbortController();
      let resp = null;
      try {
        resp = await fetch('/api/native/record/stream?cid=' + encodeURIComponent(tasCid) + '&fps=' + capFps, { cache: 'no-store', signal: ac.signal });
      } catch (e) { return { ok: false, msg: 'native capture stream failed: ' + String((e && e.message) || e) }; }
      if (!resp || !resp.ok || !resp.body) {
        let detail = '';
        try { detail = await resp.text(); } catch (_) {}
        try { ac.abort(); } catch (_) {}
        return { ok: false, msg: 'native capture stream unavailable (HTTP ' + (resp ? resp.status : '?') + (detail ? ': ' + detail.slice(0, 180) : '') + ')' };
      }
      reader = resp.body.getReader();
      let buf = new Uint8Array(0);
      const concatU8 = (a, b) => {
        if (!a || !a.length) return b;
        if (!b || !b.length) return a;
        const out = new Uint8Array(a.length + b.length);
        out.set(a, 0); out.set(b, a.length);
        return out;
      };
      const readPacket = async () => {
        while (true) {
          if (buf.length >= 8) {
            const dv = new DataView(buf.buffer, buf.byteOffset, 8);
            const len = dv.getUint32(0, true);
            const ts = dv.getUint32(4, true);
            if (buf.length >= 8 + len) {
              const jpg = buf.slice(8, 8 + len);
              buf = buf.slice(8 + len);
              return { jpg, ts };
            }
          }
          const r = await reader.read();
          if (r.done) return null;
          if (r.value && r.value.length) buf = concatU8(buf, r.value);
        }
      };
      const decodeJpeg = async (jpg) => {
        const blob = new Blob([jpg], { type: 'image/jpeg' });
        if (typeof createImageBitmap === 'function') {
          try { return await createImageBitmap(blob); } catch (_) {}
        }
        return await new Promise((resolve, reject) => {
          const url = URL.createObjectURL(blob);
          const im = new Image();
          im.onload = () => { try { URL.revokeObjectURL(url); } catch (_) {} resolve(im); };
          im.onerror = () => { try { URL.revokeObjectURL(url); } catch (_) {} reject(new Error('JPEG decode failed')); };
          im.src = url;
        });
      };
      const first = await Promise.race([
        readPacket(),
        new Promise((resolve) => setTimeout(() => resolve(null), 8000)),
      ]);
      if (!first) {
        try { ac.abort(); } catch (_) {}
        try { reader.cancel().catch(() => {}); } catch (_) {}
        return { ok: false, msg: 'native capture produced no frames (game window not found or not foreground)' };
      }
      // Map the helper's capture clock (packet elapsedMs) to page performance.now.
      // Each packet is stamped with its capture moment, not its later decode/
      // paint moment, so the burned-in TAS timer matches the captured image.
      const streamPerfOrigin = performance.now() - (Number.isFinite(Number(first.ts)) ? Number(first.ts) : 0);
      const firstCapturePerf = streamPerfOrigin + (Number.isFinite(Number(first.ts)) ? Number(first.ts) : 0);
      let firstBitmap = null;
      try { firstBitmap = await decodeJpeg(first.jpg); }
      catch (e) {
        try { ac.abort(); } catch (_) {}
        return { ok: false, msg: 'native capture first frame decode failed: ' + String((e && e.message) || e) };
      }
      const c = document.createElement('canvas');
      c.width = firstBitmap.width || 960;
      c.height = firstBitmap.height || 540;
      const ctx = c.getContext('2d', { alpha: false });
      if (!ctx) {
        try { ac.abort(); } catch (_) {}
        try { if (firstBitmap && firstBitmap.close) firstBitmap.close(); } catch (_) {}
        return { ok: false, msg: 'native capture canvas unavailable' };
      }
      const overlayRequested = !!(showTasOverlayEl && showTasOverlayEl.checked);
      const overlayScale = Math.max(0.5, c.width / 960);
      const paintFrame = (bm, capturePerf) => {
        try { ctx.drawImage(bm, 0, 0, c.width, c.height); } catch (_) {}
        if (overlayRequested) {
          try {
            const cp = Number.isFinite(Number(capturePerf)) ? Number(capturePerf) : performance.now();
            const capFrame = nativeFrameAtPerf(cp);
            const v = tasOverlayTimerValues(cp, capFrame === null ? undefined : capFrame, true);
            if (v && v.active) drawTasOverlayOnCanvas(ctx, c.width, c.height, v, overlayScale);
          } catch (_) {}
        }
        try { if (bm && typeof bm.close === 'function') bm.close(); } catch (_) {}
      };
      paintFrame(firstBitmap, firstCapturePerf);
      firstBitmap = null;
      try {
        stream = c.captureStream(0);
        track = stream.getVideoTracks()[0];
        if (!track || typeof track.requestFrame !== 'function') throw new Error('requestFrame unavailable');
      } catch (e) {
        try { if (stream) stream.getTracks().forEach(t => t.stop()); } catch (_) {}
        try { ac.abort(); } catch (_) {}
        return { ok: false, msg: 'native capture canvas stream failed: ' + String((e && e.message) || e) };
      }
      let mime = '';
      const candidates = ['video/webm;codecs=vp8', 'video/webm;codecs=vp9', 'video/webm', 'video/mp4'];
      try {
        if (typeof MediaRecorder.isTypeSupported === 'function') {
          for (const m of candidates) { if (MediaRecorder.isTypeSupported(m)) { mime = m; break; } }
        }
      } catch (_) {}
      try {
        if (mime) {
          try { rec = new MediaRecorder(stream, { mimeType: mime, videoBitsPerSecond: 1200000 }); }
          catch (_eBitrate) { rec = new MediaRecorder(stream, { mimeType: mime }); }
        } else {
          rec = new MediaRecorder(stream);
        }
      } catch (e) {
        try { stream.getTracks().forEach(t => t.stop()); } catch (_) {}
        try { ac.abort(); } catch (_) {}
        return { ok: false, msg: 'MediaRecorder construction failed: ' + String((e && e.message) || e) };
      }
      const chunks = [];
      const requestTimesMs = [];
      let framesDrawn = 0;
      let droppedFrames = 0;
      const startWall = performance.now();
      const firstGameFrame = csStats.frame;
      let lastGameFrame = firstGameFrame;
      const stopped = new Promise((resolve) => {
        let done = false;
        const finish = () => { if (done) return; done = true; resolve(); };
        rec.onstop = finish;
        rec.onerror = finish;
      });
      rec.ondataavailable = (e) => { try { if (e && e.data && e.data.size) chunks.push(e.data); } catch (_) {} };
      try { rec.start(1000); }
      catch (e) {
        try { stream.getTracks().forEach(t => t.stop()); } catch (_) {}
        try { ac.abort(); } catch (_) {}
        return { ok: false, msg: 'MediaRecorder start failed: ' + String((e && e.message) || e) };
      }
      active = true;
      try { track.requestFrame(); } catch (_) {}
      framesDrawn++;
      requestTimesMs.push(0);
      const pending = [];
      let readEnded = false;
      const notifyDraw = () => { const w = wakeDraw; if (w) { wakeDraw = null; try { w(); } catch (_) {} } };
      (async () => {
        while (active) {
          let p = null;
          try { p = await readPacket(); } catch (_) { break; }
          if (!p) break;
          p.capturePerf = streamPerfOrigin + (Number.isFinite(Number(p.ts)) ? Number(p.ts) : 0);
          pending.push(p);
          if (pending.length > 3) { pending.shift(); droppedFrames++; }
          notifyDraw();
        }
        readEnded = true;
        notifyDraw();
      })();
      (async () => {
        while (active) {
          if (!pending.length) {
            if (readEnded) break;
            await new Promise((resolve) => {
              wakeDraw = resolve;
              setTimeout(() => { if (wakeDraw === resolve) { wakeDraw = null; resolve(); } }, 50);
            });
            continue;
          }
          const p = pending.shift();
          let bm = null;
          try { bm = await decodeJpeg(p.jpg); } catch (_) { continue; }
          if (!active) { try { if (bm && bm.close) bm.close(); } catch (_) {} break; }
          paintFrame(bm, p.capturePerf);
          try { track.requestFrame(); } catch (_) {}
          framesDrawn++;
          lastGameFrame = csStats.frame;
          requestTimesMs.push(Math.round((performance.now() - startWall) * 100) / 100);
        }
      })();
      const stopStream = () => {
        active = false;
        notifyDraw();
        try { ac.abort(); } catch (_) {}
        try { reader.cancel().catch(() => {}); } catch (_) {}
      };
      const stop = async () => {
        stopStream();
        await new Promise(resolve => setTimeout(resolve, 150));
        try { if (rec.state !== 'inactive') rec.stop(); } catch (_) {}
        await stopped;
        try { track.stop(); } catch (_) {}
        try { stream.getTracks().forEach(t => t.stop()); } catch (_) {}
        const durationMs = Math.max(0, performance.now() - startWall);
        let blob = null;
        try { blob = new Blob(chunks, { type: rec.mimeType || mime || 'video/webm' }); } catch (_) { blob = null; }
        let frameTimesMs = [];
        let videoFrames = 0;
        if (blob && blob.size > 0) {
          try {
            const ab = await blob.arrayBuffer();
            const parsed = parseAttemptBatchWebmFrameTimes(new Uint8Array(ab));
            frameTimesMs = parsed.frameTimesMs || [];
            videoFrames = parsed.videoFrames || 0;
          } catch (_) {}
        }
        const frameSpanMs = frameTimesMs.length > 1 ? (frameTimesMs[frameTimesMs.length - 1] - frameTimesMs[0]) : 0;
        let outFps = capFps;
        if (frameSpanMs > 0 && videoFrames > 1) outFps = Math.round(((videoFrames - 1) / (frameSpanMs / 1000)) * 10) / 10;
        else if (framesDrawn > 0 && durationMs > 0) outFps = Math.round((framesDrawn / (durationMs / 1000)) * 10) / 10;
        const out = {
          ok: !!(blob && blob.size > 0),
          blob,
          mime: (blob && blob.type) || rec.mimeType || mime || 'video/webm',
          bytes: blob ? blob.size : 0,
          durationMs,
          fps: outFps,
          captureMode: 'native-window',
          requestedFps: capFps,
          videoFrames,
          capturedGameFrames: framesDrawn,
          droppedFrames,
          firstGameFrame,
          lastGameFrame,
          requestTimesMs,
          frameTimesMs,
          frameSpanMs,
          tasOverlay: !!overlayRequested,
          msg: blob && blob.size > 0 ? '' : 'native capture video blob empty',
        };
        chunks.length = 0;
        return out;
      };
      const discard = async () => {
        stopStream();
        try { if (rec.state !== 'inactive') rec.stop(); } catch (_) {}
        await stopped;
        try { track.stop(); } catch (_) {}
        try { stream.getTracks().forEach(t => t.stop()); } catch (_) {}
        chunks.length = 0;
      };
      return { ok: true, fps: capFps, captureMode: 'native-window', requestedFps: capFps, stop, discard };
    } catch (e) {
      try { if (active && ac) ac.abort(); } catch (_) {}
      try { if (reader) reader.cancel().catch(() => {}); } catch (_) {}
      try { if (stream) stream.getTracks().forEach(t => t.stop()); } catch (_) {}
      return { ok: false, msg: String((e && e.message) || e) };
    }
  }
  async function startAttemptBatchRecorder(fps) {
    try {
      if (nativeMode) return await startNativeAttemptBatchRecorder(fps);
      if (!window.MediaRecorder) return { ok: false, msg: 'MediaRecorder unavailable' };
      const c = getRuffleCanvasForBatch();
      if (!c) return { ok: false, msg: 'Ruffle canvas not found' };
      if (typeof c.captureStream !== 'function') return { ok: false, msg: 'canvas.captureStream unavailable' };
      const capFps = Math.max(5, Math.min(240, Math.round(Number(fps) || 65)));
      // When "Show TAS timer overlay" is checked, record from an offscreen
      // composite canvas that draws the Ruffle canvas plus the same overlay
      // (frame count + elapsed time since the first cutscene frame) each game
      // frame. When unchecked, record the Ruffle canvas directly as before.
      let overlayRequested = !!(showTasOverlayEl && showTasOverlayEl.checked);
      let sourceCanvas = c;
      let recOverlayCanvas = null;
      let recOverlayCtx = null;
      let recOverlayScale = 1;
      if (overlayRequested) {
        try {
          const rc = document.createElement('canvas');
          rc.width = c.width || 960;
          rc.height = c.height || 600;
          const octx = rc.getContext('2d', { alpha: false });
          if (octx) {
            const rect = (typeof c.getBoundingClientRect === 'function') ? c.getBoundingClientRect() : null;
            const scale = (rect && rect.width > 0 && c.width > 0) ? (c.width / rect.width) : 1;
            recOverlayCanvas = rc;
            recOverlayCtx = octx;
            recOverlayScale = (Number.isFinite(scale) && scale > 0.25 && scale < 8) ? scale : 1;
            sourceCanvas = rc;
          } else {
            overlayRequested = false;
          }
        } catch (_) {
          overlayRequested = false;
          recOverlayCanvas = null;
          recOverlayCtx = null;
          sourceCanvas = c;
        }
      }
      let stream = null;
      let track = null;
      let captureMode = 'fixed-fps';
      try {
        // Preferred: manual per-frame capture. captureStream(0) +
        // track.requestFrame() once per accepted SWF game frame records every
        // real game frame 1:1 regardless of browser/display fps. captureStream
        // with a numeric FPS samples the canvas and can drop frames when the
        // game renders faster than the selected FPS.
        stream = sourceCanvas.captureStream(0);
        track = stream.getVideoTracks()[0];
        if (!track || typeof track.requestFrame !== 'function') throw new Error('requestFrame unavailable');
        captureMode = 'game-frame';
      } catch (_eManual) {
        try { if (stream) stream.getTracks().forEach(t => t.stop()); } catch (_) {}
        stream = null;
        track = null;
        try { stream = sourceCanvas.captureStream(capFps); } catch (e2) { return { ok: false, msg: 'captureStream failed: ' + ((e2 && e2.message) || e2) }; }
        captureMode = 'fixed-fps';
      }
      let mime = '';
      const candidates = ['video/webm;codecs=vp8', 'video/webm;codecs=vp9', 'video/webm', 'video/mp4'];
      try {
        if (typeof MediaRecorder.isTypeSupported === 'function') {
          for (const m of candidates) { if (MediaRecorder.isTypeSupported(m)) { mime = m; break; } }
        }
      } catch (_) {}
      let rec = null;
      try {
        if (mime) {
          try { rec = new MediaRecorder(stream, { mimeType: mime, videoBitsPerSecond: 1200000 }); }
          catch (_eBitrate) { rec = new MediaRecorder(stream, { mimeType: mime }); }
        } else {
          rec = new MediaRecorder(stream);
        }
      } catch (e) { try { stream.getTracks().forEach(t => t.stop()); } catch (_) {} return { ok: false, msg: 'MediaRecorder construction failed: ' + ((e && e.message) || e) }; }
      const chunks = [];
      const startWall = performance.now();
      let active = false;
      let requestedGameFrames = 0;
      let firstGameFrame = null;
      let lastGameFrame = null;
      let requestTimesMs = [];
      let hookFn = null;
      let overlayRaf = 0;
      const drawRecordingCanvas = (liveTimer) => {
        if (!overlayRequested || !recOverlayCtx || !recOverlayCanvas) return;
        try {
          const rw = recOverlayCanvas.width || c.width || 960;
          const rh = recOverlayCanvas.height || c.height || 600;
          if (c.width && c.height && (rw !== c.width || rh !== c.height)) {
            recOverlayCanvas.width = c.width;
            recOverlayCanvas.height = c.height;
          }
          recOverlayCtx.drawImage(c, 0, 0, recOverlayCanvas.width, recOverlayCanvas.height);
          if (showTasOverlayEl && showTasOverlayEl.checked) {
            const v = (!liveTimer && tasOverlayLastState && tasOverlayLastState.frameStamp === csStats.frame)
              ? tasOverlayLastState
              : tasOverlayTimerValues(performance.now());
            if (v && v.active) drawTasOverlayOnCanvas(recOverlayCtx, recOverlayCanvas.width, recOverlayCanvas.height, v, recOverlayScale);
          }
        } catch (_) {}
      };
      const unregisterCapture = () => {
        active = false;
        if (overlayRaf) { try { cancelAnimationFrame(overlayRaf); } catch (_) {} overlayRaf = 0; }
        if (hookFn && attemptBatchFrameCaptureHook === hookFn) attemptBatchFrameCaptureHook = null;
        hookFn = null;
      };
      const captureFrameNow = () => {
        if (!active || captureMode !== 'game-frame' || !track) return;
        try {
          if (overlayRequested) drawRecordingCanvas(false);
          const rel = Math.round((performance.now() - startWall) * 100) / 100;
          track.requestFrame();
          requestTimesMs.push(rel);
          requestedGameFrames++;
          if (firstGameFrame === null) firstGameFrame = csStats.frame;
          lastGameFrame = csStats.frame;
        } catch (_) {}
      };
      const scheduleGameFrameCapture = () => {
        if (!active || captureMode !== 'game-frame') return;
        // Run after the current SWF/Ruffle tick finishes painting the canvas.
        try { queueMicrotask(captureFrameNow); } catch (_) { captureFrameNow(); }
      };
      rec.ondataavailable = (e) => { try { if (e && e.data && e.data.size) chunks.push(e.data); } catch (_) {} };
      let stopResolve = null;
      const stopped = new Promise((resolve) => { stopResolve = resolve; });
      let stopDone = false;
      const finishStop = () => {
        if (stopDone) return; stopDone = true;
        if (stopResolve) stopResolve();
      };
      rec.onstop = finishStop;
      rec.onerror = finishStop;
      try { rec.start(1000); } catch (e) { try { stream.getTracks().forEach(t => t.stop()); } catch (_) {} return { ok: false, msg: 'MediaRecorder start failed: ' + ((e && e.message) || e) }; }
      active = true;
      if (captureMode === 'game-frame') {
        hookFn = scheduleGameFrameCapture;
        attemptBatchFrameCaptureHook = hookFn;
      } else if (overlayRequested) {
        const overlayStep = () => {
          if (!active) return;
          drawRecordingCanvas(true);
          try { overlayRaf = requestAnimationFrame(overlayStep); } catch (_) { overlayRaf = 0; }
        };
        try { overlayRaf = requestAnimationFrame(overlayStep); } catch (_) { drawRecordingCanvas(true); }
      }
      const stopTracks = () => { try { stream.getTracks().forEach(t => t.stop()); } catch (_) {} };
      return {
        ok: true,
        fps: capFps,
        captureMode,
        requestedFps: capFps,
        stop: async () => {
          unregisterCapture();
          // requestFrame() is processed asynchronously by Chromium's canvas
          // capture pipeline. Give MediaRecorder a short flush window before
          // stop() so the last queued real game frames are encoded into the
          // WebM instead of being dropped at stop time.
          await new Promise(resolve => setTimeout(resolve, 150));
          try { if (rec.state !== 'inactive') rec.stop(); } catch (_) {}
          await stopped;
          stopTracks();
          const durationMs = Math.max(0, performance.now() - startWall);
          let blob = null;
          try { blob = new Blob(chunks, { type: rec.mimeType || mime || 'video/webm' }); } catch (_) { blob = null; }
          let frameTimesMs = [];
          let videoFrames = 0;
          if (blob && blob.size > 0) {
            try {
              const ab = await blob.arrayBuffer();
              const parsed = parseAttemptBatchWebmFrameTimes(new Uint8Array(ab));
              frameTimesMs = parsed.frameTimesMs || [];
              videoFrames = parsed.videoFrames || 0;
            } catch (_) {}
          }
          const frameSpanMs = frameTimesMs.length > 1 ? (frameTimesMs[frameTimesMs.length - 1] - frameTimesMs[0]) : 0;
          let fps = capFps;
          if (frameSpanMs > 0 && videoFrames > 1) {
            fps = Math.round(((videoFrames - 1) / (frameSpanMs / 1000)) * 10) / 10;
          } else if (captureMode === 'game-frame' && requestedGameFrames > 0 && durationMs > 0) {
            fps = Math.round((requestedGameFrames / (durationMs / 1000)) * 10) / 10;
          }
          const out = {
            ok: !!(blob && blob.size > 0),
            blob,
            mime: (blob && blob.type) || rec.mimeType || mime || 'video/webm',
            bytes: blob ? blob.size : 0,
            durationMs,
            fps,
            captureMode,
            requestedFps: capFps,
            videoFrames,
            capturedGameFrames: requestedGameFrames,
            firstGameFrame,
            lastGameFrame,
            requestTimesMs,
            frameTimesMs,
            frameSpanMs,
            tasOverlay: !!overlayRequested,
            msg: blob && blob.size > 0 ? '' : 'video blob empty',
          };
          chunks.length = 0;
          return out;
        },
        discard: async () => {
          // Stop the recorder without constructing a Blob (non-best attempt):
          // avoids per-attempt blob allocation/GC pressure during timed batches.
          unregisterCapture();
          try { if (rec.state !== 'inactive') rec.stop(); } catch (_) {}
          await stopped;
          stopTracks();
          chunks.length = 0;
        },
      };
    } catch (e) { return { ok: false, msg: String((e && e.message) || e) }; }
  }
  function attemptBatchAttemptIsBetter(a, b) {
    if (!a || !a.ok || !Number.isFinite(Number(a.ms))) return false;
    if (!b) return true;
    if (Number(a.ms) < Number(b.ms) - 1e-9) return true;
    if (Math.abs(Number(a.ms) - Number(b.ms)) <= 1e-9 && Number.isFinite(Number(a.frames)) && Number.isFinite(Number(b.frames)) && Number(a.frames) < Number(b.frames)) return true;
    return false;
  }
  function summarizeAttemptBatch(attempts) {
    const list = Array.isArray(attempts) ? attempts : [];
    const timed = list.filter(a => a && a.ok && Number.isFinite(Number(a.ms)));
    const framesList = timed.filter(a => Number.isFinite(Number(a.frames)));
    let best = null;
    for (const a of timed) {
      if (!best) { best = a; continue; }
      if (Number(a.ms) < Number(best.ms) - 1e-9) best = a;
      else if (Math.abs(Number(a.ms) - Number(best.ms)) <= 1e-9 && Number.isFinite(Number(a.frames)) && Number.isFinite(Number(best.frames)) && Number(a.frames) < Number(best.frames)) best = a;
    }
    const msVals = timed.map(a => Number(a.ms));
    const frVals = framesList.map(a => Number(a.frames));
    const avg = (arr) => arr.length ? (arr.reduce((s, v) => s + v, 0) / arr.length) : null;
    const minOf = (arr) => arr.length ? Math.min.apply(null, arr) : null;
    const maxOf = (arr) => arr.length ? Math.max.apply(null, arr) : null;
    const avgMs = avg(msVals), minMs = minOf(msVals), maxMs = maxOf(msVals);
    const avgFrames = avg(frVals), minFrames = minOf(frVals), maxFrames = maxOf(frVals);
    return {
      total: list.length,
      timed: timed.length,
      failed: list.filter(a => a && !a.ok).length,
      averageMs: avgMs,
      minMs,
      maxMs,
      rangeMs: (minMs !== null && maxMs !== null) ? (maxMs - minMs) : null,
      averageFps: (avgFrames !== null && avgMs !== null && avgMs > 0) ? (avgFrames / (avgMs / 1000)) : null,
      averageFrames: avgFrames,
      minFrames,
      maxFrames,
      rangeFrames: (minFrames !== null && maxFrames !== null) ? (maxFrames - minFrames) : null,
      bestIndex: best ? best.index : null,
      bestMs: best ? best.ms : null,
      bestFrames: best ? best.frames : null,
    };
  }
  function attemptBatchVideoCapLabel(v) {
    if (!v) return '';
    if (v.captureMode === 'game-frame') {
      return 'game-frame ' + (Number(v.videoFrames) || 0) + 'f (1:1 every real game frame; ' + (Number(v.capturedGameFrames) || 0) + ' captured)';
    }
    if (v.captureMode === 'native-window') {
      return 'native-window ' + (Number(v.videoFrames) || 0) + 'f (' + (Number(v.capturedGameFrames) || 0) + ' frames captured from native Steam Ruffle)';
    }
    return 'fixed-fps fallback ' + (Number(v.requestedFps) || 0) + 'fps (' + (Number(v.videoFrames) || 0) + ' video frames)';
  }
  function formatAttemptBatchReport(st, finalNote) {
    if (!st) return '';
    const lines = [];
    const anchorText = st.planFirstLine ? (' | plan: ' + st.planFirstLine) : '';
    lines.push('ATTEMPT BATCH - ' + (st.attempts.length) + '/' + st.count + ' attempts' + anchorText);
    if (st.aborted) lines.push('STATUS: ABORTED' + (st.error ? ' - ' + st.error : ''));
    else if (finalNote) lines.push('STATUS: ' + finalNote);
    else if (st.running) lines.push('STATUS: RUNNING (attempt ' + st.currentAttempt + '/' + st.count + ')');
    else lines.push('STATUS: COMPLETE');
    lines.push('Time = first cutscene frame -> exact space entry (SpaceStage start), recorded at the stock SpaceIndicator trigger.');
    lines.push('');
    for (const a of st.attempts) {
      const tag = '#' + a.index;
      if (a.aborted) { lines.push(tag + ' ABORTED: ' + (a.error || 'stopped by user')); continue; }
      if (!a.ok) { lines.push(tag + ' FAILED: ' + (a.error || 'unknown')); continue; }
      let line = tag + ' OK ' + Number(a.ms).toFixed(1) + ' ms | ' + (Number.isFinite(Number(a.frames)) ? (a.frames + ' frames') : 'frames ?');
      if (a.anchorKind) line += ' (' + a.anchorKind + ' anchor)';
      if (Number.isFinite(Number(a.spaceFrame))) line += ' | spaceFrame=' + a.spaceFrame;
      if (Number.isFinite(Number(a.alt)) && Number.isFinite(Number(a.threshold))) line += ' | alt ' + Math.round(a.alt) + ' >= ' + Math.round(a.threshold);
      if (a.video && a.video.bytes > 0) line += ' | video ' + a.video.bytes + 'B ' + Math.round(a.video.durationMs) + 'ms @' + (a.video.fps || 0) + 'fps ' + attemptBatchVideoCapLabel(a.video);
      if (a.phases) {
        const ph = a.phases, po = a.phaseOffsets || {};
        const items = [];
        const addPhase = (key, label) => {
          if (ph[key] === null || ph[key] === undefined || !Number.isFinite(Number(ph[key]))) return;
          const rel = Number(po[key]);
          items.push(label + '=' + (Number.isFinite(rel) ? ('+' + rel + 'f') : '?') + '(f' + Number(ph[key]) + ')');
        };
        addPhase('cutsceneSkip', 'skip');
        addPhase('cutsceneEnd', 'cutsceneEnd');
        addPhase('firstShopAction', 'shop');
        addPhase('endCommand', 'END');
        addPhase('dayStart', 'dayStart');
        addPhase('launcherFire', 'fire');
        addPhase('spaceEntry', 'space');
        if (items.length) line += ' | phases: ' + items.join(' ');
      }
      if (st.summary && st.summary.bestIndex === a.index) line += ' | *** BEST ***';
      lines.push(line);
    }
    if (st.summary) {
      const sm = st.summary;
      lines.push('');
      lines.push('SUMMARY:');
      lines.push('  attempts: ' + sm.total + ' | timed: ' + sm.timed + ' | failed: ' + sm.failed);
      if (sm.timed > 0) {
        lines.push('  average: ' + sm.averageMs.toFixed(1) + ' ms' + (sm.averageFrames !== null ? ' (' + sm.averageFrames.toFixed(2) + ' frames avg' + (Number.isFinite(Number(sm.averageFps)) && Number(sm.averageFps) > 0 ? ', ' + Number(sm.averageFps).toFixed(1) + ' fps effective' : '') + ')' : ''));
        lines.push('  range: ' + sm.minMs.toFixed(1) + ' ms - ' + sm.maxMs.toFixed(1) + ' ms (difference ' + sm.rangeMs.toFixed(1) + ' ms)' + (sm.minFrames !== null ? ' | frames ' + sm.minFrames + '-' + sm.maxFrames + ' (range ' + sm.rangeFrames + ')' : ''));
        lines.push('  best: #' + sm.bestIndex + ' - ' + Number(sm.bestMs).toFixed(1) + ' ms' + (sm.bestFrames !== null && sm.bestFrames !== undefined ? ' (' + sm.bestFrames + ' frames)' : ''));
        const bv = attemptBatchBestVideoMeta;
        if (bv) lines.push('  best-run video kept: ' + bv.mime + ', ' + bv.bytes + ' bytes, ' + Math.round(bv.durationMs) + ' ms recorded @' + (bv.fps || 0) + 'fps, ' + attemptBatchVideoCapLabel(bv) + ' (' + bv.filename + ')');
        else lines.push('  best-run video kept: none (' + (st.bestVideoError || (st.recordVideo ? 'recording unavailable' : 'video recording unchecked')) + ')');
      } else {
        lines.push('  no timed attempts');
      }
    }
    return lines.join('\n');
  }
  function renderAttemptBatchUi(finalNote) {
    try {
      const st = attemptBatchState;
      const statusEl = $('batchStatus');
      if (statusEl) {
        if (!st) statusEl.textContent = 'Attempt batch: idle';
        else if (attemptBatchRunning) {
          const cur = st.currentAttempt || 0;
          statusEl.textContent = 'Attempt batch: running ' + cur + '/' + st.count + (st.attempts.length ? (' | done ' + st.attempts.length + ' (' + summarizeAttemptBatch(st.attempts).timed + ' timed)') : '');
        } else {
          const sm = st.summary;
          let txt = 'Attempt batch: ' + (st.aborted ? 'stopped' : 'done') + ' ' + st.attempts.length + '/' + st.count;
          if (sm && sm.timed > 0) txt += ' | avg ' + sm.averageMs.toFixed(1) + ' ms | range ' + sm.minMs.toFixed(1) + '-' + sm.maxMs.toFixed(1) + ' ms (' + sm.rangeMs.toFixed(1) + ' ms) | best #' + sm.bestIndex + ' ' + Number(sm.bestMs).toFixed(1) + ' ms' + (attemptBatchBestVideoMeta ? ' | best video kept' : '');
          if (st.error) txt += ' | error: ' + st.error;
          statusEl.textContent = txt;
        }
      }
      const reportEl = $('batchReport');
      if (reportEl && st) {
        const text = formatAttemptBatchReport(st, finalNote);
        st.report = text;
        if (reportEl.value !== text) reportEl.value = text;
      }
      const runBtn = $('btnBatchRun');
      if (runBtn) runBtn.disabled = !!attemptBatchRunning;
      const stopBtn = $('btnBatchStop');
      if (stopBtn) stopBtn.disabled = !attemptBatchRunning;
    } catch (_) {}
    publishAttemptBatchState();
    try {
      const hadSplitResult = splitTimingSourceValue() === 'best' && !!splitGenerator.lastResult;
      renderSplitGeneratorFromTiming();
      if (hadSplitResult) generateHumanSplits();
    } catch (_) {}
  }
  function requestAttemptBatchStop() {
    if (!attemptBatchRunning) { setStatus('Attempt batch is not running.'); return false; }
    attemptBatchStopRequested = true;
    try { tasEmitEvent('planner', { reason: 'batchStop' }); } catch (_) {}
    const statusEl = $('batchStatus');
    if (statusEl) statusEl.textContent = 'Attempt batch: stopping...';
    return true;
  }
  async function attemptBatchDeleteSlotAndWaitMenu(slot) {
    try {
      const raw = await tasSavesCall('delete', String(slot), '', '');
      const pr = parseShopResult(raw);
      if (!pr.ok) return { ok: false, msg: pr.msg || raw || 'delete failed' };
    } catch (e) { return { ok: false, msg: String((e && e.message) || e) }; }
    // Event-driven menu wait: SWF pushes screen changes from MainMenu.
    // No 60 ms TAS_shop state polling; verify once only if the timeout fires.
    const ev = await waitForTasEvent('screen', (e) => e.screen === 'menu', 8000,
      () => ((tasSwfScreen === 'menu') ? { screen: 'menu' } : null));
    if (!ev.ok) {
      try {
        const sp = parseShopResult(await tasShopCall('state', '', '', ''));
        if (!(sp.ok && String((sp.fields || {}).screen || '') === 'menu')) {
          return { ok: false, msg: 'main menu did not become ready after deleting save slot ' + slot };
        }
      } catch (_) {
        return { ok: false, msg: 'main menu did not become ready after deleting save slot ' + slot };
      }
    }
    // No extra settle frames here: START's waitForTitleReady is the readiness
    // gate (2 per-frame SWF frames with fast settings, wall fallback without).
    return { ok: true };
  }
  function attemptBatchDownloadBestVideo() {
    if (!attemptBatchBestVideoUrl) { setStatus('No best-run video available.'); return false; }
    try {
      const a = document.createElement('a');
      a.href = attemptBatchBestVideoUrl;
      a.download = (attemptBatchBestVideoMeta && attemptBatchBestVideoMeta.filename) || 'ltf3-best-attempt.webm';
      document.body.appendChild(a);
      a.click();
      a.remove();
      setStatus('Downloading best-run video: ' + a.download);
      return true;
    } catch (e) { setStatus('Download best video failed: ' + String((e && e.message) || e)); return false; }
  }
  async function runAttemptBatch(opts) {
    if (nativeMode) { try { nativeFocusGame(); } catch (_) {} }
    const o = opts || {};
    if (attemptBatchRunning) { setStatus('Attempt batch already running.'); return attemptBatchSnapshot(); }
    const uiCfg = attemptBatchEnsureUi();
    const planText = $('plannerText') ? String($('plannerText').value || '') : '';
    const rawLines = planText.split(/\r?\n/).map(s => s.trim()).filter(s => s && !s.startsWith('#') && !s.startsWith('//'));
    const marker = applyStartFromHereMarker(rawLines);
    const lines = marker.lines;
    const firstLine = lines[0] || '';
    const startsWithStart = /^start(\s|$)/i.test(firstLine);
    if (marker.error) {
      const msg = marker.error;
      setStatus('Attempt batch failed: ' + msg);
      try { if ($('batchStatus')) $('batchStatus').textContent = 'Attempt batch: error - ' + msg; } catch (_) {}
      return null;
    }
    const count = o.count !== undefined ? Math.max(1, Math.min(999, Math.floor(Number(o.count) || 1))) : uiCfg.count;
    const timeoutSec = o.timeoutSec !== undefined ? Math.max(5, Math.min(3600, Number(o.timeoutSec) || 300)) : uiCfg.timeoutSec;
    const recordVideo = o.recordVideo !== undefined ? !!o.recordVideo : uiCfg.recordVideo;
    const videoFps = o.videoFps !== undefined ? Math.max(5, Math.min(240, Math.floor(Number(o.videoFps) || 65))) : uiCfg.videoFps;
    if (!hasBridge()) { setStatus('Attempt batch failed: bridge not connected (load the modded SWF first)'); return null; }
    if (!lines.length) { setStatus('Attempt batch failed: planner is empty.'); return null; }
    if (!startsWithStart) {
      const msg = 'Attempt batch requires the planner first line to be a START line (fresh save for each attempt).';
      setStatus('Attempt batch failed: ' + msg);
      try { if ($('batchStatus')) $('batchStatus').textContent = 'Attempt batch: error - ' + msg; } catch (_) {}
      return null;
    }
    try { await restoreAutoStartRngOptions({ silent: true }); } catch (_) {}
    const startCfg = parseStartLine(firstLine);
    if (startCfg.error) {
      const msg = 'START: ' + startCfg.error;
      setStatus('Attempt batch failed: ' + msg);
      try { if ($('batchStatus')) $('batchStatus').textContent = 'Attempt batch: error - ' + msg; } catch (_) {}
      return null;
    }
    const slot = Math.max(1, Math.min(6, Number(startCfg && startCfg.slot) || 1));

    attemptBatchRunning = true;
    attemptBatchStopRequested = false;
    clearAttemptBatchBestVideoUi();
    const startedWall = Date.now();
    attemptBatchState = {
      running: true,
      count,
      currentAttempt: 0,
      slot,
      planFirstLine: firstLine,
      startedWall,
      finishedWall: 0,
      timeoutSec,
      videoFps,
      recordVideo,
      aborted: false,
      error: '',
      attempts: [],
      summary: null,
      report: '',
      bestVideoError: '',
    };
    try { if ($('batchReport')) $('batchReport').value = ''; } catch (_) {}
    if ($('batchCount')) $('batchCount').value = String(count);
    if ($('batchTimeoutSec')) $('batchTimeoutSec').value = String(timeoutSec);
    if ($('batchVideoFps')) $('batchVideoFps').value = String(videoFps);
    renderAttemptBatchUi();
    try { setStatus('Attempt batch: starting ' + count + ' attempt' + (count === 1 ? '' : 's') + ' (slot ' + slot + ')...'); } catch (_) {}

    let abortBatch = false;
    let abortReason = '';
    const timeoutMs = Math.max(1000, timeoutSec * 1000);
    try {
      for (let i = 1; i <= count; i++) {
        if (attemptBatchStopRequested) { abortBatch = true; abortReason = 'stopped by user'; break; }
        attemptBatchState.currentAttempt = i;
        renderAttemptBatchUi();
        if ($('batchStatus')) $('batchStatus').textContent = 'Attempt batch: attempt ' + i + '/' + count + ' preparing fresh save...';
        setStatus('Attempt batch: attempt ' + i + '/' + count + ' - deleting slot ' + slot + ' and returning to main menu...');
        try { window.__tasPlannerArmed = null; window.__tasPlannerRunning = false; window.__tasPlannerError = null; window.__tasPlannerLog = null; } catch (_) {}
        const prep = await attemptBatchDeleteSlotAndWaitMenu(slot);
        if (!prep.ok) {
          attemptBatchState.error = 'prep failed: ' + (prep.msg || 'could not prepare main menu');
          abortBatch = true; abortReason = attemptBatchState.error;
          break;
        }
        // Speed is applied by plannerRun with the stock F/G keys BEFORE the
        // START menu macro (before the run's first cutscene anchor), and the
        // new save inherits that multiplier, so every fresh attempt sees the
        // requested START speed already active after the intro cutscene and
        // skips the old 2-frame post-cutscene speed wait. No per-attempt
        // normal-to-1 reset is needed (and removing it avoids stale
        // swfState.speedMultiplier races before the pre-apply).
        try { resetSpaceEntryLocal(); await tasSpaceCall('clear', '', '', ''); } catch (_) {}
        try { window.__tasPlannerArmed = null; window.__tasPlannerRunning = false; window.__tasPlannerError = null; window.__tasPlannerLog = null; } catch (_) {}
        try { tasOverlayResetForBatchAttempt(); } catch (_) {}
        let recorder = null;
        if (recordVideo) {
          recorder = await startAttemptBatchRecorder(videoFps);
          if (!recorder || !recorder.ok) {
            attemptBatchState.bestVideoError = (recorder && recorder.msg) || 'video recorder unavailable';
            recorder = null;
          }
        }
        const attemptStartWall = performance.now();
        const attemptTimestamp = Date.now();
        let outcome = null;
        let plannerStartedArmed = false;
        let sawPlannerRunning = false;
        let plannerDone = false;
        let endedNoSpaceHits = 0;
        let lastScreen = '';
        try {
          await plannerRun();
        } catch (e) {
          outcome = { ok: false, kind: 'plannerError', msg: String((e && e.message) || e) };
        }
        if (!outcome) {
          try { plannerStartedArmed = !!window.__tasPlannerArmed; } catch (_) {}
          const tPoll = Date.now();
          let lastUiUpdate = 0;
          let lastScreenCheck = 0;
          while (true) {
            if (attemptBatchStopRequested) { outcome = { ok: false, kind: 'aborted', msg: 'stopped by user' }; break; }
            let sp = spaceEntryRecord;
            if (sp && sp.seen) { outcome = { ok: true, kind: 'space', space: sp }; break; }
            let perr = '';
            try { perr = window.__tasPlannerError ? String(window.__tasPlannerError) : ''; } catch (_) {}
            if (perr) { outcome = { ok: false, kind: 'plannerError', msg: perr }; break; }
            const armed = !!(window.__tasPlannerArmed);
            const running = !!(window.__tasPlannerRunning);
            if (armed) plannerStartedArmed = true;
            if (running) sawPlannerRunning = true;
            if (plannerStartedArmed && sawPlannerRunning && !armed && !running) plannerDone = true;
            if (plannerDone) {
              // Keep SWF/ExternalInterface polling minimal during the flight:
              // only check the screen state every 500 ms (previously two EI
              // calls every 25 ms stalled Ruffle and inflated/varied wall ms).
              const nowMs = Date.now();
              if (nowMs - lastScreenCheck >= 500) {
                lastScreenCheck = nowMs;
                try {
                  const sf = parseShopResult(await tasShopCall('state', '', '', ''));
                  const ssf = sf.fields || {};
                  lastScreen = String(ssf.screen || lastScreen || '');
                  if (lastScreen === 'shop' || lastScreen === 'endgame' || lastScreen === 'menu') {
                    endedNoSpaceHits++;
                    if (endedNoSpaceHits >= 2) {
                      outcome = { ok: false, kind: 'noSpace', msg: 'planner finished and returned to ' + lastScreen + ' without reaching space entry' };
                      break;
                    }
                  } else {
                    endedNoSpaceHits = 0;
                  }
                } catch (_) {}
              }
            }
            if (Date.now() - tPoll > timeoutMs) {
              outcome = { ok: false, kind: 'timeout', msg: 'timeout after ' + timeoutSec + 's waiting for space entry' + (lastScreen ? ' (screen=' + lastScreen + ')' : '') };
              break;
            }
            const nowUi = Date.now();
            if (nowUi - lastUiUpdate >= 400) {
              lastUiUpdate = nowUi;
              const elapsed = ((nowUi - tPoll) / 1000).toFixed(1);
              const statusEl = $('batchStatus');
              if (statusEl) statusEl.textContent = 'Attempt batch: running ' + i + '/' + count + ' | attempt elapsed ' + elapsed + 's (waiting for space entry)';
              setStatus('Attempt batch: attempt ' + i + '/' + count + ' running (' + elapsed + 's) - waiting for exact space entry...');
            }
            await sleep(50);
          }
        }
        // Extend the attempt recording a few frames past exact space entry so
        // the kept best-run video includes the start of the space cutscene /
        // SpaceStage transition (does not change the recorded attempt ms).
        let postSpaceTail = null;
        if (outcome && outcome.ok && outcome.kind === 'space') {
          const tailStartFrame = Number(outcome.space && outcome.space.frame);
          const tailFrame0 = csStats.frame;
          const tailTargetFrame = Number.isFinite(tailStartFrame) ? (tailStartFrame + 18) : NaN;
          const tailMinUntil = performance.now() + 250;
          const tailWall0 = performance.now();
          const tailDeadline = tailWall0 + 1800;
          while (performance.now() < tailDeadline) {
            await sleep(25);
            if (Number.isFinite(tailTargetFrame) && csStats.frame >= tailTargetFrame && performance.now() >= tailMinUntil) break;
          }
          postSpaceTail = {
            frames: Math.max(0, csStats.frame - (Number.isFinite(tailStartFrame) ? tailStartFrame : tailFrame0)),
            wallMs: Math.max(0, performance.now() - tailWall0),
          };
        }
        // Cancel planner watchers/loops for this attempt before stopping recording.
        try {
          const wasActive = !!(window.__tasPlannerArmed || window.__tasPlannerRunning);
          window.__tasPlannerArmed = null;
          if (outcome && (outcome.kind === 'space' || outcome.kind === 'aborted')) {
            if (wasActive) window.__tasPlannerRunning = false;
          }
          if (outcome && outcome.kind === 'space' && wasActive) {
            await sleep(220);
            try { window.__tasPlannerError = null; window.__tasPlannerLog = null; } catch (_) {}
          }
        } catch (_) {}
        const attemptWallMs = Math.max(0, performance.now() - attemptStartWall);
        const phaseSnap = tasSnapshotRunPhases(
          (outcome && outcome.ok && Number.isFinite(Number(outcome.space.anchorFrame))) ? Number(outcome.space.anchorFrame) : null,
          (outcome && outcome.ok && Number.isFinite(Number(outcome.space.frame))) ? Number(outcome.space.frame) : null
        );
        const attempt = {
          index: i,
          ok: !!(outcome && outcome.ok),
          kind: outcome ? outcome.kind : 'unknown',
          aborted: !!(outcome && outcome.kind === 'aborted'),
          error: outcome && !outcome.ok ? String(outcome.msg || '') : '',
          ms: outcome && outcome.ok && Number.isFinite(Number(outcome.space.relMs)) ? Number(outcome.space.relMs) : null,
          frames: outcome && outcome.ok && Number.isFinite(Number(outcome.space.relFrame)) ? Number(outcome.space.relFrame) : null,
          anchorKind: outcome && outcome.ok ? String(outcome.space.anchorKind || '') : '',
          anchorFrame: outcome && outcome.ok && Number.isFinite(Number(outcome.space.anchorFrame)) ? Number(outcome.space.anchorFrame) : phaseSnap.anchorFrame,
          spaceFrame: outcome && outcome.ok && Number.isFinite(Number(outcome.space.frame)) ? Number(outcome.space.frame) : phaseSnap.phases.spaceEntry,
          phases: phaseSnap.phases,
          phaseOffsets: phaseSnap.phaseOffsets,
          alt: outcome && outcome.ok && Number.isFinite(Number(outcome.space.alt)) ? Number(outcome.space.alt) : null,
          threshold: outcome && outcome.ok && Number.isFinite(Number(outcome.space.threshold)) ? Number(outcome.space.threshold) : null,
          swfTick: outcome && outcome.ok && Number.isFinite(Number(outcome.space.swfTick)) ? Number(outcome.space.swfTick) : null,
          postSpaceTail: postSpaceTail,
          wallMs: attemptWallMs,
          timestamp: attemptTimestamp,
          video: null,
          timing: (outcome && outcome.ok) ? capturePlannerTimingSnapshot(outcome.space) : null,
        };
        // Finalize the video blob ONLY if this attempt is the new best; non-best
        // attempts stop MediaRecorder and drop chunks without constructing a Blob
        // (reduces per-attempt allocation/GC pressure during timed batches).
        let prevBest = null;
        for (const a0 of attemptBatchState.attempts) {
          if (a0 && a0.ok && Number.isFinite(Number(a0.ms)) && attemptBatchAttemptIsBetter(a0, prevBest)) prevBest = a0;
        }
        const willBeBest = attemptBatchAttemptIsBetter(attempt, prevBest);
        let videoInfo = null;
        if (recorder) {
          try {
            if (willBeBest) {
              const vi = await recorder.stop();
              if (vi && vi.ok && vi.bytes > 0) videoInfo = vi;
              else if (vi && vi.msg) attemptBatchState.bestVideoError = vi.msg;
            } else {
              await recorder.discard();
            }
          } catch (e) { attemptBatchState.bestVideoError = String((e && e.message) || e); }
        }
        if (videoInfo) {
          attempt.video = {
            mime: videoInfo.mime,
            bytes: videoInfo.bytes,
            durationMs: Math.round(Number(videoInfo.durationMs) || 0),
            fps: Number(videoInfo.fps) || videoFps,
            captureMode: videoInfo.captureMode || 'fixed-fps',
            requestedFps: Number(videoInfo.requestedFps) || videoFps,
            videoFrames: Number(videoInfo.videoFrames) || 0,
            capturedGameFrames: Number(videoInfo.capturedGameFrames) || 0,
            droppedFrames: Number(videoInfo.droppedFrames) || 0,
            firstGameFrame: Number.isFinite(Number(videoInfo.firstGameFrame)) ? Number(videoInfo.firstGameFrame) : null,
            lastGameFrame: Number.isFinite(Number(videoInfo.lastGameFrame)) ? Number(videoInfo.lastGameFrame) : null,
            tasOverlay: !!videoInfo.tasOverlay,
          };
        }
        attemptBatchState.attempts.push(attempt);
        attemptBatchState.summary = summarizeAttemptBatch(attemptBatchState.attempts);
        const bestIdx = attemptBatchState.summary && attemptBatchState.summary.bestIndex;
        if (attempt.ok && bestIdx === i) {
          if (videoInfo) setAttemptBatchBestVideo(videoInfo, attempt);
          else setAttemptBatchBestVideo(null, attempt);
        }
        if (attempt.ok) {
          setStatus('Attempt batch: attempt ' + i + '/' + count + ' OK - ' + attempt.ms.toFixed(1) + ' ms' + (Number.isFinite(attempt.frames) ? ' (' + attempt.frames + ' frames)' : ''));
        } else if (attempt.aborted) {
          setStatus('Attempt batch: attempt ' + i + '/' + count + ' aborted.');
        } else {
          setStatus('Attempt batch: attempt ' + i + '/' + count + ' FAILED - ' + attempt.error);
        }
        renderAttemptBatchUi();
        if (outcome && !outcome.ok) {
          if (outcome.kind === 'aborted') { abortBatch = true; abortReason = 'stopped by user'; break; }
          if (outcome.kind === 'plannerError') { abortBatch = true; abortReason = 'planner error: ' + outcome.msg; break; }
          if (outcome.kind === 'timeout') { abortBatch = true; abortReason = outcome.msg; break; }
        }
        if (attemptBatchStopRequested) { abortBatch = true; abortReason = 'stopped by user'; break; }
      }
    } catch (e) {
      abortBatch = true; abortReason = 'batch exception: ' + String((e && e.message) || e);
    } finally {
      try {
        if (window.__tasPlannerArmed || window.__tasPlannerRunning) {
          const wasRunning = !!window.__tasPlannerRunning;
          window.__tasPlannerArmed = null;
          window.__tasPlannerRunning = false;
          try { if (wasRunning) await callBridge('TAS_stopDayPlanner'); } catch (_) {}
          await sleep(80);
        }
      } catch (_) {}
      if (attemptBatchState) {
        try {
          const prep = await attemptBatchDeleteSlotAndWaitMenu(slot);
          if (!prep.ok && !attemptBatchState.error) attemptBatchState.error = 'cleanup: ' + (prep.msg || 'delete/return menu failed');
        } catch (_) {}
        // Invalidate any pending DAY timing watcher from the last attempt.
        try { plannerTiming.sessionSeq = (plannerTiming.sessionSeq || 0) + 1; } catch (_) {}
        try { tasOverlayResetForBatchAttempt(); } catch (_) {}
        attemptBatchState.finishedWall = Date.now();
        attemptBatchState.aborted = !!abortBatch || attemptBatchStopRequested;
        if (abortReason && !attemptBatchState.error) attemptBatchState.error = abortReason;
        if (attemptBatchState.aborted && abortReason && !attemptBatchState.error) attemptBatchState.error = abortReason;
        attemptBatchState.running = false;
        attemptBatchState.summary = summarizeAttemptBatch(attemptBatchState.attempts);
        attemptBatchRunning = false;
        attemptBatchStopRequested = false;
        let finalNote = '';
        if (attemptBatchState.aborted) finalNote = 'ABORTED' + (abortReason ? ' - ' + abortReason : '');
        else if (attemptBatchState.error) finalNote = 'COMPLETE WITH ERROR - ' + attemptBatchState.error;
        else finalNote = 'COMPLETE';
        renderAttemptBatchUi(finalNote);
        try {
          const sm = attemptBatchState.summary;
          if (attemptBatchState.aborted) setStatus('Attempt batch stopped after ' + attemptBatchState.attempts.length + '/' + count + ' attempt(s)' + (sm && sm.timed ? (' | avg ' + sm.averageMs.toFixed(1) + ' ms | range ' + sm.minMs.toFixed(1) + '-' + sm.maxMs.toFixed(1) + ' ms | best #' + sm.bestIndex + ' ' + Number(sm.bestMs).toFixed(1) + ' ms') : '') + '.');
          else if (sm && sm.timed > 0) setStatus('Attempt batch done: ' + sm.timed + '/' + count + ' timed | avg ' + sm.averageMs.toFixed(1) + ' ms | range ' + sm.minMs.toFixed(1) + '-' + sm.maxMs.toFixed(1) + ' ms (' + sm.rangeMs.toFixed(1) + ' ms) | best #' + sm.bestIndex + ' ' + Number(sm.bestMs).toFixed(1) + ' ms' + (attemptBatchBestVideoUrl ? ' | best video kept' : '') + (attemptBatchState.error ? ' | ' + attemptBatchState.error : '') + '.');
          else setStatus('Attempt batch finished with no timed attempts' + (attemptBatchState.error ? ' - ' + attemptBatchState.error : '') + '.');
        } catch (_) {}
        try { const r = formatAttemptBatchReport(attemptBatchState, finalNote); attemptBatchState.report = r; if ($('batchReport')) $('batchReport').value = r; } catch (_) {}
        publishAttemptBatchState();
      }
      attemptBatchRunning = false;
      attemptBatchStopRequested = false;
    }
    return attemptBatchSnapshot();
  }
  function getAttemptBatchSnapshot() { return attemptBatchSnapshot(); }
  function stopAttemptBatch() { return requestAttemptBatchStop(); }

  let tasReviewFrames = []; // {frame, rel, src, seq}
  let tasReviewRecording = false;
  let tasReviewIndex = -1;
  let tasReviewTimer = 0;
  let tasReviewRaf = 0;
  let tasReviewLastError = '';
  let tasReviewSeq = 0;
  let tasReviewLastCaptureMs = 0;
  let tasReviewLoopPromise = null;
  let tasReviewPrevSpeed = null;
  let tasReviewLogicalEndFrame = NaN;
  let tasReviewLogicalEndNote = '';
  let tasAttemptArmFrame = -1;
  let tasAttemptShopStartFrame = -1;

  function startTasReviewCapture() {
    stopTasReviewCapture();
    tasReviewSeq = 0;
    tasReviewLastCaptureMs = 0;
    // Capture visual frames on a fixed timer so HTTP polling cannot block capture.
    tasReviewTimer = setInterval(() => {
      if (!tasReviewRecording) return;
      try {
        const fromRel = Math.max(0, parseInt(($('tasCaptureFromRel') && $('tasCaptureFromRel').value) || '0', 10) || 0);
        const st = lastBridgeState;
        const startF = Number(st && st.tasAttemptStartFrame);
        const frameN = Number(st && st.frame);
        const startKnown = Number.isFinite(startF) && startF >= 0 && Number.isFinite(frameN);
        // Speedrun timing starts at first cutscene frame; skip boot/menu frames before start.
        if (!startKnown) return;
        const rel = frameN - startF;
        if (fromRel > 0 && rel < fromRel) return;
        captureReviewFrame(st, true);
      } catch (_) {}
    }, 33);
    tasReviewLoopPromise = runTasReviewCaptureLoop();
  }

  async function runTasReviewCaptureLoop() {
    let idlePolls = 0;
    let prevInGame = null;
    let prevGameMode = null;
    let prevInShop = null;
    let spaceEntryDetected = false;
    let startCutsceneSkipSent = false;
    while (tasReviewRecording) {
      try {
        const st = await readBridgeState();
        if (st) {
          lastBridgeState = st;
          applyBridgeState(st, true);
          renderTasAttempt(st);
          const attemptActive = !!st.tasAttemptActive;
          const attemptDone = !attemptActive && Number(st.tasAttemptEndFrame) >= 0;
          const relNowFrame = (Number(st.frame) >= 0 && Number(st.tasAttemptStartFrame) >= 0) ? (Number(st.frame) - Number(st.tasAttemptStartFrame)) : -1;

          // Exact trigger (ASL): altitude >= finishHeight (spaceAltitude) => loadSpaceMiniGame/space entry.
          if (attemptActive && !attemptDone && !spaceEntryDetected && Number(st.tasAttemptStartFrame) >= 0 && relNowFrame > 30) {
            const alt = Number(st.altitude);
            let finishH = Number(st.finishHeight ?? st.spaceAltitude ?? st.targetAltitude);
            if (!Number.isFinite(finishH) || finishH <= 100) {
              const planText = String(($('plannerText') && $('plannerText').value) || '');
              const m = planText.match(/^\s*start\s+([0-9][0-9,]*(?:\.[0-9]+)?\s*(?:k|m|b)?)\b/im);
              if (m) {
                const raw = m[1].toLowerCase().replace(/,/g, '').trim();
                const num = parseFloat(raw);
                const mult = raw.endsWith('b') ? 1000000000 : raw.endsWith('m') ? 1000000 : raw.endsWith('k') ? 1000 : 1;
                if (Number.isFinite(num)) finishH = num * mult;
              }
            }
            if (Number.isFinite(alt) && Number.isFinite(finishH) && finishH > 100 && alt >= finishH) {
              const endFrame = Number(st.frame);
              spaceEntryDetected = true;
              try { await callBridge('TAS_stopTasAttempt'); } catch (_) {}
              tasReviewLogicalEndFrame = endFrame;
              tasReviewLogicalEndNote = `space entry (altitude ${Math.round(alt)} >= ${Math.round(finishH)})`;
              lastBridgeState = Object.assign({}, st, { tasAttemptEndFrame: endFrame, _logicalEndFrame: endFrame, _logicalEndNote: tasReviewLogicalEndNote });
              try { captureReviewFrame(lastBridgeState, true); } catch (_) {}
              setStatus(`Space entry detected at frame ${endFrame} (alt ${Math.round(alt)} >= ${Math.round(finishH)}). Recording extra frames for review...`);
              // Don't break: keep recording so review includes frames after entry; end is marked.
            }
          }



          if (attemptDone) {
            // Preserve direct trigger end if already detected.
            if (Number.isFinite(tasReviewLogicalEndFrame)) {
              st._logicalEndFrame = tasReviewLogicalEndFrame;
              st._logicalEndNote = tasReviewLogicalEndNote;
            } else if (!Number.isFinite(Number(st._logicalEndFrame))) {
              const rawEnd = Number(st.tasAttemptEndFrame);
              const startF = Number(st.tasAttemptStartFrame);
              const offset = Math.max(0, parseInt(($('tasEndOffsetFrames') && $('tasEndOffsetFrames').value) || '90', 10) || 0);
              if (Number.isFinite(rawEnd) && Number.isFinite(startF) && (rawEnd - startF) > offset + 30) {
                st._logicalEndFrame = rawEnd - offset;
                st._logicalEndNote = `adjusted -${offset} frames (target-height trigger before ending cutscene)`;
              }
            }
            try { captureReviewFrame(st, true); } catch (_) {}
            tasReviewRecording = false;
            break;
          }
          if (!attemptActive && !attemptDone) {
            idlePolls++;
            if (idlePolls > 40) { tasReviewRecording = false; break; } // ~4s grace
          } else {
            idlePolls = 0;
          }
        }
      } catch (_) {}
      // Near end, poll faster so we don't miss space entry.
      let pollMs = 100;
      try {
        const _st = lastBridgeState || {};
        const fastAfterRel = Math.max(0, parseInt(($('tasFastPollFromRel') && $('tasFastPollFromRel').value) || '0', 10) || 0);
        const startF = Number(_st.tasAttemptStartFrame);
        const fr = Number(_st.frame);
        const relNow = (Number.isFinite(startF) && startF >= 0 && Number.isFinite(fr)) ? (fr - startF) : -1;
        if (fastAfterRel > 0 && relNow >= fastAfterRel) pollMs = 16;
      } catch (_) {}
      await sleep(pollMs);
    }
    stopTasReviewCapture(false);
    // Restore playback speed after recording.
    if (tasReviewPrevSpeed != null) {
      try { if ($('speedSelect')) $('speedSelect').value = String(tasReviewPrevSpeed); if (player) player.playbackRate = Number(tasReviewPrevSpeed) || 1; } catch (_) {}
      tasReviewPrevSpeed = null;
    }
    const pos = $('tasReviewPos');
    if (pos && ($('tasReviewImage')?.style.display === 'none' || !$('tasReviewImage')?.style.display)) {
      pos.textContent = `review: ${tasReviewFrames.length} frames recorded`;
    }
    const endState = lastBridgeState || {};
    const startF = Number(endState.tasAttemptStartFrame);
    const rawEndF = Number(endState.tasAttemptEndFrame);
    const logicalEndF = Number(endState._logicalEndFrame);
    const endF = (Number.isFinite(logicalEndF) && logicalEndF > 0) ? logicalEndF : rawEndF;
    const totalGameFrames = (Number.isFinite(startF) && startF >= 0 && Number.isFinite(endF) && endF >= 0)
      ? (endF - startF + 1)
      : null;
    if (totalGameFrames != null) {
      const note = (Number.isFinite(logicalEndF) && logicalEndF > 0 && Number.isFinite(rawEndF)) ? ` (raw cutscene end ${rawEndF}, adjusted to ${logicalEndF})` : '';
      setStatus(`TAS attempt finished. Recorded ${tasReviewFrames.length} visual frames (game frame span: ${totalGameFrames})${note}. Click Review TAS Attempt to inspect.`);
    } else if (tasReviewFrames.length > 0) {
      setStatus(`TAS attempt finished. Recorded ${tasReviewFrames.length} frames. Click Review TAS Attempt to inspect.`);
    }
  }

  function stopTasReviewCapture(clearLoop = true) {
    if (tasReviewTimer) { clearInterval(tasReviewTimer); tasReviewTimer = 0; }
    if (tasReviewRaf) { cancelAnimationFrame(tasReviewRaf); tasReviewRaf = 0; }
    if (clearLoop) tasReviewLoopPromise = null;
  }

  function captureReviewFrame(st, force) {
    try {
      // RAF capture loop owns recording while active.
      if (!force && tasReviewRaf) return;
      const p = document.querySelector('ruffle-player');
      const sr = p && p.shadowRoot;
      const c = sr && sr.querySelector('canvas');
      if (!c) { tasReviewLastError = 'no canvas'; return; }
      const frame = Number(st && st.frame);
      const hasFrame = Number.isFinite(frame) && frame >= 0;
      const last = tasReviewFrames[tasReviewFrames.length - 1];
      // When driven by RAF (force), capture every tick; bridge frame labels may be stale between polls.
      // When driven by state polls, avoid duplicate captures for the same reported game frame.
      if (!force && hasFrame && last && last.frame === frame) return;
      let src = '';
      const snap = document.createElement('canvas');
      snap.width = 480; snap.height = 350;
      const ctx = snap.getContext('2d', { alpha: false });
      ctx.drawImage(c, 0, 0, snap.width, snap.height);
      try { src = snap.toDataURL('image/jpeg', 0.35); } catch (_) { src = ''; }
      const frameLabel = hasFrame ? frame : ((last && Number.isFinite(last.frame)) ? last.frame : -1);
      const startFrame = Number(st && st.tasAttemptStartFrame);
      const rel = (Number.isFinite(startFrame) && startFrame >= 0 && frameLabel >= 0) ? (frameLabel - startFrame) : tasReviewSeq;
      tasReviewFrames.push({ frame: frameLabel, rel, src, seq: tasReviewSeq++ });
      tasReviewLastError = '';
      if (tasReviewFrames.length > 12000) tasReviewFrames.shift();
      const pos = $('tasReviewPos');
      if (pos && ($('tasReviewImage')?.style.display === 'none' || !$('tasReviewImage')?.style.display)) {
        pos.textContent = `review: ${tasReviewFrames.length} frames recorded`;
      }
    } catch (e) { tasReviewLastError = String(e && e.message || e); }
  }

  function showReviewFrame(index) {
    if (!tasReviewFrames.length) return;
    const i = Math.max(0, Math.min(index, tasReviewFrames.length - 1));
    tasReviewIndex = i;
    const f = tasReviewFrames[i];
    const img = $('tasReviewImage');
    if (img) { img.src = f.src; img.style.display = 'block'; }
    const pos = $('tasReviewPos');
    if (pos) pos.textContent = `review frame: ${i + 1}/${tasReviewFrames.length} (game ${f.frame}, rel ${f.rel})`;
  }

  function formatAttemptMs(ms) {
    if (ms == null || !isFinite(ms) || ms < 0) return '-';
    return (ms / 1000).toFixed(3) + 's';
  }

  function renderTasAttempt(state) {
    const statusEl = $('tasAttemptStatus');
    const logEl = $('tasAttemptLog');
    const st = state || {};
    const active = !!st.tasAttemptActive;
    const start = Number.isFinite(Number(st.tasAttemptStartFrame)) ? Number(st.tasAttemptStartFrame) : -1;
    const endRaw = Number.isFinite(Number(st.tasAttemptEndFrame)) ? Number(st.tasAttemptEndFrame) : -1;
    const logicalEnd = Number.isFinite(Number(st._logicalEndFrame)) ? Number(st._logicalEndFrame) : (Number.isFinite(tasReviewLogicalEndFrame) ? tasReviewLogicalEndFrame : NaN);
    const offset = Math.max(0, parseInt(($('tasEndOffsetFrames') && $('tasEndOffsetFrames').value) || '90', 10) || 0);
    const end = (Number.isFinite(logicalEnd) && logicalEnd >= 0)
      ? logicalEnd
      : ((endRaw >= 0 && start >= 0 && (endRaw - start) > offset + 30) ? (endRaw - offset) : endRaw);
    const startMs = Number(st.tasAttemptStartMs);
    const endMs = Number(st.tasAttemptEndMs);
    const nowMs = Number(st.bridgeTimeMs || Date.now());
    const relNow = start >= 0 ? ((Number(st.frame) || 0) - start) : -1;
    const elapsedMsRaw = start >= 0 ? ((endRaw >= 0 && isFinite(endMs) && isFinite(startMs)) ? (endMs - startMs) : (isFinite(startMs) ? Math.max(0, nowMs - startMs) : -1)) : -1;
    const frameSpan = (endRaw >= 0 && start >= 0) ? (endRaw - start) : 0;
    const endSpan = (end >= 0 && start >= 0) ? (end - start) : 0;
    let elapsedMs = (isFinite(elapsedMsRaw) && frameSpan > 0 && endSpan >= 0 && endSpan !== frameSpan)
      ? Math.max(0, elapsedMsRaw * (endSpan / frameSpan))
      : elapsedMsRaw;
    // Sanity checks: adjusted time must be feasible.
    if (isFinite(elapsedMsRaw) && elapsedMsRaw >= 0) elapsedMs = Math.min(elapsedMs, elapsedMsRaw);
    if (isFinite(elapsedMs) && elapsedMs < 0) elapsedMs = 0;
    // Also ensure not earlier than last known log timestamp when possible.
    try {
      const log = Array.isArray(st.tasAttemptLog) ? st.tasAttemptLog : [];
      for (let i = log.length - 1; i >= 0; i--) {
        const e = log[i]; const r = Number(e && e.rel); const m = Number(e && e.ms);
        if (Number.isFinite(r) && Number.isFinite(m) && r <= endSpan) { if (elapsedMs < m) elapsedMs = m; break; }
        if (Number.isFinite(m) && m >= 0 && elapsedMs < m && end >= endRaw) { /* ignore */ }
      }
    } catch (_) {}
    if (statusEl) {
      let msg = 'TAS attempt: idle';
      if (active && start < 0) msg = 'TAS attempt: armed (waiting for first cutscene)...';
      else if (active && start >= 0) msg = `TAS attempt: running | startFrame=${start} frame=${relNow} time=${formatAttemptMs(elapsedMsRaw)}`;
      else if (!active && end >= 0) msg = `TAS attempt: complete | spaceEntryFrame=${end - start} time=${formatAttemptMs(elapsedMs)} (raw cutscene ${endRaw - start})`;
      statusEl.textContent = msg;
    }
    if (logEl) {
      const log = Array.isArray(st.tasAttemptLog) ? st.tasAttemptLog : [];
      const lines = [];
      if (start >= 0) {
        const totalFrames = (end >= 0 ? (end - start) : (relNow >= 0 ? relNow : 0));
        lines.push(`TAS ATTEMPT ${end >= 0 ? 'COMPLETE' : (active ? 'RUNNING' : 'STOPPED')}`);
        lines.push(`Start frame (global): ${start}`);
        if (end >= 0) lines.push(`Space-entry frame (global): ${end}${endRaw !== end ? ` (raw cutscene end: ${endRaw}, offset ${offset}f)` : ''}`);
        lines.push(`Elapsed (to space entry): ${totalFrames} frames (${formatAttemptMs(elapsedMs)})`);
        lines.push('');
      }
      for (const e of log) {
        const rel = (e && e.rel != null && isFinite(Number(e.rel))) ? Number(e.rel) : null;
        const ms = (e && e.ms != null && isFinite(Number(e.ms))) ? Number(e.ms) : null;
        // Hide entries after the selected end frame to keep report consistent.
        if (end >= 0 && start >= 0 && rel != null && rel > (end - start)) continue;
        const frameLabel = rel == null ? `Frame ?` : `Frame ${rel}`;
        const timeLabel = ms == null ? '' : ` (${formatAttemptMs(ms)})`;
        lines.push(`${frameLabel}${timeLabel} | ${String(e && e.text || '')}`);
      }
      const next = lines.join('\n');
      if (logEl.value !== next) {
        logEl.value = next;
        logEl.scrollTop = logEl.scrollHeight;
      }
    }
  }

  async function plannerStop() {
    if (obsTraceActive) obsTraceAbort = true;
    if (attemptBatchRunning) requestAttemptBatchStop();
    try { cancelActiveShopSequence(); } catch (_) {}
    try { tasEmitEvent('planner', { reason: 'stop' }); } catch (_) {}
    tasReviewRecording = false;
    stopTasReviewCapture();
    if (tasReviewPrevSpeed != null) {
      try { if ($('speedSelect')) $('speedSelect').value = String(tasReviewPrevSpeed); if (player) player.playbackRate = Number(tasReviewPrevSpeed) || 1; } catch (_) {}
      tasReviewPrevSpeed = null;
    }
    if (!hasBridge()) return;
    await callBridge('TAS_stopDayPlanner');
    try { await callBridge('TAS_stopTasAttempt'); } catch (_) {}
    setStatus('Day planner stopped');
    setTimeout(refreshBridgeState, 100);
  }

  async function plannerClear() {
    if ($('plannerText')) { $('plannerText').value = ''; try { refreshPlannerRecommendations(); } catch (_) {} }
    if (!hasBridge()) { updatePlannerStatus(null); return; }
    await callBridge('TAS_clearDayPlanner');
    setStatus('Day planner cleared');
    setTimeout(refreshBridgeState, 100);
  }

  function plannerLoadFile(file) {
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => { if ($('plannerText')) { $('plannerText').value = String(reader.result || ''); try { refreshPlannerRecommendations(); } catch (_) {} } setStatus('Planner file loaded: ' + file.name); };
    reader.readAsText(file);
  }
  // Export the current Day Planner text as a plain-text .tasplan file that
  // Load File can read back. Does not touch the game/SWF or run the planner.
  function exportPlannerFile() {
    const ta = $('plannerText');
    const text = ta ? String(ta.value || '') : '';
    const used = text.split(/\r?\n/).filter(s => s.trim()).length;
    const d = new Date();
    const p2 = (n) => String(n).padStart(2, '0');
    const stamp = String(d.getFullYear()) + p2(d.getMonth() + 1) + p2(d.getDate()) + '-' + p2(d.getHours()) + p2(d.getMinutes()) + p2(d.getSeconds());
    const filename = 'ltf3-planner-' + stamp + '.tasplan';
    const blob = new Blob([text], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    a.style.display = 'none';
    document.body.appendChild(a);
    try { a.click(); } finally {
      try { document.body.removeChild(a); } catch (_) {}
      setTimeout(() => { try { URL.revokeObjectURL(url); } catch (_) {} }, 1500);
    }
    setStatus('Planner exported to ' + filename + ' (' + used + ' line' + (used === 1 ? '' : 's') + ').');
    return { ok: true, filename, text, lines: used };
  }

  // -------------------------------------------------------------------------
  // System 1 first version: obstacle-free trace + retroactive obstacle Monte
  // Carlo probability estimate (web/obstacle-sim.js). The live-game trace mode
  // is explicit opt-in (obsTraceFree checkbox), disables obstacle spawning only
  // while capturing, and restores spawning afterward. Not a TAS-valid mode.
  // -------------------------------------------------------------------------
  let obsLastTrace = null;
  let obsLastEstimate = null;
  let obsTraceActive = false;
  let obsTraceAbort = false;

  function obsSetStatus(msg) { const el = $('obsStatus'); if (el) el.textContent = msg; }

  function obsMetaFromFields(mf) {
    const f = mf || {};
    const meta = {
      mode: f.mode !== undefined ? String(f.mode) : '',
      spaceAlt: f.spaceAlt !== undefined ? Number(f.spaceAlt) : NaN,
      ground: f.ground !== undefined ? Number(f.ground) : 1000,
      obstacleSizeMult: f.obstacleSizeMult !== undefined ? Number(f.obstacleSizeMult) : 1,
      obstaclesMult: f.obstaclesMult !== undefined ? Number(f.obstaclesMult) : 1,
      obstacleMassMult: f.obstacleMassMult !== undefined ? Number(f.obstacleMassMult) : NaN,
      playerMass: f.playerMass !== undefined ? Number(f.playerMass) : NaN,
      power4: f.power4 === '1' || f.power4 === 1 || f.power4 === true,
      clock: f.clock !== undefined ? Number(f.clock) : NaN,
      obs: f.obs !== undefined ? Number(f.obs) : NaN
    };
    if (!Number.isFinite(meta.ground)) meta.ground = 1000;
    if (!Number.isFinite(meta.obstacleSizeMult) || !(meta.obstacleSizeMult > 0)) meta.obstacleSizeMult = 1;
    if (!Number.isFinite(meta.obstaclesMult) || !(meta.obstaclesMult > 0)) meta.obstaclesMult = 1;
    return meta;
  }

  function obsEstimateFromLast(overrides) {
    if (!window.ObstacleSim) { obsSetStatus('simulator not loaded (web/obstacle-sim.js missing)'); return null; }
    if (!obsLastTrace) { obsSetStatus('no trace yet: run an obstacle-free trace or load trace JSON'); return null; }
    const ov = overrides || {};
    const trials = Math.max(1, Math.min(100000, Math.floor(Number($('obsTrials') ? $('obsTrials').value : 2000) || 2000)));
    const seed = Math.max(0, Math.floor(Number($('obsSeed') ? $('obsSeed').value : 12345) || 12345));
    const goalRaw = Number($('obsGoal') ? $('obsGoal').value : NaN);
    const goalHeight = (Number.isFinite(goalRaw) && goalRaw > 0) ? goalRaw : undefined;
    const conservative = $('obsConservative') ? !!$('obsConservative').checked : false;
    const softPenalty = $('obsSoftPenalty') ? !!$('obsSoftPenalty').checked : false;
    let res;
    try {
      res = window.ObstacleSim.estimate({
        trace: obsLastTrace.rows,
        meta: obsLastTrace.meta,
        trials, seed, conservative, softPenalty, goalHeight,
        shapeFill: ov.shapeFill
      });
    } catch (e) {
      obsSetStatus('estimate failed: ' + String((e && e.message) || e));
      const t = $('obsResults'); if (t) t.value = 'Estimate failed: ' + String((e && e.message) || e);
      return null;
    }
    obsLastEstimate = res;
    const report = window.ObstacleSim.formatReport(res);
    const t = $('obsResults'); if (t) { t.value = report; t.scrollTop = 0; }
    obsSetStatus('trials=' + res.trials + ' | cleanPeak=' + res.peakHeight.toFixed(0) + ' / goal=' + res.goalHeight +
      ' | noHit=' + (res.pSuccessNoHit * 100).toFixed(1) + '% | noHard=' + (res.pSuccessNoHard * 100).toFixed(1) + '%');
    return res;
  }

  function obsStopTrace() {
    obsTraceAbort = true;
    obsSetStatus('stopping obstacle-free trace...');
    try { plannerStop(); } catch (_) {}
  }

  async function runObstacleTraceAndEstimate() {
    if (!window.ObstacleSim) { obsSetStatus('simulator not loaded'); return null; }
    if (!$('obsTraceFree') || !$('obsTraceFree').checked) {
      obsSetStatus('enable "Obstacle-free trace mode" checkbox first (warning: disables obstacles in the live game)');
      setStatus('System 1: enable the Obstacle-free trace mode checkbox first.');
      return null;
    }
    if (!hasBridge()) { obsSetStatus('bridge not connected (load the SWF first)'); return null; }
    if (obsTraceActive) { obsSetStatus('obstacle-free trace already running'); return null; }
    const planText = $('plannerText') ? String($('plannerText').value || '') : '';
    const lines = planText.split(/\r?\n/).map(s => s.trim()).filter(s => s && !s.startsWith('#') && !s.startsWith('//'));
    const dayLines = lines.filter(l => /^DAY\b/i.test(l));
    if (dayLines.length !== 1) {
      obsSetStatus('planner needs exactly one DAY line for a System 1 trace (found ' + dayLines.length + ')');
      return null;
    }
    obsTraceActive = true;
    obsTraceAbort = false;
    obsSetStatus('starting obstacle-free trace...');
    setStatus('System 1: obstacle-free trace mode ON (obstacles disabled; not a valid TAS).');
    let restored = false;
    let flightMetaRaw = null;
    let preSpaceAlt = 0, preGround = 1000, preMode = '';
    const restore = async () => {
      if (restored) return;
      restored = true;
      try { await tasObstaclesCall('clear'); } catch (_) {}
      try { await tasObstaclesCall('on'); } catch (_) {}
    };
    try {
      // Capture mode/spaceAlt/ground before the day starts as a fallback for
      // space-reached detection even if the flight ends before the first
      // in-flight meta poll.
      try { const preMeta = parseShopResult(await tasObstaclesCall('meta')); if (preMeta.ok) { const pf = preMeta.fields || {}; if (Number(pf.spaceAlt) > 0) preSpaceAlt = Number(pf.spaceAlt); if (Number.isFinite(Number(pf.ground))) preGround = Number(pf.ground); if (pf.mode) preMode = String(pf.mode); } } catch (_) {}
      await tasObstaclesCall('clear');
      await tasObstaclesCall('off');
      await tasObstaclesCall('traceclear');
      await tasObstaclesCall('tracestart');
      window.__tasPlannerLog = null;
      window.__tasPlannerError = null;
      window.__tasPlannerRunning = false;
      window.__tasPlannerArmed = null;
      const runP = plannerRun();
      if (runP && typeof runP.catch === 'function') runP.catch(e => { window.__tasPlannerError = String((e && e.message) || e); });
      const t0 = Date.now();
      let plannerDone = false, dayStarted = false, finished = false, lastErr = '', finishReason = '';
      let spaceAlt = preSpaceAlt, ground = preGround;
      while (Date.now() - t0 < 180000) {
        if (obsTraceAbort) throw new Error('stopped by user');
        const pl = {
          armed: !!window.__tasPlannerArmed,
          running: !!window.__tasPlannerRunning,
          log: window.__tasPlannerLog,
          err: window.__tasPlannerError
        };
        if (pl.err) throw new Error('planner error: ' + pl.err);
        if (pl.log && !pl.running && !pl.armed) {
          const bad = Array.isArray(pl.log) ? pl.log.find(l => l && l.ok === false) : null;
          if (bad) throw new Error('planner failed: ' + (bad.msg || bad.line || 'unknown'));
          plannerDone = true;
        }
        const dres = parseShopResult(await tasDayCall('state', '', '', ''));
        const sres = parseShopResult(await tasShopCall('state', '', '', ''));
        const obsRes = parseShopResult(await tasObstaclesCall('state', '', '', ''));
        const df = dres.fields || {};
        const sf = sres.fields || {};
        const of = obsRes.fields || {};
        if (df.ticking === '1' || of.ticking === '1') {
          dayStarted = true;
          if (!flightMetaRaw) {
            flightMetaRaw = await tasObstaclesCall('meta');
            const mfr = parseShopResult(flightMetaRaw);
            if (mfr.ok) {
              const fm = mfr.fields || {};
              if (Number(fm.spaceAlt) > 0) spaceAlt = Number(fm.spaceAlt);
              if (Number.isFinite(Number(fm.ground))) ground = Number(fm.ground);
            }
          }
        }
        if (df.takeoff !== undefined && Number(df.takeoff) >= 0) dayStarted = true;
        let reachedSpace = false;
        if (dayStarted && obsRes.ok) {
          const py = Number(of.y);
          if (spaceAlt > 0 && Number.isFinite(py) && (ground - py) >= spaceAlt - 1e-6) reachedSpace = true;
        }
        // Flight-end signals:
        //  - altitude reached spaceAltitude (space mini-game has no ResultScreen
        //    and never sets _tasFlightDone)
        //  - normal result detected/advanced (resultSeen/flightDone)
        //  - active player/engine gone after the flight (shop, ending, etc.)
        //  - back in the shop with no ticking player after DAY was launched
        const atShop = sf.screen === 'shop' && df.ticking !== '1';
        const engineGone = !obsRes.ok && dayStarted;
        const flightOver = reachedSpace || df.flightDone === '1' || df.resultSeen === '1' || engineGone || atShop;
        lastErr = 'plannerDone=' + plannerDone + ' dayStarted=' + dayStarted + ' ticking=' + (df.ticking || of.ticking || '?') +
          ' flightDone=' + (df.flightDone || '?') + ' resultSeen=' + (df.resultSeen || '?') +
          ' reachedSpace=' + (reachedSpace ? 1 : 0) + ' engineGone=' + (engineGone ? 1 : 0) +
          ' screen=' + (sf.screen || '?') + ' phase=' + (df.phase || '?');
        if (plannerDone && flightOver && (dayStarted || df.phase === 'complete')) {
          finished = true;
          finishReason = reachedSpace ? 'reached-space' : (df.flightDone === '1' ? 'flightDone' : (df.resultSeen === '1' ? 'resultSeen' : (engineGone ? 'engine-gone' : 'shop')));
          break;
        }
        await sleep(150);
      }
      if (!finished) throw new Error('timed out waiting for flight result (' + lastErr + ')');
      // Let the trace record the finishing frame/goal crossing before stopping
      // (important for space transitions and result screens).
      await sleep(250);
      await tasObstaclesCall('tracestop');
      const dumpRaw = await tasObstaclesCall('tracedump');
      const hitsRaw = await tasObstaclesCall('hits');
      const metaRaw = flightMetaRaw || await tasObstaclesCall('meta');
      await restore();
      const sim = window.ObstacleSim;
      const df = sim.parseKeyValues(dumpRaw);
      const mf = sim.parseKeyValues(metaRaw);
      const rows = sim.parseTraceInput(dumpRaw);
      if (!rows.length) throw new Error('trace dump empty (' + String(dumpRaw).slice(0, 120) + ')');
      obsLastTrace = {
        version: 1,
        capturedAt: new Date().toISOString(),
        meta: obsMetaFromFields(mf),
        rows: rows,
        rowsCount: rows.length,
        dumpLines: Number(df.lines || 0),
        hits: hitsRaw,
        finishReason: finishReason || '',
        source: 'live-trace'
      };
      if (obsLastTrace.meta && !(Number(obsLastTrace.meta.spaceAlt) > 0) && preSpaceAlt > 0) obsLastTrace.meta.spaceAlt = preSpaceAlt;
      if (obsLastTrace.meta && !(Number(obsLastTrace.meta.ground) >= 0) && Number.isFinite(preGround)) obsLastTrace.meta.ground = preGround;
      if (obsLastTrace.meta && !obsLastTrace.meta.mode && preMode) obsLastTrace.meta.mode = preMode;
      window.__tasObstacleTrace = obsLastTrace;
      const res = obsEstimateFromLast();
      if (res) {
        setStatus('System 1 estimate ready: ' + (res.cleanReachesGoal
          ? ('P(no hit)=' + (res.pSuccessNoHit * 100).toFixed(2) + '%, P(no hard hit)=' + (res.pSuccessNoHard * 100).toFixed(2) + '%')
          : 'clean trace peaks below goal (success 0%)'));
      }
      return res;
    } catch (e) {
      const msg = String((e && e.message) || e);
      try { await tasObstaclesCall('tracestop'); } catch (_) {}
      obsSetStatus('trace failed: ' + msg);
      setStatus('System 1 trace failed: ' + msg);
      return null;
    } finally {
      await restore();
      obsTraceActive = false;
      obsTraceAbort = false;
    }
  }

  function obsLoadTraceData(obj, sourceName) {
    if (!window.ObstacleSim) throw new Error('simulator not loaded');
    let meta = null, rows = [];
    if (typeof obj === 'string') {
      rows = window.ObstacleSim.parseTraceInput(obj);
      meta = {};
    } else if (Array.isArray(obj)) {
      rows = window.ObstacleSim.parseTraceInput(obj);
      meta = {};
    } else if (obj && typeof obj === 'object') {
      meta = obj.meta && typeof obj.meta === 'object' ? obj.meta : {};
      if (Array.isArray(obj.rows)) rows = window.ObstacleSim.parseTraceInput(obj.rows);
      else if (typeof obj.trace === 'string') rows = window.ObstacleSim.parseTraceInput(obj.trace);
      else if (Array.isArray(obj.trace)) rows = window.ObstacleSim.parseTraceInput(obj.trace);
      else if (typeof obj.rawDump === 'string') rows = window.ObstacleSim.parseTraceInput(obj.rawDump);
      else if (typeof obj.traceRaw === 'string') rows = window.ObstacleSim.parseTraceInput(obj.traceRaw);
    }
    if (!rows.length) throw new Error('no trace rows in loaded data');
    const normMeta = Object.assign({ mode: '', spaceAlt: NaN, ground: 1000, obstacleSizeMult: 1, obstaclesMult: 1 }, meta);
    if (!(Number(normMeta.spaceAlt) > 0)) {
      const goalRaw = Number($('obsGoal') ? $('obsGoal').value : NaN);
      if (Number.isFinite(goalRaw) && goalRaw > 0) normMeta.spaceAlt = goalRaw;
    }
    obsLastTrace = {
      version: 1,
      capturedAt: (obj && obj.capturedAt) || new Date().toISOString(),
      meta: normMeta,
      rows: rows,
      rowsCount: rows.length,
      hits: obj && obj.hits ? obj.hits : '',
      source: 'loaded:' + (sourceName || 'trace')
    };
    window.__tasObstacleTrace = obsLastTrace;
    return obsLastTrace;
  }

  function obsLoadTraceFile(file) {
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const text = String(reader.result || '');
        let obj;
        try { obj = JSON.parse(text); } catch (_) { obj = text; }
        obsLoadTraceData(obj, file.name);
        obsSetStatus('loaded trace: ' + obsLastTrace.rowsCount + ' rows');
        obsEstimateFromLast();
      } catch (e) {
        obsSetStatus('load failed: ' + String((e && e.message) || e));
      }
    };
    reader.readAsText(file);
  }

  function obsExportLastTrace() {
    if (!obsLastTrace) { obsSetStatus('no trace to export'); return; }
    downloadJson('ltf3-obstacle-trace.json', {
      version: 1,
      capturedAt: obsLastTrace.capturedAt,
      meta: obsLastTrace.meta,
      rows: obsLastTrace.rows,
      hits: obsLastTrace.hits
    });
    obsSetStatus('exported last trace (' + obsLastTrace.rowsCount + ' rows)');
  }

  const DAY_NO_INPUT = new Set(['coil', 'omegaCoil', 'launchPad', 'emptyLauncher']);
  const DAY_CLICK = new Set(['slingshot', 'catapult', 'kickstarter', 'bazooka', 'grenade', 'russianRoulette']);
  const DAY_SPECIAL = new Set(['tiltCannon', 'bigBertha', 'cannonPowder', 'steamLauncher', 'ufo', 'orbital']);
  const DAY_ANGLE = new Set(['tiltCannon', 'bigBertha']);
  const DAY_RANDOM = new Set(['russianRoulette', 'explosive', 'nuclearReactor']);

  function dayVirtualKey(ev) {
    const map = {
      KeyW: 87, ArrowUp: 38, KeyZ: 90, KeyS: 83, ArrowDown: 40,
      KeyA: 65, ArrowLeft: 37, KeyQ: 81, KeyD: 68, ArrowRight: 39,
      Digit1: 49, Digit2: 50, Digit3: 51, Digit4: 52,
      Numpad1: 49, Numpad2: 50, Numpad3: 51, Numpad4: 52,
      Enter: 13, NumpadEnter: 13, KeyF: 70, KeyG: 71,
      Escape: 27, F7: 118, F8: 119, Space: 32, MouseLeft: -3,
    };
    if (ev && Number.isFinite(Number(ev.key)) && String(ev.key || '').length <= 3) return Number(ev.key) | 0;
    if (ev && map[ev.code] !== undefined) return map[ev.code];
    if (ev && Number.isFinite(Number(ev.keyCode)) && Number(ev.keyCode) > 0) return Number(ev.keyCode) | 0;
    return 90;
  }

  function normalizeDayEvents(raw) {
    let src = raw;
    if (!Array.isArray(src) && raw && Array.isArray(raw.events)) src = raw.events;
    if (!Array.isArray(src)) throw new Error('DAY events must be a JSON array');
    return src.map((ev) => {
      const type = String(ev && ev.type ? ev.type : 'down').toLowerCase();
      const out = {
        frame: Math.max(0, Number(ev && ev.frame) || 0) | 0,
        type: (type === 'up' || type === 'click' || type === 'hold') ? type : 'down',
        key: dayVirtualKey(ev),
      };
      if (out.type === 'hold') out.frames = Math.max(1, Number(ev && ev.frames) || 1) | 0;
      return out;
    });
  }

  function updateDayUi() {
    const random = !!$('dayRandom')?.checked;
    const launcher = random ? ($('dayRandomLauncher')?.value || '') : ($('dayLauncher')?.value || '');
    const isRr = random && launcher === 'russianRoulette';
    const angleEnabled = !!$('dayAngleEnabled')?.checked;
    const autoAngle = !random && DAY_ANGLE.has(launcher) && angleEnabled;
    const special = !random && DAY_SPECIAL.has(launcher) && !autoAngle;
    const click = isRr || (!random && DAY_CLICK.has(launcher));
    const randomRow = $('dayRandomRow');
    const clickRow = $('dayClickRow');
    const specialRow = $('daySpecialRow');
    if (randomRow) randomRow.style.display = random ? '' : 'none';
    if (clickRow) clickRow.style.display = click ? '' : 'none';
    if (specialRow) specialRow.style.display = special ? '' : 'none';
    const outcomeLabel = $('dayOutcome')?.closest('label');
    const cutsceneLabel = $('dayCutscene')?.closest('label');
    if (outcomeLabel) outcomeLabel.style.display = isRr ? '' : 'none';
    if (cutsceneLabel) cutsceneLabel.style.display = random && !isRr ? '' : 'none';
    updateAngleStatus(lastBridgeState);
  }

  function recordDayEvents() {
    let events = [];
    try { events = JSON.parse(inputLogEl.value || '[]'); } catch (_) { throw new Error('Timeline input log is not valid JSON'); }
    if (!Array.isArray(events) || events.length === 0) throw new Error('No recorded inputs in the timeline');
    const src = events
      .filter((e) => e && !e.repeat && (e.type === 'down' || e.type === 'up'))
      .map((e) => ({ frame: Math.max(0, Number(e.frame) || 0) | 0, type: e.type, key: dayVirtualKey(e) }))
      .sort((a, b) => a.frame - b.frame || (a.type === 'up' ? 1 : -1));
    if (!src.length) throw new Error('No key down/up events in the timeline');
    const dayRelative = events.every((e) => e && e.dayRelative === true);
    const first = dayRelative ? 0 : src.reduce((m, e) => Math.min(m, e.frame), Number.MAX_SAFE_INTEGER);
    const used = new Array(src.length).fill(false);
    const out = [];
    for (let i = 0; i < src.length; i++) {
      if (used[i]) continue;
      const e = src[i];
      const rel = (e.frame - first) | 0;
      if (e.type === 'down') {
        let upIdx = -1;
        for (let j = i + 1; j < src.length; j++) {
          if (used[j] || src[j].type !== 'up' || src[j].key !== e.key) continue;
          if (src[j].frame >= e.frame) { upIdx = j; break; }
        }
        if (upIdx >= 0) {
          used[upIdx] = true;
          const frames = Math.max(1, (src[upIdx].frame - e.frame) | 0);
          out.push({ frame: rel, type: 'hold', key: e.key, frames });
          continue;
        }
      }
      out.push({ frame: rel, type: e.type === 'up' ? 'up' : 'down', key: e.key });
    }
    if (!out.length) throw new Error('No key down/up events in the timeline');
    const el = $('dayEvents');
    if (el) el.value = JSON.stringify(out, null, 2);
    const status = $('dayEventStatus');
    const manualAnchor = events.some((e) => e && e.dayAnchorKind === 'manual');
    if (status) status.textContent = dayRelative
      ? 'Imported ' + out.length + ' launcher events. Holds include their full frame span; frames are relative to the ' + (manualAnchor ? 'manual day start' : 'launcher-ready frame') + '.'
      : 'Imported ' + out.length + ' launcher events. Holds include their full frame span; frames are relative to the first recorded event.';
  }

  function buildDayLine() {
    const random = !!$('dayRandom')?.checked;
    const launcher = random ? ($('dayRandomLauncher')?.value || '') : ($('dayLauncher')?.value || '');
    if (random && !DAY_RANDOM.has(launcher)) throw new Error('Choose Russian Roulette, Explosives, or Nuclear Reactor');
    const isRr = random && launcher === 'russianRoulette';
    const angleEnabled = !!$('dayAngleEnabled')?.checked;
    const autoAngle = !random && DAY_ANGLE.has(launcher) && angleEnabled;
    const special = !random && DAY_SPECIAL.has(launcher) && !autoAngle;
    const click = isRr || (!random && DAY_CLICK.has(launcher));
    const cfg = { launcher, mode: special ? 'special' : (click ? 'click' : 'none') };
    if (random) {
      cfg.random = true;
      cfg.randomLauncher = launcher;
      if (isRr) cfg.outcome = $('dayOutcome')?.value || 'killer';
      else cfg.cutscene = 'fastest';
    }
    if (click) {
      cfg.clicks = Number($('dayClicks')?.value) || 0;
      cfg.offset = Number($('dayOffset')?.value) || 0;
      cfg.hold = Math.max(1, Number($('dayHold')?.value) || 1);
      cfg.gap = Math.max(1, Number($('dayGap')?.value) || cfg.hold + 1);
      cfg.key = Number($('dayKey')?.value) || 90;
    }
    if (special) {
      const raw = JSON.parse($('dayEvents')?.value || '[]');
      cfg.events = normalizeDayEvents(raw);
      if (!cfg.events.length) throw new Error('Special launcher needs at least one DAY event');
    }
    if ($('dayAngleEnabled')?.checked) {
      const angle = Number($('dayAngle')?.value);
      if (!Number.isFinite(angle)) throw new Error('Enter a valid tilt launcher angle');
      cfg.angle = angle;
    }
    if ($('dayPilotEnabled')?.checked) {
      const tiltRaw = $('dayPilotTilt')?.value;
      const tilt = tiltRaw === '' ? 0 : Number(tiltRaw);
      const pilotCfg = { enabled: true, tilt: Number.isFinite(tilt) ? tilt : 0, boostOnStart: !!$('dayPilotBoostStart')?.checked, boosts: getPilotBoostValue(), boostMode: ($('dayPilotBoostMode')?.value || 'tap'), boostDuration: Number($('dayPilotBoostDur')?.value) || 20 };
      const hk = $('dayPilotHeightK')?.value; if (hk !== '' && Number.isFinite(Number(hk))) pilotCfg.heightK = Number(hk);
      const tm = $('dayPilotTime')?.value; if (tm !== '' && Number.isFinite(Number(tm))) pilotCfg.time = Number(tm);
      if ($('dayPilotFuel')?.checked) pilotCfg.fuel = true;
      const sp = $('dayPilotSpeed')?.value; if (sp !== '' && Number.isFinite(Number(sp))) pilotCfg.speed = Number(sp);
      cfg.pilot = pilotCfg;
    }
    if ($('dayAbortEnabled')?.checked) {
      const after = Number($('dayAbortAfter')?.value);
      cfg.abort = { enabled: true, after: Number.isFinite(after) ? (after | 0) : 50 };
    }
    return 'DAY ' + JSON.stringify(cfg);
  }

  function addDayLine() {
    const line = buildDayLine();
    const el = $('plannerText');
    if (!el) return;
    const current = el.value || '';
    el.value = current + (current && !current.endsWith('\n') ? '\n' : '') + line + '\n';
    try { refreshPlannerRecommendations(); } catch (_) {}
    setStatus('Added DAY line: ' + line);
  }

  function sleep(ms) { return new Promise(r => setTimeout(r, ms)); }

  function nextRecordFrame() {
    if (!recordDayArmed || !recordDayStarted || recordAnchorFrame < 0) return null;
    const known = Math.max(0, Math.floor(frame - recordAnchorFrame + 1));
    const target = Math.max(known, recordNextFrame);
    recordNextFrame = target + 1;
    return target;
  }

  function normalizeKeyEvent(e, relFrame) {
    return {
      frame: relFrame,
      type: e.type === 'keydown' ? 'down' : 'up',
      code: e.code,
      key: e.key,
      keyCode: e.keyCode || e.which || 0,
      repeat: !!e.repeat,
      dayRelative: true,
      dayAnchorKind: recordAnchorKind,
    };
  }

  function onKey(e) {
    if (!player) return;
    const tag = (e.target && e.target.tagName) || '';
    if (tag === 'TEXTAREA' || tag === 'INPUT' || tag === 'SELECT') return;
    if (!recording) return;
    if (!recordDayStarted) {
      setStatus('Waiting for DAY to become ready; pre-day inputs are ignored');
      return;
    }
    if (e.type === 'keydown' && e.repeat) return;
    if (e.type !== 'keydown' && e.type !== 'keyup') return;
    const relFrame = nextRecordFrame();
    if (relFrame === null) return;
    const ev = normalizeKeyEvent(e, relFrame);
    if (ev.type === 'up') {
      for (let i = inputEvents.length - 1; i >= 0; i--) {
        const down = inputEvents[i];
        if (down && down.type === 'down' && down.code === ev.code) {
          ev.heldFrames = Math.max(1, ev.frame - Number(down.frame || 0));
          break;
        }
      }
    }
    inputEvents.push(ev);
    syncUi();
  }

  function domCodeToKeyCode(ev) {
    const explicit = Number(ev && (ev.keyCode !== undefined ? ev.keyCode : ev.which));
    if (Number.isFinite(explicit) && explicit > 0) return explicit | 0;
    const code = String((ev && ev.code) || '');
    if (/^Digit[0-9]$/.test(code)) return 48 + Number(code.slice(5));
    if (/^Key[A-Z]$/.test(code)) return code.charCodeAt(3);
    if (/^Numpad[0-9]$/.test(code)) return 96 + Number(code.slice(6));
    const map = {
      Enter: 13, NumpadEnter: 13, Escape: 27, Esc: 27, Space: 32, Tab: 9, Backspace: 8,
      ShiftLeft: 16, ShiftRight: 16, ControlLeft: 17, ControlRight: 17, AltLeft: 18, AltRight: 18,
      ArrowLeft: 37, ArrowUp: 38, ArrowRight: 39, ArrowDown: 40,
      Comma: 188, Period: 190, Slash: 191, Semicolon: 186, Quote: 222, BracketLeft: 219, BracketRight: 221,
      Backslash: 220, Minus: 189, Equal: 187, Backquote: 192,
    };
    if (map[code]) return map[code];
    const tryChar = (v) => {
      const s = String(v || '');
      if (s.length !== 1) return 0;
      const u = s.toUpperCase();
      if (u >= 'A' && u <= 'Z') return u.charCodeAt(0);
      if (u >= '0' && u <= '9') return u.charCodeAt(0);
      return 0;
    };
    const kc = tryChar(ev && ev.key);
    return kc || tryChar(code);
  }
  function dispatchSynthetic(ev) {
    if (nativeMode) {
      // Native Steam Ruffle window: deliver the key to the SWF inside the native
      // process through the HTTP bridge (TAS_key -> stage KeyboardEvent).
      const kc = domCodeToKeyCode(ev || {});
      if (kc > 0) {
        try { nativeCall('TAS_key', String(kc), ev.type === 'down' ? '1' : '0', String(Number(ev.keyCode || ev.which) || 0)).catch(() => {}); } catch (_) {}
      }
      return;
    }
    const target = player || window;
    const init = {
      code: ev.code, key: ev.key || ev.code, bubbles: true, cancelable: true, composed: true,
    };
    if (ev.keyCode !== undefined) {
      init.keyCode = Number(ev.keyCode) || 0;
      init.which = ev.which !== undefined ? Number(ev.which) : init.keyCode;
    }
    const type = ev.type === 'down' ? 'keydown' : 'keyup';
    target.dispatchEvent(new KeyboardEvent(type, init));
    window.dispatchEvent(new KeyboardEvent(type, init));
    document.dispatchEvent(new KeyboardEvent(type, init));
  }

  function expandReplayEvents(events) {
    const src = Array.isArray(events) ? events : [];
    const out = [];
    for (const raw of src) {
      if (!raw) continue;
      const f = Math.max(0, Number(raw.frame) || 0) | 0;
      const type = String(raw.type || 'down').toLowerCase();
      if (type === 'hold') {
        const frames = Math.max(1, Number(raw.frames) || 1) | 0;
        out.push({ ...raw, frame: f, type: 'down' });
        out.push({ ...raw, frame: f + frames, type: 'up' });
      } else {
        out.push({ ...raw, frame: f, type: type === 'up' ? 'up' : 'down' });
      }
    }
    return out.sort((a, b) => a.frame - b.frame || (a.type === 'up' ? 1 : -1));
  }

  function dispatchReplayForFrame(f) {
    while (replayCursor < replayEvents.length && replayEvents[replayCursor].frame <= f) {
      const ev = replayEvents[replayCursor++];
      if (ev.frame === f) dispatchSynthetic(ev);
    }
    if (replayCursor >= replayEvents.length && replayDoneResolve) {
      const done = replayDoneResolve; replayDoneResolve = null;
      setTimeout(() => done(), 0);
    }
  }

  function waitForBridgeFrame(target, timeoutMs) {
    return new Promise((resolve) => {
      const t0 = performance.now();
      const check = () => {
        if (frame >= target || performance.now() - t0 > timeoutMs) return resolve();
        setTimeout(check, 16);
      };
      check();
    });
  }

  function waitForDayFrame(target, timeoutMs) {
    return new Promise((resolve) => {
      const t0 = performance.now();
      let seenDay = false;
      const check = () => {
        if (dayActive || dayReadyFrame >= 0) seenDay = true;
        if ((seenDay && (!dayActive || dayFrame >= target)) || performance.now() - t0 > timeoutMs) return resolve();
        setTimeout(check, 16);
      };
      check();
    });
  }

  async function replayFromInputs(events, opts = {}) {
    replayEvents = expandReplayEvents(events);
    replayCursor = 0;
    replaying = true;
    setMode('replaying');
    const hasDayRelative = replayEvents.some((e) => e && e.dayRelative === true);
    if (hasDayRelative && !hasBridge()) await waitForBridge();
    if (hasDayRelative && !hasBridge()) {
      replaying = false;
      setStatus('Bridge required to replay day-relative inputs');
      return;
    }
    if (opts.reset) {
      await resetToBaseline(opts.baselineSlot);
      await waitForBridge();
      replaying = true;
      setMode('replaying');
    }
    if (hasBridge()) {
      await setFrameSync(true);
      await syncBridgeFrame();
      await callBridgeAsync('TAS_resetInputs');
      const hasManualAnchor = replayEvents.some((e) => e && e.dayAnchorKind === 'manual');
      const dayEvents = replayEvents.filter((e) => e && e.dayRelative === true);
      const absEvents = replayEvents.filter((e) => !e || e.dayRelative !== true);
      let manualAnchor = -1;
      let appliedSeq = null;
      if (dayEvents.length) {
        const prevState = await readBridgeState();
        const prevSeq = prevState && typeof prevState.sequenceId === 'number' ? prevState.sequenceId : 0;
        const payload = dayEvents.map((e) => ({ frame: e.frame, code: dayVirtualKey(e), down: e.type === 'down' }));
        await callBridgeAsync('TAS_scheduleDaySequence', hasManualAnchor ? 3 : -1, payload);
        appliedSeq = await waitForSequence(prevSeq);
        if (hasManualAnchor && appliedSeq && typeof appliedSeq.inputAnchorFrame === 'number') {
          manualAnchor = appliedSeq.inputAnchorFrame;
        }
      } else {
        await callBridgeAsync('TAS_clearScheduledInputs');
      }
      for (const ev of absEvents) {
        await callBridgeAsync('TAS_scheduleInput', ev.frame, dayVirtualKey(ev), ev.type === 'down');
      }
      if (hasManualAnchor) setStatus('Replaying day inputs from an atomic SWF-frame sequence');
      else if (hasDayRelative) setStatus('Day inputs scheduled; waiting for launcher-ready frame');
      await callBridgeAsync('TAS_resume');
      play();
      replayCursor = replayEvents.length;
      const lastRel = replayEvents.length ? Math.max(...replayEvents.map((e) => e.frame)) + 2 : 2;
      try {
        if (hasManualAnchor) await waitForBridgeFrame((manualAnchor >= 0 ? manualAnchor : frame) + lastRel, opts.timeoutMs || 30000);
        else if (hasDayRelative) await waitForDayFrame(lastRel, opts.timeoutMs || 30000);
        else await waitForBridgeFrame(opts.untilFrame || (frame + lastRel), opts.timeoutMs || 30000);
      } finally {
        stopReplay();
      }
      return;
    }
    play();
    if (opts.untilFrame) {
      await waitForFrame(opts.untilFrame, opts.timeoutMs || 30000);
    } else if (replayEvents.length) {
      const last = replayEvents[replayEvents.length - 1].frame + fps() * 2;
      await waitForFrame(last, opts.timeoutMs || 30000);
    }
  }

  function waitForFrame(target, timeoutMs) {
    return new Promise((resolve) => {
      const t0 = performance.now();
      const check = () => {
        if (frame >= target || replayCursor >= replayEvents.length) return resolve();
        if (performance.now() - t0 > timeoutMs) return resolve();
        setTimeout(check, 16);
      };
      replayDoneResolve = () => resolve();
      check();
    });
  }

  function stopReplay() {
    replaying = false;
    replayDoneResolve = null;
    if (!recording) setFrameSync(false);
    setMode(recording ? 'recording' : (playing ? 'playing' : 'paused'));
  }

  // --- Savestates ---
  function slotId() { return $('stateSlot').value || 'slot1'; }
  function initSlots() {
    const sel = $('stateSlot');
    sel.innerHTML = '';
    for (let i = 1; i <= 10; i++) {
      const opt = document.createElement('option');
      opt.value = `slot${i}`; opt.textContent = `Slot ${i}`;
      sel.appendChild(opt);
    }
  }

  async function saveState() {
    if (!player) return;
    const api = player.ruffle ? player.ruffle() : player;
    const slot = slotId();
    try {
      if (typeof api.saveSavestate === 'function') {
        const data = await api.saveSavestate();
        savestates.set(slot, { name: slot, kind: 'ruffle', data, frame, at: Date.now() });
        setStatus(`Saved ${slot} at frame ${frame} (Ruffle savestate)`);
        return;
      }
    } catch (e) { console.warn('saveSavestate failed', e); }
    // Fallback: checkpoint as input replay point
    savestates.set(slot, { name: slot, kind: 'checkpoint', data: JSON.stringify(inputEvents), frame, at: Date.now() });
    setStatus(`Saved ${slot} at frame ${frame} (checkpoint fallback)`);
  }

  async function loadState() {
    if (!player) return;
    const api = player.ruffle ? player.ruffle() : player;
    const slot = slotId();
    const st = savestates.get(slot);
    if (!st) { setStatus(`No savestate in ${slot}`); return; }
    try {
      if (st.kind === 'ruffle' && typeof api.loadSavestate === 'function') {
        await api.loadSavestate(st.data);
        frame = st.frame || frame;
        setStatus(`Loaded ${slot} (Ruffle savestate)`);
        syncUi();
        return;
      }
    } catch (e) { console.warn('loadSavestate failed', e); }
    // Fallback: reload and replay inputs up to checkpoint frame
    await resetToBaseline();
    const events = JSON.parse(st.data || '[]');
    await replayFromInputs(events.filter(ev => ev.frame <= (st.frame || 0)), { reset: false, untilFrame: st.frame || 0, timeoutMs: 60000 });
    stopReplay();
    frame = st.frame || frame;
    setStatus(`Loaded ${slot} (checkpoint replay)`);
    syncUi();
  }

  async function resetToBaseline(baselineSlot) {
    stopReplay();
    if (baselineSlot && savestates.has(baselineSlot)) {
      const st = savestates.get(baselineSlot);
      const api = player.ruffle ? player.ruffle() : player;
      if (st.kind === 'ruffle' && typeof api.loadSavestate === 'function') {
        await api.loadSavestate(st.data);
        frame = st.frame || 0;
        syncUi();
        return;
      }
    }
    await loadSwf();
  }

  // --- Export/Import ---
  function downloadJson(name, obj) {
    const blob = new Blob([JSON.stringify(obj, null, 2)], { type: 'application/json' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob); a.download = name; a.click();
    URL.revokeObjectURL(a.href);
  }

  function exportInputs() { downloadJson('ltf3-inputs.json', { version: 1, fps: fps(), inputs: inputEvents }); }
  function importInputsFile(file) {
    const r = new FileReader();
    r.onload = () => {
      try {
        const data = JSON.parse(String(r.result));
        inputEvents = Array.isArray(data) ? data : (data.inputs || []);
        syncUi();
        setStatus(`Imported ${inputEvents.length} inputs`);
      } catch (e) { setStatus('Input import failed: ' + e.message); }
    };
    r.readAsText(file);
  }

  function exportStates() {
    const obj = {};
    for (const [k, v] of savestates.entries()) {
      obj[k] = { ...v, data: v.data instanceof ArrayBuffer ? Array.from(new Uint8Array(v.data)) : v.data };
    }
    downloadJson('ltf3-states.json', { version: 1, states: obj });
  }
  function importStatesFile(file) {
    const r = new FileReader();
    r.onload = () => {
      try {
        const data = JSON.parse(String(r.result));
        const states = data.states || data;
        savestates.clear();
        for (const [k, v] of Object.entries(states)) {
          let d = v.data;
          if (Array.isArray(d)) d = new Uint8Array(d).buffer;
          savestates.set(k, { ...v, data: d });
        }
        setStatus(`Imported ${savestates.size} savestates`);
      } catch (e) { setStatus('State import failed: ' + e.message); }
    };
    r.readAsText(file);
  }

  // --- Per-day full-profile save states (SWF auto snapshots + rewind) ---
  // TAS_profile("savestate", ...) controls the SWF-side day snapshots. Each
  // snapshot is the game's full compressed ProfileState at the start of a day:
  // active save (cash/day/items/upgrades), all save slots, item/reward unlock
  // keys, bonus shop items, mode unlocks, Black Market purchases (Sardines,
  // consumables, Time Warp, autopilot), tutorial flags and stats. Rewinding
  // replaces the live ProfileState and reloads the stock shop screen for that
  // day. Snapshots live in the SWF for this SWF/game session.
  const AUTO_DAY_STATES_STORAGE_KEY = 'ltf3_tas_auto_day_states_v1';
  let dayStatesUi = { ok: false, available: false, auto: false, count: 0, days: [], metas: {}, lastDay: 0, screen: '', currentDay: 0, pending: '', restoreDay: 0, restoreDone: false, restoreOk: false, restoreError: '', msg: '' };
  let dayStatesRefreshSeq = 0;

  function loadAutoDayStatesPref() {
    let on = false;
    try { on = localStorage.getItem(AUTO_DAY_STATES_STORAGE_KEY) === '1'; } catch (_) {}
    const cb = $('autoDayStates');
    if (cb) cb.checked = on;
  }
  function saveAutoDayStatesPref(on) {
    try {
      if (on) localStorage.setItem(AUTO_DAY_STATES_STORAGE_KEY, '1');
      else localStorage.removeItem(AUTO_DAY_STATES_STORAGE_KEY);
    } catch (_) {}
  }
  function autoDayStatesEnabled() { return !!($('autoDayStates') && $('autoDayStates').checked); }
  function decodeDayStateField(v) {
    const s = String(v == null ? '' : v);
    try { return decodeURIComponent(s); } catch (_) { return s; }
  }
  function parseDayStatesResult(raw) {
    const pr = parseShopResult(raw);
    if (!pr.ok) return { ok: false, available: false, auto: false, count: 0, days: [], metas: {}, lastDay: 0, screen: '', currentDay: 0, pending: '', restoreDay: 0, restoreDone: false, restoreOk: false, restoreError: '', msg: pr.msg || String(raw || '') || 'day state bridge unavailable' };
    const f = pr.fields || {};
    const days = String(f.days || '').split(',').map(s => Number(s)).filter(n => Number.isFinite(n) && n > 0).map(n => Math.trunc(n));
    const metas = {};
    for (const k of Object.keys(f)) {
      if (k.indexOf('meta_day') !== 0) continue;
      const d = Math.trunc(Number(k.slice('meta_day'.length)));
      if (!Number.isFinite(d) || d <= 0) continue;
      const meta = {};
      for (const part of decodeDayStateField(f[k] || '').split(',')) {
        const eq = part.indexOf('=');
        if (eq <= 0) continue;
        meta[part.slice(0, eq)] = part.slice(eq + 1);
      }
      metas[d] = meta;
    }
    return {
      ok: true,
      available: true,
      auto: String(f.auto || '0') === '1',
      count: Number.isFinite(Number(f.count)) ? Number(f.count) : days.length,
      days,
      metas,
      lastDay: Number(f.lastDay) || 0,
      screen: String(f.screen || ''),
      currentDay: Number(f.currentDay) || 0,
      pending: decodeDayStateField(f.pending || ''),
      restoreDay: Number(f.restoreDay) || 0,
      restoreDone: String(f.restoreDone || '0') === '1',
      restoreOk: String(f.restoreOk || '0') === '1',
      restoreError: decodeDayStateField(f.restoreError || ''),
      msg: '',
    };
  }
  function dayStateMetaLine(day, meta) {
    const m = meta || {};
    const parts = ['Day ' + day];
    if (m.mode) parts.push(String(m.mode));
    if (m.cash !== undefined && m.cash !== '') {
      const n = Number(m.cash);
      parts.push('$' + (Number.isFinite(n) ? n.toLocaleString('en-US') : m.cash));
    }
    if (m.sardines !== undefined && m.sardines !== '') parts.push(String(m.sardines) + ' sardines');
    if (m.unlocked !== undefined && m.unlocked !== '') parts.push(String(m.unlocked) + ' unlocked');
    if (m.items !== undefined && m.items !== '' && Number(m.items) > 0) parts.push(String(m.items) + ' unlock keys');
    if (m.modes !== undefined && m.modes !== '' && Number(m.modes) > 0) parts.push(String(m.modes) + ' extra mode' + (Number(m.modes) === 1 ? '' : 's'));
    if (m.bp !== undefined && m.bp !== '' && Number(m.bp) > 0) parts.push(String(m.bp) + ' BP');
    if (String(m.timewarp || '') === '1') parts.push('Time Warp');
    return parts.join(' · ');
  }
  function renderDayStatesUi(st) {
    const state = Object.assign({ ok: false, available: false, auto: false, count: 0, days: [], metas: {}, lastDay: 0, screen: '', currentDay: 0, pending: '', restoreDay: 0, restoreDone: false, restoreOk: false, restoreError: '', msg: '' }, st || {});
    dayStatesUi = state;
    const sel = $('dayStateSlot');
    if (sel) {
      const prev = String(sel.value || '');
      sel.innerHTML = '';
      if (!state.ok || !state.days.length) {
        const opt = document.createElement('option');
        opt.value = '';
        opt.textContent = state.ok ? '(no day states yet)' : '(day states unavailable)';
        sel.appendChild(opt);
      } else {
        for (const d of state.days) {
          const opt = document.createElement('option');
          opt.value = String(d);
          opt.textContent = dayStateMetaLine(d, state.metas[d]);
          sel.appendChild(opt);
        }
        const prevNum = Number(prev);
        if (prev && state.days.includes(prevNum)) sel.value = String(prevNum);
        else if (state.lastDay && state.days.includes(state.lastDay)) sel.value = String(state.lastDay);
        else sel.value = String(state.days[state.days.length - 1]);
      }
    }
    const statusEl = $('dayStateStatus');
    if (statusEl) {
      if (!state.ok) {
        statusEl.textContent = 'Day save states: ' + (state.msg || 'unavailable (load the modded SWF)');
      } else {
        let txt = 'Day save states: auto-save ' + (state.auto ? 'ON' : 'OFF') + ' | ' + (state.count > 0 ? (state.count + ' saved: ' + state.days.map(d => 'Day ' + d).join(', ')) : 'none saved yet') + (state.currentDay > 0 ? ' | live day ' + state.currentDay : '') + (state.screen ? ' | screen ' + state.screen : '');
        if (state.pending) txt += ' | rewind pending: ' + state.pending;
        if (state.restoreDone) txt += state.restoreOk ? (' | last rewind OK (day ' + state.restoreDay + '; later states cleared)') : (' | last rewind failed: ' + state.restoreError);
        const selDay = sel ? Number(sel.value) : 0;
        if (selDay > 0 && state.metas[selDay]) txt += ' | selected: ' + dayStateMetaLine(selDay, state.metas[selDay]);
        if (!state.auto) txt += ' | enable "Auto-save state each day" before the days you want to keep';
        statusEl.textContent = txt;
      }
    }
    const btnRewind = $('btnRewindDayState');
    if (btnRewind) btnRewind.disabled = !(state.ok && state.days.length > 0);
    const btnClear = $('btnClearDayStates');
    if (btnClear) btnClear.disabled = !(state.ok && (state.count > 0 || state.auto));
  }
  async function refreshDayStates(opts) {
    const o = opts || {};
    if (!hasBridge()) {
      renderDayStatesUi({ ok: false, available: false, msg: 'bridge not connected (load the modded SWF)' });
      return null;
    }
    const seq = ++dayStatesRefreshSeq;
    let raw = '';
    try { raw = await tasProfileCall('savestate', 'list', '', ''); }
    catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
    if (seq !== dayStatesRefreshSeq) return null;
    const st = parseDayStatesResult(raw);
    if (!o.silent || o.render !== false) renderDayStatesUi(st);
    return st;
  }
  async function applyAutoDayStatesSetting(opts) {
    if (!hasBridge()) return null;
    const on = autoDayStatesEnabled();
    let raw = '';
    try { raw = await tasProfileCall('savestate', 'auto', on ? 'on' : 'off', ''); }
    catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
    const st = parseDayStatesResult(raw);
    renderDayStatesUi(st);
    return st;
  }
  async function waitForDayStateRestore(targetDay, timeoutMs) {
    const deadline = Date.now() + Math.max(1000, Number(timeoutMs) || 8000);
    let last = null;
    while (Date.now() < deadline) {
      let raw = '';
      try { raw = await tasProfileCall('savestate', 'list', '', ''); }
      catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
      const st = parseDayStatesResult(raw);
      if (st.ok) {
        last = st;
        if (!st.pending && st.restoreDone) {
          if (!st.restoreOk) {
            renderDayStatesUi(st);
            return { ok: false, msg: st.restoreError || 'Rewind failed', state: st };
          }
          if (st.screen === 'shop') {
            if (targetDay > 0 && st.currentDay > 0 && st.currentDay !== targetDay) {
              renderDayStatesUi(st);
              return { ok: false, msg: 'Rewind landed on day ' + st.currentDay + ' instead of requested day ' + targetDay, state: st };
            }
            renderDayStatesUi(st);
            return { ok: true, state: st, day: targetDay > 0 ? targetDay : (st.restoreDay || st.currentDay) };
          }
        }
      } else if (!last) {
        last = st;
      }
      await new Promise(r => setTimeout(r, 40));
    }
    if (last && last.ok) renderDayStatesUi(last);
    return { ok: false, msg: 'Timed out waiting for day state rewind' + (last && last.restoreError ? ': ' + last.restoreError : ''), state: last };
  }
  async function restoreDayState(dayArg, opts) {
    const o = opts || {};
    if (!hasBridge()) return { ok: false, msg: 'Bridge not connected' };
    if ((window.__tasPlannerRunning || window.__tasPlannerArmed) && !o.fromPlanner) {
      return { ok: false, msg: 'Stop the planner before rewinding to a day save state' };
    }
    let arg = String(dayArg == null ? '' : dayArg).trim().toLowerCase();
    if (!arg) arg = 'last';
    const num = /^\d+$/.test(arg) ? Number(arg) : 0;
    if (/^\d+$/.test(arg) && (!Number.isFinite(num) || num < 1)) return { ok: false, msg: 'Specify a day number >= 1 or last' };
    try { cancelActiveShopSequence(); } catch (_) {}
    try { await tasDayCall('cancel', '', '', ''); } catch (_) {}
    try { await tasPackCall('cancelarm', '', '', ''); } catch (_) {}
    try { await tasExitCall('cancelarm', '', '', ''); } catch (_) {}
    try {
      window.__tasArmedDay = null;
      window.__tasArmedPackOpen = null;
      window.__tasArmedSpaceExit = null;
      window.__tasArmedRandomDay = null;
    } catch (_) {}
    let raw = '';
    try { raw = await tasProfileCall('savestate', 'restore', num > 0 ? String(num) : arg, ''); }
    catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
    const pr = parseShopResult(raw);
    if (!pr.ok) return { ok: false, msg: pr.msg || raw || 'Rewind request failed' };
    const wanted = Number(pr.fields.day) || num || 0;
    const wr = await waitForDayStateRestore(wanted, 8000);
    if (!wr.ok) return wr;
    try { await syncUnlockTableFromGame({ silent: true }); } catch (_) {}
    let st = wr.state || dayStatesUi;
    try {
      const refreshed = await refreshDayStates({ force: true });
      if (refreshed && refreshed.ok) st = refreshed;
    } catch (_) {}
    return {
      ok: true,
      day: wanted || st.restoreDay || st.currentDay || 0,
      state: st,
      status: 'REWIND OK: restored day ' + (wanted || st.restoreDay || st.currentDay || '?') + ' save state (shop reopened; later day states cleared) | ' + (st.count || 0) + ' day state(s) saved',
    };
  }
  async function rewindSelectedDayState() {
    const sel = $('dayStateSlot');
    const day = Number(sel && sel.value);
    if (!Number.isFinite(day) || day < 1) { setStatus('No day save state selected'); return { ok: false, msg: 'No day save state selected' }; }
    setStatus('Rewinding to day ' + day + ' save state...');
    const r = await restoreDayState(String(day), {});
    if (!r.ok) {
      setStatus('Rewind failed: ' + (r.msg || 'unknown error'));
      try { await refreshDayStates({ force: true }); } catch (_) {}
      return r;
    }
    setStatus(r.status);
    return r;
  }
  async function clearAutoDayStates() {
    if (!hasBridge()) { setStatus('Clear day states failed: bridge not connected'); return null; }
    setStatus('Clearing day save states...');
    let raw = '';
    try { raw = await tasProfileCall('savestate', 'clear', '', ''); }
    catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
    const st = parseDayStatesResult(raw);
    renderDayStatesUi(st);
    if (st.ok) setStatus('Day save states cleared (auto-save ' + (st.auto ? 'ON' : 'OFF') + '; next day will be saved again when auto-save is on).');
    else setStatus('Clear day states failed: ' + (st.msg || 'unknown error'));
    return st;
  }

  // --- Brute force ---
  // Re-integrated against the current SWF/program bridge:
  //  - Baseline: TAS_profile("savestate", "bfcapture"/"bfrestore"/"bfstate")
  //    stores the full ProfileState + RNG stream snapshot in SWF memory,
  //    separate from the user's day1..dayN rewind snapshots.
  //  - Each candidate restores that baseline, runs the same END + DAY path
  //    as the Day Planner (plannerPrepareEndNextDay/plannerEndCommand/
  //    runDayPlannerCommand + current SWF screen/day events), waits for the
  //    flight result / shop return (or stops at space entry when no money
  //    filter is requested), and reads current TAS_day/TAS_shop state.
  //  - Metrics: dayReadyTick/dayDoneTick/takeoff/resultFrame/clock from
  //    TAS_day state plus maxAlt/finishAlt/finishReached/resultCash telemetry;
  //    cashAfter from TAS_shop state (or resultCash when available).
  //  - Seed mode enables Force RNG and seeds TAS_rng before each candidate;
  //    fixed interest cash uses TAS_profile savestate interest (patched
  //    Result.as fixed interest base cash). Everything is restored at the end.
  function initBfUi() { updateBfUi(); }

  function getBfLauncher() {
    const random = !!$('dayRandom')?.checked;
    return random ? ($('dayRandomLauncher')?.value || '') : ($('dayLauncher')?.value || '');
  }

  function updateBfUi() {
    const mode = $('bfMode')?.value || 'launch';
    const seedOpts = $('bfSeedOpts'); if (seedOpts) seedOpts.style.display = mode === 'seed' ? '' : 'none';
    const launchOpts = $('bfLaunchOpts'); if (launchOpts) launchOpts.style.display = mode === 'launch' ? '' : 'none';
    const launcher = getBfLauncher();
    const isClick = DAY_CLICK.has(launcher) || (launcher === 'russianRoulette' && !!$('dayRandom')?.checked);
    const isAngle = DAY_ANGLE.has(launcher) && !($('dayRandom')?.checked);
    const isSpecial = DAY_SPECIAL.has(launcher) && !($('dayRandom')?.checked) && !(!!$('dayAngleEnabled')?.checked);
    const clickOpts = $('bfClickOpts'); if (clickOpts) clickOpts.style.display = (mode === 'launch' && isClick) ? '' : 'none';
    const angleOpts = $('bfAngleOpts'); if (angleOpts) angleOpts.style.display = (mode === 'launch' && isAngle) ? '' : 'none';
    const specialOpts = $('bfSpecialOpts'); if (specialOpts) specialOpts.style.display = (mode === 'launch' && isSpecial) ? '' : 'none';
  }

  function bfRange(minEl, maxEl, stepEl, defMin, defMax, defStep) {
    let min = Number($(minEl)?.value); if (!Number.isFinite(min)) min = defMin;
    let max = Number($(maxEl)?.value); if (!Number.isFinite(max)) max = defMax;
    let step = Number($(stepEl)?.value); if (!Number.isFinite(step) || step <= 0) step = defStep;
    if (max < min) { const t = min; min = max; max = t; }
    const out = [];
    for (let v = min; v <= max + 1e-9; v += step) { out.push(v); if (out.length > 5000) break; }
    return out;
  }

  function buildBaseDayCfg() {
    const random = !!$('dayRandom')?.checked;
    const launcher = random ? ($('dayRandomLauncher')?.value || '') : ($('dayLauncher')?.value || '');
    if (random && !DAY_RANDOM.has(launcher)) throw new Error('Choose a valid random launcher');
    const isRr = random && launcher === 'russianRoulette';
    const angleEnabled = !!$('dayAngleEnabled')?.checked;
    const autoAngle = !random && DAY_ANGLE.has(launcher) && angleEnabled;
    const special = !random && DAY_SPECIAL.has(launcher) && !autoAngle;
    const click = isRr || (!random && DAY_CLICK.has(launcher));
    const cfg = { launcher, mode: special ? 'special' : (click ? 'click' : 'none') };
    if (random) {
      cfg.random = true;
      cfg.randomLauncher = launcher;
      if (isRr) cfg.outcome = $('dayOutcome')?.value || 'killer';
      else cfg.cutscene = $('dayCutscene')?.value || 'fastest';
    }
    if (click) {
      cfg.clicks = Number($('dayClicks')?.value) || 0;
      cfg.offset = Number($('dayOffset')?.value) || 0;
      cfg.hold = Math.max(1, Number($('dayHold')?.value) || 1);
      cfg.gap = Math.max(1, Number($('dayGap')?.value) || cfg.hold + 1);
      cfg.key = Number($('dayKey')?.value) || 90;
    }
    if (special) {
      const raw = JSON.parse($('dayEvents')?.value || '[]');
      cfg.events = normalizeDayEvents(raw);
    }
    if (autoAngle) {
      const angle = Number($('dayAngle')?.value);
      if (Number.isFinite(angle)) cfg.angle = angle;
    }
    if ($('dayPilotEnabled')?.checked) {
      const tiltRaw = $('dayPilotTilt')?.value;
      const tilt = tiltRaw === '' ? 0 : Number(tiltRaw);
      const pilotCfg = { enabled: true, tilt: Number.isFinite(tilt) ? tilt : 0, boostOnStart: !!$('dayPilotBoostStart')?.checked, boosts: getPilotBoostValue(), boostMode: ($('dayPilotBoostMode')?.value || 'tap'), boostDuration: Number($('dayPilotBoostDur')?.value) || 20 };
      const hk = $('dayPilotHeightK')?.value; if (hk !== '' && Number.isFinite(Number(hk))) pilotCfg.heightK = Number(hk);
      const tm = $('dayPilotTime')?.value; if (tm !== '' && Number.isFinite(Number(tm))) pilotCfg.time = Number(tm);
      if ($('dayPilotFuel')?.checked) pilotCfg.fuel = true;
      const sp = $('dayPilotSpeed')?.value; if (sp !== '' && Number.isFinite(Number(sp))) pilotCfg.speed = Number(sp);
      cfg.pilot = pilotCfg;
    }
    if ($('dayAbortEnabled')?.checked) {
      const after = Number($('dayAbortAfter')?.value);
      cfg.abort = { enabled: true, after: Number.isFinite(after) ? (after | 0) : 50 };
    }
    return cfg;
  }

  function buildBfCandidates() {
    const mode = $('bfMode')?.value || 'launch';
    const base = buildBaseDayCfg();
    const abortVals = bfRange('bfAbortMin','bfAbortMax','bfAbortStep',50,50,10);
    const cands = [];
    if (mode === 'seed') {
      const seeds = bfRange('bfSeedMin','bfSeedMax','bfSeedStep',1,100,1);
      for (const seed of seeds) {
        const cfg = JSON.parse(JSON.stringify(base));
        cands.push({ name: 'seed=' + seed, seed: seed|0, cfg, abortAfter: cfg.abort ? cfg.abort.after : null });
        if (cands.length > 5000) break;
      }
      return cands;
    }
    const launcher = base.launcher;
    const random = !!$('dayRandom')?.checked;
    const isClick = base.mode === 'click';
    const isAngle = DAY_ANGLE.has(launcher) && !random && base.mode === 'none' && base.angle !== undefined;
    const isSpecial = base.mode === 'special';
    const holdVals = isClick ? bfRange('bfHoldMin','bfHoldMax','bfHoldStep',base.hold||1,base.hold||1,1) : [base.hold||1];
    const clicksVals = isClick ? bfRange('bfClicksMin','bfClicksMax','bfClicksStep',base.clicks||1,base.clicks||1,1) : [base.clicks||1];
    const angleVals = isAngle ? bfRange('bfAngleMin','bfAngleMax','bfAngleStep',Number(base.angle)||0,Number(base.angle)||0,5) : [base.angle];
    const shiftVals = isSpecial ? bfRange('bfShiftMin','bfShiftMax','bfShiftStep',0,0,1) : [0];
    const abortList = (abortVals.length ? abortVals : [base.abort ? base.abort.after : -1]);
    outer:
    for (const hold of holdVals) {
      for (const clicks of clicksVals) {
        for (const angle of angleVals) {
          for (const shift of shiftVals) {
            for (const abortAfter of abortList) {
              const cfg = JSON.parse(JSON.stringify(base));
              if (isClick) { cfg.hold = Math.max(1, hold|0); cfg.clicks = Math.max(0, clicks|0); if (cfg.gap < cfg.hold + 1) cfg.gap = cfg.hold + 1; }
              if (isAngle && Number.isFinite(Number(angle))) cfg.angle = Number(angle);
              if (isSpecial && Array.isArray(cfg.events)) {
                const sh = Number(shift)|0;
                cfg.events = cfg.events.map(ev => ({ ...ev, frame: Math.max(0, (Number(ev.frame)||0) + sh) }));
              }
              if (Number.isFinite(Number(abortAfter)) && Number(abortAfter) >= 0) cfg.abort = { enabled: true, after: Number(abortAfter)|0 };
              else delete cfg.abort;
              let name = 'a=' + (cfg.abort ? cfg.abort.after : 'off');
              if (isClick) name += ' h=' + cfg.hold + ' c=' + cfg.clicks;
              if (isAngle) name += ' ang=' + cfg.angle;
              if (isSpecial) name += ' sh=' + (Number(shift)|0);
              cands.push({ name, cfg, abortAfter: cfg.abort ? cfg.abort.after : null });
              if (cands.length > 5000) break outer;
            }
          }
        }
      }
    }
    return cands;
  }

  function bfNumVal(v) {
    if (v === undefined || v === null || v === '') return NaN;
    const n = Number(v);
    return Number.isFinite(n) ? n : NaN;
  }

  async function bfShopState() {
    let raw = '';
    try { raw = await tasShopCall('state', '', '', ''); } catch (e) { return { ok: false, msg: String((e && e.message) || e) }; }
    const pr = parseShopResult(raw);
    if (!pr.ok) return { ok: false, msg: pr.msg || raw || 'TAS_shop state failed' };
    const f = pr.fields || {};
    return { ok: true, screen: String(f.screen || ''), mode: String(f.mode || ''), cash: bfNumVal(f.cash), day: bfNumVal(f.day), sort: String(f.sort || '') };
  }

  async function bfFetchDayFields() {
    try {
      const dp = parseShopResult(await tasDayCall('state', '', '', ''));
      return dp.ok ? (dp.fields || {}) : null;
    } catch (_) { return null; }
  }

  function bfParseProfileState(raw) {
    const pr = parseShopResult(raw);
    if (!pr.ok) return { ok: false, msg: pr.msg || String(raw || ''), fields: {} };
    const f = pr.fields || {};
    return {
      ok: true,
      action: String(f.action || ''),
      saved: String(f.saved || '') === '1',
      pending: String(f.pending || '') === '1',
      done: String(f.done || '') === '1',
      restoreOk: String(f.ok || '') === '1',
      error: uiSafeDecode(f.error || ''),
      screen: String(f.screen || ''),
      day: bfNumVal(f.day) || 0,
      cash: bfNumVal(f.cash),
      mode: uiSafeDecode(f.mode || ''),
      fields: f,
    };
  }

  async function bfProfileStateCall(sub, a, b) {
    let raw = '';
    try { raw = await tasProfileCall('savestate', sub, a == null ? '' : String(a), b == null ? '' : String(b)); }
    catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
    return bfParseProfileState(raw);
  }

  async function bfEnsureBaselineCapture() {
    const cap = await bfProfileStateCall('bfcapture', '', '');
    if (!cap.ok || !cap.saved) return { ok: false, msg: cap.msg || cap.error || 'BF baseline capture failed' };
    return cap;
  }

  async function bfExportBaseline() {
    let raw = '';
    try { raw = await tasProfileCall('savestate', 'bfexport', '', ''); }
    catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
    const pr = parseShopResult(raw);
    if (!pr.ok) return { ok: false, msg: pr.msg || raw || 'BF baseline export failed' };
    const f = pr.fields || {};
    if (String(f.saved || '') !== '1') return { ok: false, msg: 'BF baseline not captured' };
    return {
      ok: true,
      data: uiSafeDecode(f.data || ''),
      meta: uiSafeDecode(f.meta || ''),
      day: bfNumVal(f.day),
      cash: bfNumVal(f.cash),
      mode: uiSafeDecode(f.mode || ''),
      rngStreams: String(f.rngStreams || '0') === '1',
    };
  }

  async function bfImportBaseline(exp) {
    if (!exp || !exp.data || !exp.meta) return { ok: false, msg: 'BF import missing exported baseline' };
    let raw = '';
    try { raw = await tasProfileCall('savestate', 'bfimport', encodeURIComponent(exp.data), encodeURIComponent(exp.meta)); }
    catch (e) { raw = 'err|msg=' + String((e && e.message) || e); }
    const pr = parseShopResult(raw);
    if (!pr.ok) return { ok: false, msg: pr.msg || raw || 'BF baseline import failed' };
    const st = await bfProfileStateCall('bfstate', '', '');
    return { ok: true, state: st, day: bfNumVal(pr.fields.day), cash: bfNumVal(pr.fields.cash) };
  }

  async function bfRestoreBaseline(opts) {
    const o = opts || {};
    try { cancelActiveShopSequence(); } catch (_) {}
    try { await tasDayCall('cancel', '', '', ''); } catch (_) {}
    try { await tasPackCall('cancelarm', '', '', ''); } catch (_) {}
    try { await tasExitCall('cancelarm', '', '', ''); } catch (_) {}
    try {
      window.__tasArmedDay = null;
      window.__tasArmedPackOpen = null;
      window.__tasArmedSpaceExit = null;
      window.__tasArmedRandomDay = null;
    } catch (_) {}
    const req = await bfProfileStateCall('bfrestore', o.save ? 'save' : '', '');
    if (!req.ok) return { ok: false, msg: req.msg || 'BF baseline restore request failed' };
    const deadline = Date.now() + Math.max(1000, Number(o.timeoutMs) || 8000);
    let last = req;
    while (Date.now() < deadline) {
      const st = await bfProfileStateCall('bfstate', '', '');
      if (st.ok) {
        last = st;
        if (st.done) {
          if (!st.restoreOk) return { ok: false, msg: st.error || 'BF baseline restore failed', state: st };
          if (st.screen === 'shop') return { ok: true, state: st };
        }
      }
      await sleep(nativeMode ? 16 : 10);
    }
    return { ok: false, msg: 'BF baseline restore timeout' + (last && last.error ? ': ' + last.error : ''), state: last };
  }

  function bfTracker() {
    return {
      maxAlt: NaN, maxSpeed: NaN, maxDistLeft: NaN, maxDistRight: NaN,
      finishAlt: NaN, finishReached: false, resultCash: NaN, resultSeen: false,
      resultFrame: -1, flightDone: false, abortTrig: false, abortTrigFrame: -1,
      abortRegFrame: -1, abortPressFrame: -1, abortPhase: '',
      error: '', readyTick: -1, doneTick: -1, takeoff: -1, clock: -1,
      phase: '', screen: '', flightTimeMs: NaN, pullTicks: NaN, pullNorm: NaN, powerMult: NaN,
    };
  }

  function bfTrackerAbsorb(t, f) {
    if (!t || !f) return;
    const num = bfNumVal;
    const ma = num(f.maxAlt); if (Number.isFinite(ma) && (!Number.isFinite(t.maxAlt) || ma > t.maxAlt)) t.maxAlt = ma;
    const ms = num(f.maxSpeed); if (Number.isFinite(ms) && (!Number.isFinite(t.maxSpeed) || ms > t.maxSpeed)) t.maxSpeed = ms;
    const mdl = num(f.maxDistLeft); if (Number.isFinite(mdl) && (!Number.isFinite(t.maxDistLeft) || mdl < t.maxDistLeft)) t.maxDistLeft = mdl;
    const mdr = num(f.maxDistRight); if (Number.isFinite(mdr) && (!Number.isFinite(t.maxDistRight) || mdr > t.maxDistRight)) t.maxDistRight = mdr;
    const fa = num(f.finishAlt); if (Number.isFinite(fa) && fa > 0) t.finishAlt = fa;
    if (String(f.finishReached || '') === '1') t.finishReached = true;
    const rc = num(f.resultCash); if (Number.isFinite(rc)) t.resultCash = rc;
    if (String(f.resultSeen || '') === '1') t.resultSeen = true;
    const rf = num(f.resultFrame); if (Number.isFinite(rf) && rf >= 0) t.resultFrame = rf;
    if (String(f.flightDone || '') === '1') t.flightDone = true;
    if (String(f.abortTrig || '') === '1') t.abortTrig = true;
    const atf = num(f.abortTrigFrame); if (Number.isFinite(atf) && atf >= 0) t.abortTrigFrame = atf;
    const arf = num(f.abortRegFrame); if (Number.isFinite(arf) && arf >= 0) t.abortRegFrame = arf;
    const apf = num(f.abortPressFrame); if (Number.isFinite(apf) && apf >= 0) t.abortPressFrame = apf;
    if (f.abortPhase) t.abortPhase = String(f.abortPhase);
    const rt = num(f.dayReadyTick); if (Number.isFinite(rt) && rt >= 0) t.readyTick = rt;
    const dt = num(f.dayDoneTick); if (Number.isFinite(dt) && dt >= 0) t.doneTick = dt;
    const tk = num(f.takeoff); if (Number.isFinite(tk) && tk >= 0) t.takeoff = tk;
    const ck = num(f.clock); if (Number.isFinite(ck) && ck >= 0) t.clock = ck;
    if (f.phase) t.phase = String(f.phase);
    if (f.screen) t.screen = String(f.screen);
    if (f.error) t.error = String(f.error);
    const ft = num(f.flightTimeMs); if (Number.isFinite(ft) && ft > 0) t.flightTimeMs = ft;
    const pt = num(f.pullTicks); if (Number.isFinite(pt) && pt >= 0) t.pullTicks = pt;
    const pn = num(f.pullNorm); if (Number.isFinite(pn)) t.pullNorm = pn;
    const pm = num(f.powerMult); if (Number.isFinite(pm)) t.powerMult = pm;
  }

  async function bfWaitDayOutcome(opts) {
    const o = opts || {};
    const tracker = o.tracker || bfTracker();
    const maxFrames = Math.max(1, Number(o.maxFrames) || 3600);
    const timeoutMs = Math.max(2000, Number(o.timeoutMs) || 60000);
    const stopOnSpace = !!o.stopOnSpace;
    const pollMs = Math.max(10, Number(o.pollMs) || 25);
    const deadline = Date.now() + timeoutMs;
    let lastFetch = 0;
    let spaceFetched = false;
    const mergeLatestEvent = () => {
      if (tasLastDayState && tasLastDayState.ok) bfTrackerAbsorb(tracker, tasLastDayState.fields);
    };
    const checkMaxFrames = () => (tracker.readyTick >= 0 && tracker.clock >= 0 && tracker.clock - tracker.readyTick > maxFrames);
    while (Date.now() < deadline) {
      if (bfAbort) return { ok: false, aborted: true, tracker };
      mergeLatestEvent();
      const spaceRec = (spaceEntryRecord && spaceEntryRecord.seen) ? spaceEntryRecord : null;
      if (spaceRec) {
        tracker.finishReached = true;
        const sAlt = bfNumVal(spaceRec.alt); if (Number.isFinite(sAlt) && (!Number.isFinite(tracker.maxAlt) || sAlt > tracker.maxAlt)) tracker.maxAlt = sAlt;
        const sThr = bfNumVal(spaceRec.threshold); if (Number.isFinite(sThr) && sThr > 0) tracker.finishAlt = sThr;
        if (!spaceFetched) {
          spaceFetched = true;
          const df = await bfFetchDayFields();
          lastFetch = Date.now();
          bfTrackerAbsorb(tracker, df);
          if (bfAbort) return { ok: false, aborted: true, tracker };
        }
        if (stopOnSpace) {
          return { ok: true, kind: 'space', earlyStop: true, reachedSpace: true, screen: String(tasSwfScreen || 'space'), spaceRec: Object.assign({}, spaceRec), tracker };
        }
      }
      const scr = String(tasSwfScreen || (nativeMode && nativeState && nativeState.screen) || '');
      if (scr === 'shop' || scr === 'endgame') {
        const ss = await bfShopState();
        if (bfAbort) return { ok: false, aborted: true, tracker };
        if (ss.ok && (ss.screen === 'shop' || ss.screen === 'endgame')) {
          const df = await bfFetchDayFields();
          bfTrackerAbsorb(tracker, df);
          if (spaceEntryRecord && spaceEntryRecord.seen) tracker.finishReached = true;
          return {
            ok: true, kind: ss.screen, screen: ss.screen,
            cashAfter: Number.isFinite(ss.cash) ? ss.cash : null,
            dayAfter: Number.isFinite(ss.day) ? ss.day : null,
            mode: ss.mode,
            reachedSpace: !!(spaceEntryRecord && spaceEntryRecord.seen),
            spaceRec: spaceEntryRecord && spaceEntryRecord.seen ? Object.assign({}, spaceEntryRecord) : null,
            tracker,
          };
        }
      }
      if (tracker.phase === 'error') return { ok: false, error: tracker.error || 'DAY error', tracker };
      if (checkMaxFrames()) return { ok: false, error: 'max-frames', tracker };
      // Periodic state query fallback in case an event was coalesced/lost.
      if (Date.now() - lastFetch >= (nativeMode ? 250 : 150)) {
        lastFetch = Date.now();
        const df = await bfFetchDayFields();
        bfTrackerAbsorb(tracker, df);
        if (tracker.phase === 'error') return { ok: false, error: tracker.error || 'DAY error', tracker };
        if (checkMaxFrames()) return { ok: false, error: 'max-frames', tracker };
        continue;
      }
      try {
        const ev = await waitForTasEvent(['screen', 'day', 'space'], (e) => {
          if (e.type === 'space') return true;
          if (e.type === 'screen') return e.screen === 'shop' || e.screen === 'endgame' || e.screen === 'space';
          if (e.type === 'day' && e.fields) {
            const f = e.fields;
            if (String(f.phase || '') === 'error') return true;
            if (String(f.resultSeen || '') === '1' || String(f.flightDone || '') === '1') return true;
          }
          return false;
        }, 120, () => {
          if (spaceEntryRecord && spaceEntryRecord.seen) return { type: 'space' };
          const s = String(tasSwfScreen || '');
          if (s === 'shop' || s === 'endgame') return { type: 'screen', screen: s };
          if (tasLastDayState && tasLastDayState.ok && String((tasLastDayState.fields || {}).phase || '') === 'error') return { type: 'day', fields: tasLastDayState.fields };
          return null;
        });
        if (ev.ok && ev.event && ev.event.type === 'day') bfTrackerAbsorb(tracker, ev.event.fields);
        else if (!ev.ok) await sleep(pollMs);
      } catch (_) { await sleep(pollMs); }
    }
    const df = await bfFetchDayFields();
    bfTrackerAbsorb(tracker, df);
    if (spaceEntryRecord && spaceEntryRecord.seen) tracker.finishReached = true;
    return { ok: false, error: tracker.phase === 'error' ? (tracker.error || 'DAY error') : 'timeout', tracker, timedOut: true };
  }

  function bfRenderResults(results) {
    const passed = results.filter(r => r.pass).sort((a, b) => {
      const fa = Number.isFinite(Number(a.framesFromReady)) ? Number(a.framesFromReady) : Infinity;
      const fb = Number.isFinite(Number(b.framesFromReady)) ? Number(b.framesFromReady) : Infinity;
      if (fa !== fb) return fa - fb;
      const ca = Number.isFinite(Number(a.totalCash)) ? Number(a.totalCash) : -Infinity;
      const cb = Number.isFinite(Number(b.totalCash)) ? Number(b.totalCash) : -Infinity;
      if (ca !== cb) return cb - ca;
      return (Number(a.i) || 0) - (Number(b.i) || 0);
    });
    const failed = results.filter(r => !r.pass);
    const top5 = passed.slice(0, 5);
    const topLines = top5.map((r, idx) => `${idx + 1}. frames=${r.framesFromReady ?? '-'} cash=${r.totalCash ?? '-'} alt=${r.maxAltitude ?? '-'} fire=${r.launcherFrames ?? '-'} flight=${r.flightFrames ?? '-'} finish=${r.reachedFinish ? 'yes' : 'no'} abort=${r.abortAfter ?? 'off'} seed=${r.seed ?? '-'} name=${r.name}${r.worker ? ' [' + String(r.worker).trim() + ']' : ''}${r.earlyStop ? ' (space-stop)' : ''}`);
    return {
      passed, failed, top5,
      text: '=== top 5 passed (fewest frames) ===\n' + (topLines.join('\n') || '(none)') +
        '\n\n=== passed (fewest frames first) ===\n' + (passed.map(r => JSON.stringify(r)).join('\n') || '(none)') +
        '\n\n=== all combinations ===\n' + (results.map(r => JSON.stringify(r)).join('\n') || '(none)') +
        '\n\n=== failed ===\n' + (failed.map(r => JSON.stringify(r)).join('\n') || '(none)')
    };
  }

  async function runBfCandidates(candidates, opts = {}) {
    const statusEl = $('bfStatus');
    const maxFrames = Math.max(60, Number(opts.maxFrames ?? $('bfMaxFrames')?.value) || 3600);
    const minMoneyEnabled = !!opts.minMoneyEnabled;
    const minMoney = Number(opts.minMoney) || 0;
    const requireFinish = !!opts.requireFinish;
    const interestOverride = !!opts.interestOverride;
    const interestCash = Number(opts.interestCash) || 0;
    const results = [];
    const report = opts.onProgress || (() => {});
    const pollMs = Math.max(10, Number(opts.pollMs) || 25);
    const flightTimeoutMs = Math.max(5000, maxFrames * (1000 / Math.max(1, fps())) + 15000);
    const labelPrefix = opts.labelPrefix || '';
    const prevForceRng = rngForceEnabled();
    let capturedBaseline = false;
    let changedForceRng = false;
    let interestApplied = false;
    try {
      // Ensure a BF baseline exists (main captures before calling; browser
      // distributed workers capture their local baseline after loading the
      // Ruffle baseline savestate).
      let bst = await bfProfileStateCall('bfstate', '', '');
      if (!bst.ok || !bst.saved) {
        const cap = await bfProfileStateCall('bfcapture', '', '');
        if (!cap.ok || !cap.saved) throw new Error(cap.msg || cap.error || 'BF baseline capture failed');
        bst = cap;
      }
      capturedBaseline = true;
      const baselineCash = bst.cash;
      const baselineDay = bst.day || 0;
      const needForceRng = candidates.some(c => c && (c.seed !== undefined || (c.cfg && c.cfg.random)));
      if (needForceRng && !rngForceEnabled()) {
        await setForceRngUiChecked(true, { silent: true });
        changedForceRng = true;
      }
      if (interestOverride) {
        const ir = parseShopResult(await tasProfileCall('savestate', 'interest', '1', String(interestCash)));
        interestApplied = ir.ok;
      }
      for (let i = 0; i < candidates.length; i++) {
        if (bfAbort) break;
        const cand = candidates[i];
        if (statusEl) statusEl.textContent = labelPrefix + (i + 1) + '/' + candidates.length + ' ' + cand.name;
        const baseRes = { i, name: cand.name, pass: false, reason: '', seed: cand.seed !== undefined ? cand.seed : null, abortAfter: cand.abortAfter !== undefined ? cand.abortAfter : null };
        try {
          const rr = await bfRestoreBaseline({ timeoutMs: 8000 });
          if (!rr.ok) throw new Error('baseline restore failed: ' + (rr.msg || 'unknown'));
          if (bfAbort) break;
          resetSpaceEntryLocal();
          try { await tasSpaceCall('clear', '', '', ''); } catch (_) {}
          try { await clearCleanPathRng(); } catch (_) {}
          try { await clearDiyFullPowerRng(); } catch (_) {}
          try {
            window.__tasArmedDay = null;
            window.__tasArmedPackOpen = null;
            window.__tasArmedSpaceExit = null;
            window.__tasArmedRandomDay = null;
          } catch (_) {}
          if (cand.seed !== undefined) {
            if (!rngForceEnabled()) { await setForceRngUiChecked(true, { silent: true }); changedForceRng = true; }
            const sr = parseShopResult(await tasRngCall('seed', String((cand.seed >>> 0) || 1), '', ''));
            if (!sr.ok) throw new Error('RNG seed failed: ' + (sr.msg || ''));
          }
          const cfg = JSON.parse(JSON.stringify(cand.cfg || {}));
          const pilotOn = !!(cfg.pilot && (cfg.pilot.enabled === undefined || cfg.pilot.enabled !== false));
          const abortOn = !!(cfg.abort && cfg.abort.enabled !== false && Number(cfg.abort.after) >= 0);
          let autoAdvanceGuard = false;
          if (!pilotOn && !abortOn) {
            // Current SWF result-screen advance runs through the DAY abort/
            // pilot driver. A huge abort threshold enables that driver without
            // ever reaching the abort time during the candidate flight.
            cfg.abort = { enabled: true, after: Math.max(1000000, Math.ceil(maxFrames) + 1000) };
            autoAdvanceGuard = true;
          }
          const dayLine = 'DAY ' + JSON.stringify(cfg);
          const prep = await plannerPrepareEndNextDay(['END', dayLine], 0);
          if (!prep || !prep.ok) { window.__tasArmedDay = null; throw new Error((prep && prep.msg) || 'END/DAY pre-arm failed'); }
          const endRes = await plannerEndCommand(prep.enterSent ? { firstEnterDone: true } : null);
          if (!endRes.ok) { window.__tasArmedDay = null; throw new Error(endRes.msg || 'END failed'); }
          if (bfAbort) break;
          const dayRes = await runDayPlannerCommand(dayLine);
          if (!dayRes.ok) throw new Error(dayRes.msg || 'DAY failed');
          if (bfAbort) break;
          const tracker = bfTracker();
          bfTrackerAbsorb(tracker, dayRes.dayFields || {});
          const stopOnSpace = !minMoneyEnabled;
          const outcome = await bfWaitDayOutcome({ tracker, maxFrames, timeoutMs: flightTimeoutMs, stopOnSpace, pollMs });
          if (outcome.aborted || bfAbort) break;
          const t = tracker;
          const spaceRec = outcome.spaceRec || ((spaceEntryRecord && spaceEntryRecord.seen) ? Object.assign({}, spaceEntryRecord) : null);
          if (spaceRec) {
            t.finishReached = true;
            const sAlt = bfNumVal(spaceRec.alt); if (Number.isFinite(sAlt) && (!Number.isFinite(t.maxAlt) || sAlt > t.maxAlt)) t.maxAlt = sAlt;
            const sThr = bfNumVal(spaceRec.threshold); if (Number.isFinite(sThr) && sThr > 0) t.finishAlt = sThr;
          }
          const reachedSpace = !!spaceRec;
          const maxAlt = Number.isFinite(t.maxAlt) ? t.maxAlt : (spaceRec && Number.isFinite(bfNumVal(spaceRec.alt)) ? bfNumVal(spaceRec.alt) : null);
          const finishAlt = Number.isFinite(t.finishAlt) ? t.finishAlt : (spaceRec && Number.isFinite(bfNumVal(spaceRec.threshold)) ? bfNumVal(spaceRec.threshold) : null);
          const reachedFinish = !!(t.finishReached || reachedSpace || (maxAlt !== null && finishAlt !== null && maxAlt >= finishAlt));
          const cashAfter = Number.isFinite(outcome.cashAfter) ? outcome.cashAfter : NaN;
          let totalCash = Number.isFinite(t.resultCash) ? t.resultCash : null;
          if (totalCash === null && Number.isFinite(cashAfter) && Number.isFinite(baselineCash)) totalCash = cashAfter - baselineCash;
          const readyTick = t.readyTick >= 0 ? t.readyTick : bfNumVal(dayRes.dayFields && dayRes.dayFields.dayReadyTick);
          const doneTick = t.doneTick >= 0 ? t.doneTick : bfNumVal(dayRes.dayFields && dayRes.dayFields.dayDoneTick);
          const resultFrame = t.resultFrame >= 0 ? t.resultFrame : NaN;
          const takeoff = t.takeoff >= 0 ? t.takeoff : NaN;
          const spaceTick = spaceRec ? bfNumVal(spaceRec.swfTick) : NaN;
          const returnTick = (outcome.kind === 'shop' || outcome.kind === 'endgame') ? t.clock : NaN;
          let framesFromReady = null;
          if (Number.isFinite(readyTick) && readyTick >= 0) {
            if (Number.isFinite(resultFrame) && resultFrame >= readyTick) framesFromReady = resultFrame - readyTick;
            else if (Number.isFinite(spaceTick) && spaceTick >= readyTick) framesFromReady = spaceTick - readyTick;
            else if (Number.isFinite(returnTick) && returnTick >= readyTick) framesFromReady = returnTick - readyTick;
          }
          const launcherFrames = (Number.isFinite(readyTick) && readyTick >= 0 && Number.isFinite(doneTick) && doneTick >= readyTick) ? doneTick - readyTick : null;
          const flightFrames = (Number.isFinite(takeoff) && takeoff >= 0 && Number.isFinite(resultFrame) && resultFrame >= takeoff) ? resultFrame - takeoff : null;
          const returnFrames = (Number.isFinite(readyTick) && readyTick >= 0 && Number.isFinite(returnTick) && returnTick >= readyTick) ? returnTick - readyTick : null;
          let ok = !!outcome.ok;
          let reason = outcome.ok ? '' : (outcome.error || 'day-failed');
          let pass = ok;
          if (pass && minMoneyEnabled && !(Number.isFinite(totalCash) && totalCash >= minMoney)) { pass = false; reason = 'money'; }
          if (pass && requireFinish && !reachedFinish) { pass = false; reason = 'finish'; }
          results.push(Object.assign({}, baseRes, {
            pass, reason,
            framesFromReady,
            totalCash: Number.isFinite(totalCash) ? totalCash : null,
            maxAltitude: maxAlt,
            finishAlt,
            reachedSpace,
            reachedFinish,
            launcherFrames,
            flightFrames,
            returnFrames,
            flightTimeMs: Number.isFinite(t.flightTimeMs) ? t.flightTimeMs : null,
            rawTicks: {
              dayReadyTick: Number.isFinite(t.readyTick) && t.readyTick >= 0 ? t.readyTick : null,
              dayDoneTick: Number.isFinite(t.doneTick) && t.doneTick >= 0 ? t.doneTick : null,
              takeoff: Number.isFinite(takeoff) ? takeoff : null,
              abortTrigFrame: t.abortTrigFrame >= 0 ? t.abortTrigFrame : null,
              abortRegFrame: t.abortRegFrame >= 0 ? t.abortRegFrame : null,
              abortPressFrame: t.abortPressFrame >= 0 ? t.abortPressFrame : null,
              resultFrame: Number.isFinite(resultFrame) ? resultFrame : null,
              returnClock: Number.isFinite(returnTick) ? returnTick : null,
              pullTicks: Number.isFinite(t.pullTicks) ? t.pullTicks : null,
              pullNorm: Number.isFinite(t.pullNorm) ? t.pullNorm : null,
              powerMult: Number.isFinite(t.powerMult) ? t.powerMult : null,
            },
            earlyStop: !!outcome.earlyStop,
            autoAdvance: autoAdvanceGuard ? 'abort-guard' : '',
            day: outcome.kind || (outcome.ok ? 'done' : 'error'),
            worker: labelPrefix || undefined,
          }));
        } catch (e) {
          const msg = String((e && e.message) || e);
          if (bfAbort && /aborted/i.test(msg)) break;
          results.push(Object.assign({}, baseRes, { pass: false, reason: msg, error: msg }));
        } finally {
          try {
            window.__tasArmedDay = null;
            window.__tasArmedPackOpen = null;
            window.__tasArmedSpaceExit = null;
            window.__tasArmedRandomDay = null;
          } catch (_) {}
          try { await clearCleanPathRng(); } catch (_) {}
          try { await clearDiyFullPowerRng(); } catch (_) {}
        }
        report(results, i, candidates.length);
      }
    } finally {
      try { await clearCleanPathRng(); } catch (_) {}
      try { await clearDiyFullPowerRng(); } catch (_) {}
      if (changedForceRng) { try { await setForceRngUiChecked(prevForceRng, { silent: true }); } catch (_) {} }
      if (capturedBaseline) {
        try { await bfRestoreBaseline({ save: !!opts.saveBaselineOnFinish, timeoutMs: 8000 }); } catch (_) {}
      }
      if (interestApplied || interestOverride) {
        try { await tasProfileCall('savestate', 'interest', '0', '0'); } catch (_) {}
      }
      try { resetSpaceEntryLocal(); } catch (_) {}
    }
    return results;
  }

  async function runSingleBruteForce(candidates, opts) {
    bruteForcing = true; bfAbort = false;
    bfResultsEl.value = '';
    const statusEl = $('bfStatus');
    const workerNote = String((opts && opts.workerNote) || '');
    setStatus('Brute force capturing day baseline...');
    if (statusEl) statusEl.textContent = 'capturing baseline...';
    try {
      const cap = await bfEnsureBaselineCapture();
      if (!cap.ok) throw new Error(cap.msg || 'baseline capture failed');
      setStatus('Brute force running: ' + candidates.length + ' candidates (day baseline: day ' + (cap.day || '?') + ', cash ' + (Number.isFinite(cap.cash) ? cap.cash : '?') + ')');
      const results = await runBfCandidates(candidates, Object.assign({}, opts, {
        saveBaselineOnFinish: true,
        onProgress: (res) => { bfResultsEl.value = res.slice(-30).map(r => JSON.stringify(r)).join('\n'); },
      }));
      const view = bfRenderResults(results);
      bfResultsEl.value = view.text;
      if (statusEl) statusEl.textContent = (bfAbort ? 'stopped' : ('done ' + view.passed.length + '/' + results.length + ' passed, top=' + (view.top5[0] ? view.top5[0].framesFromReady + 'f' : 'none'))) + (workerNote ? '; ' + workerNote : '');
      setStatus((bfAbort ? 'Brute force stopped' : 'Brute force done: ' + view.passed.length + '/' + results.length + ' passed') + (workerNote ? ' (' + workerNote + ')' : ''));
    } finally {
      bruteForcing = false;
    }
  }

  async function runBruteForce() {
    if (bruteForcing) { setStatus('Brute force already running (press Stop BF to reset)'); return; }
    if (!hasBridge()) { setStatus('Bridge not connected'); return; }
    let ss = null;
    try { ss = await bfShopState(); } catch (e) { ss = { ok: false, msg: String((e && e.message) || e) }; }
    if (!ss || !ss.ok || ss.screen !== 'shop') {
      setStatus('Brute force requires being in the shop' + (ss && ss.screen ? ' (current screen=' + ss.screen + ')' : ''));
      return;
    }
    let candidates;
    try { candidates = buildBfCandidates(); } catch (e) { setStatus('BF config error: ' + e.message); return; }
    if (!candidates.length) { setStatus('No brute force candidates'); return; }
    const opts = {
      maxFrames: Math.max(60, Number($('bfMaxFrames')?.value) || 3600),
      minMoneyEnabled: !!$('bfMinMoneyEnabled')?.checked,
      minMoney: Number($('bfMinMoney')?.value) || 0,
      requireFinish: !!$('bfRequireFinish')?.checked,
      interestOverride: !!$('bfInterestOverride')?.checked,
      interestCash: Number($('bfInterestCash')?.value) || 0,
    };
    const requestedWorkers = Math.max(1, Math.min(8, Number($('bfWorkers')?.value) || 1));
    let workerNote = '';
    if (requestedWorkers > 1) {
      workerNote = 'workers=' + requestedWorkers + ' ignored: sequential in one ' + (nativeMode ? 'Ruffle process' : 'tab (Ruffle pauses in background tabs)');
      setStatus('Brute force: ' + workerNote + '.');
    }
    await runSingleBruteForce(candidates, Object.assign({}, opts, { workerNote }));
  }

  // --- Planner input recommendation overlay ---
  // Detects adjacent same-slot lines such as
  //   Launcher Buy Russian Roulette
  //   Launcher upgrade 9
  // where the stock Shift+click buy-max frame loop followed by a shorter
  // downgrade reaches the same final level in fewer frames:
  //   Launcher Buy Russian Roulette max
  //   Launcher downgrade D     (D = item base maxLevel - desired upgrade level)
  // Frames use the current Input packing setting (multi-input packing counts:
  // buy leaves UpgradeBar shown so numeric upgrade = 3 levels/frame with
  // packing, numeric downgrade = 2 levels/frame; without packing each level is
  // one frame). A transparent red box covers the two planner textarea lines;
  // right-click opens the suggestion popup and Enter applies the rewrite.
  const plannerRecUi = { recs: [], boxRects: [], activeIndex: -1, popupOpen: false };

  function computePlannerRecommendations() {
    const ta = $('plannerText');
    if (!ta) return [];
    const lines = String(ta.value || '').split(/\r?\n/);
    const packOn = inputPackingEnabled();
    const recs = [];
    for (let i = 0; i + 1 < lines.length; i++) {
      const rawA = lines[i];
      const rawB = lines[i + 1];
      const a = String(rawA || '').trim();
      const b = String(rawB || '').trim();
      if (!a || !b || a.startsWith('#') || a.startsWith('//') || b.startsWith('#') || b.startsWith('//')) continue;
      const cmdA = parseShopLine(a);
      const cmdB = parseShopLine(b);
      if (!cmdA || cmdA.error || !cmdB || cmdB.error) continue;
      if (String(cmdA.action || '').toLowerCase() !== 'buy' || cmdA.buyMax) continue;
      if (String(cmdB.action || '').toLowerCase() !== 'upgrade') continue;
      if (shopCanonSlotName(cmdA.slot) !== shopCanonSlotName(cmdB.slot)) continue;
      const upArg = String(cmdB.item || '').trim();
      if (!/^\d+$/.test(upArg)) continue;
      const targetLevel = Math.floor(Number(upArg));
      if (!(targetLevel > 0)) continue;
      const item = findShopItemByArg(shopSlotType(cmdA.slot), cmdA.item);
      if (!item) continue;
      const maxLevel = Number(item.maxLevel);
      if (!Number.isFinite(maxLevel) || maxLevel <= 0 || targetLevel > maxLevel) continue;
      const downgradeLevels = maxLevel - targetLevel;
      const scrollFrames = itemScrollExtraFrames(item.id) || 0;
      const buyFrames = 2 + scrollFrames;
      const origUpgradeFrames = packOn ? Math.ceil(targetLevel / 3) : targetLevel;
      const origFrames = buyFrames + origUpgradeFrames;
      const newDowngradeFrames = downgradeLevels > 0 ? (packOn ? Math.ceil(downgradeLevels / 2) : downgradeLevels) : 0;
      const newFrames = buyFrames + newDowngradeFrames;
      const saveFrames = origFrames - newFrames;
      if (!(saveFrames > 0)) continue;
      const newLines = [];
      newLines.push(String(rawA).replace(/\s+$/, '') + ' max');
      if (downgradeLevels > 0) {
        const replacedB = String(rawB).replace(/^(\s*.+?)\bupgrade\b\s+\S+.*$/i, (mm, pre) => String(pre).replace(/\s+$/, '') + ' downgrade ' + downgradeLevels);
        newLines.push(replacedB);
      }
      const slotDisp = cmdA.slot ? (String(cmdA.slot).charAt(0).toUpperCase() + String(cmdA.slot).slice(1)) : (String(cmdB.slot || 'Slot'));
      recs.push({
        startLine: i,
        endLine: i + 1,
        rawLines: [String(rawA), String(rawB)],
        replacementLines: newLines,
        suggestedText: newLines.join(' | '),
        saveFrames,
        origFrames,
        newFrames,
        targetLevel,
        downgradeLevels,
        maxLevel,
        itemId: item.id,
        itemName: item.name,
        caveat: 'Assuming ' + slotDisp + ' over-levels are disabled or less than 1 over-level is affordable, and buy max can afford level ' + maxLevel + '.',
      });
    }
    return recs;
  }

  function hidePlannerRecPopup() {
    const popup = $('plannerRecPopup');
    if (popup) popup.hidden = true;
    plannerRecUi.popupOpen = false;
    plannerRecUi.activeIndex = -1;
  }

  function renderPlannerRecommendBoxes() {
    const ta = $('plannerText');
    const overlay = $('plannerRecOverlay');
    if (!ta || !overlay) return;
    const recs = computePlannerRecommendations();
    plannerRecUi.recs = recs;
    plannerRecUi.boxRects = [];
    overlay.innerHTML = '';
    if (!recs.length) {
      overlay.style.display = 'none';
      return;
    }
    const cs = window.getComputedStyle ? window.getComputedStyle(ta) : null;
    const fontSize = parseFloat(cs && cs.fontSize) || 12;
    let lineHeight = parseFloat(cs && cs.lineHeight);
    if (!Number.isFinite(lineHeight)) lineHeight = fontSize * 1.4;
    const padTop = parseFloat(cs && cs.paddingTop) || 0;
    const padLeft = parseFloat(cs && cs.paddingLeft) || 0;
    const padRight = parseFloat(cs && cs.paddingRight) || 0;
    const borderTop = parseFloat(cs && cs.borderTopWidth) || 0;
    const borderLeft = parseFloat(cs && cs.borderLeftWidth) || 0;
    overlay.style.display = 'block';
    overlay.style.left = ta.offsetLeft + 'px';
    overlay.style.top = ta.offsetTop + 'px';
    overlay.style.width = ta.offsetWidth + 'px';
    overlay.style.height = ta.offsetHeight + 'px';
    const taRect = ta.getBoundingClientRect();
    const scrollTop = ta.scrollTop || 0;
    const boxWidth = Math.max(0, ta.clientWidth - padLeft - padRight);
    for (let k = 0; k < recs.length; k++) {
      const rec = recs[k];
      const topInTa = borderTop + padTop + rec.startLine * lineHeight - scrollTop;
      const height = lineHeight * (rec.endLine - rec.startLine + 1);
      const box = document.createElement('div');
      box.className = 'planner-rec-box';
      box.dataset.recIndex = String(k);
      box.dataset.startLine = String(rec.startLine);
      box.dataset.endLine = String(rec.endLine);
      box.title = 'Right-click for a faster planner rewrite';
      box.style.left = (borderLeft + padLeft) + 'px';
      box.style.top = topInTa + 'px';
      box.style.width = boxWidth + 'px';
      box.style.height = height + 'px';
      overlay.appendChild(box);
      plannerRecUi.boxRects.push({
        recIndex: k,
        left: taRect.left + borderLeft + padLeft,
        top: taRect.top + topInTa,
        width: boxWidth,
        height,
      });
    }
  }

  function showPlannerRecPopup(recIndex, clientX, clientY) {
    const popup = $('plannerRecPopup');
    const wrap = $('plannerTextWrap');
    if (!popup || !wrap) return;
    const recs = plannerRecUi.recs || [];
    const rec = recs[recIndex];
    if (!rec) return;
    popup.innerHTML = '';
    const main = document.createElement('div');
    main.className = 'rec-main';
    main.textContent = 'Change to: ' + rec.suggestedText + ' will save ' + rec.saveFrames + ' frame' + (rec.saveFrames === 1 ? '' : 's') + ', Apply?';
    const hint = document.createElement('div');
    hint.className = 'rec-hint';
    hint.textContent = 'press enter to apply';
    const caveat = document.createElement('div');
    caveat.className = 'rec-caveat';
    caveat.textContent = rec.caveat;
    popup.appendChild(main);
    popup.appendChild(hint);
    popup.appendChild(caveat);
    popup.hidden = false;
    plannerRecUi.activeIndex = recIndex;
    plannerRecUi.popupOpen = true;
    const wrapRect = wrap.getBoundingClientRect();
    const box = (plannerRecUi.boxRects || []).find(b => b.recIndex === recIndex);
    let left = box ? (box.left - wrapRect.left) : 8;
    let top = box ? (box.top - wrapRect.top + box.height + 4) : 8;
    popup.style.left = '0px';
    popup.style.top = '0px';
    const pr = popup.getBoundingClientRect();
    if (pr.width > 0) {
      const maxLeft = Math.max(0, wrap.clientWidth - pr.width - 4);
      left = Math.max(0, Math.min(left, maxLeft));
    }
    popup.style.left = Math.round(left) + 'px';
    popup.style.top = Math.round(top) + 'px';
  }

  function applyPlannerRecommendation() {
    const ta = $('plannerText');
    const rec = (plannerRecUi.recs || [])[plannerRecUi.activeIndex];
    if (!ta || !rec) { hidePlannerRecPopup(); return false; }
    const raw = String(ta.value || '');
    const eol = raw.includes('\r\n') ? '\r\n' : '\n';
    const lines = raw.split(/\r?\n/);
    if (rec.startLine < 0 || rec.endLine >= lines.length) { hidePlannerRecPopup(); return false; }
    lines.splice(rec.startLine, rec.endLine - rec.startLine + 1, ...rec.replacementLines);
    ta.value = lines.join(eol);
    try {
      const prefix = lines.slice(0, rec.startLine).join(eol);
      const pos = Math.min(ta.value.length, rec.startLine > 0 ? prefix.length + eol.length : 0);
      ta.focus();
      ta.setSelectionRange(pos, pos);
    } catch (_) {}
    try { ta.dispatchEvent(new Event('input', { bubbles: true })); } catch (_) {}
    hidePlannerRecPopup();
    renderPlannerRecommendBoxes();
    try { setStatus('Planner recommendation applied: ' + rec.suggestedText + ' (saves ' + rec.saveFrames + ' frame' + (rec.saveFrames === 1 ? '' : 's') + ')'); } catch (_) {}
    return true;
  }

  function initPlannerRecommendations() {
    const ta = $('plannerText');
    const wrap = $('plannerTextWrap');
    const overlay = $('plannerRecOverlay');
    const popup = $('plannerRecPopup');
    if (!ta || !wrap || !overlay || !popup) return;
    const refresh = () => {
      hidePlannerRecPopup();
      renderPlannerRecommendBoxes();
    };
    ta.addEventListener('input', refresh);
    ta.addEventListener('change', refresh);
    ta.addEventListener('scroll', () => {
      hidePlannerRecPopup();
      renderPlannerRecommendBoxes();
    });
    window.addEventListener('resize', () => {
      hidePlannerRecPopup();
      renderPlannerRecommendBoxes();
    });
    try {
      if (typeof ResizeObserver !== 'undefined') {
        const ro = new ResizeObserver(() => {
          hidePlannerRecPopup();
          renderPlannerRecommendBoxes();
        });
        ro.observe(ta);
      }
    } catch (_) {}
    for (const id of ['realisticShopTimings', 'inputPacking', 'overlevelsOff', 'overlevelsLevel']) {
      const el = $(id);
      if (el) el.addEventListener('change', refresh);
    }
    ta.addEventListener('contextmenu', (e) => {
      // Refresh boxes first so programmatic textarea updates (Load File, Add
      // DAY/PACK line, Clear) are reflected before hit-testing.
      renderPlannerRecommendBoxes();
      const hit = (plannerRecUi.boxRects || []).find(b =>
        e.clientX >= b.left && e.clientX <= b.left + b.width &&
        e.clientY >= b.top && e.clientY <= b.top + b.height);
      if (!hit) return;
      e.preventDefault();
      e.stopPropagation();
      showPlannerRecPopup(hit.recIndex, e.clientX, e.clientY);
    });
    popup.addEventListener('click', (e) => {
      e.preventDefault();
      applyPlannerRecommendation();
    });
    popup.addEventListener('contextmenu', (e) => {
      e.preventDefault();
      e.stopPropagation();
    });
    document.addEventListener('keydown', (e) => {
      if (!plannerRecUi.popupOpen) return;
      if (e.key === 'Enter') {
        e.preventDefault();
        e.stopPropagation();
        applyPlannerRecommendation();
      } else if (e.key === 'Escape') {
        e.preventDefault();
        e.stopPropagation();
        hidePlannerRecPopup();
      }
    }, true);
    document.addEventListener('mousedown', (e) => {
      if (!plannerRecUi.popupOpen) return;
      if (e.target === popup || popup.contains(e.target)) return;
      hidePlannerRecPopup();
    }, true);
    refresh();
  }

  function refreshPlannerRecommendations() {
    hidePlannerRecPopup();
    renderPlannerRecommendBoxes();
    try { refreshPlannerInputAssist(); } catch (_) {}
  }

  // --- Planner autocomplete (gray ghost text + Tab) and basic autocorrect ---
  // Ghost completion and autocorrect are UI helpers on the planner textarea;
  // they never execute planner lines or change game state. Autocomplete is
  // context-aware (line starters / slots / actions / items / modifiers / DAY /
  // RNG / START / ANGLE / open pack) and falls back to any shop item at the
  // start of a line, so typing "pres" shows the gray suffix "surized gas" and
  // Tab fills "Pressurized gas". Tab only intercepts when a completion exists
  // and the recommendation popup is closed. Autocorrect runs when a token is
  // finished with whitespace (input) or when the field loses focus: a token
  // that is not a known planner term (and not a valid partial prefix) and is a
  // small edit-distance match for a known term is replaced while preserving
  // simple capitalization. key=value tokens correct the key and word-like value
  // separately; comments and JSON-containing lines are never touched.
  let plannerLexiconCache = null;
  const plannerGhostUi = { active: null };
  let plannerAutocorrectBusy = false;

  function plannerItemDisplayName(it) {
    const name = String((it && it.name) || '');
    const id = String((it && it.id) || '');
    // The catalog stores this launcher as '"Kick" Starter'; the parser matches
    // by normalized name, so completion can show the cleaner unquoted form.
    if (id === 'kickstarter' || name === '"Kick" Starter') return 'Kick Starter';
    return name;
  }

  function getPlannerLexicon() {
    if (plannerLexiconCache) return plannerLexiconCache;
    const itemsByType = { body: [], launcher: [], stage: [], boost: [] };
    const wordCanon = new Map();
    const wordKeys = [];
    const validExtra = new Set();
    const addWord = (rawWord) => {
      let core = String(rawWord === null || rawWord === undefined ? '' : rawWord).trim();
      if (!core) return;
      core = core.replace(/^[^A-Za-z0-9]+|[^A-Za-z0-9]+$/g, '');
      if (!core || !/^[A-Za-z][A-Za-z'-]*$/.test(core)) return;
      const key = core.toLowerCase();
      if (!wordCanon.has(key)) {
        wordCanon.set(key, core);
        wordKeys.push(key);
      }
    };
    const addWords = (text) => {
      for (const w of String(text || '').split(/\s+/)) addWord(w);
    };
    const slots = ['Body', 'Launcher', 'Stage 1', 'Stage 2', 'Stage 3', 'Stage 4', 'Boost 1', 'Boost 2', 'Boost 3', 'Boost 4'];
    const actions = ['buy', 'sell', 'upgrade', 'downgrade', 'copy'];
    const modifiers = ['max', 'full', 'all'];
    const directives = ['START', 'END', 'READY', 'NEXT DAY', 'DAY', 'OPEN PACK', 'RNG', 'ANGLE', 'LAUNCH ANGLE', 'BUY', 'CONVERT', 'ENTER CODE', 'OPEN BP SHOP', 'LEAVE BP SHOP', 'OPEN BLACK MARKET', 'OPEN MY PURCHASES', 'LEAVE MY PURCHASES', 'LEAVE BLACK MARKET', 'FAST FORWARD', 'SLOWMO', 'NORMAL SPEED', 'SPEED', 'REWIND', 'START FROM HERE'];
    const lineTerms = slots.concat(directives);
    const dayLaunchers = [
      'coil', 'omegaCoil', 'launchPad', 'emptyLauncher', 'slingshot', 'catapult', 'kickstarter',
      'bazooka', 'grenade', 'tiltCannon', 'bigBertha', 'cannonPowder', 'steamLauncher', 'ufo',
      'orbital', 'russianRoulette', 'explosive', 'nuclearReactor'
    ];
    const dayModes = ['none', 'click', 'special', 'random'];
    const dayKeys = [
      'clicks', 'offset', 'hold', 'gap', 'key', 'angle', 'events', 'random', 'randomLauncher',
      'outcome', 'cutscene', 'pilot', 'abort', 'abortAfter', 'abortEnabled', 'clean', 'cleanPath',
      'rngClean', 'seed', 'trigger', 'mode', 'launcher', 'name', 'dayPilot'
    ];
    const dayKeyCompletions = dayKeys.map((k) => k + '=');
    const cleanValues = ['true', 'false', 'yes', 'no', 'on', 'off', 'obstacles', 'path', 'clean', 'rng', 'none'];
    const dayValues = {
      random: ['true', 'false'],
      clean: cleanValues,
      cleanpath: cleanValues,
      rngclean: cleanValues,
      angle: ['off', 'none', 'clear', 'false'],
      outcome: ['killer', 'hit', 'dud'],
      cutscene: ['fastest', 'fast'],
      randomlauncher: ['russianRoulette', 'explosive', 'nuclearReactor'],
      abort: ['true', 'false'],
      abortenabled: ['true', 'false'],
      enabled: ['true', 'false']
    };
    const startTerms = ['story', 'classic', 'payload', 'sandbox', '200k', '500k', '1m', '4m', 'fast', 'norm', 'slow', 'slot',
      'forceRng', 'forceRng=on', 'forceRng=off', 'force-rng', 'cleanPath', 'cleanPath=all', 'cleanPath=off', 'clean-path',
      'obstacleRng', 'obstacleRng=all', 'obstacle-rng', 'diyFullPower', 'diyFullPower=all', 'diy'];
    const rngTerms = ['clean', 'off', 'clear', 'state', 'seed', 'queue', 'day='];
    const rngStreams = ['all', 'obstacleType', 'obstacleSpawn', 'obstacleFlip', 'obstacleAI', 'roulette', 'cutscene'];
    const angleTerms = ['off', 'none', 'clear'];
    const packTerms = ['immediate', 'continue', 'repeat', 'another', 'again'];
    const bonusShopNames = [];
    for (const it of BONUS_SHOP_SLOTS) {
      if (bonusShopNames.indexOf(it.name) < 0) bonusShopNames.push(it.name);
      if (bonusShopNames.indexOf(it.id) < 0) bonusShopNames.push(it.id);
    }
    const blackMarketTerms = ['booster pack', 'power pack', 'extra items', 'extended upgrades', 'cheat options', 'time warp', 'autopilot routines', 'bundle', 'best value bundle', 'earninator', 'floatifier', 'speedifier', 'smashifier', 'bonus points'];
    const extraWords = [
      ...dayLaunchers, ...dayModes, ...dayKeys,
      'true', 'false', 'yes', 'no', 'on', 'off', 'none', 'all', 'enabled', 'disabled', 'auto',
      'fastest', 'fast', 'norm', 'normal', 'slow', 'turbo', 'ff', 'fastforward', 'fast forward', 'slowmo', 'slomo', 'slow motion', 'toggle', 'normal speed', 'speed fast', 'speed slow', 'speed normal', 'rewind', 'restore', 'start from here', 'from here', 'start here', 'resume here',
      'killer', 'hit', 'dud', 'obstacles', 'path', 'clean', 'rng', 'tap', 'hold', 'up',
      'story', 'classic', 'classicmode', 'payload', 'payloadmode', 'sandbox', 'slot', 'slot1', 'slot2',
      'slot3', 'slot4', 'slot5', 'slot6', 'launch', 'omega', 'coil', 'pad', 'empty', 'kick', 'starter',
      'tilt', 'cannon', 'big', 'bertha', 'powder', 'steamshot', 'steam', 'launcher', 'alien', 'bait',
      'orbital', 'russian', 'roulette', 'explosives', 'nuclear', 'reactor', 'dayPilot', 'target',
      'deadband', 'boostOnStart', 'boostStart', 'boosts', 'boostMask', 'boostMode', 'boostDuration',
      'heightK', 'height', 'time', 'boostTime', 'fuel', 'boostFuel', 'speed', 'speedThreshold',
      'day', 'seed', 'queue', 'clear', 'arm', 'state', 'immediate', 'continue',
      'repeat', 'another', 'again', 'bp', 'enter', 'code', 'convert', 'sardines', 'to', 'into'
    ];
    const groups = [slots, actions, modifiers, directives, extraWords, startTerms, rngTerms, rngStreams, angleTerms, packTerms, bonusShopNames, blackMarketTerms];
    for (const group of groups) {
      for (const term of group) addWords(term);
    }
    for (const list of Object.values(dayValues)) {
      for (const term of list) addWords(term);
    }
    for (const it of SHOP_ITEM_CATALOG) {
      if (!it || !itemsByType[it.type] || !it.name) continue;
      const disp = plannerItemDisplayName(it);
      validExtra.add(String(it.id || '').toLowerCase());
      if (String(it.id || '').startsWith('empty')) continue;
      if (disp && itemsByType[it.type].indexOf(disp) < 0) itemsByType[it.type].push(disp);
      addWords(disp);
    }
    validExtra.add('slot1'); validExtra.add('slot2'); validExtra.add('slot3');
    validExtra.add('slot4'); validExtra.add('slot5'); validExtra.add('slot6');
    const allItems = [];
    for (const type of ['body', 'launcher', 'stage', 'boost']) {
      for (const name of itemsByType[type]) {
        if (allItems.indexOf(name) < 0) allItems.push(name);
      }
    }
    plannerLexiconCache = {
      itemsByType, allItems, wordCanon, wordKeys,
      correctionKeys: wordKeys.filter((k) => k.length >= 3),
      validExtra, slots, actions, modifiers, directives, lineTerms,
      dayLaunchers, dayModes, dayKeys, dayKeyCompletions, dayValues,
      startTerms, rngTerms, rngStreams, angleTerms, packTerms,
      bonusShopNames, blackMarketTerms,
    };
    return plannerLexiconCache;
  }

  function plannerGhostApplyTypedCase(suffix, raw) {
    const s = String(suffix || '');
    const r = String(raw || '');
    if (!s || !r) return s;
    const low = r.toLowerCase();
    const up = r.toUpperCase();
    if (r === low && r !== up) return s.toLowerCase();
    if (r === up && r !== low) return s.toUpperCase();
    return s;
  }

  function plannerGhostNormalizedSuffix(cand, normLen) {
    let consumed = 0;
    let idx = 0;
    while (idx < cand.length && consumed < normLen) {
      if (/[A-Za-z0-9]/.test(cand.charAt(idx))) consumed++;
      idx++;
    }
    return cand.slice(idx);
  }

  function plannerGhostMatchCandidates(rawPrefix, candidates, replaceStart, cursor) {
    const raw = String(rawPrefix === null || rawPrefix === undefined ? '' : rawPrefix);
    if (!raw) return null;
    const low = raw.toLowerCase();
    const normRaw = low.replace(/[^a-z0-9]/g, '');
    let normHit = null;
    for (const candRaw of (candidates || [])) {
      const cand = String(candRaw || '');
      if (!cand) continue;
      const clow = cand.toLowerCase();
      if (clow.startsWith(low)) {
        if (clow.length === low.length) return null;
        const suffix = plannerGhostApplyTypedCase(cand.slice(raw.length), raw);
        if (!suffix) return null;
        return {
          completion: cand,
          suffix,
          replaceStart,
          replaceEnd: cursor,
          matchedPrefix: raw,
          normalizedMatch: false,
        };
      }
      if (!normHit && normRaw) {
        const cn = clow.replace(/[^a-z0-9]/g, '');
        if (cn.length > normRaw.length && cn.startsWith(normRaw)) {
          const suffix = plannerGhostApplyTypedCase(plannerGhostNormalizedSuffix(cand, normRaw.length), raw);
          if (suffix) {
            normHit = {
              completion: cand,
              suffix,
              replaceStart,
              replaceEnd: cursor,
              matchedPrefix: raw,
              normalizedMatch: true,
            };
          }
        }
      }
    }
    return normHit;
  }

  function plannerParseSlotAt(tokens) {
    if (!tokens || !tokens.length) return null;
    const a = String(tokens[0].text || '').toLowerCase();
    if (a === 'body' || a === 'launcher') {
      return { type: a, count: 1, canonical: a === 'body' ? 'Body' : 'Launcher' };
    }
    if ((a === 'stage' || a === 'boost') && tokens.length >= 2 && /^[1-4]$/.test(String(tokens[1].text || ''))) {
      return { type: a, count: 2, canonical: (a === 'stage' ? 'Stage ' : 'Boost ') + tokens[1].text };
    }
    const compact = a.match(/^(stage|boost)([1-4])$/);
    if (compact) {
      return { type: compact[1], count: 1, canonical: (compact[1] === 'stage' ? 'Stage ' : 'Boost ') + compact[2] };
    }
    return null;
  }

  function plannerParseLineTokens(line) {
    const tokens = [];
    const re = /\S+/g;
    let m;
    while ((m = re.exec(line))) tokens.push({ text: m[0], start: m.index, end: m.index + m[0].length });
    return tokens;
  }

  function computePlannerCompletion(taOverride) {
    const ta = taOverride || $('plannerText');
    if (!ta) return null;
    const val = String(ta.value || '');
    if (ta.selectionStart !== ta.selectionEnd || ta.selectionStart === null || ta.selectionStart === undefined) return null;
    const cursor = ta.selectionStart;
    if (cursor <= 0 || cursor > val.length) return null;
    const lineStart = val.lastIndexOf('\n', cursor - 1) + 1;
    const nextNl = val.indexOf('\n', cursor);
    const lineEnd = nextNl < 0 ? val.length : nextNl;
    if (cursor !== lineEnd) return null; // inline completion is shown at the end of the current line
    const line = val.slice(lineStart, cursor);
    if (!line || /\s$/.test(line)) return null; // must end in a non-empty token
    if (/^\s*(#|\/\/)/.test(line)) return null;
    if (line.indexOf('{') >= 0 || line.indexOf('}') >= 0) return null; // JSON DAY/open pack payloads
    if ((line.match(/"/g) || []).length % 2 === 1) return null;
    const lex = getPlannerLexicon();
    const all = plannerParseLineTokens(line);
    if (!all.length) return null;
    const last = all[all.length - 1];
    if (last.end !== line.length) return null;
    const lower = (s) => String(s || '').toLowerCase();
    const finish = (cands, phraseStart) => {
      const rawPrefix = line.slice(phraseStart, cursor);
      return plannerGhostMatchCandidates(rawPrefix, cands, lineStart + phraseStart, cursor);
    };
    const finishToken = (cands, tok) => plannerGhostMatchCandidates(tok.text, cands, lineStart + tok.start, cursor);
    const t0 = lower(all[0].text);

    if (all.length === 1) {
      const lineHit = finish(lex.lineTerms, all[0].start);
      if (lineHit) return lineHit;
      return finish(lex.allItems, all[0].start);
    }

    if (t0 === 'open' || t0 === 'next') {
      if (all.length === 2) {
        const fulls = t0 === 'open' ? ['OPEN PACK', 'OPEN BP SHOP', 'OPEN BLACK MARKET', 'OPEN MY PURCHASES'] : ['NEXT DAY'];
        const raw = line.slice(all[0].start);
        for (const full of fulls) {
          if (raw.length < full.length && full.toLowerCase().startsWith(raw.toLowerCase())) {
            const hit = plannerGhostMatchCandidates(raw, [full], lineStart + all[0].start, cursor);
            if (hit) return hit;
          }
        }
        return null;
      }
      if (t0 === 'open' && all.length >= 3 && lower(all[1].text) === 'pack') {
        return finishToken(lex.packTerms, last);
      }
      return null;
    }

    if (t0 === 'leave') {
      if (all.length >= 2) return finish(['black market', 'bp shop', 'bonus shop', 'my purchases'], all[1].start);
      return null;
    }

    if (t0 === 'buy') {
      if (all.length >= 2) return finish(lex.blackMarketTerms, all[1].start);
      return null;
    }

    if (t0 === 'enter') {
      if (all.length === 2) return finish(['code:'], all[1].start);
      return null;
    }

    if (t0 === 'upgrade') {
      if (all.length === 2) return finish(lex.bonusShopNames, all[1].start);
      if (all.length >= 3) return finishToken(lex.modifiers, last);
      return null;
    }

    if (t0 === 'start') {
      if (all.length === 1) return null;
      return finishToken(lex.startTerms, last);
    }

    if (t0 === 'angle') {
      if (all.length === 1) return null;
      return finishToken(lex.angleTerms, last);
    }

    if (t0 === 'launch') {
      if (all.length === 2) {
        const raw = line.slice(all[0].start);
        if (raw.length < 'LAUNCH ANGLE'.length && 'launch angle'.startsWith(raw.toLowerCase())) {
          return plannerGhostMatchCandidates(raw, ['LAUNCH ANGLE'], lineStart + all[0].start, cursor);
        }
        return null;
      }
      return finishToken(lex.angleTerms, last);
    }

    if (t0 === 'day') {
      if (all.length === 2) return finish(lex.dayLaunchers, all[1].start);
      if (all.length === 3) return finishToken(lex.dayModes, last);
      if (all.length >= 4) {
        const eq = last.text.indexOf('=');
        if (eq >= 0) {
          const key = lower(last.text.slice(0, eq));
          const valueCands = lex.dayValues[key] || [];
          if (!valueCands.length) return null;
          const valueRaw = last.text.slice(eq + 1);
          return plannerGhostMatchCandidates(valueRaw, valueCands, lineStart + last.start + eq + 1, cursor);
        }
        return finishToken(lex.dayKeyCompletions, last);
      }
      return null;
    }

    if (t0 === 'rng') {
      if (all.length === 2) return finishToken(lex.rngTerms, last);
      const sub = lower(all[1].text);
      if (all.length === 3 && sub === 'clean') {
        if (last.text.indexOf('=') >= 0) return null;
        return finishToken(['off', 'clear', 'day='], last);
      }
      if (sub === 'queue' || sub === 'state' || sub === 'seed') {
        return finishToken(lex.rngStreams, last);
      }
      return null;
    }

    if (t0 === 'end' || t0 === 'ready') return null;

    const slotInfo = plannerParseSlotAt(all);
    if (slotInfo) {
      const slotEndIdx = slotInfo.count;
      if (all.length <= slotEndIdx) return null;
      if (all.length === slotEndIdx + 1) return finishToken(lex.actions, last);
      const action = lower(all[slotEndIdx].text);
      if (lex.actions.indexOf(action) < 0) return null;
      const afterAction = all.slice(slotEndIdx + 1);
      const prevTokens = afterAction.slice(0, -1);
      const itemCands = lex.itemsByType[slotInfo.type] || [];
      const isModifier = (text) => lex.modifiers.indexOf(lower(text)) >= 0;
      const arrowRel = prevTokens.findIndex((tk) => tk.text === '->' || tk.text === '=>');
      if (arrowRel < 0) {
        if ((action === 'sell' || action === 'copy') && prevTokens.length === 0 && (last.text === '-' || last.text === '=')) {
          const arrowCand = last.text === '=' ? '=>' : '->';
          return plannerGhostMatchCandidates(last.text, [arrowCand], lineStart + last.start, cursor);
        }
        if (action === 'copy') return null;
        if (action === 'upgrade' || action === 'downgrade') return finishToken(lex.modifiers, last);
        if (action === 'sell') return finish(itemCands, afterAction[0].start);
        if (action === 'buy') {
          if (prevTokens.length >= 1) {
            if (isModifier(prevTokens[0].text)) {
              const itemStart = afterAction[1].start;
              const rawPhrase = line.slice(itemStart, cursor);
              return plannerGhostMatchCandidates(rawPhrase, itemCands, lineStart + itemStart, cursor);
            }
            const prevLast = prevTokens[prevTokens.length - 1];
            const itemPhrase = line.slice(afterAction[0].start, prevLast.end);
            if (itemCands.some((n) => shopNormName(n) === shopNormName(itemPhrase))) {
              const modHit = finishToken(lex.modifiers, last);
              if (modHit) return modHit;
            }
          }
          const phraseStart = afterAction[0].start;
          const rawPhrase = line.slice(phraseStart, cursor);
          const itemHit = plannerGhostMatchCandidates(rawPhrase, itemCands, lineStart + phraseStart, cursor);
          if (itemHit) return itemHit;
          if (prevTokens.length === 0) {
            const modHit = finishToken(lex.modifiers, last);
            if (modHit) return modHit;
          }
          return null;
        }
        return null;
      }
      const arrowAbs = slotEndIdx + 1 + arrowRel;
      const afterArrow = all.slice(arrowAbs + 1);
      if (!afterArrow.length) return null;
      const phraseStart = afterArrow[0].start;
      const rawPhrase = line.slice(phraseStart, cursor);
      if (action === 'sell') {
        return plannerGhostMatchCandidates(rawPhrase, itemCands, lineStart + phraseStart, cursor);
      }
      if (action === 'copy') {
        if (slotInfo.type !== 'stage' && slotInfo.type !== 'boost') return null;
        const targets = lex.slots.filter((s) =>
          shopSlotType(s) === slotInfo.type && shopCanonSlotName(s) !== shopCanonSlotName(slotInfo.canonical));
        return plannerGhostMatchCandidates(rawPhrase, targets, lineStart + phraseStart, cursor);
      }
      return null;
    }

    // Not a recognized planner line prefix yet: allow completing an item name
    // from the start of the line (e.g. "pres" -> "Pressurized gas").
    return finish(lex.allItems, all[0].start);
  }

  function hidePlannerGhost() {
    const overlay = $('plannerGhostOverlay');
    if (overlay) {
      overlay.style.display = 'none';
      overlay.textContent = '';
      try {
        delete overlay.dataset.completion;
        delete overlay.dataset.suffix;
        delete overlay.dataset.replaceStart;
      } catch (_) {}
    }
    plannerGhostUi.active = null;
  }

  function renderPlannerGhost(taOverride) {
    try {
      const ta = taOverride || $('plannerText');
      const overlay = $('plannerGhostOverlay');
      if (!ta || !overlay) return null;
      if (document.activeElement !== ta) {
        hidePlannerGhost();
        return null;
      }
      const comp = computePlannerCompletion(ta);
      if (!comp || !comp.completion || !comp.suffix) {
        hidePlannerGhost();
        return null;
      }
      const cs = window.getComputedStyle ? window.getComputedStyle(ta) : null;
      const num = (name) => parseFloat(cs && cs[name]) || 0;
      const borderTop = num('borderTopWidth');
      const borderRight = num('borderRightWidth');
      const borderBottom = num('borderBottomWidth');
      const borderLeft = num('borderLeftWidth');
      if (cs) {
        overlay.style.fontFamily = cs.fontFamily;
        overlay.style.fontSize = cs.fontSize;
        overlay.style.fontWeight = cs.fontWeight;
        overlay.style.fontStyle = cs.fontStyle;
        overlay.style.lineHeight = cs.lineHeight;
        overlay.style.letterSpacing = cs.letterSpacing;
        overlay.style.wordSpacing = cs.wordSpacing;
        overlay.style.textTransform = cs.textTransform;
        overlay.style.textIndent = cs.textIndent;
        overlay.style.textAlign = cs.textAlign;
        overlay.style.direction = cs.direction;
        overlay.style.tabSize = cs.tabSize;
        overlay.style.whiteSpace = cs.whiteSpace || 'pre-wrap';
        overlay.style.overflowWrap = cs.overflowWrap || 'break-word';
        overlay.style.wordBreak = cs.wordBreak || 'break-word';
        overlay.style.paddingTop = cs.paddingTop;
        overlay.style.paddingRight = cs.paddingRight;
        overlay.style.paddingBottom = cs.paddingBottom;
        overlay.style.paddingLeft = cs.paddingLeft;
        overlay.style.borderTopWidth = cs.borderTopWidth;
        overlay.style.borderRightWidth = cs.borderRightWidth;
        overlay.style.borderBottomWidth = cs.borderBottomWidth;
        overlay.style.borderLeftWidth = cs.borderLeftWidth;
        overlay.style.borderStyle = 'solid';
        overlay.style.borderColor = 'transparent';
      }
      overlay.style.left = ta.offsetLeft + 'px';
      overlay.style.top = ta.offsetTop + 'px';
      overlay.style.width = (ta.clientWidth + borderLeft + borderRight) + 'px';
      overlay.style.height = (ta.clientHeight + borderTop + borderBottom) + 'px';
      overlay.style.display = 'block';
      overlay.textContent = '';
      const content = document.createElement('div');
      content.className = 'planner-ghost-content';
      content.style.marginTop = (-(ta.scrollTop || 0)) + 'px';
      content.style.marginLeft = (-(ta.scrollLeft || 0)) + 'px';
      content.appendChild(document.createTextNode(String(ta.value || '').slice(0, comp.replaceEnd)));
      const suffixEl = document.createElement('span');
      suffixEl.className = 'ghost-suffix';
      suffixEl.textContent = comp.suffix;
      content.appendChild(suffixEl);
      overlay.appendChild(content);
      overlay.dataset.completion = comp.completion;
      overlay.dataset.suffix = comp.suffix;
      overlay.dataset.replaceStart = String(comp.replaceStart);
      plannerGhostUi.active = comp;
      return comp;
    } catch (_) {
      try { hidePlannerGhost(); } catch (__) {}
      return null;
    }
  }

  function applyPlannerCompletion(taOverride) {
    const ta = taOverride || $('plannerText');
    if (!ta) return false;
    const comp = computePlannerCompletion(ta);
    if (!comp || !comp.completion) return false;
    const val = String(ta.value || '');
    if (comp.replaceStart < 0 || comp.replaceEnd < comp.replaceStart || comp.replaceEnd > val.length) return false;
    const next = val.slice(0, comp.replaceStart) + comp.completion + val.slice(comp.replaceEnd);
    ta.value = next;
    const pos = comp.replaceStart + comp.completion.length;
    try { ta.focus(); ta.setSelectionRange(pos, pos); } catch (_) {}
    try { ta.dispatchEvent(new Event('input', { bubbles: true })); } catch (_) {}
    try { renderPlannerGhost(ta); } catch (_) {}
    try {
      setStatus('Planner completion: ' + comp.matchedPrefix + ' -> ' + comp.completion);
    } catch (_) {}
    return true;
  }

  function plannerEditDistance(a, b, maxDist) {
    const m = a.length;
    const n = b.length;
    const limit = (maxDist === null || maxDist === undefined) ? 99 : maxDist;
    if (Math.abs(m - n) > limit) return 99;
    const d = [];
    for (let i = 0; i <= m; i++) {
      const row = new Array(n + 1).fill(0);
      row[0] = i;
      d.push(row);
    }
    for (let j = 0; j <= n; j++) d[0][j] = j;
    for (let i = 1; i <= m; i++) {
      for (let j = 1; j <= n; j++) {
        const cost = a[i - 1] === b[j - 1] ? 0 : 1;
        let v = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost);
        if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) {
          v = Math.min(v, d[i - 2][j - 2] + 1);
        }
        d[i][j] = v;
      }
    }
    return d[m][n];
  }

  function plannerApplyCaseLike(raw, canon) {
    const r = String(raw || '');
    const c = String(canon || '');
    if (!c) return c;
    const lower = r.toLowerCase();
    const upper = r.toUpperCase();
    const cl = c.toLowerCase();
    if (r === lower) return cl;
    if (r === upper && r !== lower) return c.toUpperCase();
    if (r.length > 1 && r.charAt(0) === upper.charAt(0) && r.slice(1) === r.slice(1).toLowerCase()) {
      return cl.charAt(0).toUpperCase() + cl.slice(1);
    }
    return c;
  }

  function plannerLowerWordSet(list) {
    const out = new Set();
    for (const w of (list || [])) {
      const s = String(w || '').toLowerCase();
      if (s) out.add(s);
    }
    return out;
  }

  function plannerAutocorrectPreferredSet(tokensBefore, kind, keyLower) {
    const lex = getPlannerLexicon();
    const toks = tokensBefore || [];
    const t0 = toks.length ? String(toks[0].text || '').toLowerCase() : '';
    if (kind === 'key') {
      if (t0 === 'day') return plannerLowerWordSet(lex.dayKeys);
      if (t0 === 'rng') return plannerLowerWordSet(lex.rngTerms);
      return null;
    }
    if (kind === 'value') {
      const kl = String(keyLower || '').toLowerCase();
      if (t0 === 'day' && lex.dayValues[kl]) return plannerLowerWordSet(lex.dayValues[kl]);
      return null;
    }
    if (t0 === 'day') {
      if (toks.length === 1) return plannerLowerWordSet(lex.dayLaunchers);
      if (toks.length === 2) return plannerLowerWordSet(lex.dayModes);
      return plannerLowerWordSet(lex.dayKeys);
    }
    if (t0 === 'start') return plannerLowerWordSet(lex.startTerms);
    if (t0 === 'angle' || t0 === 'launch') return plannerLowerWordSet(lex.angleTerms);
    if (t0 === 'rng') {
      if (toks.length === 1) return plannerLowerWordSet(lex.rngTerms);
      if (toks.length === 2 && String(toks[1].text || '').toLowerCase() === 'clean') return new Set(['off', 'clear', 'day']);
      return plannerLowerWordSet(lex.rngStreams);
    }
    if (t0 === 'open') {
      if (toks.length === 1) return new Set(['pack']);
      if (toks.length >= 3) return plannerLowerWordSet(lex.packTerms);
      return null;
    }
    if (t0 === 'next') return new Set(['day']);
    if (t0 === 'end' || t0 === 'ready') return null;
    const slotInfo = plannerParseSlotAt(toks);
    if (slotInfo) {
      if (toks.length === slotInfo.count) return plannerLowerWordSet(lex.actions);
      const action = String(toks[slotInfo.count].text || '').toLowerCase();
      if (action === 'copy') return plannerLowerWordSet(lex.slots);
      if (action === 'upgrade' || action === 'downgrade') return plannerLowerWordSet(lex.modifiers);
      if (action === 'buy' || action === 'sell') {
        const names = lex.itemsByType[slotInfo.type] || [];
        const itemWords = new Set();
        for (const name of names) {
          for (const w of String(name || '').split(/\s+/)) {
            let core = w.trim().replace(/^[^A-Za-z0-9]+|[^A-Za-z0-9]+$/g, '');
            if (core && /^[A-Za-z][A-Za-z'-]*$/.test(core)) itemWords.add(core.toLowerCase());
          }
        }
        const after = toks.slice(slotInfo.count + 1);
        if (action === 'buy' && after.length >= 1) {
          const isLeadMod = lex.modifiers.indexOf(String(after[0].text || '').toLowerCase()) >= 0;
          if (isLeadMod) return itemWords;
          const phraseNorm = shopNormName(after.map((t) => t.text).join(' '));
          const matchesItem = names.some((n) => shopNormName(n) === phraseNorm);
          if (matchesItem) return plannerLowerWordSet(lex.modifiers);
          return itemWords;
        }
        return itemWords;
      }
      return null;
    }
    return null;
  }

  function plannerAutocorrectWord(rawWord, preferredSet) {
    const raw = String(rawWord || '');
    if (raw.length < 2) return null;
    const lex = getPlannerLexicon();
    const low = raw.toLowerCase();
    if (lex.wordCanon.has(low) || lex.validExtra.has(low)) return null;
    if (lex.wordKeys.some((key) => key !== low && key.startsWith(low))) return null; // partial prefix, let completion handle it
    const maxDist = raw.length >= 8 ? 2 : 1;
    const pref = (preferredSet && typeof preferredSet.has === 'function') ? preferredSet : null;
    let bestCanon = null;
    let bestDist = 99;
    let bestPreferred = false;
    for (const key of lex.correctionKeys) {
      if (key.charAt(0) !== low.charAt(0)) continue;
      const dist = plannerEditDistance(low, key, maxDist);
      if (dist > maxDist) continue;
      const isPreferred = !!(pref && pref.has(key));
      if (dist < bestDist || (dist === bestDist && isPreferred && !bestPreferred)) {
        bestDist = dist;
        bestCanon = lex.wordCanon.get(key);
        bestPreferred = isPreferred;
        if (dist === 0) break;
      }
    }
    if (!bestCanon || bestDist > maxDist) return null;
    const replacement = plannerApplyCaseLike(raw, bestCanon);
    if (!replacement || replacement.toLowerCase() === low) return null;
    return replacement;
  }

  function plannerAutocorrectRange(ta, val, start, end) {
    if (start < 0 || end <= start || end > val.length) return null;
    const raw = val.slice(start, end);
    const lineStart = val.lastIndexOf('\n', start - 1) + 1;
    const nextNl = val.indexOf('\n', end);
    const lineText = val.slice(lineStart, nextNl < 0 ? val.length : nextNl);
    const linePrefix = val.slice(lineStart, start);
    if (/^\s*(#|\/\/)/.test(linePrefix + raw)) return null;
    if (lineText.indexOf('{') >= 0 || lineText.indexOf('}') >= 0) return null;
    if (linePrefix.indexOf('{') >= 0) return null;
    const lex = getPlannerLexicon();
    const tokensBefore = plannerParseLineTokens(linePrefix);
    let replacement = null;
    const eq = raw.indexOf('=');
    if (eq > 0) {
      const key = raw.slice(0, eq);
      const value = raw.slice(eq + 1);
      if (!/^[A-Za-z][A-Za-z0-9_]*$/.test(key)) return null;
      let newKey = key;
      let keyKnown = lex.wordCanon.has(key.toLowerCase()) || lex.validExtra.has(key.toLowerCase());
      if (!keyKnown) {
        const keyPref = plannerAutocorrectPreferredSet(tokensBefore, 'key', key.toLowerCase());
        const keyFix = plannerAutocorrectWord(key, keyPref);
        if (keyFix) { newKey = keyFix; keyKnown = true; }
      }
      let newValue = value;
      if (keyKnown && /^[A-Za-z][A-Za-z'-]*$/.test(value)) {
        const valPref = plannerAutocorrectPreferredSet(tokensBefore, 'value', key.toLowerCase());
        const valueFix = plannerAutocorrectWord(value, valPref);
        if (valueFix) newValue = valueFix;
      }
      if (newKey === key && newValue === value) return null;
      replacement = newKey + '=' + newValue;
    } else {
      if (!/^[A-Za-z][A-Za-z'-]*$/.test(raw)) return null;
      const wordPref = plannerAutocorrectPreferredSet(tokensBefore, 'word', null);
      replacement = plannerAutocorrectWord(raw, wordPref);
      if (!replacement) return null;
    }
    if (!replacement || replacement === raw) return null;
    return {
      raw,
      replacement,
      start,
      end,
      newVal: val.slice(0, start) + replacement + val.slice(end),
      delta: replacement.length - raw.length,
    };
  }

  function plannerAutocorrectAtCaret(ta, mode) {
    const val = String(ta.value || '');
    if (ta.selectionStart === null || ta.selectionStart === undefined || ta.selectionStart !== ta.selectionEnd) return false;
    const cursor = ta.selectionStart;
    if (cursor <= 0) return false;
    const before = val.slice(0, cursor);
    let start = -1;
    let end = -1;
    if (mode === 'blur' && cursor < val.length && /\s/.test(val.charAt(cursor - 1)) && !/\s/.test(val.charAt(cursor))) {
      return false; // caret sits at the start of a token; don't reach back to the previous one
    }
    if (/\s$/.test(before)) {
      let i = cursor - 1;
      while (i >= 0 && /\s/.test(before.charAt(i))) i--;
      if (i < 0) return false;
      end = i + 1;
      start = end;
      while (start > 0 && !/\s/.test(before.charAt(start - 1))) start--;
    } else if (mode === 'blur' && cursor < val.length && !/\s/.test(val.charAt(cursor))) {
      start = cursor;
      while (start > 0 && !/\s/.test(val.charAt(start - 1))) start--;
      end = cursor;
      while (end < val.length && !/\s/.test(val.charAt(end))) end++;
    } else {
      end = cursor;
      start = end;
      while (start > 0 && !/\s/.test(before.charAt(start - 1))) start--;
    }
    if (start < 0 || end <= start) return false;
    const fix = plannerAutocorrectRange(ta, val, start, end);
    if (!fix) return false;
    ta.value = fix.newVal;
    let caret = cursor;
    if (cursor >= fix.end) caret = cursor + fix.delta;
    else if (cursor > fix.start) caret = fix.start + Math.min(cursor - fix.start, fix.replacement.length);
    try { ta.setSelectionRange(caret, caret); } catch (_) {}
    try {
      setStatus('Planner autocorrected "' + fix.raw + '" -> "' + fix.replacement + '"');
    } catch (_) {}
    return true;
  }

  function runPlannerAutocorrectOnInput(ta) {
    if (plannerAutocorrectBusy || !ta) return false;
    const val = String(ta.value || '');
    const caret = ta.selectionStart;
    if (caret === null || caret === undefined) return false;
    if (!/\s$/.test(val.slice(0, caret))) return false;
    plannerAutocorrectBusy = true;
    try {
      return plannerAutocorrectAtCaret(ta, 'input');
    } finally {
      plannerAutocorrectBusy = false;
    }
  }

  function runPlannerAutocorrectOnBlur(ta) {
    if (plannerAutocorrectBusy || !ta) return false;
    plannerAutocorrectBusy = true;
    try {
      return plannerAutocorrectAtCaret(ta, 'blur');
    } finally {
      plannerAutocorrectBusy = false;
    }
  }

  function initPlannerAutocomplete() {
    const ta = $('plannerText');
    const overlay = $('plannerGhostOverlay');
    if (!ta || !overlay) return;
    ta.addEventListener('input', () => {
      let fixed = false;
      try { fixed = runPlannerAutocorrectOnInput(ta); } catch (_) {}
      if (fixed) {
        try { refreshPlannerRecommendations(); } catch (_) {}
      }
      try { renderPlannerGhost(ta); } catch (_) {}
    });
    ta.addEventListener('keydown', (e) => {
      if (e.key !== 'Tab' && e.keyCode !== 9) return;
      if (e.shiftKey || e.ctrlKey || e.altKey || e.metaKey) return;
      if (e.defaultPrevented || e.isComposing) return;
      if (plannerRecUi && plannerRecUi.popupOpen) return; // never steal Tab while a recommendation popup is open
      const comp = computePlannerCompletion(ta);
      if (!comp || !comp.completion) return;
      e.preventDefault();
      e.stopPropagation();
      applyPlannerCompletion(ta);
    });
    ta.addEventListener('blur', () => {
      hidePlannerGhost();
      let fixed = false;
      try { fixed = runPlannerAutocorrectOnBlur(ta); } catch (_) {}
      if (fixed) {
        try {
          if (plannerRecUi && plannerRecUi.popupOpen) renderPlannerRecommendBoxes();
          else refreshPlannerRecommendations();
        } catch (_) {}
      }
    });
    ta.addEventListener('focus', () => {
      try { renderPlannerGhost(ta); } catch (_) {}
    });
    ta.addEventListener('click', () => {
      try { renderPlannerGhost(ta); } catch (_) {}
    });
    ta.addEventListener('keyup', (e) => {
      if (e.key === 'Tab' || e.key === 'Enter' || e.key === 'Escape') return;
      try { renderPlannerGhost(ta); } catch (_) {}
    });
    ta.addEventListener('select', () => {
      try { renderPlannerGhost(ta); } catch (_) {}
    });
    ta.addEventListener('scroll', () => {
      try { renderPlannerGhost(ta); } catch (_) {}
    });
    document.addEventListener('selectionchange', () => {
      try {
        if (document.activeElement === ta) renderPlannerGhost(ta);
        else if (plannerGhostUi.active) hidePlannerGhost();
      } catch (_) {}
    });
    window.addEventListener('resize', () => {
      try {
        if (plannerGhostUi.active) renderPlannerGhost(ta);
      } catch (_) {}
    });
    try {
      if (typeof ResizeObserver !== 'undefined') {
        const ro = new ResizeObserver(() => {
          try {
            if (plannerGhostUi.active) renderPlannerGhost(ta);
          } catch (_) {}
        });
        ro.observe(ta);
      }
    } catch (_) {}
    hidePlannerGhost();
  }

  function refreshPlannerInputAssist() {
    try { renderPlannerGhost(); } catch (_) {}
  }

  // -------------------------------------------------------------------------
  // Settings export/import + launcher auto-run
  // Export Settings writes ltf3-tas-settings.json containing the current
  // program options (profile setup, fast/cutscene skip, shop timing modes,
  // RNG options, Pack Planner force/RP model, fixed delta) plus current
  // planner text. LTF3TASSteam.exe's Max bonus preset auto-import area passes
  // this settings file and an optional planner file to the control panel via
  // server.js /api/native/autorun?cid=<cid>; the panel applies the settings,
  // ensures fast settings + predictive cutscene skip, waits for the one-time
  // Max bonus fresh-profile load reset, and starts the imported planner
  // automatically (realistic START menu macro + fast speed key).
  // -------------------------------------------------------------------------
  function tasSettingsCheckbox(id) { const el = $(id); return !!(el && el.checked); }
  function tasSettingsValue(id) { const el = $(id); return el ? String(el.value == null ? '' : el.value) : ''; }
  function collectTasSettings() {
    try { if (!overlevelSettings) loadOverlevelSettings(); } catch (_) {}
    try { if (!customUnlockSettings) loadCustomUnlockSettings(); } catch (_) {}
    try { if (!packForceLoaded) loadPackForceState(); } catch (_) {}
    let scrollOverrides = '';
    try { scrollOverrides = String(localStorage.getItem(SHOP_SCROLL_STORAGE_KEY) || ''); } catch (_) {}
    return {
      schema: 'ltf3-tas-settings',
      version: 1,
      exportedAt: new Date().toISOString(),
      program: {
        fastSettings: tasSettingsCheckbox('fastSettings'),
        autoSkipCutscenes: tasSettingsCheckbox('autoSkipCutscenes'),
        autoDayStates: tasSettingsCheckbox('autoDayStates'),
        predictiveSkip: tasSettingsCheckbox('predictiveSkip'),
        forceRng: tasSettingsCheckbox('forceRng'),
        rngEnabled: tasSettingsCheckbox('rngEnabled'),
        rngSeed: tasSettingsValue('rngSeed'),
        ruffleSeed: tasSettingsValue('ruffleSeed'),
        cleanPathEnabled: tasSettingsCheckbox('cleanPathEnabled'),
        cleanPathDay: tasSettingsValue('cleanPathDay'),
        diyFullPowerEnabled: tasSettingsCheckbox('diyFullPowerEnabled'),
        diyFullPowerDay: tasSettingsValue('diyFullPowerDay'),
        presetMaxBonus: maxBonusPresetActive(),
        tasFixedDelta: tasSettingsCheckbox('tasFixedDelta'),
        tasDelta: tasSettingsValue('tasDelta'),
        realisticShopTimings: tasSettingsCheckbox('realisticShopTimings'),
        accurateShopInputs: tasSettingsCheckbox('accurateShopInputs'),
        inputPacking: tasSettingsCheckbox('inputPacking'),
        deleteSaveNoConfirm: tasSettingsCheckbox('deleteSaveNoConfirm'),
        packLineImmediateContinue: tasSettingsCheckbox('packLineImmediateContinue'),
        packFinishDay: String(getPackFinishDay()),
        packRpModelEnabled: tasSettingsCheckbox('packRpModelEnabled'),
        packRpHours: tasSettingsValue('packRpHours'),
        packRpHalved: tasSettingsCheckbox('packRpHalved'),
        unlockAllItems: tasSettingsCheckbox('unlockAllItems'),
        unlockAllUpgrades: tasSettingsCheckbox('unlockAllUpgrades'),
        overlevelsOff: tasSettingsCheckbox('overlevelsOff'),
        bonusShopOff: tasSettingsCheckbox('bonusShopOff'),
        overlevelsLevel: tasSettingsValue('overlevelsLevel'),
        overlevelsPerCategory: tasSettingsCheckbox('overlevelsPerCategory'),
        overlevelsBody: tasSettingsValue('overlevelsBody'),
        overlevelsStage: tasSettingsValue('overlevelsStage'),
        overlevelsBoost: tasSettingsValue('overlevelsBoost'),
        overlevelsBonus: tasSettingsValue('overlevelsBonus')
      },
      customUnlocks: customUnlockSettings ? Object.assign({}, customUnlockSettings) : null,
      overlevelSettings: overlevelSettings ? Object.assign({}, overlevelSettings) : null,
      packForce: {
        enabled: !!(packForceState && packForceState.enabled),
        pack: Number(packForceState && packForceState.pack),
        count: Number(packForceState && packForceState.count),
        forced: (packForceState && Array.isArray(packForceState.forced)) ? packForceState.forced.slice() : []
      },
      scrollOverrides: scrollOverrides,
      planner: $('plannerText') ? String($('plannerText').value || '') : ''
    };
  }
  async function applyTasSettingsPayload(payload, opts) {
    const o = opts || {};
    if (!payload || typeof payload !== 'object' || Array.isArray(payload)) throw new Error('settings JSON must be an object');
    const program = (payload.program && typeof payload.program === 'object' && !Array.isArray(payload.program)) ? payload.program : payload;
    const setCheck = (id, v) => { const el = $(id); if (el && el.type === 'checkbox' && v !== undefined && v !== null) el.checked = !!v; };
    const setVal = (id, v) => { const el = $(id); if (el && v !== undefined && v !== null) el.value = String(v); };
    if (!o.preservePreset && program.presetMaxBonus !== undefined) {
      const wantPreset = !!program.presetMaxBonus;
      if (wantPreset !== maxBonusPresetActive()) setPlannerPresetMaxBonus(wantPreset, { silent: true });
    }
    if (!customUnlockSettings) loadCustomUnlockSettings();
    const cu = (payload.customUnlocks && typeof payload.customUnlocks === 'object' && !Array.isArray(payload.customUnlocks)) ? payload.customUnlocks : null;
    if (cu) {
      for (const it of unlockableCatalogItems()) {
        if (Object.prototype.hasOwnProperty.call(cu, it.id)) customUnlockSettings[it.id] = !!cu[it.id];
      }
      saveCustomUnlockSettings();
    } else if (program.unlockAllItems !== undefined) {
      for (const it of unlockableCatalogItems()) customUnlockSettings[it.id] = !!program.unlockAllItems;
      saveCustomUnlockSettings();
    }
    setCheck('unlockAllItems', program.unlockAllItems);
    setCheck('unlockAllUpgrades', program.unlockAllUpgrades);
    const ovIn = (payload.overlevelSettings && typeof payload.overlevelSettings === 'object' && !Array.isArray(payload.overlevelSettings)) ? payload.overlevelSettings : null;
    if (ovIn) {
      overlevelSettings = {
        all: overlevelClamp(ovIn.all !== undefined ? ovIn.all : 10),
        perCategory: !!ovIn.perCategory,
        body: overlevelClamp(ovIn.body !== undefined ? ovIn.body : 10),
        stage: overlevelClamp(ovIn.stage !== undefined ? ovIn.stage : 10),
        boost: overlevelClamp(ovIn.boost !== undefined ? ovIn.boost : 10),
        bonus: overlevelClamp(ovIn.bonus !== undefined ? ovIn.bonus : 10)
      };
      try { saveOverlevelSettings(); } catch (_) {}
    }
    setCheck('overlevelsOff', program.overlevelsOff);
    setCheck('bonusShopOff', program.bonusShopOff);
    try { syncOverlevelUi(); } catch (_) {}
    if (payload.scrollOverrides !== undefined && typeof payload.scrollOverrides === 'string') {
      try {
        if (payload.scrollOverrides) localStorage.setItem(SHOP_SCROLL_STORAGE_KEY, payload.scrollOverrides);
        else localStorage.removeItem(SHOP_SCROLL_STORAGE_KEY);
      } catch (_) {}
      try { loadScrollTableOverrides(); } catch (_) {}
    }
    try { updateUnlockAllCheckbox(); updateCustomUnlockCount(); renderCustomUnlockList(); refreshScrollTableLocal(); } catch (_) {}
    const pf = (payload.packForce && typeof payload.packForce === 'object' && !Array.isArray(payload.packForce)) ? payload.packForce : null;
    if (pf) {
      try {
        localStorage.setItem(PACK_FORCE_STORAGE_KEY, JSON.stringify({
          enabled: !!pf.enabled,
          pack: packClampInt(pf.pack, 0, 4, 1),
          count: packClampInt(pf.count, 1, 12, 5),
          forced: Array.isArray(pf.forced) ? pf.forced : []
        }));
      } catch (_) {}
      try { packForceLoaded = false; loadPackForceState(); } catch (_) {}
    } else if (payload.storage && typeof payload.storage.packForce === 'string' && payload.storage.packForce) {
      try { localStorage.setItem(PACK_FORCE_STORAGE_KEY, payload.storage.packForce); packForceLoaded = false; loadPackForceState(); } catch (_) {}
    }
    try { packForceStateChanged(false); } catch (_) {}
    setCheck('packLineImmediateContinue', program.packLineImmediateContinue);
    setVal('packFinishDay', program.packFinishDay);
    try { syncPackFinishDayInput(); } catch (_) {}
    setCheck('packRpModelEnabled', program.packRpModelEnabled);
    setVal('packRpHours', program.packRpHours);
    setCheck('packRpHalved', program.packRpHalved);
    try { updatePackForceStatus(validatePackForceFormation(packForceState), ''); } catch (_) {}
    try { refreshPackOddsTable(); } catch (_) {}
    setCheck('realisticShopTimings', program.realisticShopTimings);
    setCheck('accurateShopInputs', program.accurateShopInputs);
    setCheck('inputPacking', program.inputPacking);
    setCheck('deleteSaveNoConfirm', program.deleteSaveNoConfirm);
    if (program.deleteSaveNoConfirm !== undefined) { try { setDeleteSaveNoConfirmPref(!!program.deleteSaveNoConfirm); } catch (_) {} }
    setCheck('tasFixedDelta', program.tasFixedDelta);
    setVal('tasDelta', program.tasDelta);
    if (program.tasFixedDelta !== undefined || program.tasDelta !== undefined) {
      try {
        const fixedEl = $('tasFixedDelta');
        const deltaEl = $('tasDelta');
        setTasFixedDelta(!!(fixedEl && fixedEl.checked), Number(deltaEl && deltaEl.value) || 1);
      } catch (_) {}
    }
    setCheck('rngEnabled', program.rngEnabled);
    setVal('rngSeed', program.rngSeed);
    setVal('ruffleSeed', program.ruffleSeed);
    try { syncRuffleSeedUi(); } catch (_) {}
    const rngOn = !!(program.cleanPathEnabled || program.diyFullPowerEnabled);
    if (program.forceRng !== undefined) {
      const wantForce = !!program.forceRng;
      if (wantForce !== rngForceEnabled()) { try { await setForceRngUiChecked(wantForce, { silent: true }); } catch (_) {} }
    } else if (rngOn && !rngForceEnabled()) {
      try { await setForceRngUiChecked(true, { silent: true }); } catch (_) {}
    }
    setCheck('cleanPathEnabled', program.cleanPathEnabled);
    setVal('cleanPathDay', program.cleanPathDay);
    setCheck('diyFullPowerEnabled', program.diyFullPowerEnabled);
    setVal('diyFullPowerDay', program.diyFullPowerDay);
    try { updateCleanPathUi(); updateDiyFullPowerUi(); } catch (_) {}
    setCheck('fastSettings', program.fastSettings);
    setCheck('autoSkipCutscenes', program.autoSkipCutscenes);
    setCheck('autoDayStates', program.autoDayStates);
    if (program.autoDayStates !== undefined) {
      saveAutoDayStatesPref(!!program.autoDayStates);
      try { await applyAutoDayStatesSetting({ silent: true }); } catch (_) {}
    }
    setCheck('predictiveSkip', program.predictiveSkip);
    if (!o.keepPlanner && typeof payload.planner === 'string' && $('plannerText')) {
      $('plannerText').value = payload.planner;
      try { refreshPlannerRecommendations(); } catch (_) {}
    }
    if (maxBonusPresetActive()) {
      try { applyMaxBonusFreshPackView(); } catch (_) {}
    } else {
      try { onPackPlannerUnlockOrStateChanged('settings-import'); } catch (_) {}
    }
    return { ok: true };
  }
  function exportTasSettingsFile() {
    const data = collectTasSettings();
    downloadJson('ltf3-tas-settings.json', data);
    const lines = String(data.planner || '').split(/\r?\n/).filter(s => s.trim() && !s.trim().startsWith('#') && !s.trim().startsWith('//')).length;
    setStatus('Exported settings JSON to ltf3-tas-settings.json (' + (lines ? lines + ' planner line(s) included' : 'no planner text') + '). Import it in the Max bonus launcher or via Import Settings.');
    return data;
  }
  async function importTasSettingsFromFile(file) {
    if (!file) return { ok: false, msg: 'no settings file selected' };
    const text = String(await file.text());
    let data = null;
    try { data = JSON.parse(text); } catch (e) { throw new Error('settings JSON parse error: ' + ((e && e.message) || e)); }
    await applyTasSettingsPayload(data, { keepPlanner: false, preservePreset: false });
    if (maxBonusPresetActive()) { try { await ensureMaxBonusFreshProfileForLoad(); } catch (_) {} }
    if (hasBridge()) { try { await applyProfileSetup({ silent: true }); } catch (_) {} }
    if ($('fastSettings')?.checked || $('autoSkipCutscenes')?.checked) { try { applyFastSettings(true); } catch (_) {} }
    try { if (hasBridge() && packForceState && packForceState.enabled) await applyPackForceToSwf({ silent: true }); } catch (_) {}
    const lines = String(($('plannerText') && $('plannerText').value) || '').split(/\r?\n/).filter(s => s.trim()).length;
    setStatus('Imported settings from ' + file.name + ' (planner lines: ' + lines + ').');
    return { ok: true, plannerLines: lines };
  }
  async function waitForBridgeForAutoRun(timeoutMs) {
    const deadline = Date.now() + Math.max(1000, Number(timeoutMs) || 180000);
    while (Date.now() < deadline) {
      if (hasBridge()) return true;
      await new Promise(r => setTimeout(r, 100));
    }
    return false;
  }
  async function runAutoRunFromConfig(cfg, opts) {
    const o = opts || {};
    if (!cfg || typeof cfg !== 'object') throw new Error('auto-run config missing');
    let settingsPayload = null;
    if (cfg.settings && typeof cfg.settings === 'object') settingsPayload = cfg.settings;
    else if (typeof cfg.settingsText === 'string' && cfg.settingsText.trim()) {
      try { settingsPayload = JSON.parse(cfg.settingsText); } catch (e) { throw new Error('auto-run settings JSON invalid: ' + ((e && e.message) || e)); }
    }
    if (settingsPayload) {
      try { await applyTasSettingsPayload(settingsPayload, { preservePreset: !!o.preservePreset, keepPlanner: true }); }
      catch (e) { throw new Error('applying imported settings failed: ' + ((e && e.message) || e)); }
    }
    // Auto-run guarantees the beginning/intro cutscene skip and fast settings
    // while loading; the planner's realistic START macro + fast speed key then
    // start the run as soon as the title/control panel is ready.
    if ($('autoSkipCutscenes')) $('autoSkipCutscenes').checked = true;
    if ($('predictiveSkip')) $('predictiveSkip').checked = true;
    if ($('fastSettings')) $('fastSettings').checked = true;
    try { requestSwfFastApply(); } catch (_) {}
    const okBridge = await waitForBridgeForAutoRun(o.bridgeTimeoutMs);
    if (!okBridge) throw new Error('auto-run waiting for game bridge timed out');
    if (maxBonusPresetActive()) { try { await ensureMaxBonusFreshProfileForLoad(); } catch (_) {} }
    try { await applyProfileSetup({ silent: true }); } catch (_) {}
    if (maxBonusPresetActive()) { try { await ensureMaxBonusFreshProfileForLoad(); } catch (_) {} }
    // Apply fast settings AFTER the one-time fresh-profile reset so the stock
    // ProfileState option fields (quality/transitions/etc.) survive the reset.
    try { applyFastSettings(true); } catch (_) {}
    try { if (hasBridge() && packForceState && packForceState.enabled) await applyPackForceToSwf({ silent: true }); } catch (_) {}
    let planner = '';
    if (typeof cfg.plannerText === 'string') planner = cfg.plannerText;
    else if (typeof cfg.planner === 'string') planner = cfg.planner;
    if (!planner.trim() && settingsPayload && typeof settingsPayload.planner === 'string') planner = settingsPayload.planner;
    if (!planner.trim()) {
      window.__tasAutoRun = {
        active: false, started: false, settingsApplied: !!settingsPayload, plannerStarted: false,
        at: Date.now(), error: ''
      };
      setStatus('Auto-run: imported settings applied (no planner imported).');
      return { ok: true, settingsApplied: !!settingsPayload, plannerStarted: false };
    }
    if ($('plannerText')) $('plannerText').value = planner;
    try { refreshPlannerRecommendations(); } catch (_) {}
    const lineCount = planner.split(/\r?\n/).map(s => s.trim()).filter(s => s && !s.startsWith('#') && !s.startsWith('//')).length;
    window.__tasAutoRun = {
      active: true, started: true, settingsApplied: !!settingsPayload, plannerStarted: false,
      plannedLines: lineCount, fastSettings: true, autoSkipCutscenes: true, predictiveSkip: true,
      startedAt: Date.now(), error: ''
    };
    setStatus('Auto-run: imported settings applied; starting planner (' + lineCount + ' lines, fast settings, auto-skip cutscene)...');
    try {
      await plannerRun({ autoRun: true });
      window.__tasAutoRun.plannerStarted = true;
      window.__tasAutoRun.plannerCallReturnedAt = Date.now();
    } catch (e) {
      window.__tasAutoRun.error = String((e && e.message) || e);
      throw e;
    }
    return { ok: true, settingsApplied: !!settingsPayload, plannerStarted: true, lineCount };
  }
  let autoRunStarted = false;
  async function runAutoRunFromLauncher() {
    if (autoRunStarted) return null;
    autoRunStarted = true;
    try {
      const cfgRes = await fetch('/api/native/autorun?cid=' + encodeURIComponent(tasCid), { cache: 'no-store' });
      if (!cfgRes.ok) throw new Error(cfgRes.status === 404
        ? 'autorun config HTTP 404 (local TAS server is outdated: missing /api/native/autorun; close the old server or relaunch the latest LTF3TASSteam.exe so it starts a fresh server port, then import settings again)'
        : 'autorun config HTTP ' + cfgRes.status);
      const cfg = await cfgRes.json();
      if (!cfg || !cfg.ok) throw new Error((cfg && cfg.error) || 'autorun config unavailable');
      return await runAutoRunFromConfig(cfg, { preservePreset: true });
    } catch (e) {
      const msg = String((e && e.message) || e);
      window.__tasAutoRunError = msg;
      window.__tasAutoRun = Object.assign({}, window.__tasAutoRun || {}, { active: false, error: msg, failedAt: Date.now() });
      setStatus('Auto-run failed: ' + msg);
      return { ok: false, error: msg };
    }
  }

  // --- Wiring ---
  function wire() {
    initUnlockAndScrollUi();
    initOverlevelUi();
    initPackPlannerUi();
    initPlannerPresetUi();
    initPlannerRecommendations();
    initPlannerAutocomplete();
    initSlots();
    loadAutoDayStatesPref();
    try { renderDayStatesUi({ ok: false, available: false, msg: 'idle (load the modded SWF)' }); } catch (_) {}
    initBfUi();
    $('btnLoad').onclick = () => loadSwf('/swf/LtF3_tas_beta.swf?v=1.3.1hook1&cid=' + encodeURIComponent(tasCid)).catch(e => setStatus('Load failed: ' + e.message));
    $('btnLoadOrig').onclick = () => loadSwf('/swf/LtF3_1.3.1.swf?v=1.3.1&cid=' + encodeURIComponent(tasCid)).catch(e => setStatus('Load failed: ' + e.message));
    $('btnPlay').onclick = play;
    $('btnPause').onclick = pause;
    $('btnFrame').onclick = () => frameAdvance().catch(e => setStatus('Frame advance failed: ' + e.message));
    $('btnTasPause').onclick = () => tasPause();
    $('btnTasResume').onclick = () => tasResume();
    $('btnTasStep').onclick = () => tasStep(Number($('tasSteps').value) || 1);
    $('btnSetRng').onclick = () => setRng($('rngEnabled').checked, Number($('rngSeed').value) || 1);
    if ($('forceRng')) {
      $('forceRng').onchange = () => {
        // Shared with per-START forceRng tokens: unchecking clears all SWF
        // seeds/queues/armed clean-path/DIY state and the Ruffle native seed
        // shim for the next load (same behavior as before). Checking/unchecking
        // also adds/removes the forceRng token on the planner's START line.
        const on = !!$('forceRng').checked;
        const sync = syncPlannerStartRngFromUi('forceRng');
        const suffix = (sync && sync.changed) ? (' Planner START line updated: ' + sync.line) : '';
        setForceRngUiChecked(on, { silent: false, statusSuffix: suffix }).catch(() => {});
      };
    }
    if ($('ruffleSeed')) {
      $('ruffleSeed').oninput = syncRuffleSeedUi;
      $('ruffleSeed').onchange = syncRuffleSeedUi;
    }
    if ($('perfRenderScale')) {
      $('perfRenderScale').onchange = () => {
        const rawV = Number($('perfRenderScale').value);
        const v = (Number.isFinite(rawV) && rawV >= 0.25 && rawV <= 1) ? rawV : 1;
        saveRenderOptions({ scalePct: Math.round(v * 100) });
        syncRenderOptionControls();
        applyPlayerRenderSize();
        syncPerfUi();
        renderRenderingUi();
        setStatus('Render scale set to ' + Math.round(v * 100) + '% (Ruffle canvas ' + Math.round(960 * v) + 'x' + Math.round(600 * v) + (v < 1 ? ', upscaled to 960x600 display' : '') + ').');
      };
    }
    if ($('perfRenderer')) {
      $('perfRenderer').onchange = () => {
        const v = String($('perfRenderer').value || 'auto').toLowerCase();
        saveRenderOptions({ backend: v });
        syncRenderOptionControls();
        syncPerfUi();
        renderRenderingUi();
        setStatus('Ruffle renderer preference saved (' + (v === 'auto' ? 'auto' : v) + '); click Load Modded SWF / Load Original SWF to apply.');
      };
    }
    if ($('preserveWebglBuffer')) {
      $('preserveWebglBuffer').onchange = () => {
        const on = !!$('preserveWebglBuffer').checked;
        try { if (on) localStorage.setItem('ltf3_tas_preserve_webgl', '1'); else localStorage.removeItem('ltf3_tas_preserve_webgl'); } catch (_) {}
        window.__tasPreserveWebglBuffer = on;
        syncPerfUi();
        setStatus('Capture compatibility ' + (on ? 'ON: preserveDrawingBuffer will be enabled on next Load SWF (slower WebGL)' : 'OFF: default fast WebGL buffer on next Load SWF') + '.');
      };
    }
    syncPerfUi();
    syncRenderOptionControls();
    {
      const applyRenderScaleUiChange = () => {
        saveRenderOptions({ scalePct: $('renderScalePct') ? $('renderScalePct').value : renderOptions.scalePct });
        syncRenderOptionControls();
        const sz = applyPlayerRenderSize();
        syncPerfUi();
        renderRenderingUi();
        setStatus('Render size set to ' + renderOptions.scalePct + '% (' + sz.w + 'x' + sz.h + ' target); applies immediately.');
      };
      if ($('renderBackend')) $('renderBackend').onchange = () => {
        const ro = saveRenderOptions({ backend: $('renderBackend').value });
        syncRenderOptionControls();
        syncPerfUi();
        renderRenderingUi();
        setStatus('Ruffle renderer preference set to ' + ro.backend + '. Applies on next Load/Reload SWF.');
      };
      if ($('renderQuality')) $('renderQuality').onchange = () => {
        const ro = saveRenderOptions({ quality: $('renderQuality').value });
        syncRenderOptionControls();
        syncPerfUi();
        renderRenderingUi();
        setStatus('Ruffle quality set to ' + ro.quality + '. Applies on next Load/Reload SWF (Fast settings / Antialiasing Off also sets in-game stage quality low).');
      };
      if ($('renderScalePct')) $('renderScalePct').onchange = applyRenderScaleUiChange;
      if ($('btnRenderScaleReset')) $('btnRenderScaleReset').onclick = () => {
        if ($('renderScalePct')) $('renderScalePct').value = '100';
        applyRenderScaleUiChange();
      };
      if ($('btnRenderApplyReload')) $('btnRenderApplyReload').onclick = () => {
        saveRenderOptions(readRenderOptionsFromUi());
        syncRenderOptionControls();
        applyPlayerRenderSize();
        syncPerfUi();
        renderRenderingUi();
        setStatus('Rendering options saved; reloading SWF...');
        loadSwf().catch(e => setStatus('Reload SWF failed: ' + String((e && e.message) || e)));
      };
      if ($('btnRenderDefaults')) $('btnRenderDefaults').onclick = () => {
        saveRenderOptions({ backend: 'auto', quality: 'auto', scalePct: 100 });
        syncRenderOptionControls();
        applyPlayerRenderSize();
        syncPerfUi();
        renderRenderingUi();
        setStatus('Rendering options reset to defaults (renderer auto, quality auto, size 100%). Renderer/quality apply on next Load/Reload SWF.');
      };
    }
    if ($('cleanPathEnabled')) $('cleanPathEnabled').onchange = () => {
      updateCleanPathUi();
      const cfg = cleanPathUiConfig();
      const sync = syncPlannerStartRngFromUi('cleanPath');
      const suffix = (sync && sync.changed) ? (' Planner START line updated: ' + sync.line) : '';
      if (!cfg.enabled) setStatus('Realistic obstacle RNG (clean path) option off.' + suffix);
      else if (!cfg.valid) setStatus('Realistic obstacle RNG invalid target days "' + cfg.raw + '": ' + cfg.spec.error + suffix);
      else if (!rngForceEnabled()) setStatus('Realistic obstacle RNG (clean path) for target days ' + cfg.spec.label + ' needs the Force RNG checkbox checked.' + suffix);
      else setStatus('Realistic obstacle RNG (clean path) will arm for target days ' + cfg.spec.label + ' at each matching END/DAY.' + suffix);
    };
    if ($('cleanPathDay')) {
      const onCleanPathDayChanged = () => {
        updateCleanPathUi();
        // Keep an already-added START cleanPath=<spec> token in step with the
        // target days; invalid/empty input removes the token until valid again.
        // Day edits while the checkbox is off leave any hand-written START
        // tokens alone (only unchecking the checkbox removes them).
        if ($('cleanPathEnabled') && $('cleanPathEnabled').checked) syncPlannerStartRngFromUi('cleanPath');
      };
      $('cleanPathDay').oninput = onCleanPathDayChanged;
      $('cleanPathDay').onchange = onCleanPathDayChanged;
    }
    if ($('diyFullPowerEnabled')) $('diyFullPowerEnabled').onchange = () => {
      updateDiyFullPowerUi();
      const cfg = diyFullPowerUiConfig();
      if (!cfg.enabled) setStatus('The DIY full power option off.');
      else if (!cfg.valid) setStatus('The DIY full power invalid target days "' + cfg.raw + '": ' + cfg.spec.error);
      else if (!rngForceEnabled()) setStatus('The DIY full power option for target days ' + cfg.spec.label + ' needs the Force RNG checkbox checked.');
      else setStatus('The DIY full power option will arm for target days ' + cfg.spec.label + ' at each matching END/DAY (affects The DIY stage flights).');
    };
    if ($('diyFullPowerDay')) {
      $('diyFullPowerDay').oninput = () => updateDiyFullPowerUi();
      $('diyFullPowerDay').onchange = () => updateDiyFullPowerUi();
    }
    updateCleanPathUi();
    updateDiyFullPowerUi();
    syncRuffleSeedUi();
    $('btnReadState').onclick = () => refreshBridgeState();
    syncDeleteSaveNoConfirmUi();
    if ($('deleteSaveNoConfirm')) $('deleteSaveNoConfirm').onchange = () => setDeleteSaveNoConfirmPref(!!$('deleteSaveNoConfirm').checked);
    if ($('btnDeleteSaveMenu')) $('btnDeleteSaveMenu').onclick = () => { deleteSaveAndReturnToMenu().catch(e => setStatus('Delete save failed: ' + String((e && e.message) || e))); };
    if ($('legacyPhysics')) {
      $('legacyPhysics').onchange = () => {
        setStatus($('legacyPhysics').checked
          ? 'Original balance patch enabled (originalBalance=1) - click Load Modded SWF or Load Original Steam 1.3.1 SWF to apply.'
          : 'Original balance patch disabled - next Load SWF uses standard beta balance.');
      };
    }
    if ($('btnTraceStart')) $('btnTraceStart').onclick = () => startTrace();
    if ($('btnTraceStop')) $('btnTraceStop').onclick = () => stopTrace();
    if ($('btnTraceExport')) $('btnTraceExport').onclick = () => exportTrace();
    $('btnApplyProfile').onclick = () => applyProfileSetup();
    if ($('fastSettings')) $('fastSettings').onchange = () => {
      if ($('fastSettings').checked) applyFastSettings();
      else { swfFastReapplyRequested = false; try { updateTasOverlay(); } catch (_) {} try { requestSwfFastApply(); } catch (_) {} }
    };
    if ($('autoSkipCutscenes')) $('autoSkipCutscenes').onchange = () => { requestSwfFastApply(); };
    if ($('predictiveSkip')) $('predictiveSkip').addEventListener('change', () => { try { requestSwfFastApply(); } catch (_) {} });
    $('btnPlannerLoadFile').onclick = () => $('plannerFile').click();
    $('plannerFile').onchange = (e) => { plannerLoadFile(e.target.files?.[0]); e.target.value = ''; };
    if ($('btnPlannerExport')) $('btnPlannerExport').onclick = () => {
      try { exportPlannerFile(); }
      catch (e) { setStatus('Export planner failed: ' + String((e && e.message) || e)); }
    };
    if ($('btnExportSettings')) $('btnExportSettings').onclick = () => {
      try { exportTasSettingsFile(); }
      catch (e) { setStatus('Export settings failed: ' + String((e && e.message) || e)); }
    };
    if ($('btnImportSettings')) $('btnImportSettings').onclick = () => { if ($('settingsFile')) $('settingsFile').click(); };
    if ($('settingsFile')) $('settingsFile').onchange = (e) => {
      const f = e.target.files && e.target.files[0];
      e.target.value = '';
      if (f) importTasSettingsFromFile(f).catch((err) => setStatus('Import settings failed: ' + String((err && err.message) || err)));
    };
    $('btnPlannerRun').onclick = () => plannerRun();
    if ($('btnBatchRun')) $('btnBatchRun').onclick = () => { runAttemptBatch().catch(e => setStatus('Attempt batch failed: ' + String((e && e.message) || e))); };
    if ($('btnBatchStop')) $('btnBatchStop').onclick = () => { stopAttemptBatch(); };
    if ($('btnBatchCopy')) $('btnBatchCopy').onclick = () => { try { const txt = ($('batchReport')?.value || '') + '\n' + ($('batchBestMeta')?.textContent || ''); navigator.clipboard?.writeText(txt); setStatus('Attempt batch report copied.'); } catch (_) {} };
    if ($('btnBatchDownloadBest')) $('btnBatchDownloadBest').onclick = () => { attemptBatchDownloadBestVideo(); };
    if ($('btnBatchVideoPrevFrame')) $('btnBatchVideoPrevFrame').onclick = () => { stepAttemptBatchVideoFrame(-1).catch(e => setStatus('Video frame advance failed: ' + String((e && e.message) || e))); };
    if ($('btnBatchVideoNextFrame')) $('btnBatchVideoNextFrame').onclick = () => { stepAttemptBatchVideoFrame(1).catch(e => setStatus('Video frame advance failed: ' + String((e && e.message) || e))); };
    {
      const bv = $('batchBestVideo');
      if (bv) {
        const refresh = () => { renderAttemptBatchVideoFrameControls(); };
        bv.addEventListener('loadedmetadata', refresh);
        bv.addEventListener('durationchange', refresh);
        bv.addEventListener('timeupdate', refresh);
        bv.addEventListener('seeked', refresh);
        bv.addEventListener('play', refresh);
        bv.addEventListener('pause', refresh);
        bv.addEventListener('ended', refresh);
        bv.addEventListener('keydown', (e) => {
          if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;
          e.preventDefault();
          e.stopPropagation();
          const d = e.key === 'ArrowRight' ? 1 : -1;
          stepAttemptBatchVideoFrame(d).catch(() => {});
        });
      }
    }
    renderAttemptBatchVideoFrameControls();
    if ($('btnTasAttemptRun')) $('btnTasAttemptRun').onclick = () => plannerRun({ tasAttempt: true });
    if ($('btnSkipCutscene')) $('btnSkipCutscene').onclick = () => { skipCutsceneBurst().then(() => setStatus('Skip cutscene: Escape burst sent.')).catch(e => setStatus('Skip cutscene failed: ' + e.message)); };
    if ($('btnCsReset')) $('btnCsReset').onclick = () => { csReset(); setStatus('Cutscene counters reset.'); renderCsUi(); };
    if ($('btnCsCopy')) $('btnCsCopy').onclick = () => { try { navigator.clipboard?.writeText(($('csLog')?.value || '') + '\n' + ($('csStats')?.textContent || '')); setStatus('Cutscene log copied.'); } catch (_) {} };
    if ($('lagTargetFps')) {
      $('lagTargetFps').value = String(lagStats.targetFps);
      $('lagTargetFps').onchange = () => {
        const n = Number($('lagTargetFps').value);
        if (!Number.isFinite(n) || n <= 0) { $('lagTargetFps').value = String(lagStats.targetFps); return; }
        lagStats.targetFps = Math.max(1, Math.min(240, Math.round(n)));
        $('lagTargetFps').value = String(lagStats.targetFps);
        lagReset();
        setStatus('Lag tracker target set to ' + lagStats.targetFps + ' fps (stats reset).');
      };
    }
    if ($('btnLagReset')) $('btnLagReset').onclick = () => { lagReset(); setStatus('Lag tracker reset.'); };
    if ($('btnLagCopy')) $('btnLagCopy').onclick = () => { try { navigator.clipboard?.writeText(($('lagLog')?.value || '') + '\n' + ($('lagStats')?.textContent || '')); setStatus('Lag log copied.'); } catch (_) {} };
    if ($('btnPlannerTimingReset')) $('btnPlannerTimingReset').onclick = () => { plannerTimingReset(); try { if (hasBridge()) tasSpaceCall('clear', '', '', ''); } catch (_) {} setStatus('Planner timing reset.'); };
    if ($('btnPlannerTimingCopy')) $('btnPlannerTimingCopy').onclick = () => { try { navigator.clipboard?.writeText(($('plannerTimingLog')?.value || '') + '\n' + ($('plannerTimingStats')?.textContent || '')); setStatus('Planner timing copied.'); } catch (_) {} };
    {
      const runSplitGenerate = () => {
        const r = generateHumanSplits();
        if (r && r.ok) {
          setStatus('Human splits generated: ' + r.splits.length + ' split' + (r.splits.length === 1 ? '' : 's') + ', ' + (r.feasible ? (r.maxBurnFrames + ' frames can be lost to the TAS for target ' + r.relation + ' ' + formatTimeMs(r.targetMs)) : ('TAS baseline does not meet target ' + r.relation + ' ' + formatTimeMs(r.targetMs))) + '.');
        } else {
          setStatus('Human splits failed: ' + ((r && r.error) || 'unknown error'));
        }
      };
      if ($('btnSplitGenerate')) $('btnSplitGenerate').onclick = runSplitGenerate;
      if ($('btnSplitCopy')) $('btnSplitCopy').onclick = () => {
        try {
          navigator.clipboard?.writeText(($('splitLog')?.value || '') + '\n' + ($('splitStats')?.textContent || ''));
          setStatus('Human splits copied.');
        } catch (_) {}
      };
      if ($('btnSplitWeightsReset')) $('btnSplitWeightsReset').onclick = () => {
        for (const m of (splitGenerator.meta || [])) {
          splitGenerator.weights[m.key] = m.heuristicWeight;
          m.weight = m.heuristicWeight;
        }
        renderSplitWeightRows();
        updateSplitWeightRowsState();
        autoRegenerateSplitsIfShown();
        setStatus('Split weights reset to heuristic defaults.');
      };
      if ($('splitTarget')) {
        $('splitTarget').addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); runSplitGenerate(); } });
        $('splitTarget').addEventListener('change', () => { autoRegenerateSplitsIfShown(); });
      }
      if ($('splitStrict')) $('splitStrict').onchange = () => { autoRegenerateSplitsIfShown(); };
      if ($('splitBasis')) $('splitBasis').onchange = () => { autoRegenerateSplitsIfShown(); };
      if ($('splitTimingSource')) $('splitTimingSource').onchange = () => {
        const hadResult = !!splitGenerator.lastResult;
        renderSplitGeneratorFromTiming();
        if (hadResult) generateHumanSplits();
      };
      if ($('splitWeighted')) $('splitWeighted').onchange = () => { updateSplitWeightRowsState(); autoRegenerateSplitsIfShown(); };
    }
    if ($('testDisableObstaclesWind')) $('testDisableObstaclesWind').onchange = () => { applyTestDisableObstaclesWind().catch(e => setStatus('Testing obstacles+wind toggle failed: ' + String((e && e.message) || e))); };
    if ($('btnSpaceEntryClear')) $('btnSpaceEntryClear').onclick = () => { clearSpaceEntry().catch(() => {}); };
    if ($('btnSpaceEntryCopy')) $('btnSpaceEntryCopy').onclick = () => {
      try {
        const rec = spaceEntryRecord;
        if (!rec || !rec.seen) { setStatus('No space entry recorded yet.'); return; }
        navigator.clipboard?.writeText(JSON.stringify(rec, null, 2));
        setStatus('Space entry record copied.');
      } catch (_) {}
    };
    document.addEventListener('visibilitychange', () => {
      lagStats.lastWall = 0;
      try { tasEmitEvent('visibility', { hidden: document.hidden }); } catch (_) {}
    });
    renderLagUi();
    renderSpaceEntryUi();
    renderAttemptBatchUi();
    renderPlannerTimingUi();
    renderRenderingUi();
    if (!nativeMode) { try { setTimeout(probeBrowserGpuInfo, 0); } catch (_) {} }
    if ($('btnTasAttemptReview')) $('btnTasAttemptReview').onclick = () => {
      if (tasReviewFrames.length > 0) { showReviewFrame(tasReviewIndex >= 0 ? tasReviewIndex : 0); setStatus(`Reviewing ${tasReviewFrames.length} recorded TAS attempt frames. Use Prev/Next Frame.`); }
      else { setStatus(`No recorded TAS attempt frames yet. recording=${tasReviewRecording} frames=${tasReviewFrames.length}${tasReviewLastError ? ' err=' + tasReviewLastError : ''}. Click Run TAS Attempt and wait for it to finish.`); }
    };
    if ($('btnReviewPrev')) $('btnReviewPrev').onclick = () => { if (tasReviewFrames.length) showReviewFrame((tasReviewIndex <= 0 ? 0 : tasReviewIndex - 1)); };
    if ($('btnReviewNext')) $('btnReviewNext').onclick = () => { if (tasReviewFrames.length) showReviewFrame((tasReviewIndex < 0 ? 0 : tasReviewIndex + 1)); };
    if ($('btnReviewMarkEnd')) $('btnReviewMarkEnd').onclick = () => {
      if (!tasReviewFrames.length || tasReviewIndex < 0) { setStatus('Review a frame first, then click Mark Space Entry.'); return; }
      const f = tasReviewFrames[tasReviewIndex];
      const last = tasReviewFrames[tasReviewFrames.length - 1];
      const rawEnd = Number(lastBridgeState && (lastBridgeState._logicalEndFrame ?? lastBridgeState.tasAttemptEndFrame));
      // Prefer actual game-frame delta when available; fallback to captured-frame delta.
      let offset = null;
      if (Number.isFinite(rawEnd) && Number.isFinite(Number(f.frame)) && Number(f.frame) >= 0) {
        offset = Math.max(0, Math.round(rawEnd - Number(f.frame)));
      } else if (Number.isFinite(Number(last.frame)) && Number.isFinite(Number(f.frame))) {
        offset = Math.max(0, Math.round(Number(last.frame) - Number(f.frame)));
      } else {
        offset = Math.max(0, (tasReviewFrames.length - 1) - tasReviewIndex);
      }
      if ($('tasEndOffsetFrames')) $('tasEndOffsetFrames').value = String(offset);
      const startFrame = Number(lastBridgeState && lastBridgeState.tasAttemptStartFrame);
      const rel = (Number.isFinite(startFrame) && Number.isFinite(Number(f.frame))) ? (Number(f.frame) - startFrame) : null;
      setStatus(`Space entry marked at review frame ${tasReviewIndex + 1}/${tasReviewFrames.length}${rel != null ? ` (game rel ${rel})` : ''}. Offset set to ${offset} game frames.`);
      try { renderTasAttempt(lastBridgeState); } catch (_) {}
    };
    $('btnPlannerStop').onclick = () => plannerStop();
    $('btnPlannerClear').onclick = () => plannerClear();
    if ($('btnObsTraceRun')) $('btnObsTraceRun').onclick = () => { runObstacleTraceAndEstimate().catch(e => { obsSetStatus('trace failed: ' + String((e && e.message) || e)); setStatus('System 1 trace failed: ' + String((e && e.message) || e)); }); };
    if ($('btnObsEstimate')) $('btnObsEstimate').onclick = () => { obsEstimateFromLast(); };
    if ($('btnObsLoadTrace')) $('btnObsLoadTrace').onclick = () => $('obsTraceFile').click();
    if ($('obsTraceFile')) $('obsTraceFile').onchange = (e) => { obsLoadTraceFile(e.target.files?.[0]); e.target.value = ''; };
    if ($('btnObsExportTrace')) $('btnObsExportTrace').onclick = () => obsExportLastTrace();
    if ($('btnObsStop')) $('btnObsStop').onclick = () => obsStopTrace();
    if ($('obsTraceFree')) $('obsTraceFree').onchange = () => {
      if ($('obsTraceFree').checked) setStatus('Obstacle-free trace mode enabled - WARNING: obstacles will be disabled during a System 1 trace (not a valid TAS).');
      else setStatus('Obstacle-free trace mode disabled.');
    };
    $('dayRandom').onchange = () => updateDayUi();
    $('dayRandomLauncher').onchange = () => updateDayUi();
    $('dayLauncher').onchange = () => updateDayUi();
    $('btnDayApplyAngle').onclick = () => applyLauncherAngle();
    $('btnDayCaptureAim').onclick = () => { captureAimInputs().catch(e => setStatus('Capture failed: ' + e.message)); };
  const autoApplyPilot = () => { applyPilot().catch(e => setStatus('Pilot failed: ' + e.message)); };
  ['dayPilotEnabled','dayPilotTilt','dayPilotBoostStart','dayPilotBoost1','dayPilotBoost2','dayPilotBoost3','dayPilotBoost4','dayPilotBoostMode','dayPilotBoostDur','dayPilotHeightK','dayPilotTime','dayPilotFuel','dayPilotSpeed'].forEach((id) => {
    const el = $(id);
    if (el) el.addEventListener('change', autoApplyPilot);
  });
  const autoApplyAbort = () => { applyAbort().catch(e => setStatus('Abort failed: ' + e.message)); };
  ['dayAbortEnabled','dayAbortAfter'].forEach((id) => {
    const el = $(id);
    if (el) el.addEventListener('change', autoApplyAbort);
  });
    $('dayAngleEnabled').onchange = () => updateDayUi();
    $('btnDayAddLine').onclick = () => { try { addDayLine(); } catch (e) { setStatus('DAY line failed: ' + e.message); } };
    $('btnDayRecordEvents').onclick = () => { try { recordDayEvents(); } catch (e) { setStatus('DAY record failed: ' + e.message); } };
    updateDayUi();
    $('tasFixedDelta').onchange = () => setTasFixedDelta($('tasFixedDelta').checked, Number($('tasDelta').value) || 1);
    $('tasDelta').onchange = () => { if ($('tasFixedDelta').checked) setTasFixedDelta(true, Number($('tasDelta').value) || 1); };
    setTasFixedDelta(!!$('tasFixedDelta').checked, Number($('tasDelta').value) || 1);
    $('speed').onchange = () => {
      const v = Number($('speed').value) || 1;
      if (hasBridge()) tasSetGameSpeed(v);
    };
    if (showTasOverlayEl) showTasOverlayEl.onchange = () => updateTasOverlay();
    try {
      tasOverlayStopSpaces = loadTasOverlayStopSpaces();
      const overlayStopEl = $('tasOverlayStopSpaces');
      if (overlayStopEl) {
        overlayStopEl.value = String(tasOverlayStopSpaces);
        overlayStopEl.onchange = () => { setTasOverlayStopSpaces(overlayStopEl.value); };
        overlayStopEl.oninput = () => {
          if (String(overlayStopEl.value).trim() === '') return;
          const n = Number(overlayStopEl.value);
          if (Number.isFinite(n)) setTasOverlayStopSpaces(n, { syncInput: false, update: true });
        };
      }
    } catch (_) {}
    updateTasOverlay();
    $('btnRecord').onclick = async () => {
      if (!hasBridge()) await waitForBridge();
      if (!hasBridge()) { setStatus('Bridge required to record from the start of a DAY'); return; }
      await setFrameSync(true);
      await syncBridgeFrame();
      const st = await callBridgeAsync('TAS_getState');
      recording = true;
      recordDayArmed = true;
      recordDayStarted = false;
      recordWaitForPlanner = false;
      recordAnchorFrame = -1;
      recordAnchorKind = 'manual';
      inputEvents = [];
      recordNextFrame = 0;
      syncUi();
      setMode('recording');
      if (st && st.dayActive && st.dayReady && typeof st.dayReadyFrame === 'number' && st.dayReadyFrame >= 0) {
        recordAnchorKind = 'planner';
        recordAnchorFrame = st.dayReadyFrame;
        recordDayStarted = true;
        setStatus('Recording DAY inputs from launcher-ready frame');
      } else if (st && (st.plannerActive || (st.plannerCount > 0 && st.plannerIndex < st.plannerCount))) {
        recordWaitForPlanner = true;
        setStatus('Waiting for DAY to become ready; pre-day inputs are ignored');
      } else if (lastDayReadyFrame >= 0) {
        recordAnchorKind = 'planner';
        recordAnchorFrame = lastDayReadyFrame;
        recordDayStarted = true;
        setStatus('Recording relative to the last DAY launcher-ready frame');
      } else {
        beginManualRecordSession('Recording from current frame as day start');
      }
    };
    $('btnStop').onclick = async () => {
      recording = false;
      recordDayArmed = false;
      recordDayStarted = false;
      recordWaitForPlanner = false;
      stopReplay();
      pause();
      await setFrameSync(false);
      setStatus('Stopped');
    };
    $('btnReplay').onclick = async () => {
      let events = [];
      try { events = JSON.parse(inputLogEl.value || '[]'); }
      catch (e) { setStatus('Replay failed: invalid Timeline JSON'); return; }
      const hasDayInputs = events.some((e) => e && e.dayRelative === true);
      const plannerText = $('plannerText')?.value || '';
      if (hasDayInputs && /(^|\n)\s*DAY\b/i.test(plannerText)) {
        setStatus('Replaying recorded inputs through the DAY planner');
        await plannerRun();
        return;
      }
      replayFromInputs(events, { reset: true, timeoutMs: 60000 }).catch(e => setStatus('Replay failed: ' + e.message));
    };
    $('btnClear').onclick = () => {
      inputEvents = [];
      recordNextFrame = recordDayStarted ? Math.max(0, frame - recordAnchorFrame + 1) : 0;
      syncUi();
      setStatus('Inputs cleared');
    };
    $('btnExportInputs').onclick = exportInputs;
    $('btnImportInputs').onclick = () => $('importInputsFile').click();
    $('importInputsFile').onchange = (e) => e.target.files[0] && importInputsFile(e.target.files[0]);
    $('btnSaveState').onclick = () => saveState().catch(e => setStatus('Save state failed: ' + e.message));
    $('btnLoadState').onclick = () => loadState().catch(e => setStatus('Load state failed: ' + e.message));
    $('btnExportStates').onclick = exportStates;
    $('btnImportStates').onclick = () => $('importStatesFile').click();
    $('importStatesFile').onchange = (e) => e.target.files[0] && importStatesFile(e.target.files[0]);
    if ($('autoDayStates')) {
      $('autoDayStates').onchange = () => {
        const on = !!$('autoDayStates').checked;
        saveAutoDayStatesPref(on);
        applyAutoDayStatesSetting({}).then((st) => {
          if (st && st.ok) setStatus(on
            ? 'Auto-save day state ON: each new day in the shop saves a full profile snapshot (game progress + unlocks) for rewind.'
            : 'Auto-save day state OFF: existing day snapshots remain available for rewind.');
          else setStatus('Auto-save day state failed: ' + ((st && st.msg) || 'bridge unavailable'));
        }).catch((e) => setStatus('Auto-save day state failed: ' + String((e && e.message) || e)));
      };
    }
    if ($('btnRewindDayState')) $('btnRewindDayState').onclick = () => { rewindSelectedDayState().catch((e) => setStatus('Rewind failed: ' + String((e && e.message) || e))); };
    if ($('btnClearDayStates')) $('btnClearDayStates').onclick = () => { clearAutoDayStates().catch((e) => setStatus('Clear day states failed: ' + String((e && e.message) || e))); };
    if ($('dayStateSlot')) $('dayStateSlot').onchange = () => { try { refreshDayStates(); } catch (_) {} };
    $('bfMode').onchange = () => updateBfUi();
    ['dayLauncher','dayRandom','dayRandomLauncher','dayAngleEnabled'].forEach(id => { const el=$(id); if(el) el.addEventListener('change', updateBfUi); });
    $('btnBfRun').onclick = () => runBruteForce().catch(e => setStatus('BF failed: ' + e.message));
    $('btnBfStop').onclick = () => {
      bfAbort = true; bruteForcing = false; stopReplay();
      setStatus('Brute force stopping...');
    };
    inputLogEl.addEventListener('change', () => {
      try { inputEvents = JSON.parse(inputLogEl.value || '[]'); syncUi(); } catch {}
    });
    document.addEventListener('keydown', onKey);
    document.addEventListener('keyup', onKey);
    window.tas = {
      loadSwf, play, pause, frameAdvance, getFrame: () => frame, getInputs: () => inputEvents,
      setInputs: (evs) => { inputEvents = evs; syncUi(); }, replayFromInputs, saveState, loadState,
      savestates, player: () => player,
      isNativeMode: () => nativeMode,
      nativeCall,
      nativeConnect,
      nativeSyncOptions,
      focusNativeGame: nativeFocusGame,
      getNativeState: () => (nativeState ? Object.assign({}, nativeState) : null),
      debugBridge: () => ({ swfState: Object.assign({}, swfState), lastHeartbeatAgeMs: Date.now() - swfLastHeartbeat, player: !!player, bridgeMode, nativeConnected, nativeLastCutscene, eventWaiters: tasEventWaiters.size, docHidden: document.hidden, startMacroDone: !!window.__tasStartMacroDone }),
      ruffleSeedInfo: () => ({ applied: window.__tasRuffleSeedApplied || 'off', harness: window.RuffleSeedHarness?.status?.() || null }),
      getPerformanceSettings: () => ({
        renderScale: tasRenderScaleValue(),
        renderer: normalizeRenderOptions(renderOptions).backend,
        preserveWebglBuffer: !!window.__tasPreserveWebglBuffer,
        fastApplyCount: window.__tasFastApplyCount || 0,
        fastSettingsDesired: (() => { try { return shouldApplyFastSettings(); } catch (_) { return false; } })(),
        renderScaleApplied: window.__tasRenderScale || 1,
      }),
      setRenderScale: (s) => {
        const n = Number(s);
        if (!Number.isFinite(n) || n < 0.25 || n > 1) return { ok: false, error: 'render scale must be 0.25..1' };
        saveRenderOptions({ scalePct: Math.round(n * 100) });
        syncRenderOptionControls();
        applyPlayerRenderSize();
        syncPerfUi();
        renderRenderingUi();
        return { ok: true, renderScale: tasRenderScaleValue(), applied: window.__tasRenderScale || 1 };
      },
      hasBridge, callBridge, callBridgeAsync, tasShopCall, tasUiInputCall, tasUiStateCall, tasProfileCall, tasPackCall, tasObstaclesCall, tasSpaceCall, tasExitCall, tasSavesCall, tasCutsceneFinishCall, tasDayCall, tasRngCall, refreshBridgeState, syncBridgeFrame, setFrameSync, waitForBridge, tasPause, tasResume, tasStep, setRng, setTasFixedDelta, applyProfileSetup,
      getOverlevelSettings: () => { const s = overlevelSettings || loadOverlevelSettings(); return Object.assign({}, s, { effective: effectiveOverlevelLevels(s), bonusShopOff: bonusShopOffEnabled() }); },
      getMaxBonusPresetState: () => {
        let storage = '';
        try { storage = String(localStorage.getItem(PLANNER_PRESET_STORAGE_KEY) || ''); } catch (_) {}
        return {
          active: maxBonusPresetActive(),
          checkbox: !!($('presetMaxBonus') && $('presetMaxBonus').checked),
          storage: storage,
          init: window.__tasPlannerPresetInit ? Object.assign({}, window.__tasPlannerPresetInit) : null,
          loadResetDone: !!maxBonusLoadFreshDone,
          loadResetError: String(window.__tasMaxBonusLoadResetError || ''),
          loadReset: window.__tasMaxBonusLoadReset ? JSON.parse(JSON.stringify(window.__tasMaxBonusLoadReset)) : null
        };
      },
      ensureMaxBonusFreshProfileForLoad: (opts) => ensureMaxBonusFreshProfileForLoad(opts || {}),
      exportTasSettings: () => collectTasSettings(),
      exportTasSettingsFile,
      applyTasSettingsPayload: (payload, opts) => applyTasSettingsPayload(payload, opts || {}),
      importTasSettingsFile: importTasSettingsFromFile,
      runAutoRunFromConfig: (cfg, opts) => runAutoRunFromConfig(cfg, opts || {}),
      runAutoRunFromLauncher,
      getAutoRunState: () => (window.__tasAutoRun ? JSON.parse(JSON.stringify(window.__tasAutoRun)) : null),
      syncUnlockTableFromGame, openPack: (slot, opts) => runPackOpenCommand(Number(slot), Object.assign({ manual: true }, opts || {})),
      deleteSaveAndReturnToMenu,
      getSpaceEntry: () => (spaceEntryRecord ? Object.assign({}, spaceEntryRecord) : null),
      getSpaceEntryCount: () => tasOverlaySpanEntries.length,
      getOverlayStopSpaces: () => tasOverlayStopSpaces,
      setOverlayStopSpaces: (n) => setTasOverlayStopSpaces(n),
      getOverlayState: () => { try { updateTasOverlay(); } catch (_) {} return Object.assign({}, tasOverlayLastState); },
      clearSpaceEntry,
      armCleanPathRng, clearCleanPathRng,
      getCleanPathState: () => (window.__tasCleanPathState ? Object.assign({}, window.__tasCleanPathState) : null),
      getCleanPathLastResult: () => (window.__tasCleanPathLastResult ? Object.assign({}, window.__tasCleanPathLastResult) : null),
      getCleanPathHistory: () => (Array.isArray(window.__tasCleanPathHistory) ? window.__tasCleanPathHistory.map(x => Object.assign({}, x)) : []),
      armDiyFullPowerRng, clearDiyFullPowerRng,
      getDiyFullPowerState: () => (window.__tasDiyFullPowerState ? Object.assign({}, window.__tasDiyFullPowerState) : null),
      getDiyFullPowerLastResult: () => (window.__tasDiyFullPowerLastResult ? Object.assign({}, window.__tasDiyFullPowerLastResult) : null),
      getDiyFullPowerHistory: () => (Array.isArray(window.__tasDiyFullPowerHistory) ? window.__tasDiyFullPowerHistory.map(x => Object.assign({}, x)) : []),
      getDiyFullPowerSwfState: () => tasRngCall('diyfull', 'state', '', ''),
      parseCleanDaySpec,
      parseStartLine: (line) => {
        const cfg = parseStartLine(line);
        const simpleDayOpt = (o) => o ? { enabled: !!o.enabled, raw: o.raw || '', label: o.label || '' } : undefined;
        return Object.assign({}, cfg, { cleanPath: simpleDayOpt(cfg.cleanPath), diyFullPower: simpleDayOpt(cfg.diyFullPower), rngOptionTokens: Array.isArray(cfg.rngOptionTokens) ? cfg.rngOptionTokens.slice() : [] });
      },
      getStartRngOptions: () => {
        const cp = cleanPathUiConfig();
        const dy = diyFullPowerUiConfig();
        return {
          last: window.__tasStartRngOptions ? JSON.parse(JSON.stringify(window.__tasStartRngOptions)) : null,
          auto: startRngAutoState ? JSON.parse(JSON.stringify(startRngAutoState)) : null,
          forceRng: rngForceEnabled(),
          cleanPathEnabled: !!cp.enabled,
          cleanPathDay: cp.raw,
          cleanPathValid: !!cp.valid,
          diyFullPowerEnabled: !!dy.enabled,
          diyFullPowerDay: dy.raw,
          diyFullPowerValid: !!dy.valid
        };
      },
      applyStartRngOptions: (lineOrCfg, opts) => {
        const cfg = (typeof lineOrCfg === 'string') ? parseStartLine(lineOrCfg) : lineOrCfg;
        return applyStartRngOptions(cfg, opts || {});
      },
      restoreAutoStartRngOptions,
      syncPlannerStartRngFromUi,
      runAttemptBatch,
      stopAttemptBatch,
      getAttemptBatch: getAttemptBatchSnapshot,
      downloadBestAttemptVideo: attemptBatchDownloadBestVideo,
      stepBestAttemptVideoFrame: stepAttemptBatchVideoFrame,
      plannerRun, plannerStop, plannerClear, plannerLoadToBridge, exportPlannerFile,
      getPlannerRecommendations: () => computePlannerRecommendations(),
      applyPlannerRecommendation, refreshPlannerRecommendations, hidePlannerRecPopup,
      getPlannerCompletion: () => {
        const comp = computePlannerCompletion();
        return comp ? Object.assign({}, comp) : null;
      },
      applyPlannerCompletion: () => applyPlannerCompletion(),
      runObstacleTraceAndEstimate, obsEstimateFromLast, obsLoadTraceData,
      getObstacleTrace: () => obsLastTrace, getObstacleEstimate: () => obsLastEstimate,
      getGameSpeed: () => swfState.speedMultiplier,
      getRenderOptions: () => Object.assign({}, normalizeRenderOptions(renderOptions)),
      setRenderOptions: (patch, opts) => {
        saveRenderOptions(patch || {});
        syncRenderOptionControls();
        applyPlayerRenderSize();
        syncPerfUi();
        renderRenderingUi();
        const reload = !!(opts && opts.reload);
        if (reload) loadSwf().catch(() => {});
        return { options: Object.assign({}, renderOptions), reloading: reload };
      },
      rendererInfo: () => {
        let canvas = null;
        try {
          const p = player || document.querySelector('ruffle-player');
          const c = p && p.shadowRoot && p.shadowRoot.querySelector('canvas');
          if (c) {
            const r = c.getBoundingClientRect();
            canvas = { width: c.width, height: c.height, displayWidth: Math.round(r.width), displayHeight: Math.round(r.height) };
          }
        } catch (_) {}
        let loadedConfig = null;
        try {
          const api = (player && typeof player.ruffle === 'function') ? player.ruffle() : ruffleApi;
          const lc = api && api.loadedConfig;
          if (lc) loadedConfig = { preferredRenderer: lc.preferredRenderer, quality: lc.quality, scale: lc.scale, forceScale: lc.forceScale, frameRate: lc.frameRate, wmode: lc.wmode, letterbox: lc.letterbox };
        } catch (_) {}
        return {
          options: normalizeRenderOptions(renderOptions), usedRenderer: ruffleRenderInfo.usedRenderer || '', errors: ruffleRenderInfo.errors.slice(), canvas, loadedConfig,
          launchProfile: tasGfxProfileId() ? { id: tasGfxProfileId(), label: tasGfxProfileLabel() } : null,
          browserGpu: { webglRenderer: browserGpuInfo.webglRenderer, webglVendor: browserGpuInfo.webglVendor, webgpuAdapter: browserGpuInfo.webgpuAdapter ? Object.assign({}, browserGpuInfo.webgpuAdapter) : null, webgpuError: browserGpuInfo.webgpuError },
          nativeSteam: {
            enabled: nativeMode,
            connected: nativeConnected,
            backend: tasGfxProfileLabel() || '',
            state: nativeState ? Object.assign({}, nativeState) : null,
            bridgeMode: bridgeMode || '',
          }
        };
      },
      buildDayLine, addDayLine, recordDayEvents, updateDayUi, applyLauncherAngle, captureAimInputs,
      buildPackLine, addPackLine, parseOpenPackLine,
      cutsceneStats: () => ({ mode: csMode(), frame: csStats.frame, rawAddFrameCalls: csStats.rawAddFrameCalls, gateSkips: csStats.gateSkips, uiFrame: csStats.uiFrame, heartbeats: csStats.heartbeats, predictive: { checkbox: !!$('predictiveSkip')?.checked, pending: !!csStats.pendingEscape, hold: csStats.predictiveHold }, fastBridgeSeen: swfFastBridgeSeen, fastActive: swfFastActive(), totals: { ...csStats.totals }, current: csStats.current, records: csStats.records.slice() }),
      resetCutsceneStats: () => { csReset(); renderCsUi(); },
      lagStats: () => ({ ...lagStats, recent: lagStats.recent.slice() }),
      resetLagStats: () => { lagReset(); },
      setLagTargetFps: (fps) => {
        const n = Number(fps);
        if (!Number.isFinite(n) || n <= 0) return false;
        lagStats.targetFps = Math.max(1, Math.min(240, Math.round(n)));
        if ($('lagTargetFps')) $('lagTargetFps').value = String(lagStats.targetFps);
        lagReset();
        return true;
      },
      plannerTiming: () => ({
        active: plannerTiming.active,
        entries: plannerTiming.entries,
        totalFrames: plannerTiming.entries.reduce((a, e) => a + Math.max(0, Number(e.durationFrames) || 0), 0),
        totalMs: plannerTiming.entries.reduce((a, e) => a + Math.max(0, Number(e.durationMs) || 0), 0),
        anchor: plannerTimingAnchor(),
        sessionStartFrame: plannerTiming.sessionStartFrame,
        sessionStartWall: plannerTiming.sessionStartWall,
        cutsceneAnchorFrame: plannerTiming.cutsceneAnchorFrame,
        cutsceneAnchorWall: plannerTiming.cutsceneAnchorWall,
        spaceEntry: spaceEntryRecord ? Object.assign({}, spaceEntryRecord) : null,
      }),
      resetPlannerTiming: () => { plannerTimingReset(); },
      parseSplitTargetTime: (raw) => parseSplitTargetTime(raw),
      computeHumanSplits: (opts) => computeHumanSplits(opts || {}),
      generateHumanSplits: (opts) => generateHumanSplits(opts || {}),
      getHumanSplits: () => splitGenerator.lastResult,
    };
    setStatus(nativeMode ? 'Native Steam Ruffle mode: waiting for native game...' : 'Ready. Click Load SWF.');
    setMode('idle');
    syncUi();
    renderCsUi();

    // In native mode the game runs in the separate Steam ruffle_desktop.exe
    // window; connect the control panel to its SSE bridge instead of loading a
    // browser Ruffle player. Browser mode keeps the existing auto-load behavior.
    try {
      const params = new URLSearchParams(location.search);
      const autoload = params.get('autoload');
      if (nativeMode) {
        nativeConnect();
        if (params.get('autorun') === '1') {
          setTimeout(() => { runAutoRunFromLauncher(); }, 60);
        }
      } else if (autoload !== '0') {
        setStatus('Auto-loading modded beta SWF...');
        setTimeout(() => {
          loadSwf(swfUrl).catch(e => setStatus('Auto-load failed: ' + e.message + ' (click Load Modded SWF)'));
        }, 50);
      }
    } catch (_) { if (nativeMode) nativeConnect(); }
  }

  wire();
})();











































































































