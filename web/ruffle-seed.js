// Ruffle native AVM2 Math.random seed harness.
//
// Ruffle's AvmRng is lazily seeded on the FIRST native ActionScript
// Math.random() call from:
//   locale.get_current_date_time().timestamp_micros() as u32
// On the web build chrono Utc::now() calls `new Date().getTime()` (js_sys
// Date), so the seed is the low 32 bits of (browser epoch milliseconds * 1000).
//
// This shim lets the harness pin that clock for zero-argument `new Date()`
// (the call chrono makes) to a timestamp derived from a requested 32-bit seed.
// Because the browser Date clock is millisecond-granular, timestamp_micros is
// always a multiple of 1000, and modulo 2^32 the reachable seeds are exactly
// the multiples of 8 (gcd(1000, 2^32) = 8; 2^29 seeds per ~49.71 day cycle).
//
// Only active when web/tas.js calls setSeed(); by default the global Date
// object is untouched (stock wall-clock seeding).
(function () {
  'use strict';

  const RealDate = Date;
  const PERIOD_MS = 1n << 29n;      // ms period of (ms*1000) mod 2^32
  const INV_125 = 115964117n;       // 125^-1 mod 2^29 (1000/8 = 125)
  const EPOCH_BASE_MS = 1767225600000n; // 2026-01-01T00:00:00Z anchor

  let active = false;
  let seed = 0;
  let fakeMs = 0;
  let installed = false;

  function seedToMs(seedValue) {
    const u = Number(seedValue) >>> 0;
    if ((u & 7) !== 0) return null;
    // Solve ms * 1000 == u (mod 2^32): ms = (u/8) * inv(125) (mod 2^29).
    const x = (((BigInt(u) >> 3n) * INV_125) % PERIOD_MS);
    const baseRem = EPOCH_BASE_MS % PERIOD_MS;
    let ms = EPOCH_BASE_MS - baseRem + x;
    if (ms < 0n) ms += PERIOD_MS;
    return Number(ms);
  }

  function msToSeed(ms) {
    const n = BigInt(Math.trunc(Number(ms)));
    return Number((n * 1000n) & 0xffffffffn) >>> 0;
  }

  // Proxy the global Date constructor: zero-arg `new Date()` returns the fixed
  // timestamp while a seed is active; all other forms behave like real Date,
  // and Date.now()/parse()/UTC() keep their stock behaviour.
  const SeededDate = new Proxy(RealDate, {
    construct(target, args, newTarget) {
      if (args.length === 0 && active) {
        return new RealDate(fakeMs);
      }
      return Reflect.construct(target, args, newTarget === SeededDate ? RealDate : newTarget);
    }
  });

  function installDateProxy() {
    if (installed) return;
    try {
      Object.defineProperty(SeededDate, 'name', { value: 'Date', configurable: true });
    } catch (_) {}
    window.Date = SeededDate;
    installed = true;
  }

  const api = {
    get active() { return active; },
    get seed() { return seed >>> 0; },
    get fakeMs() { return fakeMs; },
    get installed() { return installed; },
    seedToMs,
    msToSeed,
    // value: uint32; must be a multiple of 8 for the web ms clock.
    setSeed(value) {
      const n = Number(value);
      if (!Number.isFinite(n)) return { ok: false, error: 'invalid seed' };
      const u = n >>> 0;
      if ((u & 7) !== 0) {
        return {
          ok: false,
          error: 'web Ruffle seeds must be multiples of 8 (ms clock); nearest: ' +
            ((u & ~7) >>> 0) + ' or ' + (((u + 7) & ~7) >>> 0)
        };
      }
      const ms = seedToMs(u);
      if (ms === null) return { ok: false, error: 'seed cannot be represented by the ms clock' };
      seed = u;
      fakeMs = ms;
      active = true;
      installDateProxy();
      return { ok: true, seed: u, fakeMs: ms };
    },
    clear() {
      active = false;
    },
    status() {
      return { active, seed: seed >>> 0, fakeMs, installed };
    }
  };

  window.RuffleSeedHarness = api;
})();
