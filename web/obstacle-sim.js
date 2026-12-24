// System 1 first version: retroactive obstacle Monte Carlo over an obstacle-free flight trace.
// Depends on web/obstacle-data.js (window.OBSTACLE_DATA).
(function (global) {
  'use strict';

  const DATA = global.OBSTACLE_DATA;
  const PPM = 4.15;                    // Global.powerPerMassUnit
  const SPAWN_DISTANCE = 600;          // ObstaclesController.SPAWN_DISTANCE
  const SPAWN_ANGLE_JITTER = 120;      // ObstaclesController.SPAWN_ANGLE_JITTER (full width)
  const SMASHIFIER_ANGLE_JITTER = 75;  // Global.SMASHIFIER_SPAWN_ANGLE_JITTER (full width)
  const SPAWN_TIME_JITTER = 0.5;       // ObstaclesController.SPAWN_TIME_JITTER
  const OBSTACLE_AMOUNT_MULT = 1.3;    // ObstaclesController.OBSTACLE_AMOUNT_MULT
  const SPAWN_GROUND_MARGIN = 300;
  const MAX_DISTANCE_FROM_PLAYER = 4000;
  const DEG = Math.PI / 180;

  function num(v, dflt) {
    const n = Number(v);
    return Number.isFinite(n) ? n : dflt;
  }
  function posNum(v) {
    const n = Number(v);
    return Number.isFinite(n) && n > 0 ? n : 0;
  }
  function clamp(v, lo, hi) { return v < lo ? lo : (v > hi ? hi : v); }

  function mulberry32(a) {
    a = (a >>> 0) || 1;
    return function () {
      a |= 0; a = (a + 0x6D2B79F5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function parseKeyValues(raw) {
    const out = {};
    const s = String(raw == null ? '' : raw);
    for (const part of s.split('|')) {
      const eq = part.indexOf('=');
      if (eq > 0) out[part.slice(0, eq)] = part.slice(eq + 1);
    }
    return out;
  }

  function extractTraceText(raw) {
    const s = String(raw == null ? '' : raw).trim();
    if (!s) return '';
    if (s.indexOf('|') >= 0) {
      for (const part of s.split('|')) {
        if (part.indexOf('trace=') === 0) return part.slice(6);
      }
    }
    return s;
  }

  // Returns an array of numeric rows. Row formats:
  //   new (18 cols): clock,x,y,speed,speedX,speedY,vx,vy,rot,dayEnd,ticking,dt,camS,alt,pbx,pby,pw,ph
  //   old (11 cols): clock,x,y,speed,speedX,speedY,vx,vy,rot,dayEnd,ticking
  function parseTraceInput(input) {
    let arr = input;
    if (typeof input === 'string') {
      const text = extractTraceText(input);
      arr = [];
      for (const line of text.split(/[;\r\n]+/)) {
        const s = line.trim();
        if (!s || /[A-Za-z_]/.test(s.replace(/nan|NaN/g, ''))) continue;
        const vals = s.split(',').map(v => Number(v.trim()));
        if (vals.length >= 11) arr.push(vals);
      }
    }
    if (!Array.isArray(arr)) return [];
    const out = [];
    for (const item of arr) {
      if (Array.isArray(item)) {
        if (item.length >= 11) out.push(item.map(Number));
      } else if (typeof item === 'string') {
        const vals = item.split(',').map(v => Number(v.trim()));
        if (vals.length >= 11) out.push(vals);
      }
    }
    return out;
  }

  function normalizeRow(vals, ground) {
    const legacy = vals.length < 18;
    const clock = num(vals[0], NaN);
    const x = num(vals[1], NaN);
    const y = num(vals[2], NaN);
    if (!Number.isFinite(x) || !Number.isFinite(y)) return null;
    const ticking = num(vals[10], 0) ? 1 : 0;
    let dt = legacy ? 0.94 : num(vals[11], 0.94);
    if (!(dt > 0)) dt = 0.94;
    let camS = legacy ? 1 : num(vals[12], NaN);
    if (!(camS > 0)) camS = 1;
    let alt = legacy ? NaN : num(vals[13], NaN);
    if (!Number.isFinite(alt)) alt = ground - y;
    let pbx = legacy ? x : num(vals[14], NaN);
    let pby = legacy ? y : num(vals[15], NaN);
    let pw = legacy ? 64 : num(vals[16], NaN);
    let ph = legacy ? 79 : num(vals[17], NaN);
    if (!Number.isFinite(pbx)) pbx = x;
    if (!Number.isFinite(pby)) pby = y;
    if (!(pw > 0)) pw = 64;
    if (!(ph > 0)) ph = 79;
    return {
      clock: Number.isFinite(clock) ? clock : 0,
      x, y,
      speed: num(vals[3], NaN),
      speedX: num(vals[4], NaN),
      speedY: num(vals[5], NaN),
      vx: num(vals[6], NaN),
      vy: num(vals[7], NaN),
      rot: num(vals[8], NaN),
      dayEnd: num(vals[9], NaN),
      ticking,
      dt, camS, alt, pbx, pby, pw, ph,
      legacy
    };
  }

  function normalizeRows(traceInput, ground) {
    const raw = parseTraceInput(traceInput);
    const rows = [];
    for (const vals of raw) {
      const r = normalizeRow(vals, ground);
      if (r) rows.push(r);
    }
    return rows;
  }

  function extractFlight(rows) {
    let start = -1;
    for (let i = 0; i < rows.length; i++) {
      if (rows[i].ticking === 1) { start = i; break; }
    }
    if (start < 0) return [];
    let end = start;
    while (end + 1 < rows.length && rows[end + 1].ticking === 1) end++;
    return rows.slice(start, end + 1);
  }

  // Stat.valueAt equivalent for piecewise-linear spawnRates (power 1).
  function statValue(weights, x) {
    const n = weights.length;
    if (!n) return 0;
    if (x < weights[0][0]) {
      // The game throws below the first level; callers clamp altitude >= 0,
      // and PaperPlane has a -1000 level. Fall back to first value defensively.
      return weights[0][1];
    }
    if (x > weights[n - 1][0]) return weights[n - 1][1];
    for (let i = 0; i < n; i++) {
      if (weights[i][0] === x) return weights[i][1];
      if (i < n - 1 && weights[i][0] <= x && weights[i + 1][0] > x) {
        const t = (x - weights[i][0]) / (weights[i + 1][0] - weights[i][0]);
        return weights[i][1] + (weights[i + 1][1] - weights[i][1]) * t;
      }
    }
    return weights[n - 1][1];
  }

  function obstacleWeightsAt(alt, spaceAlt) {
    const norm = Math.max(0, alt) / (spaceAlt > 0 ? spaceAlt : 200000);
    const rates = new Array(DATA.order.length);
    let total = 0;
    for (let i = 0; i < DATA.order.length; i++) {
      const r = statValue(DATA.classes[DATA.order[i]].weights, norm);
      rates[i] = r;
      total += r;
    }
    return { norm, rates, total };
  }

  function interpolate2(v1, v2, x1, x2, x, power) {
    let t = x2 === x1 ? 0 : (x - x1) / (x2 - x1);
    t = clamp(t, 0, 1);
    if (power !== 1) t = Math.pow(t, power);
    return v1 + (v2 - v1) * t;
  }

  function spawnDistanceBase(alt, spaceAlt) {
    if (alt <= 30000) return interpolate2(1500, 1500, 0, 30000, alt, 1);
    if (alt <= 70000) return interpolate2(1500, 2500, 30000, 70000, alt, 1);
    if (alt <= 180000) return interpolate2(2500, 6000, 70000, 180000, alt, 1);
    return interpolate2(6000, 10000, 180000, Math.max(180001, spaceAlt), alt, 0.8);
  }

  function nextSpawnDistance(alt, rng, obstaclesMult, spaceAlt) {
    let d = spawnDistanceBase(alt, spaceAlt);
    d += d * rng() * SPAWN_TIME_JITTER;
    d /= (obstaclesMult > 0 ? obstaclesMult : 1);
    return d / OBSTACLE_AMOUNT_MULT;
  }

  function drawObstacleType(alt, spaceAlt, rng) {
    const w = obstacleWeightsAt(alt, spaceAlt);
    if (!(w.total > 0)) return null;
    let pick = rng() * w.total;
    for (let i = 0; i < DATA.order.length; i++) {
      pick -= w.rates[i];
      if (pick <= 0) return DATA.order[i];
    }
    for (let i = DATA.order.length - 1; i >= 0; i--) {
      if (w.rates[i] > 0) return DATA.order[i];
    }
    return null;
  }

  // Spawn one obstacle using the same geometry/cadence rules as ObstaclesController.
  function makeSpawnedObstacle(cls, row, camS, sizeMult, power4, rng) {
    const def = DATA.classes[cls];
    const motion = def.motion || { type: 'force', power: [5, 5], drag: 0.95, rot: [0, 0] };
    const sizeT = rng();
    const w = (def.minW + (def.maxW - def.minW) * sizeT) * sizeMult;
    const h = (def.minH + (def.maxH - def.minH) * sizeT) * sizeMult;
    const flip = motion.noFlip ? false : (rng() < 0.5);
    const rotRange = motion.rot || [0, 0];
    const targetRotDeg = rotRange[0] + (rotRange[1] - rotRange[0]) * rng();
    const powerLo = motion.power ? motion.power[0] : 5;
    const powerHi = motion.power ? motion.power[1] : powerLo;
    const power = powerLo + (powerHi - powerLo) * rng();
    const o = {
      cls, def, w, h, flip, dirOffset: motion.dirOffset || 0,
      type: motion.type || 'force',
      power, drag: motion.drag == null ? 0.95 : motion.drag,
      rotDeg: motion.type === 'comet' ? 0 : targetRotDeg,
      rotVel: 0,
      vx: 0, vy: 0,
      hw: w * 0.5, hh: h * 0.5,
      cos: 1, sin: 0,
      hit: false,
      isHard: !!def.hard
    };
    o.cos = Math.cos(o.rotDeg * DEG);
    o.sin = Math.sin(o.rotDeg * DEG);
    if (o.type === 'comet') {
      const special = !!motion.special;
      const drawBoth = (amp) => {
        if (special) {
          const r = Math.max(0.6, rng());
          return (rng() < 0.5 ? -r : r) * amp;
        }
        return (rng() * 2 - 1) * amp;
      };
      o.vx = drawBoth((motion.vxMult == null ? 1 : motion.vxMult) * power * PPM);
      o.vy = drawBoth((motion.vyMult == null ? 0.5 : motion.vyMult) * power * PPM);
      o.rotVel = drawBoth(motion.vr == null ? 0 : motion.vr);
    } else if (motion.initBoost) {
      const a = (o.rotDeg + (flip ? -180 : 0) + o.dirOffset) * DEG;
      const v = power * PPM * motion.initBoost;
      o.vx += Math.cos(a) * v;
      o.vy += Math.sin(a) * v;
    }
    return o;
  }

  function updateObstacle(o) {
    if (o.type === 'force') {
      const a = (o.rotDeg + (o.flip ? -180 : 0) + o.dirOffset) * DEG;
      const acc = o.power * PPM;
      o.vx = (o.vx + Math.cos(a) * acc) * o.drag;
      o.vy = (o.vy + Math.sin(a) * acc) * o.drag;
    } else if (o.type === 'comet') {
      // comets have no continuous force and drag=1
    }
  }

  function rectOverlap(px, py, phw, phh, ox, oy, ohw, ohh, cos, sin) {
    const dx = ox - px;
    const dy = oy - py;
    // world X / Y
    if (Math.abs(dx) > phw + ohw * Math.abs(cos) + ohh * Math.abs(sin)) return false;
    if (Math.abs(dy) > phh + ohw * Math.abs(sin) + ohh * Math.abs(cos)) return false;
    // obstacle local U=(cos,sin)
    if (Math.abs(dx * cos + dy * sin) > phw * Math.abs(cos) + phh * Math.abs(sin) + ohw) return false;
    // obstacle local V=(-sin,cos)
    if (Math.abs(-dx * sin + dy * cos) > phw * Math.abs(sin) + phh * Math.abs(cos) + ohh) return false;
    return true;
  }

  function collides(o, px, py, pw, ph, shapeFill) {
    const ohw = o.hw * shapeFill;
    const ohh = o.hh * shapeFill;
    return rectOverlap(px, py, pw * 0.5, ph * 0.5, o.x, o.y, ohw, ohh, o.cos, o.sin);
  }

  function wilson(k, n) {
    if (!(n > 0)) return [0, 0];
    const z = 1.959963984540054;
    const p = k / n;
    const z2 = z * z;
    const den = 1 + z2 / n;
    const center = (p + z2 / (2 * n)) / den;
    const half = z * Math.sqrt((p * (1 - p) + z2 / (4 * n)) / n) / den;
    return [Math.max(0, center - half), Math.min(1, center + half)];
  }

  function estimate(options) {
    const opts = options || {};
    if (!DATA || !DATA.order) throw new Error('OBSTACLE_DATA not loaded (include web/obstacle-data.js before obstacle-sim.js)');
    const meta = opts.meta || {};
    const ground = Number.isFinite(Number(meta.ground)) ? Number(meta.ground) : 1000;
    const parsedRows = normalizeRows(opts.trace != null ? opts.trace : opts.rows, ground);
    if (!parsedRows.length) throw new Error('No trace rows found');
    const flight = extractFlight(parsedRows);
    if (flight.length < 2) throw new Error('No flight frames (ticking=1) found in trace');
    const legacyTrace = parsedRows.some(r => r.legacy);
    const spaceAlt = posNum(meta.spaceAlt) || posNum(opts.goalHeight) || 200000;
    let goalHeight = Number(opts.goalHeight);
    if (!(goalHeight > 0)) goalHeight = posNum(meta.spaceAlt);
    if (!(goalHeight > 0)) throw new Error('Goal height unknown: capture meta.spaceAlt or pass goalHeight');
    const mode = String(meta.mode == null ? '' : meta.mode);
    const obstaclesMult = posNum(meta.obstaclesMult) || 1;
    const sizeMult = posNum(meta.obstacleSizeMult) || 1;
    const power4 = meta.power4 === true || String(meta.power4) === '1';
    const angleJitter = power4 ? SMASHIFIER_ANGLE_JITTER : SPAWN_ANGLE_JITTER;
    const trials = clamp(Math.floor(num(opts.trials, 2000)), 1, 200000);
    const seed = (Math.floor(num(opts.seed, 12345)) >>> 0) || 1;
    const conservative = !!opts.conservative;
    const softPenalty = !!opts.softPenalty;
    const shapeFill = clamp(num(opts.shapeFill, 0.9), 0.1, 1.5);

    const warnings = [];
    if (legacyTrace) warnings.push('Legacy 11-column trace: dt/camera scale/player bounds were not recorded; spawn distance and collision boxes use fallbacks. Rebuild SWF and recapture for accurate results.');
    if (/classic/i.test(mode)) warnings.push('Classic mode has no obstacles.');
    if (power4) warnings.push('Smashifier active (power4=1): smash-on-hit behavior is NOT modeled; treat hard/soft collisions as contacts only.');
    else if (Math.abs(obstaclesMult - 1) > 1e-6) warnings.push('Modified obstacle spawn rate (obstaclesMult=' + obstaclesMult + ' from current profile/mission modifiers) was applied to spawn cadence.');
    if (softPenalty) warnings.push('Soft-hit peak penalty is a heuristic using measured peak-height losses from OBSTACLE_TESTS.md, not a full resimulation.');
    if (shapeFill !== 0.9) warnings.push('Custom shapeFill=' + shapeFill + ' (default 0.9).');

    // Precompute per-frame data.
    let peakHeight = -Infinity, peakIdx = 0, goalIdx = -1;
    for (let i = 0; i < flight.length; i++) {
      const r = flight[i];
      if (r.alt > peakHeight) { peakHeight = r.alt; peakIdx = i; }
      if (goalIdx < 0 && r.alt >= goalHeight) goalIdx = i;
      r.dtSec = clamp(r.dt / 60, 1 / 240, 0.25);
    }
    const cleanReachesGoal = peakHeight >= goalHeight;
    const lastFrame = goalIdx >= 0 ? goalIdx : flight.length - 1;
    if (!cleanReachesGoal) warnings.push('Clean obstacle-free trace peaks below goal; success probability is 0% (obstacles can only hurt in this model).');

    // Per-class accumulators.
    const classAcc = {};
    for (const cls of DATA.order) {
      classAcc[cls] = { hits: 0, trialHits: 0, hard: !!(DATA.classes[cls].hard || (conservative && DATA.classes[cls].borderline)) };
    }

    let noHitTrials = 0, noHardTrials = 0, softOnlyTrials = 0, softPenaltySuccessTrials = 0;
    let totalHits = 0, totalHard = 0, totalSoft = 0, maxHits = 0;
    const rng = mulberry32(seed);

    for (let tr = 0; tr < trials; tr++) {
      const obstacles = [];
      let lastSpawnX = 0, lastSpawnY = 0, nextTrigger = 1500;
      let hitCount = 0, hardCount = 0, softCount = 0;
      let peakFactor = 1;
      let seenMask = null;
      let prevCx = flight[0].pbx, prevCy = flight[0].pby;

      for (let fi = 0; fi <= lastFrame; fi++) {
        const row = flight[fi];
        const dtSec = row.dtSec;
        const camS = row.camS;
        const cx = row.pbx, cy = row.pby;
        const midCx = (prevCx + cx) * 0.5, midCy = (prevCy + cy) * 0.5;

        // 1. Advance existing obstacles and drop far ones.
        const farDist = MAX_DISTANCE_FROM_PLAYER / camS;
        const farDist2 = farDist * farDist;
        for (let oi = obstacles.length - 1; oi >= 0; oi--) {
          const o = obstacles[oi];
          if (!o.spawnedThisFrame) {
            updateObstacle(o);
            o.x += o.vx * dtSec;
            o.y += o.vy * dtSec;
            if (o.type === 'comet' && o.rotVel) {
              o.rotDeg = (o.rotDeg + o.rotVel * 57.29577951308232 * dtSec) % 360;
              o.cos = Math.cos(o.rotDeg * DEG);
              o.sin = Math.sin(o.rotDeg * DEG);
            }
          } else {
            o.spawnedThisFrame = false;
          }
          const ddx = o.x - row.x, ddy = o.y - row.y;
          if (ddx * ddx + ddy * ddy >= farDist2) obstacles.splice(oi, 1);
        }

        // 2. Spawn cadence check (playerMoved listens to player position).
        {
          const sdx = row.x - lastSpawnX, sdy = row.y - lastSpawnY;
          if (sdx * sdx + sdy * sdy >= nextTrigger * nextTrigger) {
            const cls = drawObstacleType(row.alt, spaceAlt, rng);
            if (cls) {
              const o = makeSpawnedObstacle(cls, row, camS, sizeMult, power4, rng);
              o.isHard = !!(o.def.hard || (conservative && o.def.borderline));
              const baseDeg = Math.atan2(row.y - lastSpawnY, row.x - lastSpawnX) / DEG;
              const ang = (baseDeg + (rng() - 0.5) * angleJitter) * DEG;
              const D = SPAWN_DISTANCE / camS;
              o.x = row.x + Math.cos(ang) * D;
              o.y = row.y + Math.sin(ang) * D;
              // Ground margin removal (spawnObstacle removes it after placing).
              if (o.y + o.hh * 0.5 <= ground - SPAWN_GROUND_MARGIN) {
                o.spawnedThisFrame = true;
                obstacles.push(o);
              }
            }
            lastSpawnX = row.x; lastSpawnY = row.y;
            nextTrigger = nextSpawnDistance(row.alt, rng, obstaclesMult, spaceAlt);
          }
        }

        // 3. Collision checks. Two samples approximate the swept player box over this tick.
        for (let oi = 0; oi < obstacles.length; oi++) {
          const o = obstacles[oi];
          if (o.hit) continue;
          const hitNow = collides(o, midCx, midCy, row.pw, row.ph, shapeFill) ||
                         collides(o, cx, cy, row.pw, row.ph, shapeFill);
          if (!hitNow) continue;
          o.hit = true;
          hitCount++;
          const acc = classAcc[o.cls];
          acc.hits++;
          // Trial-level incidence: one mark per class per trial (37 classes fit in 2 ints; use a simple array lazily).
          if (!seenMask) seenMask = {};
          if (!seenMask[o.cls]) { seenMask[o.cls] = true; acc.trialHits++; }
          if (acc.hard) {
            hardCount++;
          } else {
            softCount++;
            if (softPenalty) peakFactor *= Math.max(0, 1 - (o.def.softPeakLoss || 0));
          }
        }

        prevCx = cx; prevCy = cy;
      }

      if (hitCount === 0) noHitTrials++;
      if (hardCount === 0) noHardTrials++;
      if (hitCount > 0 && hardCount === 0) softOnlyTrials++;
      if (softPenalty && hardCount === 0 && peakFactor * peakHeight >= goalHeight - 1e-9) softPenaltySuccessTrials++;
      totalHits += hitCount;
      totalHard += hardCount;
      totalSoft += softCount;
      if (hitCount > maxHits) maxHits = hitCount;
    }

    const byClass = {};
    for (const cls of DATA.order) {
      const a = classAcc[cls];
      byClass[cls] = {
        hits: a.hits,
        trialHits: a.trialHits,
        pTrialHit: a.trialHits / trials,
        meanHits: a.hits / trials,
        hard: a.hard
      };
    }

    return {
      version: 1,
      trials,
      seed,
      mode,
      goalHeight,
      spaceAlt,
      ground,
      obstaclesMult,
      obstacleSizeMult: sizeMult,
      power4,
      conservative,
      softPenalty,
      shapeFill,
      legacyTrace,
      cleanReachesGoal,
      goalFrame: goalIdx,
      goalClock: goalIdx >= 0 ? flight[goalIdx].clock : null,
      peakHeight,
      peakFrame: peakIdx,
      peakClock: flight[peakIdx].clock,
      flightFrames: flight.length,
      simFrames: lastFrame + 1,
      pNoHit: noHitTrials / trials,
      pNoHard: noHardTrials / trials,
      pAnyHit: 1 - noHitTrials / trials,
      pHardHit: 1 - noHardTrials / trials,
      pSoftOnly: softOnlyTrials / trials,
      pSuccessNoHit: cleanReachesGoal ? noHitTrials / trials : 0,
      pSuccessNoHard: cleanReachesGoal ? noHardTrials / trials : 0,
      pSoftPenaltySuccess: cleanReachesGoal ? softPenaltySuccessTrials / trials : 0,
      ciNoHit: wilson(noHitTrials, trials),
      ciNoHard: wilson(noHardTrials, trials),
      meanHits: totalHits / trials,
      meanHardHits: totalHard / trials,
      meanSoftHits: totalSoft / trials,
      maxHits,
      byClass,
      warnings
    };
  }

  function pct(v) { return (v * 100).toFixed(1) + '%'; }
  function pct2(v) { return (v * 100).toFixed(2) + '%'; }

  function formatReport(r) {
    const lines = [];
    lines.push('System 1 obstacle probability (first version)');
    lines.push('mode=' + (r.mode || '?') + '  goal=' + r.goalHeight + '  clean peak=' + r.peakHeight.toFixed(1) +
      '  (' + (r.cleanReachesGoal ? 'clean trace reaches goal at frame ' + r.goalFrame + ' clock ' + r.goalClock : 'clean trace BELOW goal') + ')');
    lines.push('trials=' + r.trials + '  seed=' + r.seed + '  flightFrames=' + r.flightFrames + '  simFrames=' + r.simFrames +
      '  obstacleMult=' + r.obstaclesMult + '  sizeMult=' + r.obstacleSizeMult + '  conservative=' + (r.conservative ? 'on' : 'off'));
    if (!r.cleanReachesGoal) {
      lines.push('SUCCESS PROBABILITY: 0% (clean obstacle-free flight peaks below the goal; obstacles cannot help in this model)');
    } else {
      lines.push('P(success, NO obstacle hits)  = ' + pct2(r.pSuccessNoHit) + '  95% CI ' + pct2(r.ciNoHit[0]) + ' - ' + pct2(r.ciNoHit[1]));
      lines.push('P(success, NO HARD hits)      = ' + pct2(r.pSuccessNoHard) + '  95% CI ' + pct2(r.ciNoHard[0]) + ' - ' + pct2(r.ciNoHard[1]));
      lines.push('  soft hits only (no hard)     = ' + pct2(r.pSoftOnly));
      if (r.softPenalty) lines.push('P(success, no hard + soft peak penalty heuristic) = ' + pct2(r.pSoftPenaltySuccess));
    }
    lines.push('Collision stats over ' + r.trials + ' trials: anyHit=' + pct2(r.pAnyHit) + '  hardHit=' + pct2(r.pHardHit) +
      '  mean hits/trial=' + r.meanHits.toFixed(3) + ' (hard ' + r.meanHardHits.toFixed(3) + ', soft ' + r.meanSoftHits.toFixed(3) + ')  maxHits=' + r.maxHits);
    lines.push('Classes by trial hit chance (hard = counts as hard):');
    const entries = Object.keys(r.byClass).map(k => [k, r.byClass[k]]).filter(e => e[1].trialHits > 0).sort((a, b) => b[1].trialHits - a[1].trialHits);
    if (!entries.length) lines.push('  (no collisions in any trial)');
    for (const [cls, s] of entries) {
      lines.push('  ' + (s.hard ? 'HARD' : 'soft') + '  ' + cls.padEnd(18) + ' ' + pct2(s.pTrialHit).padStart(7) +
        '  hits=' + s.hits + '  mean/trial=' + s.meanHits.toFixed(3));
    }
    for (const w of r.warnings) lines.push('NOTE: ' + w);
    return lines.join('\n');
  }

  global.ObstacleSim = {
    version: 1,
    parseKeyValues,
    parseTraceInput,
    normalizeRows,
    extractFlight,
    obstacleWeightsAt,
    spawnDistanceBase,
    nextSpawnDistance,
    estimate,
    formatReport
  };
})(typeof window !== 'undefined' ? window : globalThis);
