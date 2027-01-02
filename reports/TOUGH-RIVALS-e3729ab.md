# Developed PvP opponents, their mecha and Behemoth

**Source:** `fix/tough-rivals` (`e3729ab`), one commit on `e332afa`. Claude Code Cloud. Build 13 made from it (below).

## Owner requests (after Build 12, newest wins)

1. Line-ups that answer the owner's team; up to two or more SSS+ per team.
2. Opponents may use a Behemoth (Godzilla or Rampaging Ape) and a mecha other than the default one.
3. With a team of 101M, opponents worth 102M (easiest) up to 111M (hardest), fluctuating.
4. Their heroes must really be awakened, at max level, well equipped: the number must not be a label.

## Causes and fixes

**The number was a label.** Opponents were not awakened, had fewer stars and levels the easier they were, wore sets at set star 0, and their value was compared with a player's value that left out the Behemoth. Now each opponent hero is awakened 3 times, at the last ascension and level 240 (shown level up to the player's highest), with maxed potentials, the top armour set, two watches (best skills of six rolls) and a toy. A bot's value is the player's whole team (heroes, mecha, Behemoth) times 102/101 to 111/101, so it grows with the player (`Bots.lua`).

**Line-ups.** Opponents rank the six factions by how they fare against a snapshot of the player's team (renewed daily and on refresh) and build from the best ones, with a tank and a healer and at most two SSS+. The team in the list is the team that fights.

**Mecha and Behemoth.** Opponents field one of the three newest mecha skins and a Behemoth, raised like the player's best, and call the Behemoth in (`Battle.lua`, `Behemoth.lua`, `Boot.lua`). The game's own "defender Behemoth" note reads as set before anything happened, so the mod keeps its own.

**Fights ended in about a second.** The game ends a fight when one side's vehicle falls. Watch skills that take a share of life (for example `654035` "Scary Doll", `653935` "Royal Fan") reach vehicles, so with a vehicle on both sides one of them fell within 0.3 to 0.8 s with all heroes standing. In PvP fights the heroes now decide: a side is beaten when none of its own heroes is left; summons and the Behemoth do not count. Fights against monsters keep the old rule.

**Frozen fight.** A creature-calling buff (`BuffEntity_4000`) raised an error when nothing was left to aim at; the game drops a failing update listener, so the fight stood still. It appeared in 2 of 4 runs of `test/skip.lua` with the new rule. The creature now appears next to its caller.

## Win rates (Linux simulator, both teams on auto)

Player team in the measurement: five factions, awakened, maxed potentials, top set, two watches with rolled skills, Behemoth at its last star, mecha level 1. 20 opponents per level.

| Opponent value | Player wins | Average fight |
| --- | --- | --- |
| 102/101 (easiest) | 11/20 | 48 s |
| 111/101 (hardest) | 10/20 | 47 s |

Manual skill timing and the owner's real team are not in these numbers.

## Checks (Linux simulator)

| Check | Result |
| --- | --- |
| `test/run_all.sh` | PASS 110/110 |
| Phone walks | PASS 8/8; they print script errors from `wndsecrettreasureupgraderesult`, `wndcarrierskinmain` and `Packs.lua:264`, none in files this change edits (not compared with a run of `e332afa`) |
| `test/save.lua` | PASS 57,638/57,638 |
| `test/tough.lua` (new) | PASS 77/77; on the old code the value, development, vehicle and Behemoth checks fail, and the two checks for the win rule and the frozen fight failed before their fixes |
| Old tests with old rules (`bots`, `arena3`, `build10_fixes`, `lineup`, `skip`, `watch`) | expectations changed to the new rules, PASS |
| Android device | owner reports Build 13 fine (below) |
| Independent QA | NOT RUN |

In-fight strength is above the list value: the opponents' watches add up to 28% life and 8% attack on top, as the player's do.

## Build 13

Made from a clean copy of `e3729ab` with `tools/build_apk.sh`, on the owner's word. Unsigned; the owner signs it.

| File | Bytes | SHA-256 |
| --- | --- | --- |
| `com.anotherworld.android.apk` | 28,431,393 | `de29feef6e9e87dc6d1313176b88b885de0237a0d8723b8068ffff6b11f074cf` |

- The arm64 split and the asset pack manifest are byte-identical to Build 12's, so only this file is new.
- The 48 tracked mod files in the APK equal `e3729ab`.
- Against Build 12, only the nine mod files of this change differ, and `classes.dex` in byte order: its 8,695 classes are the same by name and content.
- Phone: the owner tried it and reports it fine ("aman"). No log or item-by-item result was given.
