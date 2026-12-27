# Independent QA — Campaign Polish Candidate `a7b4538` (`fix/campaign-quest-polish`)

23 December 2026 | Antigravity High (Independent QA) | Plague Invader 1.0.38 (56) | Windows LuaJIT 2.1.1795877850

[Checkpoint register](CHECKPOINTS.md) | [Campaign audit](CAMPAIGN.md) | [Prior QA on `56e6eee`](CAMPAIGN-QA-56e6eee.md) | [Save & economy QA](SAVE-ECONOMY-QA.md)

Reviewed on a clean exported snapshot of local branch `fix/campaign-quest-polish` at `a7b45380a3aff4dabe8d759625483811f4f84c16` (tree `9755a63f0eb9ca1471f1d199d06440a60221d327`), built on `56e6eee7a72d4e4f5f51f025a34c6f6a3e957c82` (Build 7 baseline `85c137b28443173649fb5a5334bbeb3e7313d60b`, GitHub `1678bed`). Covers three one-fix commits:
- `83b2dd3` — **Q2.7**: expose `api.assemble(rewards)` in `Server.lua` and route AFK tickets (`Bag.lua`) through it.
- `84cbdef` — **Q1.3b**: use `api.openSlots()` directly in `Tasks.lua:70`.
- `a7b4538` — **Q4.1**: floor `count` and pass `api.event("arena", count)` in `Arena.lua:237, 249`.

Synthetic saves only. No repository edits, pushes, merges, APK builds, or signing were performed.

## Environment verdicts

| Environment | Verdict | Evidence |
| --- | --- | --- |
| Diff / SHA & test-integrity audit (`56e6eee..a7b4538`, 7 files, +102/-16) | **PASS** | `a7b4538^{tree}` == `9755a63f0eb9ca1471f1d199d06440a60221d327`; strictly additive regressions (`test/afk_fragments.lua` +49/-0, `test/arena.lua` +33/-0, `test/old_save_quests.lua` +3/-0); 0 weakened or deleted assertions |
| Full simulator suite (`test/run_all.sh`) | **PASS** | **69/69** (`rc=0`, `ready=1`, `nodiag=0`, `fail=0`, `err=0` on every case) |
| Build 7 independent adversarial suite (`adv_b7.lua`) | **PASS** | **48/48** (`0 failed`) |
| Independent negative & edge-case QA | **PASS** | **36/36** (`0 failed`, 0 error lines in offline log) |
| Cold-reload subprocess (fresh LuaJIT process) | **PASS** | **4/4** (`0 failed`, 0 error lines in offline log) |
| Android device / APK / real save upgrade | **NOT RUN** | Simulator-only scope; no APK built or signed |

**Result: 0 regressions, 0 new defects.**

## Independent check matrix

