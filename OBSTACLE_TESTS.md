# Obstacle collision tests (El Fuego + level 1 Sonic Burst)

Generated 2026-12-15 from headless Edge tests using the TAS SWF obstacle diagnostics (`TAS_obstacles`).

## Test setup

- Story 200k save; equipment: **El Fuego** body, **level 1 Sonic Burst** in stage 1, **Coil** launcher, Auxiliary Rockets in boost 1 (unused in the test flight).
- Fast/Potato settings active (Effects Off, FallingObjects Off, Clouds Off, fast UI/transitions); obstacles disabled except where explicitly spawned by the test.
- Flight plan: Coil launcher, mode `none`, pilot enabled tilt 0, no boost inputs.
- **Soft-collision flight test**: one obstacle spawned frozen directly in the upward path at low altitude (`y < -600`, centered `dx=0`, above the player by `maxH/2 + 300`), then flight allowed to run to the normal result screen. Baseline is the same day/plan with no spawned obstacle.
- **Spot-collision classification test**: player reset to `(0, -30000)` with upward body velocity `(0, -2400)` and rotation 0; obstacle spawned frozen above the player at 5 horizontal offsets across its width; pre/post body velocity read from the SWF trace around the hit. Obstacles are stationary in this test to isolate mass/shape slowdown. Empirical hit rule: **hard** when the mean slowdown is >30% and at least half of the sampled collision locations are >=30% slowdown (the tested majority rule; both values listed).
- Player collision shape in these tests is El Fuego (large body shape, about 156 x 263); body mass about 11.96 after launcher separation; obstacle masses are the actual runtime masses after `StatHooks.obstacleMassMult`.

## Soft-collision flight runs (baseline peak height 111432.5)

Baseline flight: 632 flight frames; peak height 111432.5 (world y min -110432.5). Positive peak deltas in very light runs are within run-to-run timing/wind noise (~1% observed across baseline days).

| Obstacle | Hit local speed drop | Flight peak height | Peak delta | Peak delta % |
|---|---:|---:|---:|---:|
| PaperPlane | 0.34% | 111400.8 | -31.8 | -0.03% |
| Kite | 0.48% | 112300.9 | +868.3 | +0.78% |
| Seagull | 0.90% | 111284.1 | -148.4 | -0.13% |
| FlappyBird | 1.50% | 110957.3 | -475.2 | -0.43% |
| RCPlane | 1.25% | 111522.7 | +90.1 | +0.08% |
| Parachute | 1.87% | 112533.4 | +1100.9 | +0.99% |
| Albatross | 6.45% | 111361.0 | -71.5 | -0.06% |
| HotAirBalloon | 10.66% | 111094.1 | -338.4 | -0.30% |
| StudentDriver | 3.02% | 111219.1 | -213.4 | -0.19% |
| StudentDriver2 | 3.66% | 111260.0 | -172.5 | -0.15% |
| StudentDriver3 | 2.42% | 111369.0 | -63.5 | -0.06% |
| Drone | 3.40% | 110991.2 | -441.3 | -0.40% |
| Copter | 4.78% | 109320.3 | -2112.2 | -1.90% |
| RescueCopter | 5.21% | 111367.4 | -65.1 | -0.06% |
| NewsCopter | 3.94% | 111692.8 | +260.3 | +0.23% |
| MilitaryCopter | 10.66% | 110389.3 | -1043.2 | -0.94% |
| JetpackBaby | 3.31% | 112335.1 | +902.6 | +0.81% |
| BigHotAirBalloon | 13.37% | 107426.1 | -4006.5 | -3.60% |
| BananaPlane | 13.34% | 110924.5 | -508.1 | -0.46% |

Observation: all tested low-altitude obstacle types are soft by the local slowdown test (max mean about 13.4% for BigHotAirBalloon); peak-height changes are mostly within ~1% noise, with BigHotAirBalloon the largest negative at -3.60% (about 4,006 world units).

## Direct-above spot collision classification (all 37 obstacle classes)

Result: **11 hard**, **26 soft** out of 37 classes. `frac>=30%` is the fraction of actual hit spots whose slowdown was at least 30%; Tardis only registered 3/9 hit attempts in this run (all three spots ~53% slowdown) and is marked hard provisionally.

### Hard classes (majority of hit spots >=30% slowdown)

| Obstacle | Mean slowdown | Spots >=30% | Hits | Runtime mass | Per-spot slowdowns |
|---|---:|---:|---:|---:|---|
| BigPlane | 72.0% | 80% | 5/5 | 21.75 | 88%, 20%, 93%, 82%, 77% |
| titanFall | 70.6% | 100% | 5/5 | 48.93 | 55%, 70%, 83%, 83%, 63% |
| Mothership | 69.4% | 100% | 5/5 | 91.12 | 72%, 68%, 69%, 68%, 70% |
| Comet | 66.7% | 100% | 5/5 | 16.13 | 79%, 72%, 47%, 72%, 63% |
| SpaceWaste2 | 63.7% | 100% | 5/6 | 10.99 | 72%, 71%, 60%, 78%, 38% |
| Tardis | 53.4% | 100% | 3/9 | 6.52 | 53%, 53%, 53% |
| FastComet | 52.1% | 80% | 5/5 | 50.71 | 15%, 71%, 67%, 69%, 39% |
| Zeppelin | 48.3% | 80% | 5/5 | 8.43 | 13%, 62%, 44%, 62%, 61% |
| Jet | 40.8% | 100% | 5/5 | 5.44 | 43%, 36%, 36%, 47%, 42% |
| Satelite | 37.5% | 100% | 5/5 | 5.00 | 41%, 42%, 31%, 41%, 32% |
| Dodolith | 32.7% | 60% | 5/5 | 4.22 | 9%, 38%, 28%, 38%, 52% |

