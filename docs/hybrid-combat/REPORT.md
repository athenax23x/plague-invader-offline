# Report · Hybrid Tactical Combat in the ordinary Arena

- **Base:** `be4868297b5d95445b45ff8a3749c6c6e1731481` (Build 17, `fix/behemoth-collectible`), the latest combined source named by `docs/claude-cloud-handoff`. `main` was not used.
- **Input:** the merged client in a private work folder, as for Build 17. Nothing from it is in Git.
- **Scope:** ordinary Arena only. Pinnacle, 3v3, Championship, Polar March and all PvE modes run as before.
- No hero, faction, role, watch, awakening, mecha, Behemoth or opponent strength was changed to make fights longer.

## What works now

| Phase | Before | After | Files |
| --- | --- | --- | --- |
| 1. Speed | 1x and 2x. Another speed or frame rate gave another fight | 0.25x, 0.5x, 0.75x (default), 1x, 1.5x, 2x, a full pause and 0.1x slow motion. The Arena always moves by the same step, so the same start gives the same fight at every speed. "Tempo Arena" off brings the game's own clock back | `Pace.lua` |
| 2. One hero | Heroes only fought by themselves | Attack this one, walk there, guard this ally, keep the ultimate back (until released, until the target's shield is gone, until an ally is below 40%, or together). Free. Speed, range, collision, bounds, cast locks and control effects stay those of the game. Every order ends by itself | `Orders.lua` |
| 2. Touch panel | None | Tap a hero or its portrait: health, energy, target, who aims at it, who hits it, who heals and guards it, control effects. Tap a rival to attack, drag from the hero to walk. Choosing slows down, pauses or does nothing, as set | `Tactics.lua` |
| 3. Team commands | None | Focus (1 CP), Protect (1 CP), Strike (2 CP), 4 s each. 3 CP at the start, 5 at most, one more every 20 s of the fight | `Command.lua` |
| 3. Opponent | Automatic only | The same functions, prices and checks. Three characters (aggressive, protective, patient) and off, easy, normal or hard, which only change reaction time and mistakes. It reads what the screen shows, never an order that is still being planned | `Command.lua` |
| 3. Camera | Fixed | Pan, pinch zoom, follow, reset. A close-up at ultimates and automatic slow motion each have a switch and start off | `Lens.lua` |
| 4. Series | One fight for a ticket | A switch on the Arena page: BO1 (default, unchanged), BO3 or BO5. Team and gear can be changed between two rounds, never during one | `Arena.lua`, `Series.lua`, `Battle.lua`, `Bots.lua` |

How a series keeps both sides honest:

- One ticket at the start. The ladder, points, reward card, log and task move once, after the last round. Giving up counts as one lost series.
- The fighters of a round are stored as plain numbers when it starts. If the app closes, that same round is fought again, even if the team was edited in between. No item is copied or moved.
- The opponent that lost a round changes its team, using only what it saw in that round. Its card keeps showing the team the player has already met.
- `Arena3.lua` still prepares its three rounds at once and is untouched.

## Evidence (Linux simulator)

| Check | Result |
| --- | --- |
| Original clock, 10 seeds in 6 frame-rate and speed conditions | The 50 runs that were not 30 FPS at 1x all took another course, 3 with another winner |
| Fixed step, the same 60 runs | 60 of 60 identical for each seed |
| `pace`, `orders`, `tactics`, `series`, `phone_arena` (new) | PASS |
| Full suite on this branch | 131 cases (126 old, 5 new): 129 passed at once, `bots` and `hero_effects` failed, see below |
| Walks over the strict interface | 8 of 8 |
| `save.lua` | PASS, 57,638 checks |
| Automatic play, win rate with the opponent's commander off / normal / hard | 5, 5 and 4 of 20 at strength 0.12; 1 of 20 each at 0.18; 1 of 10 each at 0.3; none of 10 at the real strength |

`phone_arena` runs the Arena page, the panels and the result windows on the strict interface, where anything the phone does not have is an error. It found two mistakes in the series buttons before they were committed.

### Failures, by name

- **`tough`** and **`bots`** are not reliable, and were not before this work. Repeated side by side: `tough` failed 2 of 3 on the base and 1 of 3 here; `bots` failed 5 of 6 on the base and 4 of 6 here, always on a random spread of 1 to 2%. Neither test nor its limits were changed.
- **`hero_effects`** failed once: it reads the first 8 seconds of a fight, and at 0.75x that is only 6 seconds of battle. The test now asks for 1x. No assertion was changed. PASS, 21 of 21.

### By environment

| Environment | Status |
| --- | --- |
| Simulator | PASS, except the two unreliable cases above |
| Independent QA | NOT RUN |
| Android phone | NOT RUN |

## Limits

- The simulator walks heroes in a straight line and has no real animation, fingers or camera picture. Steering round others, touch accuracy, pinch and the signs over heroes need the phone. If the panel meets something the phone lacks, it switches itself off after four errors and writes `arena panel failed` to the log; the fight goes on.
- An ultimate's own animation runs on the game's clock and may not match a fractional speed or a pause exactly.
- Watches here only raise stats, so the panel has no "watch active" sign to show.
- Opponents are still measured against the player's team of that round, as everywhere in the mod. Between two rounds the choice of heroes, factions and skills matters more than raw power.
- A round fought again after the app was closed has the same fighters but may take another course.
- At the owner's real opponent strength, automatic play loses almost always, as before.

## Phone test, about five minutes

1. Arena, one fight. Watch at 0.75x, press the speed button, then "Jeda" and "Lanjut".
2. Tap your healer: is its attacker named? Tap a rival, then drag from your tank to walk it.
3. Press "CP", then "Fokus" and a rival. Pinch, pan, then "Reset kamera".
4. Press Skip, then start any campaign fight: speed and camera must be normal.
5. On the Arena page set "Seri: BO3". After round one change a watch, press "Lanjut ronde 2", close the app in the middle, open it and press "Kembali ke ronde 2". One ticket and one reward in total.

## Rollback

"Tempo Arena: mati" turns the whole fight layer off, BO1 turns the series off. In the source, each part is its own commit. Saves stay readable by Build 17: only `pace` and fields of `arena` were added.
