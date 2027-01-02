# Black pages of Build 8, `37f2d30`

23 December 2026 · Claude Code Cloud · source `origin/fix/phone-build8` `37f2d30a14a7d8194dddaaf2518bdcb561faef09`, tree `b4c1a57878a326cad16432f018ddcca957b07358`, one commit on `9bd924c` · same game versions as [Build 8](IDLE-PORT-9bd924c.md)

[Checkpoint register](CHECKPOINTS.md) · [Handoff](../HANDOFF.md)

## First phone run of Build 8

The new asset pack loads, the game starts and the old save is there. Vehicle, Heroes and Warpath opened. The map and city pages stayed black, and pages were left behind fights. Evidence: five screenshots and one phone log from the owner, kept out of Git.

## Cause

`MainMap.lua` read `self.cityEventTurn` before it was set. On the phone the page is a C# object, and reading a field it does not have is an error, not nil. The page stopped while it was made, the main menu with it. The simulator answered every unknown field, so 97 of 97 cases passed.

## Changes

| Area | Before | After |
| --- | --- | --- |
| Map and city pages | black | open |
| Pop-ups | one that fails holds back all after it | logged and skipped |
| Reward of a map event after a lost fight | error, stays on the screen | closes and opens again |
| Account button in the profile | leaves the game and calls itself without end | says there is one account |
| Language choice | leaves the game | asks to start the game again |
| Monthly fund, 10,000 Draw Gift Box, line-up picture, achievement reward | script error or old list | works |
| Diamond shop | empty tab for the factory packs | tab gone, the packs keep their own window |
| Game Machine on Warpath | "Coming soon" | opens the Game Machine |
| Titan Core | free time number hidden | field widened |
| Rules of a shop and of recruiting | window missing in the package | uses the common window |
| Behemoths (owner request) | last tab of the city shop, behind materials | first extra tab, the three on top: 500001 Godzilla, 500002 Rampaging Ape, 500003 Immortal Flower |

## New tests

`test/phone_ui.lua` builds windows from the game's own interface packages and fails on every field that does not exist. `phone.lua` presses every button for a new, a middle and a finished account, returns to tabs that still have buttons, and fails on any message not explained in `phone_known.txt`.

| Check | Environment | Result |
| --- | --- | --- |
| `run_all.sh` | Linux simulator | PASS, 99/99 |
| `run_all.sh … phone`, about 11,700 presses | Linux simulator | PASS, 8/8 |
| The older cases on the strict interface | Linux simulator | 97/99; `timers` and `premium_phase2` depend on the mocks |
| `phone_pages.lua` on Build 8 code | Linux simulator | FAIL as expected |
| `save.lua` | Linux simulator | PASS, 57,638/57,638 |
| `adv_b7`, Windows, Android, independent QA | | NOT RUN |

## Limits

There is no Android device or emulator in the cloud session. Pictures, 3D models, effects and the place of a button can only be judged on the phone. Windows of online features and of events that do not run were not opened.

## Next action

Owner signs and installs Build 9, then reports pictures, 3D models, effects, button places, the Titan Core number, the World Boss marker and one campaign fight.

## Build 9

Made on 23 December 2026 at the owner's request from a clean checkout of `37f2d30`, with fresh copies of the inputs. The input archives and the original APK pair matched their recorded SHA-256 values. Unsigned; the owner signs.

| File | Bytes | SHA-256 | Against Build 8 |
| --- | ---: | --- | --- |
| `com.anotherworld.android.apk` | 28,417,006 | `d53182ce99fb22c65815cef0f05679b414db76fb5327f4e443588493dc54cd43` | new, the only file delivered |
| `config.arm64_v8a.apk` | 117,343,559 | `e92616ab76767a8352c223e572b5554cff6f8bade628d7859e5d7758c9e67271` | identical |
| `AndroidManifest.xml` of the pack | 1,632 | `fb9385ba7081872c08e147148b52b0587d628efcc8c6bb5c7600897ea6665871` | identical |

The new APK must carry the same key as the installed Build 8 and is installed with the two files signed for Build 8, without uninstalling. Do not go back to Build 7.

On the build machine the suite passed 99/99, the strict walks 8/8 and `save.lua` 57,638/57,638. The mod files in the APK are identical to the source. The build used JDK 21 and dalvik-dx 9.0.0_r3. Android, Windows, `adv_b7` and independent QA: NOT RUN.