### Soft classes

| Obstacle | Mean slowdown | Spots >=30% | Hits | Runtime mass | Per-spot slowdowns |
|---|---:|---:|---:|---:|---|
| Saucer | 27.8% | 40% | 5/5 | 4.33 | 34%, 19%, 40%, 28%, 18% |
| Comet2 | 24.5% | 40% | 5/5 | 4.95 | 30%, 33%, 33%, 25%, 2% |
| BananaPlane | 23.7% | 0% | 5/5 | 2.45 | 20%, 26%, 26%, 26%, 20% |
| Satelite2 | 22.6% | 0% | 5/5 | 2.16 | 22%, 22%, 23%, 22%, 23% |
| MilitaryCopter | 21.5% | 0% | 5/5 | 1.90 | 21%, 22%, 22%, 22%, 21% |
| FrozenDodo | 21.2% | 20% | 5/5 | 2.50 | 7%, 30%, 30%, 32%, 8% |
| SpaceCore | 13.6% | 0% | 5/5 | 1.09 | 13%, 14%, 14%, 14%, 13% |
| SpaceWaste | 12.7% | 0% | 5/5 | 0.91 | 4%, 15%, 14%, 17%, 14% |
| Albatross | 12.6% | 0% | 5/5 | 1.09 | 12%, 13%, 14%, 13%, 12% |
| RescueCopter | 11.8% | 0% | 5/5 | 1.09 | 14%, 14%, 4%, 14%, 14% |
| PotatoGlados | 10.8% | 0% | 5/5 | 1.09 | 4%, 14%, 14%, 11%, 11% |
| NewsCopter | 10.5% | 0% | 5/5 | 0.82 | 11%, 11%, 9%, 11%, 11% |
| BigHotAirBalloon | 9.3% | 0% | 5/5 | 2.45 | 3%, 6%, 26%, 7%, 4% |
| HotAirBalloon | 9.0% | 0% | 5/5 | 1.90 | 6%, 6%, 22%, 6%, 6% |
| JetpackBaby | 7.7% | 0% | 5/5 | 0.54 | 8%, 8%, 8%, 8%, 8% |
| StudentDriver | 7.7% | 0% | 5/5 | 0.65 | 7%, 7%, 8%, 9%, 7% |
| StudentDriver2 | 7.5% | 0% | 5/5 | 0.65 | 4%, 9%, 8%, 8%, 9% |
| Drone | 7.4% | 0% | 5/5 | 0.54 | 8%, 8%, 8%, 7%, 7% |
| Copter | 7.3% | 0% | 5/5 | 0.82 | 3%, 9%, 11%, 4%, 9% |
| StudentDriver3 | 6.8% | 0% | 5/5 | 0.65 | 8%, 6%, 6%, 6%, 8% |
| FlappyBird | 3.6% | 0% | 5/5 | 0.27 | 4%, 4%, 4%, 3%, 3% |
| RCPlane | 3.1% | 0% | 5/5 | 0.16 | 3%, 4%, 3%, 3%, 3% |
| Parachute | 3.1% | 0% | 5/5 | 0.27 | 3%, 2%, 5%, 2%, 3% |
| Seagull | 2.5% | 0% | 5/5 | 0.11 | 2%, 2%, 3%, 3%, 2% |
| Kite | 1.8% | 0% | 5/5 | 0.03 | 2%, 2%, 2%, 2%, 2% |
| PaperPlane | 1.5% | 0% | 5/5 | 0.01 | 2%, 2%, 2%, 2%, 2% |

### Threshold-border / caution classes

- **Dodolith** passes the majority rule (3/5 spots >=30%, mean 32.7%) but has one low spot at 9%; classify hard under the chosen conservative rule, treat as borderline.
- **Saucer** (mean 27.8%, 2/5 >=30%), **Comet2** (24.5%, 2/5), **BananaPlane** (23.7%, 0/5), **Satelite2** (22.6%, 0/5), **MilitaryCopter** (21.5%, 0/5), **FrozenDodo** (21.2%, 1/5) are soft by the rule but closer to the threshold; different player speed/mass or a moving obstacle impact could make some spots harder.
- The spot test froze obstacles and used a fixed player speed. In real flight moving obstacles can add relative velocity, and mass/collision shape depends on the player body/gear setup; classification is for the tested El Fuego setup.

## Feasibility note: rough physics resimulation after soft hits

Resimulating the rest of a flight in JS after a soft collision is computationally cheap (hundreds of frames of simple integration/obstacle checks per trial; thousands of trials are practical), so simulation speed would not be the bottleneck. Fidelity is the tradeoff: a rough integrator needs to reproduce thrust/drag/rotation and the collision response closely enough that post-hit height error is small compared with the pass/fail margin. Since measured soft low-altitude hits mostly change peak height by <=1-2% (and are below the 30% hard threshold), a practical first version of the chance estimator can either ignore post-soft-hit perturbation (treat soft hits as harmless) or apply a linearized velocity perturbation with the recorded clean-flight acceleration profile; validate against real soft-hit traces before trusting small-margin predictions.

## First-version simulator

The System 1 probability simulator built from these tables is documented in `SYSTEM1_SIMULATOR.md` (`web/obstacle-sim.js`, `web/obstacle-data.js`, System 1 panel in `web/index.html`). Its class table embeds the 11 hard / 26 soft classification, the six borderline soft flags, and the measured negative soft peak-height losses as an optional heuristic. First validation against 8 actual obstacle-enabled flights on the same setup: predicted any-hit 34.7% / mean 0.422 hits per full flight vs observed 3/8 hit flights (37.5%) / mean 0.375 hits; all observed hits were soft (MilitaryCopter, StudentDriver2, Albatross).
