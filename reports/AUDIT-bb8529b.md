# Code audit of `bb8529b`

The owner asked for an audit of the whole repository (26 December 2026). It changed no code. Assumed load: one player on one phone. "Proven" means that a run in the Linux simulator showed it; nothing ran on Android.

| No | Finding | Where | Evidence |
| --- | --- | --- | --- |
| 1 | The weekly missions reset on 1 January and on every Sunday, while the other weekly pages start on Monday. | `Tasks.lua:14`, `Tasks.lua:20–23` | Proven: 300 points and two chests on Thursday 31 December 2026 were 0 on Friday and were cleared again on Sunday 3 January. |
| 2 | More than 100 gear pieces at once are lost. | `Gear.lua:296`, `Gear.lua:329` | Proven: 300 watch shards gave 100 watches, 300 rainbow boxes gave 100 pieces, a merge into 300 set pieces gave 100. Everything was used up. |
| 3 | Heroes above the limit of 1000 are lost. | `Server.lua:449–455`, `Bag.lua:152–179` | Proven: with 995 heroes, ten opened hero shards showed ten heroes and gave five. |
| 4 | The log for the owner starts only after the scripts are copied. | `ModInstaller.java:40–42` | By reading. |
| 5 | The test of the save file is not in the suite. | `test/save.lua`, `test/run_all.sh` | Not listed there; it has to be run by hand. |
| 6 | The result of `tough` and `bots` depends on the clock or on chance. | `test/tough.lua`, `test/bots.lua` | Two of six runs of `tough` failed on the old and on the new code alike. |
| 7 | `TASKS.md`, `README.md` and the code branch's `HANDOFF.md` are out of date. | `TASKS.md:12–13`, `README.md:21–23`, `HANDOFF.md:7` | PI-01 and PI-02 are fixed but listed as READY; `main` is named as `f005ea9`. |
| 8 | `main` is 83 commits behind the branch the phone builds come from. | `README.md:107` | `git rev-list --count`. |
| 9 | Every change writes the whole save at once. | `Server.lua:1298–1315` | About 23 ms on this computer with 990 heroes and 405 KB. The phone was not measured. |
| 10 | Dead code and tools nobody calls. | `Boot.lua:218–224`, `Bots.lua:108`, `tools/luacfg.py`, `tools/manifest.py`, `tools/req.py` | Searched the whole tree. |
| 11 | The 129 scripts (6.8 MB) are copied at every start of the app. | `ModInstaller.java:60` | By reading. |

Suggested order: 1, then 2 and 3, each with a regression test on a branch of its own. The owner has not chosen yet.

Not read: about half of the smaller mode modules, most of the test scripts, the user interface tools.
