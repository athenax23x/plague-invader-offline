# Campaign and required side quests

[Register](CHECKPOINTS.md) · [QA results](QA.md) · [Setup](INPUTS.md)

## Confirmed open issue, P2 B3.1

[Independent QA](INDEPENDENT-QA.md) reproduced a stale counter on a synthetic Build 6 save. MAIN 49 remains incomplete with six existing slots and a cached count of one. The subsequent valid-action tests below do not cover first login. Prioritize a regression for this case, then test absent counts, initial free slots, below-threshold saves, reload and single claim. Check for a newer campaign candidate before editing.

## First action in the cloud

Check for a follow-up report or branch from the campaign investigator. Reproduce one gap at a time with synthetic saves. Trace the actual quest bar, jump arguments, unlocked state, populated controls, player action, accepted response, progress counter, single reward, next quest, save and relaunch. Verify a denied action, a retry and a repeat claim. Include a negative test where the target window opens empty. Keep the assertion that detects it.

PI-18 permits the campaign quest to return after a feature visit. A deferred quest can still have a broken counter. Check both the campaign path and later reward recovery. Prioritize anything that blocks a player or loses progress. Do not auto-complete unfinished features to make the suite pass.

## Coverage before the counter fixes

The earlier audit used local `7e78d01` (GitHub `b115bb0`). It walked **583 main tasks**, 473 stage entries through 200-20 and 110 non-stage entries. It reported a connected chain, no missing stage references, 10 daily tasks and 1,320 achievements. These are structural checks. They do not establish that all 583 rewards were obtained through the UI.

The audit examined 387 branch events, 1,368 events, 90 Hero Battle chapters with 1,620 stages and 49 Hero Memory chapters with 245 stages. It exercised examples of 12 event types and three Talk to Battle follow-ups (300202, 300203, 300504). It opened task tabs, checkpoints, city and weekly events, Hero Battle, Hero Memory, Game Machine, towers, Resonance, idle rewards and fight tabs. Recheck every distinct dependency with valid parameters. Opening a page alone is insufficient.

## Fixes included in Build 7 and remaining tests

| IDs | Previous failure and fix | What needs player-flow evidence |
| --- | --- | --- |
| MAIN 42 | Heroic counter stayed at zero. [Campaign.lua](../mod/lua/Offline/Campaign.lua) counts a validated Hero Memory fight. | Verify the actual Heroic Course jump leads to the credited action. Check unrelated battles and repeated requests. |
| MAIN 51, DAY 10010 | Expedition starts gave no credit. [Expedition.lua](../mod/lua/Offline/Expedition.lua) emits an event on accepted battle begin. | Check first entry, resumed run, subsequent wave, retry, failure, midnight rollover and restart. Distinguish a challenge from a wave. |
| MAIN 49 | Slot count could remain 1 after multiple unlocks. [Progress.lua](../mod/lua/Offline/Progress.lua) recounts slots on unlock and update. | Test a pre-upgrade save with 4+ slots already unlocked, no new unlock, and any initial free slots. Confirm claim and reload. |
| DAY 10008, MAIN 30 | Only Titan advanced the general daily. [Tasks.lua](../mod/lua/Offline/Tasks.lua) distinguishes general and specific minigame credit. | Test all three games, old Titan-only saves and failed/resumed runs. Only Titan should count for MAIN 30. |
| MAIN 15 | City event jump failed when the simulator lacked WndMainUI. It passed with the normal parent window. | Check actual navigation and return, including after relaunch. No production failure demonstrated. |
| ACH 9002–9007 | External community actions remain unsupported. | Keep separate from required progression. No decision to award automatically. |

Relevant tests include [task events](../test/task_events.lua), [campaign deferral](../test/campaign_not_held.lua), [campaign](../test/campaign.lua), [story](../test/story.lua), [expedition](../test/expedition.lua), [Game Machine](../test/game_machine.lua) and [progress](../test/progress.lua). For repeated stage patterns, distinguish table coverage from simulated play and list every untested route.
