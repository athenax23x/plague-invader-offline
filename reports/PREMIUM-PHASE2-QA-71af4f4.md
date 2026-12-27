# Independent QA — Premium Phase 2 (`71af4f4`)

23 December 2026 | Antigravity High (Independent QA) | Plague Invader 1.0.38 (56) | Windows LuaJIT 2.1.1795877850

[Checkpoint register](CHECKPOINTS.md) | [Premium audit](PREMIUM.md) | [Hardening QA `d4af552`](HARDENING-QA-d4af552.md) | [Phase 1 QA `2ea3513`](PREMIUM-QA-2ea3513.md)

Reviewed on a clean exported snapshot of `origin/feat/premium-phase-2` at `71af4f45184437a4b2829eb14cdfca52d811eab5` (tree `d7e726607ea379408339e7f1b5bd97117ab89b96`), built on verified `origin/fix/save-economy-hardening` (`d4af5521d36d4d00631b0c25edbd321a587e6891`). Covers 11 commits (`e868390`, `fd64db1`, `4d7a2a0`, `5c62585`, `2a4f386`, `abd5bba`, `922fa22`, `16553c9`, `19a50bd`, `fbdca26`, `71af4f4`). Synthetic saves only; no repository edits, merges, APK builds, or signing were performed.

**Overall QA Verdict: FAIL — 3 new defects found (1 P1/High, 1 P2/Medium, 1 P3/Low); 0 regressions in existing suites.**

## Environment verdicts

| Environment | Verdict | Evidence |
| --- | --- | --- |
| Diff / SHA / tree audit (`d4af552..71af4f4`, 25 files, +1890/-55) | **PASS** | `71af4f4^{tree}` == `d7e726607ea379408339e7f1b5bd97117ab89b96`; zero weakened assertions; zero real-money SDK/store calls (`ProtoID_GetOrderId` always returns `rc=0`); `CODEMAP.md` cleanly updated |
| Full simulator suite (`test/run_all.sh`) | **PASS** | **72/72** (`rc=0`, `ready=1`, `nodiag=0`, `fail=0`, `err=0` on every case, including `premium_phase2`, `premium`, `hardening`, `crawl_all`) |
| Build 7 independent adversarial suite (`adv_b7.lua`) | **PASS** | **48/48** (`0 failed`, 0 log errors) |
| Standalone `test/save.lua` (POSIX + Windows) | **PASS** | **57,638/57,638** on POSIX and **57,638/57,638** on Windows (`0 failed`) |
| Independent negative & Build 6 migration QA | **FAIL** | **17/19 PASS, 2 FAIL** + cold-boot Build 6 core migration crash (`3 defects` below); `cashCalls = 0` |
| Cold-reload subprocess (fresh LuaJIT process) | **PASS** | **8/8** (`0 failed`, 0 log errors, `cashCalls = 0`) |
| Android device / APK / real save upgrade | **NOT RUN** | Simulator-only pass; no APK built or signed |

## Defects to fix before accepting `feat/premium-phase-2`

### 1. P1 (High) — `CarrierNuclear.lua:197-253`: Cold-boot client Lua crash when settling waiting Titan Core items
- **Error:** `lua error: lua/lua/data/carriernucleardata.lua.txt:56: attempt to index a nil value` (cold boot) and `carriernucleardata.lua.txt:57: attempt to concatenate field 'newpos' (a nil value)` (in-session reload with occupied grid).
- **Cause:** `CarrierNuclear.lua:242-253` runs inside `api.onEnterGame` during `ProtoID_EnterGame`, calling `settle()` → `place()` → `ok("ProtoID_PushCoreUpdate", ...)`. On cold boot, `CarrierNuclearData.coreGrid` is `{}` until the client requests `ProtoID_GetTitanCoreInfo` *after* `ProtoID_EnterGame` (`handlerlogin.lua.txt:278-279`, and only once `CarrierNuclear` is unlocked). `AddGridInfo` indexes `targetGrid[newpos+1].state` on empty `coreGrid` and crashes once per settled core.
- **Reproduction:** Boot a fresh process with a synthetic Build 6 save containing `S.items = { [61001] = 2 }` and send `ProtoID_EnterGame`. Immediately logs 2× `lua error: lua/lua/data/carriernucleardata.lua.txt:56: attempt to index a nil value`.
- **Minimal fix direction:** Suppress `ProtoID_PushCoreUpdate` during `onEnterGame` (the full grid and settled cores arrive via `ProtoID_GetTitanCoreInfo`), and guard mid-session `ProtoID_PushCoreUpdate` when `CarrierNuclearData.coreGrid` is not yet initialized. Add a cold-boot regression with `S.items[61001] = 2`.

