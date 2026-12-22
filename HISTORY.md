# Previous task assignments and test findings

Historical translation of [TUGAS.md at 8d679e5](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/TUGAS.md). Use [TASKS.md](TASKS.md) for current work and [AGENTS.md](AGENTS.md) for current operating rules. Checked items below reflect earlier reports. They do not certify a current build.

## Earlier division of work

Claude and Antigravity originally took turns and split ownership by file.

### Claude · Core and battle modes

Owned Server, Boot, Save, Diag, Battle, Tower, Android, tools, test/harness.lua and test/crawl.lua.

- [x] Address issues from phone logs involving battles, menus and black screens.
- [x] City events (30).
- [x] Expedition and its shop (122, 160).
- [x] Hero campaign and hero stories (89, 90).
- [x] Polar March (24).
- [x] Arena against bots (26).
- [ ] Build a candidate for phone testing.

### Antigravity · Collection, additional recruitment and minigames

Owned Gear, Progress, Carrier, Misc, Shop, Tasks, Welfare and additional feature modules. Module names below refer to Lua files under `mod/lua/Offline/`. Test filenames are relative to `test/`.

- [x] Triage 21 entries from `crawl_all` in `errors.txt` at `835e375`.
- [x] Restore task events in Progress and Gear for honorCore (main 8), institute (main 28) and recast (achievement 170001). Regression in `task_events.lua`.
- [x] WishRecruit (178), `wish_recruit.lua`. WishSummonInfo responded in login_ui.
- [x] Standard and senior wheels (86, 87), Turnable and `turnable.lua`.
- [x] Invading Titan (118), Giant and `giant.lua`. The titan event covers main 30 and daily 10008, type 238.
- [x] GodGun / Super Shot (124), `godgun.lua`.
- [x] Digital Storm (138), `digital_storm.lua`.
- [x] Map Event (151), `map_event.lua`.
- [x] Audit the 12 systems listed below.
- [x] Exercise six modules in `new_modules_ui.lua`. Five main windows reportedly opened without errors.
- [x] Hero Return (180) in Misc, including a guard for missing BaseItem records. See `hero_return.lua`.
- [x] Titan Core (185) in CarrierNuclear. The `carrier_nuclear.lua` report covered 60 board and bag slots, draw, merge, move, destroy, putBag, putPlate, unlock and WndCarrierNuclear.
- [x] Arcade and Lucky Turn (153) in MiniGame. The `mini_game.lua` test passed with a timer workaround. The system remained pending.

## Pending systems

The original review started after `90be3b2` with 12 entries. Two subsequently left PENDING. The ten remaining IDs match the audited Server table. Earlier claims about client content have not been independently rechecked against the archives.

| ID | System | Previous evidence and disposition |
| --- | --- | --- |
| 180 | HeroReturn | Implemented in Misc.lua:54–69. Invalid BaseItem IDs are skipped. No longer pending. |
| 185 | CarrierNuclear | Module and test recorded. No longer pending. |
| 153 | MiniGame | Module exists. The harness ignores timer intervals. Still pending. |
| 155 | OnlineGifts | handleronlinegifts.lua.txt depends on an ActivityData schedule for ActivityModel.ActivityType.OnlineGifts. |
| 105 | Artifact | UI present under ui/artifact, HandlerArtifact missing from the reviewed client. |
| 107 | Pet | handlerpet.lua.txt present, BasePet table missing. |
| 108 | CatchEggShow | Depends on 107. No BasePet data or separate handler identified. |
| 119 | Tank / Border Defense | BaseBorder configuration present. No handler or ProtoID identified. |
| 130 | ShootingRangeTest | Only an enum at happytownmodel.lua.txt:23. No handler, UI or ProtoID identified. |
| 131 | EliminateTheTrial | Only an enum at happytownmodel.lua.txt:24. No handler, UI or ProtoID identified. |
| 78 | Tournament / Penalty | Three ProtoID_Tournament constants in eventidconst.lua.txt. No handler or UI identified. |
| 99 | LongDrive | No handler, UI, BaseSystemType reference or ProtoID identified. |

## Crawl triage at 835e375

