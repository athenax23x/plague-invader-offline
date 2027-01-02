# PvP (Arena) audit — `fix/phone-build10` at `8ca4c74`

23 December 2026 · Claude Code Cloud · audit only, no gameplay code changed. Asked for by the owner with a master prompt for offline Hero-vs-Hero play.

**Evidence level.** Client battle engine run headless on Linux with stand-in Unity objects (units walk in straight lines; no avoidance, rendering or animation). Synthetic profile. **Nothing was checked on a phone.** 24 seeded fights per case. Build 10 on the owner's side comes from `8a3d6ae` and does not contain `8ca4c74`.

## Match flow

Opponent list → card → attack (ticket) → mod builds a computer team and scales its HP/ATK/DEF to the player's team → faction bonus and -5% per missing role → client engine fights (in Arena, skills and vehicle are on forced auto for both sides; only skip is left to the player; units walk to the nearest enemy; slots 1-2 front, 3-5 back, 1.5 map units apart; 120 s limit, attacker loses on timeout) → result → rank swap, one reward card, settled once. Quick fight: only against lower places, always wins, rank unchanged (separate rule by design).

## Findings

| ID | Kind | Finding | Evidence |
| --- | --- | --- | --- |
| B1 | Bug | Skills of `skillType` 100 are never applied. 7 of the 28 top-quality watch effects (Super Attack, Life, Crit, Crit DMG, Vampirism, Bloodthirst, Affinity) do nothing. The engine has no handler for type 100 (`SkillsEnum.ESkillType`) and the mod does not add them as stats. | Affinity leaves `cureAddition` at 0 while type-3 Vitality sets `cureProCorrect` 0.2; HP/ATK identical with or without Attack+Life skills; swapping Attack+Life for lifesteal watches on carry or tank gave the same winner and duration on 24/24 seeds. 2-piece bonuses of armour sets 1-5 are also type 100 (config only, not run). |
| B2 | Bug | Shown numbers differ from the fight. List power uses `S.power`, card uses `S.heroPower`; card hero stats are scaled by power, battle units by sqrt(HP)·sqrt(ATK); line-up factors are not shown. | List 1,111,766 vs card 992,405; card hero HP 856,735 vs battle 1,904,115; listed strength 75% of the player, effective 60%. |
| L1 | Limitation | Computer teams follow the player's strength, so HP/ATK/DEF upgrades cancel out. | Ten watches: player HP +16%, ATK +18%; same opponent HP/ATK/DEF +19%. |
| L2 | Limitation | Skip only compares sqrt(HP)·sqrt(ATK). | Mirror, equal: skip says win, full fight 10/24. No-tank/no-healer mixed team vs complete team: skip win, full 0/24. Reverse with enemy 2.2% stronger: skip loss, full 24/24. |
| L3 | Limitation | Only 8 line-ups per difficulty tier (48 in all): `dice(gap*1000+number*10+team)` ignores the bot id. | 400 opponents per tier give 8 distinct line-ups. |
| L4 | Limitation | Unseeded `math.random`, variable timestep. | Same seed and frame rate: identical (3/3). Same seed at 30 vs 60 fps: winner changed in 12/24. |
| L5 | Design | The flat -5% per missing role (added in `8ca4c74`) does not match what the engine does and is a fixed multiplier the new principles ask to avoid. | Pure engine: healer replaced by a shooter 24/24; tank replaced by a raid hero 4/24; same-role hero swap 14/24; base 10/24. |
| O1 | Balance, check on device | Hero choice outweighs power. | Camp-1 complete team vs camp-5 complete team (heroes 50001-50005): 0/24 at equal strength, still 0/24 with the camp-5 team 35% weaker. |

Within mirrors power matters steeply: enemy 2.2% stronger 2/24, equal 10/24, 2.2% weaker 16/24. Position swaps (tank to back 13/24, healer to front 9/24) show no clear effect. Watch effects that do run (type 3) matter when moved: Immortality + Survival on the shooter 15/24, alive 54→76 s, damage 7.2M→10.9M; on the tank 13/24. A 10 vs 15 win difference is within noise for 24 fights; survival and damage are the clear effects.

Controlled duels use `opts.team` (no vehicle, Behemoth or line-up factors), level 150, star 9, top armour set, two quality-8 watches. Their "plain" watches are themselves type 100, so they add only the piece's own stats.

## Not verified

Phone behaviour of everything above. Effect of the real steering (`GetMoveDegree`) and animation events. CC diminishing returns (none seen in `GetControlTime`; not searched further). Type-100 skills from other sources (bond, treasure, awakening). Why some watch descriptions differ from the data (Super Attack says 18%, buff is 8%).

## Roadmap

1. Foundation: apply type-100 skills (B1); freeze an opponent's strength when offered and show the same numbers as the fight (L1, B2); prototype a skip that runs the real fight (L2).
2. Strategy and rematch: after-fight summary, locked rematch, revisit the -5% (L5).
3. Persistent opponents: own rosters and styles, adaptation from public information (L3).
4. Endgame modes (draft, BO3, tournament): postpone.

## Recommended first change (awaiting the owner's approval)

Apply type-100 skill buffs to battle units in `mod/lua/Offline/Battle.lua`, for both sides, after the opponent scaling (the `strengthen` helper covers most ids; add 2023 → `suckCritBloodValue`). Test: stats rise by the data values, a moved lifesteal watch changes HP restored, suite stays green. Side effect: PvE also gets the bonuses. Revert: one commit.

## Reproducing

`pvp-audit-8ca4c74/` holds the bench (`bench.lua`), the fight helpers (`lab.lua`) and the cases (`cases.lua`). Copy them into a copy of the source branch's `test/` folder, set up `PI_WORK` as for the other tests (see the suite runner), then run `luajit cases.lua mirror 24`. These scripts contain no game files.
