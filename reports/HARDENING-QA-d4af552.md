# Independent QA — Save Integrity & Economy Hardening (`d4af552`)

23 December 2026 | Antigravity High (Independent QA) | Plague Invader 1.0.38 (56) | Windows LuaJIT 2.1.1795877850

[Checkpoint register](CHECKPOINTS.md) | [Baseline Save & Economy QA](SAVE-ECONOMY-QA.md) | [Premium QA `2ea3513`](PREMIUM-QA-2ea3513.md)

Reviewed on a clean exported snapshot of local branch `fix/save-economy-hardening` at `d4af5521d36d4d00631b0c25edbd321a587e6891` (tree `a66b9cc23db1f9fe9966959649e220acf419a46e`), built on verified `feat/premium-diamond-perks` (`2ea35135545b06ecc4130fc2a303ff6f490aa286`). Covers four commits:
- `ce1c930` — Save integrity (`Save.lua`: pre-rotation `parse()` validation, cycle guard, non-finite numeric key guard, Windows `os.rename` portability while preserving POSIX atomicity; `Server.lua`: sparse/minimal save backfill on `Server.Init`).
- `d63f03b` — Economy hardening (`Misc.lua`: `ProtoID_TransformSecretTreasure` client-window direction & validation, `ProtoID_GetHeroRollbackGift` validation; `Bag.lua`: choice box & count validation; `Shop.lua`: atomic batch & strict quantity validation; `Server.lua`: duplicate-ID aggregation in `api.pay`, chapter progress check in `ProtoID_ReceiveChapterBox`; `Welfare.lua`: nil `m.gift` guard; `Profile.lua`: portrait upgrade payment fix).
- `2a1b6d7` — Monotonic daily/weekly reset guards (`Tasks.lua`, `Shop.lua`, `Welfare.lua`, `Misc.lua`, `Server.lua`, `Premium.lua:206`) and `Premium.lua:222` `look()` Double Benefit expiry push.
- `d4af552` — Regressions (`test/save.lua`, `test/hardening.lua`, `test/run_all.sh`).

Synthetic saves only. No repository edits, pushes, merges, APK builds, or signing were performed.

## Environment verdicts

| Environment | Verdict | Evidence |
| --- | --- | --- |
| Diff / SHA / tree audit (`2ea3513..d4af552`, 12 files, +629/-96) | **PASS** | `d4af552^{tree}` == `a66b9cc23db1f9fe9966959649e220acf419a46e`; zero weakened assertions; PI-02 POSIX & Windows survival invariants preserved; `TransformSecretTreasure` matches `wndsecrettreasureexchange.lua.txt:95-102` (`treasureItem`=wanted, `universalItemId`=spent chip); `Profile.lua` portrait upgrade deducts required item |
| Standalone `test/save.lua` (POSIX-replacing & Windows-refusing) | **PASS** | **57,638/57,638** (`28,708` POSIX-replacing + `28,930` Windows-refusing, 0 failed) |
| Full simulator suite (`test/run_all.sh`) | **PASS** | **71/71** (`rc=0`, `ready=1`, `nodiag=0`, `fail=0`, `err=0` on every case, including `hardening` & `premium`) |
| Build 7 independent adversarial suite (`adv_b7.lua`) | **PASS** | **48/48** (`0 failed`) |
| Independent negative QA + cold-reload subprocess | **PASS** | **21/21** negative + **3/3** cold reload (`0 failed`, 0 log errors) |
| Android device / APK / real save upgrade | **NOT RUN** | Simulator + standalone rename matrix only |

**Result: 0 regressions, 0 new defects.**

## Independent verification summary

- **Save Integrity (`SAVE_*`):** 260-level deep nesting refused twice preserving primary & `.bak`; self-loop & 2-node cycle refused cleanly without stack overflow; `±Inf` keys omitted without overwriting `[0]`; minimal `{ heroes = { [101] = ... } }` boots `Server.Init` + `ProtoID_EnterGame` cleanly with backfilled fields (`nextHeroId >= 101`).
- **Economy (`ECON_*`):** `TransformSecretTreasure` valid game-window direction (`251 -> 2004010`) deducts/grants exact counts while 15 bad/reversed/currency/`inf`/`1e15` payloads return `rc=0`; Choice box rejects `chooseCount={999}` and duplicate picks while `5×{5}` and UI `5×{1}` both pay exact 5 boxes; `ShopBuy` rejects 8 invalid quantities and aborts `{limitedItem, overCapHero}` atomically leaving `leftCnt` untouched; `api.pay` aggregates duplicate IDs and rejects negative/table args; `ReceiveChapterBox` enforces chapter completion; `GetHeroRollbackGift` rejects nil/bogus IDs cleanly; nil-gift mail claims cleanly; `ActiveHeadSkin` rejects shortfall and deducts exact item.
- **Clock & Premium (`CLOCK_ROLLBACK_MONOTONIC`, `PREMIUM_DBL_EXPIRE_PUSH`, `COLD_RELOAD_*`):** Rolling clock backward `-86400s` after day+1 claims blocks extra Sign-In, Money Exchange, Daily Task, Shop, and Monthly Card 1 claims; mid-session Double Benefit expiry pushes `ProtoID_RoleMonthFundInfo` once; fresh LuaJIT cold reload preserves backfilled minimal save, balances, and monotonic stamps.
- **Tracked P3 backlog (outside Step 1 file list):** `Arena.lua:17,279`, `Tower.lua:35,98`, `March.lua:31`, `Giant.lua:13`, `GodGun.lua:13`, `DigitalStorm.lua:13`, and `MiniGame.lua:12` still use `day ~= today` (non-blocking; small follow-up if full backward-clock monotonicity is desired across all minigames/towers).

## Handoff

**HARDENING-d4af552 · Antigravity High (Independent QA) · `2ea3513` → `d4af552` (tree `a66b9cc2`, local-only) · Plague Invader 1.0.38 (56) synthetic saves · before: 1 Save P1, 1 Economy P1, 10 P2s, 2 Premium.lua notes → after: all verified fixed with 0 regressions · evidence: `test/save.lua` 57,638/57,638 PASS (POSIX+Windows), `run_all.sh` 71/71 PASS, `adv_b7` 48/48 PASS, 21/21 negative + 3/3 cold reload PASS, 0 log errors, Android NOT RUN · ruled out: PI-02 POSIX/Windows rename regression, TransformSecretTreasure client mismatch, weakened test assertions, cold-reload monotonic state loss · next action: proceed to Step 2 (Premium Phase 2) on top of `d4af552`, then Step 3 (push verified feature branch to GitHub).**
