# Learn to Fly 3 — Pack & Card Unlock Report (Steam 1.3.1, ported from beta 5.6)

This report documents how end-of-game reward packs and item card unlocks work in
Learn to Fly 3 (current Steam release 1.3.1; mechanics ported from the beta 5.6
analysis), the base-game chances for every possible pack card, and
the **Pack Planner** UI/planner command added to the TAS page.

Sources: decompiled `src/cards/CardOdds.as`, `src/gui/menus/EndGameScreen.as`,
`src/cards/EndGameCard.as`, `src/cards/CardVisual.as`, `src/system/ProfileState.as`,
`src/reg/Registry.as`, `src/game/GameEngineClassic.as`, `src/game/SpaceStage.as`,
and the rebuilt Steam 1.3.1 modded SWF
`swf/LtF3_tas_beta.swf` (59,664,422 bytes, SHA256
`BDD3414F36DFD56C297CD884F547B5F95436C05AA441FB0BE213E20C916F3A39`).

## 1. How item card unlocks work

1. When a game is completed (or a completed mission is repaid/reopened), the
   game loads `EndGameScreen`. Normal reward packs are shown as four packs
   left-to-right: Pack 1, Pack 2, Pack 3, Pack 4. Clicking one calls
   `selectPack` -> brightness/open animation -> `generateCards(count)`.
2. `generateCards` builds a `CardOdds` object for the selected pack slot:
   - Pack 1..4 pass slot `1..4`.
   - A mission pack passes slot `0` (single leftmost pack; no high-odds bias) and
     uses `_mission.extraCards` as its card count.
   - `EndGameScreen.getCardOddsObject` then calls
     `CardOdds.bringCardsForward(pickedCards, count)` before returning.
3. `CardOdds` builds the item-card pool from the 30 possible item cards in
   `getListOfPossibleItems()`. Items already owned by the profile are removed by
   `removeAlreadyOwnedItems`, which scans `ProfileState.itemUnlockKeys` values
   (an item is owned iff its unlock key string is present: for the 30 card items
   the key is the item id itself, e.g. `elFuego`, `hedgehog`, `bigBertha`).
4. For Packs 1..4 the pool is biased: the pack's high-odds list (7/7/8/8 items)
   gets 7 extra copies added, so each high-odds item has **8x weight** versus
   **1x** for every other unowned item. The pool is random-sorted and item cards
   are drawn without replacement; duplicate copies of an already-picked item are
   skipped, so item cards are **unique per pack** even from the inflated pool.
5. `generateCards` creates one `EndGameCard` per card and calls
   `applyCardEffect(card)` immediately. For an item card the effect is
   `ProfileState.instance.addUnlockKey(cardId)`, permanently unlocking that shop
   item for the profile. `Main.saveGame(true)` is called in the same
   `generateCards` call (and again on the final click). Future packs exclude the
   item because the new key is now in `itemUnlockKeys`.
6. Other unlockable shop items are **not** item card drops: the 30 card items are
   the only entries in `getListOfPossibleItems()`. Non-card-pool unlockables
   (e.g. `glider`, `bigBird`, `launchPad`, `brickBoost`, `diy`, `vector`,
   `energyShield`, `rodeo`, `cruiseMissile`, `dodo`, `omegaPenguin`, and other
   non-card items) unlock through their own profile/game paths or the Custom
   Unlock Settings checkboxes. Omega items have their own fragment cards below.
7. The modded TAS SWF preserves each unique original unlock key (e.g.
   `elFuego`, `dodoBody`, `omegaBalloon`) and rewrites only the shared-key groups
   (`extraItems`, `ltf2`) to per-item `tasitem:<id>` tokens. This is why natural
   pack unlocks still work in the modded SWF, why `CardOdds` correctly removes
   owned items, and why the Shop Scroll Table can sync Unlock checkboxes from the
   game's actual `TAS_profile("unlocked")` flags.

### High-odds item lists (8x weight in that pack; 1x in every other pack)

| Pack | High-odds item ids |
|---|---|
| Pack 1 (leftmost) | `hedgehog`, `rocketeer`, `superman`, `balloonBoost`, `dubstepDrive`, `catapult`, `bazooka` |
| Pack 2 | `bigBertha`, `steamLauncher`, `propellerBoost`, `rcCopter`, `multiJump`, `steamBoost`, `slickSpray` |
| Pack 3 | `monsterTruck`, `rocketBoost`, `potatoStage`, `extraFuel`, `torpedo`, `recurringBoost`, `thunderbird`, `fuelAdditive` |
| Pack 4 (rightmost) | `elFuego`, `volcano`, `orbital`, `solar`, `negativeMass`, `sonicDrive`, `moneyTurbine`, `spearhead` |
| Mission pack (internal slot 0) | none (all items 1x) |

## 2. Card counts per pack

| Mode / condition | Cards in pack |
|---|---:|
| Story Mode, `storyModeSpaceLevel <= SPACE_ALTITUDE1` | 5 |
| Story Mode, `<= SPACE_ALTITUDE2` | 6 |
| Story Mode, `<= SPACE_ALTITUDE3` | 7 |
| Story Mode, `<= SPACE_ALTITUDE4` | 12 |
| Story Mode fallback if level cannot be identified | 5 |
| Payload Mode | 6 |
| Classic Mode | 5 |
| Sandbox | 1 |
| Mission reward pack (second booster) | `Mission.extraCards` |
| Paid `BoosterPackScreen` (not the EndGame screen) | 5 (its own mode switch: Story 5/6/7/8, Payload 6, Classic 4, Sandbox 1) |

