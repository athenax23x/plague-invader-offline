# Independent QA — Campaign Candidate `56e6eee` (`fix/campaign-quest-flows`)

23 December 2026 | Antigravity High (Independent QA) | Plague Invader 1.0.38 (56) | Windows LuaJIT 2.1.1795877850

[Checkpoint register](CHECKPOINTS.md) | [Campaign audit](CAMPAIGN.md) | [Build 7 independent QA](INDEPENDENT-QA.md) | [Save & economy QA](SAVE-ECONOMY-QA.md)

Reviewed on a clean exported snapshot of local candidate `56e6eee7a72d4e4f5f51f025a34c6f6a3e957c82` (tree `10226ef8edc00b4410cba267735c9e187fd54de1`), built on Build 7 baseline `85c137b28443173649fb5a5334bbeb3e7313d60b` (GitHub `1678bed`, tree `812d6bc80d56919d0f095c73b19f6e7309737ea8`). Covers the three per-bug commits: `fix/quest-old-save-progress` (`dbbcb92`), `fix/afk-fragments` (`542bac2`), and `fix/tower-result-per-fight` (`119986f`). Synthetic saves only. No repository edits, pushes, merges, APK builds, or signing were performed.

## Environment verdicts

| Environment | Result |
| --- | --- |
| Exact SHA & diff audit (`85c137b..56e6eee`, 8 files, +236/-15) | **PASS** — no weakened or discarded assertions; save shapes backward-compatible |
| Full simulator suite (`test/run_all.sh`) | **PASS** — **69/69** (`rc=0`, `ready=1`, `nodiag=0`, `fail=0`, `err=0` on every case, including new `old_save_quests`, `afk_fragments`, and updated `tower`) |
| Build 7 independent adversarial suite (`adv_b7.lua`) | **PASS** — **48/48** (`B3.1` now PASS with `state=2, progress=1`) |
| Independent negative & edge-case QA | **FAIL** — **21 PASS, 2 FAIL** (1 Moderate/P2 in Fix 2 AFK tickets `10021–10026`; 1 Low/P3 in Fix 1 stale `S.resonanceSlots`; all primary bug fixes & Tower negative checks PASS) |
| Cold-reload subprocess (fresh LuaJIT process) | **PASS** — **3/3** (quests/claims, AFK remainders/runes, tower floors) |
| Android device / APK / real save upgrade | **NOT RUN** |

## Findings

### P2 (Moderate) — `Q2.7`: AFK tickets `10021–10026` bypass `assemble()` (`542bac2`)
- **Files:** `mod/lua/Offline/Server.lua:916-949` vs `mod/lua/Offline/Bag.lua:129-131`
- **Cause:** `assemble()` is `local` inside `Server.lua` and runs only on `ProtoID_ChapterReward` and `ProtoID_ChapterQuickly`. Six AFK ticket items in `BaseItem` (`10021` 1h, `10022` 2h, `10023` 6h, `10024` 8h, `10025` 12h, `10026` 24h; `type=7, effectType1=4`) target `effectValueStr = "30004"` (`ITEM_TYPE.Chapter_Chip`, `name=""`, `synthesisItem=8`, `synthesisCount=600`).
- **Reproduction:** At stage `10-10`, grant `S.items[10021] = 1` and `S.items[10026] = 1`, then send `ProtoID_UseItemGift` (`id=10010021, count=1`, then `id=10010026, count=1`).
- **Observed:** `Bag.lua:129-131` grants raw `Chapter_Chip` `30004` directly into `S.items` (`4572` after 1h ticket; `114300` after 24h ticket) and returns nameless `30004` in `rewardList`. A later AFK claim sweeps it, so there is no hard-lock, but AFK tickets leak raw fragments to the bag and reward popup.
- **Suggested minimal fix:** Expose `api.assemble` from `Server.lua` and route `Bag.lua:129-131` AFK-ticket rewards through it.

### P3 (Low) — `Q1.3b`: Inflated stale `S.resonanceSlots` falsely completes MAIN 49 (`dbbcb92`)
- **File:** `mod/lua/Offline/Tasks.lua:70`
- **Cause:** `if kind == 45 then return math.max(S.resonanceSlots or 0, api.openSlots()) end` trusts an inflated `S.resonanceSlots` over the authoritative slot count in `S.progress.slots`.
- **Reproduction:** Seed a synthetic save with only 3 slots in `S.progress.slots` (`< 4` required by MAIN 49) and stale `S.resonanceSlots = 6`, then enter game on MAIN 49.
- **Observed:** `ProtoID_UpdateMainTask` returns `state=2` (`49:2:1`) instead of `state=1`.
- **Suggested minimal fix:** Replace `math.max(S.resonanceSlots or 0, api.openSlots())` with `api.openSlots()`.

