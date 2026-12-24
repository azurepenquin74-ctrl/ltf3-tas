# System 1 - Obstacle Probability Simulator (first version)

Generated 2026-12-15. System 1 estimates the chance that the current shop setup reaches the mode height with **no obstacle hits** and with **no hard obstacle hits**, using an obstacle-free flight trace plus retroactive Monte Carlo obstacle simulation. System 2 realistic clean-path obstacle RNG is implemented (per-day `DAY clean:true`, `RNG clean [day=N|days=list/range/all]`, or the Day Planner multi-day option `#cleanPathEnabled` + `#cleanPathDay` accepting `1,2,5`, `1-5`, `1-3,5,7-9`, or `all`): the SWF keeps stock altitude-weighted types, AI/flip/distance randomness and spawn cadence, and rejection-samples the normal uniform spawn-angle jitter draw over legal in-range values for lateral clearance from the current travel segment; target days re-arm automatically each matching day and stats accumulate in `getCleanPathHistory()` (see README/TECHNICAL/COMMANDS); this simulator is unchanged.

## Files

- `web/obstacle-sim.js` - pure-JS obstacle spawn/collision simulator and probability estimator (`window.ObstacleSim`).
- `web/obstacle-data.js` - generated obstacle table: 37 classes, altitude spawn-rate weights from `ObstacleData.as`, collision size ranges, motion approximations, hard/soft classification, `borderline` flags, and heuristic `softPeakLoss` values from `OBSTACLE_TESTS.md`.
- `web/index.html` / `web/tas.js` - **System 1 - Obstacle Probability** panel in the side column and trace capture wiring (`window.tas.runObstacleTraceAndEstimate`, `obsEstimateFromLast`, `obsLoadTraceData`, `getObstacleTrace`, `getObstacleEstimate`).
- `tools/keyboard-menus/src/gui/MainMenu.as` - trace now records 18 columns and `TAS_obstacles("meta")`/`state` expose the actual runtime modifiers (`obstaclesMult`, `obstacleSizeMult`, `obstacleMassMult`, `playerMass`, `power4`, `spawning`).

## Using the UI

1. Load the modded beta SWF and reach the shop with the desired setup, or put `START` + shop lines + `END` + one `DAY` line in the planner.
2. Put **exactly one `DAY` line** in the planner (normally preceded by `END`). Multi-day plans are not supported by the first version.
3. Enable **Obstacle-free trace mode (disables obstacles)**. The warning under the checkbox states that this changes live gameplay state and is not a valid TAS run.
4. Set trials (default 2000), optional goal-height override (blank = current `meta.spaceAlt`/mode height), PRNG seed, and options:
   - **Borderline soft classes count as hard**: also treats Saucer, Comet2, BananaPlane, Satelite2, MilitaryCopter and FrozenDodo as hard (Dodolith is already hard). Useful for a conservative lower bound.
   - **Soft-hit peak penalty (heuristic)**: allows soft hits for the no-hard-hit result but reduces the clean peak height by the measured soft-hit peak losses from `OBSTACLE_TESTS.md` (unmeasured soft classes use 0 loss). This is a heuristic, not full trajectory resimulation.
5. Click **Run Obstacle-Free Trace + Estimate**. The tool disables obstacle spawning, clears old trace data, starts the trace, runs the planner, waits for the flight to end, stops the trace, and restores obstacle spawning automatically (also on failure or Stop). Flight-end detection accepts any of: reaching `spaceAltitude` (the space mini-game has no ResultScreen and never sets `flightDone`), `resultSeen`/`flightDone` from the result flow, active engine/player disappearing, or returning to the shop with no ticking player. A short settle delay lets the trace record the finishing frame.
6. Read the report in the panel textarea:
   - `P(success, NO obstacle hits)` - clean trace reaches goal and no simulated obstacle touches the player before the goal frame.
   - `P(success, NO HARD hits)` - clean trace reaches goal and no simulated hard-class collision occurs (soft contacts allowed).
   - `soft hits only` - trials with soft hits but no hard hits.
   - 95% Wilson confidence intervals, mean hits/trial, and per-class trial hit chances.
   - If the clean obstacle-free trace peaks below the goal height, success probability is 0% in this model (obstacles cannot help), but collision statistics are still reported.