A first-time game completion with a mission active starts with `_boostersLeft = 2`
(1 normal + 1 mission). The first opened pack is a normal 4-pack pack; after
continuing, `offerNextBooster` shows the single mission pack (leftmost visible
pack, internal slot 0). Reopening a completed mission (`gameCompleted` and
mission present) sets `_boostersLeft = 1` and opens that mission pack directly.

## 3. Base beta pack generation formula (default balance, non-Steam)

All card categories are rolled by `CardOdds` in this order:

1. **Item card count**:
   `itemComp = interpolate2(0.2, 0.75, 0, 18, unownedItems) * randomRange(0.8, 1.05)`
   `itemCards = round(count * itemComp)`, forced to at least 1 when any unowned
   items remain and to 0 when none remain. Fewer unowned items => fewer item
   cards; at 18+ unowned items the base is 0.75 (range 0.6..0.7875 => count 5
   gives 3 or 4 item cards). Actual item cards cannot exceed the unowned count.
2. **BP budget base count**:
   `bpComp = interpolate2(0.5, 0.2, 0, 18, unownedItems) * randomRange(0.7, 1.1)`
   `bpCards = max(1, round(count * bpComp))`.
3. **Bonus/omega split**: `loc6 = constrain(count - itemCards - bpCards, 0,
   round(0.6 + random*1.1))` (the cap is 1 or 2). Omega card cap is
   `min(unownedOmegas, count >= 12 ? 3 : 2)`; `omegaCards = constrain(count -
   itemCards - bpCards - loc6, 0, omegaCap)`. Omega fragments are unique per
   pack and selected uniformly from unowned omegas; 3 fragments unlock the Omega
   item, after which it leaves the pool.
4. **Consumables**: `pickPowerCount` uses `runShare` (day-based) to pick 0-2
   consumable cards (each call is 25% consumable1..4; duplicates allowed),
   constrained by remaining slots.
5. **Bonus Points fill**: in default balance mode, `pickBudgetBpCards(loc9,
   budget)` with `loc9 = max(bpCards, count - pickedCards.length)` fills the
   remaining slots using budget `200 * loc9^0.6 * (runShare + 0.3 *
   interpolate2(1,0,2,10,runDays))`. It picks BP values from
   `[10,25,50,100,150,250,500]` (`bp0..bp6`) with the base `closestBpCard`
   rolls; duplicates are possible (e.g. two `bp2`). At the end 11 extra `bp1`
   filler entries are appended after the displayed cards (not shown in the pack).
6. `pickCards` random-sorts `pickedCards` (80 sorts); `generateCards` displays the
   first `count` cards. `bringCardsForward` is called afterward and handles RP
   cards/extra filler ordering in the stock code.

### Hard uniqueness / ownership limits (base game and force validation)

- **Item cards**: unique per pack (no two copies of the same item in one pack);
  only unowned items in the 30-card pool can appear; at most `min(unownedItems,
  round(count * itemCompBase * 1.05))`; at least `min(unownedItems, max(1,
  round(count * itemCompBase * 0.8)))` when unowned items remain (exact discrete
  feasible range checked against the base roll in Pack Planner).
- **Omega fragments**: unique per pack; max `min(unownedOmegas, count >= 12 ? 3 :
  2)`; already-unlocked omega items cannot appear.
- **BP / consumable / RP cards**: duplicates ARE possible in the base game.

### Steam RP cards (`rp1..rp5`)

`pickRpCards` returns immediately when `KongregateStuff.isLoggedIntoSteam` is
false (the non-Steam browser build), and also returns immediately for paid
`BoosterPackScreen` packs (`_fromBoughtBooster` true). With Steam login it rolls
0+ RP cards based on effective hours since the last RP card (`sardineHours` /
`_loc3_`):

- For a normal first pack (`!_afterBooster && !_secondOfRun`) the code first
  subtracts `HOURS_PER_RUN = 1` hour from
  `ProfileState.timeAtLastRpEarned`, then computes
  `hours = (now - timeAtLastRpEarned) / 3600000`. A fresh profile initializes
  `timeAtLastRpEarned = now`, so a fresh-profile first pack has
  `hours ≈ 1 + real elapsed time` (any real elapsed time beyond zero pushes it
  just above 1h into the `>1h..<=4h` bucket).
- After-booster packs reuse the previous pack's `sardineHours`
  (`_afterBooster.sardineHours`); reopened mission packs use `_secondOfRun`.
- Base roll chance:
  `rpOdds = interpolate2(0.25, 1.5, 1, 36, hours, 0.8, true)`; if `hours < 1`,
  `rpOdds = 0.05 + 0.2 * max(0, hours)`; if `_afterBooster || _secondOfRun`,
  `rpOdds *= 0.5`.
- Roll loop: `while (rpOdds > 0) { if (Math.random() <= rpOdds) add one RP
  card; rpOdds -= 1; }`. `rpOdds = 1.5` can therefore award up to two RP cards
  (first roll guaranteed, second at 50%).
- On a successful roll, the card is picked with weights `rp1..rp5` by hours
  bucket: `<=1h`: 7/6/3/0/0; `<=4h`: 2/12/10/3/0; `<=8h`: 0/4/6/2/0;
  `<=12h`: 0/1/4/5/1; `<=24h`: 0/0/2/6/2; `<=48h`: 0/0/2/10/3; `>48h`:
  0/0/0/10/3. Values: rp1=5, rp2=10, rp3=15, rp4=25, rp5=50 Sardines.
- RP cards are pushed into `pickedCards` before the final random shuffle/display.
  When the pre-display list exceeds `count`, the displayed `count` cards are a
  uniform slice, so RP cards can take or displace other pack slots (the Pack
  Planner Steam model models this, including the two-roll case and uniform
  displacement).

