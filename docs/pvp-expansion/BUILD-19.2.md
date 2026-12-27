# Report · Build 19.2 (source candidate)

- **Base:** `cd808d5` (Build 19.1, not yet in an APK). `main` was not used.
- **Instructions:** `docs/pvp-expansion` at `6d71626`, all four files.
- **Input:** the same merged client as Build 19, in a private work folder. Nothing from it is in Git.
- **Scope:** the five discoveries the owner chose from the audit: D1, D2, D3, D4 and D8. Nothing else from the audit, nothing of 19.3 or later. No APK, signing or merge.

| Part | Commit | Test |
| --- | --- | --- |
| D1 Guild Tech | `a0663f5` | `guild_tech.lua` 138 of 138 |
| D2 Spin and Senior Spin | `f039838` | `turnable.lua` 31 of 31 |
| D4 Triggered part of Super Vampirism and Super Bloodthirst | `a899b6d`, `d292f2d` | `watch.lua` 44 of 44 |
| D8 Hero Combo | `f39b106` | `hero_combo.lua` 83 of 83 |
| D3 Costumes, and the settings window of 19.1 | `d1ebd70` | `costume.lua` 30 of 30, `phone_arena.lua` 132 of 132 |

## What each does

| Part | The player | The opponents | Save |
| --- | --- | --- | --- |
| Guild Tech | Levels and three skills for each hero class. Materials in the shop tab "Guild Tech" | The same levels and skills. Their team skills run too | `S.guildTech` |
| Spin, Senior Spin | Two more prize wheels. The luck bar gives the prize it shows | Not part of a fight | As before |
| Triggered effects | Below 30% life: 10% more leech for 5 s, once a fight. The first crit has twice the crit leech | The same | None |
| Hero Combo | 36 pairs of 18 older heroes. Both owned once: the first gets +24,000 or +48,000 life and +600 or +1,200 attack, at most +72,000 and +1,800 for a hero | The same bonus on the same hero | `S.heroCombo` |
| Costumes | Three people and the floor of the city, the commander on the map and on the battle page | Not part of a fight | `S.costume` |

The new save fields are absent from an older save, which starts with nothing raised, nothing activated and the season's costume. Older builds ignore them.

- **Six combos named bonuses that are not in the game** (120021, 120022). They get the two values that every other pair has. This is a decision, not a find.
- **Costume dates are ours:** 15 December to 6 January and 20 January to 20 February, by the clock of the phone. A choice in the settings holds until it is tapped again.

## Native controls

| Control | Item of the game | Place and why |
| --- | --- | --- |
| Guild building | The building and its own name label, `WndGuildTechMain` | Guild Tech belongs to the guild; the guild itself stays shut |
| Jump button in Guild Tech | `公共ICON/BtnCommon`, as on every other upgrade page | Beside the page's upgrade button |
| Airship building, tabs Spin and Senior Spin | `WndTurntableMain` and its own tab list | The window's own tabs, beside Behemoth Factory |
| "Bond" on a hero's page of the gallery | `btnCombo` of `英雄图鉴界面`, icon `资源_公共资源/anniu_xt01_jiban` | Placed there by the developer under Story, then hidden. Opens `WndHeroCombo`. City, Collection building, a hero |
| "Kostum kota" | `角色/ComQuality` with its three checks | Fourth row of the game's settings window, under the ones for the picture |

## A mistake of 19.1, repaired

The settings window is drawn for four rows with 60 between them. 19.1 added its two Arena sizes to the three of the game, so on a phone the buttons would stand below the window. The simulator does not lay lists out, and the 19.1 test left the 60 out. The gear of the Arena now opens the window with the two sizes and their reset alone; from the profile it shows the game's three rows and the costume. The test counts the space between rows now.

## Checks

| Check | Result |
| --- | --- |
| Whole simulator suite | 139 of 140 cases PASS, `bots` FAIL |
| Walks over the strict interface | PASS, 8 of 8 |
| Android | **NOT RUN.** Neither 19.1 nor 19.2 has been on a phone |

- **`bots` failed before as well.** It draws opponents from the clock. Over the same 40 seeds it fails in 24 on Build 19 and in 27 now, with the same two checks and misses of the same size (strength in the fight 2.46% off where 2% is allowed, an offer up to 3.8% above the one before it). The opponents of a seed are others now, because Guild Tech uses up random numbers at login.
- **`sight` got a fourth seed.** For the same reason none of its three fights had the camera step back any more, which happened in one seed of eight before. The checks of the camera by hand passed throughout.
- **`watch`:** `a899b6d` passed only because a failing check had been removed. `d292f2d` puts it back, corrected and stricter, after the cause was found. It fails when the engine's removal of the trigger is switched off.

## Known limits

- The simulator does not draw. Costumes, icons, texts that are too long and the look of every window need the phone.
- The buff behind the 10% can arrive twice when two hits land in one step. It does not add up: the engine renews the first one.
- Hero Combo has no red dot. Its list shows what can be activated.
- The limits listed for 19.1 still hold.

## Rollback

Each part is one module and one commit. Taking `"Offline/GuildTech"`, `"Offline/HeroCombo"` or `"Offline/Costume"` out of the list in `Server.lua` switches it off, or revert the commits one by one. Saves stay readable by Build 19.
