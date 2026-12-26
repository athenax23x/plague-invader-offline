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