In the normal non-Steam browser their base chance is 0% (displayed `Steam only`).
**Pack Planner optional Steam RP model:** controls `#packRpModelEnabled`
(unchecked by default), `#packRpHours` (effective `sardineHours`, 0-240, default
1), `#packRpHalved` (after-booster/second-of-run odds x0.5), live summary
`#packRpModelInfo` (effective hours, bucket, `rpOdds`, first-roll chance,
rp1..rp5 weights) and note `#packRpModelNote`. When enabled, the table simulates
`pickRpCards` in the same deterministic 4,000-roll packs and replaces the RP
cells with live unconditional per-pack percentages; the note is included in
Copy report text. `window.tasPackInternals` exposes `rpWeights(hours)`,
`rpBaseOdds(hours, halved)`, `rpModelConfig()` and `odds({enabled,hours,halved})`.

**Speedrun note (verified against `pickRpCards`):** For a normal fresh-profile
speedrun, `rp3` has nonzero weight in every bucket up to 48h (only `>48h` sets
it to 0), so throughout a speedrun under 48 effective hours `rp3` can always be
rolled, conditional on an RP roll succeeding. `rp5` only becomes possible above
8 effective hours (`<=12h` bucket onward), i.e. more than ~7 real hours elapsed
on a fresh-profile first pack because of the +1h `HOURS_PER_RUN` credit.
However, `rp4` is **not** gated behind many hours: it is 0 only in the `<=1h`
bucket and has weight 3/27 in `>1h..<=4h`. Because a normal fresh-profile first
pack adds the 1h credit, any positive real elapsed time puts it in the
`>1h..<=4h` bucket, so `rp4` can be rolled in a short speedrun too. Only `rp5`
is gated behind many hours in a normal short speedrun. (In the `>48h` bucket
only `rp4`/`rp5` remain: weights 10/3, rp1/rp2/rp3 = 0.)

## 4. All possible pack cards and example base chances

The table below lists every card the base game can put in a pack (52 card ids:
30 item cards, 6 omega fragments, 7 Bonus Point cards, 4 consumables, 5 Steam RP
cards), each card's rule/weight, and a deterministic Pack Planner estimate of its
chance to appear in one pack. **Example scenario:** 5-card pack, all 30 items and
all 6 omegas unowned (Custom Unlock Settings Select None), day 1 `runShare`,
default beta balance, non-Steam browser, 4,000 simulated packs per column
(`Pack Planner` recomputes the percentages live for the selected card count and
current Shop Scroll Table Unlocked checkboxes). Note that with 30 unowned items
a 5-card pack rolls 3-4 item cards + at least 1 BP card, so omega/consumable
chances can be 0% until enough items are owned; high-odds items are ~30-35% in
their own pack versus ~4-5% in the other packs and ~10-14% in the unbiased
mission pack.

