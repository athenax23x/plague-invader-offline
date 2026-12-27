# Both awakening paths shown, all Behemoth skills used

Source tip: `feat/all-choices` `bb8529b0a6a3a5f89f856f58cbcf0d6f2486df43` (tree `07316533df374e2fc256a86fb06493be2d5355c1`), one commit on top of `feat/role-gear` `a36b458` (Build 16). No APK made from it yet.

## What the owner asked for and what changed

| Report | Cause | Change |
| --- | --- | --- |
| Build 16 on the phone: the awaken window still shows one path | Heroes already fight with both, but the client's window lights only the chosen path | The window lights Light and Dark. The switch button stays; the choice sets the aura and the power shown. |
| Can a Behemoth use more than one of the skills it lets you choose from? | The mod sent only the chosen one, and the engine always takes the first ultimate it has | The player's Behemoth uses all three entrances one after another and its three ultimates in turn, the chosen one first. The entrance choice opens at star 200, the ultimate at star 600. Its window marks all three as in use. An opponent's Behemoth keeps to one of each. |

A Behemoth's power number does not change.

## Verification

Linux simulator only; the suite was run once, as the owner asked.

- `test/all_choices.lua` (new, on the client's battle engine, all three Behemoths): 16/16; 7 of 16 fail on `a36b458`.
- Full suite: 126 cases, 124 passed, 2 failed.
  - `bots`: the known check that does not allow for the small spread between opponents (see [HERO-EFFECTS-a36b458.md](HERO-EFFECTS-a36b458.md)).
  - `tough`: the opponent depends on the time of the run, and some fights end before the opponent's Behemoth arrives. Six pairs of runs side by side on `a36b458` and `bb8529b` gave the same result pair by pair (4 pass, 2 fail).
- Walks of the strict interface: 8/8.
- Android and independent QA: NOT RUN.

## Phone run of Build 16

Two logs. The mod started and no fight stopped. One client error, `UI/Arena/ComArena:399: field or property Refresh does not exist`: the game's own arena page calls a function it does not have. It comes after a result and nothing else was seen to follow from it. Not changed.

## Review after the change (26 December 2026)

No code was changed. "Uses all three" holds in the long test fight, not in a normal one. Linux simulator, one developed team against 14 opponents of the hardest level per Behemoth, normal energy; Android NOT RUN.

| Behemoth | Entrances per fight | Ultimates per fight | First ultimate, old → new | Skills of the six that landed |
| --- | --- | --- | --- | --- |
| 2001 Godzilla | 1.1 | 0.9 | 23 s → 23 s | 3.1 |
| 2002 Rampaging Ape | 3.0 | 1.1 | 25 s → 33 s | 4.1 |
| 2003 Immortal Flower | 3.0 | 1.1 | 21 s → 26 s, none in two of 14 | 5.7 |

1. **The skills come one after the other, and the fight does not last long enough.** Godzilla's energy is full after about ten seconds, the ultimate goes before the remaining entrances, and it dies at about 20 seconds. Putting the entrances first took every ultimate away (0 of 14). Joining the effects of the three into one cast landed six of six for 2001 and 2002 in the 7 fights each that finished; the other half of that trial ran into its time limit.
2. **The passive skills of a Behemoth do nothing in a fight (older than this change).** The request to the engine has an empty team skill list, damage bonus and reduction of 0 at star 1000, and a wait of 5000 ms although star 100 says it comes at once. `skills()` drops the aura from star 100 on, because it shares kind 0 with another passive; `addSkillStats` and `addTeamSkills` in `Battle.lua` take heroes only.
3. **`test/all_choices.lua` cannot see the first point.** It gives everybody 200 times the life and the enemy an attack of 1. Its energy helper never finds the Behemoth, which is not in `GetBattleUnits`.
4. The `_skillTags` line in `Boot.lua:522` has no effect: 9 checks and the number of taps were the same without it. Tapping the button works.
5. The rule for the chosen skill stands twice in `Behemoth.lua:88–103`.

**Waiting:** the owner's word on fixing points 1 and 2 before Build 17.
