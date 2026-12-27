# Free upgrades, watch pick, role filter and limits audit

Source tip: `fix/button-owner` `212fa12a08dd40731cc8972878dd34a9ec0eec1e` (tree `76179e94391b44534294e30223c143c12e5c92b0`), eleven commits on top of `fix/tough-rivals` `e3729ab`. Build 14 made from it (below).

## What the owner asked for and what changed

| Request | Commit | Change |
| --- | --- | --- |
| Potential past the last level (from the phone log) | `5543722` | Potentials stop at the game's last level. |
| Unlock every hero bond | `1d4713d` | Every bond is complete. |
| Throw away purple cores | `f3b1aab` | One button on the Titan Core page. Cores in effect are kept. |
| Jump to the next milestone on long upgrades | `1c45388` | Behemoth (next skill unlock), Faction Boost and Honor pages and Vehicle Cauldron (every 50), faction skills (next tier), collectibles (every 5 stars). |
| Pick the watch skill combination | `cfd5d7f` | A button under Recast opens the game's own picker. Picking is free. |
| MAX hero step by step, with toys and equipment | `21b4fda` | One press raises a hero one star, potentials and awakening one stage, gear and toy one step. Refine, set star and toy pages have their own button. |
| Role filter under the faction filter | `9994fac` | A second copy of the game's selector, both drawn at 0.8. |
| Resonance level every 5 | `27d3a20` | Stops at 240 + 5 per hero of 12 stars or more, at most 300. |
| Audit that nothing passes the game's limits | `7ccf6a5` | See below. |

All upgrades added here are free.

## Two defects of the new code, found by the full run

- `38fac6b`: the toy page stopped with a script error when the raised toy came off a stack, because it asked for the new toy before the reply had arrived. The toy test did not read the mod's log; it does now.
- `212fa12`: every yellow button the mod added made the game write `may be memory leak`, which failed all eight walks of the interface. The same walk on `e3729ab` had no new error.

## Limits audit

`test/limits.lua` gives an account every released hero and gear at the bottom of its ladder, presses every free upgrade until its button is gone (796 presses), then looks every value up in the game's tables.

- Heroes, potentials, awakening, runes, watches, toys, Behemoths, faction levels and skills, Honor Core, Honor Enhancement, both cauldrons, collectibles and resonance end inside the tables.
- One defect found and fixed: the server accepted any skill for a watch slot, including one from another watch's list, the other slot's skill, or two of one kind. The game's screen offers none of these; the server now refuses them.
- Computer opponents' heroes are within their last ascension and level.

**Known and intended:** opponents are fitted to 102–111% of the player's team power. Their heroes are built inside the game's limits, then HP, ATK and DEF are scaled to reach that power. Against a fully maxed player this gives opponents higher stats than a maxed hero has. The owner asked for these opponents; nothing was changed.

## What the two base APKs have that the mod does not (PvP only)

The owner asked to leave PvE out.

- **Guild War (Guild Battle, system 17100)** is the one large PvP mode in both games that cannot be played. The client has its screens and requests (17 guild battle requests unanswered). It needs a guild, which the mod keeps closed, so it would take a computer-run guild and enemy guilds. Not built: the owner has not decided.
- Friend sparring needs the friend system, which is closed. Small.
- The old Cross-Server Arena (7700) is replaced by Pinnacle Arena, which the mod has.
- Arena, Championship, 3v3 (Star Arena) and Pinnacle Arena are playable.
- Heroes: every released hero of both games is in the mod. Four unreleased ones are not obtainable: Warlord (95002, has full art), Moonlit Twins, Moonlit Twins [Black] and Boxing King (art missing or incomplete).
- Items: every item of both games is in the mod's tables. Whether each one has a source in play was not checked.
- Artifacts and pets cannot be added: the clients lack their handler or table.

## Verification

Linux simulator only, on `212fa12`: full suite 118/118, walks of the strict interface 8/8 with no new error, `save.lua` 57,638/57,638. Android and independent QA NOT RUN.

## Build 14

Made from a clean copy of `212fa12` with `tools/build_apk.sh`, on the owner's word. Unsigned; the owner signs it.

| File | Bytes | SHA-256 |
| --- | --- | --- |
| `com.anotherworld.android.apk` | 28,440,062 | `e2d1d33204ce60edeb3016d8c1cc45319b1a1cb5f7676267f35f475fba314d65` |

- The eight entries of the arm64 split and the asset pack manifest equal Build 13's, so only this file is new.
- The 51 mod files in the APK equal `212fa12`.
- Against Build 13, twelve mod files, their index and `classes.dex` differ. The dex has the same 8,695 classes by content; two obfuscated file names of the disassembly are swapped.
- Phone: not yet reported on.
