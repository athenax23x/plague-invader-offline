# Plague Invader Offline

Private Android project for personal offline play. A local server handles game requests on the device. This repository contains project code, Android support tools and simulator tests. Original game assets are stored separately.

**New here?** Read [the current handoff](docs/handoff/T3-CODE.md): state, rules, workflow and setup.

**Working on a bug?** Start with [AGENTS.md](AGENTS.md), then read the matching row in [TASKS.md](TASKS.md#active-queue). Look up its symbol and test in [CODEMAP.md](CODEMAP.md). You can skip setup and history when reviewing a small diff.

| Need | Reference |
| --- | --- |
| Who fixes, tests and decides | [Shared instructions](AGENTS.md) and [Claude entry point](CLAUDE.md) |
| Which bug to investigate | [Active queue](TASKS.md#active-queue) |
| Which code to open | [Symptom index](CODEMAP.md#symptom-index) |
| How to hand off or verify a fix | [Workflow](WORKPLAN.md) |
| Evidence from the repository review | [Audit](AUDIT.md) |
| Previous checklists and crawl results | [Historical record](HISTORY.md) |

## Status at the reviewed revision

Reviewed [8d679e5](https://github.com/athenax23x/plague-invader-offline/commit/8d679e5ebd1d5b32a037c8b0493c76158ea8c460) on 22 December 2026. The shared workflow is active. The findings below describe the reviewed revision and do not imply runtime fixes.

- **Present in source** are the main loop, recruitment, hero collection and progression, gear, shops, tasks, towers, bot arena, city, campaigns, expedition, Polar March, Wish Recruit, Hero Return and Titan Core. Presence in source does not establish device readiness.
- **Still pending** are IDs 78, 99, 105, 107, 108, 119, 130, 131, 153 and 155. The MiniGame module exists, but its current test removes a timer. See [the system inventory](HISTORY.md#pending-systems).
- **Outside the personal offline scope** are real payments, multiplayer communication and external online services.
- **Phone evidence** covers the main menu, recruitment and hero display on Build 3. Build 4 recorded fixes for a black screen and blank faction cards. The reviewed revision still needs a device report.

## Private inputs

Open the restricted [Plague folder on Google Drive](https://drive.google.com/drive/folders/1gxk_1iC_LsdBWQio0VZgcJF_zR0tWpFk) with an authorized account. Only the owner's permission was visible in the folder metadata. GitHub access does not grant Drive access. Claude Code and Antigravity must each check access from their own workspace.

| File | Bytes | Use or identification |
| --- | ---: | --- |
| `plague-invader-survival-wars-1-0-38.7z` | 3,573,953 | Lua bundle according to the project notes |
| `plague-invader-config.7z` | 4,969,024 | Configuration bundle according to the project notes |
| `config.arm64_v8a.apk` | 117,343,559 | ARM64 split. Matching base unconfirmed. |
| `com.anotherworld.android.Asli.apk` | 27,418,554 | Labeled as original. Provenance unverified. |
| `com.anotherworld.android.apk` | 27,424,159 | Distinct base candidate with a standard filename |
| `com.anotherworld.android_6eaf026_unsigned.apk` | 27,426,178 | Labeled as an unsigned artifact from an earlier revision |

Sizes and [SHA-256 values](SHA256SUMS.txt) come from Drive metadata on 22 December 2026. The three base candidates have different hashes. Verify provenance, version, signing information and split compatibility before selecting one. No APK has been verified as a build of the reviewed SHA. The old names `AyuGram.7z` and `List_Bundle.7z` were absent from this folder. Their relationship to the loose APKs is unconfirmed.

### Check only the inputs you need

Static review and synthetic runner controls require no game assets. Keep authorized inputs outside the checkout. Compare local hashes with the manifest for the relevant files. Stop the affected check on a mismatch. Mark missing prerequisites BLOCKED and continue independent work.

```bash
INPUTS="$HOME/pi-inputs"
(cd "$INPUTS" && sha256sum plague-invader-config.7z plague-invader-survival-wars-1-0-38.7z)
```

Drive is the primary location. If the owner authorizes distribution to all repository readers, [private release assets](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases) are an optional alternative for permitted files under 2 GiB each. Test access with a small harmless file first. [Issue and PR attachments](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/attaching-files) have a 25 MB general file limit and do not list .7z archives. No release was observed during the review.

## Repository layout

| Path | Contents |
| --- | --- |
| `mod/lua/Offline/` | Boot, Server, Save, Diag and 26 registered modules at the baseline |
| `test/` | LuaJIT simulator, engine and UI substitutes, regression cases and suite runner |
| `android/offline/` | Android installation support and diagnostic logs |
| `tools/` | Input preparation, inspection and build tools |

## Simulator

Use a dedicated Linux checkout with Python 3, LuaJIT, Bash, GNU timeout and xargs. Start at the repository root with the two verified bundles. Use a new work directory for each input version. These commands describe the existing project setup. The full simulator was not run during the documentation review.

```bash
python3 -m venv "$HOME/.venvs/pi-offline"
. "$HOME/.venvs/pi-offline/bin/activate"
python3 -m pip install py7zr UnityPy
INPUTS="$HOME/pi-inputs"
export PI_WORK="$PWD/work"
python3 -I tools/extract.py "$INPUTS/plague-invader-survival-wars-1-0-38.7z" "$INPUTS/plague-invader-config.7z" "$PI_WORK"
```

The mod runs on the client of Idle Survivors with the campaign of Plague Invader. Make that client from `install_time_pack.apk` of Idle Survivors 1.0.22 (inside its XAPK) and use it as `PI_WORK` for every test:

```bash
python3 -I tools/asset_pack.py extract "$INPUTS/install_time_pack.apk" "$PWD/work-idle"
luajit tools/merge_client.lua "$PI_WORK" "$PWD/work-idle" "$PWD/work-client"
export PI_WORK="$PWD/work-client"
python3 -I tools/ui_table.py "$INPUTS/install_time_pack.apk" "$PI_WORK/ui.lua"
```

The last command needs UnityPy and writes the names and layout of the game's own screens for the strict user interface (`test/phone_ui.lua`). The file stays out of Git.

Check extraction counts and errors before preparing the local test copy. For a battle regression, the existing setup uses the following commands.

```bash
python3 -I tools/add_hook.py "$PI_WORK" mod/lua
(cd test && luajit battle.lua)
```

Choose a targeted test using the code map. Run the wider suite when the [impact table](WORKPLAN.md#verification-by-impact) calls for it. The runner clears prior case directories under `PI_WORK/par/`. Never share that directory across concurrent runs. Confirm it is disposable first.

```bash
test/run_all.sh "${PI_WORK:?Set PI_WORK to a dedicated test directory}" "$PWD/test"
```

Before a phone build, also run the walks that press every button on the strict user interface, for a new, a middle and a finished account. They take some minutes. An unknown message fails the walk; the accepted ones and their reasons are in [test/phone_known.txt](test/phone_known.txt).

```bash
test/run_all.sh "${PI_WORK:?Set PI_WORK to a dedicated test directory}" "$PWD/test" phone
```

At the reviewed SHA, the runner schedules 58 executions across 42 scripts. Run hero_screen.lua and crawl_live.lua separately when applicable. The runner exits 0 only when every case ran and passed. Otherwise it prints one `FAILED <case>: <reason>` line per case and exits 1. Errors listed in [test/known_errors.txt](test/known_errors.txt) are accepted only in the named case and with the exact text, and they still need classification (PI-04C). `test/runner_check.sh` checks the runner itself and needs no game files. Read the crawl report separately.

## Android and save data

Only build for a phone at the owner's request from an identified main commit. Record the SHA, input versions and artifact hashes. `tools/build_apk.sh WORK_DIR IDLE_PACK.apk OUT_DIR` expects the extracted Plague Invader files and a validated APK pair in `WORK_DIR/apk/`, smali libraries in `jars/`, Android and dalvik-dx dependencies in `build/m2/` and a compatible toolchain. Its outputs are unsigned.

The phone gets three files: the two APKs from `OUT_DIR` and the asset pack of Idle Survivors, which takes the place of Plague Invader's own `install_time_pack.apk`. Replace `AndroidManifest.xml` in a copy of that pack with `OUT_DIR/pack/AndroidManifest.xml`, then sign all three with one key and install them together. The app and the pack only work as a pair: a build made before this change needs Plague Invader's pack, and its scripts folder must first be free of the client files this build puts there. An installer from this change on removes them itself.

Uninstalling can erase `offline_save.lua`. Verify an independent backup before a device test. A single .bak file may be insufficient. Follow the [phone checklist](WORKPLAN.md#phone-checklist). Use the LOG button or `Download/PlagueOffline/` for diagnostics and redact sensitive details.

Keep APKs, archives, extracted assets, raw logs, player saves, virtual environments, tokens and signing keys out of Git. Inspect the staged file list because the current ignore rules do not cover every local file.