| Card | Type | Rule / weight | Mission | Pack 1 | Pack 2 | Pack 3 | Pack 4 |
|---|---|---|---:|---:|---:|---:|---:|
| El Fuego! (`elFuego`) | Item card | Item unlock · high-odds 8x in Pack 4 | 12% | 4.6% | 5.4% | 4.0% | 30% |
| Hedgehog Suit (`hedgehog`) | Item card | Item unlock · high-odds 8x in Pack 1 | 14% | 35% | 4.9% | 4.9% | 4.7% |
| Jetpack (`rocketeer`) | Item card | Item unlock · high-odds 8x in Pack 1 | 11% | 35% | 4.6% | 5.1% | 4.2% |
| Hero Costume (`superman`) | Item card | Item unlock · high-odds 8x in Pack 1 | 11% | 35% | 5.0% | 4.5% | 4.4% |
| Volcano (`volcano`) | Item card | Item unlock · high-odds 8x in Pack 4 | 12% | 4.3% | 4.7% | 4.5% | 32% |
| Thonderburd 1 (`thunderbird`) | Item card | Item unlock · high-odds 8x in Pack 3 | 12% | 5.1% | 5.1% | 31% | 4.3% |
| Big Bertha (`bigBertha`) | Item card | Item unlock · high-odds 8x in Pack 2 | 12% | 4.7% | 33% | 3.8% | 4.8% |
| Catapult (`catapult`) | Item card | Item unlock · high-odds 8x in Pack 1 | 12% | 34% | 5.0% | 4.7% | 4.2% |
| Orbital Cannon (`orbital`) | Item card | Item unlock · high-odds 8x in Pack 4 | 10% | 4.5% | 4.7% | 4.8% | 32% |
| Bazooka (`bazooka`) | Item card | Item unlock · high-odds 8x in Pack 1 | 12% | 34% | 4.8% | 4.0% | 4.7% |
| Steamshot (`steamLauncher`) | Item card | Item unlock · high-odds 8x in Pack 2 | 12% | 4.8% | 33% | 4.4% | 4.8% |
| Monster Engine (`monsterTruck`) | Item card | Item unlock · high-odds 8x in Pack 3 | 10% | 4.4% | 5.9% | 31% | 4.1% |
| RC Helicopter (`rcCopter`) | Item card | Item unlock · high-odds 8x in Pack 2 | 11% | 4.2% | 32% | 4.1% | 4.3% |
| Solar Turbine (`solar`) | Item card | Item unlock · high-odds 8x in Pack 4 | 12% | 5.1% | 5.4% | 4.7% | 32% |
| Sonic Drive (`sonicDrive`) | Item card | Item unlock · high-odds 8x in Pack 4 | 11% | 5.0% | 4.3% | 4.4% | 31% |
| Torpedo (`torpedo`) | Item card | Item unlock · high-odds 8x in Pack 3 | 11% | 5.5% | 4.8% | 31% | 4.5% |
| Multi Jumps (`multiJump`) | Item card | Item unlock · high-odds 8x in Pack 2 | 12% | 4.7% | 33% | 5.2% | 4.0% |
| Propellers (`propellerBoost`) | Item card | Item unlock · high-odds 8x in Pack 2 | 12% | 5.0% | 34% | 4.1% | 4.3% |
| Bug-Drive (`recurringBoost`) | Item card | Item unlock · high-odds 8x in Pack 3 | 12% | 4.7% | 4.9% | 31% | 4.3% |
| Rocket Boost (`rocketBoost`) | Item card | Item unlock · high-odds 8x in Pack 3 | 12% | 4.8% | 4.5% | 31% | 4.7% |
| Steam Booster (`steamBoost`) | Item card | Item unlock · high-odds 8x in Pack 2 | 11% | 5.2% | 33% | 4.7% | 4.4% |
| Dubstep Drive (`dubstepDrive`) | Item card | Item unlock · high-odds 8x in Pack 1 | 11% | 33% | 4.6% | 5.0% | 4.2% |
| Pingu Balloon (`balloonBoost`) | Item card | Item unlock · high-odds 8x in Pack 1 | 11% | 34% | 4.8% | 3.9% | 4.3% |
| Fuel Canister (`extraFuel`) | Item card | Item unlock · high-odds 8x in Pack 3 | 11% | 3.9% | 4.5% | 30% | 4.2% |
| Money Turbine (`moneyTurbine`) | Item card | Item unlock · high-odds 8x in Pack 4 | 12% | 4.5% | 4.7% | 5.0% | 31% |
| Dark Matter (`negativeMass`) | Item card | Item unlock · high-odds 8x in Pack 4 | 12% | 5.0% | 5.5% | 4.7% | 32% |
| Tater Reactor (`potatoStage`) | Item card | Item unlock · high-odds 8x in Pack 3 | 11% | 4.9% | 4.9% | 32% | 4.4% |
| Spearhead (`spearhead`) | Item card | Item unlock · high-odds 8x in Pack 4 | 12% | 4.6% | 5.5% | 4.8% | 31% |
| Fuel Additive (`fuelAdditive`) | Item card | Item unlock · high-odds 8x in Pack 3 | 12% | 4.0% | 5.3% | 31% | 4.2% |
| Slick Spray (`slickSpray`) | Item card | Item unlock · high-odds 8x in Pack 2 | 12% | 4.1% | 34% | 4.1% | 4.5% |
| Omega Balloon fragment (`omegaBalloon`) | Omega fragment | Omega fragment · unique per pack · max 2 (<12 cards) or 3 (12-card pack) | 0% | 0% | 0% | 0% | 0% |
| Omega Boosters fragment (`omegaBoosters`) | Omega fragment | Omega fragment · unique per pack · max 2 (<12 cards) or 3 (12-card pack) | 0% | 0% | 0% | 0% | 0% |
| Omega Brick fragment (`omegaBrick`) | Omega fragment | Omega fragment · unique per pack · max 2 (<12 cards) or 3 (12-card pack) | 0% | 0% | 0% | 0% | 0% |
| Omega Coil fragment (`omegaCoil`) | Omega fragment | Omega fragment · unique per pack · max 2 (<12 cards) or 3 (12-card pack) | 0% | 0% | 0% | 0% | 0% |
| Omega Rocket fragment (`omegaRocket`) | Omega fragment | Omega fragment · unique per pack · max 2 (<12 cards) or 3 (12-card pack) | 0% | 0% | 0% | 0% | 0% |
| Omega Shuttle fragment (`omegaShuttle`) | Omega fragment | Omega fragment · unique per pack · max 2 (<12 cards) or 3 (12-card pack) | 0% | 0% | 0% | 0% | 0% |
| 10 Bonus Points (`bp0`) | Bonus Points | BP budget roll · duplicates allowed | 0% | 0% | 0% | 0% | 0% |
| 25 Bonus Points (`bp1`) | Bonus Points | BP budget roll · duplicates allowed | 1.3% | 0.8% | 1.0% | 1.0% | 0.9% |
| 50 Bonus Points (`bp2`) | Bonus Points | BP budget roll · duplicates allowed | 32% | 32% | 32% | 32% | 32% |
| 100 Bonus Points (`bp3`) | Bonus Points | BP budget roll · duplicates allowed | 71% | 73% | 71% | 73% | 72% |
| 150 Bonus Points (`bp4`) | Bonus Points | BP budget roll · duplicates allowed | 30% | 29% | 30% | 29% | 29% |
| 250 Bonus Points (`bp5`) | Bonus Points | BP budget roll · duplicates allowed | 0.5% | 0.7% | 0.9% | 0.5% | 0.4% |
| 500 Bonus Points (`bp6`) | Bonus Points | BP budget roll · duplicates allowed | 0% | 0% | 0% | 0% | 0% |
| Earninator (Consumable) (`consumable1`) | Consumable | Consumable slot · 25% each of 4 · duplicates allowed | 4.3% | 4.5% | 4.8% | 4.5% | 4.4% |
| Floatifier (Consumable) (`consumable2`) | Consumable | Consumable slot · 25% each of 4 · duplicates allowed | 4.7% | 4.5% | 4.6% | 4.2% | 5.1% |
| Speedifier (Consumable) (`consumable3`) | Consumable | Consumable slot · 25% each of 4 · duplicates allowed | 4.3% | 4.5% | 5.3% | 4.5% | 4.5% |
| Smashifier (Consumable) (`consumable4`) | Consumable | Consumable slot · 25% each of 4 · duplicates allowed | 4.1% | 4.7% | 4.4% | 4.7% | 4.4% |
| 5 Sardines (rp1) (`rp1`) | Steam RP card | Steam login only · hours-since-last-RP odds · duplicates possible | Steam only | Steam only | Steam only | Steam only | Steam only |
| 10 Sardines (rp2) (`rp2`) | Steam RP card | Steam login only · hours-since-last-RP odds · duplicates possible | Steam only | Steam only | Steam only | Steam only | Steam only |
| 15 Sardines (rp3) (`rp3`) | Steam RP card | Steam login only · hours-since-last-RP odds · duplicates possible | Steam only | Steam only | Steam only | Steam only | Steam only |
| 25 Sardines (rp4) (`rp4`) | Steam RP card | Steam login only · hours-since-last-RP odds · duplicates possible | Steam only | Steam only | Steam only | Steam only | Steam only |
| 50 Sardines (rp5) (`rp5`) | Steam RP card | Steam login only · hours-since-last-RP odds · duplicates possible | Steam only | Steam only | Steam only | Steam only | Steam only |

