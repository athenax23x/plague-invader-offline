# Report · Build 19.1 (source candidate)

- **Base:** `0f88cdd1de9e560544fb22cd00d6b5fafffe688e` (Build 19). `main` was not used.
- **Instructions:** `docs/pvp-expansion` at `6d71626`, all four files.
- **Input:** the same merged client as Build 19, in a private work folder. Nothing from it is in Git.
- **Scope:** milestone 19.1 of the roadmap. Nothing of 19.2 or later. No APK, signing or merge.

| Part | Commit | Test |
| --- | --- | --- |
| Late or repeated end of an earlier Arena round | `e2bb94a` | `series_late.lua`: 11 checks failed before, 41 of 41 pass now |
| Opponents from the player's own power up to +2,000,000, inclusive | `c1e7c4d` | `rival_power.lua` 67 of 67 |
| Light and Dark together for the player only | no code change was needed | `one_path.lua` 36 of 36, 13 kinds of fight |
| Behemoth and Mecha in a tactical Arena fight | the commit of this report | `sight.lua` 153 of 153, `phone_arena.lua` 131 of 131 |

## Behemoth and Mecha

| Asked for | What it does |
| --- | --- |
| Size | Behemoth 75%, Mecha 85%, heroes and ordinary summons 100%. Choices 75, 85 and 100% each, and a reset. Kept in the save as `S.sight`; damaged or missing values become the defaults |
| Opacity | 60% for one covered hero, 35% for several, 20% when the chosen one is covered. Fades at 4 per second, comes back after 0.35 s. A hero counts as covered from half of its picture and until less than 30%. Each model on its own, both teams |
| Heroes first | A covered hero gets the game's floor frame in blue or red. A rival that cannot be targeted is not given away. Frames take no touches |
| Camera | Steps back by 8% at most, slowly, when a hero or the Behemoth leaves the safe part of the picture; returns after 2 s. Never while a finger is down or a hero is being placed |
| Way back | Everything is undone at the end of a fight, on Skip, when a model goes back to the game and when a part fails. A part that fails stays off for that fight and writes one line to the log |

**It cannot reach the fight.** Shots start and end at the bones of the drawn model, so a model that stays small would be hit at another time. The size is therefore set after the last step of a frame and taken back before the next one. Three fights with fixed seeds were each fought with no changes, the defaults, original size and all small: every cast, target, time, life, energy, place and winner is identical. Both Behemoths, both Mecha, covered heroes and the camera moved in those fights.

**Cost in the simulator:** about 0.1 ms more a frame. Copies of materials exist only while a model is see-through and are destroyed after it.

### Native controls

| Control | Item of the game | Place and why |
| --- | --- | --- |
| Gear on the Arena page | `公共ICON/BtnIcon`, page 3 (settings) | Right under the page's own rule button, same size. Only with "Mode: taktis" |
| "Ukuran Behemoth", "Ukuran Mecha" | `角色/ComQuality` with its three checks | Two more rows in the list of the game's settings window that holds the picture quality |
| "Reset ukuran Arena" | the button of the same window's own list | With the other buttons there |

No panel, no button in the fight.

### What could not be done safely

- **Outlines or silhouettes of covered heroes.** No hero model has the outline part, and adding it writes into meshes that all fights share and that cannot be read. The floor frame stands in for it.
- **Two old vehicle forms (`u101_1`, `u105_1`) stay solid.** Their shader works out opacity differently.
- **Particles of a vehicle do not fade.** Shots leave from the place where the model of full size has its barrel, a little away from the smaller picture.

## Checks

| Check | Result |
| --- | --- |
| Whole simulator suite | PASS, 137 of 137 cases |
| Walks over the strict interface | PASS, 8 of 8 |
| Android | **NOT RUN.** Above all to look at: how a faded model mixes with effects in front of it, the smaller models' effects, frame rate on the phone |

**Failures that were there before.** `bots` and `tough` draw their line-ups from the clock and fail at times, so both ran with 40 fixed seeds on Build 19 and on this code. The same seeds fail with the same checks:

| Test | Build 19 | Now | What fails |
| --- | --- | --- | --- |
| `tough` | 12 of 40 | 12 of 40 | 11 times the fight is over before the opponent's Behemoth may come (5 s). Once summons are still counted when a side has no hero left |
| `bots` | 24 of 40 | 24 of 40 | One offered opponent about 0.1% above the one before it, or heroes whose strength in the fight is 2.5% under what their number says, where the test allows 2% |

The suite had both pass this time; that is luck of the draw and no fix.

## Known limits

- The bound of +2,000,000 is measured against the best strength the player showed in a mode since the game was opened. With a weaker line-up put in later, an opponent can be further above until the list is refreshed. A team below about 43 million meets no more than its own 4.7%, as before.
- The Behemoth that a player or an opponent calls moves in the steps of the fight and is not smoothed between them, as in Build 19.

## Rollback

"Mode: asli" gives the game's own fight. 100% for both gives the original sizes, and the models still turn see-through. Removing `"Sight"` from the list in `Boot.lua` takes the whole part away, or revert the commits one by one. Saves stay readable by Build 19, which ignores `S.sight`.
