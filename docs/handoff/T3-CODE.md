# Handoff to T3 Code

Written on 27 December 2026 after Build 20 and its APK. This is the first file to read. It gathers the context, every rule in force, the workflow and the next steps, so that a new Claude Code session can go on without the earlier chat. If an open pull request says something newer, trust the pull request.

T3 Code is a shell around the coding agent installed on the owner's own computer. The agent there is Claude Code. It reads [CLAUDE.md](../../CLAUDE.md) and [AGENTS.md](../../AGENTS.md) of the checkout, and both lead here.

## 1 · What this project is

A private mod for one person's offline play of an Android game. Plague Invader 1.0.38 normally needs its server. The mod is a server written in Lua that runs on the phone and answers the game's own requests, plus patches of the game's own screens. It runs on the client of the sister game Idle Survivors 1.0.22 with the campaign of Plague Invader. Both are Unity (IL2CPP) with Lua scripts (tolua) and FairyGUI screens.

- `mod/lua/Offline/*.lua` is the mod. `Server.lua` lists the modules, `Boot.lua` loads the ones that need the battle engine.
- `test/*.lua` runs the game's real scripts in LuaJIT on a computer, with stand-ins for Unity. There is no picture.
- The game's own files are never in Git. They are on the owner's restricted Google Drive.

## 2 · Where things stand

