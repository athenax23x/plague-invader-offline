# Idle Survivors 1.0.22 (69) against Plague Invader 1.0.38 (56): events and gameplay

Audit only, 23 December 2026. Static reading of client Lua, config tables and English text. Neither game was run.

| Input | Identification |
| --- | --- |
| Idle | `install_time_pack.apk`, SHA-256 `811D31BF…CAC9E`; 441 Lua and config bundles read, 0 errors |
| Plague | `work/lua/lua` (Lua) and `work/cfg` (tables) |
| Offline | repo at `85c137b` (Build 7), working tree clean before and after |

## How the comparison was made

- Compared by path, window name, protocol ID, system ID, activity type and config row ID, in both directions. Version numbers and file names alone were never counted as evidence.
- A feature is **NEW** only when a code path reaches it, its UI bundle is in the Idle pack, and a search for its identifiers in Plague code finds nothing. Most also have their own protocol IDs. Three do not follow the pattern fully: Awakening Reset, Polar March difficulty and Deluxe Shop sit inside screens both games share, and Deluxe Shop and the 10,000 Draw Gift Box use existing shop and bag requests.
- "Opens at" comes from `BaseSystem` and `BaseCondition`. Condition `9990000` means player level 9999, so the feature is closed.

| Measure | Idle | Plague | Only Idle | Only Plague |
| --- | ---: | ---: | ---: | ---: |
| Lua and config files | 3014 | 2703 | 324 | 13 (all config) |
| Windows (`uiTable`) | 602 | 554 | 48 | 0 |
| Protocol IDs | 810 | 745 | 65 | 0 |
| `BaseSystem` rows | 165 | 149 | 16 | 0 |
| Server activity types | 60 | 54 | 6 | 0 |
| Playable base heroes (IDs 10000–69999) | 74 | 74 | 0 | 0 |

Of the 2690 shared paths, 1712 are identical after normalising line endings. Six Plague i18n files are among the 13; Idle keeps the same text in per-language bundles, so they are not Plague-only content.

## A. New gameplay systems in Idle (10)

Paths are relative to the Idle Lua root.

| # | Feature (in-game name) | Evidence | Opens at |
| --- | --- | --- | --- |
| 1 | **Explore the Street**, a dice board that is the main map | 15 protocols 4000–4014; `ui/monopoly/*`; started by `ui/mainui/comworldmain:169`; 9 `BaseMainMonopoly*` tables (2290 stages, 480 tiles). Tiles: rewards, chance, street event, battle, Plunder, Rogue (steal), three mini games. Also laps, dice recovery, 5 weekly tasks | From the start (system 202) |
| 2 | **World Crusade** (world boss) | 12 protocols 1810–1821; battle type 30; 36 zones: Inferno Tyrant, Frozen King, Tempest Lord × 12 rounds; 8 rank rewards. Reserve heroes join mid-battle (`BFZoneReinforce`, zone type 5; Plague has 0 such zones) | Server day 15 and level 62 |
| 3 | **Titan Behemoth**: Godzilla, Rampaging Ape, Immortal Flower | Protocols 3310–3314, 3318, 3319; 3000 level rows (1000 stars each), 33 skills; `CUnitBehemoth` in battle | As World Crusade, plus condition 61087 (type 315, not decoded) |
| 4 | **Behemoth Factory** (behemoth gacha) | Protocols 3315–3317; third tab of `wndturntablemain`; published odds in `BaseGameConfig` 216–217 | Server day 15 and level 62 |
| 5 | **Vehicle and behemoth per team** | Protocols 641, 642; opened from `wndbattleformation:2258–2277` | With multi-team modes |
| 6 | **Awakening Reset** | Protocol 377; `ui/rebirth/comawakenreturnmain`; rule 90 | Stage 12-10 |
| 7 | **Polar March difficulty** | Protocol 643; `wndchampionmain:476`; 4 difficulties × 4 nodes. Plague has 4 nodes and no difficulty | Level 54 |
| 8 | **Deluxe Shop** | Shop type 121, 8 goods, coin 818 "Ultimate Card" (shop currency only, not a payment card/Perk; source not in client tables; see [Premium audit](PREMIUM.md)) | Level 54 |
| 9 | **10,000 Draw Gift Box** | `WndThousandsDraw`; item 40119; 10 draws a day for 1,000 days across a repeating 7-day weekly cycle (server controls end; corrected in [Premium audit](PREMIUM.md)) | Level 3 |
| 10 | **Giveaway** | Protocols 1870–1872: share, add to desktop, "lottery label". Also needs a server flag (`GetOpenShare`) | Stage 2-1. Platform feature, no offline value |

