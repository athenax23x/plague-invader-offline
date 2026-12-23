# Watch effects work in fights

**Source:** `fix/watch-attribute-skills` (`3d51e19`, tree `6d140b74`), one commit on `8ca4c74`. Claude Code Cloud. No build made.

## Owner request

Fix the first finding of the [PvP audit](PVP-AUDIT-8ca4c74.md): turn the dead watch effects on.

## Cause

23 of the watch effects only add to a stat and have skill type 100. The battle engine has no such type, so it never ran them, and the offline server did not count them either. They showed on the watch and did nothing.

## Fix

The server adds these bonuses to the hero's stats when it sends a fight (`Battle.lua`, `addWatchStats`), for the player and for computer opponents, after opponents are fitted to the player's strength.

Turning them into battle buffs was tried and rejected: the engine keeps only the highest-level buff of this kind, so a watch with life and leech lost the leech.

## Effect the owner should know

- Numbers follow the game data, which differs from some descriptions: Super Attack 8% (text 18%), Super Crit 10% (text 30%), Super Crit DMG 40% (text 50%), Super Vampirism 14% (text 16%).
- Watches work in fights against monsters as well.
- Life and attack from watches now count for the skip button. Crit and leech do not.
- The opponent numbers shown on screen still do not include them.

## Not done

- Super Vampirism and Super Bloodthirst carry a triggered part in the data that their text does not mention. It stays off: the engine never ran it, and Vampirism's would remove lower-level versions of two other watch effects.
- Skills of type 100 from other sources (armour set two-piece bonus, treasures, bonds and the like) are still not applied.

## Checks (Linux simulator)

| Check | Result |
| --- | --- |
| `test/run_all.sh` | PASS 107/107 on `3d51e19` |
| Phone walks | PASS 8/8 |
| `test/save.lua` | PASS 57,638/57,638 |
| `test/watch.lua` (new) | PASS 18 checks on units of the client's battle engine; 14 of them fail without the fix |
| Android device | NOT RUN |
| Independent QA | NOT RUN |

`test/bench.lua` (new) runs the client's battle engine headless, with stand-ins for the Unity objects. It holds no game files.