| ID | Verdict | Detail |
| --- | --- | --- |
| `Q2.7-rate-3-3` | PASS | Stage `3-3` chip `30004` rate=`3816`/h, `synthesisItem=8`, `synthesisCount=600` |
| `Q2.7-frag-ticket-10021..10026` (6 checks) | PASS | All 6 fragment tickets (1h/2h/6h/8h/12h/24h) with `137` seed remainder: `rc=1`, ticket consumed, `whole=6/12/38/51/76/152`, exact remainder `353/569/233/65/329/521` in `S.items[30004]`, zero raw `Chapter_Chip` in `rewardList` |
| `Q2.7-stage-1-1` & `1-2` | PASS | Early stages fall back via `perHour` to first stage rate `3600`/h (`whole=6`, `rem=0`, `rc=1`, no raw chips) |
| `Q2.7-sub600-empty-list` | PASS | Sub-600 yield (`123` fragments): `rc=1`, ticket consumed, empty `rewardList`, exact remainder `123` kept, no crash |
| `Q2.7-all-nonfrag-tickets` | PASS | All **24/24** non-fragment AFK tickets (`Item_Use`, `effectType1=4`) return `rc=1`, consume ticket, and return exact expected reward without drop or duplication |
| `Q2.7-assemble-no-double-grant` | PASS | Direct `Api.assemble({{a=10021, b=3}})` on non-currency non-fragment item: `S.items[10021]` `10 -> 13` (no double-grant) |
| `Q2.7-12h-afk-and-main17-gear` | PASS | 12h AFK claim at stage `3-3`: `items=10`, zero raw fragments, gear `0 -> 71`, `bestStack=18` (>=3 for MAIN 17 synthesis) |
| `Q1.3b-neg-3slots-stale6` | PASS | 3 slots in `S.progress.slots` + stale `S.resonanceSlots=6` → MAIN 49 stays `state=1, progress=0` |
| `Q1.3b-neg-3slots-nil` | PASS | 3 slots + `S.resonanceSlots=nil` → MAIN 49 stays `state=1, progress=0` |
| `Q1.3b-pos-6slots-stale1` & `nil` | PASS | 6 slots + stale `1` or `nil` → MAIN 49 `state=2, progress=1` |
| `Q1.3b-pos-progress-nil` | PASS | `S.progress=nil` + `S.resonanceSlots=nil` → no crash, initializes 6 baseline starter slots (`state=2`) |
| `Q4.1-count-5-normal` | PASS | `targetRank=4999, count=5` → `rc=1`, `S.stats.arena=5`, `S.tasks.daily.arena=5`, `arena.used=5`, `timesRemain=15`, `points=10`, `#rewardList=5`, Daily #10007 `state=2` |
| `Q4.1-short-tickets` & `ticket-paid-5` | PASS | With `arena.used=20`: 4 tickets for `count=5` rejected (`rc=0`, 0 stats/daily/points); 10 tickets succeeds (`rc=1`, +5 stats/daily, +10 pts, 5 rewards) |
| `Q4.1-frac-2.5` | PASS | `count=2.5` floors to `2` (`dS=2, dD=2, dU=2, dP=4, rew=2`) |
| `Q4.1-zero`, `neg-3`, `frac-0.5`, `str-abc`, `neg-inf` | PASS | All clamp to `1` (`rc=1`, `dS=1, dD=1, dU=1, dP=2, rew=1`, no NaN) |
| `Q4.1-pos-inf` & `nan-0div0` | PASS | `+inf` and `0/0` (NaN) clamp deterministically to `5` with zero NaN leak (`rc=1, dS=5, dD=5, dU=5, dP=10, rew=5`) |
| `Q4.1-bad-rank-*` (5 cases) | PASS | Invalid `targetRank` (`1`, `rank`, `0`, `nil`, `-5`) all rejected (`rc=0`), 0 stats/daily/used/points change |
| `RELOAD-afk-chip-remainder` | PASS | Fresh LuaJIT process persisted `S.items[30004] == 216` |
| `RELOAD-main49-stays-state1` | PASS | Fresh process: MAIN 49 stays `state=1` despite persisted `S.resonanceSlots=6` with 3 slots |
| `RELOAD-main49-4th-slot-completes` | PASS | Fresh process: unlocking 4th slot (`ProtoID_ResonanceUnlockPos`) advances MAIN 49 to `state=2, progress=1` |
| `RELOAD-arena-counters-persist` | PASS | Fresh process: `S.stats.arena=27`, `S.tasks.daily.arena=27`, Daily #10007 `state=2` |

## Handoff

**CAMPAIGN-B7-POLISH-a7b4538 · Antigravity High (Independent QA) · `56e6eee` → `a7b4538` (tree `9755a63f`, local-only) · Plague Invader 1.0.38 (56) synthetic saves · before: AFK tickets `10021–10026` leaked raw `30004`, stale `S.resonanceSlots=6` with 3 slots falsely completed MAIN 49, 5× quick Arena counted 1 → after: all 3 fixed cleanly with 0 regressions · evidence: diff/tree audit PASS, 69/69 suite PASS, 48/48 `adv_b7` PASS, 36/36 negative QA PASS, 4/4 cold reload PASS, 0 log errors, Android NOT RUN · ruled out: raw chip leakage across all 6 fragment tickets & sub-600 yields, drop/double-grant across all 24 non-fragment AFK tickets & `api.assemble`, 12h AFK / MAIN 17 regression, stale `S.resonanceSlots` bypass or `S.progress=nil` crash, NaN propagation or invalid `targetRank` credit leak, cold-reload loss · next action: owner decides on pushing/PRing `fix/campaign-quest-polish` (`a7b4538`), and selects next priority (Save/Economy P1–P2 hardening or Premium & Perks for unlimited Diamonds).**