7. **Estimate From Last Trace** re-runs the Monte Carlo with changed trials/goal/seed/options without touching the game. **Export Last Trace** / **Load Trace JSON** save and reload `{ meta, rows }` for offline estimates.

Obstacle-free capture is explicit opt-in only; normal planner runs and default gameplay leave obstacles untouched. `Force RNG` stays independent and off by default.

## Model (first version)

- **Trace**: 18 columns per GUI tick: `clock,x,y,speed,speedX,speedY,vx,vy,rot,dayEnd,ticking,dt,camS,alt,pbx,pby,pw,ph`. The first contiguous `ticking=1` run is the flight. Player collision box comes from the body bounds center/size (`pbx,pby,pw,ph`), spawn checks use body position (`x,y`), altitude is `ground - y` (`alt`), and camera scale is `camS`.
- **Goal**: clean peak height is `max(alt)`. If it reaches `goalHeight` (default `meta.spaceAlt`), obstacles are only simulated through the first goal-reaching frame; otherwise through the end of the flight.
- **Spawn schedule** (`ObstaclesController.as`): `_lastSpawnPoint` starts at `(0,0)`, `_nextTriggerDistance=1500`. On each flight frame, if player-to-last-spawn-point distance >= trigger distance, spawn once, set last spawn point to current player position, and draw the next trigger distance:
  - base altitude curve 1500 (<=30k), 1500->2500 (30k-70k), 2500->6000 (70k-180k), 6000->10000 power 0.8 (180k -> `spaceAlt`),
  - `base * (1 + U*0.5) / obstaclesMult / 1.3`.
- **Obstacle type**: `ObstacleData.getObstacleType(alt)` piecewise-linear spawn-rate weights evaluated at `max(0,alt)/spaceAlt`; the table order and levels are copied from `ObstacleData.as`.
- **Spawn geometry**: `D = 600 / camS`; angle = direction from last spawn point to current player position + `(U-0.5)*120` degrees (or `*75` with Smashifier/power4, flagged in meta). Obstacles below `ground - 300` are removed as in the game. Obstacles farther than `4000/camS` from the player are culled.
- **Sizes/flip**: uniform scale between each class's min/max collision dimensions, multiplied by `meta.obstacleSizeMult`; random horizontal flip unless the class overrides flip (Parachute, titanFall).
- **Motion approximation**: force classes use per-tick acceleration `impulsePower * 4.15` along target/current rotation + flip offset, then drag (`0.95`, Kite `0.98`, FlappyBird `0.93`, Mothership `0.995`); Mothership gets the constructor 51x boost. Comet-type classes get a one-time impulse `power*4.15*(vxMult, vyMult)` (random sign; SpaceCore/PotatoGlados use the min-0.6 special draw) and angular velocity. Subclass extras (Saucer wave, Drone/JetpackBaby/BananaPlane swing, FlappyBird angle/impulse cycle, BigHotAirBalloon burn gravity, PaperPlane drop rotation, etc.) are simplified in this first version.
- **Collision**: rotated obstacle box vs the player's trace bounds via separating-axis test; `shapeFill=0.9` shrinks the collision box slightly because collision polygons are not full rectangles. Two samples (midpoint and current player center) approximate the swept motion per tick. First contact per obstacle counts.
- **Hard vs soft**: fixed class table from the 37-class direct-above spot test (`OBSTACLE_TESTS.md`): 11 hard (BigPlane, titanFall, Mothership, Comet, SpaceWaste2, Tardis, FastComet, Zeppelin, Jet, Satelite, Dodolith), 26 soft. Optional `conservative` adds the six borderline soft classes. Tardis remains provisional (3/9 hits in spot test).
- **Soft hits**: default counts soft contacts only for stats and for the no-hard-hit result; soft trajectory perturbation is ignored. Optional heuristic multiplies remaining peak by `(1 - softPeakLoss)` per soft hit.
- **Monte Carlo**: seeded PRNG (`mulberry32`), independent draws per spawn/class/spawn-distance. Reports probability with Wilson 95% CI over the horizon (goal frame if reached, else full flight). Because the simulation is retroactive on the clean trace, it does not model player steering changes from hits (System 1 assumes the TAS inputs are fixed).