## B. New event formats in Idle (6 new types, 3 new variants)

Every one is wired in `model/activitymodel`, but **dates, rewards and most rules come from the server**. The pack holds no activity schedule table. That a format exists does not show that the event ever ran or is running.

| Event | Type | Evidence |
| --- | --- | --- |
| Dragon Boat Race | 70 | 1875–1877; timing taps (Perfect, Excellent, Missed), distance, mileage level, ranking |
| Collect Game (match three falling items) | 69 | 1850–1852; two skins in `BaseGuidePicture` (96, 98) |
| Hero Photo | 67 | 1845–1848; battle type 31; 7 zones whose developer note says "anniversary photo" |
| Lucky Raffle / Anniversary Draw | 66 | 1840–1841; `WndAnniversaryDraw`, pity bar, ranking |
| Scene Theme | 65 | 3330; staged scene unlock |
| Combination Task | 56 | 3280–3283; task groups by day |
| Anniversary Shop | 2, subtype 3 | `activitymodel:586` |
| Multi Sign (check-in with make-up days) | 3, subtype 3 | `activitymodel:639`; protocol 1094 |
| 7-day upgrade packs (paid) | 20, subtype 2 | `activitymodel:666` |

There is also an SSS+ layout for the existing hero theme event (`ComHeroThemeSSSPlus`).

Festival names appear only as avatar and frame items: 1st Anniversary, Childhood, Dragon Boat, Summer, Chinese Valentine's Day, Restoration Day, Mid-Autumn, National Day, Halloween, Thanksgiving and Christmas 2024, New Year and Spring 2025. They point to themes, not to mechanics.

## C. Extensions of features Plague already has (12)

1. **Four finished heroes: Astro-Prophet (20019), Final Witch (30019), Moonlit Twins (40006), Crimson Count (50006).** Plague has the same IDs with no name, "Coming soon" and borrowed skills. `mod/lua/Offline/Unreleased.lua` maps exactly these four to other heroes. Idle has their names, stories, own skill scripts and models. They are *completed*, not new IDs.
2. Hero awakening: 33 heroes have awakening rows against 4 in Plague. `openAwake` is set on 30 against 4.
3. Vehicle Fairy Queen (100008). Plague has 7 vehicles.
4. Vehicle part Withering Sakura Cannon (5th).
5. Vehicle stars 41–50. Plague stops at 40.
6. Expedition difficulty 17 and 18 (76 rows).
7. Five toys: Capture Ball, Magic Gloves, Glowing Mushroom, Bat Dart, Pea Doll.
8. Collectible Fairy Lamp.
9. Four hero bonds, one for each hero in item 1.
10. Five hero stories: 50005, 10019, 20019, 30019, 40006.
11. Guild Dungeon seasons (51 rows, 2288 more events) and 1200 more guild skill rows.
12. Attributes for PvP and PvE attack and defence and for critical damage reduction.

## D. Defined in Idle but closed or without a caller

- Automatic Dice (196), Triple Dice (198), Quadruple Dice (200; the code comment says ×5) and system 193: condition 9990000. Only Double Dice opens, at level 24.
- `WndFormationSubstitute`, `WndPanelAndGiftRank`, `WndWorldBossRewardAndTips` and `WndMonopoly`: registered, never opened by name.
- `BaseChapterReward` (200 rows): registered, no reader in the client.
- A street bank is described in `BaseGameConfig` 229–230, but its building table is absent.

## E. False positives: looks new, is shared