| Entry | Window and location | Prior diagnosis |
| --- | --- | --- |
| 1 | jump:WndCampTower · handlerjumpto.lua.txt:345 | GetIsOpenByCamp(0) returned nil for openCamp on an ineligible day. Investigate Tower and simulator state. |
| 2 | WndMainUI listMenu · rolesystemopenmodel.lua.txt:294 | Mock supplied a table for systemId. |
| 3 | WndMainUI BtnRedPacket · activitymodel.lua.txt:491 | Click without activity data produced nil cfgActivity. |
| 4 | WndBagMain Comlist · wndbagmain.lua.txt:197 | Mock item.iTag led to nil toyEntity. |
| 5 | WndCarrierSkinMain BtnActiviity · carriermodel.lua.txt:633 | Numeric conversion of tCostId failed in the mock. The seven inspected BaseCarrierSkin rows had valid costId and costNum. |
| 6 | WndChampionMain btn_Fresh · wndchampionmain.lua.txt:953 | Missing roleCampaign.nodeId in an online-only locked mode. |
| 7–10 | WndHeroStarUpMain · 245, 408, 393, 628 | No selected hero. Missing showData, baseHeroStar or heroEntity:Id(). |
| 11 | WndRankListMain · rankdata.lua.txt:17 | Rank.lua:97 could return a missing rankType before a comparison with CampTowerOne. |
| 12 | WndRankListMain checkMyHero · wndranklistmain.lua.txt:321 | Missing self.rankInfo after entry 11. |
| 13–14 | WndVipMain ComAd · 242, 185 | Missing info and a mock table for aniIndex. |
| 15–16 | WndVipPrivileges btnLeft / btnRight · 155, 165 | Missing BaseVip index with incomplete VIP state. |
| 17 | WndHeroMain RefreshHeroPontential · 398 | Mock table for cfg.quality1. The inspected Awakening param2 was numeric 4. |
| 18 | WndHeroLineupShowMain item click · 106 | Mock table for m_curSelectIdx. |
| 19 | WndCarrierSkinLiftingStage · carriermodel.lua.txt:574 | Mock table for nSkinId. |
| 20 | WndResonanceAttrs · 39 | Missing self.data.attrListData when opened without parameters. |
| 21 | WndGiftProbability · 20, 27 | listReward was commented out in DoInit. The crawler also supplied a missing RewardList. Verify both paths. |

## Earlier working rules

These describe the previous process. They are kept for traceability.

1. Agents used fast-forward pulls, pushed after completing work and avoided force pushes.
2. Features went into separate modules. The shared Server file was reserved for registration and status changes. Changes to another agent's area were requested through notes.
3. A failing regression preceded each bug fix and routine tests were registered in the runner.
4. Every push previously required the complete suite, zero reported failures, no new unexpected errors and a successful Android build. Android library 4.1.1.4 lacked newer APIs such as Activity.isDestroyed().
5. Fields accessed through pairs, ipairs or numeric indexing had to retain their collection shape.
6. Original APKs, bundles, scripts and configuration tables stayed outside the repository.
7. Phone builds required a request, the latest main revision and a recorded commit ID.

## Technical notes from the earlier team

- Build 4 (`ab59f7d`) addressed the black screen after a stage battle and blank faction cards. Phone verification was still outstanding at the later `835e375` checkpoint.
- Claude changed Shop despite the earlier ownership split. Shop sorting and api.allShops() addressed wrong tabs and event shop crashes.
- Earlier reports flagged missing expedition events for main 51 and daily 10010 (type 235), heroic events for main 42 (type 74), and missing rankType validation. See PI-04A and PI-04B.
- The HappyTown midnight refresh could repeatedly trigger ProtoID_NotifyMiniGameOpen (1540) when the harness ignored the interval. The previous note proposed a timer workaround or simulated clock. A workaround alone does not establish correct timing.
- Earlier notes listed 52 (Gift/Integral Shop), 53 (Activity), 84 (Honor Trophy), 129 (Resonance Core), 132, 143 (7-Day Login), 183, 190 (Awakening), 191 and 192 outside the pending and locked checklists. Progress reportedly covers 84, 129 and 190. The other seven still need a scope decision.
- Community (type 274, achievements 9002–9007) was classified as social. The earlier mecha stats warning at carriermodel.lua.txt:1178 was addressed with a fallback when HeroData was unavailable. See carrier.lua.
- Earlier simulator reports covered mecha skills, 2× and 3× speed and automatic battles in fights.lua and mecha.lua. Reusing a fight number was associated with a second-battle black screen. The shared entry point was api.startBattle.
- Prior reports described one error each in arena, fights_expedition and weak_expedition at chatplayerinfo:204 or wndbattlefighting:1077. The team attributed these to existing behavior. At 835e375, crawl_all reported err=3 associated with entries 11 and 21. Reconfirm the case, message and location before accepting any exception.