## Validation (first version)

Same El Fuego + level 1 Sonic Burst + Coil + Auxiliary Rockets setup as `OBSTACLE_TESTS.md`, Story 200k, day returned a mission/profile-modified `obstaclesMult=0.15` (captured by `meta`):

- Clean trace peak ~111,219-111,411 vs Story 200k goal -> report correctly shows 0% success, while still reporting collision stats.
- With `goalHeight=100000` override (clean trace reaches it), 1000 trials: `P(no hit) ~= 70%`, `P(no hard hit) = 100%`, mean hits/trial ~0.35.
- Full-flight comparison (2000 trials versus 8 actual obstacle-enabled flights): simulator predicted any-hit 34.7% and mean 0.422 hits/trial; 8 actual flights had 3 hit flights (37.5%) with one hit each (mean 0.375 hits/flight; actual hit classes MilitaryCopter, StudentDriver2, Albatross - all soft). Small sample, same setup; aggregate frequency is consistent.
- Space-reached regression test: teleported an in-flight player above the 200k spaceAltitude while a System 1 trace was active. Previously this hung 180 s and failed with `System 1 trace failed: timed out waiting for flight result (... flightDone=0 ...)` because `GameEngine.toSpaceMiniGame()` enters SpaceStage without setting `_tasResultSeen/_tasFlightDone`. After the fix the capture completed ~0.7 s after reaching space (`finishReason=reached-space`), reported clean peak 251,062 >= goal 200,000, returned an estimate, and restored `spawning=1` (meta check). Normal below-goal result flow also re-tested successfully.

## Known limitations / next steps

- Collision shapes are rectangles with a fill factor, not the exact `ShapesData` polygons; collision/motion fidelity is approximate and should be validated on more setups (especially high-altitude hard classes, small narrow bodies, Smashifier and moving comets).
- Soft-hit trajectory effects are ignored by default (optional class-level peak-loss heuristic); full JS resimulation after soft hits is feasible but deferred.
- Hard/soft classification is measured for El Fuego at the runtime obstacle mass scaling of that test; different bodies/mass modifiers, moving obstacle impact or Smashifier can change impacts. Smashifier smash-on-hit is not modeled (warning shown when `power4=1`).
- Need an 18-column trace for accurate bounds/camera scale/dt; older 11-column traces (e.g. `soft-results.json`) load with fallbacks and a warning.
- A single flight segment (one `DAY`) per trace; multi-day planner plans must be split or run one day at a time for estimation. Placed test obstacles/hits are not part of the model.
- Obstacle RNG is modeled as independent uniform draws (probability of legal placements), not as exact Ruffle seed replay. System 2 realistic clean-path mode uses only legal stock-distribution obstacle draws: type/AI/flip/distance and cadence are unforced, and the spawn-angle jitter draw is rejection-sampled over normal in-range [0,1] uniform values until the obstacle clears the player/obstacle bounds + 80 units laterally from the current travel segment (no impossible values, no forced PaperPlane/all-behind recipe, no removal/suppression). The SWF reports cleanSpawns/cleanRejected/cleanDraws and an acceptance-probability product (`cleanLogProb`/`cleanProb`) as an outcome-probability/seed-existence estimate; see README/TECHNICAL/COMMANDS.
