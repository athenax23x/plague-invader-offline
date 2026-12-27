> **Archive.** Copied, links adjusted, from branch `qa/pi-01-report`. Start with [T3-CODE.md](../T3-CODE.md).

# PI-01 Independent QA Report

**PI-01 · Antigravity (independent QA / auditor) · `b830cca` → `395eab9933e2038fd0e1906a8fdf59238aad915a` (PR #1, `claude/pi-01-runner-status`) · synthetic `luajit` shim + Game 1.0.38 scripts (`main.lua.txt` sha256 `4d68533f077a06a6afe4b98ea175561a97b63809f27bc7d325a99fccf71fec8b`) · before: 1/12 QA pass (10 false passes + 1 CWD leak) → after: 12/12 QA pass, 20/20 `runner_check.sh`, 57/57 real-game suite PASS**

- **Environment:** Linux · `bash=5.2.21(1)-release` · `LuaJIT 2.1.1703358377` · `timeout (GNU coreutils) 9.4`.
- **Branches untouched:** `main` (`b830cca`) and `claude/pi-01-runner-status` (`395eab9933e2038fd0e1906a8fdf59238aad915a`) were not modified.
- **Reproducible QA harness:** `qa/pi01_qa.sh` (synthetic only; requires zero game files, APKs, or Drive assets). Run with:
  ```bash
  bash qa/pi01_qa.sh path/to/test/run_all.sh
  ```

## Before → After Comparison

### Independent synthetic suite (`qa/pi01_qa.sh`)

| Case | Baseline (`b830cca`) | PR #1 (`395eab9`) | Notes |
| --- | --- | --- | --- |
| `healthy_control` | PASS (`rc=0`, `jobs=57`) | PASS (`rc=0`, `jobs=57`) | All 57 enumerated jobs pass |
| `exit_42_with_log` | FAIL (`rc=0`, false pass) | PASS (`rc=1`, `gear rc=42`) | Non-zero exit propagated & identified |
| `exit_42_no_log` | FAIL (`rc=0`, false pass + `grep` stderr leak) | PASS (`rc=1`, `login_ui rc=42`) | Missing log guarded cleanly (`L=/dev/null`) |
| `fail_text_rc0` | FAIL (`rc=0`, false pass) | PASS (`rc=1`, `tasks ... fail=1`) | Text failure caught despite `rc=0` |
| `not_found_rc0` | FAIL (`rc=0`, false pass) | PASS (`rc=1`, `shop ... fail=1`) | `not found` caught despite `rc=0` |
| `log_error_rc0` | FAIL (`rc=0`, false pass) | PASS (`rc=1`, `carrier ... err=1`) | Unlisted error caught despite `rc=0` |
| `missing_ready_rc0` | FAIL (`rc=0`, false pass) | PASS (`rc=1`, `tower ... ready=0`) | Missing `offline mod ready` caught |
| `nodiag_rc0` | FAIL (`rc=0`, false pass) | PASS (`rc=1`, `mail ... nodiag=1`) | `no diagnostics` caught |
| `timeout_124` | FAIL (`rc=0`, false pass) | PASS (`rc=1`, `fights_campaign rc=124`) | Simulated timeout caught on parameterized job |
| `early_fail_masked` | FAIL (`rc=0`, false pass) | PASS (`rc=1`, `login_ui rc=42`) | Early failure not masked by passing later jobs |
| `multi_fault` | FAIL (`rc=0`, false pass) | PASS (`rc=1`, `arena rc=42` + `giant fail=1`) | Both failures reported |
| `missing_src_dir` | FAIL (`rc=1`, **CWD leak**) | PASS (`rc=2`, clean `cwd`) | `b830cca` leaked `data/`, `out.txt`, `../sum.txt` due to `;` after `cd` |

- **Totals:** Baseline `pass=1 fail=11 total=12` · PR #1 `pass=12 fail=0 total=12`.

### Additional checks on clean detached worktree of PR #1 (`395eab9`)

| Check | Result | Detail |
| --- | --- | --- |
| `test/runner_check.sh` | **PASS** | `20/20 ok` |
| Full real-game suite **without** `mod/lua/GuildBattle` | **FAIL (expected, caught loudly)** | `rc=1`, `57 cases, 57 failed` (`Server` nil in `crawl.lua:273`) |
| Full real-game suite **with** `mod/lua/GuildBattle` copied | **PASS** | `rc=0`, `57 cases, 0 failed`; only the 5 exact entries in `test/known_errors.txt` fired (`arena` `err=1`, `crawl_all` `err=3`, `fights_expedition` `err=1`, `weak_expedition` `err=1`) |
| Android / device | **NOT RUN** | Runner-only change; no Android/game code touched |

## Root Causes Confirmed Fixed in PR #1

1. **Always-green exit status (`test/run_all.sh`):** Fixed via per-case `verdict=ok|bad`, missing/duplicate checks, `FAILED <case>: <reason>` reporting, and final `[ $total -gt 0 ] && [ $bad = 0 ]`.
2. **Unsafe `cd` fallthrough (`test/run_all.sh:4`):** Fixed via argument validation (`exit 2`) and `cd "$d/test" || return`.
3. **Missing log `grep` stderr leak:** Fixed via `[ -f $L ] || L=/dev/null`.

## Ruled Out

- `luajit` / `timeout` swallowing exit codes (`timeout 5 luajit -e 'os.exit(42)'` returned `42`).
- Child summaries dropping failure identifiers (all 10 fault-injected jobs surfaced in baseline output).
- Game-asset dependency for reproducing PI-01 (reproduces completely with synthetic inputs).

## Non-Blocking Notes (Outside PI-01 Scope)

- `test/harness.lua:53` runs `find <root> -type f` without `-L`, so symlinking untracked `mod/lua/GuildBattle` into a fresh worktree skips it; copying it works.
- The 5 entries in `test/known_errors.txt` are preserved baseline failures (not claimed harmless); triage remains under `PI-04B` / `PI-04C`.

## Verdict & Next Action

- **QA Verdict for PR #1 (`395eab9933e2038fd0e1906a8fdf59238aad915a`):** **PASS** (simulator/runner checks).
- **Next action:** Owner decides on merging PR #1 (`claude/pi-01-runner-status` → `main`).
