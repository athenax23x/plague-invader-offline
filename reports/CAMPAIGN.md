# Campaign and required side quests

[Register](CHECKPOINTS.md) · [QA results](QA.md) · [Save & economy QA](SAVE-ECONOMY-QA.md) · [Setup](INPUTS.md)

## Latest campaign candidate — `a7b4538` (`fix/campaign-quest-polish`, VERIFIED in simulator)

Reconciled 23 December 2026: Claude Code High fixed both edge-case defects from `56e6eee` QA plus the Arena 5× quick-fight counter on local branch `fix/campaign-quest-polish` at `a7b45380a3aff4dabe8d759625483811f4f84c16` (tree `9755a63f0eb9ca1471f1d199d06440a60221d327`, 3 commits on top of `56e6eee`: `83b2dd3` Q2.7 AFK tickets via `api.assemble`, `84cbdef` Q1.3b `api.openSlots()`, `a7b4538` Q4.1 Arena `count` + `math.floor`).

> **Local-only candidate — NOT pushed, NOT merged.**
> **Independent QA verdict ([CAMPAIGN-QA-a7b4538.md](CAMPAIGN-QA-a7b4538.md)):** **PASS** — diff/tree audit PASS, **69/69** simulator suite PASS, **48/48** `adv_b7.lua` PASS, **36/36** independent negative/edge-case QA PASS, **4/4** cold reload PASS, **0 regressions / 0 new defects**. Android **NOT RUN**.

### Previous campaign candidate (`56e6eee`, superseded by `a7b4538`)

Reconciled 23 December 2026 from Claude Code High's Build 7 campaign & Main Quest audit on baseline `85c137b28443173649fb5a5334bbeb3e7313d60b` (GitHub `1678bed`, verified tree `812d6bc80d56919d0f095c73b19f6e7309737ea8`), followed by [Independent QA on `56e6eee`](CAMPAIGN-QA-56e6eee.md) (Antigravity High).

> Combined local branch: `fix/campaign-quest-flows` at `56e6eee7a72d4e4f5f51f025a34c6f6a3e957c82` (tree `10226ef8edc00b4410cba267735c9e187fd54de1`). Independent QA passed 69/69 suite, 48/48 `adv_b7`, 3/3 cold reload, and caught `Q2.7` + `Q1.3b` (both now fixed and verified in `a7b4538`). Three original per-bug local branches built from `85c137b`:

| Bug | Local branch & SHA | Before (Build 7 `85c137b`) | After (author-reported, pending independent QA) |
| --- | --- | --- | --- |
| Main 49 (B3.1, P2), Main 42 & Main 51 on old saves | `fix/quest-old-save-progress` `dbbcb926af6c941d9c02e3d29db66659698699ca` | Main 49 stayed at `state=1, progress=0` despite 6 unlocked slots (both stale `resonanceSlots=1` and absent `nil`, also confirmed by [Save & economy QA](SAVE-ECONOMY-QA.md)). Main 42/51 ignored Heroic Course and Expedition records in old saves. | Slots counted directly; old-save progress reconciled at startup; Daily #10010 remains isolated from historical counts. |
| AFK rewards stuck as fragments; Main 17 uncompletable from AFK gear | `fix/afk-fragments` `542bac21a58802b16d3d770e28ae8ae8befab70e` | 12-hour claim at 3-3 promised 60+9+2 gear packages and 3 hero shards but granted 0 whole items. | Whole items granted cleanly, fractional remainder retained, existing fragment stacks converted on next claim. |
| Concurrent tower battle results swapped | `fix/tower-result-per-fight` `119986f86969dac4904a93af6448c38ac2064f0d` | Running Main Tower and Faction Tower concurrently recorded a Main Tower victory onto Faction Tower and dropped the second result. | Each fight type stores and resolves its own pending result independently. |

New/expanded regressions on local head (`8 files changed, +236 / -15`): `test/old_save_quests.lua`, `test/afk_fragments.lua`, `test/tower.lua`, `test/run_all.sh`.

### Author-reported simulator checks on local `56e6eee` (independent QA required)