| | |
| --- | --- |
| Branch with the newest source | `claude/project-thread-phh5oa` |
| Pull request | [PR 24](https://github.com/athenax23x/plague-invader-offline/pull/24) into `fix/behemoth-collectible`, open, **not approved for merging** |
| On the owner's phone | Build 19 (`2f1d42b`): Tactical Arena, tested on Android, the owner is satisfied with its gameplay |
| Waiting for the owner's phone test | 19.1 to 19.3 and 20 in one unsigned APK from `3585e27`, given to the owner on 27 December. Never on a phone so far. Hash and contents: [BUILD-20](../pvp-expansion/BUILD-20.md#apk) |
| `main` | Build 6. Outdated, never a base for new work |

| Build | Head | What | Report |
| --- | --- | --- | --- |
| 19 | `2f1d42b` | Tactical Arena: 30 s of placing, roles, reserved places, orders by tap; right power at start | [REPORT](../hybrid-combat/REPORT.md) |
| 19.1 | `cd808d5` | Late round results, Behemoth and Mecha visibility, opponents at most 2 million over the player | [BUILD-19.1](../pvp-expansion/BUILD-19.1.md) |
| 19.2 | `0f22094` | Guild Tech, Spin, Super Vampirism and Bloodthirst, Hero Combo, holiday costumes | [BUILD-19.2](../pvp-expansion/BUILD-19.2.md) |
| 19.3 | `bba5160` | Reforging, specializations by role, 13 signature toys | [BUILD-19.3](../pvp-expansion/BUILD-19.3.md) |
| 20 | `b1b196e` | 500 living Arena rivals, opponents that give orders and change plans, profiles and news | [BUILD-20](../pvp-expansion/BUILD-20.md) |
| 21 / 21.1 | `96b417d` → `9acdf3b` | BvB 6v6 in the Arena (five in formation, one reserve per side), reserve chosen outside the core RNG, deep rows 1.4→1.8 | [PR 25](https://github.com/athenax23x/plague-invader-offline/pull/25) |
| 21.2 | this branch | A fresh series round builds its reserves (an empty `locked` is not a built round), regression in `test/bvb.lua`; suite 144/144 | this report |
| 21.3 | `15c822c` (PR 25) | Strategic Reserve: the player pins the reserve on the Arena page ("Cadangan: otomatis" / hero name, `api.bvb.setReserve`, save field `bvbReserve`, default automatic), `api.bvb.candidates`/`recommended`/`picked`/`nextReserve`/`name`, button overlap test in `phone_arena.lua`, unit checks in `bvb.lua`; suite 144/144 | this report |
| 21.3b | `pvp/bvb-21.3b` | The reserve is chosen from the game's own list (`api.choose` / `WndPotentialSkillSelectNew`): automatic first, then every hero off the field with role sign, stars, level and the recommendation marked; a pick updates "Cadangan" at once and the list marks it in use; `Series.lua` (`c.pick`), list checks in `phone_arena.lua` (188 ok) and `bvb.lua` (20 ok); suite 144 cases, 142 passed, `tough` passed standalone (77 ok), `bots` RNG-flaky before this change | this report |
| 21.4 | `pvp/bvb-21.3b` | Strategic reserve and stabilization: hero name from the saved hero's `baseId` (wrong name before), one roster snapshot for the picker (no scan per row), deterministic recommendation `worth`/`why` (healer/tank/damage gap, faction), rival reserve by temper plan, record and `api.reserveScore` (outside the core-five RNG), rival reserve scaled and buffed like the player's in `Battle.lua`. **The reserve never fights:** the Arena zone (BaseInstanceZone 10) is type 1, a plain BFZone — the engine deploys reinforcements only in a type-5 zone, and only for side 1. Payload tests PASS, actual reinforcement combat BLOCKED, evidence in [BUILD-21.4](../pvp-expansion/BUILD-21.4.md) | [BUILD-21.4](../pvp-expansion/BUILD-21.4.md) |

Other open pull requests: 23 (`fix/behemoth-collectible` into `main`, has conflicts, leave it to the owner) and 21 (the design documents, which this branch now contains).

## 3 · Next

Ask the owner which of these comes first. Nothing here is approved yet.

1. **The owner's decision on the reinforcement finding** (Build 21.4): the reserve never enters an Arena fight because the Arena zone is not a reinforcement zone, and the engine parses only side 1. The owner chooses: a mod-side zone/patch to bring type-5 reinforcement into the Arena (needs its own verification), a mod-side deployment hook, or keeping the sixth as a page-level fact only. No code before that choice.
2. **The owner's phone test** of the APK with 19.1 to 20. The notes "needs a look on the phone" in the four reports are the list. Fix what the owner reports first.
3. **Build 21.3 strategic reserve integration and then Pick and Ban and Fearless Draft.** Then 22 World League, 23 King of the Hill, 24 Offline Guild War. Never start one before the owner says so, and never two at once.
4. Lower priority: Tactical Arena in the old 3v3, Pinnacle or Polar March.

Known and left open: `bots` and `tough` fail on some start seeds and did before Build 19. See the reports before you call either a new fault.

## 4 · Rules in force

### From the owner

The first four are the owner's words of 27 December 2026. Newer words win over older ones.

1. No APK until the owner asks for one. "Jangan lanjut Build APK, kita lanjutkan developing nya dulu" was lifted once, for the combined APK of 19.1 to 20.
2. "If you discover any new, hidden, unreleased, partially implemented or potentially recoverable content, report all findings to me and STOP before implementation. I will personally decide which discoveries should be activated." From the audit the owner chose D1, D2, D3, D4 and D8, which are Build 19.2.
3. Permanent requirements:
   - Preserve Build 19's Tactical Arena gameplay.
   - Follow [NATIVE-UI.md](../pvp-expansion/NATIVE-UI.md) for every future feature.
   - Preserve the player-exclusive simultaneous Light and Dark skills. An opponent has one of the two.
   - Enforce the approved maximum opponent power gap of +2M: from the player's own power P to P + 2,000,000, in every mode against players.
   - Preserve existing saves and working features.
   - Do not use outdated `main` as the implementation baseline.
   - Do not begin subsequent roadmap milestones prematurely.
   - Communicate in Indonesian.
4. "Do not claim success based only on simulator tests, visual indicators, or accepted commands. Verify actual gameplay consequences."
5. Do what the owner says, without extras. The owner prefers short answers in casual Indonesian, result first.
6. Merging, signing, publishing and phone builds are the owner's decisions. An approval covers the one thing it was given for.
7. Diamonds stay unlimited. Everything bought with real money is bought with Diamonds.
8. Computer teams answer the faction of the player's team and may have two SSS+ heroes (owner, Build 13).

### Design documents

They bind in this order. A later one wins where two differ.

| Document | What it is |
| --- | --- |
| [pvp-expansion/MASTER-PROMPT.md](../pvp-expansion/MASTER-PROMPT.md) | The brief for everything after Build 19, with the stopping rule |
| [pvp-expansion/ROADMAP.md](../pvp-expansion/ROADMAP.md) | What each build contains, 19.1 to 24 |
| [pvp-expansion/NATIVE-UI.md](../pvp-expansion/NATIVE-UI.md) | Permanent rules for screens, and Behemoth and Mecha visibility |
| [pvp-expansion/CLIENT-AUDIT.md](../pvp-expansion/CLIENT-AUDIT.md) | How the two original clients were compared. That audit is done |
| [hybrid-combat/START-HERE.md](../hybrid-combat/START-HERE.md), [the player's experience](../hybrid-combat/Plague-Invader-Hybrid-Combat-Claude.md), [MASTER-PROMPT](../hybrid-combat/MASTER-PROMPT.md), [PVP-ROADMAP](../hybrid-combat/PVP-ROADMAP.md), [QA](../hybrid-combat/QA.md) | The Tactical Arena, built in 19. Still the reference for how a fight has to feel |

They were copied unchanged from the branches `docs/pvp-expansion` (`6d71626`) and `docs/hybrid-combat` (`999c0ba`). Look there for a newer revision before large work. Branch and build names inside them are of their day.

### Repository rules

[AGENTS.md](../../AGENTS.md) is short and binding. The points that cause the most harm when missed:

- One goal at a time. Preserve local work. No direct push to `main`, no force push, no unrelated refactoring.
- Keep the Lua data shapes and old saves working. New save fields must be absent-safe, and an older build must be able to read the save.
- Never discard or weaken a failing assertion to get a pass. When a test's expectation really changes, say so in the report and why.
- Never commit binaries, original or extracted game content, private archives, keys, personal saves or raw logs. Keep the Drive restricted. No personal data in files or commits.
- Repository notes, commits and handoffs in English. Text inside the game in Indonesian ("kamu"), except where the game's own English names are used.
- No subagents unless the owner asks. These conventions give no permission to publish, merge or share.
- Update the affected row of [CODEMAP.md](../../CODEMAP.md).
- Report PASS, FAIL, BLOCKED or NOT RUN separately for the simulator and for the phone.

## 5 · Workflow

Roles: **Claude Code** builds. **Antigravity** checks independently at the exact commit. **ChatGPT** compares evidence and recommends. **The owner** decides scope, merges and phone builds. Details and templates are in [WORKPLAN.md](../../WORKPLAN.md). The queue in [TASKS.md](../../TASKS.md) is a snapshot of 22 December for old bugs; for current work this file and PR 24 count.

For each build:

1. `git fetch`, check the branch head against PR 24, read this file, the roadmap entry and the last report.
2. Look at what the game already has before writing anything: its scripts, tables and screens. Several features of 19.2 were already in the client.
3. Find the screen that owns the feature. Reuse a control of the game ([tools/dev/screen.py](../../tools/dev/screen.py) prints a component). Write down package, item and place for the report.
4. Smallest complete change. A new module is `return function(api) ... end` in `mod/lua/Offline/` and one name in the list in `Server.lua`. Shortcuts are marked `shortcut: <limit>, <when to upgrade>`.
5. A test per feature in `test/`, listed in `test/run_all.sh`. It has to play the feature through the game's own screens and requests, and check what it does in a fight, not that a request was accepted.
6. While working, run single cases. Before reporting, the whole suite and the walks once on a frozen copy. After a failure rerun only what failed.
7. If a test depends on dice, run both states over the same seeds and give both numbers.
8. For balance, compare whole fights at equal strength, both states over the same opponents. With 32 fights only large gaps mean anything.
9. Check that the save of the new build still loads in the build before it.
10. Report in `docs/pvp-expansion/BUILD-<n>.md`, with the sections of [BUILD-20.md](../pvp-expansion/BUILD-20.md). Code map row. Commit. Push. Section in the body of PR 24. Short message to the owner: result, what was not checked, one next step.

When a choice changes the owner's goal, ask once with a recommendation, and go on with whatever does not depend on it.

Handoff line: **ID · role · base → head · input version · before → after · evidence · ruled out · next action**.

## 6 · Set up the computer

Linux, macOS or WSL with Bash, Python 3, LuaJIT, GNU coreutils and xargs. The scripts expect a path without spaces. Four processor cores run the suite in about 10 to 15 minutes.

**T3 Code:** `npx t3@latest` or the desktop app, see [its repository](https://github.com/pingdotgg/t3code). Claude Code must be installed and signed in on the same computer first. Then:

```bash
git clone https://github.com/athenax23x/plague-invader-offline.git
cd plague-invader-offline
git checkout claude/project-thread-phh5oa
```

Open that folder as the project in T3 Code. On Windows keep the checkout and the agent inside WSL.

**Private inputs.** Without them only `bash test/runner_check.sh` and `luajit test/save.lua` run; report the rest as BLOCKED. From the owner's Drive folder **Plague**, into a folder outside the checkout (called `$IN` here):

| File | SHA-256 |
| --- | --- |
| `plague-invader-config.7z` | `153934f0d8d3365308d0c26a550179cac201fcb3f212b0dd93cd73b35871cbfc` |
| `plague-invader-survival-wars-1-0-38.7z` | `5d21582b7a457fb45472b2df12d7bb411f30dc66224a2a7a12577ce7f0e70744` |
| `idle-survivors-last-stand-1-0-22.xapk` | `5bb583c2dfa64186a23eaab6ab493186cbeb372660ef82631e0eb29dca8f5ba8` |

The XAPK is a ZIP; `install_time_pack.apk` inside it is what the next step needs. More about inputs: [reports/INPUTS.md](../../reports/INPUTS.md) and the README.

```bash
IN=$HOME/pi-inputs; W=$HOME/pi-work; mkdir -p "$W"
python3 -m venv "$W/venv" && . "$W/venv/bin/activate" && pip install py7zr UnityPy
python3 -I tools/extract.py "$IN/plague-invader-survival-wars-1-0-38.7z" "$IN/plague-invader-config.7z" "$W/plague"
unzip -j "$IN/idle-survivors-last-stand-1-0-22.xapk" '*install_time_pack.apk' -d "$W"
python3 -I tools/asset_pack.py extract "$W/install_time_pack.apk" "$W/idle"
luajit tools/merge_client.lua "$W/plague" "$W/idle" "$W/client"
python3 -I tools/ui_table.py "$W/install_time_pack.apk" "$W/client/ui.lua"
python3 -I tools/add_hook.py "$W/client" mod/lua
export PI_WORK="$W/client"
```

`tools/add_hook.py` writes `mod/lua/GuildBattle/`, which is ignored by Git on purpose. An archived commit needs a copy of that folder before its tests run.

**Run**

```bash
bash test/run_all.sh "$PI_WORK" "$PWD/test"              # all cases
bash test/run_all.sh "$PI_WORK" "$PWD/test" phone        # eight walks that press every button
tools/dev/cases.sh "series" "fights arena 2"             # single cases, quick
SEEDS="1 40" tools/dev/cases.sh tough                    # one case over start seeds
SRC=/path/to/old/tree SEEDS="1 40" tools/dev/cases.sh tough
tools/dev/lab.sh 1.15 1 32 /path/to/tree /path/to/tree:n # whole fights: with and without the opponent's orders
python3 -I tools/dev/screen.py "$W/install_time_pack.apk" ChatPlayerInfo
```

Never run two suites with the same `PI_WORK` at once: they share `$PI_WORK/par/`. Do not edit `mod/` while a suite runs on it; copy `mod` and `test` elsewhere and run there.

**A phone build, only on the owner's word:** `tools/build_apk.sh WORK_DIR IDLE_PACK.apk OUT_DIR`. The README lists what it needs; the virtual environment has to be active. The files come out unsigned. The owner signs all splits with one key and installs them over the old app. **Uninstalling deletes the save.** Record commit, input hashes and output hashes.

## 7 · How the code hangs together

[CODEMAP.md](../../CODEMAP.md) leads from a symptom to file, symbol and test. The parts of the ordinary Arena:

| File | Does |
| --- | --- |
| `Arena.lua` | Ladder of 5000, targets, tickets, series, settlement, history. `api.ladder` for the two below |
| `Rivals.lua` | Who the rivals are and what they live through. `S.rivals` |
| `Commander.lua` | The opponent's orders during a fight |
| `RivalPages.lua` | Card, profile, last fights, news |
| `Bots.lua` | Computer teams, gear, power band (`api.reference`, `api.matched`, `api.rivalPower`) |
| `Battle.lua` | Starts a fight and hands every bonus to the engine |
| `Pace.lua` | Fixed step, speeds, the hooks `onStart`, `onStep`, `onLate`, `onClear` |
| `Brain.lua` | How heroes think, `brain.give` and `brain.release` for orders |
| `Prepare.lua`, `Field.lua`, `Hands.lua` | Placing, tiles and arrows, touch |
| `Series.lua` | Buttons of the Arena page |
| `Sight.lua` | Size and transparency of Behemoth and Mecha |
| `Mastery.lua`, `Gear.lua` | Specializations, signature toys, reforging |

Learned the hard way:

- On the phone, reading a missing field of a window object is an error, although plain Lua gives nil. Keep own state of a window in a weak table.
- `api.patchWindows({ name = fn })` runs patches of the game's screens at the first login. The scripts do not exist earlier.
- The save is written whole after every change. Keep new fields small, and call `api.markDirty()`.
- The game answers a successful `ProtoID_ArenaAttack` badly; the arena info is the answer instead.
- The English texts of the game are blank in the simulator. Faction names print empty there.
- Summoned fighters count as heroes for the engine. Whoever judges a fight by the heroes left has to remember who began it.
- Tests that draw opponents from the clock differ from run to run. Use `SEEDS`.

## 8 · History and evidence

- [reports/](../../reports) holds all earlier reports, one per change, copied from `docs/claude-cloud-handoff` (`17aac27`). [CHECKPOINTS.md](../../reports/CHECKPOINTS.md) maps commits to builds up to 18.
- [archive/](archive) holds the earlier handoffs. Their status lines are old.
- [HISTORY.md](../../HISTORY.md) and [AUDIT.md](../../AUDIT.md) are from the first days.
- The owner's two-client audit report is in Indonesian, outside the repository. Its result is Build 19.2.

## 9 · First message for the new session

> Baca `docs/handoff/T3-CODE.md` sampai habis, terus `docs/pvp-expansion/ROADMAP.md`, `NATIVE-UI.md`, dan `BUILD-20.md`. Cek branch `claude/project-thread-phh5oa` sama PR 24. APK gabungan 19.1 sampai 20 udah jadi, gue tes dulu di HP. Jangan merge, jangan bikin APK baru, jangan mulai Build 21 sebelum gue bilang. Laporin dulu ke gue: posisi project sekarang, input private apa yang belum ada di komputer ini, dan satu langkah berikutnya yang lu saranin.
