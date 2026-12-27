# Report · Tactical Arena

This replaces the report of the earlier Hybrid Tactical Combat work (Build 18), whose panel, command points, camera and orders are gone.

- **Base:** `f30bf481febcbd66d0364474e38ae289e7f0018b` (Build 18, `fix/behemoth-collectible`). `main` was not used.
- **Input:** the merged client in a private work folder, the same one as for Build 18. Nothing from it is in Git.
- **Instructions:** `docs/hybrid-combat` at `999c0ba`, all five files.
- **Scope:** ordinary Arena only. Pinnacle, 3v3, Championship, Polar March and all PvE modes run as before. No hero, faction, opponent or skill value was changed.
- **Way back:** "Mode: asli" on the Arena page gives the game's own fight. Every part is its own commit. Saves of Build 18 open and stay readable by it.

## What the audit found in the engine

| Question | Finding | Consequence |
| --- | --- | --- |
| Why do heroes pile up? | One behaviour for everybody: the nearest enemy, straight at it, until in range. Nothing reserves a place | A role chooses the enemy, places are reserved, the walk goes round others (`Brain.lua`) |
| Can movement and targets be replaced without breaking skills? | Yes. The walk, the search and the target are separate steps of the hero's state machine. Range, casting, damage and control effects are others and stay the game's | No skill was rewritten |
| Can the player place heroes? | The fight can be held before its first step, and a start position is only a number | 5 by 3 places a side, 30 s, "Siap" (`Prepare.lua`) |
| Can an ultimate be aimed at the ground? | **No.** Skills of this engine take a unit as target; an area is always centred on one | An ultimate is dragged onto a rival. Aiming at the floor is not offered and not imitated |
| Can an order beat a taunt? | It could, but that would remove a skill's effect | The taunt goes first, the order waits, the game says so |
| Is a fight repeatable? | At a fixed step yes, at every speed and frame rate (kept from Build 18) | |

**Missing faction badge.** The tile shows its icon only when the faction bonus lists attributes. The bonus of Reconstructors is made of skills 3041 to 3045 and lists none, so four or five of them showed an empty tile. The bonus itself worked. It is an omission of the original client, the same in Builds 17 and 18. `ClientFixes.lua` `factionTile` · `test/fetter_badge.lua` · 12 of 12.

## What the player gets

| Part | Build 18 | Now | Files |
| --- | --- | --- | --- |
| Before the fight | Nothing | 30 s, "Siap" ends it. Drag, swap, or tap and tap. A line shows whom the hero goes for first. The places are kept for the next fight and with a round of a series | `Prepare.lua` |
| Unattended fight | Everyone at the nearest enemy | Tanks guard the back row, assassins go round to it, shooters and healers keep their distance, mages look for groups. Both sides alike | `Brain.lua` |
| Orders | Command points, "Fokus", "Serbu", a grid of buttons | Tap a hero, then tap a rival or a place, or drag. Free, one hero at a time, lasts until done or let go. A retreat ends a pursuit | `Hands.lua` `Field.lua` |
| Skills | Automatic or by hand | Both kept. By hand, drag the portrait onto a rival | `Hands.lua` |
| Speed | Six speeds, pause, slow motion | One native button: 0.5x, 0.75x (default), 1x, 1.5x, 2x | `Pace.lua` |
| Look | Own panel, log button on the field | Native buttons, tiles and arrows only. No panel, no log button | `Field.lua` `Series.lua` |

## Skill records

From the client's tables and one recorded fight each. Range in steps, time in seconds of the fight.

| Hero | Skill | Range | Start / cooldown | What it did |
| --- | --- | --- | --- | --- |
| Diver 40002 | 40002000, 40002132 normal | 1 | 1.3 | One enemy |
| | 40002042 "Sky Assault" | 20 | once, at the start | Lands on an enemy chosen by the skill itself (rule 104), at 2.2 s, 1.8 steps moved |
| | 40002022 "Universal Throw" | 5.4 | 2 / 7 | |
| | 40002012 "Spear Shatter", ultimate | 1 | 1000 energy | |
| Shooter 10018 | 10018000 normal | 9 | 1.3 | One enemy |
| | 10018022 "Strategic Mark" | 9 | 7 / 8 | |
| | 10018012 "Mechanical Storm", ultimate | 9 | 1000 energy | |
| | 10018032, 10018042 | | passive | Drones and supplies |
| Healer 30018 | 30018000, 30018032 "Life Laser" | 3.9 | 1.4 | Hits one enemy and heals allies, vehicle and drones included |
| | 30018022 "Rejuvenation Breeze" | 3.9 | 5 / 10 | Rule 1013, reached five enemies |
| | 30018012 "Revival Mark", ultimate | 20 | 1000 energy | Own side |

