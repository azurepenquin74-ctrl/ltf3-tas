# LTF3 Beta TAS — current status

> Documentation rule: `TECHNICAL.txt` (technical explanation + legitimacy analysis)
> and `COMMANDS.txt` (itemized planner command-word list) must be updated
> whenever a planner command is implemented or changed.

## Force RNG / Realistic obstacle RNG checkboxes auto-add START tokens to the planner (2026-12-23, verified; cache beta20261223p67)

- Request: "checking the checkbox for force rng and realistic obstacle rng forcing automatically add that to the start line in the planner."
- Changes (`web/tas.js`, `web/index.html` only; no SWF rebuild):
  - Refactored per-START RNG clause matching out of `parseStartLine` into shared `startRngSplitTok` / `startRngKeyIsForce|Clean|Diy` / `startRngSpecLooksLikeValue` / `matchStartRngOptionToken`; parser behavior unchanged.
  - `rewriteStartLineRngOption(line, subject, token)`: removes only clauses for the given subject (force or cleanPath, including aliases/optional values/multi-word forms) and appends the canonical token; preserves other tokens (`diyFullPower`, untouched option clauses, stock tokens).
  - `syncPlannerStartRngFromUi(which)`: finds the first planner START line (skips blank/comment lines and `START FROM HERE` markers; later mid-plan START lines untouched), rewrites it in `#plannerText`, calls `refreshPlannerRecommendations()`, records `window.__tasPlannerStartRngSync` `{ok,changed,subject,token,lineIndex,line,reason,at}`.
    - Checking `#forceRng` appends `forceRng`; unchecking removes force clauses.
    - Checking `#cleanPathEnabled` appends `cleanPath=<parseCleanDaySpec text>` from `#cleanPathDay` (`cleanPath=1`, `cleanPath=all`, `cleanPath=1-3,5`; contiguous input `1, 2, 5` compacts to `1-2,5`). Editing `#cleanPathDay` while checked updates the token; invalid/empty input removes it until valid again; unchecking removes clean clauses.
    - If there is no START line, planner text is unchanged (`reason: "no START line in planner"`).
  - Wired `#forceRng`, `#cleanPathEnabled`, `#cleanPathDay` handlers; status messages append `Planner START line updated: <line>` when changed. Exposed `window.tas.syncPlannerStartRngFromUi`. DIY full-power checkbox remains manual.
  - `web/index.html` cache `beta20261223p66` -> `beta20261223p67`; tooltips/format hint document the auto-sync; docs updated: `README.md`, `COMMANDS.txt`, `TECHNICAL.txt`, `STATUS.md`.
- Verification:
  - `node --check web/tas.js` passes.
  - Isolated headless Edge + temporary `server.js` (no SWF autoload; temp profile): parser matrix 13 cases unchanged; 17 UI sync snapshots passed: force on/off (`START 200k 1 fast forceRng` -> back to `START 200k 1 fast`), clean on/off (`... forceRng cleanPath=1`), target days `all` -> `cleanPath=all`, `1, 2, 5` -> `cleanPath=1-2,5`, invalid `1-` removes token, valid `1-3,5` restores it; alias line `clean path=all` preserved when toggling force; comments and second START untouched; `START FROM HERE` marker skipped; no-START planner unchanged; `rng=force`/`forceRng=off`/`cleanPath` clauses canonically replaced; editing target days while the clean-path checkbox is off leaves a hand-written `cleanPath=all` START unchanged. No page errors.
- Caveat: auto-sync only updates the first START line; later mid-plan START lines keep manual tokens. If cleanPath is checked while Force RNG is unchecked, the START gets `cleanPath=...` only and existing START auto-force semantics apply on run.

## Burned-in timer overlay alignment with cutscene start in Attempt Batch videos (2026-12-23, verified; cache beta20261223p66)

- Report after p65: "it looks like the timer might be starting before the opening cutscene. And the video player seems to skip over the frame where the cutscene is actually started."
- Diagnosis (reproduced with isolated native Vulkan + nativephysics Attempt Batch recording, TAS overlay enabled, and extracted video frame contact sheets):
  - Before cutscene anchor, `drawTasOverlayOnCanvas` was still called with an inactive timer state, so menu/slot-select/mode-select video frames showed a `Frame: 0 / Time: 0:00.000` timer box from the start of the recording. The timer looked started before the opening cutscene.
  - Native recorder `paintFrame()` ignored the helper packet's capture `elapsedMs` timestamp and stamped the overlay with the page's **decode/paint-time** game frame/time. Native capture/decode/encode pipeline lag (~1-4 frames) made the burned timer advance ahead of the image; pre-cutscene images could be painted with post-anchor timer values, and the first cutscene image could already read Frame>0 or jump over Frame0/1, making it look like the video skipped the cutscene-start frame.
  - Capture-time frame mapping also needed to avoid freezing earlier queued frames to the space-entry final value once the space event had arrived.
- Changes (`web/tas.js` only; no SWF change):
  - `tasOverlayTimerValues(nowMs, frameOverride, captureTimeCheck)`: optional frame override (frame at capture), inactive-before-anchor when capture timestamp precedes `anchorWall`, and capture-time-aware freeze (frames captured before the Nth space entry keep running values even if painted after the space event). `drawTasOverlayOnCanvas` skips drawing when `values.active === false`.
  - `nativeFrameHistory` + `nativeRecordFrameHistory(frame, wall)` / `nativeFrameAtPerf(perf)`: rolling accepted native frame + page-wall timeline recorded whenever `nativeApplyState` advances a frame (cleared on real SWF reset) or `nativeNoteEventFrame` adopts an event frame.
  - Native Attempt Batch recorder (`startNativeAttemptBatchRecorder`): maps the NativeCapture helper's `elapsedMs` clock to page `performance.now()` (`streamPerfOrigin = now - first.ts`), stores each packet's `capturePerf = streamPerfOrigin + ts`, and paints the overlay with `tasOverlayTimerValues(capturePerf, frameAtPerf, true)` only when active. Thus menu/slot/mode frames before the cutscene have no burned timer; the first NASA/cutscene frame shows `Frame: 0 / Time: 0:00.000`; later frames show the timer corresponding to the captured image; pre-space frames don't freeze early.
  - Browser recorder overlay drawing also honors `values.active` (no timer box before cutscene); browser timing otherwise unchanged. Live DOM overlay behavior (checkbox/reset Frame0 display) unchanged.
  - `web/index.html` cache `beta20261223p65` -> `beta20261223p66`; docs updated: `README.md`, `COMMANDS.txt`, `TECHNICAL.txt`, `STATUS.md`.
- Verification:
  - `node --check web/tas.js` passes.
  - Isolated native Vulkan + nativephysics Attempt Batch (overlay checked, 1 attempt, native-window recording): frame contact sheet showed main menu / SELECT A SLOT frames with **no timer box**; first `PENGUIN NASA` opening-cutscene frame showed **Frame: 0 / Time: 0:00.000**; subsequent transition/shop/game frames showed timer values in step with the captured image (not padded/ahead by decode lag). Full extracted frames confirmed no pre-cutscene timer box and cutscene-start Frame0.
  - Sequential `stepBestAttemptVideoFrame(1)` from frame 0 through 20 returned matching `frameIndex`/`targetFrameIndex` for every frame (no video-frame stepping skip). Video decoded non-blank; download button/check passed; no page errors.
- Caveat: native window capture is ~30-45 fps vs the ~60 fps game, so video can still omit some individual game frames between captures (native-window mode labels this), but the burned timer now corresponds to each captured still and is hidden before the cutscene anchor; the opening cutscene-start frame present in the capture shows Frame0. Tests used isolated profiles; live save/session untouched.

## Native Input packing / legacy simulated shop timing: exclude bridge round-trip from Slingshot frames (2026-12-23, verified; cache beta20261223p65)

- Report: after p64, Planner Action Timing still showed `Launcher buy slingshot` at **5–12 frames** in the live Steam-native session. A read-only capture of the running control-panel window showed `Input packing` checked (with Realistic shop timings + Accurate shop inputs also checked), and the log line `#2 Launcher buy slingshot - 12 frames (168 ms)` with child `simulated input: slot click -> item click`.
- Diagnosis: with **Input packing** checked, `accurateShopInputsEnabled()` is false (`requires !inputPackingEnabled()`), so the native planner uses the legacy simulated realistic path: `nativeShopPromise = runShopPlannerCommand()` sends `TAS_shop` over the native HTTP bridge, waits `lineFrames-1` SWF frames, then awaits the native result; if the next line is `END`, it also awaits `plannerPrepareEndNextDay` + Ready Enter inside the same line before recording. That bridge round-trip (and pre-arm) wall latency is variable (tens to ~100+ ms), and at the native game's full ~60 fps it spans 5–12 rendered frames. The p64 sort-button optimization only applies to the Accurate shop-input driver, which Input packing disables, so it never ran in this configuration. Our headless test native window ran at lower frame cadence and masked the issue as 2–3 frames; the live screenshot wall time 168 ms / 12 frames confirmed it.
- Changes (JS only; no SWF rebuild):
  - `web/tas.js` `plannerTimingRecordAction`: honors optional `action.timingEndFrameOverride` / `action.timingEndWallOverride` for `endFrame`, `durationFrames`, `durationMs`, `elapsedMs/Frames` when recording an action.
  - `runPlannerLines` native legacy shop branch (`realisticOn` with Accurate disabled, i.e. Input packing mode): start concurrent `nativeTargetCapture = waitUntilSwfFrame(lineStartFrame + lineFrames)` immediately after the simulated `lineFrames - 1` wait (or Promise.resolve at the start frame for 0-extra packed lines), while the already-sent `TAS_shop` transaction and existing overlap logic continue in their original order (`TAS_shop` -> `plannerPrepareEndNextDay`/Enter -> final target wait). The capture records the exact planned target frame and wall time when that frame is reached; before `results.push`, `currentAction.timingEndFrameOverride`/`timingEndWallOverride` store that planned endpoint. Thus displayed line frames/wall are the simulated input sequence (Slingshot buy = 2 frames: `slot click -> item click`; quick sell = 1 frame; END overlap stays), independent of native `TAS_shop`/pre-arm round-trip latency. Browser mode and Accurate driver timing are untouched.
  - `web/index.html`: Planner Action Timing description notes native simulated Realistic/Input packing lines exclude asynchronous bridge/END pre-arm round-trip latency from player-input frames; cache `beta20261223p64` -> `beta20261223p65`.
  - Docs updated: `README.md`, `COMMANDS.txt`, `TECHNICAL.txt`, `STATUS.md`. SWF unchanged (`59,822,390` bytes, SHA256 `F03104DB50514E2585AA1F9D27016C7BF2DB2E5154DE826D76702338E89E596E`).
- Verification:
  - `node --check web/tas.js` passes.
  - Isolated native Vulkan + nativephysics SWF (temp config/saves, unique cid, temporary server), Input packing checked, fresh profile, plan `START 200k 1 fast` / `Launcher buy slingshot` / `END` / `DAY` slingshot click: `#2 Launcher buy slingshot - 2 frames (4 ms)` (target frame override; native bridge wait hidden), trace child `simulated input: slot click -> item click`; `#3 END - 2 frames` with `[END overlap: -1f]`; DAY still launches normally.
  - Same native isolated multi-day abort plan with Input packing: switch buy/sell/buy all report planned simulated frames (`2f`, `1f`, `2f`), END overlap lines `1f`, DAY1 `18f = 1+16+1`, no page errors; top-level sum 36f = reported total 36f.
  - Accurate mode regression (Input packing unchecked, nativephysics SWF): `Launcher buy slingshot - 2 frames` with `input sequence: slot click@0 -> item click@1`; DAY partition unchanged; no page errors.
- Caveat: this fixes the **timing model** for simulated native shop lines; the real native `TAS_shop`/pre-arm HTTP round-trip still consumes actual wall/SWF frames between recorded actions (visible as gaps in elapsed offsets / Attempt Batch actual frames if the bridge is slow). For real-UI driver timing use Input packing unchecked (Accurate shop inputs); for optimized packed input models, displayed input frames now follow the plan. Live session was only read via screenshot; tests used isolated profiles and cleaned up. No live saves touched.

## Planner Action Timing frame units + native Slingshot buy optimization (2026-12-23, verified; cache beta20261223p64)

- Report: with the Steam-native TAS launcher, Planner Action Timing frame values added together could exceed the reported total (DAY breakdown / total inconsistencies), and `Launcher buy slingshot` was taking 5+ frames instead of the expected 2.
- Diagnosis:
  - DAY breakdown `launcher fire` and `flight duration` were reported in `_tasTickClock` **game ticks** (labelled "game frames") while every top-level planner action and the DAY duration use **accepted SWF frames**. Under fast-forward game ticks outnumber rendered/accepted frames (measured: 2 ticks for launcher fire inside 1 accepted frame; 50 flight game ticks in 16 accepted frames for an aborted flight). Adding those children therefore overshot the DAY/total, and flight was also duplicated in `day results` and `time during day`. A final DAY that reached space also kept only its launcher-phase duration instead of extending to the exact space frame.
  - `Launcher buy slingshot` is row 2 in price sort (2 frames: slot click@0 -> item click@1), but row 8 in `magic` sort and row 15 in `name` sort; `ProfileState.shopSortMethod` is a persisted profile option. In accurate real-input mode when the target row is offscreen the driver used real `ScrollList` wheel physics one notch per frame, producing 3+ scroll frames plus the two clicks = 5+ frames. This was a real sort-mode viewport cost, not a broken click sequence.
- Changes:
  - SWF `tools/keyboard-menus/src/gui/MainMenu.as`: added accepted-SWF-frame milestone tracking. `tasSwfPlannerFrame()` returns `_tasNativeFrame` in native mode (the same native frame reported to JS) or `_tasAcceptedFrame` in browser mode (incremented once per accepted frame in `tasShopInputFrameTick`, called after `window.addFrame` by `PatchFrameBridge` and from `tasNativeFrameTick` natively). New fields `_tasDayReadySwfFrame`, `_tasDayDoneSwfFrame`, `_tasTakeoffSwfFrame`, `_tasAbortTriggeredSwfFrame`, `_tasAbortRegisteredSwfFrame`, `_tasAbortPressSwfFrame`, `_tasResultSeenSwfFrame` set at the existing ready/done/takeoff/abort/result sites and reset in `tasDayCleanup`/`tasAbortResetState`; exposed in `TAS_day state` as `acceptedF`, `plannerFrame`, `dayReadyF`, `dayDoneF`, `takeoffF`, `abortTrigF`, `abortRegF`, `abortPressF`, `resultF` (all existing tick fields retained).
  - SWF `tools/keyboard-menus/src/shop/ScrollList.as`: new read-only `tasSortClicksForVisible(id)` — filters unlocked entries for the current list type, sorts in-memory copies with the stock price/name/index comparators, finds the target row, and returns the minimum 0–2 SortButton cycle clicks from the current `ProfileState.shopSortMethod` that put the target in the top 6 visible rows (or -1 if no sort mode does).
  - SWF `MainMenu.tasShopSeqStepBuy`/`tasShopSeqListAction` + `_tasShopSeqSortTried` (reset per `tasShopInputCommand`): when the target row is not centered and sort wasn't tried for this sequence, if `tasSortClicksForVisible` returns >0 and `BuyBar.sortButton` exists, the driver dispatches the real `SortButton` `MouseEvent.CLICK` event(s) (real stock listener updates `ProfileState.shopSortMethod` and `Event.CHANGE` makes `ScrollList.updateSortMethod` reload the list) and clicks the target item in the **same accepted frame**. Trace adds `sort click@<tick>` per click. If no sort mode shows the target in the top rows, the real wheel-scroll path runs unchanged.
  - `web/tas.js` `plannerTimingPopulateDay` rewritten for accepted SWF frames: maps SWF milestones to the JS timeline via `launcherEndFrame - dayDoneF` and partitions the DAY duration from `rec.startFrame` to `rec.endFrame` into optional `day setup` + `launcher fire` + optional `takeoff delay` + `flight duration` + `result -> shop return`. Raw `_tasTickClock` deltas stay visible only as `(N game ticks)` (never "frames") and are no longer summed with planner frames; abort triggered/pressed are event markers showing accepted-frame offsets (`+A frame(s) after takeoff`) with raw tick offset/game tick in parentheses; `day results` text no longer repeats flight frames (flight frames/ticks/ms remain child fields). `plannerTimingMarkDayReachedSpace` now extends `rec.endFrame`/`durationFrames`/`durationMs`/elapsed to the exact space-entry frame and builds `launcher fire` + `flight to space` + `day reached space` children, so a final winning DAY includes the flight and its children sum to its total. Singular `1 frame` formatting fixed.
  - Rebuilt `swf/LtF3_tas_beta.swf` **59,822,390 bytes, SHA256 `F03104DB50514E2585AA1F9D27016C7BF2DB2E5154DE826D76702338E89E596E`** and `swf/LtF3_tas_beta_nativephysics.swf` (59,823,315 bytes) via `tools/build-tas-beta.ps1`. Updated `web/index.html` Planner Action Timing description and cache `beta20261223p63` -> `beta20261223p64`; docs updated: `README.md`, `COMMANDS.txt`, `TECHNICAL.txt`, `STATUS.md`. No server/launcher changes.
- Verification:
  - `node --check web/tas.js` passes; SWF build succeeds.
  - Native Vulkan isolated multi-day abort plan (`START 200k 1 fast` / `Launcher buy slingshot` / `END` / `DAY` slingshot abort5 / `Launcher sell slingshot` / `Launcher buy slingshot` / `END` / `DAY` slingshot abort5): DAY1 `18 frames = launcher fire 1 frame (2 game ticks) + flight duration 16 frames (50 game ticks) + result -> shop return 1 frame`; abort markers `+1 frame after takeoff (5 game ticks)`; DAY2 `19 frames = 1 + 16 + 2`; no pending placeholders; top-level sum 58f = reported total 58f; page errors none.
  - Native Vulkan isolated teleport-to-space plan (`START 200k 1 fast` / `Launcher buy slingshot` / `END` / `DAY` slingshot click): space entry `frame #93`; DAY1 extended to `3 frames = launcher fire 1 frame (2 game ticks) + flight to space 2 frames (5 game ticks)`, children sum 3f; total `14f = 7 (START) + 2 (buy) + 2 (END) + 3 (DAY)`, no pending placeholders.
  - Native accurate shop runs: `Launcher buy slingshot` trace `slot click@0 -> item click@1` normally 2 frames (one repeated runs sample: 2,2,2,2,3 due async event boundary jitter). With a temporary isolated test sort hook (removed before final build), profile sort=magic gave 2 frames with `slot click@0 -> sort click@1 -> item click@1`; sort=name gave 2 frames with `slot click@0 -> sort click@1 -> sort click@1 -> item click@1`; sort=price gave `slot click@0 -> item click@1` (2 frames).
  - Browser accurate run (`?autoload=1`, SwiftShader, fresh profile): Slingshot buy 2 frames (`slot click@0 -> item click@1`); DAY children sum equals DAY duration (launcher 0 accepted frames with 2 game ticks in same rendered frame); no page errors.
- Caveats: the sort optimization uses real stock SortButton clicks, so it can change the profile's saved sort order as a real player would (trace shows `sort click`). Targets not in top 6 under any sort mode still use real wheel-scroll frames. Native async event delivery can occasionally add 1 rendered-frame boundary jitter to a direct action's measured duration (normal 2f, occasional 3f for Slingshot); the prior 5+-frame scrolling case for Slingshot under magic/name sort is removed. Test hooks/temp dirs were isolated and cleaned; user's live save/game session untouched.

## Attempt Batch best-run video download in native Steam Ruffle mode (2026-12-23, verified; cache beta20261223p63)

- Request: fix the **Download best run video** button (`#btnBatchDownloadBest`) in Steam-native TAS mode. Attempt Batch had no browser Ruffle `<canvas>`/`MediaRecorder` source there, so native attempts could not record or keep/download the best-run video; browser-mode behavior and results had to stay unchanged, and the user's live saves/game had to stay untouched (tests use isolated profiles).
- Changes:
  - New `tools/native-capture/NativeCapture.cs` (+ `build-native-capture.ps1`, built `NativeCapture.exe` 9,728 bytes) captures the separate native Ruffle window: finds the visible window whose title contains `[<cid>]`, uses foreground screen `StretchBlt` of the client rect straight into a 960-wide bitmap as the fast Vulkan/DX12 path, falls back to `PrintWindow(PW_CLIENTONLY|PW_RENDERFULLCONTENT=3)` + GDI+ bilinear downscale, JPEG-encodes (quality 72) and writes little-endian framed packets `[uint32 jpegLen][uint32 elapsedMs][JPEG]` to stdout at the `--fps` target (default 65, clamped 1-120).
  - `server.js`: new `GET /api/native/record/stream?cid=<cid>&fps=<5-120>` spawns the helper (`--width 960 --quality 72`), streams framed JPEG packets as `application/octet-stream`, and kills it on request/response close; missing helper returns HTTP 501.
  - `web/tas.js`: `startAttemptBatchRecorder` branches to `startNativeAttemptBatchRecorder` when `nativeMode`. It focuses the native game (`nativeFocusGame`), fetches the stream, parses packets, decodes each JPEG (`createImageBitmap`/Image), draws onto an offscreen canvas (burning `drawTasOverlayOnCanvas` per frame when `#showTasOverlay` is checked), and records with `canvas.captureStream(0)` + `requestFrame()` + `MediaRecorder` (same VP8/VP9 WebM/MP4 and 1.2 Mbps selection). A pending queue trims oldest beyond 3 (`droppedFrames`), first-frame timeout is 8 s, and the encoded WebM timeline gives the actual reported fps/frame counts. `captureMode` is `native-window`; `droppedFrames` added to attempt video metadata/snapshot/best-video meta. `#btnBatchDownloadBest` enables and downloads the kept WebM through the existing `attemptBatchDownloadBestVideo()` path. Browser path is unchanged and `#batchVideoFps` is now documented as native target/fallback.
  - `web/index.html`: Attempt Batch description/tooltips mention native window capture and helper streaming; cache bump `beta20261223p62` -> `beta20261223p63` (p62 Pack Planner work untouched). Docs updated: `README.md` (native limit text now notes Attempt Batch video works in native mode while TAS canvas review stays browser-only; helper bullet), `COMMANDS.txt` (native branch, helper endpoint, metadata/report formats, overlay behavior), `TECHNICAL.txt` (native recorder + helper design and measurements), `STATUS.md`. No SWF rebuild.
- Verification:
  - `node --check web/tas.js`, `node --check server.js` pass; helper rebuilt (9,728 bytes).
  - Isolated native Steam Ruffle Vulkan + headless Edge control panel (temp config/saves, unique cid, temp server port 8894, user's live save/game untouched): plan `START 200k 1 fast` / `Launcher buy coil` / `END` / `DAY {"launcher":"coil","mode":"click","angle":0}` with teleport to finish, Attempt Batch count 1, video FPS 65. Result: `#1 OK 935.5 ms | 37 frames | spaceFrame=152 | alt 251111 >= 200000 | video 254940B 1929ms @30.3fps native-window 54f (54 frames captured from native Steam Ruffle) | *** BEST ***`; `#batchBestMeta` reported `(@30.3fps, native window capture (54 video frames, 54 frames captured), 1929 ms recorded)`; `#btnBatchDownloadBest` enabled; kept video blob `video/webm;codecs=vp8`, 254,940 bytes, filename `ltf3-best-attempt-1-1798058536704.webm`, 54 video frames, captureMode `native-window`; video element decoded non-blank 960x540 frame (mean luminance 181, 91.8% non-dark); clicking the download button invoked an anchor download `ltf3-best-attempt-1-1798058536704.webm` (anchor click intercepted in the headless test) whose `blob:` href fetched the same 254,940 bytes. Earlier same test passes at 30 fps target (46-47 frames, ~219-223 KB, @30.1 fps) and 65 target (49 frames, 237,238 bytes, @30.6 fps), all with download enabled and non-empty blob.
  - Browser-mode regression (isolated headless Edge `?autoload=1`, SwiftShader, temp server port 8895, fresh profile): same plan, 1 attempt, video FPS 30. Result: `#1 OK 5204.5 ms | 29 frames | spaceFrame=55 | alt 251111 >= 200000 | video 261214B 8406ms @7.7fps game-frame 60f (1:1 every real game frame; 60 captured) | *** BEST ***`; `#batchBestMeta` showed `game-frame 1:1 (60 video frames, 60 game frames captured)`; kept video `video/webm;codecs=vp8`, 261,214 bytes, captureMode `game-frame`, videoFrames=capturedGameFrames=60, 827x600 decoded non-blank frame (mean 179.2, 99.6% non-dark); download button enabled and clicked anchor referenced the same non-empty blob (`ltf3-best-attempt-1-1798058640894.webm`). Browser recording path preserved.
  - Helper benchmark on 1920x1080 client: screen BitBlt + GDI+ bicubic + JPEG ~14 fps; foreground direct `StretchBlt` ~43 fps; end-to-end native Attempt Batch encoding at 960-wide VP8 currently lands ~30 fps (recording ~1.6-1.9 s for the ~0.9 s run including post-space tail); report/metadata show actual encoded fps rather than assuming the requested target. Test Edge/Ruffle/server processes and temp dirs cleaned; user's running launcher/game session was not touched.
- Caveats: native capture requires the game window visible (foreground uses fast StretchBlt; if covered, PrintWindow fallback still captures but can be slower); TAS canvas screenshot review (`Review TAS Attempt`) remains browser-only; helper path is fixed to `tools/native-capture/NativeCapture.exe` under the repo.

## Pack Planner text cleanup + BP budget readout (2026-12-23, verified; cache beta20261223p62)

- Request: clean up the Pack opener/planner section to short sentences covering use and what is/isn't allowed, and add a small readout of the BP budget for the current specifications and how many BP cards the pack needs/can support.
- Changes (web/index.html, web/tas.js): shortened `#packPlanner` visible intro (Use/Allowed/Not allowed short sentences), warning, RP model note, and collapsible Pack & Unlock Report to a few short sentences (full details remain in PACK_REPORT.md). Added `#packBpBudgetInfo` small readout under force validation. `packSimulateOne` now reports `(needBp,budget,runShare,lift)` via optional `ctx.onBudget`; `computePackOdds` aggregates `stats.needBpCounts`/`total` over its deterministic trials into `packOddsCache.stats`; `packBudgetInfoFor`/`renderPackBpBudgetInfo` show finish-day runShare range/lift, `Pack BP cards: needs at least <min>; can support up to <max>`, and budget range per observed BP-card count (`n -> min-max BP` using the formula and finish-day runShare range). `refreshPackOddsTable` updates the readout live on finish day/count/unlock/RP-model changes; Pack Report Copy includes it; `window.tasPackInternals.budgetInfo()` exposes the structured info. Cache query `beta20261223p61` -> `beta20261223p62`. No SWF rebuild.
- Verification: `node --check web/tas.js` passes. Headless Edge (`?autoload=0`, temp server 8899, all items unlocked): day 1 count 5 readout = `BP budget (finish day 1): runShare 0.225-0.660, lift 0.300. / Pack BP cards: needs at least 4; can support up to 5. / Budget by BP card count: 4 -> 241-441 BP * 5 -> 276-504 BP.`; Finish day 10 -> runShare 0.900-1.485, lift 0.000, needs 3-5, budgets 3->348-574, 4->414-682, 5->473-780; count 12 day10 -> needs 10-12, 10->717-1182, 11->759-1252, 12->799-1319; enabling RP model -> needs 9-12 (9->673-1110 added); report text length 441 chars; zero page exceptions. Temp server/Edge cleaned; running game session untouched. Docs updated: README.md, COMMANDS.txt, TECHNICAL.txt, STATUS.md.

## Pack Planner BP budget validation (2026-12-23, verified; cache beta20261223p61)

- Request: make sure the Pack Planner recognizes impossible forced-card configurations based on the BP budget.
- Changes (web/tas.js, web/index.html): `validatePackForceFormation` now parses forced BP card ids into `forcedBpCounts` (`bp0..bp6`) and checks them against the base-game BP budget roll through new `packBpBudgetFormationFeasible` (with `packBpBudgetFeasCache`) and helpers (`packBudgetRangeForCount`, `packBpSingleBudgetFeasible`, `packBpFirstRollRegion`, `packBpIntersectZ`, `packBpForcedSummary`). The check models `CardOdds.pickBudgetBpCards`: budget range from `200 * n^0.6 * (runShare + lift)` over finish-day runShare range, single-BP branch, multi-card `loc4b` 1/2, `loc7` lopsided threshold `500 + 10*(n-1)` (max budget), first-roll `0.6*budget` maxValue / min-bp3 rule, nearest-card log thresholds, and the final all-equal adjustment. It is evaluated only at structurally feasible leaves; if a structural composition exists but no possible BP budget output can contain the forced BP cards, validation fails with `Forced BP cards are not achievable with the BP budget for a <N>-card pack on finish day <D> (...)` and detail fields (`finishDay`, `forcedBp`, `budgetFailedBpCounts`). `validatePackForceFormation` also accepts an explicit `day`/`finishDay` override (otherwise the Finish day input). Changing Finish day via input, `tasPackInternals.setFinishDay`, or imported settings now refreshes `#packForceValidation` too. Index Finish day tooltip/report/warning updated (Finish day also drives forced BP validation). Cache query `beta20261223p60` -> `beta20261223p61`. No SWF rebuild.
- Verification: `node --check web/tas.js` passes. Front-end validator prototype tested against base algorithm: 0 false negatives over thousands of sampled real BP-budget outputs/subsets across n=2..12 and days 1..100; 10,836 configs it marked impossible had zero matching outputs across 2,000 samples each. Browser headless Edge (`?autoload=0`, temp server 8899, all items unlocked): day 1 forced `bp6` invalid (`/BP budget/`, `/day 1/`), forced `bp5` valid, `bp1`+`consumable1` valid, empty valid; `setFinishDay(10)` makes forced `bp6` valid and UI says `Formation OK`; back to 1 says `Invalid formation: ... BP budget ...`; 5x `bp6` day 100 invalid; Finish day input change day 10/day 1 updates note, validation and status. Zero page exceptions. Temp server/Edge cleanup; running game session untouched. Docs updated: README.md, COMMANDS.txt, TECHNICAL.txt, STATUS.md.

## Pack Planner Finish day option (2026-12-23, verified; cache beta20261223p60)

- Request: the Pack Planner odds table always simulated day 1 (`runDays`), so the 500 BP card (`bp6`) showed 0% in a 5-card pack even with every other item unlocked; add an option for the run's finish day.
- Changes (web/index.html, web/tas.js): new Pack Planner `#packFinishDay` number input (**Finish day**, min 1, max 999, default 1, tooltip + report explanation). `getPackFinishDay()` / `syncPackFinishDayInput()` clamp and normalize it; `refreshPackOddsTable()` uses it instead of hardcoded `day = 1` for `computePackOdds` (CardOdds runShare and BP budget roll), updates `#packOddsNote` (`day <N> runShare (Pack Planner finish day...)`) and the change handler recomputes the table. Forcing, unlock state and the live game day are unchanged. `window.tasPackInternals` exposes `finishDay()`, `setFinishDay(v)`, and `odds({day|finishDay})` alongside the existing RP model `odds` fields; `refreshOdds` uses the input. Export/Import Settings includes `program.packFinishDay` and clamps/applies it before refreshing odds. Cache query bumped `beta20261223p59` -> `beta20261223p60`. No SWF rebuild.
- Verification: `node --check web/tas.js` passes. Headless Edge (`?autoload=0`, temp server port 8899, fresh profile, default all items unlocked): default input 1, `bp6` Pack 1 = 0%, note `day 1 runShare`; setting 10 + change -> `bp6` Pack 1 = 1.6% (cell `1.6%`, `odds().bp6[1] = 1.575`), note `day 10 runShare`; invalid 5000 clamps to 999, blank clamps to 1; `exportTasSettings().program.packFinishDay` includes value; `applyTasSettingsPayload({program:{packFinishDay:'25'}})` -> input/day 25, `bp6` = 20.6%, note `day 25 runShare`; `odds({day:1})` -> 0%, `odds({finishDay:10})` -> 1.575% without changing current input; zero page exceptions. Temp server/Edge cleaned up; user's running launcher/game session left untouched. Docs updated: README.md, COMMANDS.txt, TECHNICAL.txt, STATUS.md.

## Brute Force frame units clarification: hold pull ticks vs abort frames (2026-12-23)

- Report: user’s BF sessions gave `frames=169 ... abort=50 h=106 c=1` and `frames=170 ... abort=55 h=100 c=1`, but `hold+abort` simple math (~155 vs ~156) suggests hold100/abort55 should be 1 frame faster. Reproduced both configurations with the current BF on a fresh browser profile (`START 200k 1 fast`, Slingshot).
- Diagnosis: BF is correct; the two values use different time units under `START fast` (Time Warp x1.45). Slingshot `hold` counts pull ticks (fixed-step physics ticks), while `abortAfter` counts `_tasTickClock` day frames after takeoff. Raw ticks at fast speed: h100 `dayReadyTick=78 dayDoneTick=148 takeoff=148 pullTicks=100` (70 launcher frames); h106 `dayReadyTick=432 dayDoneTick=506 takeoff=506 pullTicks=106` (74 launcher frames, only +4 rendered frames for 6 extra pull ticks); abort50/55 triggers exactly +50/+55 (`abortTrigFrame`/`abortRegFrame`), result screen appears +45 frames after abort trigger in both; totals h106/a50 = 74+50+45 = 169, h100/a55 = 70+55+45 = 170. At normal speed (`START 200k 1 norm`) launcher frames are 101 vs 107 (exact 6-frame difference), abort 50 vs 55, result delay +66 frames: h106/a50 = 223, h100/a55 = 222, matching the expected 1-frame advantage for hold100/abort55. Unseeded and Force RNG seed=1 runs produced identical frame timings.
- Changes (JS/docs only; no SWF rebuild): BF result JSON now includes `rawTicks` (`dayReadyTick`, `dayDoneTick`, `takeoff`, `abortTrigFrame`, `abortRegFrame`, `abortPressFrame`, `resultFrame`, `returnClock`, `pullTicks`, `pullNorm`, `powerMult`) in addition to `launcherFrames`/`flightFrames`; top-5 lines show `fire=` and `flight=` frames. Updated BF UI description and README/COMMANDS notes explaining the unit difference and fast/norm numbers.

## Brute Force re-integrated with current SWF/program APIs (2026-12-23, verified)

- Request: re-integrate Brute Force (right-sidebar panel) so launch optimization / seed finding works with the current Learn to Fly 3 TAS program instead of the obsolete beta bridge commands, keeping the existing UI scope (min money, reach finish height, fixed interest cash, launch/hold/clicks/angle/special/abort ranges, workers option) and category rules (reaching space is the finish; use the fast space return where available).
- Changes:
  - SWF `tools/keyboard-menus/src/gui/MainMenu.as`: added BF-only profile+RNG baseline commands on `TAS_profile("savestate", ...)`: `bfcapture`/`capturebf`/`bfsave` (full `SaveLoadModule.profileToString` live profile + deep copy of `_tasRngStreams/_tasRngSeedAll/_tasRngBaseSeed`, stored separately from user `day1..dayN` rewind snapshots), `bfrestore`/`restorebf`/`bfload [save]` (processed on the next GUI tick; same apply-profile-in-place + `ScreenManager.loadShop` path as day rewind, restores RNG snapshot, disables clean-path/DIY flags, resets fast-exit/auto-enter/day/UI state; optional `Main.saveGame(true)`; never trims day states), `bfstate`/`bflist`/`bfstatus`, `bfexport`/`bfimport` (portable baseline + metadata JSON for worker tabs/tooling), `bfclear`/`bfreset`, and `interest on|off <cash>` (fixed BF interest base cash override). `TAS_day("state")` now appends read-only telemetry from `StatsOfTheDay`/result screen snapshotted each GUI tick before engine destruction: `maxAlt`, `maxSpeed`, `maxDistLeft`, `maxDistRight`, `finishAlt` (spaceAltitude, Classic `classicModeGoal`, Payload 200000), `finishReached` (including `_tasSpaceSeen`), `resultCash` (result screen `getTotalCash()`), `flightTimeMs`.
  - New `tools/keyboard-menus/src/game/result/Result.as` (decompiled 1.3.1 source copied/adapted from temp scripts; fixed decompiler `for each` ternary syntax): daily interest uses `MainMenu.tasInterestBaseCash` instead of `currentGameState.cash.value` only when `MainMenu.tasInterestOverrideEnabled` is true; stock behavior otherwise.
  - `web/tas.js` BF section rewritten (legacy section removed): uses `TAS_profile` baseline capture/restore/state, current planner/day flow (`plannerPrepareEndNextDay` -> `plannerEndCommand` -> `runDayPlannerCommand`), current SWF `screen`/`day`/`space` events plus `TAS_day`/`TAS_shop` fallback polling, and the new telemetry. Per candidate: restore baseline, clear `TAS_space`/armed flags, seed via `TAS_rng seed` in seed mode with Force RNG auto-enabled/restored, run END+DAY, wait for result/shop return (or early-stop at first space entry when no min-money filter is needed), record `framesFromReady` (`resultFrame - dayReadyTick`, fallback space tick/return clock), `totalCash` (`resultCash` or `cashAfter - baselineCash`), `maxAltitude`, `finishAlt`, `reachedSpace`, `reachedFinish`, `launcherFrames`, `flightFrames`, `returnFrames`, `flightTimeMs`, `earlyStop`, `autoAdvance`. Candidates lacking pilot/abort get a temporary huge `abortAfter` (`autoAdvance: "abort-guard"`) so the current SWF result auto-advance driver runs without aborting. Everything is cleaned in `finally` (clean-path/DIY states, Force RNG checkbox, baseline restore with save, interest off, space record). No legacy BF commands remain in the BF path.
  - `web/tas.js` workers: after verifying web Ruffle pauses in background/hidden tabs, multi-tab distributed execution was removed/unused; `workers > 1` is retained in the UI and reported as ignored (`sequential in one Ruffle process`/`tab`) in both status and result footer. Native mode and browser mode run candidates sequentially in the single Ruffle process/tab.
  - Rebuilt SWF via `tools/build-tas-beta.ps1`: `swf/LtF3_tas_beta.swf` **59,820,021 bytes, SHA256 `DEFA55C64E3DBA4B1369F9D4084DD99A7B65720E06E8B81B1CB6D815296378B2`**. Updated `web/index.html` BF description and cache query `beta20261220p57` -> `beta20261223p59`; docs updated: README.md, COMMANDS.txt, TECHNICAL.txt, STATUS.md.
- Verification:
  - `node --check web/tas.js`, `node --check server.js` pass.
  - Browser headless Edge (fresh profile, local server port 8891): START 200k 1 fast + Launcher buy slingshot -> shop cash=10 day=1. Seed mode seeds 1..2 with pilot/abort off (`abort-guard`) -> 2/2 passed, both framesFromReady=542, totalCash=387, maxAltitude=10064.95, finishAlt=200000, reachedFinish=false; launch mode abort range 50/hold 20/clicks 1 with reach-finish checked -> 0/1 passed reason `finish`, framesFromReady=110, totalCash=197, maxAltitude=6378.15; seed mode minMoney 300 -> pass (cash 387), minMoney 9999 -> fail reason `money`; Force RNG prechecked stays checked; after every scenario shop cash=10 day=1, `bfstate` done=1 ok=1, interest enabled=0 cash=0; no page exceptions.
  - Native Steam Ruffle Vulkan with isolated temp config/save dirs and unique cid (user's running game left untouched): connected ~8-11 s; START 200k 1 fast + buy slingshot -> shop cash=10 day=1; seed 1..2 with pilot/abort off and workers=2 -> `done 2/2 passed, top=501f; workers=2 ignored: sequential in one Ruffle process`, both framesFromReady=501, totalCash=303, maxAltitude=8589.45, finishAlt=200000; after BF shop cash=10 day=1, bfstate done=1 ok=1, interest off, Force RNG off. All test Edge/Ruffle/server processes and temp dirs cleaned.
- Caveats: space-entry early stop/finish-pass path was not exercised by a winning space flight in these short tests (telemetry fields and failure path verified); BF restores and saves the baseline at finish, but during a run the live active save can be rewritten (use an isolated profile/copy for long runs if needed); `bfexport`/`bfimport` remain available in the SWF but multi-tab workers are currently disabled due to Ruffle hidden-tab pausing.

## Server auto-exit when control panel and game window are closed (p58, 2026-12-21)

- Request: make the local TAS server automatically close when both the control-panel program (Edge app window) and the native game window are closed.
- Implementation (server.js + launcher; no SWF/web change): `server.js` gains an env-gated auto-exit watchdog. Only launcher-started servers enable it: `StartNodeServer` in `launcher/Ltf3TasSteamLauncher.cs` now writes `set "LTF3_SERVER_AUTO_EXIT_MS=10000"` and `set "LTF3_SERVER_AUTO_EXIT_STARTUP_MS=60000"` into the generated `Logs\start-server-<port>.cmd`. A 1 s tick (`nativeAutoExitTick`) exits with code 0 (`[server] auto-exit: control panel and game window are closed (idle 10000 ms)`) when no `/api/native/events` SSE control-panel client is connected (last panel activity at least idle ms ago) AND native game activity (`lastPollAt`/`lastStateAt`/`lastResultAt`/`lastEventAt` updated through `noteNativeActivity()` on `/api/native/poll`, `/state`, `/result`, `/event` and `nativeRespondPoll`) is at least idle ms old. If neither panel nor game ever connects, the server exits after the startup grace (`no control panel or native game connected within startup grace`). `/api/health` ignores health/static requests for activity, so launcher probes cannot keep an idle server alive. Keeping only the panel open or only the game open keeps the server running; manual `node server.js` / browser launcher servers without the env var are unchanged (`/api/health` reports `autoExit:false`).
- Launcher capability: `/api/health` now returns `{ok:true,native:true,focus:true,autorun:true,autoExit:<true|false>,node:...}`. `ServerReadyNative` requires `"autoExit":true` too, so older servers (including p54 ones on port 8792) are skipped to the next free port and a fresh auto-exit-enabled server starts. `launcher/LTF3TASSteam.exe` rebuilt via `launcher/build-steam-launcher.ps1` (41,472 bytes; open launcher GUI PID 24832 was closed gracefully to unlock the exe). Old already-running server processes (8788-8792) were left untouched per constraint; new launcher launches will skip them.
- Verification: `node --check server.js` passes. `test-server-auto-exit.mjs` (temp ports 8840-8845, temp LOCALAPPDATA, idle=2000 ms): no-activity startup-grace exit in ~2.9 s (`autoExit:true`); SSE panel only stays alive >3.5 s then exits ~3.4 s after close; native poll loop only stays alive >3.5 s then exits ~2.3 s after stopping; game stopped with panel open stays alive until panel closes (~3.4 s exit); panel closed with game polling stays alive until polling stops (~2.3 s exit); manual server without env stays alive with `autoExit:false`. `test-launcher-auto-exit.mjs`: stale dummy server on 8850 advertising old p54 health `{native:true,focus:true,autorun:true}` (no `autoExit`) was skipped; rebuilt launcher started fresh server on 8851 (`started node server.js on port 8851`, URL `...&preset=maxbonus&autorun=1`), fresh `/api/health` had `autoExit:true`, generated `start-server-8851.cmd` had both env lines, `/api/native/autorun?cid=<cid>` returned 200 with imported Force RNG/clean-path settings; simulated SSE panel + native state/poll kept server alive, then closing SSE and stopping game activity produced auto-exit in ~11 s with log `[server] auto-exit: control panel and game window are closed (idle 10000 ms)`. Test fresh server/cmd/logs/files cleaned, `last-session.txt` and `steam-launcher.log` restored. No SWF/web changes by this fix. Docs updated: README.md, COMMANDS.txt, TECHNICAL.txt, STATUS.md.

## Launcher settings import stale-server fix (p54, 2026-12-20)

- Report: exported settings with Realistic obstacle RNG = all and Force RNG on, imported via the launcher's Max bonus preset auto-run area, did not keep those settings.
- Diagnosis: the exported `C:\Users\Barron\Downloads\ltf3-tas-settings.json` and the launcher-written `Run\autorun-<cid>.settings` both correctly contained `program.forceRng:true`, `cleanPathEnabled:true`, `cleanPathDay:"all"`. The control panel's live launch (cid `native8df5ef71df1c9e56523c8`, port 8788) reused an old Node server process (PID 25404, started 14:34:45) loaded before `server.js` gained `/api/native/autorun` (file mtime 15:09:43). `GET http://127.0.0.1:8788/api/native/autorun?cid=...` returned HTTP 404 while `/api/health` still returned `{ok:true,native:true,focus:true,...}`, so `runAutoRunFromLauncher` failed with `autorun config HTTP 404` and never applied the settings. Ports 8788-8791 all had old server processes with the same problem. A fresh server with the current `server.js` + temp `LOCALAPPDATA` + Edge auto-run URL applied the same exported settings correctly (`forceRng=true`, `cleanPathEnabled=true`, `cleanPathDay=all`, status `will arm at END/DAY for target days all days`).
- Fix: `server.js` `/api/health` returns `{ok:true,native:true,focus:true,autorun:true,node:...}`. `launcher/Ltf3TasSteamLauncher.cs` `ServerReadyNative` requires `"autorun":true` in addition to `"native":true` and `"focus":true`, so an occupied port with a pre-autorun server is treated as incompatible and the launcher skips to the next free port and starts a fresh server (does not kill old processes). `web/tas.js` `runAutoRunFromLauncher` gives a specific outdated-server message on HTTP 404 (`autorun config HTTP 404 (local TAS server is outdated: missing /api/native/autorun; close the old server or relaunch the latest LTF3TASSteam.exe so it starts a fresh server port, then import settings again)`). `web/index.html` cache query `beta20261220p53` -> `beta20261220p54`. `launcher/LTF3TASSteam.exe` rebuilt via `launcher/build-steam-launcher.ps1` (41,472 bytes; the open launcher GUI window was closed gracefully first because Windows locks the running exe). No SWF rebuild.
- Verification: `node --check server.js` / `node --check web/tas.js` pass. Launcher CLI stale-server test (`test-stale-server-skip.mjs`, temp fake Steam dir, profile dx12_warp, test-only LOCALAPPDATA/session backup restored, ports 8830/8831): dummy server on 8830 advertised old health `{ok:true,native:true,focus:true}` and returned 404 for `/api/native/autorun`; launcher probed 8830, skipped it, started fresh `node server.js` on 8831 (`serverMessage:"started node server.js on port 8831"`, URL `...&preset=maxbonus&autorun=1`), fresh `/api/health` returned `autorun:true`, and `GET /api/native/autorun?cid=<testCid>` returned HTTP 200 with the test settings (Force RNG/clean-path preserved). Temp test server killed, created test files removed, `last-session.txt` restored to live session unchanged. Auto-run Edge test (`test-launcher-settings.mjs`, temp LOCALAPPDATA + fresh headless profile, user's settings text): `#forceRng` true, `#cleanPathEnabled` true, `#cleanPathDay` `all`, `#fastSettings` true, status `will arm at END/DAY for target days all days`; test Edge/server closed. Existing user game/Edge session and old server processes were not killed. Docs updated: README.md, COMMANDS.txt, TECHNICAL.txt, STATUS.md.

## Export Planner button (p53, 2026-12-20)

- Report: "I don't see the button to export the planner as a file." The Day Planner row only had Load File (#btnPlannerLoadFile/#plannerFile); the only file export was Export Settings, which downloads a settings JSON with the planner embedded.
- Implementation (UI-only; no SWF/game change or rebuild): new `#btnPlannerExport` **Export Planner** button in web/index.html next to Load File; new `exportPlannerFile()` in web/tas.js builds a `text/plain;charset=utf-8` Blob from the exact current `#plannerText` value, downloads it via a temporary anchor as `ltf3-planner-YYYYMMDD-HHMMSS.tasplan` (object URL revoked after 1.5 s), sets status `Planner exported to <filename> (N line(s)).`, and returns `{ok, filename, text, lines}`; wired to the button in `wire()` and exposed on `window.tas.exportPlannerFile`. Load File already accepts `.txt,.json,.tasplan`, so the exported file loads back directly. Browser cache query `beta20261220p52` -> `beta20261220p53` in web/index.html.
- Verification: `node --check web/tas.js` passed; headless Edge CDP test (local server, fresh profile) confirmed `#btnPlannerExport` exists with label "Export Planner", loaded `/web/tas.js?v=beta20261220p53`, set `#plannerText` to a 3-line sample, clicked the button, captured download `ltf3-planner-20261220-171729.tasplan` with blob type `text/plain;charset=utf-8` and exact matching text, status `Planner exported to ltf3-planner-20261220-171729.tasplan (3 lines).`, and `window.tas.exportPlannerFile` is a function. Test Edge/server processes closed. Docs updated: README.md, COMMANDS.txt, TECHNICAL.txt, STATUS.md.

## Relay Save & Exit transition + cumulative relay timing (p47, 2026-12-20)

- Report: a 4-goal any% relay planner showed estimated section sum ~697 frames / 12.414 s vs actual ~929 frames / 16.374 s; the ~232-frame gap was menus/transitions between runs. Request: speed up transitioning to a new save, first via pack opening, and then check whether the settings/options menu can be opened and used to Save & Exit at any frame, since category rules only require reaching space in each of the four Story goals (not opening packs).
- Stock Settings/Options menu Save & Exit availability (verified in decompiled `OptionsMenu.as`/`GameEngine.as` and native `TAS_exit state`/`openoptions` diagnostics):
  - `OptionsMenu` adds `btnSaveExit` only when `inShop || (GameEngine.instance != null && GameEngine.instance.canSaveAndExit)`, where `canSaveAndExit = !_inSpace && !_flightPaid`. So stock Save & Exit is available in the shop and during flight before space (Esc/gear; `gameEngine=1 canSaveExit=1`), but **not** during SpaceStage/ending/credits (`canSaveExit=0`) and **not** on EndGameScreen (`gameEngine=0`, `optionsSaveExit=0` even with OptionsMenu open). No stock frame after reaching space offers that button.
  - Implemented a TAS fast exit that automates the same Save & Exit cleanup (`payFlight` -> unload screens/game -> load main menu; main menu's own `onAdded` still saves the profile) at the space-entry frame.
- Changes:
  - SWF `MainMenu.as`: new `TAS_exit(action,a,b,c)` (native dispatch + ExternalInterface callback): `state` (screen/gameEngine/canSaveExit/inShop/optionsOpen/optionsSaveExit/paused/arm/exitCount/last), `openoptions`, `arm|armspace [save|nosave]`, `cancelarm`, `saveexit [nosave]`. `tasNoteSpaceEntry` sets `_tasFastExitPending` when armed at a recorded space entry; at the start of the next `tasNativeFrameTick` `tasPerformFastExit()` ends the day, clears TAS state, optionally saves (mode `nosave` skips the explicit pre-transition save because MainMenuController.onAdded immediately calls Main.saveGame after loadMainMenu), fades audio, unloads all screens (SpaceStage/GameEngine/cutscene/dialog layers) and loads the main menu. Native screen change to shop/menu cancels stale arms. New `TAS_plannerPrepStart(slot, ovSpec, bonusMode, unlockCsv)` combines mid-plan START preparation in one callback: empty target save slot in memory via `GameState.getEmptyInstance()` (no menu rebuild/duplicate save), clear TAS day/pilot/abort/trace state, clear `TAS_space`, apply `TAS_profile("applyall", ...)` and return the same applyall fields plus `prep=1|slot=N|slotDeleted=1|spaceCleared=1` (older SWFs answer `ok|ignored=1`, detected and falls back).
  - JS `web/tas.js`: new planner line **SAVE EXIT** (`save exit`, `save & exit`, `save and exit`, `saveexit`, `exit`, `exit to menu`, `exit to main menu`, `return to menu`, `return to main menu`) + `tasExitCall` API/export. When a DAY is immediately followed by SAVE EXIT (native), the DAY branch arms `TAS_exit arm nosave` before launching the DAY, then waits only for the space entry (`waitForDaySpaceOrReturn`, using a new `space` JS event emitted by `tasRecordSpaceEntry`) or a non-winning shop/endgame return instead of waiting through SpaceStage/ending/credits/EndGameScreen/pack. On space the DAY entry ends at the space-entry frame with `day reached space`; the SAVE EXIT line waits for the `screen=menu` event (fallback `TAS_exit state`/explicit `saveexit nosave`) and logs `SAVE EXIT OK: main menu (fast space exit)`. Non-winning DAY cancels the arm and falls through to normal `waitForDayReturnToShop`; SAVE EXIT then exits from wherever the game is (shop uses stock `leaveToMainMenu()`; game/space/endgame uses fast exit). Cleanup cancels stale arms on failure/finally. Mid-plan START passes `prepSlot` to `plannerResetForNewStart`/`applyProfileSetup` so native uses the single `TAS_plannerPrepStart` round-trip and skips the old menu-reloading `TAS_saves delete`; fallback remains for older SWFs. Native START menu macro key spacing changed 2 -> 1 SWF frame with fast settings; fast per-frame `waitForTitleReady` uses 1 stable SWF frame (was 2). Mid-plan START now preserves Planner Action Timing entries (`preserveTimingEntries`), and `#plannerTimingStats`/`plannerTiming()` show cumulative `total: <frames>f (<ms>)` (`totalFrames`/`totalMs`).
  - Rebuilt SWF **`swf/LtF3_tas_beta.swf` 59,735,744 bytes, SHA256 `86C75F69677F2B0A8233457E09B6BEC4FD5562A39473317627BEB6931B1AD3D6`** (includes the p46 real shop input driver in the same SWF); `web/index.html` cache query `beta20261220p45` -> `beta20261220p47`.
- Verification:
  - Native `TAS_exit` diagnostics on block1: `shop` -> inShop=1; `game` (flight) -> gameEngine=1 canSaveExit=1; `space` -> gameEngine=1 canSaveExit=0; `openoptions` on space -> optionsOpen=1 optionsSaveExit=0; after fast exit `menu` -> gameEngine=0 exitCount=1 last `from=space`.
  - Native relay-fast2 plan (lines 1-34 with both `open pack` lines replaced by `save exit`, Start 1m included; input packing on, overlay stop=2): 33/33 lines OK. Space entry -> menu screen event **1 frame** (was 52 frames with EndGameScreen+pack); save exit entry 1 frame / 21-39 ms wall with nosave (was 364 ms with explicit pre-save); menu -> next START OK **8 frames** (combined prep 1f + 1f title + 6f stepFrames=1 macro/cutscene) vs 17f; total **9 frames from space entry to next START OK vs ~69** (~60 frames saved per transition, ~3.0 s over 3 transitions). Cumulative timing entries through second space entry: 273f / 6212 ms vs overlay 268f / 6211 ms; final overlay 6.211 s for 2 goals vs 9.405 s in p45 open-pack relay2 (different input packing setting). Both transitions worked with `SAVE EXIT OK: main menu (fast space exit)`.
  - Full user relay plan with all 3 `open pack` lines replaced by `save exit` (input packing on, overlay stop=4): 76 planner lines OK across all four goal Starts (200k/500k/1M/4M) until the final `END` before the Russian Roulette random DAY failed as expected because Force RNG was off in the probe; cumulative timing 77 entries / 18180 ms sum vs overlay 18814 ms at stop. Goal 3's slingshot flight did not reach space in this probe config (random flight outcome/upgrades under `originalBalance=1`; pre-existing gameplay result, not transition failure): the arm canceled, normal shop return bookkeeping ran, and SAVE EXIT from the shop returned to the main menu so Start 4m continued.
  - Regression native block1 open-pack path p47: 17/17 OK; EndGame->menu 2 frames; overlay stop=1 froze at first space entry `Frame: 129 / Time: 0:03.108`; cumulative entries 18 / 203f / 4560 ms; user's launcher session untouched.
  - Browser sort probe with final p47 SWF passed (Ejector 3f sort button, `sort=price` before/after); `node --check web/tas.js` and unit tests 16/16 passed.
  - All test Edge/Ruffle/server processes closed; user's launcher on port 8790 left untouched and healthy.

## Accurate real shop input sequences (p46, 2026-12-20)

- Request: "make the more accurate sequences. Lag can be a part of the game, and as such we should simulate exactly what a real player would need to do to buy an item." Previously realistic shop timings only waited a predicted frame count and called the stock `TAS_shop` transaction (`buyItem` etc.) directly; slot/item/scroll clicks were labels, not dispatched inputs.
- Implementation (p46):
  - New SWF **shop input driver** in `MainMenu.as`: browser callback `TAS_shopInput(seqId, spec)` (registered in `MainMenu.added`) and native command `TAS_shopInput`; `tasShopInputCommand` validates/queues, `tasShopInputFrameTick` runs one driver tick per accepted SWF frame (browser hook injected by `PatchFrameBridge` after `addFrame`; native hook called from `tasNativeFrameTick`, both via new public `MainMenu.tasShopInputFrameTick`). Each tick dispatches at most one real pointer action (full `MOUSE_DOWN -> MOUSE_UP -> CLICK` on real display objects, `MOUSE_WHEEL` one notch per frame, or Shift+drag mouse/over/up sequence) with proper `ctrlKey`/`shiftKey` flags and virtual Ctrl(17)/Shift(16) key holds (`pressVirtualKey`/`releaseVirtualKey`); no direct calls to `ShopEngine.buyItem`/`upgradeItem`/`downgradeItem`/`directlySellItemInSlot`/`startItemSale`/`duplicateItem`/`gotoBuyBar`/`gotoUpgradeBar` — the stock UI listeners do the transactions. Real UI animations/slide/scroll physics/button-enabled updates/lag frames are waited on and counted.
  - Real sequences: `buy` = slot click -> wait BuyBar shown/list -> wheel-scroll until target `ScrollListNode` center is in the mask and clickable -> item-row click; `buy max` = same with Shift held for the row click (stock Shift branch); `buy` into an occupied different slot = slot click -> UpgradeBar shown -> `btnSell` click -> BuyBar replacement/trade-in list -> scroll -> item click; direct/quick sell = hold Ctrl + two Ctrl+clicks on slot (consecutive frames; uses the stock 500 ms `getTimer()` window — if lag expires the window that click restarts it and the driver retries up to 8 Ctrl+clicks before failing); `sell -> replacement` = one Ctrl+click -> release Ctrl -> wait list -> scroll -> replacement click; `upgrade N` = N quick-upgrade arrow clicks (1/frame) when visible/enabled; `upgrade max` = Shift held + one quick-upgrade arrow click (stock all-levels loop); `downgrade N`/`max` = slot click to open UpgradeBar -> minus-button clicks N times / Shift+minus click for all levels (stock `quickDowngradeBtn` is only visible while Ctrl is held, so the UpgradeBar minus button is the canonical real downgrade path); `copy` = Shift held + `MOUSE_DOWN` on source hitBox -> `SlotDragArrow` active -> stage `MOUSE_MOVE` + target hitBox `MOUSE_OVER` (sets drag target via `ShopMediator.slotOverSignal`) -> stage `MOUSE_UP` with `shiftKey=true` -> `SlotDragArrow.drop(true)` -> `ShopEngine.duplicateItem` (stage/boost slots only, because stock `Slot.onMouseDown` only creates `SlotDragArrow` for those types; body/launcher copy errors in accurate mode). Buy of the already-equipped item returns `ok|already=1` on tick 0 with no clicks; pre-validation errors keep matching stock messages (slot locked/item locked/not affordable/unknown item/bad amount/etc.).
  - New patched shop classes under `tools/keyboard-menus/src/shop/` (copied from 1.3.1 decompiled sources; read-only TAS helper methods only): `BuyBar.as` (`tasGetScrollList`/`tasIsShown`), `ScrollList.as` (`tasFindNodeById`/`tasNodeIsVisible`/`tasNodeCenterInMask`/`tasListInfo`), `ScrollListNode.as` (`tasEntryId`/`tasClickable`), `UpgradeBar.as` (`tasGetMinusButton`/`tasGetPlusButton`). `tools/PatchFrameBridge.java` now injects `MainMenu.tasShopInputFrameTick()` after the browser `addFrame` call inside the accepted-frame gate (native calls it from `tasNativeFrameTick`; the EI block is skipped in native Ruffle).
  - Completion/event bridge: browser calls `ExternalInterface.call("tasSwfShopEvent", seqId, result, trace)`; native queues event line `shop~<enc seqId>~<enc result>~<enc trace>~<frame>`. JS `window.tasSwfShopEvent` resolves the pending `runAccurateShopSequence` promise (and emits `shopseq`); `nativeHandleEvent` handles `kind==='shop'` (adopts event SWF frame via `nativeNoteEventFrame` first). Trace entries are `<step>@<driver tick/frame>` (e.g., `slot click@0;wheel@1;item click@5`). Results use the same field strings as `tasShopCommand`, so existing planner status formatting/logs stay compatible.
  - JS/UI: new checkbox `#accurateShopInputs` "Accurate shop inputs (real click/scroll sequence)" default checked in `web/index.html`, active only when Realistic shop timings is checked and Input packing is unchecked. Accurate mode in `runPlannerLines` bypasses `waitRealisticShopFrames`/`waitUntilSwfFrame`/direct `runShopPlannerCommand` and awaits `runAccurateShopSequence` (new `tasShopInputCall`/`cancelActiveShopSequence`); `plannerTimingRecordAction` appends `shopInputSequence` child `input sequence: ...` from the real trace and stores `rec.shopAccurate`. `plannerStop` sends `TAS_shopInput cancel` (driver restores held modifiers/cancels active drag). With Accurate unchecked, or Input packing checked, the old simulated timing + direct `TAS_shop` path runs unchanged (Input packing + real input scheduling is a later phase). Realistic shop timings off remains instant direct `TAS_shop`.
  - Rebuilt SWF **`swf/LtF3_tas_beta.swf` 59,730,485 bytes, SHA256 `E2ED5D32B20149623FE21032C9C53BE4E698EE56917EC2F752CD19F1424212B3`**; cache query `beta20261220p45` -> `beta20261220p46`.
- Verification:
  - Native Vulkan (visible Edge control panel, originalBalance=1), user 14-entry plan: 13/13 log lines OK with identical shop/DAY results/cash; traces: buy pressurized gas `slot click@0 -> item click@1` (2 frames), balloon max `slot click@0 -> shift+item click@1` (2f), quick sell `ctrl+slot click@0 -> ctrl+slot click@1` (2f), swap `ctrl+slot click@0 -> wheel@1..5 -> replacement click@6` (5-8f incl. real scroll), Body buy El Fuego `slot click@0 -> wheel@1..13 -> item click@14` (9f), upgrade max `shift+quick upgrade click@0`, slingshot max `slot click@0 -> shift+item click@1`; total 125 frames / 3.29 s (native bridge latency and frame pacing counted; scroll-required shop lines now take real wheel-scroll frames instead of Shop Scroll Table predictions).
  - Native extended 23-line action plan: 23/23 OK — occupied-slot buy `slot click@0 -> sell click@1 -> item click@2`, copy `drag down@0 -> drag over@1 -> drag drop@2` (3f; target got source item/level, source unchanged), numeric upgrade `quick upgrade click@0`, numeric downgrade `slot click@0 -> minus click@1`, upgrade max `shift+quick upgrade click@0`, downgrade max `slot click@0 -> shift+minus click@1`, repeated quick sells, slingshot max, stage upgrade max/downgrade/upgrade numeric; all cash/level results matched stock behavior.
  - Browser headless Edge smoke (same extended 23-line plan) on wgpu-webgl: 23/23 OK, no JS exceptions; under heavy throttled frame lag repeated quick sell retried Ctrl+clicks (e.g. 5 clicks) until the 500 ms window was met (lag counted as part of the game). Browser 14-entry user plan also completed all 13 log lines with accurate traces.
  - `node --check web/tas.js` and `node --check server.js` pass. All test Edge/Ruffle/server processes and test ports were cleaned up; the user's existing launcher session was left untouched.
- Caveats: Input packing currently falls back to the legacy simulated packed path (real multi-input packing/END overlap is a later phase); body/launcher `copy` is not a stock Shift+drag action and errors in accurate mode; Shop Scroll Table `scrollFrames` overrides are legacy-predictor only in accurate mode (real `ScrollList` wheel physics decides); native per-line command round-trip latency and frame pacing are counted (can add 1-2 frames occasionally); stock quick-sell 500 ms wall timer can need retry clicks under severe frame lag.

## Pack selection screen lag removal + configurable TAS overlay stop-after-N space entries (p45, 2026-12-20)

- Reports: (1) there was still some (less) lag while on the pack selection screen in native mode; (2) add a configurable setting so the TAS overlay timer stops after a chosen number of space entries instead of always at the first, for multi-goal categories such as any% relay (several Story goals in the same run).
- Pack selection screen causes/fix:
  - `web/tas.js`: `waitForDayReturnToShop` native endgame branch now returns immediately from the `screen=endgame` event fields (mode/cash/day/swfFrame) instead of running `TAS_day("state")` + `TAS_shop("state")` + `TAS_pack("state")` verification round-trips while the pack selection screen was already visible. The native DAY branch pre-arms the next line's `open pack ... immediateContinue` (disabled force config, no awaiting previous pack) with `TAS_pack("armopen", slot, "1")` before launching the DAY; a non-winning DAY / DAY error / planner cleanup sends `TAS_pack("cancelarm")`. The open pack branch passes `armedAuto` to `runPackOpenCommand`, which fetches the stored result via `TAS_pack("autoresult")` (pending retry at 10 ms; fallback to the normal state-probe/opencontinue path on error/older SWF) and skips its own state probe/force/opencontinue round-trips. Without pre-arm, an immediate open pack on an endgame screen event with disabled force still skips the initial `TAS_pack("state")` probe (with state-probe + retry fallback); `packScreenAwaitingContinue` prevents skipping when a previous non-immediate pack needs auto-continue.
  - `EndGameScreen.as` / `MainMenu.as`: new `TAS_pack armopen|armnext <slot> [immediate]`, `cancelarm|cancelopen`, `autoresult|lastauto` actions. `EndGameScreen.init` schedules a 1 ms one-shot Timer when armed; the timer runs `tasRunPendingAutoOpen()` once the screen is attached and pack selection is ready (`tasEnsurePackSelection` advances a first-game info panel), calling `tasOpenSlotContinue(slot)` outside the frame tick and storing the full result string. Arms expire after 180 s and are cancelled on native screen change to shop/menu or explicit open/continue/cancel commands.
- Overlay stop-after-N setting (`web/index.html`, `web/tas.js`):
  - New number input `#tasOverlayStopSpaces` ("Stop timer after [N] space entries", 0-99, default 1; localStorage `ltf3_tas_overlay_stop_spaces_v1`; 0 = never stop). New JS API `getOverlayStopSpaces()`, `setOverlayStopSpaces(n)`, `getOverlayState()`, `getSpaceEntryCount()`.
  - Dedicated overlay span anchor (`tasOverlaySpanAnchorFrame/Wall`, set from the first cutscene) + overlay space-entry list (`tasOverlaySpanEntries`, each `tasRecordSpaceEntry` pushes frame/wall/rel fields). `tasOverlayTimerValues` freezes at entry `limit-1` when `tasOverlayStopSpaces > 0` and at least that many entries exist; default 1 = first space entry, 0 = never. With the default 1, mid-plan STARTs reset the span anchor/entries per goal as before (freeze at that START's first entry). With N != 1, mid-plan START passes `preserveOverlaySpan` through `plannerResetForNewStart` / `plannerRunStartWatcher` / `plannerTimingBegin` (and `runStartMenuMacro` keeps `armed.preserveOverlaySpan`) so the overlay anchor stays the run's first goal's first cutscene and entries accumulate across STARTs until the Nth space entry, then remain frozen for later lines/STARTs. New planner run/attempt reset, clear space entry, SWF load and explicit timing reset clear the span/entries.
  - Native space-entry frame fix (`MainMenu.tasNoteSpaceEntry`): skip the browser `ExternalInterface.call("tasNoteSpaceEntry",...)` in native mode and set `_tasSpaceFrame = _tasNativeFrame`; previously native space entries could be stamped frame #0 (ExternalInterface return 0), so the overlay froze at `Frame: 0` and the Space entry status/timing showed frame #0. Native space events now carry the real SWF frame.
  - Rebuilt SWF **`swf/LtF3_tas_beta.swf` 59,702,265 bytes, SHA256 `28B04D35E09C5697C6CF976B8E17DD369C49F81D1EDE14AD2863D896E8DFCB54`**; `web/index.html` cache query `beta20261220p43` -> `beta20261220p45`.
- Verification:
  - `node --check web/tas.js` passed; sort-planner unit tests 16/16 passed.
  - Native block1 run (final SWF, default stop=1, Input packing on): 17/17 log lines OK; `SCREEN endgame` f296 -> `SCREEN menu` f298 = **2 frames / 37.9 ms** (was 6 frames / 159 ms pre-p45, 4 frames / 96 ms without pre-arm); open pack status `cards=bp2,consumable3,bp3,bp4,bp3 | boostersLeft=0 | left=1 | immediateContinue=1 | screen=menu`; space entry recorded as `SWF frame #246 (+129 since first cutscene frame, 3091 ms)` (previously #0), overlay froze at first space entry `Frame: 129 / Time: 0:03.090` (entries 1, stop 1, frozenEntryIndex 1), then after mid-plan `Start 500k fast` reset to the new goal anchor (anchor 312, unfrozen entries 0) as before.
  - Native relay run (long-plan lines 1-34: Start 200k -> win/open pack -> Start 500k -> win/open pack -> Start 1m; `OVERLAY_STOP_SPACES=2`): 33/33 lines OK; both open packs returned expected cards/`left=1 | screen=menu`; both `endgame -> menu` events **2 frames (~36 ms)**; overlay kept counting after the first space entry (entries 1, stop 2, unfrozen, sample Frame: 170 / 0:04.530), then froze at the second entry **Frame: 359 / Time: 0:09.405** (entries 2, stop 2, frozenEntryIndex 2, anchorFrame 88 = goal 1 first cutscene, entry frame 447) and stayed frozen through `Start 1m fast` and planner end (frameStamp advanced 454->542 while frozen values stayed 359 / 9405 ms; final `overlayFinal` frozen:true, spaceEntries:2). First space entry recorded as `SWF frame #219 (+131 since first cutscene frame, 3890 ms)`.
  - Native full long plan (78 lines, `INPUT_PACKING=1`, `OVERLAY_STOP_SPACES=2`): 54 lines OK then line 55 fails fast at `open pack` with `End Game pack screen is not open (finish a game first; current screen is shop)` (line 54's DAY returned to shop; same point as baseline). Input packing worked in native on the final build: 10 packed timing entries in 3 groups (launcher sell + stage sell 3f/5f group saved 2; `body buy el fuego!` + `stage 1 upgrade max` + `boost 1 buy slick spray` + `boost 1 copy -> boost 2` 7f/8f group saved 1; `body upgrade max` + `stage 1 upgrade max` + `boost 1 copy -> boost 3` + `launcher buy slingshot max` 3f/5f group saved 2) with the expected cash/results; overlay kept counting after the first space entry and froze at the second at Frame: 501 / Time: 0:10.021 (anchor 387, entries 2, stop 2), staying frozen until the planner error.
  - Browser sort probe (headless Edge + local server, final SWF): all lines OK; Ejector Seat 3 frames with sort button (`inputPackingSort` unchanged), `sort=price` before/after.
  - All test Edge/Ruffle/server processes closed; the user's existing launcher session (port 8790) left untouched and healthy.

## Open pack -> next START pause reduction + native Input packing verification (p41, 2026-12-20)

- Report: `open pack` and the gap between `open pack` and the following `Start` in the long planner paused unnecessarily on the Steam-native build; Input packing also needed verification in native mode.
- Cause: native bridge calls are async HTTP+SSE round-trips (~2-4 SWF frames each), and the old flow awaited many of them: `TAS_pack open` + repeated `TAS_pack state`/`speed` polling + `TAS_pack continue` + 25 ms `TAS_shop state` polling until `screen=menu`; `TAS_pack force` sent again even when the spec was unchanged; `syncUnlockTableFromGame` fetched `unlocked` and 8 `shoplist` calls (unlocked + all) on every open pack and again on the mid-plan START; `applyProfileSetup` made 3 sequential profile calls (`overlevelset`, `bonusupgrades`, `unlocks`) plus scroll refresh and pack force on the mid-plan START; `attemptBatchDeleteSlotAndWaitMenu` paid a 2-frame settle; `waitForTitleReady` waited 150 ms of wall time even with fast settings; `applyStartSpeed` paid a 1-frame settle even when the live speed was already the target; a failed planner `open pack` (previous DAY returned to shop) polled for the full wait (15 s default, 2.5 s after shortening) before erroring.
- Fix (SWF p42 + JS cache query `beta20261220p41`->p43):
  - `EndGameScreen.as`: new `tasOpenSlotContinue(slot)`/`TAS_pack opencontinue|opencont <slot>`: calls `tasOpenSlot(slot, true)`, runs `tickBrightness(0)` synchronously when no cards exist yet so `generateCards` happens in the same callback, requires `_tasFinalArmed`/cards, captures `cards/boostersLeft/left/selectedSlot/missionPack/lastPackSlot/lastCardCount/forceApplied/forceError`, then calls `tasContinueFinal()` and returns the combined result in one response. `MainMenu.as`: `TAS_profile shoplistall|shoplists [all]` returns all four BuyBar lists in one response; `TAS_profile applyall|setall <ovSpec> <bonusMode> <unlockCsv>` applies overlevelset, bonusupgrades and unlocks in that order via recursive `tasProfileCommand` calls and returns escaped sub-results.
  - `web/tas.js`: `runPackOpenCommand` planner wait defaults to 2.5 s (manual 15 s), polls at 10 ms, fails fast (~150 ms) when the pushed screen is `shop` (`...; current screen is shop`); immediateContinue tries `TAS_pack opencontinue` once (retry only while "not ready"; older SWFs answering unknown action fall back to the legacy open/state/speed/continue flow), uses the combined fields directly (no state polling/speed/continue round-trips), waits for the `screen=menu` event (5 s; one `TAS_shop state` fallback) instead of polling, and caches the last applied force spec (`lastPackForceSpecSent`, reset on SWF load/native reconnect). `refreshScrollTableFromSwf` uses `shoplistall` (unlocked + once-per-SWF all-items order cached in `allOrderFromSwf`), falling back to per-type `shoplist`; `syncUnlockTableFromGame` caches the sorted unlocked id set (`lastUnlockedSyncKey`) and skips the scroll refresh when unchanged. `applyProfileSetup` uses combined `applyall` (fallback: 3 calls) and accepts `skipScrollRefresh`/`skipPackForce`; `plannerResetForNewStart({afterOpenPack})` skips duplicate unlock sync after an open pack and the duplicate scroll/force/pack-force refresh; mid-plan START no longer calls `applyFastSettings` twice; `attemptBatchDeleteSlotAndWaitMenu` drops the 2-frame settle; `waitForTitleReady` with fast settings + per-frame tracking accepts 2 stable SWF frames (wall fallback unchanged); `plannerRunStartWatcher` only spends the pre-speed 1-frame settle when the live speed multiplier differs from the requested speed.
  - Rebuilt SWF **`swf/LtF3_tas_beta.swf` 59,699,278 bytes, SHA256 `AF1C807DEBED0486B9F7D77869E954C05939BFB2EDF0FE39A8FBC644F38E64EE`**; `web/index.html` cache query `beta20261220p43`.
- Verification:
  - `node --check web/tas.js` passed; sort-planner unit tests 16/16 passed.
  - Browser (headless Edge + local server, p42 SWF): sort probe plan (`Start 200k fast` / buy gas / balloon max / END / DAY1 abort / `Body buy Ejector Seat` with scroll override 3) completed all lines; Ejector 3 frames with `sort button click (price -> name)` and same `inputPackingSort` fields as p39; `TAS_shop state` reported `sort=price`.
  - Native block1 run (17 lines incl. `open pack 1 ... immediateContinue` -> `Start 500k fast`): all lines OK; open pack returned `cards=bp4,consumable3,bp2,bp2,bp3 | boostersLeft=0 | left=1 | screen=menu`; open-pack OK -> START OK gap **13 frames / 331 ms** (f309->f322) vs **29 frames / 515 ms** with only `opencontinue` + 3 profile calls (open pack wait/sync remain 3 frames).
  - Native long user plan (`#inputPacking` + realistic timings on, 78 lines, fresh profile): 54 log lines OK then line 55 `open pack` failed fast with `End Game pack screen is not open (finish a game first; current screen is shop)` (line 54's DAY returned to shop; baseline failed at the same line after the 15 s wait). Input packing worked in native: 10 packed timing entries in 3 groups (launcher sell + stage sell 3f/5f saved 2; `body buy el fuego!` + `stage 1 upgrade max` + `boost 1 buy slick spray` + `boost 1 copy -> boost 2` 7f/8f saved 1; `body upgrade max` + `stage 1 upgrade max` + `boost 1 copy -> boost 3` + `launcher buy slingshot max` 3f/5f saved 2) with expected shop results/cash. Open-pack OK -> START OK gaps **17f/385 ms** and **18f/359 ms** (START speed applied at +114-118 ms); no 15 s failure pause.
  - Native Vulkan overlay probe (default 3-line plan): 3 log lines OK, `ovMismatch` 0, final `Frame: 12` (overlay unchanged).
  - All test Edge/Ruffle/server processes closed; the user's existing launcher session (port 8790) was left running and healthy.

## TAS timer overlay frame-count fix in Steam-native mode (p40, 2026-12-20)

- Report: the TAS overlay no longer showed the right frame count when using the Steam-native version.
- Cause: p38's batched native events carry their own SWF frame (`screen`/`day`/`cut` -> `nativeNoteEventFrame`), which advanced `csStats.frame` ahead of the per-frame state POST, but (1) `nativeNoteEventFrame` did not update `nativeLastFrameSeen` or refresh `updateTasOverlay`, and (2) `nativeApplyState` accepted any `f !== nativeLastFrameSeen`, so a stale/lower state POST after an event rolled `csStats.frame` (and the overlay `Frame: N`) backwards; event frames also left the DOM overlay stale until the next state frame arrived.
- Fix (`web/tas.js`; JS-only, no SWF rebuild):
  - `nativeNoteEventFrame(nf)` now sets `nativeLastFrameSeen = max(seen, n)` and calls `updateTasOverlay(performance.now())` immediately when `showTasOverlay` is checked.
  - `nativeApplyState` only advances on `f > nativeLastFrameSeen` (or initial `-1`), ignores stale lower state frames (without touching `csStats.frame`/overlay), and keeps a real SWF frame-counter reset path (`f <= 2 && nativeLastFrameSeen > 10` clears the cutscene record and accepts the reset).
  - Cache query `beta20261219p39` -> `beta20261219p40` in `web/index.html` (forces the control panel to load the fixed JS; SWF remains p39 `59,696,855` bytes SHA256 `E3AE3D7D9E73BB192978D1CE8559A2DF557FA1B7C190F61315CAF9DF42E6938F`); README.md/TECHNICAL.txt/STATUS.md updated.
- Verification:
  - `node --check web/tas.js` passed.
  - Native SSE simulation probe (`probe-native-overlay-sync.mjs`, fake state/event POSTs on a test server/headless Edge control panel, no native Ruffle needed): initial state frame 90 -> overlay 0; state cutscene at 100 / cut event at 100 -> anchor 100 overlay 0; cut end frame 102 -> `Frame: 2`; `screen` event with sf=105 -> `Frame: 5` immediately; stale state frame 103 ignored -> stays `Frame: 5`; state 106 -> `Frame: 6`; cut event at 110 -> `Frame: 10`; stale state 108 ignored -> stays `Frame: 10`; reset state 0 -> accepted.
  - Real native Vulkan probe (`probe-native-overlay.mjs`, fresh profile/temp config/saves): START/buy/END/DAY1 abort/body buy plan completed with overlay matching `csStats.frame - cutsceneAnchorFrame` at every sampled frame (final frame 186 anchor 135 -> `Frame: 51`), stale/event mismatches none at sample points.
- All test Edge/Ruffle/server processes from these probes were closed; the user's existing launcher session/process was left untouched.

## Input packing BuyBar sort-button optimization (p39, 2026-12-19)

- Requirement: use the stock BuyBar sort button as part of Input packing when clicking sort is actually faster than scrolling (e.g. an item whose `name` order row is in the visible top 6 while it needs scrolling in price order), only when total frames are lower.
- Implementation (`web/tas.js`, `web/index.html`, `tools/keyboard-menus/src/gui/MainMenu.as`):
  - `recomputeScrollTable()` builds unlocked orders for all three stock SortButton modes: `price` (SWF unlocked list), `name` (`shopNameCompare` over unlocked catalog entries, registry-index tie), and `magic` (registry/index order; validated 92 visible entries against Registry.as). `shopItemScrollPlanForMode` gives row/visible (rows 1-6 = 0 scroll) / scrollFrames; price uses existing overrides/autoScroll, name/magic use their unlocked row (`requiresScroll=false` still forces no scroll; scrollFrames is duration if still scrolling).
  - `buildShopSortPlans(lines,startIndex,initialMode)` runs a 3-state DP over buy/swap-selection hosts (`shopSelectionTargetForLine`; locked items skipped) minimizing `sortClicks + scrollFrames`; ties minimize clicks (a 1-click tie vs 1 scroll frame stays scrolling). Chosen mode persists across non-shop lines/days, resets to `price` at a mid-plan START, and the remaining plan rebuilds after each successful `OPEN PACK` (unlock changes shift name/magic rows). `realisticShopCommandPlan(cmd,sortPlan)` inserts `sort button click (from -> to)` steps between slot/ctrl+slot click and item/replacement click, sets `normalFrames` to the old price-order baseline; `shopPackingBaseInfo`/`buildInputPackingSchedule` carry both optimized host frames and old baseline frames for packed/END accounting.
  - `runPlannerLines` starts sort planning only when Input packing + Realistic timings are on; it reads the starting sort mode from `TAS_shop("state")` in browser (sync EI) or cached `nativeState.sort` in native (SWF state POST, no extra HTTP round-trip; old SWF fallback does one state call). Missing `sort` field disables sorting safely. `plannerTimingRecordAction` adds child `input packing: sort option - ...` and `plannerTiming()` entries include `inputPackingSort:{kind,itemId,itemName,itemType,from,to,mode,clicks,row,visible,needsScroll,scrollFrames,baselineScrollFrames,frames,baselineFrames,sortSteps}`.
  - `MainMenu.tasShopCommand` state/screen response appends `|sort=<ProfileState.instance.shopSortMethod>`; `tasNativeBuildState` also emits `sort=<shopSortMethod>` in the native state POST. The planner never mutates `shopSortMethod` (simulation/timing only, same as scroll simulation).
  - El Fuego! note: with all bodies unlocked it is price row 17, name row 7 (still needs scroll), magic row 23; locking at least one earlier unlockable body (`Beer Keg`, `Big B.I.R.D.`, `Capt. Supporter`, `Dodo`) moves it into the top 6 (row 3 with only El Fuego unlocked). With default `Scroll frames=1` a lone sort click tying 1 scroll frame is not used; it wins with `Scroll frames` >1, an active starting sort mode, or amortization over later selections.
  - Rebuilt SWF **`swf/LtF3_tas_beta.swf` 59,696,855 bytes, SHA256 `E3AE3D7D9E73BB192978D1CE8559A2DF557FA1B7C190F61315CAF9DF42E6938F`**; cache query `beta20261219p38` -> `beta20261219p39` in `web/index.html`; tooltip and Shop Scroll Table description updated.
- Verification:
  - `node --check web/tas.js` passed. Unit tests (prepared `sort-packing-proposal/unit-test.js` against applied `web/tas.js`): 16/16 passed (catalog orders/El Fuego rows 17/7/23, default single-buy tie no sort, scrollFrames 3 name sort 3f vs 5f, name row 7 still scrolls, two-buy amortization, active-name 0-click, swap steps, magic 2-click only beats 3 scroll frames, requiresScroll false/true, mid-plan START reset, locked skip, packed host/normalFrames preservation, old packing unchanged).
  - Headless Edge + local server (fresh profile, final p39 SWF): `TAS_shop state` returned `ok|screen=menu|...|sort=price` before and `ok|screen=shop|...|sort=price` after. Plan `Start 200k fast` / `Boost 1 buy pressurized gas` / `stage 1 buy balloon max` / `END` / `DAY1 abortAfter 22` / `Body buy Ejector Seat` with Input packing on and `ltf3_tas_scroll_overrides_v1={"ejector":{"requiresScroll":true,"scrollFrames":3}}` completed all lines (cash day1 $10 -> $550, Ejector buy $160 cash $390). Ejector timing entry: 3 frames, children `simulated input: slot click -> sort button click (price -> name) -> item click` and `input packing: sort option - sort button click 1x (price -> name); Ejector Seat row 6 (visible), 0 scroll frames vs 3 in price order (2 frames saved)`; `inputPackingSort` fields `{from:"price",to:"name",clicks:1,row:6,visible:true,scrollFrames:0,baselineScrollFrames:3,frames:3,baselineFrames:5}`; earlier lines unchanged (gas 2f, balloon max 2f, END 1f overlap, DAY1 37f).
- Docs updated: README.md, STATUS.md, COMMANDS.txt, TECHNICAL.txt; cache query p39; browser rollback archive untouched.

## Follow-up: reduce native handoff frames toward browser parity (p38, 2026-12-19)

- Question after p37: can the native handoff frames be reduced to exactly match the browser TAS? Planner Action Timing still showed native above the browser on handoffs (END entries 5-16 frames vs browser 2; DAY3 4-6 vs 0; occasional shop +1; START +2-3; total 128-142 frames vs 113 baseline on the user's plan), which explains a remaining ~0.3-0.4 s at 60 fps.
- Why exact parity is harder in native: the browser TAS calls `player.ruffle().callExternalInterface(...)` and dispatches DOM key events synchronously in the same JS/SWF frame (zero-frame shop/state calls, Ruffle pumps Enter at the next frame), while native commands/results/state/events travel over the HTTP+SSE bridge. Every awaited round-trip or event adds >=1 SWF frame and jitter; stock `ruffle_desktop.exe` has no synchronous in-process call path to the page.
- Optimizations implemented (p38; browser code paths kept guarded/unchanged):
  - **SWF native hooks** (`tools/keyboard-menus/src/gui/MainMenu.as`): (1) `TAS_nativeStartMenu` frame-synced START macro (Play/slot/mode/[goal] keys dispatched from `tasNativeFrameTick` every stepFrames=2 frames, no per-key round-trips); (2) native auto-Enter: an Enter tap on the shop screen arms `_tasNativeAutoEnter`, and `tasNativePushEvents` dispatches Enter on the first ProgressScreen frame (shop -> progress -> game completes inside the SWF without a JS progress->game round-trip); (3) `TAS_nativeBeginDayEnter` combines next-DAY `tasDayCommand("begin")` + shop Ready/Enter tap in one command; (4) `tasNativeOnGuiTick` registered on `Main.guiTickSignal` after `tasDayTick` (same post-day tick point as browser `tasNotifyEvents`) pushing screen/day/cut events with the actual frame where the change happened, plus fallback push in `tasNativeFrameTick`; (5) screen events now carry mode, SWF frame, cash, day; day events carry SWF frame; new `cut~<active>~<frame>` event pushes cutscene edges reliably (state POSTs can coalesce while a request is in flight and drop a 1-frame cutscene state); (6) `tasDayTick` auto-accepts the generic `emptyLauncher`+`none` template with the equipped launcher (native pre-arm no longer needs a shop-slot lookup); (7) event POSTs are batched (queued lines joined with `\n`) and no longer serialized behind one in-flight event, so progress/game/day/cut events are not blocked for frames; (8) native state adds `cash` and `day`.
  - **Server** (`server.js`): `/api/native/event` splits a POST body on newlines and emits each line as an SSE `event` (single-line bodies unchanged); `NATIVE_NUM_KEYS` adds `cash`, `day`.
  - **Native JS planner** (`web/tas.js`, native-mode branches only): START uses `TAS_nativeStartMenu`; `plannerPrepareEndNextDay` skips the `TAS_shop slot launcher` lookup and calls `TAS_nativeBeginDayEnter`, returning `enterSent`; `plannerEndCommand` native branch trusts the pushed screen event (mode/frame included), waits for the game screen event (no `TAS_shop state` calls, no JS progress Enter) and handles `firstEnterDone`; the END branch/overlap path does not double-press Enter when prep already sent it; realistic shop lines in native send the stock `TAS_shop` transaction immediately and overlap its round-trip with the simulated click-frame wait (keeping the exact `lineStartFrame + lineFrames` target frame); DAY lines use the cached pushed screen/native `cash`/`day` and, when pre-armed, the pushed `TAS_day` event state instead of `TAS_day state` round-trips; after a non-final DAY, `waitForDayReturnToShop` native branch resolves directly from the pushed shop screen event (cash/day/mode/frame included) and the post-return `TAS_day state` call is skipped (uses cached complete day event fields or `r.dayFields`). `nativeNoteEventFrame` adopts event SWF frames monotonically before handlers run; `nativeApplyCutsceneFlag` handles the new `cut` event (state cutscene flag remains the backup); START watchers also accept `gamesChanged && isStory && tasSwfScreen === 'shop'` as a fallback (prevents a hang if a 1-frame cutscene state is ever missed).
  - Rebuilt SWF **`swf/LtF3_tas_beta.swf` 59,696,566 bytes, SHA256 `7D43D3DD448124CC06B471C76B151D99B7396FD4B81997AA76D4B7B7BF9059B6`**; cache query `beta20261219p37` -> `beta20261219p38` in `web/index.html`.
- Verification (Vulkan native Ruffle + visible Edge control panel, `-PoriginalBalance=1`, exact 14-entry user plan):
  - Native p38 runs completed all 13 non-START log lines with identical shop/DAY results/cash (no poll errors, cutscene `seen=1 skipped=1 firstFrameSkips=1`, 1-frame skip). Entry frame counts (p38f/p38g) vs browser baseline (browser-11): START **19** vs 18; buy gas 2/2; balloon max 2/2; END **2,1,2** / **3,2,1** vs 2,2,2; DAY1 37/37/37; sell 2/2; swap 3/3; DAY2 37/37/37; El Fuego 3/3; upgrade max 1/1; slingshot max 2/2; DAY3 **1** vs 0. Total START->last entry end: **114 / 115 frames** (p38f/p38g) vs 113 browser baseline, down from 128-142 before p38; wall total 3.77 s (timeline-instrumented) / 2.70 s clean (p37 runs 3.06-3.56 s; pre-fix 6.66 s). p38e timeline showed event `sf` now equals the JS frame at delivery for every screen/day/cut event after event batching (e.g., shop-return event sf=170 at frame 170, progress/game sf=133 at frame 133).
  - Browser smoke with the p38 SWF (no `native=1`, headless Edge harness): all 13 log entries completed on `wgpu-webgl`, `native=false`, 0 JS exceptions. `node --check server.js` and `node --check web/tas.js` pass. Test native Ruffle/Edge/server processes on test ports were cleaned up; the user's existing launcher session was left untouched.
- Can it be **exactly** the browser at every entry? Not guaranteed with an asynchronous bridge: p38 removes the systematic multi-frame handoff overhead (END now 1-3 frames with auto-Enter possibly doing progress->game in the same frame, DAY3 1 vs 0, START 19 vs 18, all shop lines exact), but command/result/event delivery can still land one frame earlier/later, so individual handoffs jitter by ~1 frame and the total was +1/+2 frames across two runs. Literal frame-for-frame equality would require a synchronous in-process call channel inside native Ruffle (a Ruffle fork/plugin), or moving the entire planner's frame schedule into the SWF; for now the residual is ~1-2 frames total on this plan rather than a systematic 15+ frame gap.
- Docs updated: README.md, STATUS.md, COMMANDS.txt, TECHNICAL.txt; cache query p38; p33 browser rollback archive untouched.

## Follow-up: native bridge latency / "~0.4 s slower than old Ruffle web bridge" (p37, 2026-12-19)

- Report: a full 14-entry Story plan (`Start 200k fast` / `Boost 1 buy pressurized gas` / `stage 1 buy balloon max` / `END` / `DAY 1` with pilot boost+abort 22 / `Boost 1 sell` / `Stage 1 sell -> sonic burst` / `END` / `DAY 2` with boost tap 20 + abort 21 / `Body Buy El Fuego` / `Stage 1 upgrade max` / `Launcher buy slingshot max` / `END` / `DAY 3` slingshot click) feels ~0.4 s slower in the Steam-native port than with the old Ruffle web bridge; menus were suspected.
- Diagnosis: harness/key-delivery latency in native mode, not a game-version difference. The native SWF's p34-p36 20 ms command poll meant each command waited for the next poll plus HTTP+SSE result round-trips (~50-80 ms per key down/up), the START menu macro awaited separate `TAS_key` down and up commands, native END/Ready Enter was sent as two fire-and-forget `TAS_key` commands, and `waitMenuStep` added a fixed 40 ms native settle after every menu step. A pre-fix native Vulkan run of the user's plan took 6659.8 ms START->last entry end (START action 2846.2 ms / 164 frames, DAY1 996.4 ms / 37f, DAY2 835.7 ms / 35f, END handoffs 410.1 / 237.6 / 431.2 ms at 17/18/20 frames; first-cutscene->end 3967.2 ms). The old browser bridge dispatches key down+up synchronously from JS with no HTTP round-trip, so native had a few hundred ms of extra per-key/per-handoff overhead concentrated in the menu-heavy START/END entries.
- Fix (p37; SWF + server + JS; browser paths unchanged):
  - `server.js`: `/api/native/poll?cid=<cid>&wait=<ms>` long-poll. `nativePollWaiters` holds the GET open (wait clamped to 0-2500 ms); `/api/tas/cmd` calls `nativeWakePollers(cid)` to answer the matching waiter immediately with the queued `reqId~name~arg...` lines; no-wait requests still get an immediate response (older-SWF compatible). Removed the per-request drain duplicate into `nativeDrainCommands`/`nativeRespondPoll` helpers.
  - `tools/keyboard-menus/src/gui/MainMenu.as`: native SWF long-polls `/api/native/poll?...&wait=750`, starts the next poll immediately when a response completes (and calls `tasNativePostState(false)` as before), with the `flash.utils.Timer` at 500 ms only as fallback/retry. Added `TAS_keyTap <keyCode>` native command that dispatches `KEY_DOWN` then `KEY_UP` in one command (`ok|key=<kc>|tap=1`, or the `err|` result).
  - `web/tas.js`: `nativeTapKey` awaits one `TAS_keyTap` round-trip instead of two `TAS_key` round-trips; `plannerPressEnterKey` (END/Ready) uses `nativeTapKey` in native mode; removed the `if (nativeMode) await setTimeout(40)` settle from `waitMenuStep`. Browser key dispatch/waits are untouched.
  - Rebuilt SWF **`swf/LtF3_tas_beta.swf` 59,694,306 bytes, SHA256 `AE9242C49777CC6A33F1FFAE91D28F651AD5BF72180B6653147D18D9200F7923`** (previous p34-p36 SWF was 59,694,053 bytes / `022B5277...F93CA`). Browser cache query `beta20261219p36` -> `beta20261219p37` in `web/index.html`.
- Verification:
  - Native Vulkan runs of the exact user plan with a visible Edge control panel (`-PoriginalBalance=1`, fresh profile): three post-long-poll runs (the first on the long-poll-only build, the latter two on the final p37 SWF with `TAS_keyTap`) completed all 13 non-START log entries with identical shop/DAY results (day 1 cash $360, day 2 $7033, etc.) in **3303.0 / 3560.5 / 3058.9 ms** total START->last entry end (2957.1 / 3207.8 / 2713.7 ms from first cutscene frame). START action dropped from 2846.2 ms / 164 frames to 459.5-525.9 ms / 20-21 frames; END handoffs 70.5-316.0 ms at 5-16 frames; DAY1/DAY2 37 frames each; DAY3 4-6 frames, 79-144 ms. 0 poll errors; cutscene `seen=1 skipped=1 firstFrameSkips=1` (1-frame duration in the later runs); `resultsPosted` ~126 over 258-269 frames. Native Ruffle, test server and test Edge processes were closed after runs; the user's existing launcher session (port 8790, cid `native8df5e335...`) was left alone.
  - Browser compatibility: with the p37 SWF and no `native=1`, a headless Edge smoke run completed the same plan end-to-end on `wgpu-webgl` ("connected (SWF)", 13 log entries, 0 JS exceptions). The occluded/headless browser harness is rAF-throttled (~2-5 fps; 22-40 s wall) so it is not a valid wall-clock baseline; the pre-p37 browser run with the long-poll build also completed, confirming the SWF/server changes are backward compatible.
  - `node --check server.js` and `node --check web/tas.js` pass.
- Docs updated: README.md, STATUS.md, COMMANDS.txt, TECHNICAL.txt; cache query p37; old p33 browser rollback archive left untouched.
- Note: a hidden/headless Edge native control-panel page can still hang at START because it can miss the 1-2 frame cutscene state; with the control panel visible (normal desktop use) the plan runs normally.

Last updated: 2026-12-20 (p47 relay Save & Exit fast transition + cumulative relay timing, p45 pack selection pre-arm + configurable overlay stop-after-N space entries, p40 overlay frame-count fix, p41 open pack/START pause reduction + native Input packing verification; merged with the Steam 1.3.0 port / System 2 clean-path commits; continued from the Barron session `ses_d9a1488e4ffe16wvda94AQPZPQ`
via the paired OpenCode server at `192.168.4.24:4096`; project files synced through
the private GitHub repo `azurepenquin74-ctrl/default-project`; 2026-12-19 later: Steam-native TAS port on `feature/native-render-options` with browser p33 archived for rollback).

## Fix: planner lines after a winning DAY / `open pack` + mid-plan `start` + offline consumable pack cards (2026-12-19)

- Reported symptom: a planner like `Start 200k fast ... END / DAY ... / open pack 1 {... "immediateContinue":true} / start 500k fast / ...` had problems following `open pack`. Four independent issues were found and fixed:
  1. **Winning DAY stopped the planner before `open pack`** (`waitForDayReturnToShop` in `web/tas.js`): reaching space (`screen=space`, SpaceStage) immediately returned `{ok:false, reachedSpace:true, msg:'DAY reached space ... following planner lines were not run'}`. A Story-mode win is exactly the game-ending DAY that `open pack` follows. Now `screen=space` marks `reachedSpace` for the timeout diagnostic and keeps waiting; the event-driven wait ignores `space` (no infinite immediate retry; only `screen==='space'` is treated as space, not the permanent `spaceEntryRecord.seen` flag) and waits through `SpaceStage` -> ending/credits cutscenes -> End Game screen. `tryVerify` also retries up to 1 s when `screen=endgame` arrives just before `TAS_pack` reports `active=1`; it returns `{screen:'endgame', endgame:true}` once the pack screen is live. The DAY timing record still shows `[reached space]` via `plannerTimingMarkDayReachedSpace`.
  2. **Mid-plan `start ...` lines were not executed** (`runPlannerLines` had no START branch, so after `open pack` the next line fell through to "command not implemented in beta yet"). Added the shared `plannerRunStartWatcher(startLine, startCfg, opts)` (same SWF menu macro + cutscene/start watcher as the leading START, returning a result instead of recursing) and a mid-plan START branch in `runPlannerLines` that resets per-run RNG/space/timing state (`plannerResetForNewStart`), runs the watcher, records the START timing entry, and continues with the remaining lines. The watcher intentionally does not use the `totalDays`-changed fallback for Story start detection (the save-slot cleanup heartbeat can change `totalDays` right after the menu macro and previously resolved START before the intro cutscene/shop loaded); Story starts complete via the intro cutscene / `totalGamesStarted` signals.
  3. **Occupied save slot prompted "Overwrite?"**: `NewGameSlotSelect` always shows a mouse-only QuestionBox for a non-empty slot, so a mid-plan START reusing slot 1 (or a leading START on an existing save) left the keyboard macro stuck. Both leading START (in `plannerRun`) and mid-plan START now clear the target save slot first via `attemptBatchDeleteSlotAndWaitMenu(slot)` (`TAS_saves("delete", slot)` + menu wait + 2-frame settle; same step Attempt Batch already did) so the stock menu macro launches a fresh save.
  4. **Offline consumable/RP pack card broke `open pack`** (`EndGameScreen.as` + `web/tas.js`): a random pack containing e.g. `consumable4` reaches `generateCards` -> `applyServerSideEffects`, which tries the stock LBG server redemption. Offline (no LBG server) the fetch fails and a `TypeError #1009` is thrown/logged (`Error dispatching event "enterFrame"`), aborting before `_tasFinalArmed=true`; `TAS_pack state` then stays `active=1 phase=dealing cardsGenerated=5 finalArmed=0` and `TAS_pack continue` returns `Cards are still dealing` forever (the earlier 3.6 s retry was not enough because the card tweens never complete). In `EndGameScreen.generateCards`, TAS-automated opens (`_tasAutoOpening`, set by `tasOpenSlot`) now skip `applyServerSideEffects(false)` and call `reEnableLeavingScreen()` instead; non-TAS stock opens keep the stock call (wrapped in try/catch fallback). Card stat/unlock/BP effects are applied before this point; only the server redemption of consumables/Sardines is skipped in TAS automation. `runPackOpenCommand` immediateContinue also now waits for `cardsGenerated>0 && finalArmed=1` (via `TAS_pack state`) before calling `TAS_pack continue`, retrying while temporarily disabled/still dealing (15 s), instead of breaking on `phase=dealing`.
  5. **Stale bridge state from `/data`** (`server.js`): the patched SWF's Steam fallback POSTs the literal body `1` to `/data`, which `/api/tas/state` stored under the default cid; a fresh page's new cid then received that `1` via the default-state fallback and thought it was already `connected (HTTP)` before its SWF booted (`Piloting applied` status, unknown-interface calls). The fallback now only relays a state object (`typeof state === 'object'`), not primitive values.
- Rebuilt SWF (includes concurrent native-hook changes in `MainMenu.as`/`PatchFrameBridge.java` + the EndGameScreen offline fix): `swf/LtF3_tas_beta.swf` **59,694,053 bytes**, SHA256 `022B52778268F47EC3287E8718D01342D82FE7EDA0EDBF2FE12A4812602F93CA`.
- Verification (headless Edge with hardware WebGL on local server port 8789, fresh profiles, new SWF, `node --check web/tas.js`):
  - Teleport-assisted fast plan (`Start 200k fast` / `END` / winning DAY, `abort.after=5000`, `open pack 1 {"forceEnabled":false,...,"immediateContinue":true}`, `start 500k fast`, `launcher buy slingshot`, `stage 1 buy balloon max`, `END`, `DAY slingshot click hold=50 abort=30`): `OPEN PACK 1 OK: Pack 1 | cards=bp2,bp1,bp5,bp3,bp2 | forced=no | boostersLeft=0 | left=1 | immediateContinue=1 | screen=menu`; `START OK: 500k slot1 fast (game started)`; slingshot/balloon buys OK; END + DAY OK; planner log had no failures after the fix.
  - Forced consumable pack (`open pack 1 {"forceEnabled":true,"forcePack":1,"cardCount":5,"forcedCards":["consumable4","bp1","bp2","bp3","bp4"]}`): before the SWF fix consistently failed with `TypeError #1009` and `Timed out waiting for pack cards to finish dealing (phase=dealing, ... finalArmed=0)`; after the fix `OPEN PACK 1 OK: Pack 1 | cards=consumable4,bp1,bp2,bp3,bp4 | forced=applied | boostersLeft=0 | left=1 | immediateContinue=1 | screen=menu`, then mid-plan `start 500k fast` and the following shop/DAY lines all OK, no Ruffle error.
  - Exact first-block flow from the reported planner (real 200k flight with three DAYs, no teleport) reaches space at ~200,199 ft; `waitForDayReturnToShop` now continues through SpaceStage/ending to End Game instead of failing at space (teleport-assisted tests cover the same transition in <10 s). Full multi-block plan (500k/1M/4M) not run end-to-end; the same open-pack/START mechanism is used for each block.
- Docs updated: README.md, STATUS.md, COMMANDS.txt, TECHNICAL.txt, web/index.html notes where applicable.

## Steam-native TAS port + browser p33 rollback archive (2026-12-19, feature/native-render-options)

- Request: port TAS features over to a Steam-based/native version of the game (Steam's native wgpu Vulkan/DirectX 12 rendering rather than Edge/browser translation), and make sure the current browser version is archived so it can be rolled back if necessary.
- Rollback archive (created BEFORE native edits):
  - Git commit `b5983b8` on `feature/native-render-options`, annotated tag **`archive/browser-tas-beta20261219p33`**. Contains the complete merged browser p33 state: 1.3.1 support, DIY full-power RNG, realistic clean-path RNG, planner autocomplete/autocorrect p31, top-row Performance controls, right-sidebar Rendering & FPS Options, browser desktop launcher `LTF3TASLauncher.exe` (24,064 bytes), and the previous SWF (59,673,126 bytes, SHA256 `1E30A54C8A126D6B1C2B6B9066C80777B43607DD25205DD3CFB6ED26CD58436A`).
  - Source snapshot zip **`C:\Users\Barron\Documents\Default Project\archives\ltf3-tas-beta-browser-p33-20261219.zip`** (216.0 MB, 289 entries, SHA256 `354eae50c4a59bf4ca313b6da0292d3c0f47fa3be632428531415e39e91c5102`, sidecar `.sha256.txt`), generated from the Git tag via `git archive` (not from the later working tree) and verified: index refs `beta20261219p33`, archived `tas.js` has no `nativeModeMeta`, archived `server.js` has no `/api/native/events`, `LTF3TASLauncher.exe` 24,064 bytes, `LtF3_tas_beta.swf` 59,673,126 bytes. Roll back with `git checkout archive/browser-tas-beta20261219p33 -- ltf3-tas-beta` or extract the zip.
- What was implemented for the Steam-native port:
  - **Native launcher `launcher/LTF3TASSteam.exe`** (33,792 bytes; source `launcher/Ltf3TasSteamLauncher.cs`, build `launcher/build-steam-launcher.ps1` via .NET Framework csc.exe `/target:winexe` WinForms, references System/System.Windows.Forms/System.Drawing): starts/reuses a native-capable local Node TAS server (health must contain `"native":true` and `/` must contain `Learn to Fly 3 TAS`; occupied non-native ports are skipped up to +20, server started via generated hidden `Logs\start-server-<port>.cmd` with output in `Logs\server-<port>.log`), then launches the installed **Steam native Ruffle fork** `<Steam common>\Learn to Fly 3\ruffle\ruffle_desktop.exe` on `swf\LtF3_tas_beta.swf` with `-Pnative=1 -Pcid=<cid> -Pbridge=http://127.0.0.1:<port>`. Generated hidden `Run\launch-<cid>.cmd` sets `LTF3_NAPE_DLL`, `LTF3_WINDOW_TITLE`, `RUST_LOG`, optional `LTF3_FORCE_SOFTWARE=1`, and redirects Ruffle stdout/stderr to `Logs\native-<profile>.log`; both Ruffle and server cmd wrappers are launched with ShellExecute=true so they never hold the launcher's stdout pipe. Edge is opened only as a control panel `--app=<...?native=1&nativeCid=<cid>&gfx=steam_<backend>>` with user-data-dir `SteamNative\EdgeProfiles\steam-control-<profile>`.
  - **Native rendering profiles** (real Steam Ruffle wgpu backends, not Edge/ANGLE translation): `vulkan` (`--graphics vulkan`, gfx=steam_vulkan), `dx12` (`--graphics dx12`, gfx=steam_dx12), `gl` (`--graphics gl`, gfx=steam_gl), `default` (`--graphics default`, gfx=steam_default; picks Vulkan on this PC), `dx12_warp` (`--graphics dx12` + `LTF3_FORCE_SOFTWARE=1`, gfx=steam_dx12_warp; Microsoft Basic Render Driver CPU, very slow). GPU preference maps to `--power high|low`; optional original balance adds `-PoriginalBalance=1`. CLI: `LTF3TASSteam.exe --profile=<id> [--power=auto|high|low] [--port=8788] [--no-ui] [--original-balance] [--steam-dir=<Learn to Fly 3 folder>]`. Native TAS saves/config are isolated per profile under `%LOCALAPPDATA%\LTF3TAS\SteamNative\Saves\<profile>` / `Config\<profile>`; last session cid/port/url/PID/log is in `SteamNative\last-session.txt`.
  - **Native SWF HTTP bridge** (`MainMenu.as` + `tools/PatchFrameBridge.java` + rebuilt SWF): `MainMenu.added()` calls `tasNativeStartFromParams(loaderInfo.parameters)`; only `-Pnative=1` enables it (browser SWF has `_tasNativeEnabled=false`, hook returns immediately). A 20 ms `flash.utils.Timer` polls `GET /api/native/poll?cid=` (plain `reqId~name~arg...` encoded lines drained from `/api/tas/cmd`), dispatches commands (`TAS_shop`, `TAS_day`, `TAS_rng`, `TAS_profile`, `TAS_pack`, `TAS_space`, `TAS_saves`, `TAS_cutsceneFinish`, `TAS_obstacles` to the same handlers; native `TAS_pause`/`TAS_resume`/`TAS_play` -> Main.instance.pauseGame/resumeGame; `TAS_applyFastSettings`; `TAS_nativeOptions [autoSkip,fast,fixedDelta]`; `TAS_key`/`TAS_keyDown`/`TAS_keyUp` -> stage KeyboardEvent dispatch; `TAS_nativePing`), and POSTs raw results to `/api/native/result?cid=&reqId=` plus URL-encoded state to `/api/native/state?cid=`. `MainMenu.tasNativeFrameTick(!speedChangeAllowed, _deltaTurboMult)` (called unconditionally from `Main.enterFrameTick` before the EI block) increments native frame/rawTicks, dispatches `Input.esc.signalCommandDown` once on the cutscene edge when native autoSkip is on, calls `Cutscene.tasRunPendingFinish()` on the cutscene end edge, detects screen/day changes and queues `screen`/`day` events, and reapplies fast settings after screen changes; `MainMenu.tasNativeFixedDelta()` (called from `DeltaTimer.tickTimer`) returns the configured fixed delta. `tasNoteSpaceEntry` native branch records `_tasSpaceFrame = _tasNativeFrame` and queues a `space` event. `tasNative*` method multinames use the unnamed public namespace (fixed Error #1069 from first package-namespace attempt).
  - **Server native endpoints** (`server.js`): `/api/health` now `{ok:true,native:true,node:...}`; `nativeSessions` Map per cid with SSE clients; `/api/native/poll` drains the cid command queue into encoded lines; `/api/native/state` parses typed state and broadcasts SSE `state`; `/api/native/result` broadcasts SSE `result`; `/api/native/event` broadcasts SSE `event`; `/api/native/events` is the SSE stream (hello + current state, keepalive, cleanup).
  - **Web TAS native mode** (`web/tas.js`, cache query bumped `beta20261219p33` -> `beta20261219p35` in `web/index.html`): URL `native=1&nativeCid=<cid>` sets `nativeMode`/`tasCid`; `bridgeMode='native'`; `nativeConnect()` opens EventSource, `nativeCall(name,...args)` resolves request/response via SSE result; `tasShopCall`/`tasDayCall`/`tasRngCall`/`tasProfileCall`/`tasPackCall`/`tasSpaceCall`/`tasSavesCall`/`tasCutsceneFinishCall`/`tasObstaclesCall` route to nativeCall; `callBridge`/`callBridgeAsync` route native pause/resume/play/step/applyFastSettings/setFixedDelta/nativeOptions (TAS_getState returns nativeState); `refreshBridgeState`/`syncBridgeFrame`/`readBridgeState` use nativeState; `nativeApplyState` updates frame/cutscene stats, waiters, events, lag stats, UI and connects (`Native Steam Ruffle connected: ...`), sends options and applies profile setup; native events call the existing `tasSwfScreenEvent`/`tasSwfDayEvent` or shared `tasRecordSpaceEntry`; `loadSwf()` is disabled in native mode; `rendererInfo()` adds `nativeSteam`; API adds `isNativeMode`, `nativeCall`, `nativeConnect`, `nativeSyncOptions`, `getNativeState`, `debugBridge`; `renderRenderingUi` shows native mode/backend and notes browser Rendering & FPS Options are browser-only.
  - **Planner/key fixes for native**: native mode accepted in `plannerRun` and `plannerRunStartWatcher` START watcher path; `tapKey` is async and awaits `nativeTapKey` (TAS_key down+up roundtrips) before `waitMenuStep` (2 fast frames + 40 ms native settle; 48 frames when not fast); `tapGameSpeedKey` async and awaited by `applyStartSpeed`. `waitForTitleReady` bypasses the hidden-tab wait in native mode and subscribes to frame/cutscene/heartbeat events instead of visibility-only events, fixing a hang when the Edge control-panel page is hidden. These fixed initial DX12/GL key races and native title-wait.
- Verification:
  - **Rendering backend logs** (Steam Ruffle fork, RTX 3050): Vulkan `LTF3 adapter probe -> Vulkan: [0] NVIDIA GeForce RTX 3050 (DiscreteGpu, backend=vulkan, driver="NVIDIA", info="610.88")` + `Using graphics API vulkan`; DX12 adapter list includes NVIDIA RTX 3050 (backend=dx12) + Microsoft Basic Render Driver (Cpu), `Using graphics API dx12 on NVIDIA GeForce RTX 3050 (DiscreteGpu)`; OpenGL `Using graphics API gl on NVIDIA GeForce RTX 3050/PCIe/SSE2 (OpenGL 4.6.0 NVIDIA 610.88)`; default picks Vulkan; dx12 with `LTF3_FORCE_SOFTWARE=1` logs `Using graphics API dx12 on Microsoft Basic Render Driver (type: Cpu)`.
  - **Native planner smoke test** (`START 200k norm` / `Launcher buy coil` / `END` / `DAY {"launcher":"coil","mode":"click","angle":0}`) through real native Ruffle + headless Edge control panel: Vulkan, DirectX 12 and OpenGL all completed with `Launcher buy Coil OK (level 0, cost $10, cash $40)`, `END OK: left shop and started day (screen=game, mode=Story Mode)`, `DAY OK: launcher=coil mode=click clicks=1 offset=0 hold=1 gap=2 key=90` (all three backends; final nativeState screen=game, dayPhase=complete, totalGamesStarted=1; final frame counts 449 DX12 / 487 GL / 469 Vulkan), native cutscene totals seen=1 skipped=1 firstFrameSkips=1 (1-2 frames duration), `escapesSent=0` (SWF-side predictive dispatch). Initial nativeRuffle boot/connect ~8-14 s and state stream ~65 fps. All initial native state/roundtrip checks (`TAS_nativePing`, `TAS_shop`, `TAS_day`, `TAS_space`, `TAS_profile unlocked count=52`, `TAS_rng diyfull`, profile setup bonus/overlevels) passed.
  - **Launcher CLI/control panel**: `LTF3TASSteam.exe --profile=vulkan --no-ui --port=8794` exits 0 (no stdout pipe hold; `spawnSync` no ETIMEDOUT after ShellExecute hidden cmd detach), writes `last-session.txt`, starts server, logs native adapter and connects control panel (`connected (steam-native)`, `Native Steam Ruffle connected: Native Steam Ruffle - Vulkan (wgpu Vulkan)`; shop/space state ok). `--profile=dx12_warp` selected the CPU WARP adapter in the log but software SWF boot did not finish within a 30 s wait (stopped at Media Foundation decoder line; unverified for a full WARP run; expected very slow). GUI executable no-arg smoke stays alive >2.5 s (closed by harness).
  - **Browser regression** after SWF rebuild: normal page loads web Ruffle, `connected (SWF)`, `isNativeMode=false`, renderer `wgpu-webgl` (headless SwiftShader), shop/DIY/space state ok, no JS exceptions; `node --check web/tas.js` and `node --check server.js` pass.
  - **Current SWF (p37)** `swf/LtF3_tas_beta.swf` 59,694,306 bytes SHA256 `AE9242C49777CC6A33F1FFAE91D28F651AD5BF72180B6653147D18D9200F7923` (p37 rebuild adds native long-poll + `TAS_keyTap`; the p34-p36 SWF was 59,694,053 bytes SHA256 `022B52778268F47EC3287E8718D01342D82FE7EDA0EDBF2FE12A4812602F93CA`); `LTF3TASSteam.exe` 33,792 bytes. All test Edge/native Ruffle/Node server processes started for these tests were closed/killed (only our test PIDs/ports).
- Known limitations: native mode is a separate window, so browser canvas-only review/recording/Attempt Batch video features are unavailable; the browser Rendering & FPS Options controls do not affect the native window (choose backend in `LTF3TASSteam.exe`); software WARP native boot is very slow; native TAS saves/config are isolated per profile, not the normal Steam save profile; Edge ANGLE/Direct3D11on12 launcher remains the archived p33 path.

### Follow-up: auto-focus native game window on Run (p35, 2026-12-19)

- Request: pressing **Run** in the browser control panel should automatically bring the native game window to the front.
- Implementation (no SWF/AS3 change; SWF remains 59,694,053 bytes SHA256 `022B...93CA`; browser cache query bumped `beta20261219p34` -> `beta20261219p35`):
  - `launcher/Ltf3TasSteamLauncher.cs` / rebuilt `launcher/LTF3TASSteam.exe` (33,792 bytes): generated native launch title is now `Learn to Fly 3 TAS - Native <profile label> [<cid>]` (via `LTF3_WINDOW_TITLE`), and the same exe has an internal `--focus <cid>` / `--focus-cid <cid>` helper mode handled before GUI/launch. `FocusNativeWindow` enumerates visible top-level windows for the title containing `[<cid>]`, restores/foregrounds it using `AttachThreadInput` + Alt `keybd_event` + `ShowWindowAsync(SW_RESTORE)` + `BringWindowToTop` + `ShowWindow` + `SetForegroundWindow` + `SwitchToThisWindow`, waits 70 ms and checks `GetForegroundWindow() == target` (retry once if needed). Exit codes: 0 foreground confirmed, 2 window not found, 3 found but foreground not confirmed, 1 error; logs `Focus native window cid=<cid> result=<rc>` to `steam-launcher.log`.
  - `server.js`: new `POST /api/native/focus?cid=<cid>` sanitizes cid, checks `launcher\LTF3TASSteam.exe` exists, runs `execFile(helper, ['--focus', cid], {windowsHide:true, timeout:5000})`, and returns JSON `{ok, focused, code}` (+ `error` for non-zero codes).
  - `web/tas.js`: new `nativeFocusGame()` POSTs `/api/native/focus?cid=<tasCid>` (no-op outside native mode), called at the top of `plannerRun` (all Run paths, including TAS attempt) and `runAttemptBatch`; exposed as `window.tas.focusNativeGame()`.
- Verification:
  - `node --check web/tas.js` and `node --check server.js` passed; launcher rebuilt via `build-steam-launcher.ps1` (33,792 bytes).
  - Launcher CLI `--profile=vulkan --no-ui --port=8794` started a new session; generated `Run\launch-<cid>.cmd` contained `set "LTF3_WINDOW_TITLE=Learn to Fly 3 TAS - Native Vulkan (native Steam wgpu) [native8df5e2a96cf2b983326d7]"`; headless Edge control panel connected (`connected (steam-native)`).
  - `POST /api/native/focus?cid=<cid>` returned `{ok:true, focused:true, code:0}`. With a page fetch wrapper recording `/api/native/focus` calls, clicking `#btnPlannerRun` produced a focus request from the page; `steam-launcher.log` recorded `Focus native window cid=native8df5e2a96cf2b983326d7 result=0` at 18:48:44.944. Direct `window.tas.focusNativeGame()` also returned `{ok:true, focused:true, code:0}` (logged result=0 at 18:48:46.746). Test Edge, native Ruffle, server and wrapper processes were closed; no test-port/ruffle leftovers.
  - A previously open GUI launcher window (PID 21708, started 18:43 before this change) was left alone: its running exe file was renamed/moved to a temp old copy so the rebuilt exe could be written to `launcher\LTF3TASSteam.exe`. Close and reopen the launcher window to pick up the new focus-capable build (the old running window still uses the old in-memory exe).
- Docs updated: README.md, COMMANDS.txt, TECHNICAL.txt, STATUS.md; cache query p35.

### Follow-up: focus didn't trigger with a stale pre-focus server (p36, 2026-12-19)

- User report: pressing Run in the browser window did not appear to bring the game window to the front; maybe related to using the original balance patch.
- Diagnosis from the live running session/logs: original balance patch was unrelated (it only adds `-PoriginalBalance=1`; p35 launch scripts for originalBalance=True still had the `[<cid>]` title). The running control panel URL was on port 8789, whose Node server process had been started at 18:43:17 (before the focus endpoint existed). Its `/api/health` still returned `{ok:true,native:true}`, so the launcher reused it, but `POST http://127.0.0.1:8789/api/native/focus?cid=...` returned HTTP 404 (`/api/native/focus` missing from the old in-memory server code) and `steam-launcher.log` had no "Focus native window" entries for that session. Because the page's focus request failed on 404/non-JSON silently, nothing happened visibly.
- Fix (p36; no SWF/AS3 change, SWF remains 59,694,053 bytes SHA256 `022B...93CA`; cache query `beta20261219p35` -> `beta20261219p36`):
  - `server.js` `/api/health` now returns `{ok:true,native:true,focus:true,node:...}`.
  - `launcher/Ltf3TasSteamLauncher.cs` / rebuilt `launcher/LTF3TASSteam.exe` (33,792 bytes): `ServerReadyNative` now requires BOTH `"native":true` and `"focus":true` in health. A port occupied by an older pre-focus native server is treated as incompatible and skipped (up to +20 like non-native/occupied ports), so the launcher starts a fresh current server on the next free port and the control-panel URL uses that port.
  - `web/tas.js`: `nativeFocusGame()` now handles non-JSON/404 responses as `{ok:false,focused:false,code:404,error:"local TAS server is outdated (missing /api/native/focus); close this launcher/game and start the latest LTF3TASSteam.exe so it uses a fresh server port"}`, stores `window.__tasLastFocusResult`, and sets a visible `Native window focus failed: ...` status instead of failing silently.
- Verification (p36): with the older focus-less native server still listening on 8789 (health lacks focus, `/api/native/focus` 404), the rebuilt launcher CLI with `--profile=vulkan --no-ui --port=8789` skipped 8789, logged `serverMessage=started node server.js on port 8790`, wrote session `port=8790` / `url=http://127.0.0.1:8790/?native=1&nativeCid=native8df5e2b80c4faa5fda649&gfx=steam_vulkan`; headless Edge connected (`connected (steam-native)`), `POST /api/native/focus` returned `{ok:true,focused:true,code:0}`, clicking `#btnPlannerRun` triggered `/api/native/focus` from the page, and `steam-launcher.log` recorded `Focus native window cid=native8df5e2b80c4faa5fda649 result=0`. Test Edge/native Ruffle/server on 8790 were closed; the pre-existing 8789 server (not ours) was left untouched. `node --check web/tas.js` and `node --check server.js` passed.
- Next step for the user: close old native game/control-panel windows (especially any older launcher window), run the rebuilt `launcher\LTF3TASSteam.exe`, and use the newly opened control panel; it will automatically skip the stale server port and start a focus-capable one (e.g. 8790). Original balance patch can be left on/off as desired.

## Desktop native rendering launcher branch (2026-12-19, feature/native-render-options; browser/Edge p33, archived)

- Request: make a branch of the current program and work on a version that can use native graphics choices like Steam's Vulkan / DirectX 12 launch options; a separate executable is acceptable.
- Branch: created and checked out `feature/native-render-options` (based on the merged PC+laptop work).
- Implementation:
  - New `launcher/Ltf3TasLauncher.cs`, built to `launcher/LTF3TASLauncher.exe` (24,064 bytes) with `launcher/build-launcher.ps1` via .NET Framework `csc.exe` (`/target:winexe`, WinForms, no NuGet/deps).
  - WinForms launcher starts/reuses the local Node TAS server (`/api/health` + `/` "Learn to Fly 3 TAS" check; otherwise starts hidden `node server.js` with `PORT=<port>` and waits up to 12s), then opens Microsoft Edge in `--app=<URL>` mode with a dedicated per-profile `--user-data-dir` under `%LOCALAPPDATA%\LTF3TAS\EdgeProfiles\<profile>-<gpu>` and the selected native GPU flags. It appends `?gfx=<id>&renderer=<...>` so the page selects the intended Ruffle web renderer; CLI supports `--profile=`, `--gpu=auto|high|low`, `--port=`, `--debug-port=`, `--headless`, `--no-app`; logs to `%LOCALAPPDATA%\LTF3TAS\launcher.log`. GUI has backend dropdown, GPU preference, port, Launch/Close, status/description.
  - Profiles: `auto` (Edge default, renderer=wgpu-webgl), `vulkan` (`--use-angle=vulkan`, renderer=wgpu-webgl; native Vulkan via ANGLE), `dx12` (`--use-angle=d3d11on12`, renderer=wgpu-webgl; Direct3D 12 device via ANGLE D3D11on12 because web Ruffle's separate WebGPU renderer hangs on this SWF), `d3d11` (`--use-angle=d3d11`, renderer=wgpu-webgl), `d3d11on12` alias, `warp` (`--use-angle=d3d11-warp`, renderer=wgpu-webgl; DirectX 11 WARP software), `swiftshader_gl` (`--use-angle=swiftshader`, renderer=wgpu-webgl; SwiftShader software). GPU preference maps to `--force_high_performance_gpu` / `--force_low_power_gpu`.
  - Rejected/not offered: native desktop OpenGL (Edge/Chromium probes with `--use-angle=gl`, `--use-angle=opengl`, `--use-gl=desktop`, `--use-gl=angle --use-angle=gl --ignore-gpu-blocklist` fell back to ANGLE D3D11 or SwiftShader, never desktop OpenGL on this Windows build); browser WebGPU/Dawn with Ruffle `renderer=webgpu` (Ruffle starts with `Used renderer: webgpu` then main thread hangs during SWF boot in both headless and windowed Edge; `requestAdapter` under `--use-angle=vulkan` also returned null); SwiftShader WebGPU profile dropped for the same WebGPU Ruffle hang.
  - `web/tas.js`: added `TAS_GFX_PROFILES`/`tasGfxProfileId`/`tasGfxProfileLabel`, `probeBrowserGpuInfo()` (temporary WebGL2/WebGL canvas reads `WEBGL_debug_renderer_info` renderer/vendor then loses context; async `navigator.gpu.requestAdapter()` records adapter info/error), `#renderStatus` lines `desktop launch profile: ...` and `browser GPU: WebGL=... | WebGPU=...`, and `rendererInfo()` fields `launchProfile` + `browserGpu`. Cache query bumped `beta20261219p32` -> `beta20261219p33` in `web/index.html`; docs updated.
- Verification (this PC NVIDIA RTX 3050, Edge 140):
  - Edge flag probes: default/`--use-angle=d3d11` WebGL = ANGLE NVIDIA D3D11 hardware, WebGPU adapter nvidia/ampere hardware; `--use-angle=vulkan` WebGL = `ANGLE (NVIDIA, Vulkan 1.4.341 (NVIDIA NVIDIA GeForce RTX 3050 (0x00002507)), NVIDIA)`, WebGPU null; `--use-angle=d3d11on12` WebGL = `ANGLE (NVIDIA, NVIDIA GeForce RTX 3050 (0x00002507) Direct3D11on12 vs_5_0 ps_5_0, D3D11)`, hardware WebGPU; `--use-angle=d3d11-warp` WebGL = `ANGLE (Microsoft, Microsoft Basic Render Driver (0x0000008C) Direct3D11 ..., D3D11)`; `--use-angle=swiftshader` WebGL = SwiftShader driver; `--use-angle=gl`/`opengl`/`--use-gl=desktop` did not produce native OpenGL.
  - Launcher CLI matrix (`--headless --debug-port=9240`): `auto`, `vulkan`, `dx12`, `d3d11`, `warp`, `swiftshader_gl` each launched Edge, loaded page, connected bridge (`connected (SWF)`, SWF `LtF3_tas_beta.swf?v=1.3.1hook1...`), reported `usedRenderer=wgpu-webgl`, `options.backend=wgpu-webgl`, correct `launchProfile.id/label`, and expected `browserGpu.webglRenderer` string; no Ruffle errors. Windowed `--app` CLI test with `dx12` also connected bridge with `Direct3D11on12` WebGL renderer and `launchProfile.id=dx12`. Edge windows closed via CDP `Browser.close` after each test; launcher log confirmed launch args/PIDs.
  - `node --check web/tas.js` passed. Limitation: native OpenGL and Ruffle WebGPU profiles remain unavailable/hanging in Edge on this build; those are documented in launcher UI/README/COMMANDS/TECHNICAL.

## Merged PC + laptop project versions (2026-12-19)

- Request: merge the project versions from this PC and the laptop instance so all features added to both remain.
- Divergence found before merge: PC working tree had the uncommitted 1.3.1 port, The DIY full-power option, realistic natural clean-path RNG, top-row Performance controls (`#perfRenderScale`/`#perfRenderer`/`#preserveWebglBuffer`/`#perfStatus`), and p30/p31 planner work. `HEAD`/`origin/master` (`4fe4dfc`, p31) and the merged laptop branch had the right-sidebar **Rendering & FPS Options** panel (`#renderingOptionsPanel`, renderer/quality/live render size, console renderer log capture, `getRenderOptions`/`setRenderOptions`/`rendererInfo`) and planner autocomplete/autocorrect p31. The PC working tree already contained the p31 autocomplete code and rendering docs, but was missing the restored rendering panel markup/JS.
- Merge implementation (web-only; SWF/AS3 unchanged from the 59,673,126-byte SHA256 `1E30A54C...58436A` 1.3.1 build):
  - Added back `#renderingOptionsPanel` in `web/index.html` (after Timeline, before Planner Action Timing) with `#renderBackend`, `#renderQuality`, `#renderScalePct`, `#btnRenderScaleReset`, `#btnRenderApplyReload`, `#btnRenderDefaults`, `#renderStatus`; kept the top-row Performance controls and added `wgpu-webgl` to `#perfRenderer`.
  - Merged both feature sets in `web/tas.js` onto one persisted option state (`ltf3_tas_render_options_v1`, `{backend,quality,scalePct}`): restored `normalizeRenderOptions`, `loadRenderOptions`, `saveRenderOptions`, `readRenderOptionsFromUi`, `syncRenderOptionControls`, `renderRenderingUi`, `captureRuffleConsole`/`ruffleRenderInfo`, and the panel handlers; added legacy `ltf3_tas_perf_*` and URL query migration/override in `loadRenderOptions`; `saveRenderOptions` writes both unified and legacy perf keys. The top-row controls and right-sidebar panel now stay synchronized (`renderer` <-> `backend`, `scalePct` <-> `scalePct/100`).
  - Unified `applyPlayerRenderSize()` applies `scalePct` immediately: below 100% it renders a smaller canvas (`ruffle-player` 960*sx600*s) and CSS-transforms it back to the 960x600 display (e.g. 50% -> 480x300 canvas displayed 960x600), while above 100% it enlarges player/container up to 200% per the original panel; `applyPlayerRenderScale` remains a compatibility wrapper; `ensurePlayer`/`loadSwf` call the unified apply. `loadSwf` reads renderer/quality from the unified state and calls `applyPlayerRenderSize()` + `renderRenderingUi()` with the delayed status refresh. Kept opt-in `#preserveWebglBuffer` (`preserveDrawingBuffer` off by default) and the original `tasPerfOption` wmode/scaleMode handling.
  - Restored/added `window.tas.getRenderOptions()`, `setRenderOptions(patch,{reload})`, `rendererInfo()` alongside existing `getPerformanceSettings()`/`setRenderScale(0.25..1)` all using the shared state; panel and top-row handlers update both UI/statuses and the selected `#renderStatus`/`#perfStatus`.
  - Cache query bumped `beta20261219p31` -> `beta20261219p32`; README.md/COMMANDS.txt/TECHNICAL.txt/STATUS.md updated with the merged controls/behavior.
- Verification (headless Edge port 9227, fresh profile, local server 8788, rebuilt 1.3.1 SWF; no page errors, no duplicate HTML ids):
  - Initial state: bridge connected (`/swf/LtF3_tas_beta.swf?v=1.3.1hook1...`), `#renderingOptionsPanel` closed with summary `Rendering & FPS Options`, render options `{backend:'auto',quality:'auto',scalePct:100}`, top-row/panel controls matched, `#diyFullPowerRow`/`#cleanPathRow`/`#plannerGhostOverlay` present, `getPlannerCompletion`/`applyPlannerCompletion`/DIY/render APIs present, `TAS_rng diyfull state` returned `ok|fullPower=0|fpPhases=0|...`.
  - Panel `#renderScalePct` 50% -> `{scalePct:50}`, `#perfRenderScale` `0.5`, `ruffle-player` style `480x300` + `transform: scale(2)` + origin `left top`, container `960x600`, `rendererInfo()` canvas `480x300` display `960x600`, both status texts updated (`size=50%` / `render 50%`), localStorage `ltf3_tas_render_options_v1` `{"backend":"auto","quality":"auto","scalePct":50}` and `ltf3_tas_perf_renderScale=0.5`.
  - Top-row `#perfRenderScale` 25% -> `{scalePct:25}`, panel `#renderScalePct` `25`, player `240x150` + `transform: scale(4)`, statuses `size=25%`/`render 25%`.
  - Panel `#renderBackend` webgpu -> `{backend:'webgpu'}`, `#perfRenderer` `webgpu`, statuses updated; top-row `#perfRenderer` wgpu-webgl -> `{backend:'wgpu-webgl'}`, `#renderBackend` `wgpu-webgl`, statuses updated; `#renderQuality` low -> `{quality:'low'}`, statuses updated.
  - API `setRenderOptions({scalePct:75,backend:'auto',quality:'high'})` synced all controls (`perfRenderScale 0.75`, panel 75, backend auto, quality high) and returned options; API `setRenderScale(0.75)` returned `{ok:true,renderScale:0.75,applied:0.75}` and synced both; panel `#btnRenderDefaults` restored `{backend:'auto',quality:'auto',scalePct:100}`, player `960x600` no transform, status header `size=100% (960x600 target; canvas ...)`.
  - Reload test `setRenderOptions({backend:'auto',quality:'low',scalePct:50},{reload:true})`: bridge reconnected, `loadedConfig` reflected `quality=low`, actual renderer `wgpu-webgl`, canvas `480x300` displayed `960x600`, all controls/statuses synced (`#renderStatus` shows `selected ... quality=low ... size=50% ...`). A separate headless GPU `backend:'webgpu'` reload attempt did not return within 60s (Ruffle WebGPU initialization in this environment; unchanged by merge).
  - `node --check web/tas.js` passed; our headless Edge process on port 9227 was closed afterward.

## The DIY full-power RNG option (2026-12-19)

- Request: investigate whether The DIY stage could reasonably be at full power for a full day, and if so implement it as an option under Force RNG.
- Analysis: stock 1.3.1 `src.game.gameobjects.player.stage.TheDIY` (`tick` scales thrust/fuel by `_currentPhase`; `pickNewPhase` picks good/weak/bad with history-balanced weights `interpolate2(1,0.3,0,N/3,count)`). Good phase: power 0.95..1.05, duration `GOOD_DURATION=200 * random(0.5..1.1)` = 100..220 game frames; weak 0.25..0.6/24..80 frames; bad -0.8..-1/8..40 frames. No hard cap or forced alternation, so a full day of good phases is possible; natural probability for N consecutive good phases from phase 1 is `(1/3)*(3/23)^(N-1)` (first good 1/3, subsequent all-good pick while weak/bad counts are 0 is 0.3/2.3≈13.04%, rising toward 1/3 as counts balance): ~4.3% for 2 phases, ~7.4e-4 for 4 phases, negligible for 10+ phases. Force RNG makes it reachable via legal uniform draws.
- Implementation (SWF rebuilt + web):
  - `tools/keyboard-menus/src/game/gameobjects/player/stage/TheDIY.as` added from the stock 1.3.1 decompile; phase-type draw routed through `MainMenu.tasRandom("diy")` (native passthrough when unseeded). Full-power mode keeps stock weights and rejection-samples ordinary in-range `diy` stream values until `_loc6_ <= goodWeight` (up to 64 retries; `fpFallbacks` counted), then uses the normal good branch for stock power/duration draws. Counters `fpPhases/fpGood/fpWeak/fpBad/fpDraws/fpRejected/fpFallbacks/fpLogProb/fpProb/fpPowerMin/fpPowerMax/fpLastPower/fpLastDuration` tracked; no direct phase/power override, no impossible values. Default parameter values in this class changed from `NaN` to their intended defaults (30/150/300) for 64/300/300/300 so FFDec's importer compiles while preserving behavior (isNaN checks remain).
  - `tools/keyboard-menus/src/gui/MainMenu.as`: exposes `TAS_rng("diyfull","on"|"off"|"state")` (aliases diy/fullpower); `TAS_rng("off")` disables full power; `diy` added to default RNG state streams.
  - `web/index.html`: Day Planner panel row `#diyFullPowerRow` with `#diyFullPowerEnabled`, `#diyFullPowerDay`, `#diyFullPowerStatus` (requires Force RNG; target days single/list/range/mixed/all); cache query `beta20261219p30`; runs against 1.3.1 UI.
  - `web/tas.js`: mirrors the clean-path targeting API/state (`parseCleanDaySpec` reuse, `diyFullPowerUiConfig`, `plannerDiyFullPowerTargetForDay`, `diyFullPowerStatsFromFields`, `updateDiyFullPowerUi`, `armDiyFullPowerRng`, `clearDiyFullPowerRng`), arms at END pre-arm/direct DAY, clears at day return/space/last-day watcher/END/DAY failure/planner start/Force RNG off, records `window.__tasDiyFullPowerHistory/LastResult`, exports JS helpers (`armDiyFullPowerRng`, `clearDiyFullPowerRng`, `getDiyFullPowerState/LastResult/History/SwfState`), supports DAY JSON `diy`/`diyFullPower`/`rngDiy`, planner lines `RNG diy`/`RNG diy day=`/`days=`/`all`/`off`, Force RNG off clears the option, DAY status appends `diyFullPower=1`.
  - Rebuilt SWF: `swf/LtF3_tas_beta.swf` 59,673,126 bytes, SHA256 `1E30A54C8A126D6B1C2B6B9066C80777B43607DD25205DD3CFB6ED26CD58436A`.
- Verification (headless Edge, rebuilt 1.3.1 SWF, fresh $50 save; day 1 earned cash with slingshot then The DIY purchased for day 2):
  - UI option `#diyFullPowerEnabled` + `#diyFullPowerDay=2`, Force RNG ON: status `will arm at END/DAY for target days 2`; DAY status `diyFullPower=1`; mid-flight `TAS_rng` state `fullPower=1` progressing phases 1..4 all good (weak=0, bad=0), draws 5/12/14/22, rejected 4/10/11/18, fallbacks=0, logProb -1.098612/-3.135494/-5.172376/-7.209258, prob 0.333333/0.0434783/0.00567108/0.000739706, power min 0.955 max 1.0112, durations 151.4..207.5 (all accepted phases inside 0.95..1.05 and 100..220 game frames). Day return cleared fullPower=0, history recorded phases=4 good=4 weak=0 bad=0 draws=22 rejected=18 prob=0.0007397 estSeedsWeb=397126.5, shop screen=shop day=3 cash=5675.
  - Planner line `RNG diy day=3` (day 3, abort 300): armed day=3 source planner-days, DAY `diyFullPower=1`, phases=3 good=3 weak=0 bad=0 draws=11 rejected=8 prob=0.005671 power 1.0073..1.0167, cleared after return.
  - DAY JSON `"diy":true` (day 5, checkbox unchecked): armed source day-line, DAY `diyFullPower=1`, phases=3 good=3 weak=0 bad=0 draws=16 rejected=13 prob=0.005671 power 0.9823..1.033, cleared after return.
  - Stock/off test (checkbox unchecked, day 4): no `diyFullPower` status/arming, day completed, `diy` stream calls rose 33->38 (normal stock phase rolls), full-power counters unchanged. `armDiyFullPowerRng` with Force RNG off returned the expected requires-Force-RNG error; fresh SWF state was `fullPower=0` all counters 0. `node --check web/tas.js` passed; our headless Edge test process (port 9226) was closed. Docs updated: README.md, COMMANDS.txt, TECHNICAL.txt, STATUS.md.

## Planner autocomplete (gray ghost text + Tab) and basic autocorrect (2026-12-19, verified)

- Requirements: (1) verify the planner rewrite recommendation feature still
  works after the rendering/Steam-1.3.0 merge; (2) add basic autocorrect for
  unrecognized planner terms; (3) add inline gray-text completion so typing
  `pres` shows `surized gas` in gray and Tab fills `Pressurized gas`.
- Implementation (web/index.html, web/tas.js, web/style.css; version query
  bumped beta20261219p26 -> beta20261219p31 (concurrent remote p30 worktree
  work preserved/integrated in the shared worktree); no SWF/AS3 changes, web-only UI
  helper, SWF unchanged):
  - HTML: `#plannerGhostOverlay.planner-ghost-overlay` added inside
    `#plannerTextWrap` between `#plannerText` and `#plannerRecOverlay`
    (rec overlay z-index 3, ghost z-index 2, both pointer-events:none);
    format hint text updated with the `pres`/Tab autocomplete example and
    autocorrect triggers. CSS: overlay transparent helper plus
    `.ghost-suffix` gray color `rgba(159,176,192,0.62)`; overlay copies
    textarea computed font/line-height/padding/border/wrapping and scrolls
    with scrollTop/scrollLeft via `.planner-ghost-content` negative margins.
  - JS block added after `refreshPlannerRecommendations` (before `wire()`):
    * `getPlannerLexicon()` caches item display names/ids from
      `SHOP_ITEM_CATALOG` (catalog `"Kick" Starter` maps to display
      `Kick Starter`; parser normalizes punctuation/spaces), slots/actions/
      modifiers/directives, single-token DAY launcher ids, DAY modes/keys/
      value lists, START/RNG/ANGLE/open-pack terms, and reserved words.
      `wordCanon`/`wordKeys`/`validExtra` drive autocorrect validity and
      prefix detection; context candidate arrays stay separate.
    * `computePlannerCompletion()` runs only with a collapsed caret at the
      end of the current line in a non-empty final token, on non-comment and
      brace-free (JSON-skipped) lines with even quote count. It is context
      aware: line starters + slots + all items at line start (`pres` ->
      `Pressurized gas`), `OPEN`/`NEXT` phrases, `START` options, `ANGLE`/
      `LAUNCH ANGLE` values, DAY single-token launchers/modes/`key=` keys and
      key=value value lists, RNG subcommands/clean/stream names, shop slots/
      actions/slot-specific item phrases/trailing or leading `max|full|all`/
      partial `->`/`=>` arrows/sell replacement items/copy same-type target
      slots, and an item-phrase fallback at line start (`pressurized g`).
      `plannerGhostMatchCandidates()` does case-insensitive prefix matching
      with normalized alnum fallback for punctuation/case typed prefixes
      (`Pres-` also completes to `Pressurized gas`); ghost suffix casing
      follows all-lower/all-upper typed prefixes visually while Tab always
      inserts the canonical completion. Exact full matches produce no ghost.
    * `renderPlannerGhost()` is focus-gated, positions/sizes the overlay from
      textarea offset/client size/borders, copies computed styles, renders
      typed prefix transparent + `.ghost-suffix` gray span, sets
      `data-completion`/`data-suffix`/`data-replace-start` and
      `plannerGhostUi.active`. `applyPlannerCompletion()` replaces only the
      current phrase range, focuses/sets caret after completion, dispatches
      input, re-renders/hides ghost, and sets status
      `Planner completion: <prefix> -> <canonical>`.
    * Autocorrect: `plannerEditDistance` (Damerau), `plannerApplyCaseLike`
      (preserves lower/UPPER/Titlecase), `plannerAutocorrectPreferredSet`
      (position-based tie-breakers: shop action position prefers actions,
      item position prefers that slot's item words, trailing position after
      a complete buy item prefers max/full/all, key=value key/value prefer
      DAY keys/value lists, DAY launcher/mode, START/ANGLE/RNG/open-pack
      positions prefer their lists), `plannerAutocorrectWord` (raw length >=2,
      skips known terms/ids and valid partial prefixes, first letter must
      match, distance <=1 or <=2 for length >=8, context preference breaks
      ties), `plannerAutocorrectRange` (skips leading `#`/`//` comment lines
      and lines containing `{`/`}`; corrects simple words and separately
      corrects key=value key plus word-like value when key is known),
      `plannerAutocorrectAtCaret` (input mode fixes token before caret when
      preceding text ends whitespace; blur mode fixes token before caret or
      expands the full token around the caret, skipping caret-at-token-start;
      adjusts caret; sets status `Planner autocorrected "<raw>" ->
      "<replacement>"`). Examples: `Launcer` -> `Launcher`, `biy` -> `buy`
      (context beats item word `big`), `Fule` -> `Fuel` (item beats `full`),
      `Slingshot mx` -> `max`, `Slingshott` -> `Slingshot`, `Pressurizd` ->
      `Pressurized`, `clcks=5` -> `clicks=5`, `outcome=killerr` ->
      `outcome=killer`, `clean=ture` -> `clean=true`; valid abbreviations
      (`pres`, `sling`, `Rusi`), comments, JSON, and numeric/non-word values
      are left untouched.
    * Wiring: `initPlannerAutocomplete()` runs in `wire()` right after
      `initPlannerRecommendations()`. Textarea input runs autocorrect when
      whitespace was just typed, refreshes recommendation boxes if fixed,
      then renders ghost; keydown Tab accepts only an existing completion
      and only when `plannerRecUi.popupOpen` is false (prevents default/stops
      propagation, calls `applyPlannerCompletion`; otherwise normal focus
      behavior and recommendation popup Enter priority remain); blur hides
      ghost and runs autocorrect (refreshing rec boxes while preserving an
      open popup); focus/click/keyup/select/scroll + document selectionchange
      + window resize + ResizeObserver keep ghost synced. Programmatic
      planner updates via `refreshPlannerRecommendations()` also call
      `refreshPlannerInputAssist()` to re-render/hide ghost. New JS APIs:
      `window.tas.getPlannerCompletion()` (copy of completion object or null),
      `applyPlannerCompletion()` (boolean); existing recommendation APIs
      unchanged.
- Verification (headless Edge + SwiftShader, live server 127.0.0.1:8788):
  - New `probe-planner-input.js` passed 83/83 checks with no page errors:
    `pres` ghost suffix `surized gas`, completion `Pressurized gas`, gray
    suffix color, overlay aligned 1:1 to textarea (29/530, 866x160), API
    completion object; Tab fills `Pressurized gas` caret 15 and status;
    `Pres-` normalized completion and `PRES` uppercase ghost both Tab to
    canonical `Pressurized gas`; context completions (items, modifiers,
    arrows, copy target, DAY launcher/mode/key=/value, START, RNG, ANGLE,
    open pack, multiword item); comments/JSON show no ghost; mid-plan
    `pres\nEND` Tab gives `Pressurized gas\nEND` caret 15; Tab with no ghost
    leaves text and moves focus; real keyboard typing `pres`+Tab works;
    real keyboard `Launcer`+Space -> `Launcher `, `biy`+Space -> `buy `,
    `slingshott`+Enter -> `slingshot\n`, `Pres ` left as valid prefix;
    programmatic autocorrect cases for case preservation, item-vs-modifier
    context, key=value key/value, comments/JSON/RNG untouched, prefixes left
    alone; blur autocorrect + ghost hide; autocorrect refreshes
    recommendation boxes; ghost on later line with recommendation present
    and Tab keeps box; recommendation popup right-click/Enter still exact
    (saves 8 frames) and API `applyPlannerCompletion` works.
  - Re-ran `probe-rec-ui.js` after merge/p31: recommendation detection
    (targetLevel 9, downgradeLevels 1, maxLevel 10, suggestion
    `Launcher Buy Russian Roulette max | Launcher downgrade 1`), unchecked
    saveFrames 8 (orig 11/new 3) and inputPacking saveFrames 2 (orig 5/new
    3), red box/popup text, Enter apply clearing popup/recs and status, no
    page errors. `test-sidebar-dropdowns.js`, `test-realistic-quick.js`, and
    `test-plan-after-day-fixed.js` also passed.
  - Docs updated: README planner bullet, COMMANDS dedicated section before
    Ruffle rendering section, TECHNICAL implementation/verification bullet
    + current version p31, this STATUS section; no SWF or unrelated
    concurrent-agent files touched.

## Ruffle Rendering & FPS Options panel: renderer backend, quality, live render size, status/API (2026-12-19, verified)

- Requirement: "adjust the harness to allow for the different rendering
  options to improve the fps" - expose Ruffle renderer/quality/resolution
  options in the harness so users can trade rendering work for higher FPS,
  with sensible defaults and visibility into the actual backend/fallback.
- Context: the bundled Ruffle (0.8.0-nightly.2026.10.20) config schema exposes
  preferredRenderer (enum WebGpu="webgpu", WgpuWebgl="wgpu-webgl",
  Webgl="webgl", Canvas="canvas"), quality, scale/forceScale, frameRate, wmode,
  letterbox, etc. In this environment Auto selects wgpu-webgl; the harness
  previously used Ruffle defaults (preferredRenderer null, quality null,
  letterbox on, player fixed 960x600 CSS / 866x600 canvas in the standard
  1400px layout), with no way to choose a backend, reduce canvas resolution,
  or see which renderer/fallback was active. Scale is the biggest FPS lever:
  on headless SwiftShader software rendering, default 866x600 ran ~25 fps
  while 480x300 (50% render size) ran ~60 fps (4x fewer pixels).
- Implementation (web/index.html, web/tas.js, web/style.css; version query
  bumped to beta20261219p26, merged on top of the Steam 1.3.0 port / System 2
  clean-path commits; no SWF/AS3 changes for this web-only rendering feature,
  SWF unchanged by it):
  - New collapsed right-sidebar dropdown **Rendering & FPS Options**
    (#renderingOptionsPanel, directly after Timeline) with explanatory text,
    controls, buttons, and #renderStatus:
      * #renderBackend select: auto (Ruffle default; this build picks
        wgpu-webgl), webgpu (hardware WebGPU; falls back to wgpu-webgl with a
        console error if unavailable), wgpu-webgl (explicit WGPU over WebGL).
        Direct webgl and canvas 2D options are present but disabled/labeled
        "unsupported: no BitmapData.draw" because probing showed both fail in
        this Ruffle build for this game (see below). Backend applies on next
        Load Beta/Original SWF or Apply & Reload SWF.
      * #renderQuality select: auto (omit -> game/Ruffle default), low, medium,
        high, best (Ruffle config quality). Applies on next SWF load/reload.
        The game's Fast settings / Antialiasing Off already sets in-game
        stage.quality low, so quality is startup-level while Fast settings
        matter for gameplay stage quality.
      * #renderScalePct number 25-200 (default 100; base target 960x600):
        resizes #playerContainer and ruffle-player inline width/height
        (max-width:100%), sets player-wrap min-height=min(480,h), repositions
        #tasOverlay to the container top-left+10px, and Ruffle resizes its
        canvas via ResizeObserver. Applies immediately on change/Enter and
        persists; 100% -> 866x600 canvas in standard layout, 50% -> 480x300,
        75% -> 720x450. Click/stage mapping uses the player rect dynamically;
        recorded batch videos use the resized canvas.
      * #btnRenderScaleReset (100%), #btnRenderApplyReload (saves UI options and
        calls loadSwf() to reload current SWF so backend/quality take effect),
        #btnRenderDefaults (auto/auto/100, size applied live, backend/quality
        next load).
      * #renderStatus (CSS white-space:pre-line) shows: selected vs loaded SWF
        config (preferredRenderer/quality/frameRate/wmode), actual Ruffle
        renderer captured from console startup log, renderer fallback/error
        log, target/current canvas resolution, WebGPU availability, and usage
        notes (Fast settings, Frame Lag Tracker).
  - JS (web/tas.js):
      * Top-of-file render option helpers before the WebGL preserveDrawingBuffer
        shim (shim unchanged): RENDER_OPTIONS_STORAGE_KEY
        'ltf3_tas_render_options_v1', RENDER_BACKENDS, RENDER_QUALITIES,
        normalizeRenderOptions(raw) accepts backend (or legacy preferredRenderer
        key), quality, integer scalePct clamped 25..200 default 100;
        loadRenderOptions reads localStorage safely; renderOptions initialized at
        start; saveRenderOptions merges/normalizes/writes localStorage.
      * Console log/warn/error wrapper (passes calls through) captures Ruffle
        startup output: "Used renderer: <name>" sets ruffleRenderInfo.usedRenderer;
        renderer errors ("Error creating ... renderer", "Ruffle requires
        hardware acceleration", "Render backend does not support ...", "Error
        dispatching event" with Render backend, renderer failed/error) cleaned
        and stored up to 8 unique entries. ruffleRenderInfo cleared per loadSwf.
      * loadSwf config adds preferredRenderer only when backend !== 'auto' and
        quality only when quality !== 'auto'; resets capture; syncs controls;
        applies render size after ensurePlayer and after load; calls
        renderRenderingUi + a 900ms later refresh.
      * applyPlayerRenderSize() computes target WxH from scalePct, sizes player
        and container, positions overlay, schedules status refresh after 250ms
        for async canvas resize. ensurePlayer calls it. renderRenderingUi()
        builds the four status lines from controls/state, loadedConfig,
        rendererInfo, canvas dims. wire() installs backend/quality/scale/reset/
        apply-reload/defaults handlers with status messages; initial sync and
        renderRenderingUi on wire end.
      * window.tas APIs: getRenderOptions(), setRenderOptions(patch, {reload})
        -> {options, reloading} (saves/syncs/applies/renders, optionally calls
        loadSwf()), rendererInfo() -> {options, usedRenderer, errors[], canvas,
        loadedConfig}.
- Verification (headless Edge + SwiftShader; probe-rendering-options.js):
  - All 10 checks passed, no page errors. FPS (accepted SWF frames measured via
    cutsceneStats frame over wall time on the loaded main menu):
    default Auto/wgpu-webgl at 100% 866x600: 64f/2.57s = 24.9 fps (repeat run
    67f/2.56s = 26.2 fps); live 50% render size 480x300: 151f/2.51s = 60.1 fps;
    explicit wgpu-webgl/low/50% after reload: 119f/2.00s = 59.5 fps.
  - Initial UI: panel DETAILS closed, summary "Rendering & FPS Options",
    controls auto/auto/100, direct webgl/canvas options disabled, status
    selected/not loaded, no localStorage key, version tag p20.
  - Default load: actual renderer wgpu-webgl, canvas/player 866x600, loaded
    config preferredRenderer null, quality null, no errors, status selected:
    renderer=auto | quality=auto | size=100% (960x600 target; canvas 866x600),
    loaded SWF config renderer=auto, quality=auto..., actual renderer
    wgpu-webgl.
  - Live #renderScalePct 50 change: player/container/canvas 480x300 (displayed
    480x300), overlay left 203px, localStorage scalePct 50, status size=50%
    (480x300 target; canvas 480x300), status line "Render size set to 50%
    (480x300 target); applies immediately."; Reset 100% returned canvas to
    866x600.
  - UI wgpu-webgl + quality low + 50% then Apply & Reload SWF: bridge
    reconnected; loadedConfig preferredRenderer='wgpu-webgl', quality='low',
    actual wgpu-webgl, canvas 480x300, error log none, status shows loaded
    config/actual renderer; real planner plan "Start 200k 1 fast /
    Launcher buy slingshot" completed OK with scaled canvas (no error, log entry
    launcher buy Slingshot OK) - menu/planner works at scaled reload.
  - API setRenderOptions({backend:'webgpu', quality:'low', scalePct:75},
    {reload:true}): loadedConfig preferredRenderer='webgpu', quality='low',
    canvas 720x450; in headless SwiftShader WebGPU has no compatible hardware
    adapter, so actual renderer fell back to wgpu-webgl and captured error
    "ERROR web/src/builder.rs:558 Error creating wgpu webgpu renderer: Ruffle
    requires hardware acceleration, but no compatible graphics device was found
    supporting Web GPU" is shown in rendererInfo().errors and renderStatus.
  - Then clicking Reset defaults restored auto/auto/100, localStorage defaults,
    status selected auto/auto/100 (canvas back to 866x600 live).
  - Direct backend probes (probe-renderers.js, probe-start-after-render.js,
    probe-canvas-start.js): config values accepted and actual renderer logs:
    auto->wgpu-webgl, webgl->webgl, wgpu-webgl->wgpu-webgl, webgpu->wgpu-webgl
    fallback with error (headless), canvas->canvas. Direct webgl and canvas
    both log "Error dispatching event "enterFrame"/"addedToStage":
    RustError("Render backend does not support BitmapData.draw")" and stall
    START after "menu sequence sent..." (armed remains true for thousands of
    frames), so they are disabled in UI with explanatory labels; console capture
    now records the BitmapData.draw errors if forced through API.
  - Regressions on p20: test-sidebar-dropdowns.js (new Rendering panel closed by
    default among DETAILS; toggle test passed; no page errors),
    test-realistic-quick.js (start/buy/upgrade/sell timings unchanged at default
    100%), test-plan-after-day-fixed.js (START/shop/END/DAY/return plan passed,
    no errors). No SWF/AS3 changes.
- Docs updated: README.md (right-sidebar list + Rendering & FPS Options bullet
  with controls/backend notes/size behavior/status/API + FPS verification
  summary), COMMANDS.txt (right-sidebar list + dedicated RUFFLE RENDERING / FPS
  OPTIONS section with controls/behavior/API/version p20; Human Split note
  version updated), TECHNICAL.txt (right-sidebar list + implementation and
  verification subsection before Human Split Generator), STATUS.md this
  section. PACK_REPORT.md unchanged (SWF unchanged).
- Caveats / notes:
  - Renderer and quality are Ruffle instance-builder options, so changes apply
    only on the next SWF load/reload (Load buttons or Apply & Reload SWF);
    changing them reloads the SWF and loses current in-game state. Only render
    size applies live.
  - Direct Ruffle WebGL and Canvas 2D backends are incompatible with this
    game's BitmapData.draw usage in the bundled build; Auto/WebGPU/WGPU over
    WebGL are the supported choices. WebGPU helps only with a compatible
    hardware adapter and otherwise falls back to wgpu-webgl (logged).
  - Ruffle quality is startup stage quality; the game's own Fast settings /
    Antialiasing Off applies stage.quality low during gameplay, so gameplay
    FPS is mainly affected by render size, renderer, and game Fast settings.
  - Measured headless SwiftShader numbers show the size effect (~25 -> ~60 fps
    at 50%); real GPU/browser numbers depend on display/compositor/hardware and
    canvas pixel count (4x fewer pixels at 50% size). Render size persists in
    localStorage; Reset defaults restores 100%.
  - PreserveDrawingBuffer:true WebGL context shim remains enabled to keep
    screenshot/screen-diff/TAS review capture working.


## System 2 clean-path RNG forcing integrated per day (2026-12-18)

- Requirement: fully integrate RNG forcing so the penguin gets a clean path on a selected day. Implemented as web-only obstacle-stream forcing (no SWF rebuild; version query `beta20261218p25`). Follow-up correction: the first recipe used a huge next-spawn distance that effectively removed all later obstacles; refined so obstacles keep normal spawn cadence and remain visible trailing behind the penguin instead of being suppressed.
- `web/tas.js`:
  - Added `CLEAN_PATH_STREAMS = ['obstacleType','obstacleSpawn','obstacleFlip','obstacleAI']`, `cleanPathQueueSpecs(power4)`, `armCleanPathRng(opts)`, `clearCleanPathRng(opts)`, `getCleanPathState`, `cleanPathUiTargetDay()`, `updateCleanPathUi()`, and token-guarded `window.__tasCleanPathState`.
  - Recipe queued through existing `TAS_rng` clear+queue calls for up to 512 spawns (values counts obstacleType 512, obstacleAI 1536, obstacleFlip 512, obstacleSpawn 1024): `obstacleType=-1` (every spawn first ObstacleData class = PaperPlane), `obstacleAI=0,0,0` (stable PaperPlane fields), `obstacleFlip=1` (no flip), and obstacleSpawn pairs `<behindU>,0.5` where `behindU` is 2.0 normally / 2.9 with Smashifier/power4. Each spawn consumes the angle draw (`base+180 deg`, so it is placed 600/camScale behind the current travel segment) then the next-distance draw `0.5` (mean stock jitter -> normal spawn cadence/count). Obstacles are not removed/suppressed: they keep spawning normally and trail behind the penguin; the forward path ahead stays clean.
  - Triggering paths: (1) `DAY` JSON field `clean:true` (aliases `cleanPath`, `rngClean`), armed in `plannerPrepareEndNextDay` / direct `DAY` path via `TAS_shop state.day`; (2) Force RNG panel controls `#cleanPathEnabled` + `#cleanPathDay` matched to current game day at END pre-arm/direct DAY; (3) planner lines `RNG clean`, `RNG clean day=<n>` (mismatch fails with actual day), `RNG clean off`.
  - Cleanup: after `waitForDayReturnToShop` (success or fail), at end of last-day timing watcher via token, at END/DAY failure, at `plannerRun` start, and when Force RNG is unchecked (`TAS_rng off`); clean state null + obstacle queues/calls cleared. DAY status appends `cleanPath=1`.
- `web/index.html`: Force RNG panel row with `#cleanPathEnabled`, `#cleanPathDay` (min 1), `#cleanPathStatus`; labels/tooltips document the trailing-PaperPlane recipe and per-day behavior; cache query bumped p24 -> p25.
- Docs updated: README.md, COMMANDS.txt (DAY keys + clean description; RNG commands), TECHNICAL.txt (System 2 subsection), SYSTEM1_SIMULATOR.md, STATUS.md.
- Verification (headless Edge + local server, production Steam 1.3.0 SWF, Force RNG checked):
  - Mid-flight probe on a clean day confirmed the forced obstacle streams are actually consumed by normal spawning: `obstacleType=calls:1,queue:511`, `obstacleSpawn=calls:2,queue:1022`, `obstacleFlip=calls:1,queue:511`, `obstacleAI=calls:3,queue:1533` — i.e. the first PaperPlane spawned through the normal trigger and a full queue remains for subsequent spawns (obstacles are not removed); hits stayed 0.
  - Exact prior plan with `"clean":true` in DAY: planner completed all 8 lines (`plannerError=null`), DAY status `... cleanPath=1`, clean armed at END for day 1 with values counts obstacleType 512 / obstacleAI 1536 / obstacleFlip 512 / obstacleSpawn 1024, clean state active through flight and cleared at shop return, final shop `screen=shop|mode=Story Mode|cash=14|day=2`, `TAS_obstacles hits=0`, obstacle streams `calls:0,queue:0,enabled:0`, clean state null.
  - `RNG clean day=1` planner command path and all cleanup/UI handling remain in place; `node --check web/tas.js` passed.

## Ported to current Steam release 1.3.0 (2026-12-18)

- Steam install checked: `C:\Program Files (x86)\Steam\steamapps\common\Learn to Fly 3\game\LtF3.swf` is now the **release 1.3.0** build (53,551,617 bytes, SHA256 `E7F30AEAC868AD13272E702E7039A3014C53C13984ECB408E55836321D994CD1`, decompiled `src.Main.VERSION = "1.3.0"`), not the older beta 5.6 SWF. Release code is nearly identical to beta 5.6 for the patched classes; release-only differences are removal of the CaardaScreen easter egg, a few small fixes, and the VERSION string.
- Added unmodified copy `swf/LtF3_1.3.0.swf` and rebuilt `swf/LtF3_tas_beta.swf` from it (59,664,422 bytes, SHA256 `BDD3414F36DFD56C297CD884F547B5F95436C05AA441FB0BE213E20C916F3A39`). Original beta SWF references remain in `swf/`.
- Build pipeline (`tools/build-tas-beta.ps1` now release-first): `swf/LtF3_1.3.0.swf` -> `PatchBridgeHttpMinimalSafe` -> `PatchNativeNape` -> `PatchShopUnlock` -> `PatchProfileInit2` -> `PatchBridgeCmd` -> `PatchFrameBridge` -> FFDec 26.6.0 `-importScript tools/keyboard-menus` -> `PatchInitNoSteam` -> `swf/LtF3_tas_beta.swf`.
- Java patches made release-portable (and still beta-compatible): hardcoded beta ABC constant-pool indices replaced by name/trait-based lookup in `PatchBridgeHttpMinimalSafe` (Steam ANE tail names/strings), `PatchNativeNape` (exact PhysicsEngine `_space`/`_compositeNode`/Space.step/composite tick operands extracted from the original class code), `PatchProfileInit2` (all profile/tutorial/medal/bonus field names), `PatchBridgeCmd` (paused/stats/Main/ProfileState/option names + "8x8"/"Off" strings), and `PatchFrameBridge` (`src:Main:speedChangeAllowed` by QName). Required for release because its ABC indices shifted by ~1..26 positions.
- `PatchInitNoSteam` added as the final build step: patches `src.steamapi::LtF3FRESteamWorks.init()` to call `giveUpOnSteam()` directly, avoiding the release SWF's Steam desktop ANE class lookup (`com.amanitadesign.steam.FRESteamWorks`) that fails under web Ruffle. Without this the release SWF errors during `addedToStage` before the bridge starts.
- Web/UI/server updated to treat `swf/LtF3_1.3.0.swf` as the original and `swf/LtF3_tas_beta.swf?v=1.3.0hook1` as the modded Steam 1.3.0 SWF (legacy `LtF3_tas_beta.swf` route kept; "Load Original Steam 1.3.0 SWF" and "Load Modded SWF (Steam 1.3.0)" buttons; `originalBalance=1` loader parameter used by release; cache query bumped `beta20261218p23`). Docs updated: README.md, TECHNICAL.txt, PACK_REPORT.md, STATUS.md.
- Verification (headless Edge + local server, production SWF): page loaded with no runtime errors, bridge connected (SWF) and frame heartbeat counted; exact prior planner (`Start 200k norm` ... `DAY {...emptyLauncher...abort after 75}` ... `Body buy trash can` / `boost 1 copy -> boost 2` / `launcher upgrade max`) completed all 8 lines with no planner error; final state `screen=shop|mode=Story Mode|cash=14|day=2`, DAY resolved launcher=coil, flight/abort/result returned to shop. FFDec 26.6.0 `-importScript` reported no compile errors on the release build.

## Planner DAY resume + emptyLauncher auto-resolve for post-DAY lines (2026-12-18)

- Reported planner:
  `Start 200k norm` / `boost 1 buy pressurized gas` / `Stage 1 buy balloon max` /
  `Launcher buy coil` / `END` /
  `DAY {"launcher":"emptyLauncher","mode":"none","angle":0,"pilot":{"enabled":true,"tilt":0,"boostOnStart":true,"boosts":"1234","boostMode":"hold","boostDuration":20},"abort":{"enabled":true,"after":75}}` /
  `Body buy trash can` / `boost 1 copy -> boost 2` / `launcher upgrade max`.
- Root cause found in headless Edge: the DAY line specified the generic
  auto-template `emptyLauncher` while `Launcher buy coil` had equipped Coil in
  the shop, so the pre-armed SWF DAY driver failed with
  `Active launcher is coil, expected emptylauncher` before the first day ran
  and the planner stopped. With the DAY launcher matched (`coil`), the
  post-DAY resume path already waited for abort/result return to shop and ran
  the remaining lines successfully.
- Fix (`web/tas.js`): `plannerPrepareEndNextDay` now resolves the equipped
  launcher via `TAS_shop("slot","launcher")` while still in the shop when the
  next DAY is `mode:"none"` with `launcher:"emptyLauncher"`; if a real launcher
  is equipped it pre-arms the SWF with that actual id and stores
  `originalLauncherRaw`/`originalParts`/`autoResolvedLauncher` in
  `window.__tasArmedDay`. `runDayPlannerCommand` accepts the armed match
  through the original launcher/parts, rewrites `cfg.launcherRaw`/`cfg.launcher`
  to the resolved id (and updates tilt detection), so the SWF expected-launcher
  check passes and status reports e.g. `DAY OK: launcher=coil mode=none ...`.
  No SWF change needed. Version query bumped `beta20261218p21 -> p22`.
  Docs updated: README.md, TECHNICAL.txt, COMMANDS.txt.
- Verification (headless Edge, local server, exact reported plan unchanged,
  fresh SWF load): all 8 planner lines succeeded with `plannerError=null`:
  boost 1 buy Pressurized gas ($30, cash $20), Stage 1 buy Balloon max
  (level 1/4, cash $10), Launcher buy Coil ($10, cash $0), END screen=game,
  DAY OK launcher=coil (pilot tilt0 boostOnStart, abortAfter=75; abort
  triggered at +75, result seen, flightDone=1, screen=shop), Body buy Trash
  Can ($12, cash $528), boost 1 copy -> boost 2 ($30, cash $498), launcher
  upgrade max (Coil level 8/6, cash $14); final shop state
  `screen=shop|mode=Story Mode|cash=14|day=2`. `node --check web/tas.js`
  passed.

## Turn off bonus shop upgrades option (2026-12-18)

- Added top-row checkbox `#bonusShopOff` **Turn off bonus shop upgrades (bonus
  shop Off)** in `web/index.html`. Checking it enforces the game's stock
  Bonus shop upgrades Off mode (`TAS_profile("bonusupgrades", "Off")`,
  `ProfileState.optionBonusUpgradesMode = "Off"`): all 20 non-over-level bonus
  shop buffs and all over-levels are disabled (unlike `#overlevelsOff`, which
  keeps the completed bonus shop active at over-level 0).
- `web/tas.js`:
  - Added `bonusShopOffEnabled()`; `applyProfileSetup` now calls
    `overlevelset` and then `tasProfileCall('bonusupgrades', bonusOff ? 'Off'
    : 'On')`, so the stock Off mode is applied after overlevelset (which
    otherwise sets mode On). It reports `bonusMode`, `bonusShopOff`, and
    `bonusShopUpgrades=...` including `bonusUpgrades/overLevels/bonusBuffs`.
  - `syncOverlevelUi` disables the over-level inputs while `#bonusShopOff` is
    checked and shows `Bonus shop upgrades: Off (stock Bonus shop upgrades
    Off; all bonus shop buffs and over-levels disabled).`; unchecking restores
    the completed bonus shop summary. `initOverlevelUi` wires the checkbox
    change to applyProfileSetup (or status hint when bridge is disconnected).
  - `window.tas.getOverlevelSettings()` now includes `bonusShopOff`.
  - Version query bumped `beta20261218p20 -> beta20261218p21`; SWF unchanged
    (production SWF already supports `bonusupgrades` / `Over-levels only`).
- Docs updated: `README.md`, `TECHNICAL.txt`, `COMMANDS.txt`.

## TAS timer overlay freezes at exact space entry (2026-12-18)

- Requirement: make the **Show TAS timer overlay** stop counting up frames/time
  at the frame space entry happens.
- Implementation (web/tas.js, web/index.html; version query beta20261218p19 ->
  beta20261218p20; SWF unchanged):
  - `tasOverlayTimerValues(nowMs)` now checks `spaceEntryRecord.seen`. Once the
    exact space-entry record exists (written synchronously by
    `tasNoteSpaceEntry` from the SpaceIndicator trigger), it returns
    `frozen:true` with `frames = max(0, spaceEntryRecord.frame - anchorFrame)`
    and `ms = max(0, spaceEntryRecord.wall - anchorWall)` (falling back to
    `spaceEntryRecord.relFrame`/`relMs` if no overlay anchor is available), so
    the displayed `Frame: <N>` / `Time: <m:ss.mmm>` hold the final space-entry
    values instead of continuing to count up.
  - `tasNoteSpaceEntry` calls `updateTasOverlay()` immediately when recording
    space entry; `resetSpaceEntryLocal()` calls `updateTasOverlay()` after
    clearing the record so the overlay unfreezes. Planner/batch resets already
    clear the record.
  - Because `drawRecordingCanvas` uses the same `tasOverlayTimerValues`, the
    overlay burned into Attempt Batch best-run videos also freezes at space
    entry. `tasOverlayLastState` now includes `frozen`.
  - Updated docs: README.md, TECHNICAL.txt, COMMANDS.txt (SHOW TAS TIMER
    OVERLAY section).

## Human Split Generator: timing source option for best Attempt Batch run (2026-12-18, verified)

- Requirement: add an option to use the Planner Action Timing from the **best
  run of a batch** as the source for Human Split Generator (not just the latest/
  last live Planner Action Timing session).
- Implementation (web/tas.js, web/index.html; version query beta20261218p18 ->
  beta20261218p19; SWF unchanged from p15, **59,904,805 bytes** SHA256
  `25D32335EEC2F02405FF335CCB97C01F78F59486A1715B65543A1FD6C62E754A`):
  - Attempt Batch per-attempt timing snapshots:
    * Added cloneAttemptBatchTimingSnapshot(snap) (JSON deep clone) and
      capturePlannerTimingSnapshot(spaceRecOverride): deep-clones
      plannerTiming.entries (including index/label/line/type/endFrame/startWall/
      durationMs/children/all timing fields), records anchorFrame/anchorKind
      from plannerTiming.cutsceneAnchorFrame or sessionStartFrame, anchorWall
      from cutsceneAnchorWall or sessionStartWall, spaceEntry (clone of
      outcome.space/spaceEntryRecord with seen/frame/relFrame/relMs/wall/
      anchorFrame/anchorWall/etc.), cutsceneIntervals =
      collectSplitCutsceneIntervals(null) (merged [start,end] frame ranges from
      csStats.records/current), recordedWallMs = spaceEntry.relMs, and
      capturedWall=performance.now(). Returns null if entries empty.
    * runAttemptBatch's attempt record now includes
      `timing: (outcome && outcome.ok) ? capturePlannerTimingSnapshot(outcome.space) : null`.
      Captured after the attempt's planner run reaches space/outcome and before
      the next attempt resets plannerTiming entries; every successful attempt
      keeps its own timing snapshot instead of only the last attempt's live
      timing.
    * attemptBatchSnapshot() deep-clones a.timing via
      cloneAttemptBatchTimingSnapshot, so getAttemptBatch()/
      window.__tasAttemptBatch attempt records expose timing (entries, anchor,
      spaceEntry, cutsceneIntervals, recordedWallMs, capturedWall). Existing
      best selection (summarizeAttemptBatch/attemptBatchAttemptIsBetter: lowest
      wall ms, tie fewer frames; the *** BEST *** report attempt / best video)
      is unchanged and identifies which attempt snapshot is used.
  - Human Split Generator timing source:
    * New row in #splitGeneratorPanel: **Timing source** select
      #splitTimingSource (default "live") with options "Latest planner timing"
      (value live) and "Best Attempt Batch run" (value best), plus source note
      #splitSourceNote (e.g. "Timing source: Latest Planner Action Timing | 4
      timing entries" or "Timing source: Best Attempt Batch run #1 - 17f,
      0:06.716 recorded wall | 4 timing entries" / error). Panel description
      updated.
    * splitTimingSourceValue() reads the select (only exact 'best' selects
      best, else live). getSplitTimingSourceData(sourceSel):
        - best -> attemptBatchBestAttemptForTiming() scans
          attemptBatchState.attempts for ok+finite ms with
          attemptBatchAttemptIsBetter; no best -> {ok:false, source:'best',
          error:'No timed Attempt Batch best run yet. Run Attempt Batch first,
          or select Latest planner timing.'}; best without timing snapshot ->
          error "Best Attempt Batch run #N has no planner action timing
          snapshot. Re-run Attempt Batch with this build to capture
          per-attempt timing."; otherwise clones snapshot and returns entries,
          namespace 'best:<index>:<ms>:<frames>:<entryCount>:<capturedWall>',
          timelineOpts {entries, anchorFrame, anchorKind, anchorWall,
          spaceEntry, runEndWall:spaceEntry.wall, cutsceneIntervals,
          recordedWallMs: snapshot.recordedWallMs or best.ms}, computeMeta
          {source:'best', sourceAttemptIndex:best.index,
          sourceAttemptMs:best.ms, sourceAttemptFrames:best.frames},
          label 'Best Attempt Batch run #N'.
        - live -> entries=plannerTiming.entries, namespace 'live', timelineOpts
          {}, computeMeta {source:'live', null attempt meta}, label 'Latest
          Planner Action Timing'.
    * renderSplitGeneratorFromTiming() refactored to selected source: builds
      timeline from src.timelineOpts (so best uses snapshot walls/space/cutscene
      intervals, not live), signature includes source selection + source
      namespace/attempt meta (or live anchor/space) + selected entries fields
      (including startWall/durationMs), rebuilds weight rows/meta for selected
      source entries preserving matching key+label+kind user weights, resets
      lastResult/log on source/timing change, updates source note, idle stats
      prefix "source: latest timing" / "source: best batch #N" / source error.
      renderAttemptBatchUi now calls renderSplitGeneratorFromTiming() after
      publish and regenerates an existing result when best source is selected
      (so a new best run during/after a batch refreshes source meta/weights/
      result). Source select onchange captures hadResult, calls
      renderSplitGeneratorFromTiming(), then generateHumanSplits() if a result
      existed.
    * generateHumanSplits(opts) resolves source when no synthetic entries:
      requested source = opts.source ('best' exact else 'live') or
      #splitTimingSource; gets getSplitTimingSourceData; if !ok returns
      {ok:false,error,sourceError:true,source,sourceAttemptIndex} and renders
      error UI; otherwise merges src.timelineOpts + opts + {target,strict,
      weighted,basis} + src.computeMeta (forcing snapshot entries), computes.
      Synthetic entries keep source 'custom' (or opts.source). updateUi semantics
      unchanged. computeHumanSplits adds source/sourceAttemptIndex/
      sourceAttemptMs/sourceAttemptFrames/sourceDesc fields, emits "Timing
      source: ..." line in #splitLog output, and renderSplitGeneratorResultUi
      appends "| source: latest timing" or "| source: best batch #N (Ff)" to
      #splitStats. Source metadata does not affect budget math beyond selecting
      the snapshot's entries/anchor/recordedWall/cutscene intervals.
- Verification (headless Edge, local p19 web + p15 SWF):
  - probe-split-pure.js: all 11 checks still passed, no page errors (source
    line added to synthetic text does not affect basis/budget assertions).
  - probe-split-ui.js: all 15 checks passed, no page errors (live source
    default; stats/log include "source: latest timing" + existing
    recorded/nominal basis expectations; version p18 check was updated to p19
    in new probe).
  - New probe-split-best-source.js: all 11 checks passed, no page errors.
    * Initial UI: #splitTimingSource exists, default live, options live/best,
      source note "Timing source: Latest Planner Action Timing | No planner
      action timing entries yet...", version tag p19.
    * No-batch best state: selecting best showed source note/stats error "No
      timed Attempt Batch best run yet...", Generate status "Human splits
      failed: No timed Attempt Batch best run yet...", log "SPLIT GENERATION
      ERROR: ...", getHumanSplits() null, generateHumanSplits({source:'best'})
      -> {ok:false, sourceError:true}; weight list message "No split weights
      available for the selected timing source."
    * Attempt Batch count 2 (recordVideo false) on plan Start 200k 1 fast /
      Launcher buy slingshot / END / DAY slingshot hold35, external test
      teleport helper delays attempt 1 = 0ms and attempt 2 = 1200ms after
      ticking=1. Completed 2/2 timed, no error: attempt 1 ms 6716.2 / 17f
      (anchor 57, space frame 74), attempt 2 ms 7121.8 / 32f (anchor 107,
      space frame 139); summary bestIndex=1 (best != last). Both attempts
      stored timing snapshots: 4 entries, labels [Start 200k 1 fast, Launcher
      buy slingshot, END, DAY 1], last DAY1 dayReachedSpace true,
      timing.recordedWallMs == attempt.ms and timing.spaceEntry.relMs ==
      attempt.ms, anchorFrame/anchorWall non-null, merged cutsceneIntervals
      count 2/3; attempt anchors distinct. Live plannerTiming after batch kept
      last attempt's entries/last day start/duration and space frame 139
      (batch cleanup clears live cutscene anchor, so live source computes a
      different 42f/7854.9ms span - selecting best avoids that mismatch).
    * Live source: target 20.000 basis recorded -> result source live, no
      attempt metadata, baseline 42f = 7854.9ms recorded wall (native nominal
      672.44ms), 64 frames can lose, final 19824.27ms; stats includes
      "source: latest timing"; log includes "Timing source: Latest Planner
      Action Timing"; source note latest timing.
    * Switch to best: source note "Timing source: Best Attempt Batch run #1 -
      17f, 0:06.716 recorded wall | 4 timing entries"; auto-regenerated result
      source best, sourceAttemptIndex 1, sourceAttemptMs 6716.2,
      sourceAttemptFrames 17, baselineFrames 17, baselineMs 6716.2 (avg
      395.071ms/frame; native nominal 287.82ms from 1 cutscene+16 normal),
      feasible maxBurnFrames 33, finalMs 19753.53, last split cumulative wall
      6716.2 / splitMs 19753.53; stats "TAS 17f = 0:06.716 recorded wall
      (native nominal 0:00.287) ... can lose 33f ... source: best batch #1
      (17f)"; log "Timing source: Best Attempt Batch run #1 (17 frames,
      0:06.716 wall)", run span first cutscene #57 -> space entry #74, 17
      frames, final DAY 10f with launcher fire + day reached space; weight rows
      defaults 0.5/2/1.5/1. Distinct from live baseline (6716.2/17f vs
      7854.9/42f) proving best snapshot is used, not last attempt.
    * API check: generateHumanSplits({target:'20.000',basis:'recorded',
      updateUi:false}) with select=best returned source best, sourceAttemptIndex
      1, baseline 17f/6716.2ms, UI log unchanged. Switching select back live
      auto-regenerated source live 42f/7854.9ms, source note/stats latest.
  - Existing test-sidebar-dropdowns.js and test-realistic-quick.js passed on
    p18 before this change; split source changes re-verified via probe suite on
    p19 (no SWF changes).
- Docs updated: README.md (Attempt Batch bullet notes per-attempt timing
  snapshot; Human Split Generator bullet documents Timing source live/best,
  snapshot fields, best selection, source note/stats/API fields),
  COMMANDS.txt (HUMAN SPLIT GENERATOR section controls/run span/JS API/version
  p19 + Attempt Batch snapshot note), TECHNICAL.txt (Attempt Batch attempt
  record timing snapshot capture/clone; Human Split Generator implementation &
  verification for source helpers/render/generate), STATUS.md this section.
- Notes / limitations:
  - "Best Attempt Batch run" is the fastest timed attempt of the most recent
    Attempt Batch (lowest wall ms, ties fewer frames; same attempt as
    *** BEST *** / best-run video). Results from older attempts without timing
    snapshots require re-running Attempt Batch; a new batch replaces the best
    snapshot used.
  - Live planner timing after a batch still reflects the last attempt's entries
    with batch cleanup's cleared overlay anchor, so selecting Best Attempt
    Batch run is the intended way to use batch timings.
  - Snapshot captures timing entries/anchors/cutscene intervals/walls only, not
    video blobs; batch video storage remains best-run only.

## Human Split Generator timing-basis fix: recorded wall default + native nominal option (2026-12-18, verified)

- User report (after p17): the generated stats line read `splits: 14 | TAS
  134f = 0:02.087 nominal | target < 0:05.000 | can lose 189f | final
  0:04.995 (0:00.004 spare) | unweighted`, while the same run elsewhere in
  the program showed **3.8-4.0 seconds**. Asked how 2.087s was derived.
- Root cause:
  - p17 derived the baseline exclusively at nominal native frame rates:
    133 normal frames x 1000/65ms + 1 cutscene frame x 1000/24ms =
    2046.154 + 41.667 = **2087.821ms -> 0:02.087 nominal**. Lost frames were
    costed at 15.385ms (normal 65fps), giving 189f for target <5.000s.
  - Elsewhere in the program (Attempt Batch, Planner Action Timing wall ms,
    TAS timer overlay, Space entry relMs) time is measured with
    performance.now() from the first cutscene frame to exact space entry. A
    134-frame run taking 3.8-4.0s means Ruffle/browser actually delivered
    those accepted SWF frames at ~33.5-35.3fps average (~28.4-29.9ms/frame) on
    that environment (software/CPU/render pacing slower than native 65fps);
    the frame count is identical, only the wall pace differs.
  - p17 did include a "recorded wall" value in the full `TAS baseline:` log
    line, but the stats row showed only the nominal value and there was no way
    to select recorded wall for the budget, so the visible number conflicted
    with the program's timers and overstated the wall-time frame budget.
- Fix (web/index.html, web/tas.js, CSS unchanged except panel description;
  version query beta20261218p17 -> beta20261218p18):
  - Added **Timing basis** select `#splitBasis` to #splitGeneratorPanel:
      * `recorded` (default): **Recorded wall (actual run)**. Baseline is the
        actual recorded wall span from first cutscene frame to space entry
        (matching Attempt Batch/timers). Each lost frame is costed at the run's
        recorded average = recordedWallMs / baselineFrames. Split TAS times use
        each entry's actual wall boundaries so cumulative split targets end at
        the recorded wall time.
      * `nominal`: **Native nominal (65/24 fps)**. Baseline is the native
        frame model (normal 1000/65ms + cutscene 1000/24ms); lost normal frame
        cost is 15.385ms. Keep for native-speed hardware estimates when
        Ruffle/browser pacing is slower than 65fps.
    Changing #splitBasis auto-regenerates the current result.
  - buildSplitTimeline now computes a recorded wall timeline alongside nominal:
      * raw wall end per entry = opts.entryWallsMs[i] if provided, else
        rec.endWall, else rec.startWall + rec.durationMs (action/day records
        both store startWall/durationMs; final DAY reaching space is extended
        to run end wall).
      * anchorWall = opts.anchorWall else live plannerTiming.cutsceneAnchorWall
        (cutscene anchor) else sessionStartWall; runEndWall = opts.runEndWall
        else live spaceEntryRecord.wall else anchorWall+relMs else last raw
        wall end (or opts.recordedWallMs fallback).
      * Non-last entry wall boundaries clamp raw end to [prevWall,runEndWall],
        final boundary = runEndWall, so contiguous wall segments sum to the
        run wall span. If wall data is incomplete/unavailable, recordedWallMs
        is distributed proportional to split nominalMs (equal fallback) and
        segments are rescaled so cumulativeWallMs ends exactly at
        recordedWallMs. Splits carry wallMs/cumulativeWallMs plus
        basisSegmentMs/basisCumulativeMs.
  - computeHumanSplits now:
      * accepts basis (`recorded` default; aliases wall/actual/native
        normalized), resolves recordedMs = finite positive timeline.recordedWallMs;
        if recorded has no wall data/baselineFrames<=0, falls back to nominal
        with basisUsed='nominal', basisFallback=true + output note.
      * baselineMs = recordedMs (recorded basis) or nominalMs (nominal basis);
        frameCostMs = recordedMs/baselineFrames (recorded) or 1000/65 (nominal).
      * budget uses splitMaxBurnFramesForCost(diffMs, frameCostMs, strict) —
        same exact-boundary strict/non-strict logic with selected frame cost.
        finalMs = baselineMs + allocatedBurnFrames*frameCostMs;
        nextFrameMs = baselineMs + (burnBudget+1)*frameCostMs.
      * text header always shows BOTH baselines (recorded wall with average
        ms/frame and native nominal with normal/cutscene frame split) plus
        active basis tag; frame budget line shows selected per-frame cost
        ("recorded average 29.104 ms/frame" or "native 65 fps = 15.385
        ms/frame") and next-frame comparison; infeasible wording now "0 frames
        can be lost"; split heads/children show times in selected basis with
        child suffix recorded/nominal; footer says recorded-wall basis or
        native nominal basis.
      * result adds basis, basisUsed, basisFallback, frameCostMs, baselineMs
        (selected basis total), anchorWall, runEndWall while retaining
        baselineNominalMs/recordedWallMs; splits add wallMs/cumulativeWallMs/
        basisSegmentMs/basisCumulativeMs. generateHumanSplits reads #splitBasis
        and wire() auto-regenerates on its change.
  - Stats rows now show both numbers and active basis, e.g. recorded basis:
    `splits: 14 | TAS 134f = 0:03.900 recorded wall (native nominal
    0:02.087) | target < 0:05.000 | can lose 37f | final 0:04.997 (0:00.003
    spare) | unweighted | recorded basis`; nominal basis: `... TAS 134f =
    0:02.087 nominal (recorded wall 0:03.900) ... | nominal basis`. Idle
    preview likewise shows recorded wall with native nominal in parentheses.
- Expected effect on reported run (illustrative, baseline 3.8-4.0s wall):
  - If baseline 3.900s / 134f => avg 29.104ms/frame; target <5.000s gives
    **37 frames** (final 171f = 4976.87ms; 38 would be 5005.97ms >= target).
  - At 3.8s baseline (~28.36ms/frame) budget ~42 frames; at 4.0s
    (~29.85ms/frame) budget ~33 frames (depends on actual recorded wall and
    average pacing; recorded wall is shown in stats/header).
  - Nominal basis still gives the original 189f (0:02.087 native baseline)
    and is the right estimate only if the runner's target clock is expected
    to run at native 65fps pacing (not the slowed Ruffle wall timer).
- Verification (headless Edge, local p18 web + p15 SWF):
  - probe-split-pure.js: 11/11 checks passed, no page errors. New
    recordedBasis check uses the user's frame count: 134f, cutscene 1f,
    recorded wall 3900ms, native nominal 2087.8205ms; recorded basis
    frameCost 29.1045ms, maxBurnFrames 37, finalFrames 171, finalMs
    4976.87 < 5000, nextFrameMs 5005.97 >= 5000, split wallMs/cumulativeWallMs
    3900, output contains recorded wall avg 29.104 ms/frame, recorded average
    29.104 ms/frame, native nominal, recorded-wall basis. Same run nominal
    basis yields baselineMs 2087.82, maxBurnFrames 189, finalFrames 323.
    recordedFallback check with no wall data: basisUsed nominal, basisFallback
    true, text includes "recorded wall unavailable". Original 9 synthetic
    checks (parse formats/errors, exact boundary strict 2/non-strict 3,
    cutscene nominal, weighted/zero-weight allocation, infeasible target,
    errors) still passed with explicit nominal basis.
  - probe-split-ui.js: 15/15 checks passed, no page errors. Panel initial
    collapsed, #splitBasis default recorded, version p18. Real plan run
    (Start 200k 1 fast / Launcher buy slingshot / END / DAY slingshot hold35
    with test teleport to space): anchor 40, space frame 57, relFrame 17,
    4 entries. Idle stats "4 splits ready | TAS 17f = 0:06.223 recorded wall
    (native nominal 0:00.287)". Default recorded basis target 10.000 (headless
    run slow ~6.224s wall): baselineMs 6223.8 == spaceEntry.relMs, frameCost
    366.106ms/frame, baselineNominalMs 287.8205, 10 frames can lose, final
    27f = 9884.86ms, last split cumulativeWallMs 6223.8, final splitMs
    9884.86; stats has recorded wall/recorded basis/native nominal; log
    baseline "[basis recorded wall]" with avg 366.106ms/frame, budget
    "recorded average 366.106 ms/frame", per-split times in recorded basis
    (START 0:00.679, buy 0:00.286, END 0:04.400, DAY 0:00.856; cumulative
    6.223), footer "recorded-wall basis". Switching #splitBasis to nominal
    auto-regenerated target 5.000: baseline 287.82ms, 306 frames, stats shows
    "nominal (recorded wall 0:06.223)" + "nominal basis", log baseline
    "[basis native nominal; 17f = 0:06.223 recorded wall (avg 366.106
    ms/frame)]", frame budget native 65fps, split children "nominal" and
    footer "native nominal basis". Weighted toggle/zero weight/reset, strict
    <=, invalid "nope" error, infeasible 0.001 (0 frames can be lost, target
    NOT met), Enter regenerate, Copy all passed; no page errors. Panel
    screenshot confirms layout with new timing basis row (~460x1057).
  - Regression: existing test-sidebar-dropdowns.js, test-realistic-quick.js,
    test-plan-after-day-fixed.js, test-planner-timing.js passed (no page
    errors) on p17 web; split implementation only adds panel callbacks and
    p18 CSS/HTML selector, re-verified real planner flow in probe-split-ui.js.
- Docs updated: README.md (Human Split Generator bullet now documents
  #splitBasis recorded default/nominal option, both-baseline display, frame
  cost math, example 134f 2.087 nominal vs 3.900 wall = 37 vs 189 frames,
  API fields), COMMANDS.txt (dedicated HUMAN SPLIT GENERATOR section updated
  controls/basis timeline/budget output/API; version query p18),
  TECHNICAL.txt (implementation block updated recorded wall timeline/basis
  math/API/verification), STATUS.md this section. PACK_REPORT.md SWF hash
  unchanged from p15: swf/LtF3_tas_beta.swf **59,904,805 bytes**, SHA256
  `25D32335EEC2F02405FF335CCB97C01F78F59486A1715B65543A1FD6C62E754A`.
- Caveats:
  - Recorded wall varies with browser/Ruffle/CPU pacing (3.8-4.0s for the same
    134f run); recorded-basis frame budget is only as stable as that pacing
    and uses the run's average ms/frame (not per-split pacing differences).
    Native nominal basis is deterministic but only represents real-time on
    hardware that actually runs at 65fps normal / 24fps cutscene.
  - Recorded basis costs every lost frame at the run average ms/frame; in
    nominal basis lost normal frames cost 15.385ms while missed cutscene
    frames actually cost 41.67ms (not separately modeled).
  - One split per Planner Action Timing entry; weights are multipliers on
    max(1, split frames), not direct percentages; UI state not persisted
    across reloads.

## Human Split Generator (frame-loss budget + weighted burn distribution + cumulative splits) (2026-12-18, verified)

- Requirement: add another right-sidebar window that generates possible splits
  to recreate a TAS run for a human targeting a desired time. Example: a
  speedrunner asks how close inputs need to be to the TAS for a sub-5-second
  time; the tool must give a solid number of frames the player can lose to the
  TAS to hit a specific time plus a general, optionally weighted distribution
  of those dropped/"burned" frames across the run, listed similarly to Planner
  Action Timing.
- UI / inputs (web/index.html/web/style.css):
  - New collapsed `<details class="card side-dropdown" id="splitGeneratorPanel">`
    directly after `#plannerTimingPanel`, summary **Human Split Generator**.
    Explains nominal 65 fps normal/24 fps cutscene baseline, strict sub frame
    budget, unweighted vs weighted distribution, heuristic weight defaults, and
    that output mirrors Planner Action Timing.
  - Controls: #splitTarget (default "5.000"; accepts seconds, m:ss.mmm,
    h:mm:ss.mmm, optional sub/under/< / <= prefix, commas, s/sec suffix),
    #splitStrict (checked default; strict < target; unchecked <= target),
    #splitWeighted (unchecked default; enables editable weights), weight rows
    in #splitWeights (auto-populated one per timing entry: #N label, numeric
    multiplier min 0 step 0.1, share %; disabled when unweighted),
    #btnSplitWeightsReset, #btnSplitGenerate, #btnSplitCopy, #splitStats,
    #splitLog (readonly rows=18), #splitWeightsNote. CSS adds #splitLog
    min-height 250px, .split-weights scroll box, .split-weight-row grid,
    .split-weight-name ellipsis, .split-weight-share, .split-weight-note.
  - Version query bumped beta20261218p16 -> beta20261218p17 in
    web/index.html for style.css and tas.js. SWF unchanged from p15 (no
    MainMenu/AS3 changes): swf/LtF3_tas_beta.swf **59,904,805 bytes** SHA256
    `25D32335EEC2F02405FF335CCB97C01F78F59486A1715B65543A1FD6C62E754A`.
- Implementation (web/tas.js):
  - Constants SPLIT_NORMAL_FPS=65, SPLIT_CUTSCENE_FPS=24,
    SPLIT_NORMAL_FRAME_MS=1000/65, SPLIT_CUTSCENE_FRAME_MS=1000/24,
    SPLIT_TIME_EPS_MS=1e-7; state splitGenerator {signature,meta,weights,
    lastResult,lastError}.
  - parseSplitTargetTime(raw): parses plain seconds, m:ss(.frac),
    h:mm:ss(.frac), strips commas/sub/under/< / <= prefix and optional s/sec
    suffix, rejects sec/min>=60 or
    non-positive/invalid; returns {ok,ms,text,raw} or {ok:false,error}.
  - splitKindLabel/splitHeuristicWeight: DAY 1x; START 0.5x; open pack 1.5x;
    END/READY/NEXT DAY 1.5x; shop input (slot + buy/sell/upgrade/downgrade/
    copy) 2x; fallback 1x.
  - buildSplitTimeline(opts): uses live plannerTiming.entries or synthetic
    opts.entries; rejects empty entries, any rec.ok===false, and final
    pendingDay without space entry. Span anchor = live
    plannerTiming.cutsceneAnchorFrame else sessionStartFrame (or
    opts.anchorFrame); end = spaceEntryRecord.frame when seen else last action
    endFrame (or opts.runEndFrame). noSpace warning if no space entry. Cutscene
    intervals come from csStats.records + current clipped to the span (or
    opts.cutsceneIntervals), sorted/merged; each split's frames split into
    cutsceneFrames (overlap) and normalFrames, nominalMs = cutsceneFrames*1000/
    24 + normalFrames*1000/65. Boundaries are entry endFrames clamped to
    [prev, runEnd] for non-last entries and final boundary = runEnd, so the
    final DAY reaching space covers flight through space entry; splits are
    contiguous and sum to baselineFrames = runEnd-anchor. Each split carries
    key (index), index, label, line, type, kind, heuristicWeight,
    start/endFrame, frames, cutscene/normal frames, nominalMs,
    cumulativeFrames/cumulativeNominalMs, children texts, dayReachedSpace.
    recordedWallMs = opts or spaceEntry.relMs/last elapsed (display only).
  - splitMaxBurnFrames(diffMs, strict): strict requires diff>eps and returns
    largest k with k*normalMs < diff, with tolerance 1e-9*max(1,r) around
    positive integers reducing to k-1 so an exact boundary stays strictly
    under; non-strict allows diff>=-eps and promotes near-integer to exact k.
    Exact-at-target strict is infeasible; non-strict exact gives k=0.
  - computeHumanSplits(opts): target/strict/weighted from opts or controls;
    parse target then timeline; effective weight via opts.weights array/object,
    live splitGenerator.weights, or heuristic; measure =
    max(1,split.frames) x weight (weight 1 unweighted); all-zero weights fall
    back uniform 1 with fallbackUniform note. allocateSplitBurnBudget uses
    floor quotas + largest fractional remainders (ties lower index, positive
    measures only) so burnFrames sum exactly to maxBurnFrames. Sets sharePct,
    burnFrames, cumulativeBurnFrames, splitFrames/splitMs; finalFrames/finalMs,
    spareMs. Builds text:
      HUMAN SPLITS header; TAS baseline (frames, nominal, normal/cutscene
      frames, recorded wall); Run span anchor -> space entry/last end; FRAME
      BUDGET "player can lose K normal frames ... (K+1 would be time (>=/>
      target))" or infeasible "0 normal frames can be lost - ... above/exactly
      at target"; Distribution line (unweighted/weighted, allocated K/K,
      planned final + spare); per split "#N label - TAS Ff (time) | burn Bf |
      split Sf at cumulative time [cumulative burn Cf]" + child "weight xW
      (kind, applied|unweighted) | risk R | share P% | TAS cum Ff (time)" +
      original timing children; FINAL baseline+burn line. Returns rich result
      object (ok,targetInput,targetMs,targetText,targetRelation,strict,
      relation,weighted,fallbackUniform,feasible,maxBurnFrames,burnBudget,
      allocatedBurnFrames,nextFrameMs,atTarget,shortfallMs,spareMs,
      baselineFrames,baselineNominalMs,baselineNormalFrames,
      baselineCutsceneFrames,recordedWallMs,anchorFrame,anchorKind,
      runEndFrame,noSpace,spaceEntry,finalFrames,finalMs,splits,text).
  - renderSplitGeneratorFromTiming() hooked at end of renderPlannerTimingUi;
    signature over anchor, live space frame/relFrame, entries
    index/type/label/line/endFrame/ok/dayReachedSpace/pendingDay/child count.
    On change (new entries, timing updates, reset) rebuilds meta/weights
    preserving matching key+label+kind weights for appended entries, resets
    log/result/stats, renders weight rows and shares, updates idle stats (e.g.
    "splits: idle | 4 splits ready | TAS 17f = 0:00.287 nominal"). Weight row
    input updates weights/shares; change normalizes and auto-regenerates when
    a result exists. renderSplitResultUi fills #splitStats/#splitLog; synthetic
    compute/generate with entries does not touch live UI unless updateUi:true.
  - Wiring in wire(): Generate button and Enter in #splitTarget call
    generate and set status ("Human splits generated: ... frames can be lost
    ..." or "TAS baseline does not meet target ..." / "Human splits failed:
    ..."); Copy copies #splitLog + #splitStats; Reset weights restores
    heuristic values, re-renders, auto-regenerates; #splitStrict/#splitTarget
    change, #splitWeighted change, and committed weight edits auto-regenerate
    when lastResult exists. window.tas APIs added: parseSplitTargetTime(raw),
    computeHumanSplits(opts), generateHumanSplits(opts), getHumanSplits().
- Verification:
  - probe-split-pure.js (headless Edge, synthetic via computeHumanSplits):
    all 9 checks passed, no page errors: parse formats/errors; exact boundary
    13f baseline = 0.200s strict infeasible/non-strict max 0; 10f baseline
    target 0.200s strict max 2 vs non-strict max 3, 0.2001s strict max 3;
    2 cutscene + 8 normal baseline = 2*1000/24+8*1000/65; contiguous 2+2+2+20
    split timeline (final DAY extended 106->126 to spaceEntry 126, baseline 26,
    cutscene 2/normal 24, baseline 0.452s); weighted measures [0,2,1,1] with
    zero-weight split gets 0 burn while total sums to max; all-zero weights
    uniform fallback; infeasible target over gives feasible:false/0 burn;
    empty/failed/bad-target errors.
  - probe-split-ui.js (headless Edge, local p17 web + p15 SWF, real
    Start 200k 1 fast / Launcher buy slingshot / END / DAY slingshot hold35
    run with test teleport to exact space entry): all 14 checks passed, no
    page errors. Panel is a collapsed DETAILS directly after Planner Action
    Timing, default controls/values, API functions present, version tag p17.
    Run: 4 entries (Start 35->50, buy 50->52, END 52->54, DAY1 54->62
    dayReachedSpace; anchor frame 47, space frame 64, relFrame 17); weight
    rows #1 0.5, #2 2, #3 1.5, #4 1 (disabled unweighted, shares
    17.6/11.8/11.8/58.8%), idle stats "4 splits ready | TAS 17f = 0:00.287
    nominal". Default 5.000 strict: baseline 1 cutscene + 16 normal =
    0:00.287, **306 normal frames can lose** (307 -> 0:05.010 >= target),
    final 0:04.995 spare 0.004s, splits burn 54/36/36/180 cumulative 306,
    text includes "simulated input: slot click -> item click", DAY "launcher
    fire: 25 game frames (805 ms)...", "day reached space (SpaceStage started
    at SWF frame #64)" and FINAL; stats row matches. Toggling Weighted on
    enabled rows and auto-regenerated: burn 25/66/50/165, shares
    8.1/21.6/16.2/54.1%; setting #2 weight 0 auto-regenerated with split 2
    burn 0/share 0.0% while total remained 306; Reset weights restored
    defaults and burn 66 for split 2. Toggling Strict off auto-regenerated
    "target <= 0:05.000 (at or under)" relation <=; invalid target "nope"
    showed SPLIT GENERATION ERROR + API result null; target 0.001 gave
    feasible:false, 0 burn, "+0:00.286 over", "target NOT met by TAS" and
    "FRAME BUDGET: 0 normal frames can be lost"; Enter in target with
    0:05.000 regenerated strict unweighted 306f; Copy set status "Human
    splits copied." Panel screenshot visually confirmed layout (~460x924,
    weights scrollable).
  - Docs updated: README.md (right-sidebar list + Human Split Generator
    bullet), COMMANDS.txt (right-sidebar list + dedicated HUMAN SPLIT
    GENERATOR section covering controls, span/baseline, budget math,
    distribution/splits/output, JS API), TECHNICAL.txt (right-sidebar list +
    implementation/verification subsection before Frame Lag Tracker),
    STATUS.md this section. PACK_REPORT.md SWF hash unchanged from p15.
- Limitations / caveats (also documented in UI/docs):
  - Burned frames are costed as normal 65 fps frames (15.385 ms); actual
    missed cutscene frames run at 24 fps (41.67 ms, 2.71x cost), so weighted
    allocations to cutscene-skip splits underestimate wall cost. Split targets
    use nominal baseline time; recorded wall time is informational only
    because Ruffle/harness pacing jitter can be large (e.g. headless run
    recorded 0:06.067 wall for 0:00.287 nominal/17 frames).
  - The baseline assumes cutscene frames from csStats records clipped to the
    run span; if cutscene records are reset/unavailable during a run, all
    frames are treated as 65 fps normal frames.
  - One split per Planner Action Timing entry (no per-DAY subphase splitting,
    no automatic major-checkpoint grouping); weights are multipliers on
    max(1, split frames), not direct percentages. Current UI uses the latest
    planner timing session and does not persist weights/target across reloads.

## Input packing multi-input numeric upgrades/downgrades (wheel + quick arrow + side +/-) + planner rewrite recommendations (2026-12-18, verified)

- Requirements:
  1. Implement the verified scroll-wheel + quick-upgrade-button same-frame
     finding into Input packing, and check whether the side UpgradeBar
     upgrade button works too when a slot is selected. Implement all verified
     combinations to speed up specific numeric upgrades/downgrades where
     `max` does not buy the desired amount.
  2. Add a planner recommendation feature that suggests a faster rewrite of
     the same action. For example `Launcher Buy Russian Roulette` followed by
     `Launcher upgrade 9`: show a transparent red box over the two commands;
     right-click the box shows `Change to: <suggested commands> will save X
     frames, Apply?`, gray `press enter to apply`, and a concise caveat
     (e.g. `Assuming Launcher over-levels are disabled or less than 1
     over-level is affordable, ...`). Enter applies the rewrite.
- Stock control investigation (headless Edge synthetic mouse/wheel probes with
  live TAS_shop slot state reads; source Slot.as/QuickUpgradeButton.as/
  QuickDowngradeButton.as/ShopEngine.as):
  - With Coil level0 in the Launcher slot, UpgradeBar closed (default menu
    screen): `MOUSE_WHEEL` over the slot followed in the same JS task/frame by
    a click on the slot quick-upgrade arrow (188,302) applied **2 levels in one
    frame** (0->1->2, cash 7523->7513->7500, f0=f1); arrow click alone +1.
    `Slot.onWheel` and `QuickUpgradeButton.onQuickUpgradeClick` both call
    `Slot.quickUpgrade -> ShopEngine.upgradeItem(this)` synchronously with no
    per-frame cooldown.
  - With UpgradeBar open / slot selected (also verified with a DIFFERENT slot
    selected, e.g. Stage 1 UpgradeBar open while target is Launcher Coil;
    wheel/arrow first triggers `quickUpgradeBarCheck` switching selectedSlot to
    target): side UpgradeBar `+` click (824,518) calls
    `signalPlusClick -> ShopEngine.upgradeItem(null)` on selectedSlot and
    applies +1 alone; wheel + side `+` = +2 in one frame; arrow + side `+` =
    +2; **wheel + arrow + side `+` = +3 levels in one frame** (0->3, cash
    7523->7477, f0=f1=168). With a different slot selected, target wheel+arrow+
    side+ also applied +3 (f0=f1=135).
  - Downgrades: side UpgradeBar `-` click (615,518) calls
    `signalMinusClick -> ShopEngine.downgradeItem(null)`; alone on level3
    reduced to level2 in one frame; `wheel down over slot + side -` applied
    **2 downgrade levels in one frame** (3->1, f0=f1=140) both with same slot
    and different slot selected. Repeated scans of the launcher slot area found
    no clickable slot quick-downgrade target, so unselected downgrade
    conservatively uses wheel-down notches at 1 level/frame.
- JS/Input packing changes (`web/tas.js`):
  - Added `buildInputPackingPanelStates(lines)`: deterministically simulates
    UpgradeBar open/closed per planner line from stock real-input UI
    transitions, starting closed/default menu screen; `buy`, swap
    `sell -> replacement`, and `copy` end with UpgradeBar shown/open (buy item
    click / replacement click / copy drop); direct `sell` opens BuyBar/hides
    UpgradeBar (panel closed); quick wheel/arrow upgrade/downgrade leave a
    closed panel closed or keep/switch an already-open panel; non-shop
    START/END/DAY/OPEN PACK lines reset closed.
  - Added `shopMultiInputQuickPlan(cmd, baseRp, panelOpen)`:
    upgrade perFrame = panelOpen ? 3 : 2; downgrade perFrame = panelOpen ? 2 :
    1; rounds = ceil(levels / perFrame); plan applied only when rounds <
    normalFrames. Effective steps strings show the actual multi-input mode
    (wheel + quick arrow / + side + button, or wheel down + side - button /
    wheel only) and `xN levels -> R frames`; normalFrames remains base N.
  - `shopPackingBaseInfo(cmd, baseRp, {panelOpen})` now uses that plan for
    numeric upgrade/downgrade slot descriptors: rounds/effectiveFrames =
    effective frames, `rp` effective plan, normalFrames base N, flags
    quickMultiInput/levelInputsPerFrame/panelOpen. `buildInputPackingSchedule
    (lines, panelStates)` passes per-line panel state; quick lines in a block
    containing a host UI line are recomputed conservatively with
    panelOpen=false (host click/reveal frames can hide UpgradeBar).
  - `inputPackingSoloPlanIfAny(cmd, baseRp, {panelOpen})` now also returns
    effective multi-input plans for non-packed solo numeric upgrade/downgrade
    lines (previously only solo quick sells). Solo line metadata
    `inputPackingSolo:{kind:"quickMultiInput",action,frames,normalFrames,
    levelsPerFrame,panelOpen}` and child note `input packing: multi-input
    numeric <upgrade|downgrade> (up to K levels/frame with ...; N -> F
    frames)`. `runPlannerLines` builds panelStates and passes them to both
    schedule builder and solo helper; existing solo quickSell metadata unchanged.
  - SHOP_ITEM_CATALOG entries now include `maxLevel` from Registry.addEntry
    (92 entries; kickstarter maxLevel 8) for the recommendation engine.
- Planner rewrite recommendation UI (`web/tas.js`, `web/index.html`,
  `web/style.css`):
  - Markup: wrapped planner textarea in `<div id="plannerTextWrap"
    class="planner-text-wrap">` with `#plannerRecOverlay` (pointer-events:none
    transparent overlay) and `#plannerRecPopup` (hidden popup); planner format
    hint now lists `copy` and notes right-click red boxes + Enter apply.
  - CSS: `.planner-text-wrap`, `.planner-rec-overlay`, `.planner-rec-box`
    (red transparent `rgba(255,40,40,0.16)` with red border), `.planner-rec-
    popup` (dark red-bordered window), `.rec-main`, `.rec-hint`/`.rec-caveat`
    gray small text.
  - `computePlannerRecommendations()` scans adjacent planner textarea lines for
    plain `<slot> buy <item>` followed by `<same slot> upgrade <N>` (numeric
    N > 0 and N <= catalog item maxLevel). Suggests `<slot> buy <item> max`
    plus, when `D = maxLevel - N > 0`, `<slot> downgrade <D>`; original/
    suggested frame estimates use current Input packing setting: buy frames =
    2 + scroll frames; numeric upgrade = `ceil(N/3)` when packing (buy leaves
    UpgradeBar open) else N; numeric downgrade = `ceil(D/2)` when packing
    (UpgradeBar open) else D; recommendation shown only when savings > 0.
    Caveat text: `Assuming <Slot> over-levels are disabled or less than 1
    over-level is affordable, and buy max can afford level <maxLevel>.`
  - `renderPlannerRecommendBoxes()` measures textarea font line-height,
    padding, border and scrollTop and positions `.planner-rec-box` elements
    over the matched line pairs (data recIndex/startLine/endLine, title
    `Right-click for a faster planner rewrite`); `initPlannerRecommendations`
    wired in `wire()` refreshes on input/change/scroll/resize/ResizeObserver,
    realisticShopTimings/inputPacking/overlevelsOff/overlevelsLevel change, and
    right-click contextmenu on the textarea re-renders boxes then hit-tests
    stored client rects so programmatic Load File/Clear/Add DAY/PACK line edits
    are current. plannerClear/plannerLoadFile/addDayLine/addPackLine also call
    `refreshPlannerRecommendations()` explicitly.
  - Right-clicking a recommendation box opens `#plannerRecPopup` with main
    text `Change to: <suggested lines joined by ' | '> will save X frame(s),
    Apply?`, gray hint `press enter to apply`, and gray caveat line. While open:
    Enter (document capture keydown), clicking the popup, or clicking Apply
    applies; Escape or outside mousedown closes. `applyPlannerRecommendation()`
    replaces the two raw lines with the suggested one/two lines preserving EOL,
    dispatches input, refreshes boxes, focuses textarea and sets status
    `Planner recommendation applied: <suggested> (saves X frames)`.
  - JS API added to `window.tas`: `getPlannerRecommendations()`,
    `applyPlannerRecommendation()`, `refreshPlannerRecommendations()`,
    `hidePlannerRecPopup()`.
- Tooltip/web version: `#inputPacking` tooltip updated to explain multi-input
  numeric upgrades/downgrades (2 unselected / 3 selected upgrade levels/frame;
  2 selected / 1 unselected downgrade levels/frame; host-block conservative
  counts; Stage1 upgrade2 =1f; 3-level frame with side button; recommendation
  overlay/right-click/Enter/caveat) while retaining the requested quick-sell
  recommendation text. `web/index.html` CSS/JS version query bumped to
  `beta20261218p16`. SWF is unchanged from p15 (no MainMenu changes this
  round): `swf/LtF3_tas_beta.swf` **59,904,805 bytes**, SHA256
  `25D32335EEC2F02405FF335CCB97C01F78F59486A1715B65543A1FD6C62E754A`.
- Docs updated: `COMMANDS.txt` INPUT PACKING section (multi-input rules/panel
  state simulation, effective round counts, updated examples 1/2/5/6, solo
  quickMultiInput reporting, multi-input stock probe basis, recommendation UI
  section/API/caveat); `README.md` Input packing bullet updated + new Planner
  rewrite recommendations bullet; `TECHNICAL.txt` input packing implementation
  updated with multi-input helpers/probes/recommendation implementation;
  `STATUS.md` this section; `PACK_REPORT.md` SWF hash unchanged from p15.
- Verification (headless Edge local server p16 web + p15 SWF; no page errors):
  - `probe-multiinput-pack.js`: setup fresh save through Day2; solo `Launcher
    upgrade 3` packing true = 2 frames vs 3f unchecked, solo child
    `{kind:"quickMultiInput",frames:2,normalFrames:3,action:"upgrade",
    levelsPerFrame:2,panelOpen:false}` and steps `scroll-wheel over slot +
    slot quick-upgrade arrow click (up to 2 levels/frame) -> x3 levels -> 2
    frames`; `Launcher buy coil` (2f) + `Launcher upgrade 2` packing true =
    2f + 1f with solo child levelsPerFrame3 panelOpen true; `Launcher buy coil
    max` (2f) + `Launcher downgrade 2` = 2f + 1f with solo child
    levelsPerFrame2 panelOpen true, action downgrade, steps `scroll-wheel down
    over slot + side UpgradeBar - click (up to 2 levels/frame) -> x2 levels ->
    1 frame`; `Launcher buy slingshot` + `Stage 1 upgrade 3` packed host block
    = 2 lines packed **2f vs 5f** (host 2f, slot upgrade steps conservative
    `up to 2 levels/frame`, alloc 2f+0f); packing false `Launcher upgrade 3` =
    3f base `quick upgrade arrow click x3`; statuses all OK.
  - `probe-rec-ui.js`: `Launcher Buy Russian Roulette\nLauncher upgrade 9`
    produces one recommendation with targetLevel9, downgradeLevels1 (item
    maxLevel10), replacement lines `Launcher Buy Russian Roulette max` /
    `Launcher downgrade 1`; unchecked origFrames11/newFrames3/saveFrames8; with
    Input packing checked origFrames5/newFrames3/saveFrames2; one red box
    rendered over the two lines (848x33.6px); right-click opens popup with main
    text `Change to: Launcher Buy Russian Roulette max | Launcher downgrade 1
    will save 8 frames, Apply?`, hint `press enter to apply`, caveat `Assuming
    Launcher over-levels are disabled or less than 1 over-level is affordable,
    and buy max can afford level 10.`; pressing Enter replaces the textarea
    with the two replacement lines, popup hides, recommendations clear, status
    reports `Planner recommendation applied: ... (saves 8 frames)`; no page
    errors. (Note: item base maxLevel is 10, so the data-driven suggestion is
    downgrade 1 for target 9; caveat documents the over-level assumption.)
  - Existing `probe-input-packing.js` regression expected frames unchanged
    (FUSED 3 lines 2f vs6f, PAIR 2 lines2f vs4f, same-slot 1f+1f no pack);
    rerun after p16 changes to confirm steps/report wording.

## Input packing END overlap + quick-sell optimizations + copy shop action (2026-12-18, verified)

- Requirements:
  1. Integrate the same-frame Ready/Enter ordering finding into **Input
     packing**: save 1 frame at the end of a shop sequence when END follows
     shop lines, and explain it in the INPUT PACKING section/tooltip.
  2. Apply the Ctrl quick-sell findings under Input packing (same-frame
     double-click 1-frame sell, grouped quick sells, carry-over single
     Ctrl-click after a same-slot swap) and add tooltip guidance: "quick
     selling items can be grouped together to save on inputs and frames. The
     first ctrl-click makes a 500 ms window where this is possible, so if
     you're selling multiple items in a single shop sequence, put those sales
     as close together as you can."
  3. Add `<copy>` as a shop planner action using sell-replacement-like syntax:
     `Stage 1 copy -> Stage 2`.
  4. Investigate whether one frame can contain both a scroll-wheel upgrade
     signal and a press on the small green quick-upgrade button.
- SWF changes (`tools/keyboard-menus/src/gui/MainMenu.as`, rebuilt on remote
  via `tools/build-tas-beta.ps1`):
  - Added `TAS_shop` action `copy`: `TAS_shop("copy", sourceSlot, "", targetSlot)`.
    Validates non-empty source, known/different target slot, unlocked empty
    target, same slot type; records before target id/cash and calls the stock
    `ShopEngine.duplicateItem(source, target)` (same method as Shift+drag
    drop). Detects success by target id changing from empty (also works for a
    zero-cost level-0 copy); returns `err|msg=Cannot copy ... (not affordable
    or copy failed): cost=... cash=...` when unchanged. Success response:
    `ok|action=copy|slot=<source>|from=<source>|to=<target>|sourceId=<id>|
    sourceLevel=<L>|id=<id>|name=<name>|level=<target>|maxLevel=<M>|partial=0/1|
    cost=<cash spent>|cash=<final>` (`partial=1` when target level < source
    level because cash ran out). No state/cash/item fields are written
    directly; only stock `duplicateItem` (which calls `buyItem(entry,true)` +
    `upgradeItem2` per source level, charges the same base+upgrade cost, and
    selects the target/opens its UpgradeBar) runs.
  - Rebuilt SWF: `swf/LtF3_tas_beta.swf` **59,904,805 bytes**, SHA256
    `25D32335EEC2F02405FF335CCB97C01F78F59486A1715B65543A1FD6C62E754A`
    (remote build + local Get-FileHash match). `PACK_REPORT.md` updated. Web
    version query bumped to `beta20261218p15` (`web/index.html` style/tas.js
    query links).
- JS/UI changes (`web/tas.js`, `web/index.html`):
  - `parseShopLine`: accepts action `copy`; syntax `<source slot> copy ->
    <target slot>` / `=>`; validates target slot name, rejects missing target
    (`copy requires a target slot (e.g. Stage 1 copy -> Stage 2)`), unknown
    target (`copy target unknown slot ...`), extra argument tokens, and same
    source/target slot (`copy source and target slots must differ: ...`).
    Canonicalizes `stage1`/`boost2` target to `stage 1`/`boost 2`.
  - `realisticShopCommandPlan` for copy: **1 frame**, `baseFrames=1`, steps
    `shift+drag copy -> <target>`; copy is a `host` in input packing with
    conflict slots `[source,target]`.
  - `runShopPlannerCommand`: passes `arg2 = cmd.replace` for copy; status
    `"<source> copy -> <target> OK (<name> level L/M, copied from level S[,
    partial (source level not fully affordable)], cost $C, cash $X)"`.
  - Input packing scheduler (`shopPackingBaseInfo`, `buildInputPackingSchedule`,
    `inputPackingSoloPlanIfAny`):
    * Hosts: buy, swap (`sell -> replacement`), copy. Hosts keep effective
      frames (buy/swap 2+scroll; copy 1), run sequentially, never collapse;
      host+slot conflict checks all host slots (copy checks source and target).
    * Quick sells: direct `sell` is a `slot` quick action with rounds=1,
      effectiveFrames=1, effective steps `ctrl+slot click 1 + ctrl+slot click 2
      (quick sell, same frame)` and conservative normalFrames=2. Solo direct
      sells outside packed blocks use `inputPackingSoloPlanIfAny` (1f,
      `inputPackingSolo` note). Different slots' quick sells pack in parallel
      rounds (two sells = 1f vs 4f normal).
    * Carry-over: a direct sell immediately following a same-slot swap host is
      converted to kind `carry`, rounds=0, effectiveFrames=0, normalFrames=2,
      steps `single ctrl+slot click (carry-over quick sell, reuses previous
      swap Ctrl+click 500 ms window)`; it attaches to the swap host without
      splitting/adding rounds and costs 0 extra frames (saves one click + two
      frames vs swap + separate sell conservative timing).
    * `normalFrames`/`groupNormalFrames` remain conservative unpacked realistic
      sums (direct sell/carry count 2f each) so packed savings include
      quick-sell/carry optimizations; `hostFrames`, `roundsBySlot`,
      `maxSlotRounds`, `groupFrames=max(hostFrames,maxSlotRounds)` extended for
      quick-sell rounds and copy hosts.
    * Frame allocation: greedy in line order up to effective frames for normal
      blocks; for blocks whose next non-empty line is END, reserve 1 frame for
      the last line (earlier lines capped at remaining-1, last line receives
      remaining >= 1) so every shop transaction executes by the block's final
      input frame before the overlapped Enter while recorded shop line
      durations still sum to groupFrames.
  - END overlap implementation:
    * Extracted `plannerPressEnterKey()` and `plannerPrepareEndNextDay(lines,
      endIndex)` (RNG arm + DAY config pre-arm logic shared with normal END).
    * In the shop branch, when `endOverlapEligible` (input packing + realistic
      timings on, next non-empty line is END) and the stock TAS_shop
      transaction succeeds: prepare the next DAY (if any) first; on error store
      `plannerEndOverlapState.error` and do not press Enter (shop succeeds, END
      fails next with the original error); otherwise set
      `tasRunPhases.endCommand = csStats.frame` if unset and call
      `plannerPressEnterKey()` in the SAME accepted frame/JS task as the shop
      transaction (shop input first, Enter second). Record
      `plannerEndOverlapState={targetIndex,preEntered:true,pressedFrame}`. The
      shop line still waits its normal final rendered frame (now progress
      screen) and records its normal allocated duration.
    * END branch consumes state: error -> original END failure; preEntered ->
      skip next-DAY pre-arm and call `plannerEndCommand({firstEnterDone:true})`
      which no longer presses Enter in the shop (waitScreen handles
      progress/game events), then only presses the progress-screen Enter,
      taking **1 frame instead of 2**. Records
      `currentAction.inputPackingEndOverlap={pressedFrame,savedFrames:1}`.
      Normal END without packing is unchanged.
    * `plannerTimingRecordAction`/`renderPlannerTimingUi`: child notes for
      carry `[carry-over quick sell: single Ctrl+click]`, solo quick sell
      `input packing: same-frame Ctrl double-click quick sell (1 frame vs 2)`
      with `inputPackingSolo:{kind:"quickSell",frames:1,normalFrames:2}`, and
      END overlap child `input packing: first Ready/Enter pressed on the
      previous shop line's final input frame (shop input first, Enter second;
      1 frame saved)` with `inputPackingEndOverlap:{pressedFrame,savedFrames:1}`
      and head marker `[END overlap: -1f]`. Existing packed tags/children/API
      fields preserved; `inputPacking.kind` can now be `host`, `slot`, or
      `carry`.
  - Tooltip/title (`web/index.html` #inputPacking): rewritten to explain END
    overlap, same-frame quick-sell 1f, grouped quick sells, same-slot swap
    carry-over single Ctrl-click, copy 1-frame host packing, updated examples,
    and includes the requested quick-sell recommendation text verbatim
    (lowercase "quick selling items can be grouped together to save on inputs
    and frames. The first ctrl-click makes a 500 ms window where this is
    possible, so if you're selling multiple items in a single shop sequence,
    put those sales as close together as you can."). Realistic timings label
    tooltip notes copy = 1-frame Shift+drag copy.
- Docs updated: `COMMANDS.txt` SHOP section (copy syntax/rules/fields/errors,
  copy=1f realistic timing, quick-sell/END overlap notes) and dedicated INPUT
  PACKING section (new rules, carry/quick-sell/END overlap, allocation reserve,
  updated examples 9-13, reporting/API fields, tooltip recommendation quote,
  stock basis/probes); `README.md` shop actions, realistic timings, input
  packing and real-input measurement bullets; `TECHNICAL.txt` TAS_shop copy
  action, realistic copy formula, full new input packing implementation and
  verified examples; `PACK_REPORT.md` SWF size/hash; `STATUS.md` this section;
  `web/index.html` version query `beta20261218p15`.
- Verification (headless Edge local server with rebuilt SWF):
  - `node --check web/tas.js` passed.
  - `probe-packing-p2.js`: solo quick sell unchecked = 2f (`ctrl+slot click 1
    -> ctrl+slot click 2 (quick sell)`); packing true = 1f with solo child and
    `inputPackingSolo:{kind:"quickSell",frames:1,normalFrames:2}`; two quick
    sells Launcher + Stage 1 packing true = packed 2 lines 1f vs 4f (line1 1f,
    line2 0f) both sold; Launcher `sell -> coil` + `Launcher sell` packing
    true = packed 2 lines 2f vs 4f (swap host 2f, carry 0f with single
    Ctrl-click step and child suffix), both OK (Coil sold); Launcher buy coil +
    END packing false = buy 2f + END 2f, packing true = buy 2f + END 1f with
    head `[END overlap: -1f]`, child note, `inputPackingEndOverlap:
    {pressedFrame,savedFrames:1}`, progress/game reached, no page errors.
  - `probe-pack-end.js`: two quick sells + END + DAY packing true = Launcher
    sell 0f + Stage 1 sell 1f (packed 2 lines 1f vs 4f) + END 1f (overlap,
    pressedFrame=823) + DAY pre-armed/completed OK (emptyLauncher), all
    statuses OK; Launcher buy slingshot + Stage 1 upgrade 1 + END packing true
    = host 1f + slot 1f (packed 2 lines 2f vs 3f) + END 1f overlap, total 3f
    from first shop input to game, statuses OK (cash $5->$0). No page errors.
  - `probe-copy.js`: Stage 1 copy -> Stage 2 unchecked = 1f, both slots
    Balloon level 2, cost $26, cash 7533->7491 (source unchanged); copy +
    `Launcher upgrade 1` packing true = packed 2 lines 1f vs 2f, both OK
    (target Balloon level 2, launcher Coil level 1); API errors verified:
    same slot, locked target stage 3, stage->boost type mismatch, non-empty
    target, empty source; shorthand API `copy` stage1 -> stage2 works; planner
    parse errors verified (missing target, unknown target, same slot); Stage 1
    copy -> Stage 2 + END packing true = copy 1f + END 1f overlap, game screen
    reached. No page errors.
  - `probe-input-packing.js` regression: original FUSED 3 lines 2f vs 6f,
    PAIR downgrades 2f vs 4f, same-slot no packing results unchanged.
  - Regression probes passed on p15: `test-realistic-quick.js` (buy2f /
    upgrade1 1f / sell2f; same without START), `test-plan-after-day-fixed.js`
    (START + buy + END + DAY + return shop + sell + buy OK, no errors),
    `test-buy-max.js` (ALL BUY MAX CHECKS PASSED), `test-sidebar-dropdowns.js`
    (collapsed details/toggle/old report hidden/no errors).
  - Scroll-wheel + quick-upgrade-button investigation (answer to user question,
    `probe-investigate-wheelbtn.js`): after buying Coil (level 0, cash 40),
    dispatching a `MOUSE_WHEEL` event over the launcher slot followed in the
    same JS task/frame by a synthetic click on the small green quick-upgrade
    button (188,302) applied **two levels in one SWF frame** (after wheel
    level 1/cash 30, after click level 2/cash 17, f0=f1=835); arrow click then
    wheel also applied two levels in one frame (f0=f1=837); two arrow clicks in
    one task also applied two levels. Stock `Slot.onWheel` and
    `QuickUpgradeButton.onQuickUpgradeClick` both call
    `Slot.quickUpgrade -> ShopEngine.upgradeItem(this)` synchronously with no
    per-frame cooldown, so the game accepts both in one frame. This was left
    outside the current 1-quick-step-per-slot-per-frame input-packing model
    (existing examples/tests unchanged) and is documented here as a verified
    possible future optimization.

## Completed-bonus-shop over-levels off + specific per-category over-level bonus levels (2026-12-17, verified)

- Requirements:
  1. `#overlevelsOff` ("Turn off over-levels" checkbox) must not use the
     game's base Bonus shop upgrades `Off` setting (which disables bonus shop
     buffs too). Instead it should keep a completed bonus shop active, just
     with the over-level bonus shop upgrades not leveled up, so Shift+click
     upgrade max buys the valuable base levels without spending money/frames
     on over-levels.
  2. Add an extra input under the unlock settings to set over-levels to a
     specific level, with an option to set each over-level category
     individually.
- SWF changes (`tools/keyboard-menus/src/gui/MainMenu.as`, rebuilt via remote
  `tools/build-tas-beta.ps1`):
  - Added `TAS_profile` actions `overlevelset`, `overlevelstate` (alias
    `bonusoverlevels`) plus helper methods `tasOverLevelAvail`,
    `tasSetBonusItemLevel`, `tasCompleteNonOverlevelBonusItems`,
    `tasOverLevelStateSuffix`, `tasParseOverLevelValue`.
  - `overlevelset` always sets `ProfileState.optionBonusUpgradesMode = "On"`
    (bonusBuffsOn/overLevelsOn true; never the stock Off mode), maxes all 20
    non-over-level bonus shop items (`bonusMoney`, `bonusInterest`,
    `bonusStagePower`, `bonusBoostPower`, `bonusStageFuel`, `bonusBoostFuel`,
    `bonusImpact`, `bonusBpPerDay`, `bonusLaunchPower`, `bonusWind`,
    `bonusDrag`, `bonusLessObstacles`, `bonusBetterStart`, `bonusSpeed`,
    `bonusGravity`, `bonusVCR`, `bonusPowerEarninator`,
    `bonusPowerFloatifier`, `bonusPowerSpeedifier`, `bonusPowerSmashifier`) to
    `level=bonusUnlockedLevel=103` (completed bonus shop), and sets the four
    over-level bonus shop items to chosen levels (also level and
    bonusUnlockedLevel):
      - Body & Launcher = `bonusOverBodiesAndLaunchers` (Golden Wrench)
      - Stage = `bonusOverStages` (Golden Hammer)
      - Boost = `bonusOverBoosts` (Golden Pliers)
      - Bonus items = `bonusOver` (Golden Scope)
  - Spec forms for `a`: blank/state/get -> read-only; `off|none|disabled|0` ->
    all 0; `max|on|default|stock|complete` -> all 10; single number 0-10 ->
    all; `cat=value` pairs separated by `;` or `,` -> e.g.
    `body=0;stage=2;boost=0;bonus=0` (unspecified categories retain current
    levels; category aliases body/launcher/bodies/bodylauncher,
    stage/stages, boost/boosts, bonus/bonuses/bonusitems, all; values clamp
    0..103 in SWF, <0 ->0).
  - Over-level item level L maps in stock `GameStateItem.overLevelsAvailable`
    to `statPower` with defined levels 0->0, 3->30, 10->100 and linear power
    1 => 10*L for L 0..10, clamped at 100 above 10. Level 0 gives
    `overLevelEnabled` false and 0 available over-levels, so Shift+click
    upgrade max stops at base maxLevel; level L gives 10*L over-levels in
    that category. Because option mode stays On, `overLevelsOn` and
    `bonusBuffsOn` are true, so the 20 completed bonus items keep their full
    maxed effects even with Golden Scope level 0 (and completed bonus shop UI
    intact).
  - Response/state suffix: `ok|bonusUpgrades=On|overLevels=1/0|
    bonusBuffs=1/0|overBody=<lvl>|overStage=<lvl>|overBoost=<lvl>|
    overBonus=<lvl>|overBodyAvail=<n>|overStageAvail=<n>|overBoostAvail=<n>|
    overBonusAvail=<n>|bonusShopComplete=1/0`; appended to standard
    `TAS_profile("state")` and legacy `bonusupgrades`/`overlevels` returns.
    Legacy stock mode actions remain for API compatibility.
  - Rebuilt SWF: `swf/LtF3_tas_beta.swf` **59,903,081 bytes**, SHA256
    `0347FC4E6B7190C161A98951B040E8AE32C1FD276D6D33462E6065AF10BDBE6C`
    (downloaded/local Get-FileHash match). `PACK_REPORT.md` updated. Web
    version query bumped to `beta20261217p14`.
- JS/UI changes (`web/tas.js`, `web/index.html`):
  - `#overlevelsOff` label updated to **Turn off over-levels (completed bonus
    shop, level 0)**; tooltip explains it does not use Bonus shop upgrades
    Off, keeps option mode On/completed bonus shop/buffs active and sets all
    four over-level bonus items to 0 so Shift+click max stops at base max.
  - Added row under the unlock settings controls:
    - `#overlevelsLevel` **Over-level bonus level (0-10)** (default 10 =
      100 over-levels each)
    - `#overlevelsPerCategory` **Set each category individually**
    - hidden `#overlevelsPerCategoryInputs` span with `#overlevelsBody`
      (Body & Launcher), `#overlevelsStage`, `#overlevelsBoost`,
      `#overlevelsBonus` (0-10, default 10; hidden/disabled unless per-category
      checked)
    - `#overlevelsStatus` summary of effective levels/available over-levels
      plus completed-bonus-shop note.
  - `web/tas.js`: added `OVERLEVEL_STORAGE_KEY =
    'ltf3_tas_overlevel_settings_v1'`, `overlevelSettings` load/save,
    `overlevelClamp` (0-10), `effectiveOverlevelLevels` (checked
    #overlevelsOff forces all categories 0; otherwise per-category inputs or
    master level), `overlevelSpecString`, `overlevelEffectiveSummary`,
    `syncOverlevelUi`, `initOverlevelUi` (wired after
    initUnlockAndScrollUi). Changing any level >0 auto-unchecks
    #overlevelsOff; changing master level syncs category values when not in
    per-category mode. UI changes persist and call applyProfileSetup when
    bridge connected; `window.tas.getOverlevelSettings()` returns stored +
    effective settings.
  - `applyProfileSetup`: replaced `tasProfileCall('bonusupgrades',
    'Off'|'On')` with `tasProfileCall('overlevelset',
    'body=..;stage=..;boost=..;bonus=..')`; status reports
    `bonusShopUpgrades=On (completed bonus shop; overBody=.. ... avail=...),
    overlevelsOff=<bool>, overlevelLevels=b/s/bo/bn`; return includes
    `bonusMode:'On'`, `overlevelsOff`, `overlevelLevels`. Applies on bridge
    connect, checkbox/input changes, Apply Profile Setup, and before planner
    START/direct lines.
  - Old wire-level `#overlevelsOff` onchange (which sent old command) removed
    in favor of initOverlevelUi handler.
- Docs updated: `README.md`, `COMMANDS.txt` (TAS_profile actions/spec/state
  fields + UI controls), `TECHNICAL.txt` (why + full implementation/stock
  mechanics), `STATUS.md`, `PACK_REPORT.md`.
- Verification (headless Edge local server p14 web + rebuilt SWF,
  `probe-overlevels.js`, fresh setup through Day 2 with Body El Fuego/Stage
  1+2 Balloon and cash; no page errors):
  - Default UI: `#overlevelsOff` unchecked; `#overlevelsLevel` value 10;
    per-category checkbox unchecked and category inputs hidden/disabled;
    `#overlevelsStatus` says all categories level 10 (100 over-levels each);
    completed bonus shop active.
  - Default profile state: `bonusUpgrades=On|overLevels=1|bonusBuffs=1|
    overBody=10|overStage=10|overBoost=10|overBonus=10|overBodyAvail=100|
    overStageAvail=100|overBoostAvail=100|overBonusAvail=100|
    bonusShopComplete=1`.
  - Check `#overlevelsOff`: state `bonusUpgrades=On|overLevels=1|
    bonusBuffs=1|overBody=0|overStage=0|overBoost=0|overBonus=0|
    overBodyAvail=0|overStageAvail=0|overBoostAvail=0|overBonusAvail=0|
    bonusShopComplete=1`; status shows
    `bonusShopUpgrades=On (completed bonus shop; ... avail=0/0/0/0)
    overlevelsOff=true overlevelLevels=0/0/0/0` (no stock Off mode).
  - With off checked: direct plan `Launcher buy slingshot max` ->
    `launcher buy Slingshot max OK (level 6/6, upgraded 6, maxed, cost $40,
    upgrade cost $1017, cash $6476)` in 2 frames (stops at base max 6, no
    over-levels bought).
  - Uncheck -> state back to overBody/Stage/Boost/Bonus=10/100 avail.
  - Per-category: enable `#overlevelsPerCategory`, set Body=0, Stage=2,
    Boost=0, Bonus=0 -> state `overBody=0|overStage=2|overBoost=0|overBonus=0|
    overBodyAvail=0|overStageAvail=20|overBoostAvail=0|overBonusAvail=0|
    bonusShopComplete=1`; UI status shows body/launcher level 0 (0), stage
    level 2 (20), boost 0 (0), bonus 0 (0). `Launcher buy coil max` ->
    `level 6/6, upgraded 6, maxed` (no over-levels for body/launcher);
    `Stage 1 upgrade max` on Balloon -> `level 18/4, upgraded 18,
    max_affordable` (crossed base max 4 and spent on over-levels allowed by
    stage level 2/20 available until cash ran out).
  - Direct API `TAS_profile("overlevelset","3")` -> state
    `overBody=3|overStage=3|overBoost=3|overBonus=3|overBodyAvail=30|
    overStageAvail=30|overBoostAvail=30|overBonusAvail=30|
    bonusShopComplete=1`; `TAS_profile("overlevelstate")` same.
  - Regression suite rerun on p14 web + rebuilt SWF: `test-video-frame-step.js`,
    `test-overlay-batch.js`, `test-attempt-batch.js`,
    `test-attempt-batch-edge.js` (one run hit the known headless stop/menu
    timing flake; clean rerun passed all edge checks),
    `test-plan-after-day-fixed.js`, `test-realistic-quick.js`,
    `test-buy-max.js`, `test-pack-smoke.js`, `test-space-entry.js`,
    `test-sidebar-dropdowns.js`, `test-test-toggle.js` all passed with no
    page errors.

## Input packing checkbox + tooltip + COMMANDS dedicated section (2026-12-17, verified)

- Requirement: add a Day Planner checkbox labeled **Input packing** next to
  the planner (with a tooltip explaining what it means and examples of
  compaction), allowing human-plausible same-frame packing of quick slot
  inputs (e.g. Stage 1 upgrade 2 + Stage 2 upgrade 2 = 2 scroll-wheel rounds =
  2 frames instead of 4; fusing those into another independent command's UI
  wait frames such as Launcher buy coil makes the whole sequence 2 frames too,
  because stage scroll-wheel upgrades don't open/change UI). Document a
  dedicated section in COMMANDS.
- UI (`web/index.html`, version query bumped to `beta20261217p13`):
  - New checkbox `<input id="inputPacking" type="checkbox"> Input packing`
    immediately after the Realistic shop timings checkbox in the Day Planner
    controls row; **unchecked by default** (preserves current conservative
    one-line-at-a-time timings).
  - Label `title` tooltip explains input packing: works with Realistic shop
    timings; lets consecutive shop commands share accepted SWF frames when
    inputs target already-visible controls and don't need a UI window to
    open/change first; quick slot upgrades/downgrades via stock scroll wheel /
    quick-arrow are UI-neutral on the slot grid with one round per slot per
    frame; examples (1) `Stage 1 upgrade 2` + `Stage 2 upgrade 2` -> 2 frames
    instead of 4; (2) `Launcher buy coil` + `Stage 1 upgrade 2` + `Stage 2
    upgrade 2` -> 2 frames instead of 6 (buy keeps slot-click -> item-click
    reveal frames); UI commands never collapse into each other and a UI
    command + quick upgrade on the same slot aren't packed; points to the
    dedicated INPUT PACKING section in `COMMANDS.txt` for more use cases.
  - Planner Action Timing panel description mentions packed marker/child line.
- Input packing implementation (`web/tas.js`):
  - `inputPackingEnabled()` reads `#inputPacking`; active only when
    `#realisticShopTimings` is also checked.
  - `shopPackingDescriptor(cmd, rp)` classifies shop lines:
    - UI host (`buy`, direct `sell`, `sell -> replacement`): keeps normal
      `rp.frames` (2 + scroll etc.); hosts run sequentially and are never
      collapsed into each other.
    - Slot quick (`upgrade`/`downgrade` with valid amount): numeric N =
      N rounds (200 cap), `max|full|all|bare` = 1 round; one quick step per
      slot per frame.
    - Invalid amounts/non-shop lines are not packable; non-shop lines break a
      block.
  - `buildInputPackingSchedule(lines)` greedily groups consecutive compatible
    shop lines. A UI host and a slot quick line conflict only if they target
    the same slot (block splits, preserving item/state dependency). Block
    totals: `hostFrames=sum(host rp.frames)`, `roundsBySlot[slot]=sum(rounds)`,
    `maxSlotRounds=max(roundsBySlot)`, `groupFrames=max(hostFrames,
    maxSlotRounds)`, `normalFrames=sum(rp.frames)`. Only blocks with
    `groupFrames < normalFrames` are marked packed. Frame allocation is
    greedy in line order (`allocFrames=min(rp.frames, remaining)`), so the
    group's total accepted frames are attributed across sequential timing
    records while preserving total elapsed advance.
  - `runPlannerLines` computes the schedule at start and for each shop line
    uses `lineFrames = packInfo ? packInfo.allocFrames : rp.frames`; waits
    `lineFrames-1` before the stock `TAS_shop` call and waits to
    `startFrame+lineFrames` after, or skips both waits when `lineFrames=0`
    (execute immediately in same accepted frame). Stock transaction order,
    statuses, error stop behavior, cash/items/cash checks are unchanged
    (packing only affects accepted-frame pacing; no state/RNG/physics edits).
  - `plannerTimingRecordAction` records `inputPacking` in the API entry and
    appends child `input packing: N line group completes in X frames instead
    of Y (this line accounts for K frames)`. `renderPlannerTimingUi` appends
    ` [packed N lines: Xf total vs Yf]` to each packed line and renders packed
    0-extra-frame lines as `0 frames (packed, no extra frames) (Z ms)`.
- Dedicated `COMMANDS.txt` section **INPUT PACKING** added before DAY:
  checkbox/UI, rules (packable commands, grouping, hostFrames/maxSlotRounds/
  groupFrames formulas, same-slot conflict split, UI reveal preserved, UI
  commands not collapsed), 8 worked examples (back-to-back slot upgrades 4f->2f;
  Launcher buy + two stage upgrades 6f->2f; buy + upgrade max 3f->2f; scroll
  buy host 7f->3f; three slots 5f->2f; same-slot rounds no saving; same-slot
  host conflict; multiple hosts + slot upgrades 6f->4f), reporting/API format,
  sample log, and stock basis/caveats. README/TECHNICAL updated.
- Verification (headless Edge local server p13 web + production SWF):
  - UI check: `#inputPacking` exists beside Realistic shop timings, default
    `checked=false`, label text `Input packing`, tooltip title includes input
    packing explanation/examples and COMMANDS reference.
  - `probe-input-packing.js` (setup fresh save through Day 2 with packing
    unchecked, buy body El Fuego / Stage 1 Balloon / Stage 2 Balloon, then
    direct shop plans with packing checked):
    * Fused plan `Launcher buy coil`, `Stage 1 upgrade 2`, `Stage 2 upgrade 2`:
      all 3 lines packed; timing log head marker `[packed 3 lines: 2f total vs
      6f]` on each; #1 Launcher buy coil 2 frames, #2 Stage 1 upgrade 2
      0 frames (packed, no extra frames), #3 Stage 2 upgrade 2 0 frames
      (packed, no extra frames); all elapsed frame +2; stock statuses OK
      (Launcher Coil level0, Stage1/2 Balloon level2, cash 7533->7523->7502->7481);
      each child includes `input packing: 3 line group completes in 2 frames
      instead of 6 ...`; no page errors.
    * Pair plan `Stage 1 downgrade 2`, `Stage 2 downgrade 2`: packed 2 lines
      2f total vs 4f; #1 2 frames, #2 0 frames (packed), statuses levels 0,
      elapsed +2, no page errors.
    * Same-slot `Stage 1 upgrade 1`, `Stage 1 downgrade 1`: no packing marker,
      normal 1+1=2 frames (roundsBySlot[stage 1]=2 = normal, no saving),
      statuses OK, no page errors.
  - Syntax `node --check web/tas.js` passed; existing regression suite rerun
    after p13 (default packing unchecked): `test-video-frame-step.js`,
    `test-overlay-batch.js`, `test-attempt-batch.js`,
    `test-attempt-batch-edge.js`, `test-plan-after-day-fixed.js`,
    `test-realistic-quick.js`, `test-buy-max.js`, `test-pack-smoke.js`,
    `test-space-entry.js`, `test-sidebar-dropdowns.js`,
    `test-test-toggle.js` all passed on p13 with no page errors.

## Shop timing corrections (Ctrl-click swap, Shift+quick-arrow max), final DAY accuracy + space reporting, scroll-wheel research (2026-12-17, verified)

- Requirements from user review of the Planner Action Timing log:
  1. `#7` swap should be 2 frames (+ scroll frames): use the stock Ctrl+click
     slot function to skip the Sell button (Ctrl+click the filled slot once
     opens the replacement BuyBar, then click the replacement).
  2. `#11` upgrade max should be 1 frame: Shift+click the small green/red quick
     upgrade/downgrade arrow on the slot directly instead of clicking the slot
     and then the panel's upgrade button.
  3. `#14` reported a 0-frame launcher activation; verify whether 0-frame
     launcher activation is possible in the normal game, and when a day
     reaches space stop showing pending flight/shop results and just report
     that the day reached space.
  4. Investigate exactly how scroll-wheel upgrading/downgrading works and
     whether it is faster or more consistent for specific non-max amounts.
- Realistic shop timing model (`web/tas.js` `realisticShopCommandPlan`):
  - Swap (`sell -> item`) now **2 + scroll frames** (was 3 + scroll) with
    steps `ctrl+slot click -> [scroll ->] replacement click`. Stock evidence:
    `Slot.onMouseDown` sees `ctrlKey && !shiftKey && !isEmpty` and calls
    `handleCtrlQuickSell()`; first Ctrl click (timer older than 500 ms) calls
    `ShopEngine.startItemSaleInSlot(this)` -> `startItemSale()` which shows the
    BuyBar for replacement selection. The Click event then sees
    `_ctrlHandledOnDown` and is suppressed, so one Ctrl+click replaces the
    slot-click + Sell-click pair. A second Ctrl+click within 500 ms still
    quick-sells directly (existing direct-sell plan unchanged, 2 frames).
  - Upgrade/downgrade `max|full|all|bare` now **1 frame** (was 2) with steps
    `shift+quick upgrade|downgrade arrow click (all levels)`. `QuickUpgradeButton`
    and `QuickDowngradeButton` (`src/shop/QuickUpgradeButton.as`,
    `QuickDowngradeButton.as`, both `Slot` children) call
    `Slot.quickUpgrade/quickDowngrade` -> `ShopEngine.upgradeItem(this)/
    downgradeItem(this)` directly; with Shift held (`Input.isKeyDown(16)`) the
    stock all-levels loop (<=120 iterations) runs, so no slot-selection click
    is needed. Works with panel open or closed (only Ctrl hides quick-upgrade).
  - Numeric N upgrade/downgrade now **N frames** (was N+1) with steps
    `quick upgrade|downgrade arrow click xN` (direct slot arrow clicks, no
    slot-selection click). Invalid amount remains 1 frame.
  - Buy 2 + scroll, buy max 2 + scroll, quick sell 2, scroll table timing
    unchanged.
- Final DAY timing accuracy (`web/tas.js`):
  - Root cause of `#14 launcher fire: 0 frames (0.5 ms)`: for a last DAY line
    `plannerTimingRecordDay` had no `finalDayState` at record time (it was only
    populated after `waitForDayReturnToShop` when more lines followed), so the
    launcher child used the JS fallback (`launcherEndFrame - launcherStartFrame`,
    both the same accepted frame because END pre-armed the DAY and the day
    driver completed it during END). It also stayed pending forever when the
    day reached space because the watcher only looked for shop/endgame.
  - `runDayPlannerCommand` now returns `dayFields` (full TAS_day state fields
    from the complete event/state: dayReadyTick/dayDoneTick/dayReadyMs/dayDoneMs
    /swfNow/etc.) and `runPlannerLines` immediately stores
    `currentAction.dayData.finalDayState = r.dayFields` and
    `statePerfNow = performance.now()` for every DAY line (last line included).
    The launcher fire child now always uses the true SWF tick delta for a
    completed day: `#14 DAY 3` Slingshot click `hold=1` reports
    `launcher fire: 2 game frames (11 ms), fired at 23984 ms since first
    cutscene frame` (true SWF `dayReadyTick` 306 -> `dayDoneTick` 308).
  - Zero-frame launcher fire is only valid for stock auto/no-input launchers
    (`mode=none` or `clicks=0`, e.g. EmptyLauncher/Coil/LaunchPad style
    automatic launch sequence needs no player activation frame); a click or
    special launcher reports actual SWF ticks (Slingshot `hold=1` = 2 game
    frames). The child wording now prints `auto-fired at ready` only when the
    day mode/click count is auto; a zero-tick click launcher would print
    `fired on ready frame` instead.
- Day reaches space reporting:
  - Added `lastPendingDayTiming` + `plannerTimingMarkDayReachedSpace(spaceRec)`.
    `window.tasNoteSpaceEntry` calls it right after storing `spaceEntryRecord`:
    marks the pending DAY record `pendingDay=false`, `dayReachedSpace=true`,
    stores space frame/wall/rel info, clears pending placeholders, and rebuilds
    children as launcher fire + `day reached space (SpaceStage started at SWF
    frame #N)`. The timing log head shows `[reached space]` instead of `[day in
    progress...]`. `startLastDayTimingWatcher` exits when `!rec.pendingDay` and
    also treats `screen=space` as reached space; `plannerTimingBegin/Reset`
    clear `lastPendingDayTiming`.
  - If more planner lines follow a DAY that reaches space,
    `waitForDayReturnToShop` now fails fast with
    `{ok:false, reachedSpace:true, msg:'DAY reached space (SpaceStage started);
    following planner lines were not run'}` instead of waiting 180 s, and the
    day timing record is marked reached space.
- Scroll wheel stock behavior + research results (no SWF changes needed):
  - One `MouseEvent.MOUSE_WHEEL` event over a non-empty item `Slot` (including
    its quick arrow) steps exactly one level: `Slot.onWheel` checks only
    sign(delta) (`delta>0` -> `quickUpgrade` -> `ShopEngine.upgradeItem(this)`,
    `delta<0` -> quickDowngrade); magnitude is ignored (DOM deltaY=-100 and
    -300 both applied exactly one level in probes; DOM deltaY<0 = scroll up =
    Flash delta>0 = upgrade, DOM deltaY>0 = scroll down = downgrade). It is a
    no-op on empty slots, when a dialog is above (`UpgradeBarUI.takesWheel`),
    or when disabled/max/cannot afford. After a level change
    `quickUpgradeBarCheck` switches an open UpgradeBar to the hovered slot or
    closes bars when none is open (`gotoMenuScreen`).
  - Wheel over `UpgradeBarUI` (bar area with +/-) calls
    `UpgradeBarUI.onWheel` -> `stepLevel(±1)` -> `plusClick/minusClick` ->
    `signalPlusClick/MinusClick` -> `ShopEngine.upgradeItem(null)/
    downgradeItem(null)`, which acts on `mainScreen.selectedSlot`. Hovering
    other panel text outside UpgradeBarUI does nothing.
  - Holding Shift during wheel/quick-arrow routes into the stock all-levels
    branch (`Input.instance.isKeyDown(16)`, loop <=120): Shift+wheel is the same
    max/all-affordable operation as Shift+click arrow, not a specific amount.
  - Multiple wheel events dispatched in the same JS task/accepted SWF frame are
    each processed synchronously by Ruffle: probe with 3 WheelEvents deltaY=-100
    in one task advanced Coil level 0->1->2 immediately at the same accepted
    frame (third blocked by cash); one deltaY=-300 still advanced only one
    level. A burst can therefore upgrade several levels in one frame if the
    browser delivers all events before the next SWF tick (high-res
    wheels/trackpads can), but real browser/device wheel coalescing and event
    timing make burst frame counts less consistent and still run N stock
    transaction/UI updates. One notch per frame costs N frames, the same as N
    quick-arrow clicks, so the deterministic numeric timing model uses N
    quick-arrow clicks rather than relying on same-frame wheel bursts.
  - Wall-clock/event-latency timing of wheel is not more consistent than
    arrow clicks; wheel is useful as an equivalent one-level-per-notch input
    and Shift+wheel as another max path, but not faster on a deterministic
    per-frame model for specific N.
- Docs/version: `README.md`, `STATUS.md`, `TECHNICAL.txt`, `COMMANDS.txt`,
  `web/index.html` updated; version query bumped to `beta20261217p12`. SWF is
  unchanged (`swf/LtF3_tas_beta.swf` 59,899,307 bytes, SHA256
  `EFAA8A7B5B1547E736EB5F06A96D29ECBA414D4081F866C30A6568148A0C2F26`).
- Verification (headless Edge local server, local web + production p11 SWF):
  - `probe-plan14.js` with the user's 14-line plan: `#7 Stage 1 sell -> sonic
    burst` child `simulated input: ctrl+slot click -> scroll -> replacement
    click (+1 scroll frame from Shop Scroll Table)` and 3 frames (2 base + 1
    scroll; 2 without scroll); `#11 Stage 1 upgrade max` 1 frame child
    `simulated input: shift+quick upgrade arrow click (all levels)`; `#14 DAY
    3` head `[reached space]` with `launcher fire: 2 game frames (11 ms), fired
    at 23984 ms since first cutscene frame` and `day reached space (SpaceStage
    started at SWF frame #181)`, no pending placeholders, followed by SPACE
    ENTRY line; no page errors.
  - `probe-shift-wheel.js` / `probe-wheel2.js` / `probe-wheel3.js` /
    `probe-wheel6.js`: wheel up/down over slot changed one level each;
    magnitude -300 one event = one level; 3 events same task = sequential
    levels until cash cap; Shift+wheel = all affordable levels; wheel over
    panel bar/plus acted on selected slot; wheel over empty slot no-op; quick
    arrow click works with panel closed.
  - `probe-timing-fixes.js`: numeric upgrade 2 -> 2 frames, downgrade 1 -> 1
    frame, ctrl-swap -> 2 frames, upgrade/downgrade max -> 1 frame each.
  - Regression tests on p12: `test-video-frame-step.js`,
    `test-overlay-batch.js`, `test-attempt-batch.js`,
    `test-attempt-batch-edge.js`, `test-plan-after-day-fixed.js`,
    `test-realistic-quick.js`, `test-buy-max.js`, `test-pack-smoke.js`,
    `test-space-entry.js`, `test-sidebar-dropdowns.js`,
    `test-test-toggle.js` all passed; `test-realistic-quick.js` showed
    `Launcher upgrade 1` = 1 frame (quick arrow click), and
    `test-buy-max.js` passed after updating its baseline expectation for
    `Launcher upgrade max`/`Stage 1 upgrade max` from 2 to the new 1 frame and
    its child step regex to `shift+quick upgrade arrow click (all levels)`
    (buy-max vs buy+upgrade max still one line / 2f vs 3f). No page errors.

## Event-driven planner handoffs + per-attempt phase frame timestamps (2026-12-17, verified)

- Requirement: add per-attempt batch frame timestamps for cutscene skip,
  first shop action, END/day start, launcher fire, and space entry; and replace
  wall-clock polling for anything that holds an action back (END -> next day,
  DAY completion, day return to shop, START handoff, menu frame waits, batch
  slot delete/menu wait). Polling for read-only state (unlocked/scroll tables,
  diagnostics/UI) is fine and was left alone.
- SWF push events rebuilt (`tools/keyboard-menus/src/gui/MainMenu.as`):
  `tasEnsureDayTick()` now also registers `tasNotifyEvents` on
  `Main.guiTickSignal` after `tasDayTick`, independent of early returns.
  `tasNotifyEvents` runs every GUI tick but calls ExternalInterface only on
  actual state changes:
  - screen change -> `ExternalInterface.call("tasSwfScreenEvent", scr,
    _tasTickClock, _tasDayPhase, _tasDayActive?"1":"0", _tasDayReady?"1":"0",
    _tasDayError)`
  - day phase/ready/active/flightDone/resultSeen change ->
    `ExternalInterface.call("tasSwfDayEvent", tasDayStateString(),
    _tasTickClock)`
  SWF rebuilt via remote `tools/build-tas-beta.ps1`: `swf/LtF3_tas_beta.swf`
  **59,899,307 bytes**, SHA256
  `EFAA8A7B5B1547E736EB5F06A96D29ECBA414D4081F866C30A6568148A0C2F26`
  (downloaded/local Get-FileHash match); web version query bumped to
  `beta20261217p11`. `PACK_REPORT.md` updated with new size/hash.
- JS event bus + push callbacks (`web/tas.js`):
  - `window.tasSwfScreenEvent` stores `tasSwfScreen`/`tasSwfScreenMeta`,
    stamps `tasRunPhases.dayStart` on the first non-game -> game transition,
    and emits event type `'screen'`.
  - `window.tasSwfDayEvent` parses `TAS_day` state into
    `tasLastDayState`/`tasLastDayEventSeq`, stamps
    `tasRunPhases.launcherFire` on the first `phase=complete`, and emits
    `'day'`.
  - `waitForTasEvent(types, predicate, timeoutMs, immediateFn)` is a one-shot
    promise waiter (single timeout timer, no repeating poll interval) fed by
    `tasEmitEvent` from addFrame (`frame`), csOnTransition (`cutscene`),
    scheduleCutsceneFinish resolution (`cutsceneFinish`), window.add
    (`heartbeat`), runStartMenuMacro end (`startMacro`), SWF callbacks
    (`screen`/`day`), visibilitychange (`visibility`), and planner stop/batch
    stop (`planner`).
- Polling replaced for action-blocking waits:
  - `waitSwfFrames(n, timeout)` now awaits `waitSwfFrameAtLeast(csStats.frame+n)`
    (promise resolved inside addFrame via swfFrameWaiters) raced with one
    timeout timer instead of a 4 ms setTimeout poll; `waitMenuStep` uses it.
  - `waitForTitleReady` is event-driven (frame/cutscene/heartbeat/visibility/
    planner events; no 20/100 ms poll loop); stability windows unchanged.
  - START watcher is event-driven (frame/cutscene/cutsceneFinish/heartbeat/
    screen/startMacro/visibility/planner events; no 100 ms setTimeout loop);
    non-Story also accepts Swift screen event `screen=game`; JS Escape
    fallback throttled by wall time/rec.escapes without sleep(40) loops.
  - `plannerEndCommand` `waitScreen` waits on SWF `'screen'` events with one
    TAS_shop state confirmation per event; removed 25 ms polling, 80 ms
    progress settle and 80 ms game settle. Progress screen Enter is pressed
    once the screen event confirms ProgressScreen is live; Sandbox one-Enter
    path unchanged.
  - `runDayPlannerCommand` waits on SWF `'day'` events for
    `phase=complete/error` (one initial TAS_day state read + race check on
    `tasLastDayEventSeq`; no 25 ms TAS_day state polling; 60 s timeout).
  - `waitForDayReturnToShop` waits on `'screen'/'day'/'planner'` events for
    shop/endgame (immediate guard from `tasSwfScreen`), then verifies once per
    event via TAS_day/TAS_shop state (and TAS_pack active for endgame); no
    50 ms loop; timeout/diagnostics unchanged.
  - `attemptBatchDeleteSlotAndWaitMenu` waits on SWF screen event `menu`
    (single state fallback only on timeout) + 2-frame frame-waiter settle
    instead of 60 ms state polling + 180 ms sleep.
  - `plannerStop`/`requestAttemptBatchStop` emit `'planner'` so pending event
    waiters wake/cancel promptly. Remaining polling is read-only/UI/status,
    pack animation state, brute-force/tests.
- Frame timestamps (`web/tas.js`, batch attempts + report):
  - Added `tasRunPhases` (reset at plannerTimingBegin/Reset, csReset, batch
    attempt start/cleanup): `cutsceneStart`, `cutsceneSkip`, `cutsceneEnd`,
    `firstShopAction`, `endCommand`, `dayStart`, `launcherFire`, `spaceEntry`
    as absolute SWF frames. csOnTransition records first cutscene baseline
    start/skip(firstEscapeFrame)/end; runShopPlannerCommand records
    firstShopAction before its EI call; END branch records endCommand from
    line start; tasSwfScreenEvent records dayStart; tasSwfDayEvent records
    launcherFire; tasNoteSpaceEntry records spaceEntry.
  - Attempt record now includes `phases` (absolute frames) and
    `phaseOffsets` (relative to cutsceneStart anchor; null when absent); for
    failed/noSpace attempts `anchorFrame` falls back to cutsceneStart and
    `spaceEntry`/`spaceFrame` remain null. Snapshot clones both maps.
  - Batch report per-attempt line appends `| phases: skip=+Rf(fA)
    cutsceneEnd=+Rf(fA) shop=+Rf(fA) END=+Rf(fA) dayStart=+Rf(fA)
    fire=+Rf(fA) space=+Rf(fA)` for phases present.
  - Batch fresh-attempt setup also normalizes the SWF game speed multiplier
    to normal (if !=1, tasSetGameSpeed(1) + wait one frame event) before each
    attempt so every attempt performs the same stock F/G START speed-key
    sequence; without this later attempts inherited fast from the previous
    attempt and skipped applyStartSpeed's F key + 2 frame wait, shifting all
    post-cutscene phases by 2 frames.
- Verification:
  - `test-attempt-batch.js` on rebuilt SWF passed all checks. Phase stamps
    looked correct: attempt 1 `{cutsceneStart:40, cutsceneSkip:40,
    cutsceneEnd:41, firstShopAction:44, endCommand:45, dayStart:47,
    launcherFire:55, spaceEntry:67}` -> offsets `{0,0,1,4,5,7,15,27}`;
    attempts 2/3 had identical pre-flight offsets `{cutsceneStart:0,
    cutsceneSkip:0, cutsceneEnd:1, firstShopAction:4, endCommand:5,
    dayStart:7, launcherFire:15}` (spaceEntry offsets 19/23 differed only by
    the test's external scripted teleport delays), confirming speed-state
    normalization removed the first-attempt 2-frame phase shift. Report line
    included e.g. `| phases: skip=+0f(f40) cutsceneEnd=+1f(f41) shop=+4f(f44)
    END=+5f(f45) dayStart=+7f(f47) fire=+15f(f55) space=+27f(f67)`. No page
    errors.
  - `probe-nospace2.js` two noSpace attempts: both `phaseOffsets` identical
    `cutsceneStart 0, cutsceneSkip 0, cutsceneEnd 1, firstShopAction 4`;
    failed attempt `anchorFrame=cutsceneStart` and `spaceEntry:null` (fixed
    null-vs-0 coercion bug in tasSnapshotRunPhases).
  - `test-plan-after-day-fixed.js` passed event-driven
    waitForDayReturnToShop: START/shop/END/DAY with pilot+abort, then
    `Launcher sell` + `Stage 1 buy sonic burst` executed after returning to
    shop (cash=$11, day=2, no errors).
  - `test-video-frame-step.js`, `test-overlay-batch.js`,
    `test-attempt-batch-edge.js` passed on p11; regressions
    (`test-realistic-quick`, `test-buy-max`, `test-pack-smoke`,
    `test-space-entry`, `test-sidebar-dropdowns`, `test-test-toggle`) also
    passed with no page errors. (One edge run hit its 10 s headless no-space
    timeout under load; clean rerun passed all checks.)
  - `waitForDayReturnToShop` / END retry/verify details and docs updated in
    `README.md`, `STATUS.md`, `TECHNICAL.txt`, `COMMANDS.txt`,
    `PACK_REPORT.md`.

## Show TAS timer overlay: working cutscene timer + burned into Attempt Batch videos (2026-12-17, verified)

- Requirement: make the **Show TAS timer overlay** checkbox/timer work and be
  recorded in Attempt Batch recordings; show frames and time since the first
  frame of the cutscene; keep its existing labels (no new labels), and remove
  the fps mention from it.
- Timer implementation (`web/tas.js`, `web/index.html`; SWF unchanged
  **59,898,448 bytes**, SHA256
  `DE594D16F0FF9F604C0A59E2F74FD2BDD233AEFBC26B15F5A4602F509784778E`; version
  query bumped to `beta20261217p10`):
  - Kept existing labels: `#tasOverlayFrame` still renders `Frame: <N>` and
    `#tasOverlayTime` still renders `Time: <m:ss.mmm>`; removed the old
    ` (30fps)` suffix. Adjacent hint changed from `(frame count + 30fps timer)`
    to `(frames + time since first cutscene frame)`; checkbox label stays
    **Show TAS timer overlay**.
  - Timer anchor is the current planner run/Attempt Batch attempt's **first
    cutscene frame** (`plannerTiming.cutsceneAnchorFrame`/`cutsceneAnchorWall`,
    same anchor as Attempt Batch official timing and Planner Action Timing);
    outside a planner session, the first observed cutscene is the fallback.
    Anchor/display reset to `Frame: 0` / `Time: 0:00.000` at
    `plannerTimingBegin`, `plannerTimingReset`, `csReset`, each Attempt Batch
    attempt start (before recorder/plannerRun), and Attempt Batch final cleanup.
  - Values: `frames = max(0, current accepted SWF frame - anchorFrame)`, `time =
    max(0, now - anchorWall)` formatted by new `formatTimeMs(ms)` as `m:ss.mmm`
    (or `h:mm:ss.mmm`); `formatTasTime(frames)` delegates to the same formatter
    for the legacy harness time display. At the first cutscene frame values are
    0/0; at space entry they equal Attempt Batch frames/ms.
  - Timer now updates on **every accepted SWF frame** from `window.addFrame`
    (after cutscene transition processing) while `#showTasOverlay` is checked,
    instead of only when 2 Hz bridge polling called `syncUi`, so it works live
    in bridge mode. Checkbox change/syncUi/reset paths also update it. No fps
    text remains in overlay or hint.
- Recorded in Attempt Batch videos (`web/tas.js`):
  - `startAttemptBatchRecorder` checks `#showTasOverlay.checked` at recording
    start. If checked, it creates an offscreen 2D composite canvas matching the
    Ruffle canvas dimensions (cached scale = canvas width / CSS width), captures
    the stream from that composite canvas, and each real game frame (manual
    `requestFrame()` 1:1) draws the Ruffle canvas followed by the overlay box/text
    using the frame's `tasOverlayLastState` (same `Frame: <N>` / `Time: ...`
    values, dark box, `#7CFC90` 14px Consolas text, border). 150 ms stop flush
    and multi-Cluster WebM timeline parsing/frame stepping remain unchanged.
    Fixed-fps fallback draws the composite via a requestAnimationFrame loop with
    live timer values while active.
  - If unchecked at recorder start, records the raw Ruffle canvas directly as
    before. Toggling mid-recording updates live DOM overlay but does not switch
    an already-direct recording stream; toggle before starting the batch.
  - Video metadata (`attempt.video`, `bestVideo`, snapshot) includes
    `tasOverlay:true|false`.
- Verification (`test-overlay-batch.js`, headless Edge, production SWF):
  all checks passed, no page errors.
  - Initial UI: checkbox unchecked, overlay hidden, `Frame: 0` / `Time:
    0:00.000`, checkbox label unchanged, hint has no fps mention, row has no
    fps mention. Checking overlay + resetting timing showed visible overlay
    `Frame: 0` / `Time: 0:00.000`.
  - One timed Attempt Batch attempt (teleport after anchor+40; anchor frame 52)
    with overlay checked: 67 DOM timer samples, all with `Frame <N>` exactly
    equal to `csStats.frame - cutsceneAnchorFrame` (min 2, max 72) and `Time`
    matching wall elapsed since anchorWall (e.g. frame 2 -> `0:00.618`,
    frame 72 -> `0:11.402`; DOM time lags eval time only by <= one frame
    interval because it updates at the last accepted frame). No fps text in any
    sample. `bestVideo.tasOverlay === true` and `attempt.video.tasOverlay ===
    true`.
  - Recorded best video (866x600 VP8): seeking to a frame and sampling the
    top-left overlay region found overlay green text pixels (green=243, dark
    overlay box=2940) and the extracted frame visually confirmed readable
    `Frame: 0` / `Time: 0:00.000` on the Ruffle canvas (menu frame before the
    first cutscene; labels unchanged, no fps). After batch cleanup the DOM
    overlay reset to `Frame: 0` / `Time: 0:00.000` while still visible.
  - Existing suites rerun after this change: `test-video-frame-step.js`
    (52-frame UI/keyboard/API/step suite), `test-attempt-batch.js` (3 timed
    attempts, video on; range 6226.2-7640.0 ms, 6.9 fps avg in headless),
    `test-sidebar-dropdowns.js` and `test-test-toggle.js` all EXIT=0 with no
    page errors. `test-attempt-batch-edge.js` passed with all checks true and no
    page errors (one earlier run hit its 10 s no-space timeout on attempt 2
    under headless load; the clean rerun passed).

## Fix: frame advance showed only 101 frames for longer runs (multi-Cluster WebM parser) (2026-12-17, verified)

- User report: "The frame advance seems to only show 101 frames out of a run
  that had 200." Reproduced locally: the recording captured every real game
  frame (e.g. attempt 182 frames -> capturedGameFrames=212), but the UI showed
  `frame 1/101 | ... 101 video frames ... 212 game frames captured`.
- Root cause (`web/tas.js` parser, not the recorder): MediaRecorder writes an
  unknown-size WebM `Segment` using unknown-size `Cluster` elements and starts
  a **second unknown-size Cluster** after the first cluster reaches roughly
  101 blocks (longer runs produce more). `parseAttemptBatchWebmFrameTimes`
  scanned the first unknown-size Cluster's children correctly, but its
  unknown-size branch then hit the generic `if (szv.unknown) break;` and broke
  out of the Segment loop instead of continuing at the next Cluster. The
  video frames were present in the file; only the first cluster (~101 frames)
  was counted, so frame-advance controls/status exposed only 101 frames.
- Fix (`web/tas.js`; version query bumped to `beta20261217p9`; SWF unchanged
  **59,898,448 bytes**, SHA256
  `DE594D16F0FF9F604C0A59E2F74FD2BDD233AEFBC26B15F5A4602F509784778E`):
  parseRange now handles unknown-size Cluster explicitly: scans its children
  (Cluster Timecode, BlockGroup/SimpleBlock blocks) until the next top-level
  element ID (next Cluster, Cues, etc.), then sets `pos = p` and `continue`s
  the enclosing Segment parse instead of breaking, so every appended Cluster
  is parsed. Added progress guard (`p >= end` / `p <= pos` breaks) to avoid
  loops. Works for both browser and Node ports (temp verification parser).
- Verification:
  - Before fix, long live run (teleport after anchor+180, attempt 182 frames):
    `capturedGameFrames=212`, old `videoFrames=101`, status
    `frame 1/101 | ... 101 video frames ... 212 game frames captured`,
    video 973279 B. WebM inspection of the saved blob found 2 Cluster markers
    (`1f43b675`) at byte 145 and 473590; first cluster had 101 Blocks, the
    remainder were in cluster 2. A second saved long blob (121 requests) old
    parser counted 101 blocks (lastTs 12871), fixed parser counted 121 blocks
    (firstTs 0, lastTs 14849 ms matching request span 15050-200=14850).
  - Live rerun after fix (FDELAY=90, recording, production SWF unchanged):
    attempt 92 frames, `videoFrames=123 == capturedGameFrames=123`,
    `reqCount=123 == vtCount=123`, `firstGameFrame=25`, `lastGameFrame=147`,
    `frameSpanMs=15255`, `fps=8`, `bytes=611104`, `durationMs=15809.8`;
    requestTimesMs -> frameTimesMs offsets constant ~94-95 ms across first
    and last requests (all 123 requests = all 123 blocks); status
    `frame 1/123 | t=0.000s | 123 video frames (every real game frame 1:1;
    123 game frames captured), 8 fps avg`; meta/report show 123 frames.
  - Crossed old 101-frame boundary on that video: seek to frame 101
    (`frame 101/123`), API Next -> frameIndex 101 / status `frame 102/123`,
    Next -> frameIndex 102 / status `frame 103/123`, Prev -> frameIndex 101 /
    status `frame 102/123` (frameCount 123 throughout). No page errors.
  - `test-video-frame-step.js` (52-frame UI/keyboard/API/pixel suite) rerun
    after the parser fix: all checks passed, no page errors. Docs updated:
    `README.md`, `STATUS.md`, `TECHNICAL.txt`, `COMMANDS.txt` explain parsing
    across all appended unknown-size Clusters.

## Video recording captures every real game frame 1:1 + frame-advance playback option (2026-12-17, verified)

- Requirement: add an option to frame-advance playback of the kept best-run
  Attempt Batch video, and make sure the video recording FPS actually records
  every real game frame (the previous fixed 15 fps `captureStream(fps)` sampling
  dropped game frames on faster renders).
- Every-real-game-frame recording (`web/tas.js`, `web/index.html`; SWF
  unchanged, still **59,898,448 bytes**, SHA256
  `DE594D16F0FF9F604C0A59E2F74FD2BDD233AEFBC26B15F5A4602F509784778E`; web
  version query bumped to `beta20261217p8`):
  - `startAttemptBatchRecorder(videoFps)` now prefers manual capture:
    `canvas.captureStream(0)` + `track.requestFrame()` (captureMode
    `"game-frame"`). A new `attemptBatchFrameCaptureHook` is called by
    `window.addFrame` inside the accepted non-duplicate frame block (after
    `csStats.frame++`); it queues a microtask (`scheduleGameFrameCapture` ->
    `captureFrameNow`) that calls `track.requestFrame()` once per accepted SWF
    game frame after the Ruffle tick paints. Result: one video frame per real
    game frame, 1:1 regardless of browser/display/game FPS; no fixed-FPS
    sampling/dropping. `captureFrameNow` counts `requestedGameFrames`, tracks
    `firstGameFrame`/`lastGameFrame` (`csStats.frame`), and records
    `requestTimesMs` (performance.now()-startWall).
  - `#batchVideoFps` is now **Fallback video FPS** (5-240, default **65**) and
    is used only if `requestFrame()` is unavailable (falls back to
    `captureStream(videoFps)`, captureMode `"fixed-fps"`). UI tooltip,
    description and docs state normal recording captures every real game frame
    1:1 regardless of this value.
  - `recorder.stop()` first unregisters the capture hook, then waits a **150 ms
    flush window** before `rec.stop()` so Chromium's async canvas-capture
    pipeline encodes the last queued `requestFrame()` frames; without it the
    last 1-2 requested frames were dropped at stop time (diagnosed 53 requests
    -> 51 WebM blocks; with flush 52/52, 53/53). `discard()` still unregisters
    hook, stops recorder/tracks and clears chunks without waiting or creating a
    Blob (non-best attempts unchanged).
  - After `onstop`, the kept Blob is read as ArrayBuffer and parsed with new
    `parseAttemptBatchWebmFrameTimes(bytes)` (minimal EBML/Matroska reader:
    Cluster Timecode + BlockGroup Block/SimpleBlock timestamps for video track
    1; handles MediaRecorder's unknown-size Segment/Cluster). Video metadata
    now includes exact `videoFrames` (parsed block count), `frameTimesMs`
    (per-frame block timestamps), `frameSpanMs`, `fps` (effective average =
    (videoFrames-1)/(frameSpanMs/1000), 0.1 rounding; fallback cap), plus
    `captureMode`, `requestedFps`, `capturedGameFrames`, `firstGameFrame`,
    `lastGameFrame`, `requestTimesMs` (best video). Attempt record `video`
    includes `{mime,bytes,durationMs,fps,captureMode,requestedFps,videoFrames,
    capturedGameFrames,firstGameFrame,lastGameFrame}`.
  - Report/meta labels updated: per-attempt line appends `@<fps>fps game-frame
    <videoFrames>f (1:1 every real game frame; <capturedGameFrames> captured)`
    (or fixed-fps fallback text); `#batchBestMeta` shows `(@<fps>fps,
    game-frame 1:1 (<videoFrames> video frames, <capturedGameFrames> game
    frames captured), <duration> ms recorded)`; SUMMARY best-run video line has
    `@fps, game-frame Nf (1:1 every real game frame; M captured)`. Snapshot
    `bestVideo` clones `frameTimesMs` and includes the capture fields.
- Frame-advance video playback (`web/index.html`, `web/tas.js`):
  - New `#batchVideoFrameControls` row under `#batchBestVideo` (shown with
    `display:flex` when a best video exists, hidden otherwise): label **Frame
    advance:**, `#btnBatchVideoPrevFrame` ("◀ Prev frame"),
    `#btnBatchVideoNextFrame` ("Next frame ▶"), and `#batchVideoFrameStatus`.
    `#batchBestVideo` is focusable (`tabindex="0"`) with tooltip; focused
    Left/Right arrow keys also step frames (preventDefault + stopPropagation).
  - `stepAttemptBatchVideoFrame(delta)` pauses the video; uses exact parsed
    `frameTimesMs` to find the current frame index (binary search last
    timestamp <= currentTime*1000+0.5) and seeks to the midpoint between the
    target frame timestamp and the next timestamp (last frame timestamp+1ms) so
    each click steps exactly one encoded frame even for variable-frame-rate
    game-frame recordings. Returns `{ok, frameIndex, frameCount,
    targetFrameIndex, frameMs, targetMs, currentTime, captureMode}` (or
    `atStart`/`atEnd` when clamped); without a timeline it falls back to
    stepping by reported/nominal fps. Prev disabled on first frame, Next
    disabled on last frame. Frame status shows `frame i/n | t=<sec>s | n video
    frames (every real game frame 1:1; M game frames captured), <fps> fps avg`
    (or fallback wording), updating on loadedmetadata/durationchange/timeupdate/
    seeked/play/pause/ended.
  - `clearAttemptBatchBestVideoUi()` resets timeline/seek counter and controls
    (`frame -/-`); `setAttemptBatchBestVideo()` stores the parsed timeline,
    metadata, video element, and renders controls. JS API adds
    `window.tas.stepBestAttemptVideoFrame(delta)` (alias of internal stepper).
    Right-sidebar dropdowns and the hidden legacy TAS Attempt Report remain
    unchanged.
- Verification (production SWF unchanged; all web-side):
  - `test-video-frame-step.js` (headless Edge, fresh profile, 1 timed attempt
    via existing external `TAS_obstacles setplayer` teleport helper): all
    checks true. UI defaults: `#batchVideoFps` value 65/min 5/max 240, controls
    hidden, Prev/Next disabled, status `frame -/-`, video `tabindex=0`. Batch:
    best video `captureMode="game-frame"`, `videoFrames=52`,
    `capturedGameFrames=52`, `firstGameFrame=31`, `lastGameFrame=82`,
    `frameSpanMs=9477`, `fps=5.4`, `bytes=236369`, `durationMs=10067`;
    `requestTimesMs` count 52 mapped 1:1 to `frameTimesMs` 52 with a constant
    ~179.4-180.1 ms recorder-start offset (proving every requestFrame became an
    encoded block; before the 150 ms flush diag showed 53 requests vs 51
    blocks, i.e. last 2 dropped at stop). bestMeta/report included `game-frame
    1:1 (52 video frames, 52 game frames captured)` and `@5.4fps`; controls
    shown `display:flex`, status `frame 1/52 | t=0.000s | 52 video frames
    (every real game frame 1:1; 52 game frames captured), 5.4 fps avg`, Prev
    disabled, Next enabled. Click Next -> paused, frame 2/52, currentTime
    ~midpoint of frames 2/3; Prev -> frame 1/52 and Prev disabled; focused
    video + keyboard ArrowRight -> frame 2/52; API
    `stepBestAttemptVideoFrame(-1/+1)` returned frameIndex 0/1, frameCount 52;
    direct seek to middle frame k then Next/Prev/Next produced frames
    k+1/k+2/k+1; seek to last frame showed frame 52/52 with Next disabled, API
    forward returned atEnd=true frameIndex 51, API prev returned frameIndex 50;
    canvas pixel hashes of sought first vs last frames differed. No page errors.
  - `test-attempt-batch.js` (3 attempts, recording on, teleport delays
    650/80/420 ms): all checks passed. Attempts ms 7199.4/6138.8/6681.0, frames
    30/20/23, avg 6673.1 ms (24.33 frames avg), range 6138.8-7199.4 ms
    (1060.6 ms), best #2 6138.8 ms (20 frames); post-space tails 18/18/19
    frames; attempt 1 58 video frames = 58 captured game frames (game frames
    37-94), attempt 2 50 = 50 (107-156), fps 5.9/5.7 effective; best blob
    replaced attempt 1 -> attempt 2 (old URL revoked, attempt 3 slower
    discarded without Blob); final best video 223881 B VP8 9189 ms, video
    fetched/played, report/status/meta matched, cleanup left screen=menu; no
    page errors.
  - `test-attempt-batch-edge.js`, `test-test-toggle.js`,
    `test-sidebar-dropdowns.js`, `test-space-entry.js` all EXIT=0 on the
    current build; previous buy-max/pack/overlevels/realistic regressions were
    also passing on the same SWF. No page errors.

## Attempt Batch range reduction, space-cutscene video tail, testing obstacles+wind toggle (2026-12-17, verified)

- Requirement: (1) investigate why 25 Attempt Batch runs (~4.4 s) ranged
  4136.2-5178.2 ms (range 1042.0 ms) despite only 156-162 frames and reduce that
  range legitimately without illegal game modifications; (2) extend best-run
  video playback a few frames past exact space entry to include the space
  cutscene; (3) add a testing toggle that turns off obstacles and wind while
  checked. Harness remains legitimate/TAS-valid by default (new toggle is
  clearly testing-only/non-TAS-valid and off by default; no physics/RNG/state
  changes unless explicitly opted in; real-input shop timings and stock game
  paths preserved).
- Root cause / range fix (`web/tas.js`, `web/index.html`; no game physics/RNG
  changes): the batch wait loop was calling `TAS_day`/`TAS_shop` state via
  ExternalInterface every 25 ms while waiting for space entry; those EI calls
  starved/stalled Ruffle and inflated/varied wall-clock ms (and 30 fps
  MediaRecorder + per-attempt Blob allocation added CPU/GC load). Official
  attempt timing remains captured synchronously at exact space entry
  (`spaceEntryRecord.relMs`/`relFrame` from the first cutscene anchor, unchanged):
  - wait loop now polls every 50 ms reading ONLY local JS state
    (`spaceEntryRecord`, `__tasPlannerError`, `__tasPlannerArmed`,
    `__tasPlannerRunning`); no EI calls during flight. After `plannerDone`, it
    checks `TAS_shop state` at most once every 500 ms (removed the redundant
    `TAS_day state` call) and still flags `noSpace` after two consecutive
    shop/endgame/menu hits.
  - new `#batchVideoFps` control (5-30, default **15**) passed to
    `canvas.captureStream(fps)`; MediaRecorder uses
    `videoBitsPerSecond: 1200000` when accepted (fallback plain mime/default).
  - recorder now returns `stop()` (finalize Blob on onstop, then stop tracks)
    and `discard()` (stop recorder/tracks, clear chunks, NO Blob). The batch
    computes `willBeBest` via new `attemptBatchAttemptIsBetter(a,b)` (lower ms,
    ties fewer frames) BEFORE stopping: only a new best attempt builds a Blob;
    non-best attempts call `discard()`, reducing allocation/GC pressure.
  - summary adds `averageFps = averageFrames/(averageMs/1000)`; report shows
    `average: <ms> ms (<frames> frames avg, <fps> fps effective)` and
    `@<fps>fps` in video metadata; snapshot/API include `videoFps`,
    `postSpaceTail`, `video.fps`, `bestVideo.fps`. Run option is now
    `window.tas.runAttemptBatch({count,timeoutSec,recordVideo,videoFps})`;
    `#batchBestMeta` shows `(@<fps>fps, <duration> ms recorded)`.
  - Note: deterministic game time is the SWF frame count; wall ms also includes
    browser/Ruffle frame pacing. The 156-162 frame spread alone accounts for
    roughly 160 ms at their ~27.5 ms/frame average; the rest was harness/browser
    overhead. Reports keep showing both frames and effective fps.
- Video tail (`web/tas.js`): after an OK space outcome and BEFORE cancelling
  planner flags/cleaning up/stopping the recorder, the batch keeps recording
  until `csStats.frame >= spaceFrame + 18` SWF frames (minimum 250 ms, hard cap
  1800 ms) so the kept best-run video includes the start of the space
  cutscene / SpaceStage fade-in. Tail stats are stored as
  `postSpaceTail:{frames,wallMs}` on each timed attempt; official `ms`/`frames`
  are still captured at exact space entry and are unchanged by the tail.
- Testing obstacles + wind toggle (`web/index.html`, `web/tas.js`,
  `tools/keyboard-menus/src/game/WindEngine.as`,
  `tools/keyboard-menus/src/gui/MainMenu.as`):
  - Day Planner row below Space entry: `#testDisableObstaclesWind` checkbox
    labelled **Testing: disable obstacles + wind** (default unchecked = stock)
    and muted `#testDisableObstaclesWindStatus` ("stock obstacles/wind",
    "obstacles + wind OFF (testing only, not TAS-valid)", etc.).
  - `WindEngine.as`: new testing hook `public static var tasWindDisabled:Boolean
    = false;` and `tasSetWindDisabled(bool)` returning
    `ok|windOff=0|1|wind=<num>`; static `get wind()` returns 0 immediately when
    disabled (stock otherwise). `WindVisual` reads `WindEngine.wind`, so wind
    force and wind visuals stop. Does not alter wind RNG stream.
  - `MainMenu.tasObstaclesCommand`: new `testoff`/`disableall` (obstacles
    off via `ObstaclesController.tasSetSpawning(false)` + wind disabled; returns
    `...|windOff=1|wind=0|obstaclesOff=1|testMode=obstacles_wind_off`),
    `teston`/`enableall` (stock spawning/wind restored; `...|windOff=0|wind=...
    |obstaclesOff=0|testMode=stock`), `windoff`/`winddisable`,
    `windon`/`windenable`; `state` and `meta` now include `windOff` and `wind`.
  - JS `#testDisableObstaclesWind.onchange` calls `applyTestDisableObstaclesWind`:
    checked -> `tasObstaclesCall('testoff')`, unchecked -> `'teston'`; clearly
    labeled testing-only/not TAS-valid; if checked on bridge connect,
    `applyProfileSetup` silently re-applies `testoff`.
  - Documented in `README.md`, `STATUS.md`, `TECHNICAL.txt`, `COMMANDS.txt`;
    `PACK_REPORT.md` updated for the rebuilt SWF; version query bumped to
    `beta20261216p7` (`web/index.html`).
- Rebuilt production SWF via remote `tools/build-tas-beta.ps1` (base nosteam ->
  Java patches -> FFDec importScript `tools/keyboard-menus`):
  `swf/LtF3_tas_beta.swf` **59,898,448 bytes**, SHA256
  `DE594D16F0FF9F604C0A59E2F74FD2BDD233AEFBC26B15F5A4602F509784778E`
  (downloaded and locally verified by Get-FileHash; size/hash match build log).
- Verification:
  - `test-test-toggle.js` (headless Edge on new production SWF): all 7 checks
    true - defaultStock (unchecked/default stock status, spawning=1, windOff=0),
    rawWindToggle (`windoff` -> `ok|windOff=1|wind=0` and meta windOff=1;
    `windon` -> `ok|windOff=0|...` and meta windOff=0), checkboxOn (UI status,
    page status, meta spawning=0, windOff=1, wind=0), liveFlightOff (started a
    real planner flight; in-flight state ticking=1, spawning=0, windOff=1,
    wind=0, obs=0), checkboxOff (teston restored spawning=1, windOff=0 and UI
    status), reloadReapplies (checked then clicked Load SWF; after bridge
    connect spawning=0/windOff=1/wind=0; unchecking restored spawning=1/
    windOff=0), noPageErrors. Result: ALL TEST TOGGLE CHECKS PASSED.
  - `test-attempt-batch.js` (3 attempts, video recording on, new default
    15 fps): all checks passed. External test helper teleported flights at
    delays 650/80/420 ms. Attempts: #1 7030.5 ms/29 frames, #2 6004.3 ms/19
    frames, #3 6565.9 ms/24 frames; avg 6533.6 ms (24.00 frames avg, 3.7 fps
    effective), range 6004.3-7030.5 ms (1026.2 ms), best #2 6004.3 ms/19
    frames. `postSpaceTail` frames 18/19/18 (wallMs 1540.9/1614.2/1608.3);
    official ms/frames matched exact space entry. Videos: attempt 1 133293 B
    VP8 10085 ms @15fps, attempt 2 132727 B VP8 8931 ms @15fps; best blob
    replaced attempt 1 -> attempt 2 (old URL revoked, attempt 3 slower
    discarded without Blob), fetched blob matched 132727 bytes, video element
    loaded/played (currentTime advanced, dataset attempt 2), report/status/meta
    text all matched; cleanup left screen=menu; no page errors.
  - `test-attempt-batch-edge.js`: all edge checks passed (non-START rejected,
    Stop Batch aborts current attempt cleanly with ABORTED report/menu cleanup/
    buttons reset, noSpace plan fails both attempts and continues with
    STATUS COMPLETE, menu cleanup); no page errors.
  - Variance probes (headless Edge, scripted external teleport after anchor+20
    frames, 5 attempts x 22 frames, local JS reads only): pre-fix no-rec range
    1920.1 ms (ms 7448.9-9369.0; avg 8741.1) and rec range 3668.6 ms (ms
    6190.8-9859.4; avg 8843.1); post-fix no-rec range 614.1 ms (ms
    5970.8-6584.9; avg 6197.0) and rec range 500.9 ms (ms 6077.7-6578.6; avg
    6299.7), all frames 22 (range 0). Shows substantial legitimate reduction;
    residual wall jitter is browser/Ruffle frame pacing, not game logic.
  - Regressions on new SWF/web all EXIT=0: `test-sidebar-dropdowns.js`,
    `test-space-entry.js`, `test-buy-max.js`, `test-realistic-quick.js`,
    `test-pack-smoke.js`, `test-overlevels-line-smoke.js`. Right-sidebar cards
    remain collapsed `<details>` dropdowns, old TAS Attempt Report stays hidden,
    space-entry exact recorder and buy-max unchanged.

## Attempt Batch: run N TAS attempts, average/range/best, keep best-run WebM video (2026-12-17, verified)

- Requirement: run a group number of TAS attempts with the same planner, report
  the average ms, range of times, and best run; record the runs (only keeping
  the best) for human visual verification.
- UI (`web/index.html`, `web/tas.js`; version query bumped to
  `beta20261216p6`): new collapsible **Attempt Batch** dropdown
  (`<details id="attemptBatch" class="day-builder">`) inside the Day Planner
  panel (right-sidebar dropdowns and the hidden TAS Attempt Report unchanged):
  - `#batchCount` Attempts (1-999, default 10), `#batchTimeoutSec` Timeout per
    attempt (5-3600 s, default 300), `#batchRecordVideo` Record best run video
    (checked default), `#btnBatchRun` Run Attempt Batch, `#btnBatchStop` Stop
    Batch, `#batchStatus`, `#btnBatchCopy` Copy batch report,
    `#btnBatchDownloadBest` Download best run video, `#batchBestMeta`,
    `#batchReport` readonly report textarea, `#batchBestVideo` `<video
    controls playsinline muted>`.
- Implementation (`web/tas.js`):
  - `runAttemptBatch(opts)` validates bridge/planner, requires the first
    non-comment planner line to be `START` (fresh save per attempt), reads the
    START slot (1-6), resets best video/UI state and runs sequential attempts.
  - Per attempt: `attemptBatchDeleteSlotAndWaitMenu(slot)` calls
    `TAS_saves("delete", slot)` (empties slot + `Main.saveGame()` +
    `Main.returnToMainMenu()`), waits `TAS_shop state screen=menu` + 180 ms;
    clears local exact-space marker + `TAS_space("clear")` and planner globals;
    optionally starts `startAttemptBatchRecorder()`: Ruffle shadow-root canvas
    `captureStream(30)` + `MediaRecorder` (first supported mime of
    `video/webm;codecs=vp8`, `vp9`, `video/webm`, `video/mp4`; start(1000));
    calls `plannerRun()`; polls every ~25 ms (status updated ~every 400 ms).
  - Poll outcomes: local `spaceEntryRecord.seen` -> OK kind `space`, capturing
    official attempt time `ms = spaceEntryRecord.relMs` (wall ms from first
    cutscene anchor frame/wall to exact space entry), `frames =
    spaceEntryRecord.relFrame` (accepted SWF frame delta), anchorKind/
    anchorFrame/spaceFrame/alt/threshold/swfTick; `window.__tasPlannerError` ->
    FAILED kind `plannerError` (batch stops); plannerDone (after having seen
    `__tasPlannerRunning=true` and now `!armed && !running`) and TAS_day/
    TAS_shop screen `shop|endgame|menu` twice -> FAILED kind `noSpace`
    ("planner finished and returned to <screen> without reaching space entry";
    batch continues remaining attempts); per-attempt timeout -> FAILED kind
    `timeout` (batch stops); Stop requested -> ABORTED (batch stops).
  - After outcome: cancels planner flags (if active set armed=null,
    `__tasPlannerRunning=false`, wait 220 ms on space and clear stale error/log
    so cancelled waitForDayReturnToShop loops cannot pollute the next attempt),
    stops MediaRecorder (blob/mime/bytes/durationMs), records attempt
    `{index, ok, kind, aborted, error, ms, frames, anchorKind, anchorFrame,
    spaceFrame, alt, threshold, swfTick, wallMs, timestamp, video}`.
  - `summarizeAttemptBatch`: timed = ok && finite ms; best = min ms (tie fewer
    frames); averageMs, minMs, maxMs, rangeMs=max-min, averageFrames,
    minFrames, maxFrames, rangeFrames, counts total/timed/failed, bestIndex/
    bestMs/bestFrames. `formatAttemptBatchReport`: per-attempt lines
    (`#N OK <ms> ms | <frames> frames ... | *** BEST ***` or
    `#N FAILED: ...` / `#N ABORTED: ...`) + SUMMARY (attempts/timed/failed,
    average, range min-max/difference, best, best-run video kept info).
  - Best video only: each OK attempt that becomes the new best replaces the
    previous best blob/URL (`URL.revokeObjectURL` old), creates new blob URL,
    sets `#batchBestVideo.src/display:block/dataset.attemptIndex` and
    `#batchBestMeta` ("best run: #N - ms ms (frames) | video kept: bytes mime
    (duration ms recorded)"), enables `#btnBatchDownloadBest` (downloads
    `ltf3-best-attempt-<idx>-<ts>.webm`); non-best attempt blobs are discarded
    immediately. If a new better run has no video, old best video is cleared.
  - Finally: cancels any active planner flags, deletes START slot + returns to
    main menu, increments `plannerTiming.sessionSeq` (also added to
    `startLastDayTimingWatcher` loop condition so a pending final-DAY timing
    watcher from one attempt exits when the next attempt starts), marks batch
    finished/aborted/error, renders final report/status, publishes
    `window.__tasAttemptBatch`.
  - `plannerStop()` calls `requestAttemptBatchStop()` when batch running;
    `#btnBatchStop` calls `stopAttemptBatch()`. JS API exports:
    `window.tas.runAttemptBatch({count,timeoutSec,recordVideo})`,
    `stopAttemptBatch()`, `getAttemptBatch()`, `downloadBestAttemptVideo()`;
    `window.__tasAttemptBatch` is kept synced.
- Verification (production SWF unchanged **59,897,697 bytes**, SHA256
  `70BF43D31F282ACE776E67B1C5877E79FB6B4470D2B56CDBAAA9CBA3D2439578`):
  - `test-attempt-batch.js` headless Edge: 3 attempts on a slingshot plan; an
    external test helper (existing `TAS_obstacles setplayer` diagnostic)
    teleported the live flight above 200k after 650/80/420 ms delays so times
    varied (the batch runner itself uses only planner + exact space entry).
    Results: attempt 1 7066.7 ms (30 frames), attempt 2 6183.2 ms (19 frames),
    attempt 3 7087.5 ms (23 frames); summary average 6779.1 ms, range
    6183.2-7087.5 ms (904.3 ms), frames 19-30 (range 11), best #2 6183.2 ms
    (19 frames). Per-attempt videos recorded (attempt 1 201795 B/8307 ms,
    attempt 2 156901 B/7543 ms, attempt 3 178151 B/8364 ms vp8); kept best
    video blob sequence changed attempt 1 -> attempt 2 (old URL revoked, new
    URL kept; attempt 3 slower did not replace), final `bestVideo` attemptIndex
    2, 156901 bytes, mime `video/webm;codecs=vp8`, duration 7543 ms;
    `#batchBestVideo` display block, src matched best URL, dataset attempt 2,
    video metadata loaded (videoWidth>0), play advanced currentTime>0.05,
    fetched blob size matched 156901; report/status/#batchBestMeta matched;
    final cleanup left `TAS_shop state screen=menu`; run/stop/download button
    enabled states correct; snapshot published matched; no page errors. All
    checks passed.
  - `test-attempt-batch-edge.js` (same production SWF): non-START planner
    rejected with "requires the planner first line to be a START line" and no
    batch started; Stop Batch pressed during attempt 1 stopped with 1 ABORTED
    attempt ("#1 ABORTED: stopped by user"), STATUS ABORTED, menu cleanup, UI
    buttons reset; a plan that returns to shop without space (`Start 200k 1
    fast` + `Launcher buy coil`) ran both attempts as FAILED noSpace, continued
    through attempt 2, STATUS COMPLETE, timed 0/failed 2, report lines present,
    final menu cleanup; no page errors. All edge checks passed.
  - `node --check web/tas.js` passes. Docs updated: README.md, STATUS.md,
    TECHNICAL.txt, COMMANDS.txt. No SWF source/build change (web-only feature).

## Buy command max modifier via stock Shift+click (2026-12-17, verified)

- Requirement: add a modifier to `<slot> buy <item>` that buys and maxes the
  slot in one command using the game's stock Shift+click buy-max function,
  avoiding a separate `upgrade max` line and its extra shop frames.
- JS (`web/tas.js`):
  - `parseShopLine()` now parses a `max|full|all` buy modifier into
    `cmd.buyMax` and strips it from the item name: canonical trailing form
    `<slot> buy <item> max` (e.g. `Launcher buy slingshot max`,
    `Body buy El Fuego max`) and leading form `<slot> buy max <item>` are both
    accepted. `buy max` with no item fails before the SWF with
    `buy max requires an item name (e.g. Launcher buy slingshot max)`.
  - `runShopPlannerCommand()` sends arg2 `"max"` for buy lines with
    `cmd.buyMax` (`TAS_shop("buy", slot, item, "max")`); normal buy sends
    empty arg2 as before. Status for a max purchase:
    `<slot> buy <Name> max OK (level L/M, upgraded U,
    stopped=maxed|max_affordable, cost $C, upgrade cost $U, cash $X)`.
  - `realisticShopCommandPlan()` keeps the buy frame formula `2 + scroll
    frames` (the Shift key is held during the same item click), with child
    steps `slot click -> [scroll ->] shift+item click (buy max)`. This is
    2 + scroll frames instead of buy + upgrade max = 4 + scroll frames.
- SWF (`MainMenu.as` `tasShopCommand` buy branch):
  - Parses arg2 `max|full|all` as `buyMaxMode`.
  - Uses the stock Shift+click path: initializes
    `Input.instance.basicCommands.shift` (so its InputCommand is listening),
    saves `Input.instance.isKeyDown(16)`, holds virtual Shift keyCode 16 via
    `Input.instance.pressVirtualKey(16)` around `se.buyItem(entry,false)`,
    and releases it immediately after (handles exceptions without
    try/finally, which caused a FFDec-compiled VerifyError #1030 in the first
    build attempt). `ShopEngine.buyItem` then runs its stock
    `if(basicCommands.shift.isDown && !param2) upgradeItem(selectedSlot)`
    branch, whose `isKeyDown(16) || UpgradeBar.padAllLevels` branch runs the
    stock 121-iteration `upgradeItem2` all-levels loop. No cash/item/stat
    fields are written directly; medals/cash popup/cash signals match stock.
  - Returns additional response fields for `buyMaxMode`:
    `max=1|upgraded=<new level from 0>|maxLevel=<n>|stopped=maxed|max_affordable|upgradeCost=<upgrade spend>|totalCost=<purchase+upgrade spend>`
    (`cost` stays the purchase trade cost, `cash` is final). Already-equipped
    item still returns `already=1` no-op; insufficient purchase cash still
    fails before buying.
- Verification:
  - Rebuilt production SWF (no test hook):
    `swf/LtF3_tas_beta.swf` **59,897,697 bytes**, SHA256
    `70BF43D31F282ACE776E67B1C5877E79FB6B4470D2B56CDBAAA9CBA3D2439578`.
  - `test-buy-max.js` headless Edge on the production SWF (fresh saves,
    fast, realistic timings on):
    - Coil parity: baseline `Start 200k 1 fast` + `Launcher buy coil` (2f) +
      `Launcher upgrade max` (2f) ended level 2/6, cash $17, total cost 33;
      new `Start 200k 2 fast` + `Launcher buy coil max` (one line, 2f, child
      `slot click -> shift+item click (buy max)`) ended identical level 2/6,
      cash $17, total cost 33, status `launcher buy Coil max OK (level 2/6,
      upgraded 2, max_affordable, cost $10, upgrade cost $23, cash $17)`.
      Normal `Launcher sell` -> `Launcher buy coil` afterwards ended level 0,
      cash $40 (Shift not left held).
    - Balloon parity: baseline `Stage 1 buy balloon` (2f) + `Stage 1 upgrade
      max` (2f) vs one-line `Stage 1 buy balloon max` (2f): both ended level
      2/4, cash $24, cost 26; new status `stage 1 buy Balloon max OK (level
      2/4, upgraded 2, max_affordable, cost $5, upgrade cost $21, cash $24)`.
    - Leading form `Launcher buy max coil` matched trailing form (level 2/6,
      cash $17); `Launcher buy max` failed before SWF with the clear
      no-item error and left cash unchanged. No page errors; all checks
      passed.
  - Regression tests on the same final SWF passed with no page errors:
    `test-realistic-quick.js`, `test-unlock-scroll.js`,
    `test-overlevels-line-smoke.js`, `test-pack-smoke.js`,
    `test-space-entry.js`, `test-upgrade-max-userplan.js` (existing `upgrade
    max` still ends Russian Roulette level 6/10, cash $583,
    max_affordable). `node --check web/tas.js` passes.
  - Docs updated: README.md, STATUS.md, TECHNICAL.txt, COMMANDS.txt,
    PACK_REPORT.md (SWF hash/size).

## Space entry exact-frame recorder (2026-12-17, verified)

- Requirement: record the exact frame the penguin reaches space and the space
  entry (`SpaceStage`) begins. Previously the hidden/vestigial TAS Attempt
  Report tried to infer this from JS altitude polling / legacy
  `TAS_startTasAttempt` callbacks that do not exist in the current beta SWF.
- SWF changes:
  - Added patched `src.game.SpaceIndicator`
    (`tools/keyboard-menus/src/game/SpaceIndicator.as`, imported by FFDec
    `-importScript`). In `onAltChange`, after the stock
    `if(param1 >= Global.spaceAltitude)` calls
    `GameEngine.instance.toSpaceMiniGame()` (which synchronously starts the
    stock `SpaceStage` via `ScreenManager.loadSpaceMiniGame` ->
    `SpaceStage.startSpaceStage`), it calls
    `MainMenu.tasNoteSpaceEntry(param1, Global.spaceAltitude)` in a try/catch
    before `this.destroy()`. No gameplay state/path is changed.
  - `MainMenu.as`: added space-entry state
    (`_tasSpaceSeen/_tasSpaceCount/_tasSpaceFrame/_tasSpaceTick/_tasSpaceMs/
    _tasSpaceAlt/_tasSpaceThreshold/_tasSpaceSpeed/_tasSpaceAngle/
    _tasSpaceMode`), `tasNoteSpaceEntry(alt, threshold)` (records MainMenu
    `_tasTickClock` tick, SWF `getTimer()` ms, alt, threshold, player
    `speed`/`speedAngle`, game mode; synchronously calls JS
    `ExternalInterface.call("tasNoteSpaceEntry", alt, threshold, tick, ms,
    speed, angle, mode)` and stores the returned global SWF frame),
    `TAS_space` callback (`state`/`status`, `clear`/`reset`),
    `tasSpaceStateString()` (`ok|seen=..|count=..|frame=..|tick=..|ms=..|
    alt=..|threshold=..|speed=..|angle=..|mode=..|stage=..|screen=..`), and
    `tasSpaceStageActive()` (scans `ScreenManager.loadedScreens` for
    `SpaceStage`). `tasScreenState()` now checks `tasSpaceStageActive()`
    first and returns `"space"` while `SpaceStage` is active (before the
    GameEngine `"game"` check), so `TAS_shop state`/`TAS_day state` report
    `screen=space` during space entry.
- JS/UI changes (`web/tas.js`, `web/index.html`):
  - `window.tasNoteSpaceEntry` callback records `spaceEntryRecord` with
    `frame = csStats.frame` (already incremented by `window.addFrame` at the
    top of the same SWF tick -> exact accepted SWF frame), `wall`, `alt`,
    `threshold`, `swfTick`, `swfMs`, `speed`, `angle`, `mode`, anchor info
    (`anchorKind`/`anchorFrame`/`relFrame`/`relMs`: first-cutscene anchor if
    planner timing is anchored, else planner start if active, else none),
    `stageStarted=true`, `source`; returns `csStats.frame` to the SWF. It
    updates `window.__tasSpaceEntry`, the Day Planner `#spaceEntryStatus`
    row, the Planner Action Timing log/stats (`SPACE ENTRY (SpaceStage
    start) - frame #N ...`), and the status bar.
  - New Day Planner row: `#spaceEntryStatus` (default
    `Space entry: not reached`; after entry `Space entry: frame #N (+rel
    since first cutscene frame, <ms>) | alt A >= T | SWF tick K | SpaceStage
    started`), `#btnSpaceEntryCopy` (copies record JSON), and
    `#btnSpaceEntryClear` (clears local/timing marker and sends
    `TAS_space("clear")`). Each planner Run clears the marker locally and in
    the SWF before starting; SWF load / `plannerTimingBegin` /
    `plannerTimingReset` also clear local state.
  - JS API: `window.tas.getSpaceEntry()`, `window.tas.clearSpaceEntry()`,
    `window.tas.tasSpaceCall('state'|'clear')`, `window.__tasSpaceEntry`;
    `plannerTiming()` return now includes `spaceEntry`. The old hidden TAS
    Attempt Report panel stays hidden. Version query bumped to
    `beta20261216p5`.
- Verification:
  - Rebuilt production SWF without any new test hook:
    `swf/LtF3_tas_beta.swf` **59,896,633 bytes**, SHA256
    `CE1370B0ADD2F072BA19298C35B0B4378E2297F3F5BACA412CEE00AF198EDFB1`.
  - `test-space-entry.js` (headless Edge on production SWF, using the
    existing `TAS_obstacles setplayer` diagnostic to teleport the live flight
    above 200k): baseline `Space entry: not reached`,
    `TAS_space state` `seen=0|count=0|frame=-1|...|stage=0|screen=menu`;
    `Start 200k 1 fast` + slingshot plan + teleport during live flight
    recorded event at SWF frame 72 (`rel +19 since first cutscene frame 53`,
    6070 ms), alt 251053.4 >= threshold 200000, speed 187154.575, angle -90,
    Story Mode; test wrapper confirmed the synchronous callback frame 72
    equals `cutsceneStats().frame` at callback time; `TAS_space state`
    `seen=1|count=1|frame=72|tick=92|ms=14010|alt=251053.4|threshold=200000|
    speed=187154.575|angle=-90|mode=Story Mode|stage=1|screen=space`;
    `TAS_day state` and `TAS_shop state` both reported `screen=space`; UI
    status/tooltip, timing log `SPACE ENTRY (SpaceStage start)` marker,
    timing stats, and `plannerTiming().spaceEntry` all matched. Clicking
    Clear space entry reset status to not reached, local/global records to
    null, removed the timing marker, and reset `TAS_space state` to
    `seen=0|count=0|frame=-1|...`; no page errors. All checks passed.
  - Regression tests on the same final SWF: `test-overlevels-line-smoke.js`,
    `test-pack-smoke.js`, `test-rp-model.js`, `test-unlock-scroll.js`,
    `test-realistic-quick.js`, `test-sidebar-dropdowns.js` (all 8 sidebar
    dropdowns still closed; TAS Attempt Report still hidden; toggling one
    works), and `test-planner-timing.js` passed with no page errors.
  - `node --check web/tas.js` passes. Docs updated: README.md, STATUS.md,
    TECHNICAL.txt, COMMANDS.txt, PACK_REPORT.md (SWF hash/size).

## Fix: `open pack` default now stops on card screen; Immediate continue only continues when true (2026-12-16, verified)

- Bug: the `open pack` planner line (and Pack Planner generated lines) always
  called `TAS_pack("continue")` after opening the pack, whether
  `immediateContinue` was true or false. With fast settings the normal path's
  turnaround was also short, so the **Immediate continue** checkbox appeared to
  have no effect - both true and false lines auto-continued to the next state /
  main menu.
- Fix (`web/tas.js`, `web/index.html`, docs; production SWF unchanged):
  - Default (`immediateContinue` false/omitted): `runPackOpenCommand` opens the
    pack, waits for card spread (`phase=cards`, `finalArmed=1`), calls
    `syncUnlockTableFromGame()`, and **does not call continue**. The End Game
    screen remains on the opened card reveal screen awaiting Continue
    (`TAS_pack state` active=1, phase=cards, finalArmed=1, canContinue=1,
    leftScreen=0; `TAS_shop state` screen=endgame). Success status is
    `OPEN PACK <slot> OK: Pack <slot> | cards=<csv> | forced=applied|no |
    boostersLeft=<n> | continued=0 | awaitingContinue=1` (omits left,
    immediateContinue and screen).
  - Immediate continue (`"immediateContinue":true` or shorthand
    `immediate continue`): unchanged instant path - SWF `TAS_pack open` arg b
    `"1"` sets `_tasImmediateContinue` (skip selection/brightness/card-deal
    tweens, finalArmed/guard timer immediately after generateCards), JS polls at
    10 ms and immediately calls `TAS_pack continue`, then for left=1 waits up to
    5 s for `screen=menu`; success status
    `... | left=1 | immediateContinue=1 | screen=menu`.
  - A following `open pack` line now handles a prior opened card screen first:
    if starting state is phase `opening`/`dealing`/`cards`, it waits for
    `phase=cards && finalArmed=1`, calls `TAS_pack continue` (retry while
    temporarily disabled), and waits for phase `select`/`info`. Failures:
    `Could not continue previous opened pack: ...`, or
    `Previous opened pack was continued but no next pack selection is
    available` when continuing leaves the screen (e.g. last pack on a
    non-mission screen). This allows multiple pack lines in a run (normal +
    mission pack) with per-line forced results.
  - HTML pack planner description/tooltip updated: unchecked leaves the opened
    pack's card screen displayed awaiting Continue; checked skips the card
    display wait and returns to the main menu for a new START. Version query
    bumped to `beta20261216p4`.
- Verified headless Edge with temporary test-hook build (hook removed; production
  SWF unchanged **59,894,040 bytes**, SHA256
  `BFE1880EFCBF7945FB36E7917C6BA309CAB23A754C52A9423F993175B678B577`):
  - `test-pack-lines-fix.js`: generated unchecked line
    `open pack 1 {"forceEnabled":true,"forcePack":1,"cardCount":5,
    "forcedCards":["elFuego","","","",""]}` parsed
    `immediateContinue:false`; checked line had `"immediateContinue":true`.
    Duplicate `elFuego,elFuego` line rejected before opening (pack stayed
    active phase=info, cardsGenerated=0). Running the unchecked line opened
    Pack 1 cards `elFuego,bazooka,bp3,rocketeer,dubstepDrive`,
    `forced=applied`, `boostersLeft=0`, `continued=0`, `awaitingContinue=1`;
    after it `TAS_pack state` was `active=1 phase=cards selectedSlot=1
    boostersLeft=0 cardsGenerated=5 finalArmed=1 leftScreen=0 canContinue=1`,
    `TAS_shop state` was `screen=endgame` (NOT menu), Shop Scroll Table El
    Fuego checkbox checked; manual `TAS_pack continue` returned
    `ok|cards=...|boostersLeft=0|left=1` and shop state then `screen=menu`.
    Then a fresh testendgame screen + immediate line with a still-unowned
    `volcano` (global Pack Planner force state disabled to prove embedded line
    config wins) returned cards `volcano,thunderbird,bp3,balloonBoost,superman`,
    `forced=applied | boostersLeft=0 | left=1 | immediateContinue=1 |
    screen=menu`; `TAS_pack state` became `active=0 phase=none` and `TAS_shop
    state` `screen=menu`; `Start 200k slot2 fast` succeeded from that menu
    (`screen=shop`, coil bought). A second generated immediate line (Pack 2,
    12 cards, forced `spearhead`) on another fresh testendgame screen opened
    12 cards containing `spearhead` with `forced=applied | boostersLeft=0 |
    left=1 | immediateContinue=1 | screen=menu`. No page errors.
  - Production SWF smoke `test-overlevels-line-smoke.js` (overlevels states
    `On|1|1` -> `Off|0|0` -> `Over-levels only|1|0` -> `On|1|1`, Add Pack
    Line + immediate JSON generation/parse, no page errors) and
    `test-pack-smoke.js` (52 rows/force selects, 92-row order match, no page
    errors) passed. `node --check web/tas.js` passes.

## Pack Planner lines + Immediate continue + Over-levels off option (2026-12-16, verified)

- **Over-levels off option**: new checkbox `#overlevelsOff` **Turn off over-levels
  (bonus upgrades Off)** in the top profile controls row (default unchecked =
  stock `On`). `web/tas.js applyProfileSetup()` sends
  `TAS_profile("bonusupgrades", "Off"|"On")` on bridge connect, checkbox change
  (onchange calls applyProfileSetup), Apply Profile Setup and before planner
  START/direct lines; status reports `bonusShopUpgrades=Off` /
  `overlevelsOff=true`. SWF `MainMenu.tasProfileCommand` adds dedicated actions
  `bonusupgrades|bonusupgrade|overlevels [On|Over-levels only|Off]` and
  `set/option bonusupgrades|bonusupgrade|overlevels|overlevel <value>` mapping
  to `ProfileState.optionBonusUpgradesMode` (`On` / `Over-levels only` / `Off`),
  and appends `bonusUpgrades=<mode>|overLevels=1/0|bonusBuffs=1/0` to the
  standard profile state return. Stock game `overLevelsOn = mode != "Off"`,
  `bonusBuffsOn = mode == "On"` (both also gated by
  `missionTurnsOffBonusShop`); with `Off`, `GameStateItem.overLevelsTurnedOff`
  is true for body/launcher/stage/boost/bonus, `flightLevelAt` clamps to
  `maxLevel`, `isMaxed` uses `level>=maxLevel`, `overLevelEnabled` is false,
  and bonus shop items report disabled/ignored (bonus buffs off). So the
  checkbox matches the game's own Options > Bonus shop upgrades = Off setting;
  `TAS_profile("bonusupgrades", "Over-levels only")` is also available through
  the callback for turning off only bonus buffs while keeping over-levels.
- **Pack Planner makes planner lines like Add DAY Line**: new
  `#btnPackAddLine` **Add Pack Line** button and `#packLineImmediateContinue`
  **Immediate continue** checkbox inside the Pack Planner. `buildPackLine()`
  snapshots the current pack selection (`forcePack` 0-4; Mission 0 opens slot
  1), card count (`cardCount` 1-12), enabled flag (`forceEnabled`),
  `forcedCards` array and (when the checkbox is ticked)
  `"immediateContinue":true`, producing
  `open pack <slot> {"forceEnabled":true,"forcePack":1,"cardCount":5,
  "forcedCards":["elFuego","","","",""],"immediateContinue":true}`;
  `addPackLine()` validates an enabled formation (refuses invalid with
  `PACK line failed: ...`) and appends the line to `#plannerText` with newline
  like `addDayLine()` (status `Added PACK line: ...`). `parseOpenPackLine(line)`
  accepts bare `open pack <slot>` (legacy global Pack Planner force state),
  shorthand trailing `immediate continue` / `immediateContinue` / `immediate`,
  and JSON object after slot with keys/aliases `forceEnabled|enabled`,
  `forcePack|pack`, `cardCount|count`, `forcedCards|cards|forced`,
  `immediateContinue|immediate_continue|immediate`; unknown trailing tokens
  fail `open pack unknown options: ...`, bad JSON `open pack JSON error: ...`,
  slot still `1-4` only. Each line executes with its own force config:
  `runPackOpenCommand(slot, {forceConfig, immediateContinue})` validates the
  effective config for the target (`forcePack:0` mission), sends that line's
  `TAS_pack force` spec before opening (including a disabled spec when
  `forceEnabled:false`, so configs do not leak between lines), and updates the
  unlock table after each pack so later lines validate against newly unowned/
  owned items. Thus multiple pack lines in a plan can each force different
  results. `window.tas` exposes `buildPackLine`, `addPackLine`,
  `parseOpenPackLine`, and `openPack(slot, {forceConfig, immediateContinue,
  manual, waitMs})`. `applyPackForceToSwf` now delegates to
  `applyPackForceConfigToSwf(st, {silent, updateUi})` shared by global UI and
  per-line configs.
- **Immediate continue (SWF + planner)**: `TAS_pack("open", slot, immediateArg)`
  accepts second arg `1/true/immediate/immediateContinue` ->
  `tasPackOpen(slot, immediate)` -> `tasOpenSlot(slot, immediate)` sets
  `_tasImmediateContinue` and returns `ok|slot=N|immediate=0/1`. In
  EndGameScreen: `selectPack` skips the selected-pack selection tween and calls
  `selectFinished` immediately; `selectFinished` sets `_packBrightness=1` so
  `tickBrightness` skips brightness frames and calls `generateCards` on the next
  tick; `generateCards` applies card effects/saves/stats as normal, skips all
  per-card deal tweens, sets `_tasFinalArmed=true` and `_closeFailureMsgTimer =
  -1000` (clears the 250 ms final-click guard, still blocked by
  `_disabledLeavingScreen` failure state) at the end. `_tasImmediateContinue` is
  consumed in generateCards and reset in init/offerNextBooster/destroy.
  JS `runPackOpenCommand` with immediateContinue polls at 10 ms until
  `cardsGenerated>0` in phase cards/dealing/finalArmed, calls
  `TAS_pack continue` immediately without waiting for card display, syncs
  unlock table, and when `left=1` polls `TAS_shop("state")` up to 5 s for
  `screen=menu`; success status appends `immediateContinue=1` and
  `screen=menu` (e.g. `OPEN PACK 1 OK: Pack 1 | cards=elFuego,bp3,spearhead,
  catapult,superman | forced=applied | boostersLeft=0 | left=1 |
  immediateContinue=1 | screen=menu`). This returns to main menu for a new
  `START` command; with a remaining booster (`boostersLeft>0`, `left=0`) stock
  offerNextBooster shows the next pack selection instead. Non-immediate lines
  keep the normal speed-up/card-deal wait and omit the immediate status fields;
  bare `open pack <slot>` remains backward compatible.
- Rebuilt production SWF (without temporary test hook): `swf/LtF3_tas_beta.swf`
  **59,894,040 bytes**, SHA256
  `BFE1880EFCBF7945FB36E7917C6BA309CAB23A754C52A9423F993175B678B577`.
  `web/tas.js` syntax-checked (`node --check`).
  Tests:
  - Temporary test-hook build (removed from final production SWF)
    `test-pack-lines.js`: production-equivalent checks all passed, no page
    errors: overlevels default `On|overLevels=1|bonusBuffs=1`; checked ->
    `Off|0|0`; `set bonusupgrades Over-levels only` -> `Over-levels only|1|0`;
    unchecked -> `On|1|1`; Add Pack Line with Immediate continue generated JSON
    line parsed to forceEnabled true/forcePack1/cardCount5/forcedCards elFuego/
    immediateContinue true, unchecked line had no immediate true, manual token
    `open pack 2 immediate continue` parsed slot2 immediate true, manual JSON
    alias fields parsed pack4 count12 forced array length12 first elFuego,
    bad slot/JSON/tail returned errors. Duplicate-force line rejected before
    opening (`Pack Planner forced formation rejected: Duplicate item card in
    one pack: elFuego ...`) with pack screen left `phase=info` unopened. Global
    Pack Planner force state changed to disabled did not affect the embedded
    line: opening forced Pack 1 (`elFuego`) returned cards
    `elFuego,bp3,spearhead,catapult,superman`, `forced=applied`,
    `boostersLeft=0`, `left=1`, `immediateContinue=1`, `screen=menu`; shop
    state `screen=menu`, unlock table El Fuego checked, unlocked ids
    `spearhead,superman,elFuego,catapult`; `Start 200k slot2 fast` then
    succeeded from main menu (shop state `screen=shop`, coil bought). A second
    generated line with different embedded config (forcePack2, 12 cards,
    forced volcano, immediate continue) on a fresh testendgame screen returned
    12 cards containing volcano, `forced=applied`, `immediateContinue=1`,
    `screen=menu`.
  - Production SWF smoke `test-overlevels-line-smoke.js` (default profile
    `On|overLevels=1|bonusBuffs=1`; `#overlevelsOff` unchecked; checked ->
    `Off|0|0` with status `bonusShopUpgrades=Off overlevelsOff=true`;
    `set bonusupgrades Over-levels only` -> `Over-levels only|1|0`; unchecked ->
    `On|1|1`; Add Pack Line with Immediate continue generated exact JSON line
    parsed to forceEnabled true/forcePack1/cardCount5/forcedCards
    `[elFuego,"","","",""]`/immediateContinue true; shorthand
    `open pack 2 immediate continue` parsed slot2 immediate true; `#btnPackAddLine`
    and `#packLineImmediateContinue` exist) and regression `test-pack-smoke.js`
    (52 rows, 92-row SWF order match, 52 force selects + 5 slot selects, no
    page errors), `test-rp-model.js` (Steam RP model values unchanged, no page
    errors), `test-unlock-scroll.js` (bonusUpgrades=On|overLevels=1|bonusBuffs=1
    in profile state, 52 unlock items, Select None 10/10/10/10, Select All
    24/18/24/26, scroll table rows/checks; no page errors),
    `test-realistic-quick.js` (Start 200k 1 fast / buy coil / upgrade 1 / sell
    all 2-frame realistic timing, no page errors).

## Pack Planner Steam RP (Sardines) odds model + speedrun note (2026-12-16, verified)

- Added optional Steam-logged-in Sardines/RP model to the Pack Planner
  (`#packRpModelEnabled`, off by default; `#packRpHours` effective hours since
  last RP 0-240 default 1; `#packRpHalved` after-booster/second-of-run odds x0.5;
  live `#packRpModelInfo`; explanatory `#packRpModelNote`). Off keeps the normal
  non-Steam browser display (`Steam only` in RP cells). On simulates base
  `pickRpCards` inside the existing deterministic 4,000-roll pack model per pack
  column: `rpOdds = interpolate2(0.25, 1.5, 1, 36, hours, 0.8)` with
  `hours<1 => 0.05+0.2*max(0,hours)` and `*0.5` if halved; while `rpOdds>0`,
  roll `rand() <= rpOdds` then `rpOdds -= 1`; successful rolls pick rp1..rp5 by
  hours bucket weights (`<=1h` 7/6/3/0/0; `<=4h` 2/12/10/3/0; `<=8h`
  0/4/6/2/0; `<=12h` 0/1/4/5/1; `<=24h` 0/0/2/6/2; `<=48h` 0/0/2/10/3; `>48h`
  0/0/0/10/3); RP cards are added before the final shuffle/display so when the
  list exceeds card count a uniform slice models them taking/displacing slots.
  `#packOddsNote` updates to describe model ON effective hours/bucket or
  non-Steam OFF; Copy report text includes the RP model note/info and odds note.
  `window.tasPackInternals` adds `rpWeights(hours)`, `rpBaseOdds(hours, halved)`,
  `rpModelConfig()` and optional `odds({enabled,hours,halved})`.
- **Speedrun note correction (verified from `CardOdds.pickRpCards` and
  `ProfileState.initProfileState`):**
  - Code facts: `pickRpCards` returns immediately unless
    `KongregateStuff.isLoggedIntoSteam` and also for paid
    `BoosterPackScreen` (`_fromBoughtBooster`). A fresh profile sets
    `timeAtLastRpEarned = now`; `recordSardineEarned` resets it whenever an RP
    card is earned. For a normal first pack (`!_afterBooster && !_secondOfRun`)
    the code first subtracts `HOURS_PER_RUN = 1` hour from
    `timeAtLastRpEarned` before computing `hours = (now - timeAtLastRpEarned) /
    1h`, so a fresh-profile first pack is ~1h + real elapsed time (any positive
    real elapsed time puts it just above 1h into the `>1h..<=4h` bucket).
    After-booster packs reuse previous `sardineHours` and halve `rpOdds`;
    reopened mission packs use `_secondOfRun` and halve `rpOdds`.
  - **rp3 can always be rolled in a normal speedrun under 48 effective hours**
    (rp3 weights: <=1h 3, <=4h 10, <=8h 6, <=12h 4, <=24h 2, <=48h 2; only
    >48h is 0). Conditional on an RP roll succeeding. In the `>48h` bucket only
    rp4/rp5 remain (10/3; rp1/rp2/rp3 = 0).
  - **rp5 can't be rolled until >8 effective hours** (rp5 weight 0 through
    <=8h, 1 at <=12h, then 2/3/3). On a fresh-profile first pack that is >7
    real hours because of the +1h HOURS_PER_RUN credit; so rp5 is indeed gated
    behind many hours in a normal short speedrun.
  - **rp4 is NOT only rollable after many hours**: rp4 is 0 only in the <=1h
    bucket and has weight 3/27 in >1h..<=4h (then 2/5/6/10/10). Because a
    normal fresh-profile first pack adds the 1h credit, any real elapsed time
    beyond zero lands in the >1h..<=4h bucket, so rp4 can be rolled in a short
    speedrun too. Only <=1h effective (e.g. reopened second-of-run with no +1h
    credit within an hour of the last RP) has rp4 disabled. The in-UI speedrun
    note states this correction explicitly (rp3 always in normal <48h speedrun,
    rp5 >8 effective hours, rp4 >1 effective hour and therefore possible in
    short fresh-profile speedruns).
- Verified headless Edge (`test-rp-model.js`): default off shows `Steam only`
  for all rp cells, note controls exist; Select None 5-card pack: hours=1.5
  (`>1h..<=4h`, rpOdds=0.292, weights 2/12/10/3/0) cells rp1 1.8%, rp2 12%,
  rp3 9.7%, rp4 2.6%, rp5 0%; hours=1 (`<=1h`, rpOdds=0.25, weights 7/6/3/0/0)
  cells rp1 10%, rp2 8.3%, rp3 4.3%, rp4 0%, rp5 0%; hours=2 halved rpOdds
  0.161 x0.5 cells 1.1/6.5/5.4/1.6/0%; hours=10 (`>8h..<=12h`, rpOdds 0.672,
  weights 0/1/4/5/1) cells 0/4.7/22/27/5.3%; hours=60 (`>48h`, rpOdds 1.5,
  weights 0/0/0/10/3) cells 0/0/0/77%/26%; `rpWeights`/`rpBaseOdds` values
  match 1h 7/6/3/0/0 odds .25, 1.5h 2/12/10/3/0 .292, 4h .425, 8h
  0/4/6/2/0 .595, 10h 0/1/4/5/1 .672, 24h 0/0/2/6/2 1.143, 48h 0/0/2/10/3
  1.5, 60h 0/0/0/10/3 1.5; no page errors. JS `node --check web/tas.js` passes.

## Pack Planner + open pack + game-order Shop Scroll Table unlock sync (2026-12-16, verified)

- **Pack Planner window** (separate collapsible `<details id="packPlanner">` inside
  the Day Planner panel, same style as `DAY action builder`, titled **Pack
  Planner**): contains the pack/unlock report (`#packReportText`, Copy report
  text), `#packForceEnabled` (**Enable forced cards (non-stock)**, off by
  default), `#packForcePack` pack selection menu (Pack 1 leftmost, Pack 2,
  Pack 3, Pack 4 rightmost, Mission pack internal slot 0 opened via slot 1),
  `#packForceCount` cards-in-pack override (1-12, default 5), `#packForceSlots`
  per-slot force menus (Auto base random or any of the 52 cards grouped by
  category), `#packForceStatus/#packForceValidation/#packForceWarning`,
  `#btnPackForceApply` / `#btnPackForceClear` / `#btnPackReportCopy`, and
  `#packChanceTable` with all 52 base-game cards (30 item cards from
  `CardOdds.getListOfPossibleItems`, 6 Omega fragments, `bp0..bp6`,
  `consumable1..4`, `rp1..5`) with columns Card, Type, Rule/weight, Pack 1-4,
  Mission and Per-card force. Odds cells are deterministic Pack Planner
  estimates (4,000 simulated pack rolls per pack column using mirror of
  CardOdds: unowned item count `itemComp` 0.2..0.75*bias, high-odds 8x weight
  lists 7/7/8/8 for Packs 1-4, BP count/budget, loc6 1/2 omega cap, consumable
  25% each, budget BP rolls; day 1 runShare, default balance, non-Steam browser
  so RP rows show `Steam only`). They recompute for the selected card count and
  current Unlocked table checkboxes; `#packOddsNote` states the assumptions.
  Force state persists in `localStorage` `ltf3_tas_pack_force_v1` and is sent to
  the SWF via `TAS_pack("force", "enabled;pack;count;card1,card2,...")` on every
  change, bridge connect/profile setup, and before opening a pack. Full report:
  `PACK_REPORT.md`.
- **Forced-card validation (JS + SWF)**: `validatePackForceFormation` in
  `web/tas.js` and `CardOdds.tasApplyForcedCards` in the SWF enforce base-game
  rules: unique item cards per pack (duplicate `elFuego,elFuego` rejected:
  `Duplicate item card in one pack: ...`), unique omega fragments, already-owned
  items/omegas rejected, item/omega/consumable/RP maxima for the pack
  size/unowned pool, and category feasibility (enumerates item/BP base ranges,
  loc6 1/2 roll, omega/consumable caps; e.g. 1 item + 4 BP in a 5-card pack with
  30 unowned items is rejected as not achievable because base must roll 3-4
  item cards). Invalid UI config is sent disabled (`force=0`) so stock packs
  remain; if a raw invalid config reaches the SWF, base random cards are kept
  and `TAS_pack state` reports `forceApplied=0` / `forceError=<reason>`.
- **SWF pack automation** (`tools/keyboard-menus/src/cards/CardOdds.as` +
  `src/gui/menus/EndGameScreen.as`, imported by FFDec importScript):
  - `CardOdds` static force config + `tasSetForceConfigFromString` /
    `tasClearForceConfig` / `tasApplyForcedCards` (feasible target category
    vector closest to the base roll; places forced positions, preserves base
    cards/unique unowned picks in auto slots or fills feasible fresh cards;
    writes `pickedCards[0..count-1]`; sets `tasLastForceApplied`/`Error`).
  - `EndGameScreen` state fields/hooks: `_tasPacksReady` (enablePackClicks),
    `_tasFinalArmed` (cardSpreadFinished/generateCards/selectPack/
    offerNextBooster/onFinalClick), `_tasLeftScreen` (onFinalClick/destroy),
    `tasLastCards/tasLastPackSlot/tasLastCardCount/tasLastForceApplied/
    tasLastForceError`, auto `tasSpeedUpNow()` after auto-selectPack, force
    count override in `generateCards`, `tasHasInstance/tasPackState/tasPackOpen/
    tasPackContinue/tasPackSpeedUp`, instance `tasGetStateString/tasOpenSlot/
    tasContinueFinal/tasSpeedUpNow`; `tasEnsurePackSelection` advances a
    first-game info panel through the stock `showBoosters` path and waits for
    pack clicks (`_tasPacksReady`) before selecting; mission packs only allow
    slot 1. `MainMenu.tasScreenState` reports `endgame` when EndGameScreen is
    active (also via loadedScreens EndGameScreen/BoosterPackScreen).
  - `MainMenu.tasPackCommand` registered as `TAS_pack(action, a, b, c)`:
    `state`, `open <1-4>`, `continue|final|next`, `speed`, `force|config`,
    `clearforce`.
- **Planner `open pack <slot>`** (slot 1-4, 1 leftmost, 4 rightmost): after a
  game-ending `DAY`, `waitForDayReturnToShop` returns on `screen=endgame` when
  `TAS_pack state active=1` (status `reached End Game pack screen in ...`), not
  just shop. `runPackOpenCommand` validates target force config (mission slot 0
  handled), applies it, calls `TAS_pack open` (retries `not ready`), uses
  `TAS_pack speed`, waits for `phase=cards/finalArmed=1`, calls
  `TAS_pack continue`, syncs the unlock table from the game, and reports
  `OPEN PACK <slot> OK: Pack <slot> | cards=<csv> | forced=applied|no |
  boostersLeft=N | left=0/1` (mission label `mission pack (internal slot 0,
  opened via slot N)`). `forceError` fails the line with `Forced card formation
  was not applied: <reason> (base random cards were used: <cards>)`; bad slot
  fails before SWF with `open pack <slot> requires slot 1-4 ...`. Pending final
  DAY timing watcher also treats `screen=endgame` + active pack screen as a
  completed day.
- **Shop Scroll Table changes**: rows are now listed in the same order as the
  game (`orderedScrollCatalog`: body/launcher/stage/boost in
  `TAS_profile("shoplist", type, "all")` cost-sorted SWF order; verified 92 rows
  match `shoplist all` row-for-row, mismatch index -1). Unlocked column shows a
  checkbox only for the 52 non-default unlockable items (toggling calls
  `setCustomItemUnlocked` -> Custom Unlock Settings -> `applyProfileSetup`);
  always-available items show **`default`** (40 cells). Unlocked/Row/Auto scroll
  follow live game unlock flags.
- **Unlock sync on START / after packs**: SWF now keeps original unique unlock
  keys (e.g. `elFuego`, `dodoBody`, `omegaBalloon`) and rewrites only shared
  `extraItems`/`ltf2` entries to per-item `tasitem:<id>` tokens. `TAS_profile
  ("unlocked")` returns the game's actual unlocked item ids via
  `ContentUnlocking.IdIsUnlocked` for body/launcher/stage/boost. `plannerRun`
  calls `syncUnlockTableFromGame` before `applyProfileSetup` whenever the first
  line is `START`: it updates `customUnlockSettings` (and persisted localStorage
  / modal / table checkboxes) to match the game, then applies that corrected
  selection; naturally unlocked pack cards and external game-side keys are
  preserved and reflected. Verified e2e: after forced pack 1
  (`elFuego,bp4,rocketeer,propellerBoost,dubstepDrive`) game unlocked ids
  `rocketeer,elFuego,dubstepDrive,propellerBoost` and table checkboxes were
  auto-checked (El Fuego row 8); a direct game-side `hedgehog` unlock left the
  table unchecked, after next `START` hedgehog checkbox became checked and the
  game preserved it.
- Rebuilt production SWF (without test hook; source/tree match local):
  `swf/LtF3_tas_beta.swf` **59,892,721 bytes**, SHA256
  `968DE40CF1130E0C935AA73421245EFBE5A9EA6B1A1A241502FA7DAC6AAF0F95`.
  Tests: `test-pack-smoke.js` (production SWF UI/state/order/validation, no
  page errors); `test-pack-e2e.js` (temporary testendgame test build removed
  from production: force UI -> `open pack 1` forced cards `elFuego,bp4,
  rocketeer,propellerBoost,dubstepDrive`; JS owned-elFuego stale force rejected
  before open; Pack 2 12-card override `spearhead` produced 12 cards with
  spearhead; raw SWF duplicate force `volcano,volcano` kept base random cards
  with `forceApplied=0` and `forceError=Duplicate item card in one pack:
  volcano ...`; no page errors); `test-unlock-scroll.js`,
  `test-realistic-quick.js`, `test-realistic-planner.js`,
  `test-upgrade-max-userplan.js` regression all pass. Docs updated README /
  STATUS / TECHNICAL / COMMANDS and new `PACK_REPORT.md`.
- Note: this supersedes the earlier Custom Unlock Settings SWF note that said
  all unlockable entries were rewritten to `tasitem:<id>`; now only shared
  `extraItems`/`ltf2` entries are rewritten, so natural item-card unlocks and
  `CardOdds` ownership checks work. The earlier "locked items show Locked"
  table cell was replaced by an interactive checkbox / `default` text.

## Realistic shop timings + editable Shop Scroll Table + Custom Unlock Settings (2026-12-16, verified)

- **Realistic shop timings now implemented in the planner** (checkbox
  `#realisticShopTimings` in the Day Planner row, checked by default). Shop
  planner lines no longer complete as 0-frame synchronous callbacks in normal
  use: each line waits the realistic number of accepted SWF frames for its
  equivalent input sequence, applies the same stock TAS_shop transaction
  command, and lets the final rendered frame land so Planner Action Timing
  records the exact frame duration. `web/tas.js` resolves frame waits directly
  from `window.addFrame` (`waitSwfFrameAtLeast` / exact frame waiters; no
  setTimeout polling overshoot): wait `n-1` frames, run `TAS_shop`, then wait
  until `startFrame+n`. Timing panel action entries add a child line
  `simulated input: ...` (and scroll-frame source note when applicable).
  - Formulas (fast settings, one click/frame): buy = **2 + scroll frames**
    (`2 + itemScrollExtraFrames(item)`); direct sell / quick sell = **2**;
    swap (`sell -> item`) = **3 + scroll frames** of replacement; upgrade or
    downgrade `max|full|all|bare` (stock all-levels / Shift+click equivalent) =
    **2**; numeric N levels = **N+1**; invalid amount = 1. Unchecking
    `#realisticShopTimings` restores the old 0-frame sub-frame behavior.
  - Verified headless Edge (`test-realistic-planner.js`): default all
    unlocked plan Start 200k 1 fast / Launcher buy slingshot / END / DAY
    slingshot hold70 abort55 / Launcher sell / Stage 1 buy sonic burst / END /
    DAY emptyLauncher abort25 gives `Launcher buy slingshot - 2 frames`,
    `Launcher sell - 2 frames`, `Stage 1 buy sonic burst - 3 frames` (Sonic
    Burst auto scroll=Yes with all stage items unlocked); with custom unlocks
    Select None, `Stage 1 buy sonic burst - 2 frames` (row 6, auto scroll=No).
    In-shop planner lines: `Body buy El Fuego` all unlocked = 3 frames
    (row 15, scroll Yes); override Use scroll off = 2 frames; override Scroll
    frames=2 = 4 frames (after `Body sell` 2 frames); custom locked El Fuego
    fails after 2 frames with `Item is locked by Custom Unlock Settings: El
    Fuego! (elFuego)`; selecting only El Fuego (row 9, scroll Yes) makes
    `Body buy El Fuego` succeed in 3 frames. Regression
    `test-upgrade-max-userplan.js` still passes all lines with no page errors.
- **Custom Unlock Settings window**: new button `#btnCustomUnlock` ("Custom
  Unlock Settings...") opens modal `#customUnlockOverlay` titled **Custom
  Unlock Settings** with one checkbox per unlockable shop item (52 items
  generated from Registry.as: 14 body, 8 launcher, 14 stage, 16 boost; grouped
  by slot, name + cost, id tooltip). Select All / Select None buttons; the
  existing `#unlockAllItems` checkbox is synced as a tri-state master (all /
  indeterminate / none). State persists in localStorage
  `ltf3_tas_custom_unlocks_v1` (default all unlocked to preserve previous
  behavior). `applyProfileSetup()` sends the selected item IDs to the SWF via
  `TAS_profile("unlocks", "<csv>"|"ALL")`; it now runs automatically on SWF
  bridge connection (with retry until the callback accepts it), on every
  checkbox/Select All/None change, and awaited before planner START (or
  direct planner lines). E.g. selecting only El Fuego returns body shoplist
  count=11; Select None returns base-only counts 10/10/10/10; Select All
  returns 24 body / 18 launcher / 24 stage / 26 boost.
  - SWF changes: `PatchShopUnlock.java` no longer hardcodes
    `ProfileState.hasItemUnlockKey -> true` (restored original method scanning
    `itemUnlockKeys`; music unlock key / `ShopMenuScreen.isPlaceholder` remain
    patched). `MainMenu.as` patches all non-hidden unlockable Registry entry
    unlockKeys once to `["masterUnlock", "tasitem:<id>"]` (hidden entries stay
    `["hidden"]`), clears/destroys `ProfileState.itemUnlockKeys`, and adds
    either `masterUnlock` (ALL) or `tasitem:<id>` tokens for selected items in
    `tasApplyUnlockConfigNow()` (applied from TAS_profile unlocks / dirty
    hook in tasDayTick & tasShopCommand). `TAS_profile("shoplist", <type>)`
    returns the exact live filtered/price-sorted BuyBar id list
    (`ContentUnlocking.filterLockedItemsOut` + same cost comparator as
    ScrollList). `TAS_shop` buy and sell-replacement now reject locked items
    with `Item is locked by Custom Unlock Settings: ...` /
    `Replacement item is locked by Custom Unlock Settings: ...`. Per-item
    control works even for items that shared original keys (`extraItems`,
    `ltf2`). Default all unlocked keeps existing plans/tests working.
- **Editable Shop Scroll Table**: new right-sidebar collapsible panel
  `#scrollTablePanel` ("Shop Scroll Table") lists all 92 visible shop items
  from `SHOP_ITEM_CATALOG` (body/launcher/stage/boost incl. EMPTY rows; hidden
  internal entries excluded). Columns: Slot, Item (name + id), Cost, Unlocked
  (auto from SWF list), Row (auto 1-based position in sorted BuyBar list),
  Auto scroll (auto, visible-row threshold 6: rows 1-6 visible, row >=7 needs
  scroll; corresponds to ScrollList LIST_MASK_HEIGHT 356 / NODE_SPACING 60),
  Use scroll (editable checkbox; defaults to Auto, toggling creates override),
  Scroll frames (editable 0-120 number, default 1; added to buy/swap frames
  when Use scroll is on), Auto button per overridden row, filters by slot /
  Only scroll-needed, Refresh from SWF, Reset edits. Overrides persist in
  localStorage `ltf3_tas_scroll_overrides_v1`. The auto columns refresh from
  the SWF `TAS_profile("shoplist", ...)` response on unlock changes and are
  read/refreshed in `plannerRun` before START (and before direct lines), so
  the table dynamically reflects currently unlocked items. Verified user
  example: with all unlocked Sonic Burst is row 9 / Auto scroll Yes (3f buy);
  with custom Select None it is row 6 / Auto scroll No (2f buy). El Fuego is
  row 15 / scroll Yes (3f) with all unlocked, row 9 / scroll Yes (3f) with
  only El Fuego unlocked, 2f with Use scroll override off, 4f with Scroll
  frames=2, back to 3f after Reset edits. Relaxed/unlisted items that are
  always available remain always unlocked; locked items show Locked and Row —.
- Rebuilt SWF: `swf/LtF3_tas_beta.swf` **59,874,710 bytes**, SHA256
  `ED42E031EFAB1FE4F58A77128D1D9B0718F8CDDC5AA3D8D8B4778A806C019781`
  (built remotely with `PatchShopUnlock.java` compiled; local download hash
  matches). `web/tas.js` syntax-checked; UI/JS files uploaded with the SWF.
  Tests: `test-unlock-scroll.js`, `test-realistic-planner.js`,
  `test-realistic-quick.js`, plus existing `test-upgrade-max-userplan.js`
  regression; no page errors.

## Planner timing refinements + real-input shop click frame tests (2026-12-16, verified)

Planner Action Timing refinements (`web/tas.js` + `tools/keyboard-menus/src/gui/MainMenu.as`):

- 0-frame `TAS_shop` actions (callbacks run synchronously between accepted SWF
  frames) are now rendered
  `0 frames (<1 frame, sub-frame callback) (X ms)` instead of plain `0 frames`.
  This applies to shop lines such as `Launcher buy slingshot`, `Launcher sell`
  and `Stage 1 buy sonic burst` when they execute between ticks.
- `DAY` launcher-fire timing now uses SWF ready/done timestamps instead of JS
  click wall time: `MainMenu` sets `_tasDayReadyTick/_tasDayReadyMs` when the
  launcher becomes ready and `_tasDayDoneTick/_tasDayDoneMs` in
  `tasDayComplete`; both pairs reset in `tasDayCleanup` and are exposed in
  `TAS_day state` as `dayReadyTick`, `dayReadyMs`, `dayDoneTick`, `dayDoneMs`.
  `web/tas.js` computes `launcher fire: <dayDoneTick-dayReadyTick> game frames
  (<ms>), fired at <elapsed>` (falling back to the old JS click timing if the
  fields are absent). Pre-armed/auto launchers show e.g.
  `launcher fire: 0 game frames (0 ms), auto-fired at ready at <elapsed>`.
- A final `DAY` whose background watcher has not yet seen the shop return gets
  `[day in progress...]` on its summary line; it is removed once the watcher
  fills in `day results`.
- Verified headless Edge (`test-planner-timing.js`, Start 200k 1 fast / buy
  slingshot / END / DAY slingshot hold70 abort55 / sell slingshot / Stage 1
  buy sonic burst / END / DAY emptyLauncher abort25): no page errors; 8
  entries; `Launcher buy slingshot - 0 frames (<1 frame, sub-frame callback)
  (52.4 ms)`; DAY 1 `launcher fire: 49 game frames (1297 ms), fired at 6369 ms
  since first cutscene frame`; DAY 2 `launcher fire: 0 game frames (0 ms),
  auto-fired at ready at 15276 ms since first cutscene frame`; DAY 2 results
  ($11 -> $10583, day 2 -> 3, flight 70 game frames/2489 ms) were filled in by
  the background watcher after the planner finished.

Real-input shop-action frame requirements (headless Edge, fresh saves, stock
shop UI handlers and hitboxes; `TAS_shop` NOT used inside the measured click
sequences):

- Method: fresh save via planner START; measured with an in-page tick hook on
  `window.addFrame` that dispatches real canvas pointer/mouse events
  (move/down/up/click) at mapped canvas coordinates in microtasks between
  accepted SWF frames. `gap=k` means `waitTicks(k)` between click 1 and click 2;
  the action takes effect on the next tick, so completion frame count = k+1
  (gap=1 = slot click on frame 1, second click on frame 2 = exactly 2 frames).
  gap=0 sends both clicks between the same two ticks (sub-frame, 1 rendered
  frame, not a normal one-click-per-frame input). Actual CDP `page.mouse`
  clicks with SWF ticks frozen/thawed one at a time via `window.addTickGate`
  confirmed the same results for Slingshot buy, Coil buy + upgrade, and
  Ctrl+quick-sell.
- Fast settings ON (UI animations Off; this is what the default auto-skip
  checkbox applies): one click per frame, final panel positions are live on
  the next frame.

  | Shop action | Real click sequence (from idle, panel closed) | Frames | Verified detail |
  |---|---|---|---|
  | Buy item into empty slot | click slot -> click item row | **2** | gap1: Slingshot $50->$10 launcher; Body Trash Can $10583->$10571; Stage 1 Balloon; Boost 1 Pingu Balloon. gap0 also works in 1 rendered frame (two clicks between same ticks). |
  | Buy + max levels | click slot -> Shift+click item row | **2** | Slingshot bought and upgraded level0->15 (maxLevel 6 + over-levels), cash $10583->$1286. |
  | Upgrade +1 | click slot -> click `+` (idle) / click `+` (panel open) | **2 / 1** | Slingshot level0->1 cost $40; level1->2 cost $53. |
  | Upgrade N consecutive levels | click slot -> click `+` N times | **N+1** (N if panel open) | 2 levels via slot,+,+ on consecutive frames = 3 frames. |
  | Upgrade max | click slot -> Shift+click `+` | **2** (1 if panel open + Shift) | Slingshot level0->15, cash $10543->$1286 (same stock all-levels path as `upgrade max`). |
  | Downgrade -1 | click slot -> click `-` (idle) / click `-` (panel open) | **2 / 1** | level2->1 verified. |
  | Downgrade all | click slot -> Shift+click `-` | **2** (1 if panel open + Shift) | level15->0, refund to $10543. |
  | Sell to empty (quick sell) | Ctrl+click slot twice within 500 ms | **2** | gap1 with Control held; full total-cost refund (Slingshot $40, Coil $10; cash returns to $50 in fresh save). Matches planner `sell` (`directlySellItemInSlot`). |
  | Sell to empty (Sell button path) | click slot -> click Sell -> click EMPTY row | **3** (2 if UpgradeBar already open) | Sell alone only opens the trade list; EMPTY row completes the sale. |
  | Swap / replace | click slot -> click Sell -> click replacement row | **3** | Slingshot -> Coil, level0, cash $10943->$10973 (+$30 net). |

- Stock UI animations ON (auto-skip and Fast settings unchecked BEFORE clicking
  Load, so the fast preset is never applied; profile reports
  `shopAnim=true|transition=true|quality=medium|smoke=On|clouds=High (blur)`):
  panels slide with TweenPos (40-frame duration, easeOutQuint, fixed delta);
  clicks at the final button coordinates miss until the panel arrives, while
  clicks on the still-moving visible edge can land earlier.

  | Stock-UI action | Click target | Gap between clicks | Completion frames |
  |---|---|---|---|
  | Buy Slingshot (static final row coord 700,362) | slot -> 700,362 | 9 | **10** (gaps 1..8 all missed) |
  | Buy Slingshot (track sliding panel) | slot -> 865,362 right-edge sliver | 3 | **4** (gap2 missed at x=845..865) |
  | Upgrade +1 (static final `+` 824,518) | slot -> 824,518 | 20 | **21** |
  | Upgrade +1 (track sliding panel) | slot -> 864,518 sliver | 14 | **15** |
  | Downgrade -1 (static final `-` 615,518) | slot -> 615,518 | 21 | **22** |
  | Downgrade -1 (track sliding panel) | slot -> 864,518 sliver | 4 | **5** |
  | Sell to empty (Ctrl+click quick sell) | slot twice with Control held | 1 | **2** (slot hitbox is not gated by panel slide) |

  So on stock UI animations buying Slingshot cannot complete in exactly 2
  frames at its final click position (10 frames static; earliest measured 4
  frames by clicking the sliding panel's right-edge sliver on frame 4);
  quick-sell still completes in 2 frames. Standard Sell->EMPTY and swap in
  stock mode require two sequential panel slides (UpgradeBar then BuyBar) and
  were not separately minimized; fast mode numbers above are the lower bound.
- Test coordinates are canvas-local pixels in the 866x600 Ruffle canvas used
  at a 1400x1000 viewport: launcher slot (132,282), body (132,160), stage 1
  (118,383), boost 1 (372,383); BuyBar rows EMPTY 222, row2 292, Slingshot 362;
  UpgradeBar `+` (824,518), `-` (615,518), Sell (785,568). The real game maps
  pointer coordinates through Ruffle's canvas hit testing; `TAS_shop` still
  runs the same stock `ShopEngine` methods synchronously between frames.
- Scrolling items (e.g. Body `El Fuego!`): **not possible in 2 frames with
  one click per frame** in fast settings mode — the Body BuyBar opens at the
  top of the price-sorted list (Empty/Trash Can/Omega Penguin/Crate/Glider/
  Dodo visible), El Fuego is below the fold, and scrolling is a separate input
  from the item click. Minimum measured: **3 frames**:
  1. frame 1: click Body slot (opens BuyBar);
  2. frame 2: click the ScrollBar track (e.g. canvas-local `(857,480)`), which
     jumps immediately via `ScrollBar.onMouseDown -> signalScroll ->
     ScrollList.forceScrollPosition` so the El Fuego row is visible;
  3. frame 3: click El Fuego row (e.g. `(700,235)`) -> bought El Fuego level0,
     cost $1000 (cash $10583 -> $9583).
  Clicking the item row without scrolling misses (slot stays Empty). Real CDP
  mouse clicks with ticks frozen/thawed one at a time confirmed the same
  3-frame sequence (ticks 14/15/16 -> result at tick 17). Only if two clicks
  share the same inter-tick gap (Body slot + ScrollBar track between the same
  two SWF ticks, analogous to gap0) can the item click on the next frame buy
  El Fuego by rendered frame 2 (measured `dt=2`); that is a sub-frame two-click
  frame, not a normal one-click-per-frame 2-frame purchase. Mouse-wheel
  scrolling is slower than the scrollbar click because ScrollBar.onMouseDown
  jumps directly while the wheel path integrates decaying scroll velocity over
  subsequent ticks.
- Rebuilt SWF: `swf/LtF3_tas_beta.swf` 59,872,268 bytes, SHA256
  `AD46D45F5E58D7A3ED48322685F79368BEF9127C0D0080D331395498FA6DE08A`
  (remote build matches local download); `MainMenu.as` 147,574 bytes SHA256
  prefix `7df347d3fb0b069e`. The earlier timing-section values/SWF hash below
  are superseded (kept as history).

## Planner Action Timing panel + DAY breakdown (2026-12-16, verified)

- Added a new collapsible right-sidebar **Planner Action Timing** panel
  (`#plannerTimingPanel` between Timeline and System 1 in web/index.html,
  `#plannerTimingStats`, `#plannerTimingLog`, Reset/Copy buttons). It lists
  each planner action as:
    #N <action line> - <F> frames (<MS> ms) [<elapsed> since first cutscene frame (frame +<E>)]
  e.g. `#2 Launcher buy slingshot - 0 frames (29.4 ms) [670 ms since first
  cutscene frame (frame +3)]` in headless (~28 fps software SwiftShader);
  frame counts are accepted SWF frames (`csStats.frame`) and wall time is
  `performance.now()`.
- Timing anchor: at plannerRun start, plannerTimingBegin stores session start
  frame/wall and csStats.totals.seen baseline; csOnTransition anchors to the
  first cutscene record with index > baseline (startFrame/startWall). START
  runs reset the baseline/anchor after waitForTitleReady in
  runStartMenuMacro so the boot logo cutscene is excluded and the Story intro
  cutscene is the anchor; no-cutscene plans fall back to planner start.
- `runPlannerLines` wraps `results.push` to record timing for every line
  (success/failure/unimplemented); START itself is recorded when the START
  watcher finishes; DAY lines have custom expansion. `DAY N` entries include:
  - `launcher fire`: frames/ms/fired-at elapsed since cutscene.
  - `time during day (fire -> shop return)`: accepted SWF frames/ms/elapsed.
  - `flight duration`: game tick frames (`resultFrame - takeoff`) and wall ms
    (`resultMs - takeoffMs` from SWF getTimer), plus result elapsed time.
  - `abort triggered`: frame after takeoff, global game tick, elapsed ms since
    cutscene and ms after takeoff.
  - `abort pressed`: frame after takeoff, global game tick, elapsed ms since
    cutscene and ms after takeoff.
  - `day results`: cash $before -> $after (+gain), day before -> after, flight
    game frames/ms.
  A DAY with following planner lines is populated synchronously after
  waitForDayReturnToShop (shop return cash/day + final TAS_day state); a DAY
  as the last line records launcher-phase timing immediately and starts an
  async background watcher (100 ms poll, up to 180 s) that updates the DAY
  entry with full day results when the game returns to the shop.
- SWF (`tools/keyboard-menus/src/gui/MainMenu.as`) additions for accurate
  event timestamps/frames:
  - New static fields `_tasAbortTriggeredFrame`, `_tasAbortTriggeredMs`,
    `_tasAbortPressMs`, `_tasAbortRegisteredMs`, `_tasTakeoffMs`,
    `_tasResultSeenMs` (reset in tasAbortResetState); set with
    `flash.utils.getTimer()` at takeoff, abort trigger, first abort press/
    registration, and result seen. `_tasAbortTriggeredFrame` records
    `_tasTickClock` when abort triggers; `_tasAbortPressFrame` recorded when
    Enter is pressed/registered.
  - `TAS_day state` now also exposes: takeoffMs, clock, swfNow,
    abortTrigFrame, abortTrigMs, abortRegFrame, abortRegMs, abortPressFrame,
    abortPressMs, resultMs.
  - Fixed `tasPilotTick` overwriting `_tasTakeoffFrame` on airborne: it now
    only sets takeoff frame/ms when `_tasTakeoffFrame < 0`, preserving the
    first `player.enableTicking` takeoff frame so abort relative frames and
    flight duration are non-negative/correct for auto launchers (emptyLauncher).
- Verified headless Edge (`test-planner-timing.js`, plan through two DAYs with
  abort: Start 200k 1 fast / buy slingshot / END / DAY slingshot hold70 abort55
  / sell slingshot / buy sonic burst / END / DAY emptyLauncher abort25):
  8 entries, anchor first cutscene frame #70, planner no error, no page errors:
  - START 17f (1360 ms) [638 ms since cutscene]; Launcher buy slingshot 0f
    (29.4 ms) [670 ms]; END 9f (4574 ms) [5245 ms].
  - DAY 1 47f (4723 ms) [9968 ms]: launcher fire 14f (1016 ms) fired at
    6261 ms; time during day 33f (3707 ms); flight 100 game frames (3342 ms),
    result at 9423 ms; abort triggered +55 after takeoff (game tick 184,
    7734 ms since cutscene, 1653 ms after takeoff); abort pressed +55 (7740 ms,
    1659 ms after takeoff); day results $10 -> $371 (+$361), day 1 -> 2.
  - Launcher sell 0f (3 ms) [9974 ms]; Stage 1 buy sonic burst 0f (29 ms)
    [10004 ms]; END 10f (4243 ms) [14248 ms].
  - DAY 2 35f (3726 ms) [17975 ms]: launcher fire 0f (0.6 ms) at 14250 ms;
    time during day 35f (3725 ms); flight 70 game frames (2409 ms), result at
    17285 ms; abort triggered +25 after takeoff (game tick 315, 15662 ms since
    cutscene, 786 ms after takeoff); abort pressed +25 (15662 ms); day results
    $11 -> $10583 (+$10572), day 2 -> 3. Background watcher completed after
    planner finished.
- Rebuilt SWF: `swf/LtF3_tas_beta.swf` 59,871,954 bytes, SHA256
  `273F9B8BEBFE604F123306442EC5D6084C6A271E96D4D452548F9D06AC0E05D1`.
- Docs updated: README.md, STATUS.md, TECHNICAL.txt, COMMANDS.txt.

## Shop `upgrade max` now buys max affordable levels via stock all-levels path (2026-12-16, verified)

- Bug reported with the full Russian Roulette plan: `Launcher upgrade max`
  failed with `Planner: Launcher upgrade max failed: upgrade stopped after 6
  level(s) (not affordable): Russian Roulette level 6/10`. Cause:
  `MainMenu.tasShopCommand` treated max/full/all as "upgrade toward max level"
  and returned `err|...` whenever cash ran out before the item's max level;
  the user intended max to use the game's max-buy function (buy as many levels
  as affordable), not error on a partial max.
- Fix (`tools/keyboard-menus/src/gui/MainMenu.as`, SWF rebuilt):
  - Added `import src.shop.UpgradeBar`.
  - In the upgrade/downgrade act, `maxMode` (empty/max/full/all) now branches
    to the game's own stock all-levels max-buy path: saves
    `UpgradeBar.padAllLevels`, sets it true, calls one
    `ShopEngine.upgradeItem(slot)` or `downgradeItem(slot)` (the same path
    the gamepad hold-all-levels button uses; stock upgradeItem loops
    upgradeItem2 up to 121 times while affordable/maxed), restores
    `padAllLevels` in `finally`, computes `upgraded` from before/after level,
    and returns `ok` with level/maxLevel/upgraded/cash and
    `stopped=maxed` (maxed) or `stopped=max_affordable` (cash ran out) for
    upgrade; downgrade returns `stopped=min` or `stopped=all`.
  - Numeric `upgrade N` / `downgrade N` keeps the previous one-level-loop
    behavior (returns error if cash cannot cover all requested N levels,
    stopped=maxed/min/requested otherwise).
- Verified headless Edge on the exact user plan with Force RNG enabled (needed
  for the random Russian Roulette DAY line) and the rebuilt SWF; planner
  finished all lines with no error in ~25.5 s:
  - Launcher buy slingshot -> cost $40 cash $10; END; DAY slingshot hold70
    pilot tilt0 abortAfter55; Launcher sell -> refund $40 cash $411; Stage 1
    buy Sonic Burst -> cost $400 cash $11
  - END; DAY emptyLauncher abortAfter25; Launcher buy Russian Roulette ->
    cost $350 cash $10233; Body buy EL Fuego -> cost $1000 cash $9233;
    Stage 2 buy Sonic Burst -> cost $400 cash $8833
  - `Launcher upgrade max` -> **OK** `Russian Roulette level 6/10, upgraded
    6, cash $583, max_affordable` (previously error at this point)
  - END; DAY russianRoulette click hold1 random=true outcome=killer ->
    DAY OK launcher=russianRoulette pilot=tilt0 random=russianroulette
    outcome=killer; final planner status "finished remaining lines (beta):
    DAY OK ..."; no page errors.
- Rebuilt SWF: `swf/LtF3_tas_beta.swf` 59,871,268 bytes, SHA256
  `FC2B41AA462F35A4F15590723B58B332A28FB728AF666EA48B82273290557C62`.
- Docs updated: COMMANDS.txt, README.md, TECHNICAL.txt, STATUS.md.

## Planner waits for DAY flight/result return to shop before lines after DAY (2026-12-16, verified)

- Bug: a plan with shop commands after a DAY whose flight is handled by
  pilot/abort, e.g.
    Start 200k 1 fast
    Launcher buy slingshot
    END
    DAY {"launcher":"slingshot","mode":"click","clicks":1,"offset":0,"hold":70,"gap":2,"key":90,"angle":0,"pilot":{"enabled":true,"tilt":0,"boostOnStart":false,"boosts":"1234","boostMode":"tap","boostDuration":20},"abort":{"enabled":true,"after":55}}
    Launcher sell
    Stage 1 buy sonic burst
  failed on `Launcher sell` with "Planner: Launcher sell failed: Shop is not open":
  runDayPlannerCommand returned as soon as the launcher phase completed (key
  release), while the SWF DAY driver's pilot/abort/result flow kept running
  in flight; the next planner line executed immediately against screen=game
  and the planner stopped before buying Sonic Burst.
- Fix (`web/tas.js`): added `waitForDayReturnToShop(timeoutMs=180000)`. In
  runPlannerLines, after a DAY line succeeds, if there are any further
  non-comment planner lines after it, the planner sets status "Planner: DAY
  launched; waiting for flight/abort result and return to shop before next
  line...", polls TAS_day state every 50 ms until `screen=shop`, then confirms
  TAS_shop state screen=shop before continuing. On timeout it fails the DAY
  line with screen/dayPhase/abortPhase/abortTrig/resultSeen/flightDone
  diagnostics; it also returns cancelled if plannerRunning is cleared. A DAY
  as the last planner line keeps the previous immediate launcher-phase
  completion behavior. Status after the wait shows "... (returned to shop in
  N.Ns; day=D)".
- Verified headless Edge exact user plan (`test-plan-after-day-fixed.js`):
  planner stayed running through the flight, waited ~2.2 s after launcher
  phase, then completed all lines with no planner error:
  - Launcher buy slingshot -> Slingshot level 0 cost $40, cash $10
  - END -> screen=game Story Mode
  - DAY -> launcher=slingshot click hold=70 gap=71 key=90 pullTicks=70,
    pilot=tilt0 abortAfter=55
  - Launcher sell -> refund $40, cash $411
  - Stage 1 buy sonic burst -> Sonic Burst level 0 cost $400, cash $11
  Final shop state `screen=shop|mode=Story Mode|cash=11|day=2`, no page
  errors, total planner wall ~12.0 s headless software SwiftShader.
- SWF unchanged from previous commit (`swf/LtF3_tas_beta.swf` 59,870,739 bytes,
  SHA256 `B61245B8C633E6C30373C526F4723E73543F91A800C0D4F8740B3EE525298A75`).
  Docs updated: README.md, STATUS.md, TECHNICAL.txt, COMMANDS.txt.

## Right-sidebar cards converted to dropdowns + TAS Attempt Report hidden (2026-12-16, verified)

- Converted all six right-sidebar `<section class="card">` cards into closed-
  by-default `<details class="card side-dropdown">` elements with `<summary>`
  titles, matching the existing DAY action builder dropdown pattern:
  - Timeline -> summary "Timeline"
  - `#obstacleSimPanel` -> "System 1 · Obstacle Probability"
  - "TAS Bridge State"
  - "Cutscene Frame Counter"
  - "Frame Lag Tracker"
  - "Brute Force"
  All inner IDs remain present and JS rendering/update code continues to work
  while closed; clicking a summary expands/collapses that card.
- Added `web/style.css` styles `.side-dropdown > summary` (accent title,
  pointer cursor, bold 15px, hover color), `.side-dropdown[open] > summary`
  spacing, and `.panel[hidden] { display:none !important; }`; bumped
  style.css cache-bust query to `v=beta20261216f`.
- Hid the vestigial **TAS Attempt Report** panel (the `.panel` containing
  `h3 TAS Attempt Report`, offset/capture/poll/frame-step inputs,
  `#tasAttemptLog`, review buttons and `#tasReviewImage`) by adding the HTML
  `hidden` attribute; inner IDs remain in the DOM for future restoration.
- Verified headless Edge (`test-sidebar-dropdowns.js`): `aside.side-panel` has
  exactly 6 `DETAILS.card.side-dropdown` children, all `open:false` with the
  expected summary titles, including `#obstacleSimPanel`; clicking the Obstacle
  Probability summary opens it (`open:true`, height 639px desktop viewport) and
  leaves the other 5 closed; TAS Attempt Report panel `hidden:true`,
  computed `display:none`, bounding rect 0x0 while `#tasAttemptLog` still
  exists in DOM; `#lagStats`/`#obstacleSimPanel` IDs intact; no page errors.
- SWF unchanged (web-only HTML/CSS change). Docs updated: README.md, STATUS.md,
  TECHNICAL.txt, COMMANDS.txt.

## Delete Save button moved + Frame Lag Tracker added (2026-12-16, verified)

- Day Planner button layout: moved `#btnDeleteSaveMenu` ("Delete Save & Main
  Menu") and its adjacent `#deleteSaveNoConfirm` ("Don't ask again") label
  from the Save State/Load State row into the Day Planner button row directly
  to the right of **Clear** (`#btnPlannerClear`), before `#plannerStatus`.
  Same button/modal/preference behavior as before (no JS IDs changed).
  Verified DOM order headless Edge: `#btnPlannerClear.nextElementSibling` is
  `#btnDeleteSaveMenu`; Run/Clear/Delete are in the same row; the label is in
  that row and precedes `#plannerStatus`.
- Frame Lag Tracker feasibility/implementation (web-only, no SWF rebuild,
  pure observation):
  - Added right-sidebar **Frame Lag Tracker** card in `web/index.html`
    (`#lagTargetFps`, `#lagBudget`, `#lagStats`, `#lagLog`, `#btnLagReset`,
    `#btnLagCopy`). It measures wall time between consecutive accepted SWF
    `addFrame()` calls (the same accepted frames counted by the v8 tick gate,
    so duplicate Ruffle ticks are not counted as frames), compares each
    interval against the expected frame budget, and counts over-budget frames.
  - Expected budget: normal/game screens = `1000 / targetFps` with target FPS
    input default **65** (matching `Global.defaultFramerate`, 15.38 ms,
    editable 1-240); while the previous frame's `cutsceneActive` state was
    active it uses cutscene FPS **24** (41.67 ms, the rate `Cutscene.added()`
    sets), avoiding false lag counting for intentionally 24 fps cutscene
    frames. Paused (`swfState.gamePaused`) and hidden-tab (`document.hidden`)
    intervals are skipped and reset the baseline; visibilitychange and
    heartbeat pause transitions reset the baseline too.
  - Metrics (`window.tas.lagStats()`, `resetLagStats()`,
    `setLagTargetFps(fps)`; UI updates throttled 250 ms): accepted frames,
    measured intervals, avg frame ms/fps, avg budget, last/target/budget,
    over-budget frame count & percent, severe >2x budget count, total excess
    ms, worst frame ms/budget/ratio, skipped paused/hidden counts, latest 50
    over-budget entries in #lagLog (`frame=.. dt=..ms budget=..ms over=+..ms
    x.. cutscene=0/1 speed=..`). Reset clears counters/log; Copy copies
    log+stats; loadSwf() resets the tracker.
  - Verified headless Edge with software SwiftShader (fresh profile): after
    Reset + 2 s measurement at default 65 fps -> accepted frames 47, measured
    intervals 46, avg 42.86 ms (23.33 fps), **46/46 over budget (100%)**,
    46 severe, total excess 1263.81 ms, worst 60.10 ms (x3.91), recent log
    lines populated and stats textarea updated; `setLagTargetFps(1)` ->
    budget 1000 ms, 0 lag frames/14 intervals; `setLagTargetFps(240)` ->
    19/19 lag frames; Reset cleared frames/samples/lag/recent; no page errors.
  - Note: tracker measures Ruffle/rendering wall time per accepted game frame
    (not game-simulation delta); it reports real frame pacing lag such as
    SwiftShader software rendering ~23 fps vs the 65 fps target. For a real
    GPU browser, target FPS can be lowered to the display/game rate if
    desired, and the normal/cutscene budgets are shown live in the panel.
- Docs updated: README.md, STATUS.md, TECHNICAL.txt, COMMANDS.txt.
- SWF unchanged from previous commit (`swf/LtF3_tas_beta.swf` 59,870,739 bytes,
  SHA256 `B61245B8C633E6C30373C526F4723E73543F91A800C0D4F8740B3EE525298A75`).

## Delete-confirm opt-out, key-based planner speed (F/G), Slingshot hold verification (2026-12-16, verified)

- Delete Save & Main Menu confirmation option:
  - Replaced the native `window.confirm()` with a custom web modal
    (`#deleteConfirmOverlay` in `web/index.html`, styled in `web/style.css`)
    showing the target slot/source and a checkbox labeled "Don't ask for
    confirmation again when pressing Delete Save & Main Menu".
  - When that checkbox is checked and the user confirms Delete, the preference
    is saved in `localStorage` key `ltf3_tas_delete_save_no_confirm`
    (`web/tas.js: confirmDeleteSaveWeb` / `setDeleteSaveNoConfirmPref`); future
    clicks on Delete Save & Main Menu skip the modal and delete immediately.
  - Added a persistent row checkbox `#deleteSaveNoConfirm` ("Don't ask again")
    next to the button that mirrors the stored preference; unchecking it clears
    the preference so the confirmation modal asks again. Cancel/Escape/backdrop
    closes the modal without deleting or changing the stored preference.
  - Verified headless Edge fresh profile (`test-delete-modal.js`):
    `Start 200k slot2 fast` -> click Delete opens modal with slot 2 text;
    Cancel keeps `used=2` and hides modal; reopen, check modal checkbox, confirm
    -> deleted `used=`, `screen=menu`, localStorage pref `'1'`, row checked;
    after reload pref persists, create slot2 again and click Delete -> deletes
    immediately with modal hidden and status "Deleted save slot 2 ... returned
    to main menu."; unchecking row clears pref (`null`) and next Delete opens
    the modal again. No native browser dialogs fired.
- Planner speed words now press the game's stock keys instead of writing the
  speed field:
  - `web/tas.js`: new `tapGameSpeedKey(letter)` sends synthetic DOM
    KeyboardEvents `KeyF`/`f` (keyCode 70) or `KeyG`/`g` (keyCode 71) through
    `dispatchSynthetic` (extended with optional keyCode/which) -> Ruffle ->
    InputManager fastForward/slowMotion commands -> stock Main.toggleTurbo /
    Main.toggleSloMo. `applyStartSpeed(rs)` now presses F for fast (expects
    live `speedMultiplier` 1.45), G for slow (0.33), and toggles back to 1 for
    norm, waiting/verifying a few SWF frames with a status log. START no longer
    calls `tasSetGameSpeed`/`window.addSpeed` before or during the run; the
    key is applied after `waitCutsceneFinish()` at game start detection.
  - The `updateBridgeState` `requestedSpeed` path also calls `applyStartSpeed`
    instead of `tasSetGameSpeed`; `window.addSpeed` remains only for the
    numeric Speed UI field / BF legacy control.
  - Verified headless Edge (`test-start-speed.js`): `Start 200k 1 fast` ->
    live speed 1.45, `slow` -> 0.33, `norm` -> 1, all reach the shop with no
    page errors. Documented hold=35 Slingshot plan now gives deterministic
    cash `$235` across 3/3 fresh profiles (previously `$281` while fast-forward
    made hold=35 pull ~51 frames - see next item).
- Slingshot hold values verified and fixed to match actual held frames:
  - Added patched `tools/keyboard-menus/src/game/gameobjects/player/launcher/
    Slingshot.as` with read-only diagnostics: `tasLastPullTicks`,
    `tasLastPullNorm`, `tasLastPullStep`, `tasLastPowerMult` (saved in stock
    `keyUp`; `tickPull` increments a counter), `tasPulling`/
    `tasCurrentPullTicks`, and `tasHoldLimit`. `MainMenu.tasDayStateString()`
    now includes `pullTicks`, `pullNorm`, `pullStep` and `powerMult` (plus an
    internal `tasFmt6` formatter). `MainMenu` sets `Slingshot.tasHoldLimit =
    hold` for single-click Slingshot DAY ready and clears it on complete/
    cleanup; `Slingshot.tickPull` calls the stock `keyUp()` at that exact pull
    tick (still auto-releasing at full pull when `_pullNorm >= 1`). Normal
    gameplay leaves `tasHoldLimit = 0`.
  - Bug found by verification: before the fix, DAY click timing counted GUI
    ticks, but Slingshot `AbstractLauncher.tick` advances fixed steps via
    `FixedSteps.take(Main.frames(delta))`, so fast-forward (`_loc2_ =
    fixedDelta * 1.45`, 3 dispatch ticks/frame) made each DAY tick pull ~1.45
    launcher steps. Measured at fast: hold=10 -> pullTicks 14 (norm 0.049,
    power 0.303381 vs expected 10/0.035/0.280324), hold=35 -> 51 (0.1785,
    0.472598 vs 35/0.1225/0.40554), hold=100 -> 145 (0.5075, 0.796858 vs
    100/0.35/0.651695), hold=200 -> auto full pull at 286 (expected 200/0.7/
    0.959657), hold=285 -> 286 (expected 285/.9975/.209987); norm hold=35
    already matched 35/0.1225/0.40554.
  - After the fix (`test-slingshot-holds2.js`, fresh profiles, level-0
    Slingshot `statSpecial`/`pullStep = 0.0035`; expected power curve:
    `p<=0.75: 0.2+0.8*(p/0.75)^0.75`, else `1-0.8*((p-0.75)/0.25)^1.25`):
    all match exactly. Fast: hold=10 -> pullTicks=10, pullNorm=0.035,
    powerMult=0.280324; hold=35 -> 35/0.1225/0.40554; hold=100 ->
    100/0.35/0.651695; hold=200 -> 200/0.7/0.959657; hold=285 ->
    285/0.9975/0.209987; hold=300 -> auto full pull at 286/1/0.2. Norm
    hold=35 -> 35/0.1225/0.40554 (frame=35); slow hold=35 ->
    35/0.1225/0.40554 (frame=106). In fast/slow, DAY state `frame` is the
    elapsed GUI-tick count (fast hold=35 completes at frame=24, hold=100 at
    frame=69, hold=200 at frame=138), while `pullTicks` is the actual launcher
    frame count and equals the `hold` value (capped at 286 by full pull).
  - Rebuilt SWF: `swf/LtF3_tas_beta.swf` 59,870,739 bytes, SHA256
    `B61245B8C633E6C30373C526F4723E73543F91A800C0D4F8740B3EE525298A75`.
  - Final regression on this SWF: cutscene intro skip 1 frame / 36-41 ms wall
    across 3 fresh profiles (`test-cutscene-timing.js`, cash `$235` all 3),
    key speed test fast 1.45 / slow 0.33 / norm 1, delete modal test all steps
    passed.
- Docs updated: README.md, STATUS.md, TECHNICAL.txt, COMMANDS.txt (delete
  modal checkbox/localStorage, F/G key speed path, Slingshot hold semantics
  and state diagnostics, new SWF hash).

## Fixed-delta determinism, stable 1-frame cutscene skip, Delete Save & Main Menu (2026-12-16, verified)

- Planner cash variance root cause: game simulation used the real-time
  `DeltaTimer.tickTimer()` frame delta (variable with browser/render timing,
  amplified by turbo), and Ruffle invoked `Main.enterFrameTick` 2-5 times per
  painted frame (`ENTER_FRAME` + `RENDER` + duplicate `ENTER_FRAME`
  registrations added by `Main.resumeGame`). With a fixed delta returned on
  every invocation, the simulation advanced 2-5 variable full steps per painted
  frame; in addition, `END` + `DAY` sent the DAY config to the SWF only after
  JS noticed `screen=game`, so the click frame offset relative to engine/player
  spawn varied by 1-3 ticks and shifted the flight outcome slightly ($278 vs
  $281) even when the sim step was fixed.
- Fixed-delta / tick-gate implementation:
  - `tools/PatchFrameBridge.java` v7 splices `DeltaTimer.tickTimer`:
    `window.addFixedDelta()` returning a positive Number is returned immediately
    (0/unchecked -> stock real-time getTimer average).
  - v8 adds `window.addTickGate()` at the top of the `Main.enterFrameTick`
    splice: JS returns 1 for every `enterFrameTick` invocation after the first
    in the same JS task/frame (a microtask reopens the gate when that Ruffle
    frame task ends); the splice `ReturnVoid`s duplicates before addFrame/addFast/
    addSpeed or any game logic. Each painted frame now ticks the game exactly
    once. Old SWFs/JS stay backward compatible (missing callbacks -> 0).
  - `web/index.html`: Fixed delta checkbox checked by default,
    `Delta=0.9230769230769231` (native 65 fps step 60/65), `step="any"`.
  - `web/tas.js`: `swfFixedDelta`, `window.addFixedDelta`,
    `setTasFixedDelta` (resets on load), gate-open reset + `gateSkips` counter
    exposed in `cutsceneStats` / cutscene panel; `window.addFast` returns the
    fast-settings request every frame (keeps Potato/transitions-off applied
    after save-profile loads; idempotent).
  - Heartbeat race fixed: in per-frame mode `window.add` no longer overwrites
    `swfState.cutsceneActive`, so the 1 Hz heartbeat cannot swallow a cutscene
    true->false transition between cutscene end and the next addFrame (this had
    intermittently left records open and the game stuck on the intro cutscene).
  - DAY determinism: when `END` is followed by a `DAY` line, JS pre-arms the
    DAY config via `TAS_day("begin", ...)` while still in the shop and stores
    `window.__tasArmedDay`; `plannerEndCommand` presses Ready/Takeoff after
    that, and the DAY line consumes the armed state (starts from
    `TAS_day("state")`) instead of calling `begin` again. `tasDayTick` waiting
    therefore counts click frames from engine/player spawn, not from JS polling
    of the game screen.
- Cutscene fast-skip timing/consistency (`tools/keyboard-menus/src/gui/Cutscene.as`
  patched copy + `MainMenu.as` `TAS_cutsceneFinish` + JS):
  - Root cause of >100 ms "single frame" skips: with transitions off, stock
    `Transition.transitionTo` still posted a guiTick callback that ran in the
    SAME SWF tick as `endCutscene`, synchronously constructed the shop
    (`ScreenManager.loadShop`) and rendered it before the next `addFrame()`
    reported the cutscene gone; the measured 1-frame cutscene span included
    shop load + first shop render (~550-900 ms, variable).
  - Patched `Cutscene.endCutscene`: when `optionEnableTransition` is false
    (fast settings / auto-skip), it captures the stock finish callback, performs
    the normal cleanup/signal, calls `destroy()` synchronously in the same tick
    (cutscene leaves `Main.mainLayer` immediately), and schedules a 250 ms
    fallback timer. JS calls new callback `TAS_cutsceneFinish` in a macrotask
    right after the next `addFrame(false)` closes the cutscene record, which
    runs `Cutscene.tasRunPendingFinish()` (sysButtonsShow + captured finish
    function, e.g. loadShop) and clears pending state. Transitions-enabled path
    is unchanged stock `Transition.transitionTo`.
  - JS tracks the deferred finish promise (`scheduleCutsceneFinish` /
    `waitCutsceneFinish`); START watcher and every planner line await it before
    querying `TAS_shop`, so `Launcher buy` cannot race the one-macrotask screen
    load gap.
  - Verified headless Edge: Story intro cutscene `firstEscape=+0f`, `dur=1f`,
    wall `37-41 ms` across 3 trials (previously 607-906 ms 1f; pre-gate >100 ms
    variable), game reaches shop and completes DAY with no stuck cutscenes.
- Delete Save & Main Menu button + `TAS_saves` SWF callback:
  - `web/index.html` adds `#btnDeleteSaveMenu` next to Save State/Load State.
  - `MainMenu.as` registers `TAS_saves` (`tasSavesCommand`): `state`/`info`
    returns `currentSlot`, `slots=6`, `used` csv, `day`, `screen`; `delete` /
    `erase` with slot 1-6 or `current|recent|last|auto|0` erases the slot with
    the game's own pattern (`saveSlots[idx] = GameState.getEmptyInstance()`),
    persists with `Main.saveGame()`, clears TAS day/pilot/trace flags and calls
    `Main.returnToMainMenu()`; `returnMainMenu`/`menu` calls returnToMainMenu.
  - `web/tas.js` adds `tasSavesCall`, `deleteSaveAndReturnToMenu`: stops an
    armed/running planner, resolves the target slot (planner first START line
    slot 1-6 if present, else current/recent non-empty slot from TAS_saves state
    or last used START slot), asks `window.confirm`, calls
    `TAS_saves("delete", slot)`, resets planner/last-slot state, sets status and
    refreshes bridge state. Exposed as `window.tas.tasSavesCall` /
    `window.tas.deleteSaveAndReturnToMenu`.
  - Verified headless Edge: `Start 200k slot2 fast` creates slot 2 (`used=2`);
    clicking Delete Save & Main Menu shows confirm "Delete save slot 2 (planner
    START line)...", returns `ok|action=delete|deletedSlot=2|...`,
    status "Deleted save slot 2 ... returned to main menu.", `used=` empty,
    `screen=menu`; after page reload `TAS_saves state` still `used=` empty
    (deletion persisted). Direct TAS_saves `returnMainMenu` returns
    `ok|action=returnMainMenu|screen=menu`.
- `MainMenu.tasProfileCommand` state output now also includes `quality`,
  `transition`, `shopAnim`, `res`, `aa` (used to verify fast settings:
  `quality=low|transition=false|shopAnim=false|res=50%|aa=Off`).
- Rebuilt final SWF: `swf/LtF3_tas_beta.swf` 59,868,510 bytes, SHA256
  `D2692156E4B56CC60972DB29F7C8B0A711B8C87E22DA953B418198C8C263ED6D`.
  Verified headless Edge: same documented planner (`Start 200k 1 fast`,
  `Launcher buy slingshot`, `END`, `DAY slingshot ... abort after 40`) gives
  cash `$281` and day 2 across 3/3 fresh profiles; `test-start-speed.js` still
  reports fast->1.45, slow->0.33, norm->1; cutscene 1f / 37-41 ms.
- Note: with Force RNG off, native Ruffle Math.random() remains wall-clock
  seeded for callers not covered by patched streams; the deterministic result
  above is for the documented slingshot plan (same SWF, fresh save, same
  inputs). Fixed delta + tick gate remove the prior timing variance in the
  main game loop.

## START fast/slow speed now live (2026-12-16, verified)

- Bug: `Start ... fast` (and slow/norm) did nothing; old JS queued
  `TAS_setSpeed` as an integer bridge command, which the SWF ignores.
- Fix (SWF + JS):
  - `tools/PatchFrameBridge.java` v6 adds a per-frame `ExternalInterface.call
    ("addSpeed")` splice in `Main.enterFrameTick`: JS returns a pending speed
    multiplier (or 0), SWF sets `Main._deltaTurboMult` (and
    `_suspendedTurboMult=1`) directly to the same values as F/G turbo/slow-mo
    (1.45 / 0.33 / 1; >1 still triggers the game's extra tick dispatch).
    `addFrame(cutsceneActive, speedMultiplier)` now also reports the live
    `_deltaTurboMult` to JS.
  - `web/tas.js`: `tasSetGameSpeed(v)` stores pending multiplier in SWF bridge
    mode (window.addSpeed consumes next frame), replacing queued TAS_setSpeed
    calls in START, applyStartSpeed, UI speed field and BF turbo; `swfState
    .speedMultiplier` tracks live value; `window.tas.getGameSpeed()` exposes it.
  - Rebuilt SWF (59,863,397 bytes, SHA256
    87735FF179517BF5A6CDF819D7DEB2E82124A0D803EED3B594E49FE323E124AE).
- Verified headless Edge: fresh page speed select 1.45 -> live 1.45, 0.33 ->
  0.33, 1 -> 1, 2 -> 2; `Start 200k fast` reaches shop with live speed 1.45,
  `slow` -> 0.33, `norm` -> 1, no page errors.
- Docs updated: TECHNICAL.txt, COMMANDS.txt, README.md; old known-limitation
  entry for TAS_setSpeed marked resolved/removed.

## TAS UI: original balance patch option visibility (2026-12-16)

- The "Original balance patch (beta, -PoriginalBalance=1)" checkbox was still
  present but had been pushed below the new System 1 panel in the right side
  column, so it was no longer visible without scrolling. Moved the Timeline
  card back to the top of the side column (System 1 now below it) and restored
  the checkbox there, plus added an on-change status message and tooltip
  ("Applies on next Load SWF click"). `loadSwf` still passes
  `PoriginalBalance=1` and `originalBalance=1` in Ruffle load parameters when
  checked. Verified headless Edge at 1400x900: checkbox visible at top-right
  (x=941,y=219) with label and toggle status, no page errors.

## Share copy: medals + Black Market unlocks (2026-12-16, verified)

- Extended `tools/PatchShareBonusTutorials.java`: appended initProfileState
  bridge now also calls `ps.medals.haveAllMedalsUnlocked()` and sets Black
  Market SafeBoolean flags true: boughtBundle, boughtItems, boughtUpgrades,
  boughtCheats, boughtTimeWarp, boughtAutopilot. Still leaves cash, bonus
  points, music, modes, cheats enable state and physics unchanged.
- Rebuilt share SWF 53,804,595 bytes, SHA256
  8629910346D61CF7AA51696B29A0E6455341F517E7B032B8F03834C1FE424826.
- Verified fresh profile headless Edge from standalone share page: Story mode
  now shows Select Game Goal (all completion/story medals unlocked); after
  choosing 200k -> cutscene skip -> Day 1 shop shows AUTOPILOT and CHEAT
  OPTIONS with unlocked icons (no padlocks), Black Market ad no longer shows
  "Get extended upgrades!" (now owned), Medals screen shows all medal icons
  colored/unlocked, Bonus Shop remains all 24 MAXED, tutorial popup still
  suppressed. No page errors beyond existing Ruffle mouseUp bounce warning.
- Updated share README/root README/TECHNICAL; zip regenerated.

## Share copy: bonus items maxed + tutorial complete (2026-12-16, verified)

- Added `tools/PatchShareBonusTutorials.java` (chained after
  PatchUnlockAllItems in `tools/build-unlockall-share.ps1`): appends a bridge
  block to `ProfileState.initProfileState` that runs after loading/creating
  any profile and sets:
  - all 24 `GameStateBonusItems` fields (`bonusMoney` ... `bonusPowerSmashifier`):
    `level = 103`, `bonusUnlockedLevel = 103`
  - `optionBonusUpgradesMode = "On"` (so `bonusBuffsOn` / `overLevelsOn` are active)
  - all 13 tutorial boolean fields true (`tutorialBuyLauncher` ... `tutorialPowers2`),
    `tutorialItemPicked = 1`, `receivedTutorialGift.value = true`
  - does NOT change bonusPoints, medals, cash, paid flags, music, modes or cheats.
- Rebuilt share SWF: 53,804,566 bytes, SHA256
  4BE36B75BDD81B664229D0CCF5C752776D39AD4CB33EA2864830CEB3D930603C;
  zip 64,191,426 bytes.
- Verified headless Edge fresh profile via standalone share page: after
  Play -> slot 1 -> Story -> skip cutscene, Day 1 shop opens directly with NO
  tutorial "Welcome to the Hangar" popup, shows Day 1 / $10 / 250 BP, and the
  launcher list still includes unlocked Omega Coil/Orbital Cannon etc. Clicking
  BONUS SHOP shows all 24 bonus items marked MAXED. No page errors.
- Updated share README/root README/TECHNICAL; zip regenerated.

## Share copy start-server fix (2026-12-16)

- Bug: running `start-server.cmd` opened http://localhost:8000/ but the page
  showed "localhost refused to connect". Root cause: the script used
  `where python` and opened the browser BEFORE starting the server. On machines
  with the Windows Store `python.exe` alias (including this one), `where
  python` succeeds but `python -m http.server` only prints "Python was not
  found" and exits; even with real Python the immediate browser launch races
  server startup.
- Fix: added bundled `share/ltf3_unlock_all/serve.ps1`, a dependency-free
  Windows PowerShell static HTTP server using TcpListener loopback. It binds
  first (trying ports 8000..8019 if busy), prints the exact URL, then opens the
  browser; serves correct MIME types including `.wasm` and `.swf`; accepts the
  base SWF's POST `/data` quietly; `start-server.cmd` now just invokes it (and
  forwards optional args like `-NoBrowser -Port 8123`). No Python/Node needed.
- Verified locally: `start-server.cmd -NoBrowser -Port 8124` returned 200 with
  correct Content-Type for index.html, 14.1 MB wasm (application/wasm) and
  53.8 MB SWF (application/x-shockwave-flash); full headless Edge load via the
  PowerShell server initialized Ruffle player/canvas with no page errors or
  404/405s. Share zip recreated; README.txt updated.

## Shareable unpacked base-game copy with Unlock All Items (2026-12-16, verified)

- Added `tools/PatchUnlockAllItems.java` and `tools/build-unlockall-share.ps1`.
  Build: `swf/LtF3_beta_nosteam.swf` -> PatchBridgeHttpMinimalSafe ->
  PatchNativeNape -> PatchUnlockAllItems -> `share/ltf3_unlock_all/LtF3_unlockall.swf`
  (53,804,409 bytes, SHA256 0F77C83893AB0CB354CC078214788D583E5A97D28F21ADA19E1F2B9B0C3A5BEE).
  Patch only makes `ProfileState.hasItemUnlockKey` return true and
  `ShopMenuScreen.isPlaceholder` return false; no TAS bridge, no profile
  cheats/upgrades/cash/medals/modes/music changes.
- Added standalone share folder `share/ltf3_unlock_all/` (index.html minimal
  Ruffle autoplay page, README.txt, start-server.cmd, dummy `data` for the
  environment giveUpOnSteam URL load, bundled Ruffle runtime from web/ruffle)
  and zipped `share/LtF3_UnlockAll_Share.zip` (63.9 MB).
- Verified headless Edge from the standalone page (fresh profile): base SWF
  boots in Ruffle, LBG intro skip, Play -> slot 1 -> Story -> cutscene skip ->
  Day 1 shop ($10). Launcher buy list showed all normally locked entries
  (including Omega Coil $50000, Orbital Cannon, Big Bertha, Alien Bait,
  Nuclear Reactor, Steamshot, Explosives, Powder Cannon, Launch Pad) unlocked
  and price-buyable with no padlock placeholders; stock tutorial/UI shown.
- Note: `index.html` is for sharing the patched base game; it intentionally
  has no TAS hooks. Fan-made modification of the LTF3 Steam beta SWF.

## System 1 space-reached capture fix (2026-12-15, verified)

- Bug: a trace run whose obstacle-free flight reached space failed after 180 s
  with `System 1 trace failed: timed out waiting for flight result
  (plannerDone=true dayStarted=true ticking=0 flightDone=0 screen=shop
  phase=complete)`. Root cause: the wrapper required `flightDone=1` AND
  `screen=shop`. Reaching `Global.spaceAltitude` calls
  `GameEngine.toSpaceMiniGame()` -> SpaceStage, which has no ResultScreen, so
  `_tasResultSeen` / `_tasFlightDone` in `tasAbortTick` never get set. (The
  Story ending/credits/EndGameScreen path can likewise leave the shop/result
  flow before those flags update.)
- Fix in `web/tas.js` (JS only, no SWF rebuild): capture pre-flight meta
  fallback (`spaceAlt/ground/mode`), poll `TAS_obstacles state` each loop,
  compute current altitude `ground - y`, and finish when any flight-end signal
  fires after the planner's DAY completes: altitude >= `spaceAlt` (reached
  space), `resultSeen=1`, `flightDone=1`, active player/engine gone, or back at
  shop with no ticking player. Added 250 ms settle before `tracestop` so the
  finishing/goal frame is recorded; stores `finishReason` on the trace.
- Verified headless Edge with fresh profile: teleport-in-flight test reached
  space -> `finishReason=reached-space`, capture done ~0.7 s after teleport
  (previously 180 s timeout), trace peak 251,062 >= 200k goal, estimate shown,
  `spawning=1` restored; normal below-goal result flow re-tested
  (`captured 482 rows, cleanPeak=110,661, goal override 100k -> noHit=65.6%,
  noHard=100%`, no JS errors). Docs updated: SYSTEM1_SIMULATOR.md,
  TECHNICAL.txt.

## System 1 first version: obstacle probability simulator (2026-12-15, verified)

- Added `web/obstacle-sim.js` (`window.ObstacleSim`) and generated
  `web/obstacle-data.js`: 37-class altitude spawn weights, size ranges, motion
  approximations, hard/soft flags, borderline flags and measured soft peak-loss
  heuristics (data from `ObstacleData.as`, ShapesData sizes, spot/soft tests).
- Added **System 1 - Obstacle Probability** panel to `web/index.html`: explicit
  opt-in **Obstacle-free trace mode (disables obstacles)** checkbox with warning
  directly under it, trials/seed/goal height, borderline-as-hard and soft-peak-
  penalty options, Run Obstacle-Free Trace + Estimate, Estimate From Last Trace,
  Load/Export Trace JSON and Stop. `web/tas.js` runs the planner with
  `TAS_obstacles off` + `tracestart`, captures the 18-column trace + meta during
  flight (actual `obstaclesMult`, size/mass mult, player mass, power4, spawning),
  stops the trace, waits for flightDone+shop, restores obstacle spawning in
  `finally`, and shows the report: P(success no hits), P(success no hard hits),
  soft-hit-only, Wilson 95% CI, mean hits/trial and per-class hit chances.
  Clean trace below goal => success 0% (collision stats still shown).
- `MainMenu.as` trace extended to 18 columns
  (clock,x,y,speed,speedX,speedY,vx,vy,rot,dayEnd,ticking,dt,camS,alt,pbx,pby,pw,ph);
  `TAS_obstacles("meta")` reports runtime modifiers; `state`/`meta` include
  spawning flag. Rebuilt SWF (59,863,355 bytes) and downloaded.
- Model: spawn schedule from player distance (1500 initial, altitude-based
  1500..10000 * (1+rand*0.5)/obstaclesMult/1.3), altitude-weighted type pick,
  spawn D=600/camS along movement angle + jitter (120 = +-60; 75 Smashifier),
  ground/far culling, OBB-vs-trace-player-bounds collision with fill 0.9 and
  midpoint/current sweep, hard/soft class table (11 hard/26 soft; optional
  borderline-as-hard adds Saucer/Comet2/BananaPlane/Satelite2/MilitaryCopter/
  FrozenDodo); default ignores soft-hit trajectory perturbation (optional
  heuristic peak-loss product). Needs 18-column trace; old 11-col traces use
  fallbacks with warnings.
- Verified headless Edge (El Fuego + lvl1 Sonic Burst + Coil, Story 200k):
  panel run completed (~25s), captured meta obstaclesMult=0.15,
  obstacleMassMult=0.03, playerMass=15.64, 700 rows x 18 cols,
  clean peak ~111,219-111,411 -> below 200k goal -> 0% success; goal override
  100000 gave P(no hit) ~70%, P(no hard) 100% (1000 trials), soft-only 30%.
  Full-flight 2000-trial prediction anyHit 34.7%, mean 0.422 hits/trial vs
  8 actual obstacle-enabled flights: 3 hit flights (37.5%, one hit each,
  mean 0.375; MilitaryCopter/StudentDriver2/Albatross, all soft). Loaded-trace
  path and borderline/soft-penalty options tested; no page errors.
- Docs: new `SYSTEM1_SIMULATOR.md` (usage, model, validation, limitations);
  updated README.md, COMMANDS.txt, TECHNICAL.txt, OBSTACLE_TESTS.md tables
  already saved. System 2 obstacle RNG forcing remains deferred.

## Obstacle diagnostics + collision tests (2026-12-15, verified)

- Added `TAS_obstacles` ExternalInterface callback (JS
  `window.tas.tasObstaclesCall`) and patched `ObstaclesController.as` /
  `Obstacle.as`: spawning disable/enable/clear, test obstacle spawn by class
  name at player-relative offset with optional freeze, test player
  teleport/velocity set, per-GUI-tick flight trace (clock,x,y,speed,speedX,
  speedY,body vx/vy,rotation,dayEnd,ticking) and first-contact collision log.
  Rebuilt SWF (59,861,775 bytes) and downloaded.
- Test setup: Story 200k save, El Fuego body + level 1 Sonic Burst + Coil +
  Auxiliary Rockets, fast/Potato settings, pilot tilt0; Obstacle tests run
  with natural spawning off.
- Soft-collision flight tests (one frozen low-altitude obstacle spawned at
  y<-600, dx=0, above player by maxH/2+300; baseline peak height 111432.5
  world units, 632 flight frames):
  all 19 low-altitude types were soft; hit local speed drops 0.34%-13.37%
  (BigHotAirBalloon 13.37%, BananaPlane 13.34%, HotAirBalloon/MilitaryCopter
  10.66%, most <6%). Peak-height deltas mostly within ~1% run noise; largest
  negative BigHotAirBalloon -4006.5 (-3.60%), Copter -2112.2 (-1.90%),
  MilitaryCopter -1043.2 (-0.94%). Details in OBSTACLE_TESTS.md.
- Direct-above spot classification (all 37 obstacle classes, frozen obstacle
  at 5 horizontal offsets, El Fuego player reset to (0,-30000) with body
  velocity (0,-2400), pre/post trace velocity): 11 hard, 26 soft under rule
  "mean >30% and at least half hit spots >=30%". Hard: BigPlane, titanFall,
  Mothership, Comet, SpaceWaste2, Tardis (3/9 hit attempts, all ~53%,
  provisional), FastComet, Zeppelin, Jet, Satelite, Dodolith. Borderline
  soft: Saucer 27.8%, Comet2 24.5%, BananaPlane 23.7%, Satelite2 22.6%,
  MilitaryCopter 21.5%, FrozenDodo 21.2%.
- Feasibility note: rough JS physics re-simulation after soft hits is cheap
  (hundreds of frames/trial), so speed is not a blocker; fidelity of thrust,
  drag and collision response is the tradeoff. For a first chance estimator,
  treating soft hits as harmless (or using a linearized perturbation) is
  supported for these low-altitude soft types by the measured <=~1-2% peak
  differences, except BigHotAirBalloon's -3.6% which should be noted.
  Full data tables in `OBSTACLE_TESTS.md`.

## Seed event-existence table (2026-12-15)

- Added `RNG_SEED_EVENT_TABLE.md` at the project root: complete event-count
  tables (days 1-15 all K/N compositions, plus extended pure K/N days 1-20)
  for the agreed 7-call growing window model (`W_d = 7*d`, `q_d = 1 -
  (1-p)^(7d)`), Potato settings, low-level Russian Roulette killer
  (`p=1/6`, 7 calls/shot) and fast Nuclear cutscene (`p=0.9`). Columns:
  fixed triggers only, day-1 fixed + later windows, all days windowed,
  estimated seeds out of 2^29 web seeds (x8 for all 2^32 raw 32-bit seeds),
  plus ordering and approximation notes. Referenced from README.

## Ruffle native seed input + day call-count consistency (2026-12-15, verified)

- Added `web/ruffle-seed.js` (loaded before ruffle.js) and a "Ruffle native
  seed" input under Force RNG in web/index.html + web/tas.js. While Force RNG
  is on and the field is a valid seed, loadSwf installs a Date Proxy before
  Ruffle creates/loads the SWF: zero-arg `new Date()` (chrono Utc::now via
  js_sys::Date::get_time) returns a fixed ms timestamp chosen so
  `(ms * 1000) mod 2^32 == seed`. The web clock is millisecond-granular, so
  only multiples of 8 are reachable (2^29 seeds, ~49.71-day cycle); non-
  multiples are rejected with the nearest valid values. Blank/auto = stock
  wall-clock seed. Changing the seed destroys/recreates the Ruffle player on
  the next Load SWF; unchecking Force RNG clears the shim for the next load.
  Added `window.tas.ruffleSeedInfo()`. Verified headless: seed 0x12345678
  produced its exact AVM2 sequence at index 785 after boot; same-page reload
  with 0x12345680 produced that seed's sequence; invalid seed rejected with
  nearest values; Force RNG off ignored leftover seed text and used stock
  clock; existing Force RNG UI test still passes.
- Measured native call counts with the seeded Ruffle stream (probe 1 value
  before/after, look up position in known AVM2 sequence; shop idle = 0 calls
  both native and streams in every run). Conditions: same seed 0x12345678,
  same START/shop/purchases, fast settings ON -> ProfileState smoke Off,
  fallingObjects Off, clouds Off, UI transitions/animations Off, Force RNG ON
  with NO per-stream seeds (patched streams fall through to native), same
  END + Coil day (pilot tilt10 boostOnStart hold120, abort260), 5 fresh
  headless Edge runs:
    run          0     1     2     3     4
    shop idx     1050  1054  1054  1054  1054
    day native   332   334   336   337   330
    routed       319   322   323   324   317
    unpatched     13    12    13    13    13
    obstacleAI    5     5     7     9     5
    wind          6     6     6     6     6
    num         296   299   298   297   294
    takeoff     300   309   314   317   313
    elapsed     288   289   290   289   286
  obstacleType/Spawn/Flip = 3/6/3 all runs; particles/windVisual/clouds = 0.
  Day native count varied 330-337 (7-call spread) and pre-day shop index
  varied 1050-1054 even with the same seed and Effects/Clouds off. The
  existing Fixed delta checkbox is a legacy no-op (TAS_setFixedDelta not
  handled by SWF), so it did not stabilize counts. Variation is driven by
  real-time frame deltas/tick counts and state-dependent branches (num
  conditional NumberUtils calls, obstacleAI/collision branches, obstacle
  type/wind trajectories shifting later calls). Therefore a constant total
  call count per day is NOT guaranteed; a single fixed call number for a
  late day event is flawed without frame-exact stepping from a frozen
  checkpoint. Early prefix offsets (e.g. roulette shuffle/spin at launcher
  construction before flight branches) could still be isolated for a fixed
  configuration under strict frame-stepping, but must be validated per seed
  and will not be universal across seeds/configurations.
- Docs updated: TECHNICAL.txt (section E seed harness + consistency data),
  COMMANDS.txt (native Ruffle seed UI note), README.md, STATUS.md.

## Effects Off vs On, visual RNG streams, call counts, seed analysis (2026-12-15, verified)

- Added three visual RNG streams to `MainMenu.tasRandom` and `TAS_rng state`:
  - `particles`: patched `ParticleBuilder.as`, `SnowDebris.as`, `Particle.as`
  - `windVisual`: patched `WindVisual.as`, `WindVisualSnow.as`
  - `clouds`: patched `CloudsNode.as`, `CloudsOverNode.as`
  Plus `TAS_profile` callback / JS `tasProfileCall` to inspect/change only
  visual ProfileState options (smoke/effects, fallingObjects/debris, clouds).
- Effects Off (`optionSmoke=Off`, set together with optionFallingObjects by
  the Options-menu Effects button):
  - `Particles.builder` switches to `ParticleBuilderNull`; smoke/particle
    builder internals and `Particle`/`SnowDebris` randomness disappear, and
    `WindVisual.tick` returns early so wind-snow visuals (windVisual stream)
    disappear.
  - It does NOT remove all particle RNG: call argument expressions
    (`Math.random()` / `NumberUtils` in smoke calls, e.g. TiltCannon,
    Bazooka, boost/stage smoke) are evaluated before the builder call and
    still consume RNG. `ParticleBuilderNull` also does not override
    `impactSmoke`/`snowDebris`: impactSmoke still consumes 1 num + 1
    particles call (its virtual addAngleForcedParticle is a Null no-op;
    measured particles=1 on an Effects Off obstacle collision in a coil
    flight), and snowDebris still constructs a real SnowDebris (2 particles
    calls). WindEngine and obstacle gameplay streams are unaffected.
  - Clouds are controlled only by optionClouds (Off -> CloudsNull = 0 calls;
    High (blur) -> CloudsOver with 5 CloudsOverNodes, 7 clouds calls per
    reset plus 35 at init).
- Measured day counts (headless Edge, fast settings OFF, Force RNG OFF,
  streams cleared before END, counts END -> result -> shop):
  - Coil basic day (~286-289 flight frames): wind 6-11, num 293-298,
    obstacleType 3-4, obstacleSpawn 6-8, obstacleFlip 3-4, obstacleAI 4-7.
    Effects Off/On with Clouds Off: windVisual 0 vs 21; clouds 0. Clouds
    High: clouds 617-706 independent of Effects. Effects Off coil with an
    obstacle collision showed particles=1.
  - TiltCannon day firing 16 smokeWhite puffs: Effects Off -> particles 0,
    windVisual 0, num 124; Effects On + Clouds Off -> particles 32 (16 x
    [rotation + scale]), windVisual 12, num 133; On + Clouds High -> clouds
    683. Focused reset-at-ready shot snapshot: Off particles 0 / num +18;
    On particles 32 / num +33 (16 SmokeWhite constructor num calls + ~1
    custom aim-noise timing; 16 caller native Math.random + 16 caller num
    RandomBoth calls still execute Off). Per puff: On = 5 RNG calls
    (2 particles, 2 num, 1 native arg); Off = 2 (1 num + 1 native arg).
  - Wind formula: initial constructor startPause 1; each later pause 1;
    each gust 4 (direction, duration, target force, fade duration).
    Short empty drop measured wind=1; windVisual snowflake = 3 calls.
- Seed/timestamp analysis (Ruffle web): single global native Math.random
  stream lazily seeded at the first native call anywhere in the SWF from
  low 32 bits of locale timestamp_micros. Ruffle web uses chrono wasmbind
  (browser ms clock), so timestamp_micros = ms*1000: seeds are multiples of
  8, only 2^29 reachable, cycle 2^32 ms (~49.7 days). First call timing is
  boot/menu/cutscene/frame-scheduling-dependent, and native call index shifts
  with frames/effects/clouds/wind/obstacles, so timestamp-seed inversion is
  not a practical general day-search method (details in TECHNICAL.txt E).
  Per-stream TAS_rng seeds/queues remain the practical controllable approach.
- Verified: SWF build + download, TAS_profile state/set, effects/clouds A/B
  matrix above, focused TiltCannon shot counts, no UI errors beyond the known
  harmless DeltaMovieClipWrapper/playFrames result-skip error. Docs updated:
  TECHNICAL.txt (section E), COMMANDS.txt (streams + TAS_profile callback),
  README.md, STATUS.md.

## Force RNG opt-in checkbox + warning (2026-12-14, verified)

- Split RNG handling in the UI: added `#forceRng` checkbox ("Force RNG",
  unchecked by default) with warning directly under it: "Warning: forcing RNG
  changes random outcomes (seeds, queues, launcher cutscenes, Russian
  Roulette, obstacle rolls) and can invalidate a TAS."
- When Force RNG is OFF: patched classes fall back to native `Math.random()`;
  `tasRngCall('seed'/'queue'/'arm')` is blocked; planner `RNG seed`/`RNG
  queue` fail with "Force RNG checkbox is off"; END lookahead refuses random
  DAY lines before starting the day; unchecking clears all SWF RNG seeds/
  queues via `TAS_rng('off')`.
- When ON: seed/queue/arm/DAY random forcing work; status warns on enable.
- Verified headless Edge: checkbox present/unchecked with warning text;
  `RNG seed=123` without checkbox fails clearly; after checking, `RNG
  seed=123` -> `streams=all`, direct seed allowed, status warning shown;
  unchecking -> streams disabled/cleared and direct seed rejected.

## RNG analysis + controllable per-stream RNG (TAS_rng), DAY random forcing (2026-12-14, verified)

Game RNG findings:
- The game calls native AS3 `Math.random()` directly in ~63 files, plus
  wrappers `NumberUtils.randomRange/randomBoth` and
  `ArrayUtils.shuffleArray`; there is no game-owned seedable RNG.
- Ruffle AVM2 `Math.random()` mirrors Adobe avmplus MathUtils (`AvmRng` in
  Ruffle source: 31-bit fast-next LFSR + pure hasher, lazily seeded on first
  call from locale `timestamp_micros` low 32 bits). It is a deterministic PRNG
  per player session with a wall-clock seed, not exposed to JS/Flash; fresh
  loads produce different sequences (verified via `TAS_rng probe`: two fresh
  headless loads returned different 5-value sequences). So outcomes are not
  freely selectable through normal gameplay; no "any sequence" without RNG
  manipulation.
- Russian Roulette: bullet pool = statStageSlots `great` (x2), statSpecial
  `bad` (x0.15), rest `good` (x1.0) (6 total); ArrayUtils.shuffleArray = 6
  random calls, spin offset = 1 more random call (`int(r*5.999)`). Sandbox
  has stock key override (`pickedShot`: metaBoost=great, metaLeft/Right=good,
  metaDown=bad).
- Explosive launcher: constructor 1 random call -> Trigger1 <=0.8, Trigger2
  <=0.9, Trigger3 <=1 (Classic forces Trigger1).
- Nuclear Reactor: constructor 1 random call -> Anim1 <=0.3, Anim4 <=0.6,
  Anim3 <=0.9, Anim2 else.
- Obstacle placement: spawn distance trigger/jitter, `ObstacleData` weighted
  type pick, spawn angle `randomBoth(120)`, horizontal flip `random<=0.5`,
  plus obstacle-subclass random movement/scale/impulse and WindEngine random
  wind changes — all native `Math.random()`, none independently controllable.

Alternative solution implemented:
- `MainMenu.tasRandom(stream)` drop-in: default falls back to native
  `Math.random()`; per-stream forced queue or seedable xorshift32 (`RNG
  seed=<n>` derives each stream seed from base seed + stream name), with call
  counts. `TAS_rng` callback + JS `window.tas.tasRngCall` actions: seed,
  queue, clear, off, arm, state, sample, probe. Planner lines: `RNG seed=<n>`,
  `RNG seed <n> [stream]`, `RNG queue <stream> <csv>`, `RNG state [stream]`,
  `RNG off`.
- Streams routed in patched AS3 under `tools/keyboard-menus`:
  - `roulette`: `RussianRouletteBarrel.as` (own 6-call shuffle + 1 offset
    call, same call order as legacy `tasDayArmRng`)
  - `cutscene`: `Explosive.as`, `NuclearReactor.as` constructor choice
  - `obstacleType`: `ObstacleData.as`
  - `obstacleSpawn`: `ObstaclesController.as` angle + distance jitter
  - `obstacleFlip`: `Obstacle.as` applyFlipChance
  - `obstacleAI`: direct `Math.random` in Drone, FastComet, HotAirBalloon,
    Jet, JetpackBaby, Kite, Mothership, PaperPlane, RCPlane, Saucer, SpaceCore,
    StudentDriver, StudentDriver2, Zeppelin, titanFall, ShatteredObstacle
  - `wind`: `WindEngine.as`
  - `num`: `NumberUtils.as` randomRange/randomBoth (all callers: obstacle
    velocities/scales, TiltCannon noise, particles, stages, etc.)
- DAY random forcing: `parseDayLine` now accepts `random:true` /
  `randomLauncher` (russianRoulette/explosive/nuclearReactor), `outcome`
  (killer/hit/dud), `cutscene` (fastest/fast/-1 or numeric). When END is
  followed by a random DAY line, END calls `TAS_rng("arm", ...)` BEFORE
  starting the day (needed because launcher cutscene choice and roulette
  shuffle happen at launcher construction). arm() builds the legacy queue:
  roulette 6 identity-preserving shuffle values + chosen label index; explosive
  0.1/0.85/0.95 for cutscene 0/1/2; nuclear 0.15/0.45/0.75/0.95 for 0..3
  (default 2). Random DAY without preceding END fails with a clear error.
- Verified headless Edge:
  - `TAS_rng probe` raw Math.random sequences differ across fresh loads.
  - Seeded streams `roulette` and `obstacleType` with seed 12345 returned
    identical sequences across two fresh loads; queue 0.25,0.75 forced then
    fell back to native random.
  - arm outputs: roulette great index 0 bullets 1/1/4 queue 7; explosive
    cutscene 1 value 0.85; nuclear cutscene 0 value 0.15.
  - Seeded flight (plan `Start 200k norm` / `RNG seed=424242` / buy Omega
    Penguin + Coil + Auxiliary Rockets / END / DAY coil pilot tilt10
    boostOnStart abortAfter260) invoked patched streams: obstacleType=4,
    obstacleSpawn=8, obstacleFlip=4, obstacleAI=4, wind=6, num=301, and
    completed abort -> result -> shop.
  - `RNG seed=424242` / `RNG off` planner statuses OK.
- Caveats: runtime forced outcomes for Russian Roulette / Explosive / Nuclear
  were not exercised on a fresh $50 save (launchers cost >$50); arm mappings
  and compiled hook paths verified, game flow matches stock classes.
  Cosmetic/other random callers (particles, clouds, Easter egg, some stages/
  launchers, Ufo) remain native Math.random. Real-time Ruffle frame deltas
  vary slightly across runs (second same-seed flight had obstacleAI 8 vs 4
  calls, cash 1620 vs 1617); exact cross-run determinism needs fixed timestep/
  frame-step.

## DAY flight piloting + boost triggers + abort/result advance (2026-12-14, verified)

- Extended `TAS_day` (`MainMenu.as`) with legacy-equivalent flight piloting
  and abort handling, starting each guiTick alongside the DAY driver.
- Piloting (`pilot`/`dayPilot` object): tilt/deadband steering with virtual
  A/D keys 65/68 using shortest-path error + predicted error (`err + dRot*2`),
  boost mask/mode/duration keys 49-52, and one-shot triggers `boostOnStart`,
  `time`, `heightK`, `speed`, `fuel`. Config persists across DAY lines when
  omitted; flight tracking resets each DAY. Added `Player.tasGearList()`
  read-only accessor (patched `Player.as`) so the fuel condition can read
  BoostController `isOutOfFuel()` without touching game state.
- Abort (`abort`/`abortAfter`/`abortEnabled`): takeoff anchored to
  `player.enableTicking`; at `rel >= abortAfter` retries virtual Enter (13)
  until `AbortButton` registration (`abortWarning`/`circleTimer` visible),
  holds Enter through the 60-frame abort countdown, then releases and taps
  Enter on the Result screen to skip/exit to the shop.
- Verified headless Edge:
  - `Start 200k norm` / `END` / `DAY emptyLauncher none abort=15`: abort
    triggered+registered+held at ~0.9 s, result seen at frame 271, exited to
    shop (`screen=shop`, Day 2, cash 59), `flightDone=1`,
    `abortPhase=post-result`.
  - Buy Omega Penguin ($20) + Coil ($10) + Auxiliary Rockets ($20) -> END ->
    `DAY coil none` with pilot tilt=45, deadband=4, `time=25`,
    `boostMode=hold`, `boostDuration=20`, abort after 180: pilotAir=1
    tick=1, rotation converged 33.97 -> 42.99 -> 45.59 -> near target
    (final rot 41.85, err -3.15 within deadband, steer 0), `boostFired=time,`
    and `boostActive` for 20 ticks, abort triggered/registered at rel 180,
    result skipped/exited to shop Day 2 cash 641, gearCount=3.
  - Fuel trigger gear access confirmed (`gearCount=3`); 300/400-tick hold
    tests did not empty AuxiliaryRocket (300 fuel) before flight end, so the
    fuel one-shot path itself wasn't observed firing; code mirrors legacy.
  - Observed one harmless Ruffle AS3 null-object error in
    `DeltaMovieClipWrapper/playFrames` during the instant result auto-exit
    (game destroys result tweens quickly); does not block state transition.

## DAY launcher phase + tilt auto-aim + ANGLE command (2026-12-14, verified)

- Added `TAS_day(action, a, b, c)` ExternalInterface callback in patched
  `MainMenu.as` (registered in `added()`, also hooks `Main.guiTickSignal`
  once) and exposed `window.tas.tasDayCall`.
- JS `parseDayLine` accepts JSON (`DAY {...}`) or token form (`DAY <launcher>
  [mode] [key=value ...]`) and normalises launcher aliases like the legacy
  planner. `runPlannerLines` now executes DAY lines (no longer a stub):
  requires `TAS_shop("state").screen == "game"` (fails fast in shop/menu),
  calls `TAS_day("begin", launcher, mode, params)` and polls
  `TAS_day("state")` every 25 ms until complete/error (60 s timeout).
- SWF driver (`tasDayTick` on `guiTickSignal`):
  - waits for launcher-ready: active GameEngine (Story/Classic/Payload/
    Sandbox), player non-null, no Cutscene/InputBox in mainLayer,
    `player.enableTicking == false`, active launcher id normalised matches
    requested launcher; mismatch fails immediately with
    `Active launcher is <actual>, expected <want>`.
  - `none`: completes at launcher-ready (auto launchers: Coil/LaunchPad/
    EmptyLauncher etc.).
  - `click`: virtual key down at `offset + i*gap`, up at `down + hold`
    (gap >= hold+1), for `clicks` pulses; key defaults to Flash keyCode 90
    (=Z; `-3` = MouseLeft) delivered via `Input.pressVirtualKey/
    releaseVirtualKey` -> `anyKeyOrMouse`.
  - `special`: normalised events (`down`/`up`/`click`/`hold` -> down/up at
    frame offsets relative to launcher-ready) applied in order; completes
    after all events. Keys are released on completion/error/cancel.
  - `pilot`/`abort` fields were ignored at this stage; later implemented (see
    newer section above). `random:true` (random launcher/cutscene RNG
    forcing) still fails with a clear "not implemented yet" error.
- Tilt launchers (`tiltCannon`/`bigBertha`) auto-aim:
  - Added patched `tools/keyboard-menus/src/game/gameobjects/player/
    launcher/TiltCannon.as` (imported by FFDec along with the menu patches);
    `stepTick` calls `MainMenu.tasDriveLauncherAngle(...)` after balance
    init and before torque logic (BigBertha inherits via `super.stepTick`).
    Verified in SWF bytecode: `TiltCannon.stepTick` starts with the MainMenu
    `tasDriveLauncherAngle` call.
  - Controller is the legacy 7-frame/3^7 bang-bang model-predictive search
    over the real torque/friction/accel/clamp equation, reading the actual
    global cannon rotation and pressing/releasing virtual A/D keys (65/68)
    through `Input`. Enabled by DAY `angle=<num>` for tilt launchers or the
    new live `ANGLE <num|off>` planner line (`TAS_day("angle")`), persists
    across DAY lines unless overridden/disabled, releases keys and disables
    on takeoff (`player.enableTicking` true). Non-tilt launchers ignore the
    DAY angle field (JS doesn't send it).
- Verified headless Edge (new SWF + JS):
  - `Start 200k norm` / `END` / `DAY emptyLauncher none` -> `DAY OK:
    launcher=emptyLauncher mode=none`; screenshot shows Day 1 flight.
  - Buy Slingshot -> END -> `DAY slingshot click clicks=1 offset=0 hold=10
    gap=20 key=90` -> complete at frame 10, applied=2, screenshot shows
    launched flight (HUD 12k altitude, ABORT timer).
  - Special events (down frame 2, up frame 12 / JSON click frame 2) ->
    complete, applied=2, launched flight screenshot.
  - Launcher mismatch (`DAY slingshot` with emptyLauncher equipped) fails
    fast with active/expected; DAY in shop fails fast with screen=shop.
  - Standalone (no START) plan `launcher buy slingshot` / `END` / `DAY
    slingshot click...` after manual menu navigation also works.
  - UI-style JSON with `pilot` included executes launcher click (pilot
    handling later added; see newer section above); `ANGLE 15` / `ANGLE off`
    statuses verified.
  - 0 console/AS3 errors across the DAY test matrix.
  - Limitation: tilt auto-aim runtime could not be exercised on a fresh $50
    save (TiltCannon not affordable without playing days); bytecode hook and
    build are verified, click/special/none + ANGLE toggle runtime verified.

## Planner commands work without START (2026-12-14, verified)

- `plannerRun()` previously only executed the lines after the START watcher
  detected a new save; non-START plans fell through to the legacy
  `TAS_startDayPlanner` call (inert on beta). Now, when the first planner line
  is not `START`, Run clears any stale `__tasPlannerArmed`, applies fast
  settings if enabled, and calls `runPlannerLines(lines, false)` immediately
  against the game's current state.
- Buy/Upgrade/Sell/Downgrade and END already query the live SWF state via
  `TAS_shop("state"/...)`, so they now work on a save loaded manually through
  the normal menus or any shop already open, without creating a new save.
  If the game is not in the shop, shop commands fail cleanly with
  `Shop is not open`; END reports the current screen.
- Verified headless Edge:
  - Fresh page, no START: manual keyboard navigation (Enter -> Digit1 -> Q ->
    Digit1) into Day 1 shop, then standalone planner
    `launcher buy coil` / `launcher upgrade 1` / `END` -> Cash $30, Story game
    started; log entries all OK.
  - Standalone plan on the title screen -> `Planner: launcher buy coil failed:
    Shop is not open` (clean failure, no hang).
  - Two consecutive runs on one page: first with START + buy coil, second
    without START (`launcher upgrade 1`, `sell -> slingshot`, `sell`, `END`)
    -> all OK, final cash $50, Story game started.
- `runPlannerLines(lines, fromStart)` only uses the "no remaining lines after
  START" wording when called from START; standalone empty plans report
  "no lines to run".

## Planner shop commands (Buy/Upgrade/Sell/Downgrade) + END (2026-12-14, verified)

- Added `TAS_shop(action, slot, arg1, arg2)` ExternalInterface callback to the
  patched `MainMenu.as` (registered in `added()`), called from JS via
  `player.ruffle().callExternalInterface(...)` (returns the AS3 String
  synchronously). `window.tas.tasShopCall` exposed for tests.
  - `state`/`screen`: returns `screen=game|shop|progress|menu|other`, mode,
    cash, day. `slot`: item id/name/level/maxLevel/empty/locked/cost/cash.
  - `buy`: `gotoBuyBar` + `se.buyItem(entry,false)` with the stock cost check
    (`entry.statCost.valueAt(0) - cur.totalCostAtCurrentLevel`); locked/unknown/
    unaffordable rejected, same item already equipped is a no-op OK.
  - `sell`: direct `directlySellItemInSlot(slot)` (refund = total cost at
    current level) or `sell -> replacement` trade using `startItemSale()` +
    `buyItem(entry,false)` (net price = new price - old total cost), verified
    by re-reading the slot id.
  - `upgrade` / `downgrade`: `gotoUpgradeBar` + `ShopEngine.upgradeItem` /
    `downgradeItem(slot)` loop for `N` levels or `max`/`full`/`all` (cap 200).
    Reaching the item max/min early is OK (`stopped=maxed/min`); running out of
    cash before the requested/max target returns an error with the levels
    already applied and cash remaining.
  - Item lookup is punctuation/space-insensitive lowercase exact name/id
    match first, then first substring match within the slot's type.
- JS planner (`runPlannerLines`) now parses `<slot> <action> <item>
  [-> replacement]` lines (slots body/launcher/stage 1-4/boost 1-4,
  `->`/`=>`), logs each result in `window.__tasPlannerLog` and stops on the
  first failure (`window.__tasPlannerError`), with
  `window.__tasPlannerRunning` true while executing.
- `END` (and synonyms ready/next day/nextday/end shop/done/start day) uses the
  game's own Ready/Takeoff Enter path (`Input.readyAbort` = keyCode 13):
  synthetic Enter in shop -> wait for `screen=progress` or `game` via
  `TAS_shop("state")` -> Enter again on the progress screen -> wait for
  `screen=game`. Sandbox goes shop -> game directly (second Enter skipped).
  Verified Story/Payload/Classic/Sandbox.
- Also fixed the menu keyboard patch leaving stage KEY_DOWN listeners
  registered after menu destroy: all five patched menu classes
  (`MainMenu`, `LoadGameMenu`, `NewGameMenu`, `NewGameGoalMenu`,
  `NewGameSlotSelect`) now remove their listener and null `_tasKeyHandler` in
  `destroy()`. This removes repeated AS3 `TypeError ... closeMenu()` errors
  on later key taps.
- Fixed a cutscene edge race in `window.addFrame`: duplicate ENTER_FRAME/
  RENDER calls within 3 ms still skip frame-count double increment, but now
  process a changed `cutsceneActive` value (returning the edge skip token).
  Previously a cutscene added between the two calls in the same rendered frame
  was swallowed by the dedupe, leaving the game stuck on the intro cutscene
  (2/9 matrix runs hit it). Verified fixed: 9/9 matrix runs reached the
  expected shop/game state with no console errors.
- Verified headless Edge matrix (2026-12-14):
  - Story: buy coil ($10 -> $40), upgrade 1 ($10 -> $30), sell -> slingshot
    (trade cost $20 -> $10), sell (refund $40 -> $50), END -> Story game.
  - Sandbox/Payload/Classic: buy + upgrade + END -> correct game mode.
  - Errors: buy catapult w/ $50 ("cost=600 cash=50"), swap coil -> catapult
    ("cost=590 cash=40"), upgrade empty slot, unknown item, `upgrade max`
    partial until cash runs out (Coil level 2/6, cash $17) all reported and
    left the shop state unchanged as expected; idempotent second `buy coil`
    reports already equipped, cost $0, then upgrade + END OK.
  - Screenshot verified: shop shows Coil level 1, $30 cash, upgrade bar open;
    END shows Day 1 flight screen.

## Verified working (headless Edge e2e, 2026-12-14)

- Page auto-loads the **modded** SWF (`swf/LtF3_tas_beta.swf`) and the SWF->JS
  bridge connects (`window.add` heartbeat from `Main.onEachSecond`, patched by
  `tools/PatchBridgeCmd.java`): sig, paused, `totalDays`, `totalPlayTime`,
  `cutsceneActive = !Main.speedChangeAllowed`, `stats.totalGamesStarted`.
- Per-frame SWF reporting (`PatchFrameBridge`): `Main.enterFrameTick` calls
  JS `addFrame(!speedChangeAllowed)` every frame, so cutscene detection and
  the first skip Escape happen on the cutscene's first observed frame
  (see Cutscene frame counter below).
- Planner `Start 200k norm` now launches a new Story save with realistic menu
  inputs and reaches the Day 1 shop:
  title -> Play -> empty slot -> Story -> 200,000 goal -> intro cutscene
  (auto-skipped with Escape while `cutsceneActive`) -> shop ($50, EMPTY slots).
  Screenshot-verified at every step.

## Bugs fixed in this continuation (`web/tas.js`)

1. **Auto-load loaded the original SWF.** Default `swfUrl` still pointed at
   `/swf/LtF3_beta.swf` (stale "modded is WIP" comment), so the bridge never
   connected and START refused with "bridge not connected". Default is now
   the modded SWF (`LtF3_tas_beta.swf?v=beta5.6hook1`); original remains on
   the "Load Original Beta SWF" button.
2. **Play click coordinate missed.** `START_CLICK.play` was the FLA
   registration point (191.9, 273.2), left of the PLAY text. Verified visual
   centre is stage ~(411, 273) (client ~(400,412) at the default 866x600
   player rect). Slot/mode/goal coordinates were verified correct as-is.
3. **Macro clicked during the boot logo cutscene.** Clicks sent while the
   Lightbringer logo / Ruffle play overlay is up do nothing (first real
   pointerdown may also be consumed by Ruffle's overlay). The macro now
   waits for title-ready (`cutsceneActive === false` stable for ~2s of
   heartbeats) before clicking Play, skipping the logo with Escape meanwhile.
4. **Watcher false-triggered on the logo cutscene.** `cutsceneFinished`
   (cutscene true->false) fired when the title screen appeared, ending the
   planner before the menu clicks even ran. Cutscene detection now only
   counts after the menu macro has finished (`armed.macroDone`).
5. **Playtime-ticking heuristic removed as a start signal.** `totalPlayTime`
   increments in menus too (`onEachSecond` when not paused), so the old
   `seenInc >= 8` fallback fired ~6s after arming regardless of clicks.
   Start detection is now precise signals only: intro cutscene seen after
   the macro then cleared, and/or `totalGamesStarted` change
   (Story also requires the cutscene), and/or `totalDays` change with no
   cutscene active.

## Cutscene frame counter (added 2026-12-14, verified)

A per-cutscene counter panel (right sidebar) + `window.tas.cutsceneStats()`
records, for every cutscene: start frame, frames-to-first-Escape, Escape
attempts, duration in frames, and detection lag. Verified results
(headless Edge e2e, `Start 200k norm`):

| Cutscene | First Escape | Attempts | Duration |
|---|---|---|---|
| Boot logo | +0f (FIRST-FRAME) | 1 | 4f |
| Story intro | +0f (FIRST-FRAME) | 2 | 7f |

How it works:

- **Per-frame mode (new SWF):** `tools/PatchFrameBridge.java` splices a
  small guarded block at the start of `Main.enterFrameTick`:
  `if (ExternalInterface.available) ExternalInterface.call("addFrame", !this.speedChangeAllowed)`.
  JS counts deduplicated frames (ENTER_FRAME+RENDER double-fire is deduped
  within 3ms; raw call count is shown alongside), and on the first frame a
  cutscene is observed it dispatches Escape — deferred to a macrotask,
  because dispatching DOM events synchronously inside the SWF tick fails
  with Ruffle "Unable to lock Ruffle core" and the event is dropped.
  Retries every 6 frames while the cutscene stays active. The counter
  stamps the Escape with the frame at dispatch time, so `+0f` means the
  Escape was sent in the same frame interval the cutscene first appeared,
  before the next frame rendered.
- **Heartbeat fallback (old SWFs):** detection via the 1s `onEachSecond`
  heartbeat. Records honestly report detection lag (time since previous
  heartbeat proving no cutscene) and never claim FIRST-FRAME.
- Do **not** reintroduce a try/catch handler in the injected block: that
  fails AVM2 verification every frame (`Error #1031: Scope depth is
  unbalanced. 0 != 1`) and freezes the game in the boot logo (verified).
  The `available` guard is sufficient — Ruffle's EI.call does not throw
  for missing JS functions.

## Why the intro skip measured 7f, and the 2-frame floor (investigated 2026-12-14)

Chain from code (`src/gui/Cutscene.as`, `src/gui/Transition.as`,
`src/system/Input.as`, all decompiled from the beta SWF):

1. `Cutscene.added()` registers `Input.esc.signalCommandDown.addOnce(endCutscene)`
   and sets the screen rate to 24fps for the cutscene.
2. Escape -> `endCutscene()` -> `Transition.transitionTo(loadShop, destroy)`.
   The Cutscene object stays on `mainLayer` until `destroy()` runs, so our
   `speedChangeAllowed`-based counter only sees it leave when the transition
   completes.
3. `Transition.fadeOut()`: if `ProfileState.optionEnableTransition` (default
   **true**), it snapshots the stage and plays the `wink` clip's "out"
   animation via `DeltaMovieClipWrapper`, ticked by `guiTickSignal`;
   the finish/destroy callbacks run only when the wrapper reaches
   `outEnd`/`idle`. If the option is **false**, it just sets idle and the
   callbacks run on the next transition tick.

Frame budget for the intro cutscene (counter frame = one `enterFrameTick`):

| Stage | Frames |
|---|---|
| Detection (per-frame splice at tick start) | 0 (first Escape dispatched in the detection tick, deferred to a macrotask) |
| Ruffle DOM keyboard event pump -> AS3 `esc` signal -> `endCutscene()` | +1 |
| Transition fade-out animation (only if transitions enabled) | +5 |
| `destroy()` happens during `guiTick` dispatch, *after* our tick-start splice, so "gone" is first observed next tick | +1 |
| **Total, transitions on** | **7f** |
| **Total, transitions off (fast settings)** | **2f** |

So 7f was not a detection limit — it was the fade. Fast settings (SWF cmd 4,
`PatchBridgeCmd`) already set `optionEnableTransition=false`; START now
applies fast settings whenever auto-skip is enabled
(`shouldApplyFastSettings()`), measured intro duration dropped 7f -> 2f
with the checkbox off.

The remaining 2f was the floor for a *JS-triggered* Escape (1f event pump +
1f destroy-after-splice measurement offset).

### 1-frame skip is possible — SWF-side dispatch (done, verified)

`PatchFrameBridge` v3 extends the splice: after the `addFrame` EI call, if
JS returned armed (auto-skip + predictive-skip checkboxes) and a cutscene
is active, the splice itself dispatches
`Input.esc.signalCommandDown.dispatch()` *inside the detection tick*,
before `guiTick` dispatch. `endCutscene` + transition-off `destroy()` then
complete that same tick, and the counter observes the cutscene gone at the
next tick: **duration 1f**, measured on the Story intro in e2e
(`firstEscape=+0f attempts=1 dur=1f`, source `swf-predictive`).
With predictive off, the same SWF falls back to the JS reactive path (2-3f).
With the previous (v2) SWF, predictive-on would suppress the reactive path
and rely on the +6f retry — always ship predictive with the v3 SWF.

Why not JS-side predictive (dispatch Escape right after the launch click)?
Measured: it made things *worse* (8f). Ruffle dispatches DOM keyboard
events immediately when they fire (between ticks), i.e. before the queued
mouse click is pumped on the next tick — so the press landed before
`Cutscene.added()` registered its esc listener and was missed, and the
already-down guard then blocked the reactive retry until +6f.

Keydown semantics (from `lbg/inputmanager/inputcommands/InputCommand.as`):
`signalCommandDown` fires only on the not-down→down transition in
`doCommandDown()`; keyup only clears state (`signalCommandUp`, unused by
cutscenes). So:
- A single-frame **tap** (down+up in one pumped batch) triggers fine —
  release is never required before the trigger. (All our 1-attempt skips
  are taps or the SWF-side dispatch.)
- A **pre-held** Escape does *not* skip: keydowns while already down don't
  re-fire, and a press before registration is missed until release+repress.
- The SWF-side dispatch repeats every frame while a cutscene is active;
  after the first dispatch `endCutscene` has removed its `addOnce`
  listener, so repeats are no-ops.

### Mode/slot/height selection verified

`Start <mode> <slot> <speed>` macro clicks were verified end-to-end for
Story 200k/500k/1M/4M (slots 1/2/3/6), Classic, Payload and Sandbox —
all reach their Day 1 shop in a fresh profile. Two coordinate bugs were
found and fixed by this matrix: the old FLA registration points for
**Payload** (453,164) actually hit Story, and **Sandbox** (453,285) hit
Classic. Mode buttons now use measured visual centres (Story/Payload
(367/602,144), Classic/Sandbox (367/602,288)). Classic/Payload/Sandbox
have no intro cutscene record (they go straight to the shop;
`totalGamesStarted` is the watcher signal there).

Watcher note: with the intro now lasting 2 frames (~240ms wall headless,
~80ms at 24fps), the START watcher's 250ms polling of `cutsceneActive`
could miss it entirely (and it ended before `macroDone` latched). The
watcher now also latches from the counter records
(`csStats.totals.seen > baseline`), which are frame-accurate.

## Menu activation by keyboard (SWF patch, 2026-12-14)

Synthetic **mouse** events dispatched on the Ruffle canvas worked in headless
Edge tests but not in the user's real browser (status logged clicks, game
never responded; manual mouse clicks worked). Rather than keep layering
screen-analysis retries on mouse coordinates, menu activation now goes
through the keyboard path — the same synthetic-keyboard delivery that
already worked for the Escape cutscene skip in the user's browser:

- `tools/keyboard-menus/src/gui/{MainMenu,LoadGameMenu,NewGameMenu,NewGameGoalMenu}.as`
  (FFDec-decompiled beta5.6 sources + a TAS patch) each register a weak
  stage `KEY_DOWN` listener (with a strong instance field holding the bound
  handler, so the weak listener can't be GC'd) that calls the **exact same
  handler** the mouse bounce signal calls, with the same button object:
  `onMainMenuClick(btnPlay)`, `onLoadMenuClick(slot)`,
  `onNewGameMenuClick(modeButton)`, `onGameGoalClick(goalButton)`.
  Guards (`_buttonClicked != null` / `_closing`) mirror the mouse path
  (controls are disabled/`_closing` set on first activation anyway).
- Keys: Enter=Play, Digit1-6=slot, Q/W/A/S=Story/Payload/Classic/Sandbox,
  Digit1-4=goal. The START macro taps these via `dispatchSynthetic`
  (down+up), with the same waits as before.
- Note: beta5.6's slot screen is **`LoadGameMenu`**, not the legacy
  `NewGameSlotSelect` (patched too, harmlessly). Patching only
  `NewGameSlotSelect` was the first attempt's bug — its listener never
  fired because that class is never instantiated in beta5.6.
- Imported into the SWF with FFDec `-importScript` as the last build step.
  Full reproducible build: `tools/build-tas-beta.ps1`
  (nosteam base -> HttpMinimalSafe -> NativeNape -> ShopUnlock ->
  ProfileInit2 -> PatchBridgeCmd -> PatchFrameBridge -> keyboard import).
- Legitimacy: activation goes through the identical handler functions,
  with the same button arguments, on the same frame pump as a real mouse
  click (MouseBounce2's signal is what a real click ultimately emits).
  No physics/RNG/game-state outcomes change — only the input device used
  to trigger the same menu transition. Caveat, stated plainly: the
  *unmodified* game has no keyboard menu activation, so a run made with
  this SWF translates 1:1 back to mouse clicks at the same frames on
  stock code; within this project's already-modded TAS environment
  (bridge, fast settings, profile unlocks) it introduces no new category
  of modification. The old mouse-click macro (`clickStage`, with
  screen-change verification) remains in `tas.js` unused by START.

## Potato preset in fast settings + no stray Escape after cutscene skip (2026-12-14, verified)

- Fast settings now also set the game's own **Potato** quality preset in
  `PatchFrameBridge` v5 (`addFast` block): `optionResolution="50%"`,
  `optionQuality="low"`, `optionAntialiasing="Off"`, `optionSmoke="Off"`,
  `optionFallingObjects="Off"`, `optionClouds="Off"` (plus the previous fast
  UI options) and then `Main.applyRenderQuality()`. Verified in-game: pressing
  Escape in the Day 1 shop opens Options showing Quality `POTATO`,
  Antialiasing `OFF`, Effects `OFF`, Clouds `OFF`.
- Fixed the game landing in the Options/settings menu after START:
  - Root cause: `window.addFrame` returned `true` on EVERY armed active tick,
    so the SWF splice dispatched `Input.esc.signalCommandDown` repeatedly.
    After Cutscene's `addOnce(endCutscene)` listener was consumed, a trailing
    dispatch reached `ShopEngine.escPressed` -> `Main.showOptionsMenu()`.
  - `window.addFrame` is now edge-triggered: it returns `1` only on the tick
    that first observes a cutscene, and `0` on duplicate ENTER_FRAME/RENDER
    calls and all later active ticks (exactly one SWF dispatch per cutscene).
  - JS Escape senders are gated too: `title-wait` and the START watcher never
    send Escape when the SWF edge dispatch is armed; the reactive deferred
    Escape and watcher check `csStats.current.escapes === 0` so the JS fallback
    path (predictive off) sends at most one Escape per cutscene, and the
    heartbeat-stale `cutsceneActive` no longer triggers Escapes after a
    cutscene ended.
  - Verified headless Edge: after START the game is in the Day 1 shop (not
    Options) with `fastActive: true`; 0 JS Escape events sent with predictive
    on; predictive-off path 1 Escape per cutscene; 10/10 fresh-profile stress
    runs OK across Story/Payload/Classic/Sandbox.

## Fast settings reliability + START macro pauses removed (2026-12-14, verified)

Fast settings:
- Root causes of "fast settings don't always apply properly":
  1. JS queued `TAS_applyFastSettings` twice per call (direct push +
     `callBridge` push) onto the 1 Hz heartbeat queue, so the command could
     sit behind other queued commands for seconds before the SWF applied it.
  2. `PatchBridgeCmd` cmd 4 only set `optionQuality="8x8"`, which in the
     browser/PlugIn player is ignored by `Main.applyRenderQuality` (that
     path switches on `optionAntialiasing`), and `applyRenderQuality` was
     never called after the change — so the quality part never took effect.
- Fix (PatchFrameBridge v4, Potato values added in v5): the tick-start splice now also calls
  `ExternalInterface.call("addFast")` every frame; when JS `window.addFast()`
  returns truthy (fast settings checkbox OR auto-skip cutscenes checked) the
  SWF applies the fast settings (Potato preset fields + UI options, see the
  newer section above; originally optionQuality "8x8" + optionAntialiasing
  "Off" + `Main.applyRenderQuality()`). Idempotent per frame -> in effect
  from the first frame after the request, survives screen changes/reloads.
  `window.addFrame` is now edge-triggered (returns 1 only on the frame a
  cutscene starts) — see the newer section above. Heartbeat cmd 4 is
  kept only as fallback when the SWF never calls addFast. No duplicate queue
  pushes; queue is cleared on SWF reload.
- `window.tas.cutsceneStats()` now reports `fastBridgeSeen` and `fastActive`.

START macro pauses:
- Old macro slept a fixed 2000 ms after every key tap (and 600 ms after the
  goal tap). With fast settings active (`optionShopAnimation="Off"`),
  TweenPos finishes every menu tween on the next guiTick, so the next menu
  and its key listener are live 1-2 SWF frames after a tap.
- New `waitMenuStep()`: waits 2 SWF frames (via the per-frame frame counter,
  ~33 ms at 60 fps) when fast settings are active; 48 SWF frames when fast
  settings are off; wall-clock fallback without the per-frame bridge.
- Title wait reduced from a fixed 2 s stable window to 150 ms when fast
  settings are active (2 s otherwise); Escape during boot logo paced at 80 ms.
- No wait after the final (goal) tap: `macroDone` is set immediately and the
  watcher (now polled every 100 ms instead of 250 ms) latches the intro
  cutscene / totalGamesStarted / totalDays change from the frame-accurate
  records.
- Status line: connectBridge/detectBridge late completions no longer
  overwrite a run's status (`isBridgeBootStatus()` guard).
- Measured e2e (headless Edge, fast settings implied by auto-skip): Play ->
  slot -> mode -> goal taps 80-120 ms apart, intro cutscene still 1f
  (`swf-predictive`), Run -> planner done ~2.1-2.4 s (was ~10 s+); stress
  test 20/20 fresh-profile runs OK across Story 200k/500k/1M/4M with slots
  1/2/3/4/6, Payload, Classic, Sandbox; slow path (auto-skip + fast settings
  both off, Payload slot5) still completes via 48-frame waits (~9 s in
  headless).

## Known limitations / next steps (in priority order)

1. ~~Speed (`TAS_setSpeed`) is silently dropped.~~ **Resolved 2026-12-16:**
   per-frame window.addSpeed bridge sets Main._deltaTurboMult directly;
   START fast/slow/norm and UI speed field verified live (1.45 / 0.33 / 1).
2. **RNG forcing is live but some random callers remain native.** END, shop
   lines, DAY launcher phase (none/click/special + tilt auto-aim / ANGLE),
   flight piloting/boost triggers, abort/result advance and controllable RNG
   streams (`TAS_rng`, `RNG` lines, DAY random:true; now including particles,
   windVisual, clouds) are live via `TAS_shop` / `TAS_day` / `TAS_rng`
   callbacks. Still pending: route remaining native callers (particle/smoke
   argument expressions in launchers/boosts/stages/obstacles, Easter egg /
   SkyLSD, menu/shop/anticheat visuals, some stage/launcher visual extras and
   Ufo, ArrayUtils/VectorUtils/StringUtils) if full determinism is needed;
   exact replay needs fixed timestep. Legacy `TAS_day` cmd 7 is still ignored
   (planner uses the TAS_day callback).
3. **Heartbeat cmd delivery is still 1/sec** (`onEachSecond` return value),
   but cutscene skip uses the per-frame `addFrame` return and shop commands
   use the synchronous `TAS_shop` callback. Any future per-frame SWF commands
   (DAY inputs, frame step) need a per-frame channel (e.g. extend the
   `addFrame`/callback mechanism), not the heartbeat return.
4. **START requires an empty save slot** (clicking an occupied slot loads
   that save). Slot detection/choice of first empty slot is not automated.
5. Console shows a harmless Ruffle AS3 error during synthetic menu clicks:
   `MouseBounce2/holdHitState()` null-object on mouseUp (error #1009) when a
   click lands exactly as a screen transitions. Watch for it masking real
   click failures in logs.

## How to run / test

```powershell
cd ltf3-tas-beta
node server.js          # http://127.0.0.1:8788/
# open the page (auto-loads modded SWF, bridge connects in ~5s),
# wait for the title screen, then in Day Planner, e.g.:
#   Start 200k norm
#   launcher buy coil
#   launcher upgrade 1
#   END
# Click Run. Expect: title -> slot -> Story -> 200k -> cutscene skipped -> Day 1 shop
# -> buys Coil ($10 -> $40) -> upgrades to level 1 ($10 -> $30) -> END starts Day 1 flight.
```

Rebuilding the modded SWF (Barron only — needs JDK 25 + FFDec 26.6.0):

```powershell
powershell -File tools/build-tas-beta.ps1
# LtF3_beta_nosteam.swf -> PatchBridgeHttpMinimalSafe -> PatchNativeNape
#   -> PatchShopUnlock -> PatchProfileInit2 -> PatchBridgeCmd
#   -> PatchFrameBridge -> FFDec -importScript tools/keyboard-menus
#   -> swf/LtF3_tas_beta.swf
```


## Extended menu commands (bonus shop / Black Market / codes / packs) + Max bonus preset (2026-12-20, verified)

- Implemented `TAS_uiInput` per-frame real UI driver in `tools/keyboard-menus/src/gui/MainMenu.as` (registered for browser ExternalInterface and native HTTP dispatch; ticked from `tasShopInputFrameTick` before the existing shop input driver). Completion uses the existing `tasSwfShopEvent` / native `shop~` event channel with unique `u...` seqIds and the existing `tasShopSeqPending` map. Added JS parsers/handlers in `web/tas.js` (`parseExtendedPlannerCommand`, `parseBlackMarketPackLine`, `runUiSequenceSpec`, `runExtendedUiCommand`, `runBlackMarketPackCommand`), autocomplete/lexicon entries, and `#presetMaxBonus` / `#plannerPresetStatus` UI in `web/index.html`.
- New planner lines: `open bp shop` (aliases `open bonus shop`), `upgrade <bonus shop slot> <times|max>`, `leave bp shop` / `leave bonus shop`, `open black market`, `open my purchases`, `enter code: <code>`, `buy <black market item> [count]`, `convert <x> sardines to bp`, `open pack [1-4] [repeat N]` (Black Market/BoosterPackScreen context; N additional packs via Buy Another Pack), `leave my purchases`, `leave black market`. `open pack` in normal endgame context still uses the existing `TAS_pack` path.
- Real-input details: Bonus shop opens by clicking ShopMenuScreen.btnBonusShop; upgrade clicks the real Slot, finds BonusUpgradeBar child, waits for `bar.shown`, clicks the real UpgradeBar plus button (synthetic CLICK on SimpleButton) one per frame for numeric or holds virtual Shift (keyCode 16) and clicks plus once for max (stock BonusShopEngine all-levels loop). Upgrade pre-checks BP/free levels so an unaffordable click never opens BuyBpDialog. Black Market opens by `MouseBounce2.pressTarget(hintScreen.fpBar)` (stock monitor click); random offer Buy*Dialog instances are canceled via Cancel (or OK fallback) and reported. PaidShop tiles are mouse-wheel scrolled (MOUSE_WHEEL events dispatched on PaidShop) until fully inside VIEW (x50..850,y80..452) then `MouseBounce2.pressTarget(tile)`; dialog OK waits for the slide-in y to settle, then `pressTarget(btnOk)`; BuyCompleteDialog queues are closed via btnOk until quiet; BoosterPackScreen removes its own static `_instance`, so `TAS_pack` command now routes state/open/opencontinue/continue/speed to the loaded BoosterPackScreen when present (EndGameScreen.tasHasInstance stays false there). Bought packs: wait 76f/39f/1f pack bring-in based on optionShopAnimation On/Reduced/Off, click real pack1-4 bounce, wait for `tasLastCardCount>=1` and `btnDone.y==487`, click real `btnAnother` (Buy Another Pack) or `btnDone`, wait dialogs/new screen, Done returns to black market.
- `enter code: x` opens EnterCodeBox via sidebar EnterCodeButton bounce, types code into txtInput and confirms on the same frame the box is found (avoids delayed Cancel/close), waits for CodeResultBox, reads txtTitle/txtMessage, dismisses result via btnYes immediately, then closes queued BuyCompleteDialogs (supporter gift) or a reopened EnterCodeBox (btnNo) and returns to My Purchases. Bad/already-used/invalid codes fail the line with the dialog title/message.
- `buy` validates item/alias, sold-out bounce, and Sardine affordability before UI; consumables position PowerBuyDialog.slider to `(count-0.5)/49` (clamped 1) so the stock `1+floor(v*49)` amount is exactly count (first attempt with `(count-1)/49` gave 1 unit due float floor; fixed and verified count 2 spends 20). `convert` computes largest stock selector BP amount with cost <= requested Sardines (<=200: floor(x/4)*100 BP; >=300: notch costs 300/400/600/1000/2000/4000 -> 7500/10000/15000/25000/50000/100000 BP), positions BuyBpDialog.slider with `index/49*0.7` or `0.7+(notch+1)/6*0.3`, clicks OK and reports BP/Sardines before/after, spent and unspent.
- Offline TAS host fix: copied stock `PremiumContentManager.as` into `tools/keyboard-menus/src/steamapi/` and added local fallback when `!KongregateStuff.isLoggedIntoSteam` / `!LtF3FRESteamWorks.steamReady`: `getSafePremiumAndUpdateProfile` returns `tasSafeFromProfile()` built from live ProfileState fields; `writeSafePremium` updates ProfileState via `updateProfileStatePremiumStuff`, saves with `Main.saveGame(true)` and returns true without touching Steam files; `recordSardineTime` no longer returns early. Verified GetInline now gives 0->150 Sardines offline and black market purchase/convert/pack charge paths succeed through stock dialogs. Behavior with Steam ready is unchanged (same file write path).
- Max bonus preset: `#presetMaxBonus` persisted to localStorage `ltf3_tas_preset_v1`; `initPlannerPresetUi`/`setPlannerPresetMaxBonus`/`syncPlannerPresetControlLocks`/`resetStockProfileForMaxBonus` in tas.js; SWF `TAS_profile stockfresh` action creates via `ProfileState.loadDebugInstance()`, sets RP timers to now, writes blank safe premium via `PremiumContentManager.writeSafePremium(createNewWithInstatiateFields())`, restores original Registry unlockKeys saved by patched `tasPatchRegistryUnlockKeys` (new `tasRestoreRegistryUnlockKeys`), clears CardOdds force config and saves. `applyProfileSetup` returns early in preset mode without any TAS profile mutation calls; leading START resets before slot delete, `plannerResetForNewStart` resets for mid-plan START/Attempt Batch attempts. Enabling the preset unchecks/disables Unlock all items, Custom Unlock Settings, legacy Unlock bonus shop/market upgrades, overlevelsOff, bonusShopOff, overlevel inputs and Pack Planner force controls, clears SWF force (`0;1;5;`), and disables Scroll Table unlock checkboxes (read-only live state).
- RP timer findings documented in COMMANDS.txt: new profile timers start at `new Date().valueOf()` at first profile load; first normal pack of a run subtracts `HOURS_PER_RUN=1h` from `timeAtLastRpEarned` before computing hours; each RP card resets both timers to now; bought BoosterPackScreen packs have `_fromBoughtBooster=true` so `pickRpCards` returns before any RP roll or timer mutation. `TAS_uiInput state` now exposes `sardines`, `bonusPoints`, `timeAtLastRpEarned`, `lastSardineEarnedAt`, bought flags and dialog class for diagnostics.
- Reproducible verification (Microsoft Edge open window + local server.js, fresh browser profile, built SWF, Max bonus preset clicked on before planner run):
  - `maxbonus-full-2`: START 200k 1 fast (32f) -> open black market (6f, closed random BuyCheatsDialog) -> open my purchases (3f) -> enter code BirdIsTheWord/WhoSaysWeCantFly/IBelieveICanFly (each 8f; BP 0->250->500->750) -> ltf3mailinglistbonus (8f; BP 750->950) -> ThisIsAnAwesomeCode (8f; unlock keys 0->1) -> leave my purchases (3f; shop) -> open black market (6f) -> leave black market (3f; shop) -> open bp shop (4f) -> upgrade boost income 2 (5f; level 0->2/3, cost 300 BP, BP 650 left, stopped=requested) -> upgrade money interest max (4f; level 0->3/3, cost 600 BP, BP 50 left, stopped=maxed) -> leave bonus shop (3f; shop). All OK; preset fresh START started at BP 0/unlock keys 0 despite PatchProfileInit2.
  - `maxbonus-buy-2`: same START/GetInline (Sardines 0->150) -> leave purchases -> open black market -> convert 20 sardines to bp (spent 20, +500 BP, 150->130 Sardines, 0->500 BP) -> buy earninator 2 (spent 20, 130->110, closed 1 BuyCompleteDialog) -> buy cheat options (spent 75, 110->35, closed 2 queued BuyCompleteDialogs) -> leave black market -> open bp shop -> upgrade boost income 2 (spent 300 BP from converted BP; level 0->2/3, BP 200 left) -> leave bonus shop. All OK.
  - `maxbonus-pack-2`: START -> GetInline (150 Sardines) -> leave purchases -> open black market -> open pack 2 (spent 30, 150->120, 1 pack 5 cards, cards=bp5,propellerBoost,slickSpray,steamBoost,consumable3) -> open pack 1 repeat 1 (slot 1, opened 2 packs, counts=5,5, spent 60, 120->60, used Buy Another Pack once and Done; cards packs=[bp4,catapult,potatoStage,consumable4,dubstepDrive] [bp4,consumable3,balloonBoost,rcCopter,bazooka], 86 driver frames) -> leave black market (shop). All OK.
  - `maxbonus-buy-1`: buy booster pack entered BoosterPackScreen (62f); open pack 1 repeat 1 opened 2 packs/5 cards each, spent 60 (86f). Fixed consumable count bug then verified in maxbonus-buy-2.
  - `maxbonus-bp-1`: buy bonus points spent 4 Sardines -> +100 BP (150->146); convert 20 sardines to bp spent 20 -> +500 BP (146->126; BP 100->600).
  - `maxbonus-codeerr-1`: first GetInline 0->150 OK; second GetInline failed cleanly with "Oops!: You've already used this code."; no hang.
  - `maxbonus-midstart-1`: first GetInline 0->150; SAVE & EXIT -> menu; mid-plan START 200k 1 fast -> fresh stock reset again; second GetInline 0->150 OK (proves fresh file reset and one-time code reset at mid-plan START).
  - `maxbonus-dbg-5`: getinline with preset on under headless Edge showed timing entries START 32f/frames, open black market 6f, open my purchases 3f, enter code 8f; no page exceptions.
- Residual notes: a couple of headless/open-window runs on the slow test VM had wall-clock stretches of ~20 s for UI lines while driver frame counts stayed deterministic (e.g., convert 10f when already scrolled vs 63f when scrolling down from top). Native HTTP dispatch branch was added mirroring TAS_shopInput but was not runtime-tested here to avoid touching the user's live native Steam session; browser SWF ExternalInterface path was exercised. Open-item dialogs for Extra items/Extended upgrades/Time warp/Autopilot/Bundle share the verified AbstractBuyDialog OK/close path but were not individually purchased in tests because the 150-Sardine fresh test budget only covered booster/repeat packs, cheat options and consumables; sold-out/affordability guards are pre-checked before clicking.


## START-line Force RNG / obstacle RNG / DIY options (2026-12-20, verified)

- Integrated the Day Planner RNG checkboxes into the planner `START` command so a copied plan is self-contained and does not require ticking Force RNG / Realistic obstacle RNG in the program first. `parseStartLine` now accepts `forceRng` (aliases force-rng/rngforce/rng=force/`force rng`; optional on/off), `cleanPath` (aliases clean-path/obstacleRng/obstacle-rng/obstaclesRng/rngClean/`clean path`/`obstacle rng`/`rng clean`/`clean`; optional day spec via `=`/`:` or next token, bare = all days, `off` disables), and `diyFullPower` (aliases diy/diyFull/diyPower/rngDiy/`diy full power`; same spec/off). Specs reuse `parseCleanDaySpec` (`all`/`*`/`every`/`any`, `1`, `1-5`, `2,4,6`, `1-3,5,7-9`). Explicit `forceRng=off` combined with enabled obstacle/DIY RNG is rejected as a conflict. Also fixed START mode/height ordering so a non-story mode token is not overwritten by a later story height token.
- Per-save behavior: `applyStartRngOptions` sets the actual `#forceRng`, `#cleanPathEnabled`/`#cleanPathDay`, `#diyFullPowerEnabled`/`#diyFullPowerDay` UI controls for that START/save (visible UI matches the save and existing END/DAY pre-arm/arm/cleanup code sees normal UI config). Enabled cleanPath/diy automatically checks Force RNG when `forceRng` is not explicitly specified (`forceRng=on (auto)` in summaries) and otherwise reports the explicit value. The leading START (`plannerRun`), mid-plan START (`runPlannerLines` branch after `plannerResetForNewStart`), and Attempt Batch each apply their own START tokens; `restoreAutoStartRngOptions` at plannerRun/Attempt Batch start and unspecified options on a later mid-plan START restore the user's previous manual checkbox/day values (manual edits made in the meantime are respected; START lines without RNG tokens leave manual state untouched; auto state is kept in closure `startRngAutoState` and exposed read-only through `window.tas.getStartRngOptions()`).
- Failure handling: parse errors/conflicts fail before deleting the save slot or starting the menu macro. Leading START sets `window.__tasPlannerError` and `window.__tasPlannerLog=[{line,ok:false,msg:"START: ..."}]` (running/armed false); mid-plan START fails its planner line; Attempt Batch fails up front with `Attempt batch failed: START: ...`. START status lines (leading launch/bridge/armed/game-detected, mid-plan preparation/result) append ` | RNG options: ...` when options are present.
- UI/API/autocomplete/docs: `web/index.html` title tooltips for Force RNG / Realistic obstacle RNG / The DIY full power checkboxes and the planner format hint document the START tokens; `startTerms` autocomplete adds forceRng/forceRng=on/off/force-rng/cleanPath/cleanPath=all/off/clean-path/obstacleRng/obstacleRng=all/obstacle-rng/diyFullPower/diyFullPower=all/diy; `window.tas` exports `parseStartLine`, `getStartRngOptions`, `applyStartRngOptions`, `restoreAutoStartRngOptions`. No SWF/AS3 change or SWF rebuild needed.
- Verification (Microsoft Edge open window + local server.js, fresh browser profile, built SWF, RNG checkboxes initially unchecked, no page console exceptions):
  - `rng-start-5` parser matrix (14 forms): no-option START -> undefined options/no summary; `forceRng cleanPath=1-5` -> forceRng true + cleanPath raw 1-5; `classic 500k 3 fast obstacleRng=all` -> classic slot3 fast, cleanPath all days, `forceRng=on (auto), cleanPath=all days`; `payload 1m 4 fast clean path all diyFullPower=2,4` -> payload, cleanPath all, diy 2,4, auto Force RNG; `forceRng=off cleanPath=off` -> both off; `forceRng=off cleanPath=all` -> conflict error; `cleanPath=bogus` -> invalid day list error; `cleanPath 1-3,5` -> raw 1-3,5; `cleanPath=off` -> off; `force rng clean path=2` -> force true + clean 2; `cleanPath=all forceRng=on` -> both on; `diy=1-2` -> diy 1-2 auto; `cleanPath=all diy=3` -> both + auto; `rng=force obstacle=clean` -> force true + clean all days.
  - Plan A (`START 200k 1 fast forceRng cleanPath=1-5` + `Launcher buy slingshot`): both checkboxes true, cleanPathDay=1-5, last START options summary `forceRng=on, cleanPath=1-5`, shop line OK. Plan B (`START 200k 1 fast` + shop line): checkboxes restored false/false, cleanPathDay restored 1, auto null, START summary empty.
  - Plan C (`START 200k 1 fast obstacleRng=all` + `Launcher buy slingshot` + `END` + `DAY slingshot click hold=70 abort=25` + `Launcher upgrade 1`): Force RNG auto-checked true, cleanPath checked day=all, last summary `forceRng=on (auto), cleanPath=all days`; END OK; DAY OK status included `cleanPath=1`; clean-path history recorded day 1 source=ui-day targetLabel="all days" spawns=1 rejected=0 draws=1 prob≈0.8508; following shop line `Launcher upgrade 1` OK (cash $233).
  - Plan D (`START 200k 1 fast cleanPath=bogus` + shop line): plannerRun restored previous auto state at start (checkboxes false/false/day1, auto null) then failed before starting a save with `START: cleanPath invalid day list "bogus": ...`; log entry ok=false, no slot/menu work.
  - `rng-start-7` mid-plan checks: Plan E `START 200k 1 fast forceRng cleanPath=1-5` / `Launcher buy slingshot` / `save exit` / `start 200k 1 fast cleanPath=2-4` / `Launcher buy slingshot` -> mid-plan START status `START OK: 200k slot1 fast (game started) | RNG options: forceRng=on (auto), cleanPath=2-4`; final checkboxes true/day 2-4, auto Force RNG true, last source mid-start. Plan F same with mid-plan `start 200k 1 fast` (no RNG tokens) -> status without RNG suffix, checkboxes restored false/false/day1, auto null, last summary empty.


## Steam launcher Max bonus preset option (2026-12-20, verified)

- Request: the option to use the max bonus preset should be placed inside the launcher for the Steam version of the program (not only as a control-panel checkbox).
- Implemented in `launcher/Ltf3TasSteamLauncher.cs` + rebuilt `launcher/LTF3TASSteam.exe` (34,816 bytes, up from 33,792; `launcher\build-steam-launcher.ps1` exit 0):
  - GUI `LauncherForm` adds checkbox `chkMaxBonusPreset` directly below Original balance: "Max bonus preset (fresh stock profile: every START resets stock; disables TAS unlock/lock, bonus-shop/over-level and forced-card edits)", default unchecked. Form height 590 -> 622; description/note/status/buttons shifted down; Launch passes `chkMaxBonusPreset.Checked` into `Program.RunLaunch(prof, power, port, originalBalance, maxBonusPreset, openUi, steamDirOverride)`.
  - `RunLaunch` appends `&preset=maxbonus` (checked) or `&preset=off` (unchecked) to the control-panel URL, logs `maxBonusPreset=...`, and `last-session.txt` records `originalBalance=true|false` and `maxBonusPreset=true|false` (plus full URL).
  - CLI accepts `--max-bonus` / `--maxbonus` / `--max-bonus-preset` and `--preset=maxbonus|off` (aliases on/true/1/false/0/none/custom/stock); invalid `--preset` logs "Bad --preset: ..." and exits 2; default is off.
- Implemented in `web/tas.js` + `web/index.html` (cache query `beta20261220p47` -> `beta20261220p48`; no SWF change):
  - `parsePlannerPresetUrlOverride()` / `initPlannerPresetUi()` read URL `preset` (also `maxbonus`, `maxBonus`, `maxBonusPreset`) before localStorage `ltf3_tas_preset_v1`. Truthy values (`maxbonus`, `max-bonus`, `max_bonus`, `bonus`, `max`, `on`, `true`, `1`, `yes`, `enabled`) check `#presetMaxBonus`, disable TAS profile shortcuts/pack force controls, write `maxbonus` to localStorage; falsy values (`off`, `false`, `0`, `no`, `none`, `disabled`, `stock`, `custom`) uncheck it, enable controls, clear storage. No URL param falls back to stored localStorage as before.
  - Status appends `[launcher/URL]` when set from URL. Diagnostics: `window.__tasPlannerPresetInit = {fromUrl,source,urlKey,urlRaw,active}` and `window.tas.getMaxBonusPresetState() = {active, checkbox, storage, init}`. `#presetMaxBonus` tooltip documents the Steam launcher checkbox/CLI/URL.
- Verification:
  - **Launcher build/GUI**: `build-steam-launcher.ps1` built 34,816 bytes. STA reflection of `LTF3TASSteamLauncher.LauncherForm` from the new exe: form 840x622, 2 checkboxes, `chkMaxBonusPreset` found (text as above, default Checked=false, bounds 164,196 660x24), Original balance at 164,170, status top 446, Launch top 542 (no overlap).
  - **Launcher CLI** (temp dummy HTTP health server + fake Steam dir with `ruffle\ruffle_desktop.exe` copied from `where.exe` and empty `NativeNape.dll`; no real Steam game run): `--profile=vulkan --no-ui --max-bonus` -> stdout URL `...&gfx=steam_vulkan&preset=maxbonus`, last-session `maxBonusPreset=true` and matching URL; `--preset=off` -> `...&preset=off`, `maxBonusPreset=false`; `--preset=maxbonus` -> `preset=maxbonus`, true; no flag -> `preset=off`, false; `--preset=bogus` -> exit 2. Test artifacts cleaned (test node server on port 8892 killed, its start-server/server log and generated launch scripts removed, backed-up last-session restored). Note the test's fake launch redirected/truncated `SteamNative\Logs\native-vulkan.log` while it was busy; restore attempt hit EBUSY (diagnostic log only, no functional effect).
  - **Control-panel URL test** (Microsoft Edge headless, `?autoload=0`, fresh profile): `?preset=maxbonus` -> checkbox true, unlockAllItems/packForceEnabled disabled, storage=maxbonus, status "Max bonus preset ON [launcher/URL]: ...", init {fromUrl:true, source:url, urlKey:preset, urlRaw:maxbonus, active:true}; `?preset=off` -> checkbox false, controls enabled, storage='', status "Preset off [launcher/URL]: ...", init {fromUrl:true, source:url, urlRaw:off, active:false}; no param after off -> checkbox false/source default; localStorage maxbonus + no param -> checkbox true/source localStorage; `?maxbonus=1` -> checkbox true/fromUrl true/urlKey maxbonus/urlRaw 1; `?preset=false` -> checkbox false/storage ''. No exceptions.
  - `node --check web/tas.js` passes. No SWF rebuild needed.
- Running old launcher: PID 17004 (started 2:37:33 PM) was still running the old `LTF3TASSteam.exe`; it was left alive. The locked old exe was moved to `%TEMP%\opencode\LTF3TASSteam-old-17004.exe` so the rebuilt exe could be written to `launcher\LTF3TASSteam.exe`. Close and reopen the launcher window to see/use the new Max bonus preset checkbox.


## Max bonus preset allows stock-valid Pack Planner forcing (2026-12-20, verified)

- Request: `open pack` wouldn't allow forcing results when the Max bonus preset was selected; Pack Planner should still only allow valid pack card combinations, but forcing must work in Max bonus when the forced cards are a valid sequence that can happen in-game.
- Implementation (web/tas.js, web/index.html, launcher label; no SWF/AS3 change):
  - Removed preset pack-force blocking: `syncPlannerPresetControlLocks` no longer disables `packForceEnabled/packForcePack/packForceCount/btnPackForceApply/btnPackForceClear`; `initPlannerPresetUi` / `setPlannerPresetMaxBonus` no longer set `packForceState.enabled=false` or send `TAS_pack force 0;1;5;`; `Add Pack Line` now emits `forceEnabled:true` with the forced cards under the preset.
  - `resetStockProfileForMaxBonus` still invalidates `lastPackForceSpecSent` (because SWF `TAS_profile stockfresh` clears `CardOdds` force config) but no longer sends a force-clear command; `applyProfileSetup`'s preset branch re-applies `applyPackForceToSwf({silent:true})` when `!skipPackForce`, so enabled global force config is restored after the fresh reset.
  - New `applyMaxBonusFreshPackView()` sets the preset's initial Pack Planner validation view to a fresh stock profile (all 30 item-card items + 6 omega fragments unowned); `restoreCustomUnlockViewAfterPreset()` reloads saved custom-unlock settings when the preset is toggled off. It is called at preset init (including launcher URL `preset=maxbonus`) and on preset toggle-on, so pre-START odds/validation match the fresh save.
  - Preset-mode live ownership sync: `plannerResetForNewStart` syncs the unlock table even when `afterOpenPack` for mid-plan START; `runPackOpenCommand` syncs from the game before validating a forced pack when preset active (and existing post-pack sync updates for later packs in the sequence); `runBlackMarketPackCommand` syncs before validating global `packForceState` under the preset.
  - Validation strictness unchanged: `validatePackForceFormation` / SWF `CardOdds.tasApplyForcedCards` still reject duplicate item/omega cards, already-owned item/omega cards, too many item/omega/consumable/RP cards, and infeasible category counts (e.g., fresh 30 unowned items -> max 4 item cards in a 5-card pack). Invalid forced formations fail before opening with `Pack Planner forced formation rejected: <reason>`.
  - Status strings/tooltips updated: preset ON says TAS unlock/lock and bonus-shop/over-level edits disabled, Pack Planner card forcing remains enabled for stock-valid formations; index `#packForceEnabled` tooltip notes preset support; cache query `beta20261220p49`. Steam launcher checkbox label updated to `Max bonus preset (fresh stock profile; disables TAS unlock/lock & bonus-shop/over-level edits; stock-valid pack forcing allowed)`; `launcher\LTF3TASSteam.exe` rebuilt (34,816 bytes; running old PID 26508 exe moved to `%TEMP%\opencode\LTF3TASSteam-old-26508.exe`; reopen launcher window for updated label).
- Verification (`maxbonus-packforce-2`, Microsoft Edge open window + local server.js + built SWF, fresh profile URL `?autoload=1&preset=maxbonus`, no console exceptions):
  - Initial: preset active from URL; all Pack Planner controls enabled (`disabled:false`); fresh validation view `unownedItems=30`, `unownedOmegas=6`; valid forced `[elFuego,hedgehog,rocketeer,bp1,consumable1]` -> `ok:true, forcedCount:5, counts:{i:3,b:1,c:1}, minItem:3,maxItem:4,maxOmega:2`; duplicate `elFuego` -> `Duplicate item card in one pack...`; 5 forced item cards -> `Too many item cards forced (5) for 5-card pack; base game max is 4 with 30 unowned item(s)`.
  - UI setup: clicking `packForceEnabled` and setting slot selects produced cfg `{enabled:true,pack:1,count:5,forced:[elFuego,hedgehog,rocketeer,bp1,consumable1]}`; `Add Pack Line` appended `open pack 1 {"forceEnabled":true,"forcePack":1,"cardCount":5,"forcedCards":["elFuego","hedgehog","rocketeer","bp1","consumable1"]}`; status `Formation OK: base game can produce this`.
  - Plan `START 200k 1 fast` / `open black market` / `open my purchases` / `enter code: GetInline` / `leave my purchases` / `open black market` / `open pack 1`: 6/6 lines OK; GetInline `Sardines 0 -> 150`; open pack status `OPEN PACK (black market) OK: slot 1 | opened 1 pack(s) | counts=5 | cards=elFuego,hedgehog,rocketeer,bp1,consumable1 | forceApplied=1 | spent 30 Sardines (Sardines 150 -> 120) | 41f` — exact forced sequence applied under Max bonus preset.
  - After that pack: validation rejects `elFuego` as already owned, accepts next-unowned `[superman,volcano,thunderbird,bp1,consumable1]` (`unownedItems:27`), rejects duplicate `superman`, rejects 5 item cards (`max is 4 with 27 unowned`). With an invalid duplicate force state, no-START black market `open pack 1` failed before opening (`Pack Planner forced formation rejected: Duplicate item card in one pack: superman ...`); with valid `[superman,volcano,thunderbird,bp1,consumable1]`, `open pack 1` succeeded with exact cards `superman,volcano,thunderbird,bp1,consumable1`, `forceApplied=1`, Sardines `120 -> 90`, preset still active.
  - `node --check web/tas.js` passes.


## Max bonus once-on-load + settings export/import, launcher auto-run, flexible title/Extras/My Purchases routes (2026-12-20, verified; cache p50)

- Request: (1) Max bonus preset should reset to a fresh stock profile once on game load and persist progress across runs (not reset on every START); (2) Steam launcher Max bonus should provide settings/planner import spaces, the program should offer an Export Settings option, auto-apply imported settings and auto-run the imported planner instantly on game load, skipping the beginning cutscene and using fast settings; (3) `enter code` should also use the title screen's Enter Code button, `open my purchases` should also reach My Purchases via the title-screen Extras tab, and `open black market` should also reach Black Market via the title-screen shady penguin when actually visible and via My Purchases.
- Implementation:
  - Max bonus preset (web/tas.js): added `ensureMaxBonusFreshProfileForLoad()` (`maxBonusLoadFreshDone`/`maxBonusLoadFreshPromise`), invoked from `applyProfileSetup` (bridge connect), `setPlannerPresetMaxBonus(true)` while connected, and auto-run; removed per-START `resetStockProfileForMaxBonus()` calls (leading START and `plannerResetForNewStart` now only clear the target new-game save slot). Flags clear on `loadSwf` and toggling preset on. `getMaxBonusPresetState()` adds `loadResetDone`, `loadResetError`, `loadReset`; status/tooltips say once-on-load + persistent progress. `resetStockProfileForMaxBonus` still invalidates `lastPackForceSpecSent` and re-applies stock-valid Pack Planner force after the one-time reset.
  - Settings export/import + auto-run (web/tas.js, web/index.html, server.js): added `collectTasSettings` (`schema ltf3-tas-settings` v1: program checkboxes/values, customUnlocks, overlevelSettings, packForce, scrollOverrides, planner text), `applyTasSettingsPayload`, `exportTasSettingsFile` (downloads `ltf3-tas-settings.json`), `importTasSettingsFromFile`, `waitForBridgeForAutoRun`, `runAutoRunFromConfig`, `runAutoRunFromLauncher`, `window.tas` exports; `#btnExportSettings`/`#btnImportSettings`/hidden `#settingsFile` wiring. `runAutoRunFromConfig` applies imported settings preserving the launcher preset, forces `fastSettings`/`autoSkipCutscenes`/`predictiveSkip` true, waits for bridge, runs one-time preset reset + `applyProfileSetup`, calls `applyFastSettings(true)`, re-applies Pack Planner force, sets planner text (separate planner overrides settings planner) and calls `plannerRun({autoRun:true})`. Native URL `autorun=1` triggers `runAutoRunFromLauncher()`; `server.js` adds `GET /api/native/autorun?cid=<cid>` reading `Run/autorun-<cid>.json/.settings/.planner` (missing/unknown cid errors). Cache query bumped `beta20261220p49` -> `beta20261220p50`.
  - Launcher (launcher/Ltf3TasSteamLauncher.cs): added `grpAutoRun` import groupbox (Settings JSON / Planner file textboxes + Browse buttons + note; enabled only when Max bonus checked), file reading/validation ("Import failed: ..."), passing settings/planner text/paths to `RunLaunch`; `RunLaunch` writes `autorun-<safeCid>.json/.settings/.planner` under `Run`, appends `&autorun=1` to the control-panel URL, logs and records `autoRun`/`autoSettings`/`autoPlanner`/`autoRunMeta`/`settingsFile`/`plannerFile` in `last-session.txt`; CLI adds `--settings-file`/`--settings` and `--planner-file`/`--planner` (missing/empty files exit 2); Max bonus checkbox text now "fresh stock profile once on load; progress persists across STARTs/runs; stock-valid pack forcing allowed"; form height 776. Rebuilt `launcher\LTF3TASSteam.exe` 41,472 bytes (old running launcher PID 28868 exe moved to `%TEMP%\opencode\LTF3TASSteam-old-28868.exe`, window left alive).
  - SWF menu routing (tools/keyboard-menus/src/gui/MainMenu.as, rebuilt via tools/build-tas-beta.ps1): extended `tasUiFindLoaded` to scan `Main.mainLayer` direct children; added `tasUiFindTitleMenu`/`tasUiFindExtrasMenu`/`tasUiTitleShadyPenguin`/`tasUiClickDirect`; `tasUiStateString` adds `titleMenu`, `extrasMenu`, `shadyPenguin`; rewrote `tasUiTickOpenBm` (shop monitor -> My Purchases GoToShop -> title shady penguin only when visible -> title Extras -> Extras purchase/rewards -> My Purchases -> GoToShop -> Extras direct) and `tasUiTickOpenPurchases` (Black Market My Purchases -> title Extras -> Extras purchase/rewards -> Extras direct); `tasUiTickEnterCode` sources `purchases`, `extras`, `title` (title `btnBlackMarket`) and status includes `from`/`codeSource`. Extras purchase/rewards buttons use `tasUiClickDirect` because they are plain MouseEvent.CLICK buttons (not MouseBounce2). Rebuilt `swf/LtF3_tas_beta.swf` 59,784,199 bytes (SHA256 EB8CBA961AE4C210B95A2193832B95CBE65B6A2D3E0A79AA0E812680FBA02D26).
- Verification:
  - `newfeatures-2` (Microsoft Edge open window + server.js + built SWF, fresh profile `?autoload=1&preset=maxbonus`): load reset completed on connect before any START (`loadResetDone=true`, `fresh=1`, 0 BP/Sardines/unlock keys, stockfresh raw ok); title `enter code: GetInline` OK from=title Sardines 0->150; `open my purchases` OK from=title-extras -> leave -> menu; `open black market` OK from=title-extras -> leave -> menu; plan `START 200k 1 fast` / open black market / open my purchases / codes BirdIsTheWord + WhoSaysWeCantFly + IBelieveICanFly (BP 0->250->500->750) / leave purchases / open bp shop / upgrade boost income max (level 3/3, cost 600 BP, BP left 150) / leave bonus shop / save exit: all 10 lines OK; second plan `START 200k 1 fast` / open bp shop / upgrade boost income 1 / leave bonus shop: boost income already 3/3 cost 0, BP 150 persisted, no second reset (`loadResetDone` true, same reset `at`). Settings export/apply roundtrip restored planner text, fast/skip/predictive checkboxes (schema ltf3-tas-settings, 32 program keys).
  - `autorun-2` (server.js with temp LOCALAPPDATA, Edge fresh profile `?autoload=1&preset=maxbonus&bfcid=autotest1`): endpoint checks missing cid -> `{"ok":false,"error":"missing cid"}`, unknown cid -> `{"ok":false,"error":"no auto-run config for cid nope123"}`, valid cid returned plannerText/settingsText (2,753 chars)/settingsFile/plannerFile; UI values mutated false then `runAutoRunFromLauncher()` fetched config, restored settings and forced fast/skip/predictive true (ui `true,true,true,true,true,true,true,true`), kept one-time reset timestamp unchanged (`resetUnchanged.same=true`), cutscene stats seen 2/skipped 2/unskipped 0, planner text from planner file (overriding settings planner), autoRun result `{ok:true,settingsApplied:true,plannerStarted:true,lineCount:3}` with empty error, finished `OPEN BLACK MARKET OK | from=shop-monitor` and `LEAVE BLACK MARKET OK | screen=shop` (START macro ran on the way, status Planner finished). `importTasSettingsFile(File)` restored settings + planner text; Export Settings downloaded `ltf3-tas-settings.json` (2,753 bytes); no console exceptions.
  - `launcher-autorun-test2` (async dummy native health server on 8891 + fake Steam dir with `where.exe` as ruffle_desktop.exe, profile dx12_warp, no real game process): `--max-bonus --settings-file=... --planner-file=...` -> exit 0, URL `&preset=maxbonus&autorun=1`, session autoRun/autoSettings/autoPlanner true, `autoRunMeta` exists, `.settings`/`.planner` contents match source files, meta+session settingsFile/plannerFile match paths; `--preset=maxbonus --settings=...` -> autoPlanner=false, no `.planner`; `--max-bonus --planner=...` -> autoSettings=false, no `.settings`; `--max-bonus` alone -> URL has no autorun=1, autoRun=false; `--preset=off` -> preset=off, autoRun=false; missing settings file -> exit 2, stderr "Settings file not found: ...", session unchanged. Test port/artifacts cleaned up, user's pre-existing `last-session.txt` restored (8788 vulkan session).
  - Launcher GUI reflection (STA LoadFrom exe): assembly LTF3TASSteam, form 840x776, client 824x737, checkbox text "Max bonus preset (fresh stock profile once on load; progress persists across STARTs/runs; stock-valid pack forcing allowed)", auto-run groupbox text "Max bonus preset auto-run import (optional: applies imported settings and starts the imported planner on game load)", groupbox Enabled false initially -> true when checkbox checked -> false when unchecked, 7 children (Settings JSON label/textbox/Browse, Planner file label/textbox/Browse, note), no out-of-bounds controls, exe 41,472 bytes.
  - Shady penguin route: tested with a temporary test-only SWF build (`btnBlackMarketPopup.visible = true` in MainMenu.as; source immediately reverted and final production SWF restored from backup with SHA256 EB8CBA96... matching): fresh Edge profile title state `titleMenu=1, shadyPenguin=1`; plan `open black market` -> `OPEN BLACK MARKET OK | from=title-shady-penguin | screen=blackmarket`, `leave black market` -> menu; plan `open my purchases` -> `from=title-extras | screen=purchases`, `open black market` -> `from=my-purchases | screen=blackmarket`, `leave black market` -> menu; `enter code: GetInline` -> `from=title | screen=menu`.
  - `node --check web/tas.js` and `node --check server.js` pass. No commits made; all changes remain uncommitted in the shared working tree.


## Advertised shop-monitor offer popups: reject fast, or force ad + buy via popup with Force RNG + next-line buy (2026-12-20, verified; cache p51)

- Request: the shop monitor (bottom right of the shop, Black Market screen) sometimes advertises a specific Black Market item; clicking it in an attempt to reach the Black Market shows a purchase popup for the advertised item. `open black market` should reject that offer as fast as possible, unless the command right after `open black market` is `buy <item>` for an item that can be advertised, in which case, if Force RNG is checked, it should force the advertisement to be the desired item and buy it as fast as possible using the popup menu.
- Implementation:
  - SWF `tools/keyboard-menus/src/gui/MainMenu.as` (imports `src.shop.BlackMarketAds`): new `tasUiFindSaleAd(adId)` searches `BlackMarketAds.forSale()` and `tasUiAdOfferDialogClass(adId)` maps ad ids to expected popup classes (`items`->BuyItemsDialog, `upgrades`->BuyUpgradesDialog, `cheats`/`autopilot`->BuyCheatsDialog, `time-warp`->BuyTimeDialog, `bundle`->BuyBundleDialog, `pack`/`power-pack`->BuyBoosterDialog, `power1`-`power4`->PowerBuyDialog, `booster`->BuyBoosterDialog, `bonus-points`->BuyBpDialog). `tasUiStateString()` now exposes `monitorAd=<current ShopHintScreen.ad.id>`.
  - `open black market` (`tasUiTickOpenBm`): on the shop screen records the current ad id; if `_tasUiSeqFields.buyAd` is non-empty and the matching ad exists in `forSale()` (not sold out/not offered), calls `se.hintScreen.showAd(saleAd)` to force the monitor ad to the desired item, then clicks the real monitor fpBar (`tasUiPressBounce`). After PaidShop loads: non-forced path immediately checks for an existing `AbstractBuyDialog` on the same tick and presses its real Cancel button (or clean_offer/quiet fallback), rejecting the advertised-item popup as soon as it exists and finishing with `ad`, `offerRejected=1`, `rejectedOffer`, `closedOffer` fields (trace `monitor click@0;offer reject click@1`). Forced path (`wait_offer`) waits for the popup, verifies its class matches the forced ad, and finishes while leaving the popup OPEN with `offerOpen=1`, `forcedAd`, `popup`, `from=shop-monitor`, `screen=blackmarket`.
  - `buy` (`tasUiTickBuy`): accepts spec fields `offer=1;offerAd=<adId>`. In offer mode it requires an already-open popup, validates its class against `offerAd`, skips scroll/tile click (`wait_dialog` adopts the existing dialog, sets BP/Power slider values as usual), then uses existing dialog_ready/OK/dialog_close/post_dialogs/booster screen flow. Results report `via=ad-popup` for offer mode or `via=tile` otherwise. Normal buy with a pre-open popup and no offer flag still errors "A black market purchase dialog is already open"; offer mode with no popup errors "Advertised offer popup is not open ...".
  - JS `web/tas.js`: `BLACK_MARKET_ITEMS` entries gain `ad` (booster, power-pack, items, upgrades, cheats, time-warp, autopilot, bundle, power1-4, bonus-points); parsed buy commands carry `ad`. `runExtendedUiCommand(cmd, ctx)` takes context: openbm appends `;buyAd=<ad>` when `ctx.forceBuyAd` is set and formats status for forced popup (`(forced monitor ad <ad> -> popup <class> ready; next buy uses the popup menu)`), rejected popup (`(rejected advertised-item popup <class> for ad <ad>)`), or legacy closedOffer; buy appends `;offer=1;offerAd=<ad>` when `ctx.offerPopup` and appends `| via=<via>` to status. `runPlannerLines` declares `popupOfferPending`; for an openbm line it peeks at the immediately next planner line, and if that line parses as `buy` with an `ad` and `rngForceEnabled()` (Force RNG checkbox or START forceRng token) sets `forceBuyAd`; after openbm success with `offerOpen=1` it records `{index:i+1, key, ad}`; the next buy consumes it (passes `offerPopup`/`offerAd`) and all other commands clear it. With Force RNG unchecked no `buyAd` is sent: openbm rejects the current ad popup and the following buy uses normal tile flow.
  - `web/index.html` cache query bumped `beta20261220p50` -> `beta20261220p51`. Rebuilt `swf/LtF3_tas_beta.swf`: 59,787,458 bytes, SHA256 `D04EE24ADCEFD42A4D29CB7E7B853CE19D206B50B8F07F17FBE9241024B8F21F`. Launcher unchanged (41,472 bytes). Docs updated: `COMMANDS.txt` (open black market, buy, latest update section), `README.md`, `STATUS.md`, `TECHNICAL.txt`.
- Verification (`adbm-3`, Microsoft Edge open window + server.js + built SWF, fresh profile `?autoload=1`, built SWF; title `enter code: GetInline` OK Sardines 0->150, `START 200k 1 fast` -> shop):
  - Reject specific ad with no next buy line and Force RNG unchecked (current ad `power2`): `open black market` OK `(rejected advertised-item popup PowerBuyDialog for ad power2) | from=shop-monitor | screen=blackmarket`; trace `monitor click@0;offer reject click@1`; uiAfter screen=blackmarket blackMarket=1 dialog="".
  - Reject with Force RNG checked but next line `leave black market` (current ad `booster`): `open black market` OK rejected `BuyBoosterDialog` for ad `booster`; `leave black market` OK screen=shop.
  - Force RNG unchecked + next line `buy bonus points` (current ad `power3`): openbm OK rejected `PowerBuyDialog` for ad `power3`; buy OK `spent 4 Sardines (Sardines 150 -> 146) -> +100 BP (BP 30000 -> 30100) | via=tile | screen=blackmarket`; trace `wheel down@3;wheel down@4;tile click@12;OK click@15` (normal tile path, no forcing).
  - Force RNG checked + next line `buy bonus points`: openbm OK `(forced monitor ad bonus-points -> popup BuyBpDialog ready; next buy uses the popup menu) | from=shop-monitor | screen=blackmarket`; buy OK `spent 4 Sardines (Sardines 146 -> 142) -> +100 BP (BP 30100 -> 30200) | via=ad-popup | screen=blackmarket`; leave black market OK screen=shop.
  - Force RNG checked + next line `buy earninator 2`: openbm OK forced monitor ad `power1` -> popup `PowerBuyDialog` ready; buy OK `spent 20 Sardines (Sardines 142 -> 122) | closed 1 purchase dialog(s) | via=ad-popup | screen=blackmarket`; leave black market OK screen=shop.
  - Force RNG checked + next line `buy booster pack`: openbm OK forced monitor ad `booster` -> popup `BuyBoosterDialog` ready; buy OK entered Booster Pack screen `via=ad-popup` (trace `OK click@3`); uiAfter screen=boosterpack dialog="".
  - `node --check web/tas.js` and `node --check server.js` pass; no console exceptions. All changes remain uncommitted.


## Max bonus preset properly resets the first-time purchase bonus / PaidShop tutorial gift (2026-12-20, verified; cache p52)

- Request: make sure the Max bonus preset properly resets the first-time purchase bonus in the game.
- Implementation:
  - SWF `tools/keyboard-menus/src/gui/MainMenu.as` (`TAS_profile stockfresh`): after `ProfileState.loadDebugInstance()` explicitly resets `receivedTutorialGift.value=false`, `tutorialItemPicked=0`, `gotFreeConsumables.value=false`, all 13 tutorial boolean fields false (`tutorialBuyLauncher`, `tutorialBuyUpgrade`, `tutorialStages`, `tutorialBoosts`, `tutorialBodies`, `tutorialBonusShop`, `tutorialCustomization`, `tutorialHUD`, `tutorialMusic`, `tutorialClassicHud`, `tutorialSandbox`, `tutorialPowers`, `tutorialPowers2`), sets `PaidShopTutorial.skippedForNow=false`, and sets `consumablesEnabled=true` on the fresh offline TAS profile so the first-time bonus tutorial is available (normal TAS profile enables consumables on first shop visit; offline TAS hosts never have Steam login for the stock day-9 unlock). stockfresh result adds fields `receivedTutorialGift`, `tutorialItemPicked`, `gotFreeConsumables`, `tutorialPowers`, `tutorialPowers2`, `consumablesEnabled`, `paidTutorialSkipped` (captured in `loadReset.fields`). New diagnostic `TAS_profile` action `tutorialstate` (aliases `firstpurchase`, `giftstate`) returns all tutorial/gift fields, `tutorialBox=<current StoryProgressScreen TutorialBox frame label or empty>`, and `paidTutorialSkipped`.
  - New SWF source overrides copied from stock decompiled source + minimal TAS-offline changes: `tools/keyboard-menus/src/shop/ShopEngine.as` removes `&& KongregateStuff.isLoggedIntoSteam` from the `totalDays >= 9` consumablesEnabled unlock; `tools/keyboard-menus/src/gui/progress/StoryProgressScreen.as` shows the first-time `"consumable"` TutorialBox whenever `receivedTutorialGift==false && tutorialPowers==false && consumablesEnabled` (not gated by isLoggedIntoSteam) while keeping the `"consumable2"` prompt online-only (`loggedIn && !tutorialPowers2 && consumablesEnabled && !FreshStart.isOn`), so the offline first-time purchase bonus tutorial is offered again without nagging after the gift is claimed. Offline BtnScreen tutorial gating remains unenforced, so the tutorial box is non-blocking (Enter takeoff still proceeds). Rebuilt `swf/LtF3_tas_beta.swf`: 59,792,870 bytes, SHA256 `6300793281BBCC9AB396111B192B2FC2D2D4C9CB99FEA065AC5B00D671B15352`.
  - JS `web/tas.js`: `ensureMaxBonusFreshProfileForLoad` retries `resetStockProfileForMaxBonus` up to 12 times while connected (120ms + attempt*80ms backoff) when the bridge returns empty during SWF boot, and clears `window.__tasMaxBonusLoadResetError` on success so `getMaxBonusPresetState().loadResetError` is empty after a retried success. Preset status strings mention first-time purchase bonus/tutorial gift reset. `web/index.html` #presetMaxBonus title mentions the reset; cache query bumped `beta20261220p51` -> `beta20261220p52`. Docs updated: `COMMANDS.txt` latest update section, `README.md`, `STATUS.md`, `TECHNICAL.txt`.
- Verification (Edge open window + server.js + rebuilt SWF, fresh browser profiles):
  - `tutorial-debug` (fresh `?autoload=1&preset=maxbonus`): before the one-time reset, `tutorialstate` showed patched values `receivedTutorialGift=1`, `tutorialItemPicked=1`, `tutorialPowers=1`, `tutorialPowers2=1`, `consumablesEnabled=0`; after `loadResetDone=true`, `tutorialstate` reported `receivedTutorialGift=0`, `tutorialItemPicked=0`, `gotFreeConsumables=0`, `consumablesEnabled=1`, `tutorialPowers=0`, `tutorialPowers2=0`, all other tutorial flags `0`, `tutorialBox=`, `paidTutorialSkipped=0`; `loadResetError=""`; `loadReset.fields` includes `receivedTutorialGift=0`, `tutorialItemPicked=0`, `gotFreeConsumables=0`, `tutorialPowers=0`, `tutorialPowers2=0`, `consumablesEnabled=1`, `paidTutorialSkipped=0`.
  - `tutorial-2` normal page (`?autoload=1&preset=off`): `tutorialstate` reported the normal completed TAS state `receivedTutorialGift=1`, `tutorialItemPicked=1`, `consumablesEnabled=0`, all tutorial flags `1`, `tutorialBox=`, `paidTutorialSkipped=0` (sanity check).
  - `tutorial-box-test`: fresh maxbonus `START 200k 1 fast` -> shop (tutorialstate `consumablesEnabled=1`, `tutorialBuyLauncher=1`, `receivedTutorialGift=0`); pressing Enter to open the story progress screen reported `screen=progress` and `tutorialstate` `tutorialBox=consumable`, confirming the first-time purchase bonus tutorial prompt is offered again after the reset.
  - `tutorial2day-1`: fresh maxbonus 2-day plan `START 200k 1 fast` / `END` / `DAY emptyLauncher none abort=25` / `END` / `DAY emptyLauncher none abort=25` completed 4/4 logged lines OK (`END OK ... screen=game`, `DAY OK ... abortAfter=25` twice) in ~23s with the tutorial box active and no blocking.
  - `node --check web/tas.js` and `node --check server.js` pass; no console exceptions. All changes remain uncommitted.


## Auto-recognize and finish the first-time purchase bonus tutorial (2026-12-20, verified; cache p55)

- Request: make it so the TAS program can recognize when the tutorial happens and quickly finish it by buying a consumable.
- Implementation:
  - SWF `tools/keyboard-menus/src/gui/MainMenu.as`: new per-frame `tasTutorialAutoTick()` called from `tasShopInputFrameTick()` after `tasUiSeqFrameTick()` (skipped while an explicit `_tasUiSeqActive` or `_tasShopSeqActive` sequence runs). State machine phases `idle` -> `wait_shop` -> `wait_power_dialog` -> `wait_complete_dialog` -> `wait_return` -> `done`/`error`:
    - `idle`: if `receivedTutorialGift` is false and the StoryProgressScreen `TutorialBox` is visible with `currentLabel == "consumable"`, presses its real `btnYes` via `MouseBounce2.pressTarget` (retried each frame until the TutorialBox frame bounce is ready). If `PaidShopTutorial` is already open (manual click), adopts it as `wait_shop`.
    - `wait_shop`: once `PaidShopTutorial` is loaded, presses the first clickable power tile among `btnConsumable1..4` (Earninator chosen, `tutorialAutoChosen=1`).
    - `wait_power_dialog`: finds the `PowerBuyDialog` (`tasUiFindDialogClass("powerbuydialog")`) and presses its real `btnOk`; stock first-free `onOkClick` grants +25 Sardines, +2 chosen consumable, +1 of each other three, sets `tutorialItemPicked` and `receivedTutorialGift=true`, and triggers `PaidShopTutorial.onItemsChange`.
    - `wait_complete_dialog`: finds the `BuyCompleteDialog` and presses its real `btnOk` -> `onOkClick` -> `backToTheGame` sets `receivedTutorialGift=true`, `tutorialPowers=true`, transitions back to the StoryProgressScreen.
    - `wait_return`: waits until `PaidShopTutorial` is gone, `receivedTutorialGift` is true, ProgressScreen is loaded and the consumable tutorial box is gone (+2 settle ticks), then sets `tutorialAutoDone=1`, `tutorialAuto=done`, result and trace. No direct profile mutations; all effects come from stock UI handlers. 900-frame timeout -> phase `error`.
  - State recognition: `tasScreenState()` returns `"tutorial"` while `PaidShopTutorial` is loaded; new `tasTutorialStateSuffix()` fields `tutorialShop`, `tutorialBox`, `tutorialAuto`, `tutorialAutoBusy`, `tutorialAutoDone`, `tutorialGift` are appended to `TAS_shop state` and `TAS_uiInput state`; `tasUiStateString` uses screen `"tutorial"` while tutorial shop is open; `TAS_profile tutorialstate` adds `tutorialShop`, `tutorialAuto`, `tutorialAutoBusy`, `tutorialAutoDone`, `tutorialAutoChosen`, `tutorialAutoResult`, `tutorialAutoTrace`, and `consumableEarninator/Floatifier/Speedifier/Smashifier`. `TAS_profile stockfresh` calls `tasTutAutoReset("")`.
  - Native integration: `tasNativePushEvents` auto-Enter on `scr == "progress"` now waits while `tasTutAutoPending()` (auto busy / tutorial shop / consumable box) instead of pressing Enter for takeoff; `_tasNativeAutoEnter` is retained across `tutorial`/`other` screens during the tutorial transition and fires takeoff Enter once the tutorial returns to progress with no pending tutorial.
  - JS `web/tas.js` `plannerEndCommand`: `readState()` parses `tutorialShop`, `tutorialBox`, `tutorialAuto`, `tutorialAutoBusy`, `tutorialAutoDone`, `tutorialGift`. Browser mode after shop Ready Enter uses `waitScreen(['progress','game','tutorial'])`; if `tutorialPending(state)` (screen tutorial / tutorialShop / tutorialBox=consumable / tutorialAutoBusy), `waitTutorialSettled(20000)` polls `TAS_shop state` every 25ms until the auto finisher returns to a clean progress/game screen, then presses Enter for takeoff; a brief `other` transition gets up to 3s. Native `waitNativeGame` timeout increased 8000->20000ms. Normal profiles (`receivedTutorialGift=true`) still press Enter immediately.
  - Rebuilt `swf/LtF3_tas_beta.swf`: 59,798,043 bytes, SHA256 `BF73BE9C7C3C167C43F3FE5E57C09E2421DE38029883E0FE0F6B73AD347A0B73`. `web/index.html` cache query `beta20261220p54` -> `p55` (tooltip mentions TAS auto-finisher); docs updated (`COMMANDS.txt`, `README.md`, `STATUS.md`, `TECHNICAL.txt`).
- Verification:
  - `tutauto-planner-1` (Edge + server.js + built SWF, fresh `?autoload=1&preset=maxbonus`): plan `START 200k 1 fast` / `END` / `DAY emptyLauncher none abort=25` / `END` / `DAY emptyLauncher none abort=25` -> 4/4 logged lines OK (`END OK ... screen=game`, `DAY OK ... abortAfter=25` twice); observed state trace `screen=tutorial auto=wait_shop`, `auto=wait_complete_dialog gift=1`, `progress auto=wait_return`, `progress auto=done`, `game auto=done`. Final `tutorialstate`: `receivedTutorialGift=1`, `tutorialItemPicked=1`, `consumablesEnabled=1`, `tutorialPowers=1`, `tutorialPowers2=0`, `tutorialBox=`, `tutorialShop=0`, `tutorialAuto=done`, `tutorialAutoBusy=0`, `tutorialAutoDone=1`, `tutorialAutoChosen=1`, `tutorialAutoResult=completed: +25 sardines and first-free consumable bonus`, `tutorialAutoTrace=box-click;tile-click-1;power-ok;complete-ok;done@1`, `consumableEarninator=2`, `consumableFloatifier=1`, `consumableSpeedifier=1`, `consumableSmashifier=1`, `paidTutorialSkipped=0`; UI screen=game, Sardines=25. Second END did not repeat the tutorial.
  - `tutauto-manual-1` (fresh maxbonus, `START 200k 1 fast` -> shop, one trusted CDP Enter press to open the progress screen, no further input): auto finisher recognized the tutorial box, opened PaidShopTutorial, clicked Earninator (tile 1), confirmed PowerBuyDialog and BuyCompleteDialog, and returned to `screen=progress` in ~4.1s. Final state: Sardines=25, `tutorialAuto=done`, `tutorialAutoDone=1`, `receivedTutorialGift=1`, `tutorialItemPicked=1`, `tutorialPowers=1`, `consumableEarninator=2`, `consumableFloatifier=1`, `consumableSpeedifier=1`, `consumableSmashifier=1`, `tutorialBox=`, `tutorialShop=0`, trace `box-click;tile-click-1;power-ok;complete-ok;done@1`.
  - `node --check web/tas.js` passes; no console exceptions. All changes remain uncommitted.


## Planner fast forward / slow motion speed commands (2026-12-20, verified; cache p56)

- Request: add a command to toggle fast forward or slow-mo.
- Implementation (`web/tas.js`): new `parseSpeedPlannerCommand()` and `runSpeedPlannerCommand()` dispatched at the top of the planner line loop (before extended UI commands):
  - Toggle forms (optional `toggle ` prefix): `fast forward`, `fastforward`, `ff`, `turbo`, `fast` (F key: normal <-> x1.45); `slowmo`, `slomo`, `slow motion`, `slow-mo`, `slow` (G key: normal <-> x0.33, and stock behavior switches x1.45 -> x0.33); `normal`, `norm`, `normal speed` (F from fast / G from slow back to x1, already normal no-op OK).
  - Explicit forms: `speed fast|ff|fastforward|turbo|fast forward`, `speed slow|slowmo|slomo|slow motion|slow-mo`, `speed normal|norm|off|reset`; drives live multiplier to target (x1.45 / x0.33 / x1) with up to 4 F/G presses and fails if unreachable.
  - Uses existing `tapGameSpeedKey()` (browser synthetic DOM KeyboardEvents KeyF/70 and KeyG/71; native `nativeTapKey`) so only stock `Input.fastForward`/`Input.slowMotion` -> `Main.toggleTurbo`/`Main.toggleSloMo` run; no direct `_deltaTurboMult` writes.
  - Reads `TAS_uiInput state` for `boughtTimeWarp` and `screen`; requires `boughtTimeWarp=1`, otherwise fails without sending keys (`Fast forward / slow motion requires the Time Warp upgrade from the Black Market (boughtTimeWarp=0; run "buy time warp" first)`). After each key waits up to 1500ms on `swfState.speedMultiplier` and errors if unchanged.
  - Autocomplete directives added: FAST FORWARD, SLOWMO, NORMAL SPEED, SPEED; tokens added.
- `web/index.html`: cache query p55 -> p56; format hint lists the speed commands.
- Verification:
  - `speedcmd-normal-1` (normal profile, Time Warp owned `boughtTimeWarp=1`, fresh Edge + server.js): plan `START 200k 1 fast` + `fast forward` / `fast forward` / `slowmo` / `slowmo` / `slowmo` / `normal speed` / `speed fast` / `speed slow` / `speed normal` -> 9/9 OK with speeds x1.45->x1 (F off), x1->x1.45 (F on), x1.45->x0.33 (G), x0.33->x1 (G off), x1->x0.33 (G on), x0.33->x1 (G), x1->x1.45 (F), x1.45->x0.33 (G), x0.33->x1 (G); final live speed x1, screen=shop, no errors.
  - `speedcmd-maxbonus-1` (fresh `?autoload=1&preset=maxbonus`, Time Warp not owned `boughtTimeWarp=0`): `START 200k 1 fast` / `fast forward` -> clean failure with the Time Warp upgrade message; no key sent; live speed remained x1.
  - `node --check web/tas.js` passes. No SWF rebuild required. All changes remain uncommitted.


## Per-day full-profile save states + rewind, planner REWIND and START FROM HERE (2026-12-20, verified; cache p57)

- Requests: option to auto-create a save state of the game and all current unlocks each day, with rewind to those states; and a planner `start from here` command that plays only the lines after it.
- Implementation:
  - **SWF (`tools/keyboard-menus/src/gui/MainMenu.as`)**: new `TAS_profile("savestate", ...)` handler (`tasDayStateCommand`) with subactions `auto on|off`, `list`/`state`, `capture [day]`, `restore|rewind <day|last>`, `clear`. `tasDayStateTick()` runs first in `tasShopInputFrameTick()` (every browser/native SWF frame). When auto is on and the screen is `shop` on a new day, it serializes the live `ProfileState` with `SaveLoadModule.profileToString()` and stores it under `day<N>` plus metadata (day/cash/Sardines/BP/item+reward key counts/unlocked item count/mode count/upgrades/Time Warp/gamesStarted/slot/mode/time). Full profile capture covers active save + all save slots, item/reward unlock keys, bonus shop items/levels, mode unlocks, premium/Black Market purchases, tutorial flags/gift, medals, stats, customization/rewards and options. A new run (different `totalGamesStarted`/slot/profile id) clears old snapshots; `TAS_profile stockfresh` and `savestate clear` also clear them. Restore (`tasDayStatePerformRestore`) deserializes via `SaveLoadModule.loadProfileFromString`, cleans up TAS day/UI/fast-exit/auto-enter state, applies every public ProfileState field in place via `describeType` (`tasDayStateApplyProfile`) and restores the active GameState via `loadState()` while preserving the snapshot's `tutorialPowers2`, clears `itemsTakenOff`, updates Input controls, calls `ScreenManager.loadShop()`, and trims snapshots later than the restored day. Snapshots are in-memory for the SWF/game session; RNG streams/VM internals are not snapshotted.
  - **JS/UI (`web/tas.js`, `web/index.html`)**: Save States section now has `Auto-save state each day (rewind)` checkbox (persisted in localStorage `ltf3_tas_auto_day_states_v1`, included in Export/Import Settings as `program.autoDayStates`), `dayStateSlot` dropdown with metadata labels, `Rewind to Day State`, `Clear Day States`, and `#dayStateStatus`. `refreshDayStates`/`applyAutoDayStatesSetting` run on bridge connect/applyProfileSetup, after planner finish, and on idle shop screen events; `rewindSelectedDayState` -> `restoreDayState` polls `savestate list` until restoreDone + screen shop + matching currentDay, then syncs the Shop Scroll Table unlocks.
  - **Planner `REWIND` (`web/tas.js`)**: `parseRewindPlannerCommand`/`runRewindPlannerCommand` accept `REWIND <day>`, `REWIND DAY <day>`, `REWIND LAST` (alias `RESTORE`), restore the snapshot, reopen shop, reset sort/input-pack plan to price and continue.
  - **Planner `START FROM HERE`**: `applyStartFromHereMarker` runs before the `firstLine`/`startsWithStart` decision in `plannerRun`, after splitting off comments/empty lines. The first standalone marker (`START FROM HERE`, `START HERE`, `FROM HERE`, `RESUME HERE`, optional trailing comment) drops all lines through the marker; only the suffix runs (if the suffix starts with `START` the normal START macro runs, otherwise lines run against the live state). A marker with no following lines fails cleanly. Also used in `runAttemptBatch` validation and `deleteSaveAndReturnToMenu` START-slot lookup. `window.__tasStartFromHere` records `{used, skipped, markerLine, remainingLines, at}`. Directives/autocomplete and format hint include `START FROM HERE`/`REWIND`.
  - Rebuilt `swf/LtF3_tas_beta.swf`: 59,809,415 bytes, SHA256 `8F8E5FF4CD800A18105F639B803EAB77D0B0D06BCB4B76448A5A6A44B7FC080C`; `web/index.html` cache query `beta20261220p56` -> `p57`; docs updated (`COMMANDS.txt`, `README.md`, `STATUS.md`, `TECHNICAL.txt`).
- Verification (`daystates-3`: Edge + server.js + built SWF, fresh `?autoload=1&preset=maxbonus`, Auto-save checkbox toggled via real change event):
  - Auto-save applied: `list` `auto=1`, localStorage `"1"`; UI status `auto-save ON`.
  - Plan A (`START 200k 1 fast` / `END` / `DAY emptyLauncher none abort=25` / `END` / `DAY emptyLauncher none abort=25`): 4/4 logged lines OK; `list` `days=1,2`; `meta_day1` `cash=10,sardines=0,unlocked=0`; `meta_day2` `cash=10,sardines=25,unlocked=0`.
  - UI **Rewind to Day State** Day 1 clicked while live screen was `game`: status `REWIND OK`; `list` `days=1` (Day 2 discarded), `currentDay=1`, `screen=shop`; `tutorialstate` `receivedTutorialGift=0`, `tutorialPowers=0`, `tutorialPowers2=0`, `consumableEarninator=0` (pre-tutorial Day 1 state restored).
  - Plan B (decoy `START 200k 1 fast` / `END` / `DAY ...` then `START FROM HERE` then `END` / `DAY emptyLauncher none abort=25`): `__tasStartFromHere` `{skipped:4, remainingLines:2}`; only 2 lines executed, 2/2 OK; auto-tutorial finished again from restored Day 1 state (`receivedTutorialGift=1`, Sardines 25); after returning to shop `list` `days=1,2` (fresh Day 2 snapshot timestamp changed), `screen=shop`.
  - Plan C (decoy 3 lines then `START FROM HERE` / `REWIND 1` / `END` / `DAY ...`): `{skipped:4, remainingLines:3}`; 3/3 OK (`REWIND OK` restored Day 1 and cleared later days; END+DAY ran); after return `list` `days=1,2`, `screen=shop`, `receivedTutorialGift=1`, Sardines 25.
  - Direct `TAS_profile savestate restore` Day 2: `restoreDone=1`, `restoreOk=1`, `currentDay=2`, `screen=shop`, `list` `days=1,2`; `tutorialstate` `receivedTutorialGift=1`, `tutorialPowers=1`, `tutorialPowers2=0`, `consumableEarninator=2/Floatifier=1/Speedifier=1/Smashifier=1` (post-tutorial Day 2 state). Restore Day 1: `list` `days=1` (Day 2 trimmed), `currentDay=1`, `screen=shop`, `receivedTutorialGift=0`, `tutorialPowers=0`, all consumables 0.
  - **Clear Day States** button: `list` `days=[]`, `count=0`, `auto=1`, `screen=shop`; current day not immediately re-captured.
  - `START FROM HERE` alone: clean failure `START FROM HERE has no planner lines after it` (1 ERR log line); no console exceptions; `node --check web/tas.js` and `node --check server.js` pass.
  - UI meta labels show e.g. `Day 1 · Story Mode · $10 · 0 sardines · 0 unlocked`. All changes remain uncommitted.
