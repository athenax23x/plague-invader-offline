# The four findings of the battle audit fixed, and Build 17

Source tip: `fix/behemoth-collectible` `be4868297b5d95445b45ff8a3749c6c6e1731481` (tree `8b9351e2be2f3140bc4acc16938882a06d46a9a9`), four commits on top of `fix/behemoth-effects` `61cbbf2`. No pull request, nothing merged.

The owner asked for the four findings of [BATTLE-AUDIT-61cbbf2.md](BATTLE-AUDIT-61cbbf2.md) to be fixed and for Build 17 after that.

| Branch | Commit | Before | After |
| --- | --- | --- | --- |
| `fix/pvp-bonus` | `68f9453` | Every fight used the PvE bonus of titles and potentials | Against heroes the PvP bonus counts, against monsters the PvE one; for both sides |
| `fix/bond-levels` | `bff1b8a` | Only the last level of a Hero Bond counted (damage 2%) | All levels add up, as in the table (damage 5%) |
| `fix/bond-effects` | `9e7cc35` | "Ignores DEF", "Ultimate DMG" and the shield half of "Healing and shield" did nothing | They count: 20% less defence, ultimates 6%, shields 2% |
| `fix/behemoth-collectible` | `be48682` | Fairy Lamp gave the Behemoth nothing | Its own life, attack and defence rise by 0.5% to 2% of its base value, on its page and in a fight |

Notes:

- A bonus for ultimates counts as half as much on all damage, as everywhere else in the mod.
- Opponents carry Hero Bonds and PvP bonuses too, by the same rules.
- The power shown for heroes does not change; the bonds were already counted there in full.

## Verification

Linux simulator only; each check run once.

- `test/hero_effects.lua` (21/21) and `test/behemoth.lua` (36/36): each of the four new checks fails on the code before its fix.
- Full suite: 126 cases, 124 passed, 2 failed, the same two as before these fixes: `bots` (does not allow for the small spread between opponents) and `tough` (the test team falls before the opponent's Behemoth arrives).
- Walks of the strict interface: 8/8.
- Android and independent QA: NOT RUN.

## Build 17

Made from a clean copy of `be48682` with `tools/build_apk.sh`, on the owner's word. Unsigned; the owner signs it.

| File | Bytes | SHA-256 |
| --- | --- | --- |
| `com.anotherworld.android.apk` | 28,445,295 | `e312c71f6cc6ea5b5ea0b236b51395edda7a29e7b4d1c8977a51ee396415f488` |

- The eight entries of the arm64 split and the asset pack manifest equal Build 16's, so only this file is new.
- The 51 mod files in the APK equal `be48682`.
- Against Build 16, nine mod files and `classes.dex` differ. The dex has the same 8,695 classes with the same content.
- It also holds what came after Build 16: both awakening paths shown in the window, all Behemoth choices in one cast, Behemoth passives, and the fixes for weekly missions, gear over 100 and heroes over the limit.
- Phone: not yet reported on.
