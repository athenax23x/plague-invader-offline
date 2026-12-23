# Premium Phase 2 QA fixes, vehicle tasks and hero filter (`3b8f93c`)

23 December 2026 | Claude Code Cloud (Developer) | Plague Invader 1.0.38 (56) | Linux LuaJIT, synthetic saves only

[Checkpoint register](CHECKPOINTS.md) | [The QA report this answers](PREMIUM-PHASE2-QA-71af4f4.md)

**Correction:** the vehicle section below is incomplete. See [PHONE-REPORT-FIX-a4abc19.md](PHONE-REPORT-FIX-a4abc19.md).

**Status: the three QA findings and two owner reports are fixed and pass in the simulator. Independent re-QA and the phone are NOT RUN.** Nothing was merged, built or signed.

## Branches

Stacked in this order on `71af4f45184437a4b2829eb14cdfca52d811eab5`. The last one contains everything.

| Branch | Head | Tree | Contents |
| --- | --- | --- | --- |
| `fix/premium-phase2-qa` | `ca6fc84362af77645fb2c98203b2ddee900bec02` | `29a710f32c19796d2e656757cff20f3af9c37652` | The three QA findings |
| `fix/vehicle-task-list` | `27cb909fb64370447bd50877af3411d9d588c25f` | `93d1bcd663c72f1ea4f0ccdb4aaeea5b38b9e826` | Vehicle evolution task list |
| `fix/hero-filter-overlap` | `3b8f93c17e21e26b7f5199e193122abd96fe16cc` | `454d05ec63bc2170c7dbfa16d933c4a01ee5ac48` | Place of the hero filter button |

Commit `863d79e` on `fix/vehicle-task-list` holds a test that does not compile (suite 75 of 76). `27cb909` repairs it. Only the test was affected.

## Changes

| ID | Cause | Fix | Regression (old code → new code) |
| --- | --- | --- | --- |
| QA P1 | Settling waiting Titan Cores during login pushed updates before the client had a grid. | `CarrierNuclear.lua`: nothing is pushed during login, and the client ignores a push while it has no grid. `ProtoID_GetTitanCoreInfo` brings all cores. | `core_login` 3 FAIL → 11 ok; `core_login_early` (Titan Cores still locked) 4 FAIL → 11 ok |
| QA P2 | `TimeModel.GetOffDay` drops the sign, so a clock set back paid future days. All 21 kinds of daily boxes were affected, not only `40104`. | `Bag.lua`: `api.daysSince(box.created) + 1` | `daily_box` 23 FAIL → 78 ok (with P3) |
| QA P3 | A `NaN` id reached a table index. | `Bag.lua`: `api.whole(p.id)` | `daily_box` |
| Owner: vehicle does not become a mecha | See below. The requirement is the game's own. A separate fault was found: every claim was followed by a new task list, while the open page kept the old one. From the second claim on, it offered tasks already claimed until it was reopened. | `Carrier.lua`: the claim's answer carries the changed task; a new list follows only when the next six tasks begin. | `vehicle_forms` 16 FAIL → 19 ok; it reaches all five forms through the game's page |
| Owner: hero filter button hidden by the avatar frame | The button stood 240 units left of "Buang Hero", or 71 higher on a narrow row, where the main screen draws the player's avatar. The place follows from the code; no screenshot was available. | `HeroTrash.lua`: both buttons share the 180 units beside the line-up button. Labels are now "Buang Hero" and "Top Ascend" on two lines. | `hero_trash`: 4 placement checks FAIL → 41 ok |

## Vehicle form requirements (game tables)

Evolution opens after stage 3-3. Each form needs six claimed tasks, then a tap on the form.

| Next form | Stage to clear | Other tasks |
| --- | --- | --- |
| 2 | 6-10 (Chapter 6) | Vehicle level 60 and 2 stars, one City Event, Game Machine twice, 3 golden heroes |
| 3 | 11-10 | Vehicle 4 stars, transform rank 19, three tasks without an offline counter |
| 4 | 27-10 | Vehicle 5 stars, one hero with 7 stars, three tasks without an offline counter |
| 5 | 38-10 | Vehicle 6 stars, transform rank 37, 16 golden heroes, one hero with 8 stars, one task without an offline counter |

Tasks without an offline counter count as done at once. City Event and Game Machine in the first row are among them.

## Results at `3b8f93c`

| Environment | Verdict | Evidence |
| --- | --- | --- |
| Simulator suite, Linux | **PASS** | 76/76 |
| `test/save.lua`, Linux (both rename kinds) | **PASS** | 57,638/57,638 |
| `test/runner_check.sh`, Linux | **PASS** | `rc=0` |
| Windows | **NOT RUN** | No Windows machine here |
| `adv_b7.lua` | **NOT RUN** | QA's private script is not in this environment |
| Android, real save upgrade, APK | **NOT RUN** | No device; no APK was built |

The simulator does not draw. It checks where the hero buttons are placed, not how they look or whether the labels fit.

## Handoff

PREMIUM-PHASE2-FIX · Developer · `71af4f4` → `3b8f93c` · 1.0.38 (56) · three QA defects, a stale task page and a hidden button → fixed in the simulator · evidence: 76/76 suite, 57,638/57,638 save checks, focused tests failing on the old code · ruled out: a bug in the vehicle's form requirement · next action: independent re-QA of `71af4f4..3b8f93c`, including `adv_b7.lua` and Windows; on the phone, check the hero buttons and claim several vehicle tasks in a row.
