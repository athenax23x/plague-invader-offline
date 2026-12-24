# Skipped fights, shown opponents and opponent ranks

**Source:** `fix/arena-rivals` (`e332afa`, tree `81d64b01`), one commit on `3d51e19`. Claude Code Cloud. Build 12 made from it (below).

## Owner requests (phone run of Build 11)

1. The Titan Core is fine now.
2. The opponent's heroes shown in the arena are not the ones that fight.
3. Opponents should field SSS heroes only, or SSS with one or two SSS+, in the Arena too.
4. Skipping a fight sometimes loses it, while playing it out wins.

## Causes and fixes

**Shown team.** Arena opponents have negative numbers. The formation screen and the opponent's card then read one of the game's fixed monster teams, while the fight used the generated team. Both now ask the server for the generated team, at the power the list shows (`Arena.lua` `api.robotCard`, `ClientFixes.lua` `rivals`).

**Ranks.** The opponent pool took every official hero, S and SS included. It now takes rank SSS and SSS+ only. SSS+ per team: at most 2 at the two top levels, 1 at the next two, none at the two lowest. The sixth faction has three SSS heroes, so its top team is now three of it and two of the fourth (`Bots.lua`).

**Skip.** The button decided by the square root of life times attack. Skills, awakenings and the order of events are not in that number. Measured on the client's engine, one five-faction SSS+ team against 24 generated teams per row:

| Opponent strength (share) | Skip estimate wins | Played wins |
| --- | --- | --- |
| 0.7 | 24 | 24 |
| 0.8 | 20 | 24 |
| 0.9 | 9 | 22 |
| 1.0 | 0 | 18 |
| 1.2 | 0 | 16 |

Now a skip ends at once only where the estimate gives the player every round. Otherwise the fight runs itself at 4x with auto on and its real result counts (`Boot.lua`, `api.skipUnsure`). The same 24 fights at share 1.0 gave 18 wins with 1/30 s steps and 18 with 4/30 s steps.

## Effect the owner should know

- Skip against a close or stronger opponent is no longer instant. A tip says so; in the simulator such an Arena fight took 11 to 16 seconds.
- Pressing skip again during such a fight changes nothing.
- Arena lists, screens and cards now agree. The opponent's strength in the fight is still fitted to the player's team, as before.

## Not done

- The Hero Photo event keeps its own themed teams.
- The phone log shows one script error from the Titan Core screen: after it is closed it still handles bag changes (`CarrierNuclearData`, `RewardBoxList` is nil). It does not stop the game.
- Skills of type 100 from sources other than watches are still not applied.

## Checks (Linux simulator)

| Check | Result |
| --- | --- |
| `test/run_all.sh` | PASS 109/109 |
| Phone walks | PASS 8/8 |
| `test/save.lua` | PASS 57,638/57,638 |
| `test/rivals.lua`, `test/skip.lua` (new) | PASS; on the previous code 6 and 2 checks fail |
| `test/bots.lua` | PASS with new rank checks |
| Rushed skip in Pinnacle, 3v3 and Championship fights | PASS in a one-off run with the estimate forced to unsure |
| Android device | NOT RUN |
| Independent QA | NOT RUN |

The step-limit check at the end of `test/skip.lua` was added after the suite run and run on its own; no mod code changed after the run.

## Build 12

Made from a clean copy of `e332afa` with `tools/build_apk.sh`, on the owner's word. Unsigned; the owner signs it.

| File | Bytes | SHA-256 |
| --- | --- | --- |
| `com.anotherworld.android.apk` | 28,427,923 | `e6fb01249517412b8147d1e6614dc620e67b763ef80e14f4e4314243c78e609f` |

- The arm64 split and the asset pack manifest are byte-identical to Build 11's, so only this file is new.
- All 49 mod files in the APK equal the files the build used; the 48 tracked ones equal `e332afa`.
- Against Build 11, only `Arena.lua`, `Battle.lua`, `Boot.lua`, `Bots.lua` and `ClientFixes.lua` differ. The game's 8,695 classes are the same by name and content.
- Phone: the first install through SAI was refused with `INSTALL_FAILED_VERIFICATION_FAILURE`; the owner reports it solved. The fixes themselves are not yet reported on.
