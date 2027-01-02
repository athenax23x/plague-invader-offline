# Vehicle evolution and fight view, from a phone log (`a4abc19`)

23 December 2026 | Claude Code Cloud (Developer) | Plague Invader 1.0.38 (56) | Linux LuaJIT, synthetic saves only

[Checkpoint register](CHECKPOINTS.md) | [Previous fixes `3b8f93c`](PREMIUM-PHASE2-FIX-3b8f93c.md)

**Status: fixed and passing in the simulator. Independent QA and the phone are NOT RUN.** The owner sent two screenshots and a log from the installed build (Android 16). The raw log stays out of Git.

This corrects the previous report. It ruled out a bug in the vehicle's evolution apart from the stale list. The owner's save was still on form 1 after repeated attempts, and the page had two more faults.

| Branch | Head | Tree |
| --- | --- | --- |
| `fix/vehicle-page-empty` | `418ee40498b75b7986068f1de23ee5a8c4abb14e` | `e2e7c354a2aaac66a50eecfc0c0bcbeee0ebf0c2` |
| `fix/battle-late-fold` (contains everything) | `a4abc19e740424f42af910e0d474b83af288b3cc` | `d5cc815630dba74ad3bb7db29ce53f950bee7ae8` |

Stacked on `fix/hero-filter-overlap` (`3b8f93c`).

## Changes

| Problem | Cause | Fix | Regression |
| --- | --- | --- | --- |
| The evolution page is empty when opened from the main screen, and stale after progress | It requests nothing and shows the last list received. Only the vehicle tab brought one. | `Carrier.lua`: the page takes the current list when it opens; login sends one for the red dot. | `vehicle_forms`: 6 FAIL → 19 ok |
| A form that was looked at early ignores the tap that takes it | The page compares the tap with the form on display. | `Carrier.lua`: that tap counts once the points are there. | `vehicle_forms` |
| `WndBattleFighting:1077: attempt to index a nil value` after fights, three times in the log excerpt | The fight's zone is gone before the view folds its controls. The guard covered Expedition only. | `Boot.lua`: the view does nothing when there is no team left, in every mode. | `fights campaign` and `fights tower`: the same error → ok |

With a save like the owner's (form 1, 20 stars), the Build 7 code accepts only two claims per visit to the page, and none if the vehicle tab was not opened first. The new code needs one visit per form. The last form, Iron Mecha, is form 5; the skins in the Mecha Warehouse need it too.

The log's vehicle data mismatch (client and server figures differ) is a display check against the figures sent at login. Fights calculate them again when they start, so it was left alone.

The screenshot also confirms why the hero filter button was hidden: it stood under the player's name bar. The place chosen in `3b8f93c` lies outside that bar.

## Second phone log

The owner opened the page from the main screen 12 seconds after starting the installed build, without the vehicle tab. The page stopped while drawing: no vehicle, no points, no tasks. The log gives `Invalid child index: 0>0` in `ScrollToView`, called from `RefreshInfo_TaskInfo`. This confirms the empty task list as the cause on the phone.

The simulator had let an empty list scroll. `test/strict-lists` (`1ff487faa61b875ccac9fb15196c741920c5a3e9`, tree `7ff599ac961cafe69e3ddcdbdf245ccf56129676`, tests only) makes it refuse, as FairyGUI does. The Build 7 code then gives the same error; the fixed code passes 76/76. The page's second tab has no tasks in the game's tables and logs the same error when pressed; whether the phone shows that tab is not known.

## Results at `a4abc19`

| Environment | Verdict | Evidence |
| --- | --- | --- |
| Simulator suite, Linux | **PASS** | 76/76 |
| `test/save.lua`, Linux (both rename kinds) | **PASS** | 57,638/57,638 |
| `test/runner_check.sh`, Linux | **PASS** | `rc=0` |
| Windows | **NOT RUN** | No Windows machine here |
| `adv_b7.lua` | **NOT RUN** | QA's private script is not in this environment |
| Android with these fixes, APK | **NOT RUN** | No APK was built |

## Handoff

PHONE-REPORT-FIX · Developer · `3b8f93c` → `a4abc19` · 1.0.38 (56) · empty evolution page, ignored tap, error after fights → fixed in the simulator · evidence: 76/76 suite, focused tests failing on the old code · ruled out: weaker vehicle in fights · next action: independent QA of `71af4f4..a4abc19`; on the phone, open Vehicle Evolution straight after starting the game.