## Trials

Eight seeds each, four team shapes, simulated at 30 steps a second and 1x. Times are seconds of the fight; at the default 0.75x they last a third longer on the clock. **These are fixtures, not the owner's fights:** the opponent has 0.3 of the player's power, damage to the player's side is cut to 0.35 and the player's own is raised by 6 (first two rows) or 8 (the rest), so that both sides live long enough to compare.

| Trial | Without | With | Reading |
| --- | --- | --- | --- |
| Unattended | | Length 42.7 to 64.9 and one of 130.7 (many revivals), median 50.6. Overlap 0.04 to 0.18 of the heroes' time, Build 18 0.08 to 0.60. First shot 0.40, first melee blow 1.1 to 1.7 | Heroes pile up far less. The first blow is earlier than the 2 to 4 s the design hoped for |
| Places: sturdy in front, against the reverse | Reverse: median 42.1, first melee blow 1.8, 0 of 8 won | Good: median 52.5, first melee blow 1.3, 0 of 8 won | Places change who meets whom and when. **Not shown** to win a fight |
| Whole team on one rival at 4 s | 77% of its life in 6 s, 1 of 8 won | 105%, 2 of 8 won, it falls earlier in 5 of 8 | The order works. 61 blows went elsewhere: 58 under a taunt, 3 while the game had locked 30016 |
| A shooter or healer sent back when a melee rival reaches it | 28% of its life lost in 6 s, 1 of 8 won | 16%, 3 of 8 won. Less lost in 6 of 8, falls later in 4 and earlier in 3 | It goes and stays away. A small gain at most |

Numbers are medians. Eight fights a row show a direction, not a win rate.

**Without the fixture fights are short.** With damage as the game has it, the same eight teams last 15 to 33 s against 0.3 of their power, and 4 to 17 s (median 11) against the opponents the Arena really gives. They lose all of them. In `tough` the length is the same on the base, 2 to 15 s, and here, 2 to 19 s. These teams wear no gear, so the owner's fights will differ, but a fight of 5 s leaves little room for orders. The strength of the opponents was not changed, because that is the owner's decision.

**Skills and effects.** In eight fights with the mode on and eight with it off, every cast of a hero, vehicle or helper started the game's own animation and effect sequence (`PerformanceMgr:PlayFull`), and damage numbers and hit effects were handed to the screen as before. In 14 fights, 7 of them with orders, the new thought never ended a skill before its animation was over.

## Bugs found and fixed on the way

- **A fight could stand still until the time ran out.** 30016 locks on its enemy while it is hidden, and the new thought skipped locked heroes. When that enemy moved on, the hero stood in its walk where nobody could see it. Found by `awaken_paths` (5 of 5 runs), which passes on the base. Now a locked hero keeps its enemy and follows it. `test/tactical.lua` covers it: 4 of 16 seeds failed before, none after. In 33 more fights with every hero that has two awakening paths, all ended and the longest time without any damage was 2.3 s (base, 14 of those fights: 6.5 s).
- The middle back place stood behind the vehicle and the outer columns on the rubble. Found by drawing the Arena's own map (1000). The places moved.

## Power, heroes, equipment and items

The owner asked for a full round on these before the build. Two new tests go through the game's tables and stay in the suite.

| What | Result |
| --- | --- |
| 69 heroes in 897 states of level and star | Health, attack, defence and power equal what the game works out for its detail page. Every step up makes stronger |
| 64 plain and 264 set armour pieces with every set star, 8 watches, 778 toy stars, 480 on the hero the toy is made for | The same, and taking it off gives back exactly the old power |
| 12 seeds of 150 random actions: level, star, potential, gear on and off, refining, toys, resonance, faction, team, vehicle | All heroes, the vehicle and the top bar right after each of 1,800 actions |
| Closed and opened again | All 69 heroes as strong as before |
| Into a fight | The five heroes enter with at least the stats on their page |
| 963 usable items | Each gives something, and it arrives in the bag, the equipment, the cores, the collectibles or the Behemoths |

