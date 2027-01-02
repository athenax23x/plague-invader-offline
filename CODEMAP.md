# Code map

**Use one route at a time.** Search for the ticket ID, screen, log fragment or function. Read the first relevant block and the nearest test. Follow one caller or dependency only if the evidence requires it. The linked lines point to [8d679e5](https://github.com/athenax23x/plague-invader-offline/tree/8d679e5ebd1d5b32a037c8b0493c76158ea8c460). On another revision, locate the symbol or test by name before trusting its line number.

## Runner

**PI-01 · Failed test reported as successful.** In `test/run_all.sh`, the shell function `run` captures each child result and its verdict, `jobs` lists the cases, and the last loop reports `FAILED` cases and sets the exit status. Accepted errors are in `test/known_errors.txt`. The regression is `test/runner_check.sh [runner]`. Start with a synthetic process that exits 42 and a healthy control in separate temporary directories. No game source, APK or Drive files are needed. If a failure appears only in a crawl, use [Crawl](#crawl).

## Save

**PI-02 · Progress resets or fails to reload.** Begin with `mod/lua/Offline/Save.lua:45–74` (`parse`, `Save.Load`, `Save.Write`). Compare normal data, an empty table, malformed primary data with a valid backup, and a failed final rename. Only if the caller matters, inspect `Server.lua:1057–1065` for initialization or `1109–1119` for dirty-state handling. The regressions are `test/save.lua` (every interruption of a write, no game files needed) and the end of `test/misc.lua` (retry and startup). Use temporary data.

## Timers

**PI-03 · A delayed action fires immediately.** Read `fgui.add_timer` and `frames` in `test/harness.lua`. A frame lasts one second by default and `frames(n, seconds)` passes longer ones, with the clock and the timers moving together. The regression is `test/timers.lua`, including the HappyTown midnight timer. Only inspect `MiniGame.lua:74–90` if the requested callback is still wrong after the scheduler is isolated.

## Progress

**PI-04A · Task 42, 51 or daily 10010 stalls.** Begin at `Tasks.lua:28–31` (`COUNTED`) and the nearest assertion in `test/task_events.lua`. Search only the affected event key in `Campaign.lua` or `Expedition.lua`. If an event is emitted, trace `Server.lua:55–61` and the listener in `Tasks.lua:268–271`. The existing tests cover other counters. Add a focused case before assuming the same behavior.

## Ranking

**PI-04B · Rank window fails on missing input.** Read `Rank.lua:96–105` and the valid-input control in `test/profile.lua:77–107`. Compare absent, nonnumeric and valid input. Inspect `standings` only if the failure occurs during list construction. The older crawl entries 11 and 12 may share one cause.

## Crawl

**PI-04C · Inconsistent UI error reports.** Read one trace from the affected case's `errors.txt`. Compare `test/crawl.lua:402–420` with `test/run_all.sh:4–5`. `test/crawl_all.lua` uses generated states. `test/crawl_live.lua` follows reachable UI paths. `test/hero_screen.lua` supplies hero selections. The latter two are separate from the standard runner. Check the mock and screen parameters before opening production code.

**Black page or missing button on the phone.** The mocks of `crawl.lua` answer everything, so a field that does not exist on a C# object passes there and stops the page on the phone. `test/phone_ui.lua` is strict about it. Use `luajit phone.lua mid WindowName` for one window, `phone_pages.lua` for the main pages and the bugs of Build 8, `phone_results.lua` for upgrades and their result windows. Client scripts that load after the mod are patched through `api.patchWindows` (`Perks.lua`, `ClientFixes.lua`).

## Symptom index

The path prefix is `mod/lua/Offline/`. The last column names related tests under `test/`. A related test is a starting point, not evidence of complete coverage. Use the symbol column for a targeted search in the current branch.

| Symptom | File and line at baseline | Symbol | Related test files |
| --- | --- | --- | --- |
| Startup, login, guide | [Boot.lua:41](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Boot.lua#L41) | `app:SendClientCall` | `login_ui.lua`, `guide.lua` |
| Request dispatch | [Server.lua:1071](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Server.lua#L1071) | `Server.OnRequest` | `login_ui.lua` |
| Save and restore | [Save.lua:55](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Save.lua#L55) | `Save.Load` | `save.lua`, `misc.lua` |
| Missing diagnostics | [Diag.lua:89](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Diag.lua#L89) | `snapshot` | `login_ui.lua` |
| Repeated fight or black screen | [Battle.lua:217](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Battle.lua#L217) | `api.startBattle` | `phone_bugs.lua`, `battle.lua`, `fights.lua` |
| Tower screen or buff | [Tower.lua:134](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Tower.lua#L134) | `ProtoID_RoleCampTowerInfo` | `tower.lua` |
| Shared buffs | [Buffs.lua:54](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Buffs.lua#L54) | `ProtoID_RoleBuffList` | `expedition_buffs.lua` |
| Hero campaign | [Campaign.lua:87](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Campaign.lua#L87) | `ProtoID_HeroBattleAttack` | `campaign.lua` |
| Hero story | [Campaign.lua:224](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Campaign.lua#L224) | `ProtoID_FightHeroMemoryPoint` | `story.lua` |
| Expedition | [Expedition.lua:139](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Expedition.lua#L139) | `ProtoID_ExpeditionBattleBegin` | `expedition.lua`, `expedition_buffs.lua` |
| How strong opponents are in every PvP mode: own power up to +2,000,000 | `Bots.lua`, `Arena.lua`, `Arena3.lua`, `March.lua`, `Championship.lua` | `api.reference`, `api.rivalPower`, `api.matched` | `rival_power.lua`, `bots.lua` |
| Late or repeated end of an Arena round | `Arena.lua` (`outdated`), `Boot.lua` (`Server.ending`) | `api.battles[BattleType.ENArena]` | `series_late.lua` |
| Light and Dark: both for the player, one for an opponent | `Progress.lua`, `Battle.lua` | `api.otherPath` | `one_path.lua`, `awaken_paths.lua` |
| Arena opponents | [Arena.lua:52](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Arena.lua#L52) | `ProtoID_GetArenaInfo` | `arena.lua` |
| Line-up in fights (roles, faction bonus) and how computer teams are built | `Battle.lua`, `Bots.lua` | `api.lineup`, `lineups`, `BUILDS` | `lineup.lua`, `bots.lua` |
| Faction tile of a fight, also for teams whose bonus is skills | `ClientFixes.lua` | `factionTile` | `fetter_badge.lua` |
| Watch effects in a fight (the engine never runs skill type 100) | `Battle.lua` | `addWatchStats` | `watch.lua` (needs `bench.lua`, which runs the client's engine) |
| Triggered part of Super Vampirism (4883) and Super Bloodthirst (4913), both sides | `Battle.lua` | `TRIGGERED`, `addSkillStats` | `watch.lua` |
| Skip button: a fight the strengths do not give the player plays itself out fast | `Boot.lua`, `Battle.lua` | `rush`, `api.skipUnsure` | `skip.lua` |
| Speed and Auto or Manual ultimates of an ordinary Arena fight (fixed step, one rate, the game's own buttons) | `Pace.lua` | `api.pace` | `pace.lua`, `phone_arena.lua` |
| How Arena heroes think: roles, targets, reserved places, walking round others, orders that last | `Brain.lua` | `api.brain.give`, `price`, `rent`, `heading` | `tactical.lua` |
| The 30 seconds before an Arena fight: places on the floor, swap, "Siap" | `Prepare.lua` | `api.prepare`, `run.hold` | `tactical.lua`, `phone_arena.lua` |
| Tiles, arrows and touches on the Arena floor | `Field.lua` | `api.field.map`, `field.hand` | `tactical.lua`, `phone_arena.lua` |
| Choosing a hero in the Arena and sending, aiming or releasing it | `Hands.lua` | `api.hands.hand` | `tactical.lua` |
| Behemoth and Mecha in a tactical Arena fight: size, see-through in front of heroes, frame of a covered hero, camera; the rows in the game's settings and the gear on the Arena page that opens them | `Sight.lua`, `Series.lua` (gear) | `api.sight`, `field.over`, `pace.onLate`, `S.sight` | `sight.lua`, `phone_arena.lua` |
| Best of three or five in the ordinary Arena: rounds, one ticket and reward, a cut-off round fought again | `Arena.lua`, `Series.lua` (screen), `Battle.lua` (`opts.locked`), `Bots.lua` (`api.seriesScout`) | `api.series` | `series.lua`, `phone_arena.lua` |
| BvB 6v6 in the ordinary Arena and its series: a sixth hero per side, sent as `battleReinforceHeros` (Build 21.4: the Arena zone 10 is a plain BFZone, so the engine never fields the sixth), a built round keeps its roster; the reserve the player pins from the game's own list (Build 21.3, 21.3b: `api.choose`, `Mastery.lua`); Build 21.4: name from the hero's `baseId`, one `snapshot` for the picker, `worth`/`why` recommendation, rival reserve by temper and record (`api.reserveScore`) | `Bvb.lua`, `Arena.lua` (`begin`), `Battle.lua` (`battleReinforceHeros`, reserve scaling), `Bots.lua` (reserve outside the core RNG, `api.reserveScore`), `Series.lua` (`c.pick` → `api.choose`, `api.bvb.snapshot`) | `api.bvb.sixth`, `api.bvb.reserveHero`, `api.bvb.setReserve`, `api.bvb.candidates`, `api.bvb.snapshot`, `api.bvb.name`, `api.reserveScore` | `bvb.lua`, `phone_arena.lua` |
| Arena screens that show an opponent before the fight | `Arena.lua`, `ClientFixes.lua` | `api.robotCard`, `rivals` patch | `rivals.lua` |
| Polar March | [March.lua:64](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/March.lua#L64) | `ProtoID_ChampionRoleInfo` | `march.lua` |
| City events | [City.lua:224](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/City.lua#L224) | `ProtoID_BranchInfo` | `city.lua` |
| Mecha | [Carrier.lua:122](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Carrier.lua#L122) | `ProtoID_PGRoleCarrierList` | `carrier.lua`, `mecha.lua`, `vehicle_forms.lua` |
| Titan Core | [CarrierNuclear.lua:208](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/CarrierNuclear.lua#L208) | `ProtoID_GetTitanCoreInfo` | `carrier_nuclear.lua` |
| Gear, runes, toys | [Gear.lua:337](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Gear.lua#L337) | `ProtoID_GetAllRune` | `gear.lua`, `gearsets.lua` |
| Equipment list | [Gear.lua:341](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Gear.lua#L341) | `ProtoID_GetAllEquip` | `gear.lua` |
| Toy list | [Gear.lua:345](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Gear.lua#L345) | `ProtoID_GetRoleToyList` | `gear.lua` |
| Resonance and scaling | [Progress.lua:80](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Progress.lua#L80) | `ProtoID_GetResonanceInfo` | `progress.lua`, `resonance.lua`, `stats.lua` |
| Hero stats | [Server.lua:195](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Server.lua#L195) | `heroTotal` | `stats.lua`, `starup.lua`, `power_audit.lua` |
| Power on the top bar and of the vehicle | `Server.lua`, `Carrier.lua` | `updatePower`, `toldPower`, `api.pushVehicle` | `power_actions.lua`, `upgrades_power.lua` |
| Recruitment and faction cards | [Server.lua:651](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Server.lua#L651) | `drawInfo` | `phone_bugs.lua` |
| Hero lock, reset, return | [Misc.lua:54](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Misc.lua#L54) | `ProtoID_HeroRollBack` | `misc.lua`, `hero_return.lua` |
| Inventory and gifts | [Bag.lua:116](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Bag.lua#L116) | `ProtoID_UseItemGift` | `bag.lua`, `gifts.lua` |
| Portraits | [Profile.lua:29](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Profile.lua#L29) | `ProtoID_GetHeadSkinList` | `profile.lua` |
| Ranking | [Rank.lua:96](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Rank.lua#L96) | `ProtoID_GetRankInfo` | `profile.lua` |
| Task counters | [Tasks.lua:55](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Tasks.lua#L55) | `raw` | `tasks.lua`, `task_events.lua` |
| Store or wrong tab | [Shop.lua:104](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Shop.lua#L104) | `ProtoID_PushShopInfo` | `shop.lua`, `shop_tabs.lua` |
| Super Perks | `Perks.lua`, not in the baseline | `ProtoID_ActivityPrivilegeList`, `api.hasPerk`, `api.perkRewards` | `premium.lua` |
| Subscribe Perks, Monthly Cards, V levels | `Premium.lua`, not in the baseline | `ProtoID_GetOrderId`, `orders` | `premium.lua`, `profile.lua` |
| Extra city shop tabs (401 to 410) | `EventShop.lua`, not in the baseline | `TABS`, `api.openEventShops` | `event_shop.lua`, `shop_tabs.lua` |
| Guild Tech without a guild (system 72), opened from the city Guild building; materials in shop tab 410 | `GuildTech.lua`, `Buildings.lua`, `EventShop.lua`, `Steps.lua` | `ProtoID_GuildTechUp`, `ProtoID_GuildSkillUp`, `api.isTechTeamSkill`, `api.building` | `guild_tech.lua`, `milestones.lua` |
| Hero Combo ("Bond" button on a hero's page of the gallery, city Collection building): 36 pairs, both sides of a fight | `HeroCombo.lua` | `ProtoID_HeroCombo`, `AttrModel.GetAttrByBaseId`, save field `heroCombo` | `hero_combo.lua` |
| Christmas and Lunar New Year costumes of the city, map and battle page, by date or chosen in the settings | `Costume.lua` | `api.costume`, `ActivityData.CheckDayHaveActivity`, save field `costume` | `costume.lua` |
| Specializations of a hero (role sign on its page) and the 13 signature toys the game lacks | `Mastery.lua`, `Brain.lua`, `EventShop.lua` | `api.SPECS`, `api.chooseSpec`, `api.signatureToys`, save fields `spec` of a hero, `signature` | `mastery.lua` |
| Reforging of set armour ("Reforge" beside refining) | `Gear.lua`; its list is `api.choose` in `Mastery.lua` | `api.reforge`, `api.reforms`, save field `reforge` of a piece | `mastery.lua` |
| The people of the ordinary Arena's ladder: who they are, what they do while the player is away, what they remember of the player | `Rivals.lua`; places in `Arena.lua` (`api.ladder`), teams in `Bots.lua` (`own`) | `rivals.nature`, `rivals.catchUp`, `rivals.met`, `rivals.plan`, save field `rivals` | `rival_life.lua` |
| An Arena opponent that changes its plan and gives orders during a fight | `Commander.lua` | `api.commander`, `ideas`, `review` | `commander.lua` |
| Rival profile, last fights, Arena news ("Kabar"), "Rematch" in the list | `RivalPages.lua`, `Series.lua` (`c.news`) | `rivals.show`, `rivals.profile`, `rivals.gazette` | `rival_life.lua` |
| City buildings that open another page than the game's own | `Buildings.lua` | `api.building` | `guild_tech.lua`, `turnable.lua` |
| First Top-Up offers | `FirstOffers.lua`, not in the baseline | `ProtoID_RoleFirstRecharge`, `api.orders.BaseFirstRecharge` | `premium_phase2.lua` |
| Monthly Funds, Growth Fund | `Funds.lua`, not in the baseline | `ProtoID_SignFundInfo`, `ProtoID_RoleFundList` | `premium_phase2.lua` |
| Packs, Super Weekly Card, Piggy Bank, Campaign Packs | `Packs.lua`, not in the baseline | `ProtoID_DrechargePackage`, `ProtoID_ActivityRolePiggyBankPack`, `ProtoID_ConditionPackageItemBuy` | `premium_phase2.lua`, `daily_box.lua` |
| War Order passes | `Passes.lua`, not in the baseline | `PASSES`, `api.passExp`, `api.orders.ActivityWarOrder` | `premium_phase2.lua` |
| Activity list, gifts of our own, weeks and months | `Activities.lua`, not in the baseline | `api.activity`, `api.gift`, `api.period` | `premium_phase2.lua` |
| Core Modules (items 37150 to 37158) | `Bag.lua`, `CarrierNuclear.lua`, `EventShop.lua` | `openModule`, `api.coresFit`, `api.grantByType` | `premium_phase2.lua`, `carrier_nuclear.lua`, `core_login.lua` |
| A new day after the clock was set back | `Server.lua` | `newDay`, `api.newDay` | `premium_phase2.lua`, `hardening.lua` |
| Mail | [Welfare.lua:100](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Welfare.lua#L100) | `ProtoID_GetMailList` | `mail.lua` |
| Sign-in | [Welfare.lua:34](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Welfare.lua#L34) | `ProtoID_GetSignInRewardInfo` | `mail.lua` |
| Wish Recruit | [WishRecruit.lua:82](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/WishRecruit.lua#L82) | `ProtoID_WishSummonInfo` | `wish_recruit.lua` |
| Wheel (Spin and Senior Spin, opened from the city Airship building) | [Turnable.lua:101](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Turnable.lua#L101) | `ProtoID_TurntableInfo` | `turnable.lua` |
| Invading Titan | [Giant.lua:88](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Giant.lua#L88) | `ProtoID_RoleKyojinInfo` | `giant.lua` |
| Super Shot | [GodGun.lua:75](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/GodGun.lua#L75) | `ProtoID_RoleSuperShot` | `godgun.lua` |
| Digital Storm | [DigitalStorm.lua:78](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/DigitalStorm.lua#L78) | `ProtoID_PlayerDigitalStormLevelData` | `digital_storm.lua` |
| Map event | [MapEvent.lua:48](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/MapEvent.lua#L48) | `ProtoID_RoleSceneEventInfo` | `map_event.lua` |
| Arcade and Lucky Turn | [MiniGame.lua:74](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/MiniGame.lua#L74) | `ProtoID_NotifyMiniGameOpen` | `mini_game.lua`, `new_modules_ui.lua` |

## Premium goods

Diamonds never run out, so a purchase is an unlock. Super Perks use the game's own diamond price. Subscribe Perks, Monthly Cards and V levels only know cash: `Premium.lua` supplies their prices and answers the order request 2101 itself. Never answer 2101 with return code 1, because that starts the phone's store.

`ui/conditiongiftpack/comconditiongiftpack.lua:260` in the client reads an undefined `shopInfo` when a condition pack has a diamond price. `patchChapterPage` in `Packs.lua` hides the price from that line and writes the button itself. Keep that patch as long as Campaign Packs are sold.

First Top-Up offers, funds, packs, the Super Weekly Card, the Piggy Bank and War Orders ask for their order with a text such as `ActivityWarOrder#9301#1#2`. `api.orders.<first word>` checks and delivers it, and `api.sell` gives the payment row its price in diamonds. Whatever the shop servers scheduled (cards, bank, campaign packs, passes) is an activity registered with `api.activity`. Its `open` decides whether the client sees it, and the list goes out again as soon as that changes.

Still shut: the Hive Tower pass (`CampTowerModel.CheckCampTower97IsUnLock` always answers false), passes for merged servers and guilds, guild dungeon energy packs, the perks for Lost Treasure, Alien Baby, Treasure Hunt and Assault Operation, and systems 125, 142, 147, 166, 176 and 177. Each needs an event schedule, other players or a real store.

## Shared boundaries

| Evidence points to | Open first | Expand only when needed |
| --- | --- | --- |
| Missing module or screen locked | `Server.lua:1036–1039` for registration or `:68–84` for status | Look for a module load error, then the specific module |
| Save read failure | `Save.Load` | `Server.Init` if the returned table lacks expected fields |
| UI callback or frame error | `test/lib.lua` for steps, `test/harness.lua` for mocks | `test/world.lua` only for movement or combat timing |
| Missing file during simulator setup | `tools/extract.py` and `test/harness.lua:52–80` | Check local input hashes and the failing path before changing a loader |
| Missing phone logs | `android/offline/LogButton.java:34–88` | `ModInstaller.java:94–169` for log collection and rotation |
| Android build error | Failing command and matching section of `tools/build_apk.sh` | Open only the tool or source named in the first relevant error |

## Resuming an interrupted session

Use the last handoff as a bookmark. Ask for only the changed lines and the previously failing case. If no SHA, evidence or handoff exists, label that context unknown. Never infer that a test passed from a checkbox.

| Situation | Smallest useful read |
| --- | --- |
| Same SHA and inputs | Ticket, last verdict and next unverified step |
| Patch after failed QA | Diff from reviewed SHA to new head, the failing assertion and changed symbols |
| Same symptom in a different environment | Runtime versions, input hashes and the first divergent result |
| Unknown symptom | First actionable stack frame, then a symbol search inside the matching directory |
| Shared change | Direct callers of the changed symbol and affected tests, expanding only on evidence |

## Narrow lookup examples

```bash
git diff --name-only "${BASE_SHA:?Set the baseline SHA}" "${HEAD_SHA:?Set the candidate SHA}"
git diff -U3 "$BASE_SHA" "$HEAD_SHA" -- test/run_all.sh
git grep -n -F 'function Save.Load' -- mod/lua/Offline/Save.lua
sed -n '45,74p' mod/lua/Offline/Save.lua
```

Set BASE_SHA and HEAD_SHA to the two commit IDs before using the diff examples. With a connector, request the same file and line range at the selected SHA. Save the relevant symbol, checked revision and eliminated hypotheses in the handoff. Update only the affected map row when a symbol moves or a test is added. A changed implementation may need a new line anchor. Do not silently repoint historical evidence.
