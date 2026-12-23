# Build 10 play report and feature audit

**Source:** `fix/phone-build10` (`e728e1a`), on top of `8a3d6ae` (Build 10). Claude Code Cloud. No Build 11 made.

## Owner reports from Build 10

| Report | Cause | Fix |
| --- | --- | --- |
| Titan Core shows 0 with active cores | The page wrote the number only after a merge. The audit also found that cores had no effect on heroes or vehicle skills. | Number written when the page opens; cores now add their attributes to heroes and their two skills to the vehicle. |
| PVP opponents too strong at about 70M | Opponents were a share of the team's power without an upper limit in power. | Hardest opponent at most 1,000,000 above the owner; most opponents below. |

## Mandatory features

Mandatory means the systems the merged client opens (`BaseSystem`), grouped:

| Group | Systems |
| --- | --- |
| Campaign | Stages, main quest, side quests, city events, AFK and fast rewards |
| Heroes | Recruit, level, star, awaken, potential, bond, faction boost, resonance, honor core, collectibles |
| Gear | Equipment, runes, toys |
| Vehicle | Mecha, evolution, cauldron, modification, warehouse, Titan Core, Titan beasts |
| Combat modes | Towers, arenas, 3v3, Pinnacle, Championship, Polar March, expedition, world boss |
| Economy | Shops, bag, mail, ranking, daily/main/achievement tasks, passes, funds, monthly cards, 7-day and limited events |
| Mini games | Invading Titan, God Gun, Digital Storm, game machine |

Left out on purpose: online and social systems (guild, chat, friends, cross-server), real money and SDK, the street board (owner's decision), and systems the developers never finished.

## Gaps found in Build 10 and fixed

- Vehicle numbers on the phone stayed as they were at login, so the game logged mismatches after upgrades.
- Script errors in the Build 10 phone log: the toy window and vehicle modification still listened after they were closed.
- Script errors behind buttons (simulator with strict interface objects): closing the vehicle and Titan beast pickers, hero book, Digital Storm and the Titan game; leaving a fight; "Go" to a vehicle tab; vehicle evolution tabs without tasks; saving the Championship team; the recruit points window.
- The top-up pack page could fail when opened before its packs arrived.
- The shop that sells for Pinnacle coins (shop 108) was never offered, and its button opened another shop.

## Checks (Linux simulator)

| Check | Result |
| --- | --- |
| `test/run_all.sh` | PASS 105/105 on `e728e1a` |
| `test/run_all.sh ... phone` | PASS 8/8 on `e728e1a` |
| `save.lua` | PASS 57,638/57,638 on `e728e1a` |
| Android device | NOT RUN |
| Independent QA | NOT RUN |

Still tolerated in the phone walks (`test/phone_known.txt`): listeners of thrown-away windows, windows the walk opens without what fills them, a fight the walk skips before it ran, the game's note when a shop page asks for its stock, and window timing notes.