## 5. Forcing cards — Pack Planner

Location: inside the Day Planner panel, below `DAY action builder`, a separate
collapsible `<details id="packPlanner">` section titled **Pack Planner** (same
style as the DAY action builder). It contains:

- `#packForceEnabled` checkbox **Enable forced cards (non-stock)** — off by
  default; packs use stock base-game rolls until explicitly enabled. The warning
  text explains that forcing cards / overriding count is non-stock.
- `#packForcePack` pack selection menu: Pack 1 (leftmost), Pack 2, Pack 3,
  Pack 4 (rightmost), Mission pack (single pack, opens via slot 1; internal
  slot 0).
- `#packForceCount` **Cards in pack** (1-12, default 5). When the selected pack
  is opened the forced count overrides the mode's normal card count.
- `#packForceSlots` per-slot force menus (Slot 1..N), each defaulting to
  **Auto (base random)** with all 52 cards grouped by category; duplicate BP /
  consumable / RP cards can be placed in multiple slots.
- `#btnPackAddLine` **Add Pack Line** — appends a generated planner line with
  the current Pack Planner snapshot to `#plannerText`, analogous to
  `#btnDayAddLine` Add DAY Line:
  `open pack <slot> {"forceEnabled":true,"forcePack":1,"cardCount":5,
  "forcedCards":["elFuego","","","",""]}`. `slot` is `1-4` (for the Mission pack
  option `forcePack:0`, the line opens slot 1); `forceEnabled` is the
  `#packForceEnabled` state; `forcePack`, `cardCount` and `forcedCards` are the
  current pack/count/forced-slot snapshot. `#packLineImmediateContinue`
  **Immediate continue** adds `"immediateContinue":true` to the generated line
  (and the shorthand `open pack <slot> immediate continue` is also accepted).
  `buildPackLine()`/`addPackLine()` are exposed on `window.tas`; Add Pack Line
  refuses to add an invalid enabled formation. Because every line contains its
  own force snapshot, multiple pack lines in a plan can each have different
  forced results; bare `open pack <slot>` without JSON remains supported and
  falls back to the current Pack Planner global force state.
- `open pack <slot> [{json}]`: JSON keys accepted by `parseOpenPackLine`:
  `forceEnabled` (alias `enabled`), `forcePack` (alias `pack`, 0-4),
  `cardCount` (alias `count`, 1-12), `forcedCards` (aliases `cards`/`forced`,
  array; empty/`auto` = auto slot), `immediateContinue` (aliases
  `immediate_continue`/`immediate`, boolean); unknown token options after a bare
  slot fail with `open pack unknown options: ...`, bad JSON with `open pack JSON
  error: ...`, bad slot with `open pack <slot> requires slot 1-4 ...`. Before
  opening, `runPackOpenCommand(slot, {forceConfig, immediateContinue})` resolves
  `forceConfig` from the line (or the global Pack Planner state for a bare
  slot), validates it against the current unowned table state when its
  `forcePack` matches the target (`forcePack:0` for a mission pack), and sends
  that line's spec to the SWF via `TAS_pack("force", ...)` (including a disabled
  spec when the line has `forceEnabled:false`, so a previous line's force config
  cannot leak into the next pack line).
- **Immediate continue**: the line passes `immediate=1` as the second argument
  of `TAS_pack("open", slot, immediate)` (`tasPackOpen(slot, immediate)` ->
  `tasOpenSlot(slot, immediate)` sets `_tasImmediateContinue`). In the SWF
  `selectPack` skips the selected-pack selection tween and calls
  `selectFinished` immediately; `selectFinished` sets `_packBrightness = 1` to
  skip the brightness ticks; `tickBrightness` calls `generateCards` on the next
  tick; `generateCards` applies card effects/saves as normal but skips all card
  deal tweens and sets `_tasFinalArmed = true` (and clears the 250 ms final-click
  guard timer) right after generation. The planner then polls at 10 ms and
  immediately calls the stock `TAS_pack("continue")` final click without waiting
  for card display; after the final pack (`left=1`) it briefly waits for the
  stock transition to `screen=menu` and reports `immediateContinue=1 | screen=menu`,
  so a new `START` command can be run. If an earlier booster remains
  (`boostersLeft>0`, `left=0`), stock `offerNextBooster` shows the next pack
  selection instead. **Default behaviour (immediateContinue false/omitted):**
  the line opens the pack, waits for cards to finish dealing (`phase=cards`,
  `finalArmed=1`), syncs the unlock table, and **does not call continue** — it
  leaves the packed card screen displayed awaiting Continue (`TAS_pack state`
  active=1, phase=cards, finalArmed=1, canContinue=1, leftScreen=0; success
  status ends `| continued=0 | awaitingContinue=1` and omits
  left/immediateContinue/screen). A following `open pack` line auto-continues a
  previously finished card screen first so it can reach the next pack selection
  if one exists; if no next selection is available (e.g. a non-mission screen's
  last pack) it fails `Previous opened pack was continued but no next pack
  selection is available`. So the checkbox now has a visible semantic effect:
  unchecked stops on the card reveal screen; checked skips the reveal/waits and
  continues instantly (returning to main menu after the final pack).