### Verified notes (no regression)
- **`Q1.4` (`S.progress = nil`):** Does not crash. `api.openSlots()` calls `Progress.lua:state()`, which initializes 6 starter slots (unchanged from baseline `85c137b`), so MAIN 49 shows `state=2`.
- **Fix 3 (`119986f`, `Tower.lua:154-208`):** `pending[kind]` keyed by `BattleType` cleanly isolates Main Tower (`EMainTower`), Faction Tower (`ECampTower`), Sky Tower (`Camp98Tower`), and Hive (`Camp97Tower`). Two distinct faction camps share `BattleType.ECampTower` because `ProtoID_BattleEnd` carries only `fightType` (client protocol limit, not a regression).
- **`Q4.1` (investigator's unchanged note, `Arena.lua:249`):** Confirmed at runtime that `ProtoID_ArenaAttackTimes(targetRank=20, count=5)` increments `S.stats.arena` by `1` rather than `5`.

## Independent check matrix

| ID | Verdict | Detail |
| --- | --- | --- |
| Q1.1 | PASS | Build 6 save (`S.resonanceSlots=1`, 6 slots) → MAIN 49 `state=2`, claims once → MAIN 50, repeat claim blocked |
| Q1.2 | PASS | Build 6 save (`S.resonanceSlots=nil`, 6 slots) → MAIN 49 `state=2` (`49:2:1`) |
| Q1.3a | PASS | Negative: 3 slots (`<4`) + `S.resonanceSlots=nil` → MAIN 49 stays `state=1` (`49:1:0`) |
| Q1.3b | **FAIL** | Negative (P3/Low): 3 slots (`<4`) + stale `S.resonanceSlots=6` → falsely `state=2` (`Tasks.lua:70`) |
| Q1.4 | PASS | Negative: `S.progress=nil, S.resonanceSlots=nil` → no crash; initializes 6 baseline starter slots (`state=2`) |
| Q1.5 | PASS | Old-save MAIN 42 (`story.group=3`, `stats.heroic=nil`) → `state=2`, `stats.heroic=1`, claims once → MAIN 43, repeat blocked |
| Q1.6 | PASS | Negative: empty/nil `S.story` → MAIN 42 `state=1`; invalid/locked HeroMemory (999999, 301) → 0 credit |
| Q1.7 | PASS | Old-save MAIN 51 (`expedition.fights=2`, `stats.expedition=nil`) → `state=2`, `stats.expedition=2`, claims once → MAIN 52, repeat blocked |
| Q1.8 | PASS | Negative: Daily `#10010` stays `state=1, progress=0` after old-save `countEarlier()` backfill |
| Q1.9 | PASS | Negative: `expedition.fights=0` / `nil` → no crash, MAIN 51 stays `state=1` |
| Q2.1 | PASS | 12h AFK at stage 3-3: 7 fragment kinds → 439 whole items (71 runes), 0 raw `Chapter_Chip` in `rewardList`, exact remainders |
| Q2.2 | PASS | AFK-granted runes at 3-3 synthesize via `ProtoID_RuneUpLv` → completes MAIN 17 (`state=2`) and claims → MAIN 18 |
| Q2.3 | PASS | Legacy Build 6 fragment stack (`need*4 + 7`) converts cleanly on next AFK claim (`got=4, rem=7`) |
| Q2.4 | PASS | Negative: short AFK (`354s`, `298 < 600`) → 0 whole items, exact remainder `298` kept |
| Q2.5 | PASS | Negative: `hangBegin > os.time()` (`+3600s`) → 0 items, no crash, no negative stacks (`rem=5` kept) |
| Q2.6 | PASS | Negative: back-to-back immediate AFK claims (`need*2 + 3`) → first grants `2`, second `0`, remainder stays `3` |
| Q2.7 | **FAIL** | Negative (P2/Moderate): Quick AFK converts cleanly (`quickGot=13, rem=80`), **but** AFK tickets `10021–10026` grant raw `30004` (`4572` / `114300`) bypassing `assemble()` |
| Q3.1 | PASS | Concurrent Main (99) + Faction (1): Main win → `1:0`; Faction win → `1:1` (no swap) |
| Q3.2 | PASS | Negative: concurrent Main win + Faction loss → `2:1` |
| Q3.3 | PASS | Negative: concurrent Faction win + Main loss → `2:2` |
| Q3.4 | PASS | Negative: `pause=1` on Main while Faction runs → Main stays `2`, Faction settles cleanly to `3` (`2:3`) |
| Q3.5 | PASS | Negative: spurious `ProtoID_BattleEnd` with no pending tower fight → 0 advance, no crash (`2:3`) |
| Q4.1 | NOTE | Unchanged `Arena.lua:249`: `ProtoID_ArenaAttackTimes(count=5)` increments `S.stats.arena` by `1` (not `5`) |
| Q5.1 | PASS | Cold reload: MAIN 50 persisted, MAIN 49 repeat claim blocked, `heroic=1`, `expedition=2`, Daily `#10010` stays `1:0` |
| Q5.2 | PASS | Cold reload: AFK remainder (`599`) & runes (`90`) persisted; fresh 1h AFK (`+3038`) assembles `6` items, remainder `37` |
| Q5.3 | PASS | Cold reload: exact tower floors persisted (`camp99=2`, `camp1=3`) |

## Handoff

**CAMPAIGN-B7-56e6eee · Independent QA (Antigravity High) · `85c137b` → `56e6eee` (tree `10226ef8`, local-only) · Plague Invader 1.0.38 (56) synthetic saves · before: B3.1 FAIL, AFK fragment leak blocking MAIN 17, concurrent tower swap → after: 69/69 suite PASS, 48/48 `adv_b7` PASS, 3/3 cold reload PASS, 2 edge-case defects found (`Q2.7` P2 AFK tickets `10021–10026` raw `30004` leak; `Q1.3b` P3 stale `S.resonanceSlots` in `Tasks.lua:70`), Android NOT RUN · evidence: this report (private scripts/logs outside Git) · ruled out: MAIN 42/49/51 old-save regressions, Daily #10010 false credit, normal/short/future/b2b/quick AFK fragment loss/duplication, MAIN 17 synthesis block, Main+Faction tower cross-talk, cold-reload loss · next action: owner decides whether to send the two small follow-up fixes (`Bag.lua` `api.assemble` + `Tasks.lua:70`) to Claude before pushing/PRing `fix/campaign-quest-flows` or accept `56e6eee` as-is with those tracked.**