**Found and fixed:** after opening the game the power on the top bar was about 11% too low until something changed. It left out what the vehicle gets from the team. Only the number was wrong, not the strength in fights. Builds 17 and 18 have it too. `Server.lua` `toldPower` · `test/power_actions.lua`, which failed on 4 of 4 seeds before and passes 12 of 12.

## Checks (Linux simulator)

| Check | Result |
| --- | --- |
| Full suite, 133 cases | 130 passed at once. `expedition` failed because the fix of the power on the top bar forgot a new best strength; `power_actions` because the test left out a step of the page. Both corrected and re-run with the other power tests: PASS. `bots` failed, see Limits |
| `tough` | Unreliable, on the base too: 6 of 16 runs failed there, 7 of 16 here, by fights over before a Behemoth can come. PASS in the last full suite |
| `tactical` | 57 of 57. Over 291 seeds before its last checks were added, 288 were clean; the 3 others were waits in the test that were too short, longer now. 16 of 16 seeds clean since |
| `phone_arena`, strict interface | 100 of 100 |
| Walks that press every button, strict interface, on the final code | 8 of 8, 0 failed |
| `LogButton.java` | Compiles for Android 5 and up. Its behaviour needs the phone |

| Environment | Status |
| --- | --- |
| Simulator | PASS, except `bots` |
| Integrated client with picture | BLOCKED: no Unity runtime here. The preview pictures were drawn from the game's own map, models and recorded fights, not by the game |
| Independent QA | NOT RUN |
| Android phone | NOT RUN |

**Build 19** was made from `2f1d42b` after the owner's go-ahead. The mod inside equals the source, 57 files. Against Build 18 only the mod, `classes3.dex` (the LOG button) and the order of the same 8,695 classes in `classes.dex` differ; the arm64 file and the pack manifest are the same. Unsigned. SHA-256 `f79107cd42418d0a76a36e76390ba465d421f3a1ca675114af1c2b46205eb2ba`.

## Limits

- The simulator has no real animation, fingers or camera picture. Whether a tap hits the right hero, whether tiles and arrows are clear on a small screen, and whether feet slide in the walk needs the phone.
- Aiming an ultimate at the floor is not possible, see above.
- If the new thought meets something it cannot handle, it switches itself off for that fight, writes `arena brain failed` to the log, and the game's own behaviour goes on. This happened in none of the trials.
- `bots` is not reliable and was not before: the strength of computer opponents lies 1 to 3 percent outside its limits now and then (3 of 5 runs on the base). It says nothing about the player's own power. Not changed.

## Phone test in Indonesian, about five minutes

1. Buka Arena biasa, lawan siapa aja. Sebelum fight ada 30 detik persiapan. Geser tank ke depan dan healer ke belakang, terus pencet "Siap".
2. Fight pertama: jangan sentuh apa-apa. Hero numpuk gak? Kelihatan siapa mukul siapa?
3. Fight kedua: pencet satu hero, terus pencet musuh. Dia pindah target dan mukul yang itu? Terus geser dia ke belakang. Dia beneran mundur dan gak balik sendiri?
4. Matiin auto skill. Pas energi penuh, geser foto hero ke musuh. Ultimate-nya kena musuh itu?
5. Pakai empat Reconstructor. Ikon faksinya muncul? Tombol LOG hilang selama fight dan balik lagi setelahnya?
6. Tutup game, buka lagi, liat power di bar atas. Naikin level satu hero: naiknya wajar, gak loncat jauh?
7. Main satu stage campaign. Harus sama persis kayak biasa.
8. Kalau ada yang aneh: di halaman Arena pencet "Mode: taktis" sampai jadi "Mode: asli", terus kirim log.

## Handoff

**Tactical Arena** · Claude Code · `f30bf48` → the head of this branch · merged client of Build 18 · everyone at the nearest enemy, a button grid, an empty Reconstructor tile → preparation, roles, orders on the floor, a filled tile · evidence above · ruled out: buffs of the faction missing, orders lost by the product, the mod prolonging the time 20014 is hidden · next: the owner signs Build 19 and does the phone test; no merge before that.