- `#packChanceTable` table of all 52 cards with Type, Rule/weight, Pack 1..4 and
  Mission chance columns and a **Per-card force** select (`— not forced` or
  `Force in Slot 1..N`) that assigns that card to a slot.
- `#packForceStatus` / `#packForceValidation` status and validation lines,
  **Apply force config** (`#btnPackForceApply`), **Clear force**
  (`#btnPackForceClear`), **Model Steam RP (Sardines) odds**
  (`#packRpModelEnabled`, off by default), `#packRpHours` effective
  hours-since-last-RP input (0-240, default 1), `#packRpHalved`
  after-booster/second-of-run x0.5 checkbox, `#packRpModelInfo` live model
  summary, `#packRpModelNote` Steam-RP/speedrun explanation,
  `#packReport` **Pack & Unlock Report** text with Copy report text button
  (`#btnPackReportCopy`, also copies the RP model note/info), and
  `#packOddsNote` describing the current odds estimate assumptions (non-Steam
  `Steam only` or Steam RP model ON with effective hours/bucket).
- Persistence: `localStorage` key `ltf3_tas_pack_force_v1` stores
  `{enabled, pack, count, forced:[cardId|null,...]}`. The config is applied to
  the SWF on every change, on bridge connect / profile setup, and before planner
  pack opening.
- JS helpers: `window.tasPackInternals` (`getForcedConfig()`,
  `validateForced(state)`, `applyForcedConfig(opts)`, `setForceState(patch)`,
  `odds()`, `refreshOdds()`, `cardCatalog()`), plus
  `window.tas.tasPackCall(action, a, b, c)` and `window.tas.openPack(slot, opts)`.

### Validation rules (base-game feasibility)

Both JS (`validatePackForceFormation`) and the SWF (`CardOdds.tasApplyForcedCards`)
reject invalid formations. Examples:

- **Duplicate item cards in one pack** are rejected: `Duplicate item card in one
  pack: elFuego (base game picks unique item cards per pack)` — the base game
  cannot unlock El Fuego twice from the same pack.
- **Duplicate omega fragments** are rejected: `Duplicate omega fragment in one
  pack: ...`.
- **Already-owned items / unlocked omegas** are rejected: `Item is already
  owned: ...` / `Omega item is already unlocked: ...`.
- **Too many item cards / omega cards / consumables / RP cards** are rejected
  with the base maximum for the pack size/unowned pool (`Too many item cards
  forced (...) ... base game max is ...`).
- **Impossible category combinations** are rejected (`Forced formation is not
  achievable in the base game for a N-card pack ...`), e.g. forcing 1 item + 4
  BP cards in a 5-card pack with 30 unowned items (base game must roll 3-4 item
  cards). The checker enumerates the base item-count range, BP base-count range,
  `loc6` 1/2 roll, omega cap and consumable cap to decide whether the requested
  formation is achievable.
- Unknown card ids are rejected.
- If validation fails in the UI, `#packForceValidation` shows the red error and
  the SWF config is sent disabled (`force=0`), so stock packs remain unchanged.
  If an invalid config reaches the SWF directly (e.g. via raw `TAS_pack force`),
  `tasApplyForcedCards` leaves the base random cards untouched, sets
  `forceApplied=0` and `forceError=<reason>` in `TAS_pack state`, and
  `open pack <slot>` reports the force error / fails that planner line.

### Force config transport and SWF state

- `TAS_pack("force", "enabled;pack;count;card1,card2,...")` (alias `config`)
  calls `CardOdds.tasSetForceConfigFromString` and returns
  `ok|force=0/1|pack=N|count=N|forced=N`. `clearforce` calls
  `CardOdds.tasClearForceConfig()`.
- `CardOdds.tasApplyForcedCards` runs after the normal `pickCards` only when
  forcing is enabled, the pack slot matches (`param2 == tasForcePack`), and the
  slot/config is non-empty. It plans a feasible target category vector closest
  to the base roll, places forced cards in their positions, fills auto slots
  preserving base rolls when possible, then writes the final cards to
  `pickedCards[0..count-1]` and sets `tasLastForceApplied=1`.
- `EndGameScreen.generateCards` overrides `param1` with `CardOdds.tasForceCount`
  when forcing is enabled and the slot matches, and records
  `tasLastCards`, `tasLastCardCount`, `tasLastPackSlot`, `tasLastForceApplied`,
  `tasLastForceError` for state queries.
- `TAS_pack("state")` returns `ok|active=1|phase=info/select/opening/dealing/cards/leaving|slots=...|selectedSlot=...|missionPack=...|boostersLeft=...|cardsGenerated=...|finalArmed=...|leftScreen=...|canContinue=...|lastCards=...|lastCardCount=...|lastPackSlot=...|forceApplied=...|forceError=...|totalGamesFinished=...|packsOpened=...`
  (or `ok|active=0|phase=none` when no EndGameScreen instance). Additional
  actions: `open <1-4>`, `continue|final|next`, `speed` (stock speed-up),
  `force|config <spec>`, `clearforce`.

