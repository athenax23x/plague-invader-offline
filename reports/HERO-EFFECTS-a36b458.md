# Role armour, both awakening paths and hero effects that work in a fight

Source tip: `feat/role-gear` `a36b45824be628d5953864adb41afebfe00f83dc` (tree `ae5a73b62988b516d135ea0960948fabde9f5c8d`), six commits on top of `feat/mecha-steps` `1705f82` (Build 15). Build 16 made from it (below).

## What the owner asked for and what changed

| Request | Commit | Change |
| --- | --- | --- |
| MAX puts on armour that suits the role | `0c8cff0` | Tank, Assault, Shooting, Firepower and Support each get the rainbow set made for them (healing for Support). |
| The MAX button was cut off | `b66b065` | Moved inside the screen. |
| Role filter on the line-up screen before a fight | `0cdf81c` | Second row under the faction filter; both work together. |
| Is the Light / Dark choice real? Use both for the player only | `5d8c281` | The choice was real, but only one path worked at a time. The player's heroes now fight with both; opponents have exactly one. |
| Is the skill change beside Awaken real? Audit every skill, gear and hero effect | `5df106a` | See below. |

## Findings of the audit

| Effect | In a fight before | Now |
| --- | --- | --- |
| Potential skill, choices 1 and 2 | Worked, but stayed at the strength of the level it was picked at, and lost its mark in the window | Grows with the potential; old saves keep their choice |
| Potential skill, choice 3 ("Mysterious Power") | Nothing | Ultimate damage and protection +12% to +20% |
| Two-piece bonus of armour sets 1 to 5 | Nothing | Works |
| Faction skills 1 to 3 | Nothing | Works |
| Collectibles' damage and protection | Nothing | Works |

Cause: the engine never runs skills that only add to a stat (type 100), and runs faction skills for a whole team (type 101) only from the battle's own list. Both raised a hero's power and nothing else. The stat bonuses now count for opponents too, who carry the same kind of skills; the opening bonus of faction skill 3 is played for the player's side only, because the engine has no such list for the other side.

Run on the client's battle engine, 90 seconds per fight: 73 heroes with their potential, and every kind of toy skill (53). Every ultimate, countdown and starting skill was used, started an effect or hit an enemy. Basic attacks that never came were replaced by a hero's own stronger attack or by those of its changed form. Three passives (`10011032`, `20006041`, `30009041`) have no effect rows of their own in the table and were not measured.

## Verification

Linux simulator only; each check run once, as the owner asked.

- `test/hero_effects.lua` (new): 12 of 15 checks failed on the code before, 15/15 now. `test/awaken_paths.lua`: 27/27. `test/lineup_filter.lua`: 20/20.
- Full suite on `5df106a`: 125 cases, 123 passed, 2 failed; not rerun as a whole.
  - `awaken_paths`: every check passed, but the test cuts fights short and the client then logs an error of its own. Accepted for this case in the tip; whole fights end without it.
  - `bots`: in 2 of 8 offers an opponent is slightly stronger than the one above it. Opponents differ by up to 0.9 million either way by design since Build 15 and the check does not allow for it. That code is unchanged here. **Open:** loosen the check or sort the offers.
- Walks of the strict interface: 8/8. `save.lua`: 57,638/57,638.
- Android and independent QA: NOT RUN.

## Build 16

Made from a clean copy of `a36b458` with `tools/build_apk.sh`, on the owner's word. Unsigned; the owner signs it.

| File | Bytes | SHA-256 |
| --- | --- | --- |
| `com.anotherworld.android.apk` | 28,443,884 | `8259bb31757e8123e286e239954c74935dafed7c90ecb938004764a6e400c312` |

- The eight entries of the arm64 split and the asset pack manifest equal Build 15's, so only this file is new.
- The 51 mod files in the APK equal `a36b458`.
- Against Build 15, six mod files and `classes.dex` differ. The dex has the same 8,695 classes with the same content.
- Phone: not yet reported on.
