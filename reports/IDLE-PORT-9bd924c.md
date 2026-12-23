# Idle Survivors features and asset pack, `9bd924c`

23 December 2026 · Claude Code Cloud · source `origin/feat/idle-client` `9bd924ce6a5e2602fcb3e3e1fe8546605bf9b833`, tree `9b08f8fbfee63b2a7a5ad75833245bb188c41d1f` · Plague Invader 1.0.38 (56) with the client and asset pack of Idle Survivors 1.0.22 (69)

[Checkpoint register](CHECKPOINTS.md) · [Handoff](../HANDOFF.md) · [Championship and opponents](RIVALS-8f944cd.md)

## What the owner asked for

Everything Idle Survivors has, except Explore the Street, before Build 8 is made.

## How it is built

Both games run on the same engine code. A comparison of their compiled classes found two extra classes in Idle Survivors and small changes in three others; no script calls any of them. So the mod now uses the scripts, tables, texts and assets of Idle Survivors, with these parts of Plague Invader:

- `tools/merge_client.lua` puts Plague's stages, main tasks, player levels, rewards and conditions into Idle's tables, and reopens what Idle closed for its street board. 77 client files change.
- `mod/lua/Offline/MainMap.lua` keeps Plague's main page and world map.
- `tools/asset_pack.py` makes Idle's `install_time_pack.apk` installable beside Plague's app: a new manifest for the pack (package name and version code) and a new list of bundles inside the app. No bundle is changed.

Idle's pack replaces Plague's. 2,888 of its 5,390 bundles (931 of 1,195 MB) are not in Plague's list, so adding only those would have doubled the size of the game. Plague's own `pw` manifest is not needed. Every asset the merged tables and scripts name was looked up in Idle's manifest: the names it lacks are ones Idle's own tables and scripts also carry, from features that no longer exist.

## Commits on top of `8f944cd`

| Commit | Tree | Change |
| --- | --- | --- |
| `e825a41` | `50d6a3d1` | The offline mod runs on the merged client. Four new heroes, awakening, Titan Behemoths. |
| `f763bfa` | `4ad812ee` | World Crusade, Awakening Reset, awakened look. |
| `f754370` | `46b2f882` | Weekly Events page: race, Hero Photo, raffle, collecting game, Badge Shop. |
| `53926bc` | `280189c8` | Weekly Missions, 14-Day Sign-in. Tests to the last row of the longer tables. |
| `9bd924c` | `9b08f8fb` | Asset pack, build script, removal of scripts an earlier build left. |

## Checks

| Check | Environment | Result |
| --- | --- | --- |
| `test/run_all.sh` on the client made by the new tools | Linux simulator | PASS, 97/97 |
| `test/save.lua` | Linux simulator | PASS, 57,638/57,638 |
| `tools/build_apk.sh`, trial run, output not delivered | Linux | PASS |
| Files the phone would read from the trial APK and the pack, against the tested client | Linux | PASS, 3,090 of 3,090 identical |
| Only the bundle list, `gameconfig.json`, `classes.dex` and `libil2cpp.so` differ from the original APK files; only the manifest differs in the pack | Linux | PASS |
| New bundle list against the one in Idle's own app | Linux | PASS, same 5,392 names |
| Removal of old scripts in `ModInstaller` | Java on Linux | PASS |
| `adv_b7`, Windows | | NOT RUN |
| Installing the three files, loading Idle's bundles | Android 16, Poco X5 5G | NOT RUN |
| Independent QA | | NOT RUN |

## Open points

- The simulator has no screen. Places of buttons on the main page, the World Boss marker, models on the event pages and new icons need a look on the phone.
- The first start on the phone decides whether the pack loads. If it fails, `feat/championship` (`8f944cd`) with Plague's own pack is the fallback.
- Going back to Build 7 after installing this: Build 7 does not remove the 77 client files, so its campaign would run on the wrong tables. Go back only with a build that has the new `ModInstaller`.
- Guild, friend and share events need other players and stay closed.

## Build 8

Made on the owner's word on 23 December 2026 from a clean checkout of `9bd924c`, unsigned, sent to the owner directly. Not merged. Contents checked as in the table above. The ARM64 file is the same as in Build 7.

| File | Bytes | SHA-256 |
| --- | --- | --- |
| `com.anotherworld.android.apk` | 28,414,911 | `3a3880326a5c840d2431b4541630d13b01363b1499760bb7841e85208cc66f97` |
| `config.arm64_v8a.apk` | 117,343,559 | `e92616ab76767a8352c223e572b5554cff6f8bade628d7859e5d7758c9e67271` |
| `AndroidManifest.xml` for the asset pack | 1,632 | `fb9385ba7081872c08e147148b52b0587d628efcc8c6bb5c7600897ea6665871` |

## Next action

The owner replaces the manifest inside a copy of Idle's `install_time_pack.apk`, signs the three files with the key of the build before and installs them together over it, without uninstalling. First evidence needed: the game starts, the old save is there, and one campaign fight runs. Merging needs the owner's word.
