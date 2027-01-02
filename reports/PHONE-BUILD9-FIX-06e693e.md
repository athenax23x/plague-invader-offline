# Findings of Build 9, `06e693e` and `8a3d6ae`

23 December 2026 · Claude Code Cloud · source `origin/fix/phone-build9` `06e693e985124c02149363861f51186225371540`, tree `044c3c183ec646e4bcad2e6a5f572703cf17fea8`, one commit on `37f2d30`

[Checkpoint register](CHECKPOINTS.md) · [Handoff](../HANDOFF.md)

The owner ran Build 9 and called it good overall. Evidence: three screenshots and two phone logs, kept out of Git.

## Changes

| Area | Before | After |
| --- | --- | --- |
| Top-up offers | all on sale | gone if the shops sell all their goods; paid ones run on until collected |
| Mecha Warehouse (vehicle page button) and Vehicle Evolution (main map icon) | hidden by the client of Idle Survivors | both can be opened |
| Titan Core cells | purchase refused, the shop rows have item 0 | one cell for each purchase; board and bag start as the game's rules say |
| Pictures of events, a perk and pack cards | addresses that do not exist | point to files of the asset pack |
| MAX button on the hero window (owner request) | none | level, ascension, potentials and gear of that hero |
| Stage (owner request) | 9-1 | saves from chapter 8 to before 37-10 move to 37-10, once |

Offers that stay: packs 203, 241, 252 and 501 to 503, One-Tap, the first Piggy Bank, Campaign Packs with other goods, Valuable, Supreme and Growth Funds, Activity, Expedition, Tower and Sky Tower passes, top-up offers 10011 and 10013, perks and cards.

## Checks

| Check | Environment | Result |
| --- | --- | --- |
| `run_all.sh` | Linux simulator | PASS, 104/104 |
| `run_all.sh … phone` | Linux simulator | PASS, 8/8 |
| `save.lua` | Linux simulator | PASS, 57,638/57,638 |
| Windows, Android, independent QA | | NOT RUN |

New: `build9_fixes.lua` and `stage_skip.lua` (four kinds of save). `premium_phase2.lua` and `behemoth.lua` now act as if the shops had none of the goods, so that hidden offers are still tried. `phone_known.txt` allows one more message: `MoveOutScreenCallBack` in `wndmainui.lua.txt:1648`, a timer that runs before the next page is loaded. It is gone in `8a3d6ae`.

## Limits

The picture addresses were compared with the asset pack once, by hand; no test in Git does this. The place and look of the MAX button can only be judged on the phone. Fights at 37-10 are harder than at 9-1.

## Independent QA

Clean checkout at the SHA above. Report failures only; do not edit this branch. Use synthetic saves. Record PASS, FAIL, BLOCKED or NOT RUN for each line, with the environment.

1. **Save.** An older save loads, nothing is lost, a second start changes nothing; a broken file falls back to the backup.
2. **Stage move.** Once only. 7-x, 8-1, 37-9, 37-10 and later, and a new game. No main quest is stuck and passed chapter boxes can be collected.
3. **Battle.** Start, win, lose, reward, next stage, AFK reward.
4. **Heroes.** Recruit, level, ascend, gear, formation. MAX: any hero, one without gear, a full bag, twice in a row, no gear lost or taken from another hero.
5. **Mecha.** Upgrade, Vehicle Evolution, Mecha Warehouse, core cells up to the last one, saves with cells already open.
6. **Shop.** Goods arrive once, diamonds stay unlimited (`999,999,999`), refused purchases change nothing.
7. **Quests and events.** Progress, claim once, daily and weekly reset, clock set back.
8. **Top-up.** No visible offer has only goods of the shops; none with other goods is missing; paid passes run on; no button leads to an empty page.

## Next action

Phone run of Build 10.

## Independent QA and `8a3d6ae`

Antigravity checked `06e693e` on a clean checkout, Linux simulator: all eight items PASS, no blocker, four small findings. Android NOT RUN. All four are fixed in `8a3d6aeb9995e7df4af48da88ec51f4ef0d8be0d`, tree `6b2d317ca08fa8cb3dd13bd59c6ea390974e6564`:

| Finding | Now |
| --- | --- |
| Titan Core: a second older save in the same run kept 12 cells | gets its first cells |
| Main map: up to 13 copies of an icon after a place without icons was asked for | once |
| Piggy Bank: no answer when no bank is on offer | refusal |
| `MoveOutScreenCallBack` masked in `phone_known.txt` | guarded in `ClientFixes.lua`, exception removed |

Each has a check in `build9_fixes.lua`. On `8a3d6ae`: `run_all.sh` PASS 104/104, phone walks PASS 8/8, `save.lua` PASS 57,638/57,638. Independent re-QA of the four fixes, Windows and Android: NOT RUN.

## Build 10

Made on 23 December 2026 from a clean checkout of `8a3d6ae`. Unsigned; the owner signs.

| File | Bytes | SHA-256 | Against Build 9 |
| --- | ---: | --- | --- |
| `com.anotherworld.android.apk` | 28,421,372 | `f3c60224f7d0ba87074e76051d826a53539216fe456dc88f2f0617f0773fffa8` | new, the only file delivered |
| `config.arm64_v8a.apk` | 117,343,559 | `e92616ab76767a8352c223e572b5554cff6f8bade628d7859e5d7758c9e67271` | identical |
| `AndroidManifest.xml` of the pack | 1,632 | `fb9385ba7081872c08e147148b52b0587d628efcc8c6bb5c7600897ea6665871` | identical |

It is signed with the key of Build 9 and installed with the same two other files, without uninstalling.