### Planner command: `open pack <slot>`

`open pack <1-4>` (1 = leftmost, 4 = rightmost) is a live planner line that
opens the selected reward pack after a game-ending day:

- After a `DAY` line that ends the game, the planner's post-DAY wait now returns
  when `TAS_shop("state")` reports `screen=endgame` and `TAS_pack("state")`
  reports `active=1` (status mentions "reached End Game pack screen"), instead of
  waiting only for the shop.
- `runPackOpenCommand(slot)` waits up to 15 s for the EndGame screen, checks the
  force config for the target pack (mission pack uses internal slot 0), calls
  `TAS_pack("open", slot)` (handling the first-game info screen automatically),
  accelerates with the stock `TAS_pack("speed")` path, waits until the card
  spread is finished (`phase=cards`, `finalArmed=1`), calls
  `TAS_pack("continue")`, and then calls `syncUnlockTableFromGame` so naturally
  unlocked items/omegas are reflected in the Shop Scroll Table checkboxes.
- Success status:
  - default (no immediateContinue): `OPEN PACK <slot> OK: Pack <slot> |
    cards=<csv> | forced=applied|no | boostersLeft=<n> | continued=0 |
    awaitingContinue=1` (card screen left open awaiting Continue).
  - immediate: `OPEN PACK <slot> OK: Pack <slot> | cards=<csv> |
    forced=applied|no | boostersLeft=<n> | left=0/1 | immediateContinue=1 [|
    screen=menu]`.
  Mission pack reports `mission pack (internal slot 0, opened via slot <slot>)`.
  If the SWF reports `forceError`, the line fails with `Forced card formation
  was not applied: <reason> (base random cards were used: <cards>)`.
- Invalid slot syntax (`open pack 5`, `open pack x`) fails before calling the
  SWF with `open pack <slot> requires slot 1-4 (1 = leftmost pack, 4 = rightmost)`.
- `open pack` can also be run standalone (no `START`) while the EndGame screen
  is already open (`window.tas.openPack(slot)` is the JS wrapper). A default
  line stops on the opened card screen (awaiting Continue); an immediate line
  continues immediately, leaving to the next pack-selection screen if boosters
  remain or to the stock unload/main-menu transition after the final pack
  (`left=1`, `screen=menu` with fast transitions).

## 6. Shop Scroll Table unlock checkbox sync (related change)

- The Shop Scroll Table now lists the 92 visible shop items in the same order
  as the game's default price-sorted BuyBar (`TAS_profile("shoplist", type,
  "all")`; the SWF filters hidden entries and sorts with the ScrollList cost
  comparator). Verified row-for-row equality with `shoplist all` for all four
  slots (24 body / 18 launcher / 24 stage / 26 boost).
- The **Unlocked** column shows a checkbox only for the 52 items that are not
  unlocked by default (unlockable Registry entries); always-available items show
  `default`. Checking/unchecking applies Custom Unlock Settings immediately.
- `TAS_profile("unlocked")` reports the game's actual unlocked item ids
  (`ContentUnlocking.IdIsUnlocked` over body/launcher/stage/boost). At the start
  of every planner `START` (`plannerRun` before `applyProfileSetup`), the JS
  calls `syncUnlockTableFromGame({silent:true})`: it reads `unlocked`, corrects
  every unlockable table checkbox (and persisted Custom Unlock Settings /
  modal list) to match the game, re-renders, and then sends the corrected
  selection through the normal `TAS_profile("unlocks", ...)` path. This works
  for items unlocked naturally by a pack because the SWF keeps unique original
  item keys (see section 1.7); after every `open pack` line the same sync runs
  automatically.

## 7. Verification summary (2026-12-16)

- `test-pack-smoke.js` (production SWF): UI Pack Planner exists with summary
  `Pack Planner`, 52 card rows, headers Card/Type/Rule / weight/Pack 1/Pack 2/
  Pack 3/Pack 4/Mission/Per-card force, 5 slot selects at default count 5, 52
  per-card force selects, report text contains `Item card unlocks`; 92 scroll
  rows in exact `shoplist all` order (mismatch index -1), 52 unlock checkboxes
  and 40 `default` cells; `TAS_pack state` = `ok|active=0|phase=none`; no page
  errors.
- `test-pack-e2e.js` (built SWF with a temporary `testendgame` test hook to
  load the stock EndGameScreen; hook removed from the final production SWF):
  - Odds after Select None: e.g. El Fuego Pack 4 30% vs Pack 1 4.6%, Hedgehog
    Pack 1 34.7% vs Pack 2 4.9%.
  - Force UI: Pack 1, 5 cards, slot 1 `elFuego` -> status `force: ON · Pack 1
    (leftmost), 5 card(s), forced: slot1=elFuego`, validation `Formation OK`,
    warning visible, localStorage saved.
  - `Start 200k 1 fast` / `Launcher buy slingshot`, then EndGame info screen,
    planner `open pack 1` -> `OPEN PACK 1 OK: Pack 1 | cards=elFuego,bp4,
    rocketeer,propellerBoost,dubstepDrive | forced=applied | boostersLeft=0 |
    left=1`; game unlocked ids `rocketeer,elFuego,dubstepDrive,propellerBoost`;
    Shop Scroll Table checkboxes auto-checked for those four, El Fuego row shows
    checkbox checked and row 8.
  - Bypassed table with a direct `TAS_profile("unlocks", current + hedgehog)`;
    before next `START` Hedgehog checkbox was unchecked; after `START` it was
    checked and game still had hedgehog (plus natural unlocks).
  - Next EndGame screen `open pack 1` with stale force `elFuego`: JS validation
    rejected before opening (`Pack Planner forced formation rejected: Item is
    already owned: elFuego`) and pack stayed `phase=select`.
  - Valid Pack 2, 12-card override with `spearhead`: `OPEN PACK 2 OK: Pack 2 |
    cards=spearhead,extraFuel,multiJump,bp2,bp2,slickSpray,omegaBalloon,bp3,
    monsterTruck,superman,rcCopter,bigBertha | forced=applied` (12 cards,
    chosen card present).
  - Direct raw SWF duplicate force `1;1;5;volcano,volcano,,,` + `TAS_pack open 1`:
    base random cards were kept, `forceApplied=0`, `forceError=Duplicate item
    card in one pack: volcano (base game picks unique item cards per pack)`.
  - No page errors.
- `test-rp-model.js` (Pack Planner Steam RP model): default off shows all RP
  cells `Steam only` and note text; enabling with effective hours=1.5 shows
  `#packRpModelInfo` bucket `> 1h .. <= 4h`, `rpOdds=0.292`, weights
  `2/12/10/3/0`, cells rp1 1.8% / rp2 12% / rp3 9.7% / rp4 2.6% / rp5 0% (so
  rp4 is rollable in a short speedrun bucket, rp5 not yet); hours=1 (`<=1h`)
  gives rp4/rp5 0%; hours=2 with halved gives `rpOdds=0.161 (x0.5)` and roughly
  half chances; hours=10 (`>8h..<=12h`) gives rp5 5.3%; hours=60 (`>48h`) gives
  rp1/rp2/rp3 0% and rp4/rp5 positive; `rpWeights`/`rpBaseOdds` match the
  decompiled table; no page errors.