| Check | Build 7 base (`85c137b`) | Local candidate (`56e6eee`) |
| --- | --- | --- |
| Full simulator suite `run_all.sh` | 67/67 PASS (Build 7 report) | 69/69 PASS (author run) |
| New-game Main Quest chain (`BaseMainTask`, 583 rows through 200-20) | Stopped at 22-6; Main 4 (5-min probe cooldown), 17, 49 unclaimed | 582 quests claimed once each through 200-10 (3,210 stages); final row #583 (ID 99999, 200-20) claimed once separately |
| Independent QA script (`adv_b7.lua`) | 47 PASS, 1 FAIL (B3.1) | 48 PASS, 0 FAIL (author run) |
| 3× cold reload on same save | Not run | Waiting list, slots and claims preserved (author run) |
| Android device / APK | **NOT RUN** | **NOT RUN** |

**Coverage limits:** Battles were concluded via client win-result callbacks (actual combat balance/difficulty not tested); 5× 10-star Lv.130 heroes were injected before Main 32 in place of recruitment; AFK clock was moved back; Titan stopped at battle start (minigame gameplay covered by dedicated suite cases). Individual per-bug branches were run with targeted regressions; the full 69-case suite ran on the combined branch.

### Unchanged observations noted by investigator

1. Fast Arena 5× appears to emit only 1 credit (`Arena.lua:249`) — static code observation, not yet reproduced (affects Daily #10007 and achievements, not Main 34).
2. AFK tickets (`10021`–`10026`) still grant fragments that convert on the next AFK claim.
3. Heroic Course and Expedition credit on battle start before result resolution (current configs have 0 missing fight maps).
4. `ProtoID_GetMainTaskReward` ignores a task ID parameter: double-tapping does not duplicate the same quest's reward, but a second tap can claim the next quest if it is already completed.

## Confirmed open issue on Build 7 `85c137b` — P2 B3.1

[Independent QA](INDEPENDENT-QA.md) and [Save & economy QA](SAVE-ECONOMY-QA.md) independently confirmed B3.1 on synthetic Build 6 saves at `85c137b`: with six slots in `S.progress.slots` and Task 49 active, `ProtoID_UpdateMainTask` returns `state=1, progress=0` for both stale (`S.resonanceSlots = 1`) and absent (`S.resonanceSlots = nil`) cache values. Independent QA must verify local head `56e6eee` (and its per-bug branches) before accepting any fix or pushing source branches.

## Historical coverage before Build 7 counter fixes

The earlier audit used local `7e78d01` (GitHub `b115bb0`). It walked **583 main tasks** (473 stage entries through 200-20 and 110 non-stage entries), 387 branch events, 1,368 events, 90 Hero Battle chapters (1,620 stages) and 49 Hero Memory chapters (245 stages).

| IDs | Previous failure and Build 7 fix | Status at 23 Dec 2026 |
| --- | --- | --- |
| MAIN 42 | Heroic counter stayed at zero; fixed in `Campaign.lua`. | Verified on Build 7; old-save backfill proposed in local `dbbcb92` (pending QA). |
| MAIN 51, DAY 10010 | Expedition starts gave no credit; fixed in `Expedition.lua`. | Verified on Build 7; old-save backfill proposed in local `dbbcb92` (pending QA). |
| MAIN 49 | Slot count could stay at 1; Build 7 fixed unlock/update recount. | Still fails first-load on Build 6 saves (`B3.1`, stale & absent cache); fix proposed in local `dbbcb92` (pending QA). |
| MAIN 17 | AFK gear rewards stayed as fragments. | New finding; fix proposed in local `542bac2` (pending QA). |
| Towers | Concurrent Main & Faction Tower results swapped. | New finding; fix proposed in local `119986f` (pending QA). |
| DAY 10008, MAIN 30 | Only Titan advanced general daily; fixed in `Tasks.lua`. | Verified on Build 7 (including old Titan-only save `B4.4`). |
| MAIN 15 | City event jump needed `WndMainUI`. | Verified on Build 7; opening page alone grants no credit. |
| ACH 9002–9007 | External community actions unsupported. | Kept outside required progression. |
