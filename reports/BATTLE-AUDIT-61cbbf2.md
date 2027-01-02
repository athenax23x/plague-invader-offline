# Five fixes, and a one-round audit of everything that counts in a fight

Source tip: `fix/behemoth-effects` `61cbbf2169fa840a3c11a08b8bbf107e75d83fc4` (tree `8f223dc8b22e5278584283cb0c8ec58e1ec642e7`), five commits on top of `feat/all-choices` `bb8529b`: the four below and one that changes only `test/phone.lua`. No pull request, nothing merged, no APK made yet.

## Fixes (asked for by the owner)

| Branch | Commit | Before | After |
| --- | --- | --- | --- |
| `fix/weekly-reset` | `e02dea4` | Weekly missions restarted in the middle of the week around the New Year | One week from Monday to Sunday. Old saves restart their weekly missions once |
| `fix/gear-over-100` | `d9793a6` | More than 100 pieces of gear at once: the rest was lost | All arrive |
| `fix/heroes-over-limit` | `a97afda` | Heroes above the hero limit were lost | Rewards come on top of the limit; a hero box says that the bag is full and stays |
| `fix/behemoth-effects` | `76d8ed4` | In normal fights about three of six choices landed (Godzilla); passives of every Behemoth did nothing | One cast carries all options (landed in 36 of 36 fights); passives of star 100 and 1000 and the auras work, for the player only |

Each has a test that fails on the old code.

## Audit

Asked for by the owner: heroes, gear, skills, awakening, skill choice, watch skills, collectibles, upgrades and cores, borders, titles, faction boost, and other things for battles. No code was changed. One round, Linux simulator on the client's own battle engine.

| Area | Result |
| --- | --- |
| Heroes | 73 heroes in fights with top potential, two watches, a toy and an armour set |
| Awakening | 33 of 33 heroes that can awaken have both paths, Light and Dark, and both came out in the fight |
| Skill choice (potential) | 33 of 33 came out |
| Watch skills | 54 of the 58 skills that are cast were worn and all came out; the other four (`4012`, `4013`, `4493`, `4553`) are another strength of a kind that did. `4933` (revive, 30%) shows only when the hero dies |
| Toys | 68 of the 73 toy skills worn were seen directly. The other five strike when the fight starts, which the counter does not see; one was traced and hit its two targets |
| Collectibles | Stats, faction skills and the percent bonuses count; the Behemoth part of one does not (finding 4) |
| Borders, titles, portraits | 56 of 56 borders, 31 of 31 titles and 16 sampled portraits open with their item, grow to the last level and can be worn; stats equal what the client works out, for heroes and the vehicle |
| Items | All 2,790 item kinds granted once. Nothing useful is lost: four "Divine" armour items point at a piece the game's table does not have, eight server event bonuses are left out on purpose |
| Upgrades, cores, faction boost | Covered by the full suite of this tip; not run again |

### Findings, waiting for the owner

1. **PvP bonuses never reach a fight.** Titles and potentials give "PvP damage" and "PvP protection". The engine has one field for this and expects the value that fits the kind of fight. `Battle.lua` (`SPECIAL`) always fills it from the PvE columns. With every border and title the hero owns 44% for PvP and 27% for PvE; the fight in the arena used 27%.
2. **Hero Bonds count only their last level.** The table gives each level as a step (2% + 1% + 2%), `bondSkill` in `Misc.lua` puts only the last one into the fight. A full damage bond gives 2% instead of 5% (its text even says 10%).
3. **Five of 21 Hero Bonds do nothing, or half, in a fight.** "Ignores DEF" (three bonds, 20%) and "Ultimate DMG" (6%) are dropped by `statsOf`/`strengthen`; of "Healing and shield" (2%) only healing counts.
4. **Fairy Lamp** raises the Behemoth's own stats by 0.5% to 2% in its text only.

### Not a fault

- Three passives have no effect rows in the game's table (`10011032`, `20006041`, `30009041`).
- The coin bonuses of some collectibles change nothing because coins are unlimited.

## Verification

Linux simulator only; each check run once.

- Full suite on `76d8ed4`: 126 cases, 124 passed, 2 failed.
  - `bots`: the known check that does not allow for the small spread between opponents.
  - `tough`: the test team falls before the opponent's Behemoth arrives. Fails the same on the old code. In a longer fight the opponent's Behemoth does arrive.
- `save.lua`: 57,638 of 57,638.
- Walks of the strict interface: 8/8. The first run of "full account, menu" ran out of its ten minutes: the test handed out 30 of every hero, and since the fix all 6,330 stay. The test now gives 3 of each; its three walks passed again in 21 to 146 seconds.
- Android and independent QA: NOT RUN.