- `test-pack-lines.js` (temporary test hook build removed from final SWF):
  covers `#overlevelsOff` default unchecked -> `TAS_profile state`
  `bonusUpgrades=On|overLevels=1|bonusBuffs=1`, checked -> `Off|0|0`,
  `set bonusupgrades "Over-levels only"` -> `Over-levels only|1|0`, uncheck ->
  `On|1|1`; UI `Add Pack Line` with slot1/pack1/elFuego/5 cards and
  `Immediate continue` checked emits `open pack 1 {"forceEnabled":true,
  "forcePack":1,"cardCount":5,"forcedCards":["elFuego","","","",""],
  "immediateContinue":true}` and `parseOpenPackLine` parses it to enabled pack1
  count5 forced elFuego immediate true (unchecked line has no immediate
  `true`; manual tokens `open pack 2 immediate continue`, JSON alias fields,
  bad slot/JSON/tail errors verified). After Start + testendgame: duplicate
  forced line fails with `Pack Planner forced formation rejected: Duplicate
  item card in one pack: elFuego ...` and opens no pack; changing the global
  Pack Planner force state to disabled does not affect the embedded line, which
  opens forced Pack1 elFuego with `forced=applied | immediateContinue=1 |
  screen=menu` (shop state screen=menu after), unlock table updated, and
  `Start 200k slot2 fast` succeeds from the returned main menu. A second
  generated line with different embedded config (Pack2, 12 cards, an unowned
  forced item, immediate continue) opens 12 cards containing the chosen item
  with `forced=applied | immediateContinue=1 | screen=menu` after a fresh
  testendgame screen.
- `test-pack-lines-fix.js` (temporary test-hook build, hook removed; production
  SWF unchanged): verified the immediate-continue fix end to end. Generated
  unchecked line (`... "immediateContinue"` omitted -> parsed false) opened
  Pack 1 (`elFuego,bazooka,bp3,rocketeer,dubstepDrive`, `forced=applied`,
  `continued=0 | awaitingContinue=1`) and left `TAS_pack state`
  `active=1 phase=cards selectedSlot=1 boostersLeft=0 cardsGenerated=5
  finalArmed=1 leftScreen=0 canContinue=1` with `TAS_shop state
  screen=endgame` (not main menu); manual `TAS_pack continue` returned
  `left=1` and shop state `screen=menu`. A subsequent fresh testendgame screen
  + generated immediate line (still-unowned `volcano`, global force state
  disabled to prove embedded line config applies) returned
  `OPEN PACK 1 OK: Pack 1 | cards=volcano,thunderbird,bp3,balloonBoost,superman
  | forced=applied | boostersLeft=0 | left=1 | immediateContinue=1 |
  screen=menu`; `TAS_pack state` `active=0 phase=none`, `TAS_shop state`
  `screen=menu`, and `Start 200k slot2 fast` succeeded from that menu. Another
  immediate line (Pack 2, 12 cards, forced `spearhead`) opened 12 cards with
  `immediateContinue=1 | screen=menu`. Duplicate force line rejected before
  opening. No page errors.
- Regression tests on the production SWF: `test-overlevels-line-smoke.js`
  (overlevels `On|1|1` -> `Off|0|0` -> `Over-levels only|1|0` -> `On|1|1`; Add
  Pack Line/Immediate JSON generation + parse; no page errors),
  `test-unlock-scroll.js` (Custom Unlock Settings 52 items, Select None
  10/10/10/10 shoplist, only El Fuego 11 body, Select All 24/18/24/26, scroll
  table Unlocked/Row/Auto scroll values), `test-realistic-quick.js` (Start 200k
  1 fast / buy coil / upgrade 1 / sell all 0-frame ok, realistic 2-frame
  actions), `test-pack-smoke.js`; no page errors.
