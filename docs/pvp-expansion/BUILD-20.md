# Report · Build 20 (source candidate)

- **Base:** `bba5160` (Build 19.3, not yet in an APK). `main` was not used.
- **Instructions:** `docs/pvp-expansion` at `6d71626`, all four files.
- **Input:** the same merged client as Build 19, in a private work folder. Nothing from it is in Git.
- **Scope:** adaptive AI and dynamic rivals of the ordinary Arena, as the roadmap lists them. Nothing of 21 or later. No APK, signing or merge: the owner asked for development only.

| Part | Code | Test |
| --- | --- | --- |
| Who the rivals are, their life while the player is away, what they remember | `Rivals.lua`, `Arena.lua` (`api.ladder`) | `rival_life.lua` |
| Their teams | `Bots.lua` (`own` in `lineup`) | `rival_life.lua`, `tough.lua` |
| Orders and a change of plan during a fight | `Commander.lua` | `commander.lua` |
| Profile, last fights, news, "Rematch" | `RivalPages.lua`, `Series.lua` | `rival_life.lua` |

## What the roadmap asks and what is there

| Asked | Built |
| --- | --- |
| 100 to 500 active rivals, less detail outside | The top 500 live on. Of the others up to 60 are remembered, if the player met them |
| Identity apart from rank, personality, activity | Name, one of six styles, playing hours, three home factions, favourite heroes and talent belong to the person, not to the place |
| Personal roster and equipment | Always the same favourite heroes first, own gear as before. The faction that beats the player still leads the team, because the owner asked for that in Build 13; the rest comes from the rival's own factions |
| History, career | Won, lost, streak, best place, days as number one, last five fights, a rival to settle a score with |
| Bounded catch-up | By the hour, 48 hours at most, 24 the first time. 0.04 s for 48 hours in the simulator |
| Individual progression, hybrid power band | Form and training move a rival's strength inside the band of the owner: from the player's own power to 2 million more. The top ten stay as before |
| Decision scoring, reaction, mistakes | Every half second the opponent scores what could be done, carries the best out after 0.8 to 1.5 seconds and errs in 4 to 18 of 100 decisions, by style |
| Adapting in a fight and between rounds | A plan that loses ground is replaced. In a BO3 or BO5 the plans that lost a round count less in the next |
| Public evidence only | It sees positions, targets and life. A test proves that it never reads the player's orders |
| Costs and cooldowns | Orders work under the player's rules: one hero at a time, no cost for either side. Ultimates stay with the game's own automatic, with its energy and cooldowns |
| Imitation, change, counters | Losers may take over the winner's plan or faction, or what beats it. A team that dives at the back row is met with more guarding |
| Rivalries, rematches, news, leaderboard history | See the pages below |
| Profiles without a scouting report | Style, hours, factions and results. No gear, no plan for the next fight |

Four plans: Kepung (all on the weak one), Terobos (at the back row), Jaga (protect the own back row), Sabar (pull hurt ones back). Six styles prefer them differently: Pemburu, Penyerbu, Penjaga, Penyabar, Peniru, Ahli Strategi.

**Left out on purpose:** a rival never takes the player's place while the player is away. Only the player's own fights move the player. The opponent does not choose its places on the floor by a plan. The other modes (3v3, Pinnacle, Polar March, Championship) keep their opponents of Build 19.3.

## Native controls

| Control | Item of the game | Place and why |
| --- | --- | --- |
| "Kabar (n)" | The button family of the Arena page, as "Seri" and "Lanjut ronde" | In the place of "Lanjut ronde" while no series is going, so nothing overlaps |
| News and profile | `NoticeMain`, the game's notice window with its list on the left | Built for titled pages of text. The game's own notices work as before |
| "Profil", "Riwayat" | The two buttons of the game's player card, `ChatPlayerInfo`, with pictures of the game | The card opens by tapping an opponent in the list, as before. Chat and duel have no use for an opponent there |
| Last fights | `WndBattleLog`, the game's battle report | The same rows as the player's own report |
| "Rematch" | The text of "Challenge" in the opponent list | Tells who asked for it |

No new window, picture or permanent button.

## Checks

| Check | Result |
| --- | --- |
| `rival_life.lua` and `commander.lua`, new | 45 of 45 and 15 of 15. `commander` also over 24 start seeds |
| Whole simulator suite | 141 of 143 cases PASS. `tactical` and `tough` FAIL, see below; `tactical` passes now, 57 of 57 on four seeds |
| Cases of the Arena again after the last change | PASS, 12 of 12 |
| Walks over the strict interface | PASS, 8 of 8 |

- **The last change** came after the suite: a rival on a bad day could drop below the step of the opponent list it stands for, so the hardest of six was no longer hard enough (`tough`). Form and training now stay inside that step. The Arena cases were run again, the rest was not.
- **`tactical`** gives the opponent's heroes orders itself, and the new commander gave them others. The test switches the commander off.
- **`tough` and `bots` depend on their dice**, as before. Over the same 40 seeds `bots` fails in 22 on Build 19.3 and in 22 now. `tough` fails in 12 and in 16, with the same two checks: the fight does not end when one side is down (12 and 16), the opponent's Behemoth does not come (11 and 9). No clear effect of this build.
- **`sight`** needs one fight in which a hero leaves the picture. With the new teams that is seed 9 and not 18; 6 of 57 seeds have one.
- **Balance of the orders:** 32 whole fights at 1.15 of the player's strength, the same with and without the opponent's orders. The player's team had 0.04 more of its life left than the other with orders and 0.07 without, with a standard error of 0.08. The orders do not weaken the opponent; whether they make it stronger is not proven.
- **Going back:** a save of this build was read, used and written again by the sources of 19.2 and 19.3, and read here again. They ignore `S.rivals`, which survives them.
- **Android: NOT RUN.** None of 19.1, 19.2, 19.3 and 20 has been on a phone.

## Known limits

- The simulator does not draw. Text length in the notice window and on the card, and the pictures of the two buttons, need a look on the phone.
- A fight ended by "Skip" teaches the rival only who won.
- The save grows by about 60 KB.
- Style and plans are proposals. They are in one table at the top of `Rivals.lua` and in `ideas` in `Commander.lua`.
- Rivals of the first 500 places have new teams compared to 19.3, once. After that they stay.

## Rollback

Revert the commit. `S.rivals` is a new field that older builds ignore, and the ladder stays valid for them. To switch off only the orders, take `"Commander"` out of the list in `Boot.lua`: `Arena.lua` works without it.
