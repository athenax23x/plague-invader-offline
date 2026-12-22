# Repository audit

**22 December 2026 · [main at 8d679e5](https://github.com/athenax23x/plague-invader-offline/tree/8d679e5ebd1d5b32a037c8b0493c76158ea8c460) · Read-only review**

See the [active queue](TASKS.md#active-queue) for current priorities. Use this file to check evidence or reconstruct a historical decision. Routine sessions can skip it.

## Scope and limitations

| Check | Result |
| --- | --- |
| History | 38 commits in a linear parent chain from 0568f21 through 8d679e5. One visible branch. |
| Inventory | 252 file-change entries. The latest recorded blob for every path matched the complete Git tree. All 95 files, totaling 594,129 bytes, matched the expected sizes and blob IDs. |
| Composition | 30 Lua modules, 47 Lua files under test, 10 Python scripts, 2 Java sources, 2 shell scripts, 2 original Markdown documents, one globals list and one ignore file. |
| Syntax | 77 Lua files parsed with Lua 5.4, 10 Python files with AST, 2 scripts with bash -n and 2 Java sources with the JDK 21 parser. LuaJIT runtime compatibility, Android compilation and dependencies remain unverified. |
| Registration | All 26 module names registered by Server resolved to files. The four other components were Boot, Server, Save and Diag. No missing literal Offline module reference was found. |
| GitHub | No Actions runs, open PRs, open issues or releases were visible during the audit. Local runs may exist. |
| Limits | The review covered file and commit metadata, targeted code inspection and isolated controls. It did not execute every revision, inspect unpushed work, run the complete simulator, install an APK or exercise every code path. |

## Reproduced findings

### A1 · PI-01 · Incorrect runner exit status

[run_all.sh L4–13](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/run_all.sh#L4-L13) captures child results and ends by printing the summaries. The experiment used the original runner, temporary empty case folders and a synthetic LuaJIT replacement. Each run changed one condition in login_ui.

| Injected condition | Child summary | Runner exit |
| --- | --- | ---: |
| Healthy control | rc=0, fail=0, err=0 | 0 |
| Process exited 42 | rc=42, fail=0 | 0 |
| FAIL message | fail=1 | 0 |
| Required log absent | ready, nodiag and err empty | 0 |
| ERROR in log | err=1 | 0 |
| Module load failure message | rc=0, fail=0, err=0 | 0 |

Each control produced 57 summaries. These are synthetic cases. No game suite pass was established. [Server.lua L1036–1039](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Server.lua#L1036-L1039) logs module load failures and continues. The inventory defaults in [Server.lua L784–786](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Server.lua#L784-L786) and the specialized handlers in [Gear.lua L337–347](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Gear.lua#L337-L347) illustrate why a missing module may require a meaningful data assertion.

**Verification target.** A healthy run succeeds. A failed process, timeout, reported failure, missing required log, failed module, missing or duplicate job, or unexpected error must identify the case and produce a failure status. Match known exceptions by case, location and error signature.

### A2 · PI-02 · Progress recovery

The experiment used [Save.lua L45–74](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Save.lua#L45-L74) with synthetic files in a temporary directory and a Lua 5.4 compatibility layer for Lua 5.1 functions. It never touched player data.

| Scenario | Observation |
| --- | --- |
| Two normal writes and reads | The latest version loaded. |
| Syntactically invalid primary | The valid backup loaded. |
| Empty table in primary, valid backup present | The loader accepted the empty table. [Server.lua L1057–1065](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Server.lua#L1057-L1065) starts a new game if heroes are absent. |
| Invalid primary, valid backup, simulated final rename failure | Save.Write returned false. The next load found no usable record through the primary or backup paths. |

[Server.lua L1109–1119](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Server.lua#L1109-L1119) clears the dirty flag before the write result is known. Automatic retry remains unproven. This isolated result does not establish that any player lost progress on a phone.

**Verification target.** Preserve at least one recoverable version whenever a valid record existed before the failure. Test recovery, a later write and restart with disposable data.

### A3 · PI-03 · Timer interval ignored

An isolated check of [harness.lua L151–164](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/harness.lua#L151-L164) and [harness.lua L188–206](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/harness.lua#L188-L206) used an empty server pump. A one-shot timer set for 34,000 seconds fired after one frame. [mini_game.lua L14–18](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/mini_game.lua#L14-L18) and [mini_game.lua L53–57](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/mini_game.lua#L53-L57) remove the HappyTown timer. That test does not verify the complete scheduling path. ID 153 remains pending.

**Verification target.** Check early, due, repeated and cancelled callbacks, including a day boundary. Preserve existing short-timer behavior and test long intervals without removing the timer being checked.

## Findings that still need confirmation

| ID | Evidence | Next check |
| --- | --- | --- |
| A4 | [Tasks.lua L28–31](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Tasks.lua#L28-L31) maps 20 counters. The literal event scan including AFK found no direct trigger for heroic, expedition or community. The previous team classified community as social. | Check valid, failed and repeated actions for main tasks 42 and 51 and daily 10010. Confirm input data. |
| A5 | [Rank.lua L96–105](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Rank.lua#L96-L105) can produce a missing rank type for absent or nonnumeric input. | Compare absent, invalid and valid inputs, then reopen the screen. |
| A6 | [crawl.lua L402–420](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/crawl.lua#L402-L420) reports errors separately from the runner. hero_screen and crawl_live were outside the scheduled set. | Check errors.txt and use valid state for WndCampTower and WndGiftProbability. |
| A7 | The last README change was ab59f7d, 24 commits before the audited revision. The old task file described two agents and earlier checkpoints. | Keep active work separate from historical reports. |
| A8 | Build 3 had a black screen and blank faction cards. [phone_bugs.lua L1–24](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/phone_bugs.lua#L1-L24) checks selected preconditions. | Record device, artifact identity, two consecutive battles, menu return, faction cards and restored progress. |

Commit 5938310 reported failures in bag, profile and resonance. The next commit, 835e375, reported them passing again. Keep them as regression checks rather than assuming current defects. Recheck the historical arena and expedition exceptions. The earlier counts of 16, 21 and err=3 used different revisions or measures.

## Scope and inputs

[Server.lua L68–84](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Server.lua#L68-L84) lists 36 external-service restrictions and ten pending IDs that are also locked. They do not measure project completion. See [the system-by-system record](HISTORY.md#pending-systems) and the separate scope candidates under [technical notes](HISTORY.md#technical-notes-from-the-earlier-team).

The [Plague folder](https://drive.google.com/drive/folders/1gxk_1iC_LsdBWQio0VZgcJF_zR0tWpFk) contained six files marked downloadable for the connected account. [README.md](README.md#private-inputs) records sizes and [SHA256SUMS.txt](SHA256SUMS.txt) records the provider's hashes. The two simulator archive names matched. Three base APK candidates differed and a single ARM64 split was visible. The previous AyuGram.7z and List_Bundle.7z names were absent from this folder. Only the owner permission was visible. No archive contents, signatures, split pairings or access from other workspaces were verified.

## Commit index

Oldest first. File counts include additions. Titles are copied from Git for searchability.

| Commit | Files | Original title |
| --- | ---: | --- |
| [0568f21](https://github.com/athenax23x/plague-invader-offline/commit/0568f21ab96e72f28058f5cf697d18bea5948191) | 1 | Initial commit |
| [489beb8](https://github.com/athenax23x/plague-invader-offline/commit/489beb8d5bae0f6f8bfc05e2dbc33a5102ee4797) | 32 | Offline mode for personal play: fake server, simulator tests and tools |
| [04dda20](https://github.com/athenax23x/plague-invader-offline/commit/04dda20b42e0925ff56b58bcc9e3c289560fe7de) | 5 | Add resonance, energy core, element and potential |
| [dc0197e](https://github.com/athenax23x/plague-invader-offline/commit/dc0197e98bbcad888f7298039ad4b694fd8b7ed4) | 8 | Add collection, bonds, book, gold exchange and small hero features |
| [30aa526](https://github.com/athenax23x/plague-invader-offline/commit/30aa52627e68f37cc2b236f9f021eebe3e44d9fd) | 6 | Add APK build: mod installer, app hook and loader patch |
| [257045c](https://github.com/athenax23x/plague-invader-offline/commit/257045c9ed5b4f79b92b5d210e9902d991af8637) | 8 | Add on-device diagnostics for the black screen |
| [feba27a](https://github.com/athenax23x/plague-invader-offline/commit/feba27addb6ed1f58ffeea47953ecb8790049f12) | 6 | Send the tutorial state at login so the main menu shows |
| [c4b5070](https://github.com/athenax23x/plague-invader-offline/commit/c4b5070abe2ee9e5ff5b054a5586a61d21e7447c) | 1 | Fix Server.lua: filter invalid BaseItem currencies, clean removed heroes, validate star-up and boss/roleLevel/pay edge cases |
| [baaf0be](https://github.com/athenax23x/plague-invader-offline/commit/baaf0bef5b0f78a5e81a224130ac752879714e80) | 1 | Fix Gear.lua: refine off-by-one, EquipUpLv self-delete/owner refresh, ToyUpStar packet order, BreakToy owner refresh |
| [7080efb](https://github.com/athenax23x/plague-invader-offline/commit/7080efb83d4754a15f61579218f9ab6550619c76) | 3 | Fix Battle.lua, Carrier.lua, and Tower.lua: nil guards, resonated level, skin ownership, pending/quick challenge validation |
| [084338b](https://github.com/athenax23x/plague-invader-offline/commit/084338ba146c5fe5fc6387815b8f99989660ef58) | 5 | Fix Progress, Shop, Tasks, Misc, and Welfare: resonance refresh, league/shop/treasure validation, sign-in wrap, mail protection, caching |
| [76a990a](https://github.com/athenax23x/plague-invader-offline/commit/76a990a4d08be0399c17643053bb3022f45339f1) | 6 | Fix Boot, Diag, Save, Android logger, and build_apk: quietUntil reset, tail log dialog, stream close, safe save write, sed regex |
| [6eaf026](https://github.com/athenax23x/plague-invader-offline/commit/6eaf026a761b66850e0a2f455450cad06a76868b) | 4 | Fix verified against real game files: NoCarrier isFighting=false (WndBattleFighting:2332 crash), restore 0-indexed BaseEquipStar, campResetTime seconds, faction event, Notify_Lantern |
| [ab59f7d](https://github.com/athenax23x/plague-invader-offline/commit/ab59f7d7c93fef06cea33b9edae39a36d2f2fb2c) | 5 | Fix empty faction cards and test both bugs seen on the phone |
| [c5df35e](https://github.com/athenax23x/plague-invader-offline/commit/c5df35e56e6e9e20256993fe97d7f8dc3b7b2ffc) | 1 | Split the remaining work between the two agents |
| [4668efb](https://github.com/athenax23x/plague-invader-offline/commit/4668efb365dd976451b78ce103f6f5b653a575bc) | 5 | Add the offline hero campaign |
| [8432bdd](https://github.com/athenax23x/plague-invader-offline/commit/8432bdd020a6b78b4825e96cfe1bb8ea7512057d) | 5 | Add hero stories and saving several teams at once |
| [0f415be](https://github.com/athenax23x/plague-invader-offline/commit/0f415bef4dc9d979064c5e6749fd5456ebbb3934) | 5 | Add expedition mode, real team strength and the battle skip button |
| [59ef4c9](https://github.com/athenax23x/plague-invader-offline/commit/59ef4c9f93708cdee6a4329e5f202cfae27a905d) | 8 | Add the arena against computer players |
| [23fed5b](https://github.com/athenax23x/plague-invader-offline/commit/23fed5b97ff470d530512e62c4954cd15debf62b) | 9 | Add the polar march and unblock its windows |
| [7cb6779](https://github.com/athenax23x/plague-invader-offline/commit/7cb677934a24fdab4e9e4f12a58aa81e1eaa843e) | 27 | City events, real fights in the simulator, 2x/auto and expedition fixes |
| [f33d3f0](https://github.com/athenax23x/plague-invader-offline/commit/f33d3f09852a1b6e9e79ee96028177e612611934) | 18 | Bag, avatars, rankings, gear stacks and sets, watch skills, hero resets |
| [70bf010](https://github.com/athenax23x/plague-invader-offline/commit/70bf01092001c7ddea3e75a3ed1a27947f52b6e5) | 13 | Hero stats by the game's own formula, resonance above 240, trophy and gem, VIP bonuses |
| [5938310](https://github.com/athenax23x/plague-invader-offline/commit/5938310d3010cee99a6693e9d1a602066c034bd3) | 4 | WIP: message for shortcuts to locked shop tabs, live crawl of all screens |
| [835e375](https://github.com/athenax23x/plague-invader-offline/commit/835e3752f39781f241142567911a8dba212243b7) | 7 | Towers: normal page first, no daily refusal, Sky tower with buffs, instant wins |
| [7a42d39](https://github.com/athenax23x/plague-invader-offline/commit/7a42d39f73799ce48ec062c813661da36067b722) | 5 | Emit honorCore, institute, and recast task events; triage crawl_all and sync TUGAS.md |
| [af2bb07](https://github.com/athenax23x/plague-invader-offline/commit/af2bb07140b4a1b6253a2823d2bcc77941b4ef58) | 4 | Fix Carrier.lua mecha stats fallback when formation hero missing from HeroData |
| [1e0bed5](https://github.com/athenax23x/plague-invader-offline/commit/1e0bed52e95ac2f7d25255dc01b716a1945766af) | 5 | Add WishRecruit module (system 178) and wish_recruit test |
| [5f9f0dd](https://github.com/athenax23x/plague-invader-offline/commit/5f9f0dd09913bde44d7c99e15b8b93115e0e1dda) | 5 | Add Turnable module (systems 86 and 87) and turnable test |
| [2314b49](https://github.com/athenax23x/plague-invader-offline/commit/2314b491b620b7b8d18b43e704e7bf7fbf2f3cdd) | 5 | Add Giant module (system 118, Invading Titan) and giant test |
| [0fb67e8](https://github.com/athenax23x/plague-invader-offline/commit/0fb67e8a05225edba408e49162fac600a0c2aba9) | 5 | Add GodGun module (system 124, Super Shot) and godgun test |
| [7b08f03](https://github.com/athenax23x/plague-invader-offline/commit/7b08f0358f9556018ca89af67849209de93145c9) | 5 | Add DigitalStorm module (system 138) and digital_storm test |
| [90be3b2](https://github.com/athenax23x/plague-invader-offline/commit/90be3b226867f9eb7606b0f4d9141e2c12529a06) | 5 | Add MapEvent module (system 151) and map_event test |
| [9313bc0](https://github.com/athenax23x/plague-invader-offline/commit/9313bc062e56df45d1d65cf1b6efce5191ab620b) | 1 | Audit remaining 12 PENDING system IDs in TUGAS.md |
| [5a0e230](https://github.com/athenax23x/plague-invader-offline/commit/5a0e2306f9f567746be527a66270590a5f4594a1) | 3 | Add live UI smoke test for the 6 new modules |
| [d221dcd](https://github.com/athenax23x/plague-invader-offline/commit/d221dcdf0b74d37583c3c6fc85ea3aadfc114f6d) | 5 | Add CarrierNuclear module (system 185, Titan Core) and carrier_nuclear test |
| [920f59c](https://github.com/athenax23x/plague-invader-offline/commit/920f59c98d1fd7fc79141a343262dae647519108) | 5 | Test and unlock HeroReturn (180) and guard BaseItem lookup in Misc.lua |
| [8d679e5](https://github.com/athenax23x/plague-invader-offline/commit/8d679e5ebd1d5b32a037c8b0493c76158ea8c460) | 6 | Add MiniGame module (system 153) and mini_game test; note harness timer fix |

## File inventory

These links point to the audited revision. Server.lua changed in 24 commits, run_all.sh in 23 and TUGAS.md in 15. The server and runner changed together in 19 commits. This is the reason for proposing one primary implementer with independent QA.

| File | Bytes | Last change | Commits |
| --- | ---: | --- | ---: |
| [.gitignore](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/.gitignore) | 155 | `489beb8` | 1 |
| [README.md](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/README.md) | 3792 | `ab59f7d` | 8 |
| [TUGAS.md](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/TUGAS.md) | 10606 | `8d679e5` | 15 |
| [android/offline/LogButton.java](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/android/offline/LogButton.java) | 4880 | `ab59f7d` | 3 |
| [android/offline/ModInstaller.java](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/android/offline/ModInstaller.java) | 7801 | `76a990a` | 3 |
| [mod/lua/Offline/Arena.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Arena.lua) | 12668 | `f33d3f0` | 3 |
| [mod/lua/Offline/Bag.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Bag.lua) | 7158 | `f33d3f0` | 1 |
| [mod/lua/Offline/Battle.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Battle.lua) | 13630 | `70bf010` | 10 |
| [mod/lua/Offline/Boot.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Boot.lua) | 9011 | `5938310` | 9 |
| [mod/lua/Offline/Buffs.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Buffs.lua) | 2429 | `70bf010` | 1 |
| [mod/lua/Offline/Campaign.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Campaign.lua) | 10397 | `835e375` | 4 |
| [mod/lua/Offline/Carrier.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Carrier.lua) | 10463 | `af2bb07` | 3 |
| [mod/lua/Offline/CarrierNuclear.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/CarrierNuclear.lua) | 14402 | `d221dcd` | 1 |
| [mod/lua/Offline/City.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/City.lua) | 18018 | `7cb6779` | 1 |
| [mod/lua/Offline/Diag.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Diag.lua) | 7058 | `76a990a` | 3 |
| [mod/lua/Offline/DigitalStorm.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/DigitalStorm.lua) | 5495 | `7b08f03` | 1 |
| [mod/lua/Offline/Expedition.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Expedition.lua) | 14322 | `f33d3f0` | 3 |
| [mod/lua/Offline/Gear.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Gear.lua) | 37776 | `7a42d39` | 9 |
| [mod/lua/Offline/Giant.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Giant.lua) | 5785 | `2314b49` | 1 |
| [mod/lua/Offline/GodGun.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/GodGun.lua) | 5045 | `0fb67e8` | 1 |
| [mod/lua/Offline/MapEvent.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/MapEvent.lua) | 2898 | `90be3b2` | 1 |
| [mod/lua/Offline/March.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/March.lua) | 9679 | `f33d3f0` | 2 |
| [mod/lua/Offline/MiniGame.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/MiniGame.lua) | 4706 | `8d679e5` | 1 |
| [mod/lua/Offline/Misc.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Misc.lua) | 15313 | `920f59c` | 6 |
| [mod/lua/Offline/Profile.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Profile.lua) | 7094 | `70bf010` | 2 |
| [mod/lua/Offline/Progress.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Progress.lua) | 20522 | `7a42d39` | 6 |
| [mod/lua/Offline/Rank.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Rank.lua) | 7158 | `835e375` | 2 |
| [mod/lua/Offline/Save.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Save.lua) | 2117 | `76a990a` | 2 |
| [mod/lua/Offline/Server.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Server.lua) | 45829 | `8d679e5` | 24 |
| [mod/lua/Offline/Shop.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Shop.lua) | 6785 | `f33d3f0` | 4 |
| [mod/lua/Offline/Tasks.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Tasks.lua) | 13246 | `084338b` | 2 |
| [mod/lua/Offline/Tower.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Tower.lua) | 10652 | `835e375` | 3 |
| [mod/lua/Offline/Turnable.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Turnable.lua) | 6252 | `5f9f0dd` | 1 |
| [mod/lua/Offline/Welfare.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/Welfare.lua) | 5894 | `59ef4c9` | 3 |
| [mod/lua/Offline/WishRecruit.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/mod/lua/Offline/WishRecruit.lua) | 4972 | `1e0bed5` | 1 |
| [test/arena.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/arena.lua) | 5375 | `7cb6779` | 3 |
| [test/bag.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/bag.lua) | 5837 | `835e375` | 2 |
| [test/battle.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/battle.lua) | 1293 | `7cb6779` | 2 |
| [test/campaign.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/campaign.lua) | 3955 | `835e375` | 5 |
| [test/carrier.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/carrier.lua) | 1282 | `af2bb07` | 1 |
| [test/carrier_nuclear.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/carrier_nuclear.lua) | 3814 | `d221dcd` | 1 |
| [test/city.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/city.lua) | 11508 | `7cb6779` | 1 |
| [test/crawl.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/crawl.lua) | 30587 | `835e375` | 6 |
| [test/crawl_all.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/crawl_all.lua) | 294 | `489beb8` | 1 |
| [test/crawl_live.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/crawl_live.lua) | 2323 | `5938310` | 1 |
| [test/digital_storm.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/digital_storm.lua) | 2750 | `7b08f03` | 1 |
| [test/expedition.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/expedition.lua) | 6316 | `7cb6779` | 3 |
| [test/expedition_buffs.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/expedition_buffs.lua) | 4171 | `7cb6779` | 1 |
| [test/fights.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/fights.lua) | 11328 | `70bf010` | 3 |
| [test/gear.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/gear.lua) | 2166 | `489beb8` | 1 |
| [test/gearsets.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/gearsets.lua) | 8900 | `70bf010` | 2 |
| [test/giant.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/giant.lua) | 2720 | `2314b49` | 1 |
| [test/gifts.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/gifts.lua) | 1573 | `7cb6779` | 1 |
| [test/globals.lst](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/globals.lst) | 56 | `489beb8` | 1 |
| [test/godgun.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/godgun.lua) | 2606 | `0fb67e8` | 1 |
| [test/guide.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/guide.lua) | 896 | `feba27a` | 1 |
| [test/harness.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/harness.lua) | 8604 | `7cb6779` | 2 |
| [test/hero_return.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/hero_return.lua) | 1859 | `920f59c` | 1 |
| [test/hero_screen.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/hero_screen.lua) | 573 | `489beb8` | 1 |
| [test/lib.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/lib.lua) | 1178 | `7cb6779` | 3 |
| [test/login_ui.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/login_ui.lua) | 297 | `257045c` | 1 |
| [test/mail.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/mail.lua) | 1042 | `489beb8` | 1 |
| [test/map_event.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/map_event.lua) | 1578 | `90be3b2` | 1 |
| [test/march.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/march.lua) | 5535 | `7cb6779` | 2 |
| [test/mecha.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/mecha.lua) | 3850 | `7cb6779` | 1 |
| [test/mini_game.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/mini_game.lua) | 3284 | `8d679e5` | 1 |
| [test/misc.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/misc.lua) | 1875 | `dc0197e` | 1 |
| [test/new_modules_ui.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/new_modules_ui.lua) | 3244 | `8d679e5` | 2 |
| [test/phone_bugs.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/phone_bugs.lua) | 1238 | `7cb6779` | 2 |
| [test/profile.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/profile.lua) | 5182 | `f33d3f0` | 1 |
| [test/progress.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/progress.lua) | 2193 | `04dda20` | 1 |
| [test/resonance.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/resonance.lua) | 4213 | `70bf010` | 1 |
| [test/run_all.sh](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/run_all.sh) | 1488 | `8d679e5` | 23 |
| [test/shop.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/shop.lua) | 704 | `489beb8` | 1 |
| [test/shop_tabs.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/shop_tabs.lua) | 1154 | `7cb6779` | 1 |
| [test/starup.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/starup.lua) | 753 | `dc0197e` | 1 |
| [test/stats.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/stats.lua) | 4907 | `70bf010` | 1 |
| [test/story.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/story.lua) | 1783 | `7cb6779` | 2 |
| [test/task_events.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/task_events.lua) | 3618 | `7a42d39` | 1 |
| [test/tasks.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/tasks.lua) | 1146 | `489beb8` | 1 |
| [test/tower.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/tower.lua) | 6882 | `835e375` | 3 |
| [test/turnable.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/turnable.lua) | 2978 | `5f9f0dd` | 1 |
| [test/wish_recruit.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/wish_recruit.lua) | 3518 | `1e0bed5` | 1 |
| [test/world.lua](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/test/world.lua) | 23210 | `7cb6779` | 1 |
| [tools/add_hook.py](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/add_hook.py) | 779 | `489beb8` | 1 |
| [tools/build_apk.sh](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/build_apk.sh) | 2196 | `76a990a` | 3 |
| [tools/dis.py](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/dis.py) | 1224 | `489beb8` | 1 |
| [tools/extract.py](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/extract.py) | 1943 | `489beb8` | 1 |
| [tools/hook_app.py](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/hook_app.py) | 487 | `30aa526` | 1 |
| [tools/il2.py](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/il2.py) | 7918 | `489beb8` | 1 |
| [tools/luacfg.py](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/luacfg.py) | 1370 | `489beb8` | 1 |
| [tools/manifest.py](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/manifest.py) | 900 | `489beb8` | 1 |
| [tools/patch_loader.py](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/patch_loader.py) | 2396 | `30aa526` | 1 |
| [tools/repack.py](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/repack.py) | 1069 | `30aa526` | 1 |
| [tools/req.py](https://github.com/athenax23x/plague-invader-offline/blob/8d679e5ebd1d5b32a037c8b0493c76158ea8c460/tools/req.py) | 2203 | `489beb8` | 1 |