### 2. P2 (Medium) — `Bag.lua:134`: Clock-rollback pays out future days of Super Weekly Card (`40104`) and all `DAILY` repeat boxes
- **Cause:** `Bag.lua:134` computes `TimeModel.GetOffDay(box.created, os.time()) + 1`, where `timemodel.lua.txt:352` uses `math.abs(offTime / 86400)`. Setting the clock **backward** `-N` days produces `today = N + 1`, immediately paying out future days (setting clock back `-6d` claims all 7 days of `40104` on Day 1).
- **Reproduction:** Buy Super Weekly Card (`9201`), claim Day 1 (`ProtoID_UseRepeatGift`, `id=10040104`, `rc=1`), roll clock back `-2 days` (`-172800s`), call `ProtoID_UseRepeatGift(id=10040104)` again → returns `rc=1` and grants Days 2 & 3.
- **Minimal fix direction:** Replace `TimeModel.GetOffDay(box.created, os.time()) + 1` with `api.daysSince(box.created) + 1` (signed helper already in `Premium.lua:13`, returning `< 0` on rollback). Add a rollback regression.

### 3. P3 (Low) — `Bag.lua:125`: `ProtoID_UseRepeatGift` crashes with `table index is NaN` on `p.id = 0/0`
- **Error:** `handler ProtoID_UseRepeatGift failed: lua/lua/core/tableextension.lua.txt:70: table index is NaN` (`offline error`).
- **Cause:** `Bag.lua:125` uses `(tonumber(p.id) or 0) - ID` instead of `(api.whole(p.id) or 0) - ID` (used in `ProtoID_UseItemGift` at `Bag.lua:151`).
- **Reproduction:** Call `ProtoID_UseRepeatGift` with `id = 0/0`.
- **Minimal fix direction:** Use `(api.whole(p.id) or 0) - ID` and add a negative `NaN` test.

*(Non-blocking note: sending `ProtoID_BuyWarOrderLevel` directly before `ProtoID_RoleActivityWarOrderInfo` populates `WarOderData.warOrderMaps[id]` hits stock client `waroderdata.lua.txt:220: attempt to index a nil value`; not reachable via normal UI since `WndWarOderMain` fetches info first.)*

## Verified PASS controls

- **First Top-Up / Great Offers / Fancy Gifts (56, `FirstOffers.lua`):** All 4 offers (`1001`, `1011`, `2001`, `2011`) unlock with Diamonds (`cashCalls=0`), pay real V EXP (`+600/+1000/+1500/+2200/+3000`), reject out-of-order/mismatched/duplicate/malformed IDs and early day claims.
- **Monthly & Growth Funds (140/141, `Funds.lua`):** Pre-buy/unreached/duplicate/invalid claims refused; Monthly Fund 28-day lifecycle + clock rollback hold PASS; Growth Fund common+paid tiers claim once.
- **Packs, Super Weekly Card, Piggy Bank, Campaign Packs (`Packs.lua`, `Activities.lua`):** Pack limits & One-Tap Perk gating PASS; Piggy Bank gating PASS; `WndConditionGiftPack` renders all 9 diamond rows with **0 `comconditiongiftpack.lua:260` crash** and restores `payId`; `api.period` valid across Jan 1 / Dec 31 / Sunday boundaries.
- **War Order Passes (`Passes.lua`):** Auto-lists when mode opens (`openSky`), 1-lane & 2-lane unlock/claim once, invalid stage/lane/locked Hive Tower (`9311`) refused.
- **Core Modules `37150–37158` (`Bag.lua`, `CarrierNuclear.lua`, `EventShop.lua`):** All 9 in Tab 408; stacked opens convert cleanly to Titan Cores and block excess; direct `UseItemGift` blocked.
- **7 remaining monotonic clock guards (`922fa22`):** Arena, Tower (`instantWins`), March, Giant, GodGun, DigitalStorm, and MiniGame all hold day+1 counters after `-86400s` rollback.
- **Cold reload (8/8 PASS):** All Phase 2 states persist cleanly across fresh LuaJIT process restart with post-reload duplicate-claim protection (`cashCalls=0`, 0 log errors).

## Handoff

**PREMIUM-PHASE-2-QA · Antigravity High (Independent QA) · `d4af552` → `71af4f4` (tree `d7e72660`, pushed on `origin/feat/premium-phase-2`) · Plague Invader 1.0.38 (56) synthetic Build 6/7 saves · before: unreviewed Phase 2 candidate → after: FAIL with 3 targeted defects (P1 `CarrierNuclear.lua` cold-boot `PushCoreUpdate` crash before `GetTitanCoreInfo`; P2 `Bag.lua:134` `GetOffDay` `math.abs` rollback exploit on `40104`/daily repeat boxes; P3 `Bag.lua:125` `NaN` crash in `UseRepeatGift`), 0 regressions in existing suites · evidence: `run_all.sh` 72/72 PASS, `adv_b7` 48/48 PASS, `test/save.lua` 57,638/57,638 PASS (POSIX+Windows), cold reload 8/8 PASS, negative QA 17/19 + `repro_b6_core` reproduced all 3 defects (`cashCalls=0`, Android NOT RUN) · ruled out: real-money SDK triggers, `comconditiongiftpack.lua:260` crash, weakened test assertions, Phase 2 reload data loss, 7-mode monotonic clock resets · next action: Claude Code Cloud creates a follow-up fix branch from `origin/feat/premium-phase-2` (`71af4f4`), fixes the 3 defects with regressions, verifies full suite (`72/72`, `test/save.lua`, `adv_b7`), and updates `docs/claude-cloud-handoff` for re-QA / owner PR approval.**
