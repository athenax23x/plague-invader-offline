# Line-ups in fights between heroes

**Source:** `fix/phone-build10` (`8ca4c74`, tree `93301c11`), on top of `e728e1a`. Claude Code Cloud. No Build 11 made.

## Owner request

In fights between heroes a proper team has to matter: roles and factions, next to total Value and equipment. Owner's decisions: faction bonus with the game's own numbers, in all fights; 5% for a missing role; report before Build 11.

## Rules

- A complete team has at least one tank (Armed), one healer (Support) and two damage dealers. Each missing part takes 5% HP and ATK from that side. Fights between heroes only.
- Faction bonus from the game's table: two of one faction +3%, three +8%, four +15%, five +20% (five Awakeners +25%), two pairs +6%, three and two +11%. The formation screen showed it, but the offline server never applied it in a fight. It now reaches the player's heroes in every fight and the opponents' heroes in fights between heroes.
- Teams the player cannot choose (hero photo challenge) are unchanged.
- A tip at the start of a fight between heroes says what both sides brought, one per round, in Indonesian.

## Computer teams (Value unchanged)

| Level | Steps below | Roles | Factions |
| --- | --- | --- | --- |
| Expert | 0 | complete | five of one (the sixth faction: four plus one) |
| Hard | 1 | complete | three and two |
| Medium | 2 and 3 | tank or healer missing | mixed |
| Easy | 4 and 5 | by chance | by chance |

## Effect the owner should know

The Value shown for an opponent does not include its line-up. Against an Expert of equal Value: a team of five of one faction is level, three and two fights about 8% behind, no two of a faction about 20% behind, and each missing role adds to that. The limit of +1,000,000 for the hardest opponent therefore holds for the Value shown, not for the strength in the fight.

## Checks (Linux simulator)

| Check | Result |
| --- | --- |
| `test/run_all.sh` | PASS 106/106 on `8ca4c74` |
| Phone walks | PASS 8/8 |
| `test/save.lua` | PASS 57,638/57,638 |
| `test/lineup.lua` (new) | PASS 19 checks: a complete team beats a badly made one with 3% more value, a badly made team loses to an Expert with 3% less value, and fights against monsters have no role rule |
| Android device | NOT RUN |
| Independent QA | NOT RUN |

Limits: who wins is checked through the skip result. A fight that is played out was only checked to run without errors; the test reads no final result from it.

Changed tests: `bots.lua` checks the new way teams are built; `bots.lua` and `arena3.lua` count the line-up in the strength they compare; `premium.lua` allows two points of rounding, because the faction bonus is applied after the perk.