- **World Crusade, Behemoth Factory and Titan Behemoth already have rows in Plague's `BaseSystem` (187, 191, 192).** They are placeholders: condition 9990000, no enum, handler, window or protocol.
- Invading Titan, The Marksman and Number Storm are in both. Idle turned them into board tiles.
- Titan Core, Hero Return, Wish Recruit, Guild Dungeon, Honor Core, Border Defense, Shooting Trial, Bomb Technician and Online Gifts are in both.
- No new chapters: 203 in both. Idle has 31 fewer stages and different rewards.

### Open in Plague, closed in Idle

| Feature | Plague | Idle |
| --- | --- | --- |
| Game Machine (153) | Stage 4-10 | Condition 9990000, and forced shut in `rolesystemopenmodel:486`. The comment says the board version hides it. Reward rows fell from 198 to 30 |
| Vehicle Evolution (154) | Stage 3-3 | 9990000; the board's Vehicle Factory takes its place |
| City Event (30) | Stage 2-10 | 9990000; now a board tile |

## F. In Plague but unavailable in offline Build 7

**1. Scheduled events.** `Server.lua:779–782` answers `ProtoID_ActivityInfoList` with an empty list, so none of Plague's 54 activity types can start from a schedule. Examples: Alien Boss, Strike, Search Treasure, Alien Baby, Star Recruit, SR Turntable, Space Exploration, Hero Training, New Year flip cards. Some of their goods can be bought through `EventShop.lua`. That is not the event itself.

**2. Closed on purpose, 36 systems** (`Server.lua:73–75`):
- 23 need other players: guild, guild boss, guild dungeon, guild battle, cross-server arenas, Star Arena, Championship, friends and chat, with their shops and rankings.
- 13 are money or SDK features: monthly card, funds, top-up, subscriptions, community and invites.

**3. Pending, 9 systems** (`Server.lua:81–83`):

| ID | System | State in Idle |
| --- | --- | --- |
| 155 | Online Gifts | Open at level 6 |
| 108 | Fun Gacha | Row opens at level 54; `BasePet` table missing there too |
| 119, 130, 131 | Border Defense, Shooting Trial, Bomb Technician | Closed (9990000) |
| 78, 99, 105, 107 | Tournament, LongDrive, Artifact, Pet | No system row |

Idle does not supply the missing parts for the last eight. It is not a source for finishing them.

**4. Protocols.** Plague's client has 559 distinct direct send calls. About 252 have an offline answer and about 307 do not. Nearly all of the 307 belong to groups 1 to 3. This is a static count with a margin of error, not a bug count.

**Documentation drift:** `README.md` and `HISTORY.md` still list 153 (MiniGame) as pending. `Server.lua` at `85c137b` no longer does.

## Recommended order for offline work

The bug queue in `TASKS.md` comes first. These are owner decisions, not queued work.

1. **A local event schedule, using Plague's own client.** It replaces the empty list and unlocks the most with no foreign assets. Start with Online Gifts (155): UI and handler exist and it has 2 requests. Then a solo event such as Space Exploration or New Year flip cards. Rewards have to be written by us, because the tables never held them.
2. **Small extensions:** Expedition 17–18, vehicle stars 41–50, Polar March difficulty. Mostly numbers, but they rely on new attribute rows and Polar March needs client code.
3. **The four finished heroes.** Most visible to the player. Needs models, skill scripts and buff scripts from Idle, and `Unreleased.lua` must stop replacing them, with a save migration.
4. **World Crusade as a solo boss, then Titan Behemoth and its factory.** Large: new battle code, UI and assets, and a replacement for server ranking.
5. **Skip:** Explore the Street (replaces the main map and economy), Giveaway, paid packs.

Items 2 to 4 need Idle content. Whether it may be used is for the owner to decide. Bundle compatibility between the two builds was not tested.

## Limits

- Plague's asset bundles were not available (its base APK holds none). UI bundles were confirmed for Idle only; for Plague, code and tables were compared.
- Live schedules, server flags, regional differences and hot updates cannot be seen in the pack. The hero release table differs by server range.
- No runtime test. "Wired" means a code path exists, not that it works.
- Three Plague i18n files do not parse as Lua here. Their key and English columns were read as text. This affects names only.
- Window callers were found by name. A name built at run time would be missed.
- Awakening, buff and attribute numbers were counted, not checked for balance.

[Checkpoint register](CHECKPOINTS.md) · [Input manifest](INPUTS.md)
