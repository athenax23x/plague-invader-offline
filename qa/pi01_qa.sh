#!/usr/bin/env bash
# Independent QA / regression harness for PI-01 (test/run_all.sh).
# Runs the target run_all.sh in isolated temporary directories using a synthetic
# luajit shim on PATH so zero game files, APKs, or Drive assets are required.
#
# Usage:
#   bash qa/pi01_qa.sh [path/to/test/run_all.sh]
#
# Exit code:
#   0  if every expectation (healthy control + all negative cases) holds
#   1  if any expectation fails (expected on pre-fix baseline)

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET_SCRIPT="${1:-$SCRIPT_DIR/../test/run_all.sh}"
if [[ ! -f "$TARGET_SCRIPT" ]]; then
  echo "ERROR: target script not found: $TARGET_SCRIPT" >&2
  exit 2
fi
TARGET_SCRIPT="$(cd "$(dirname "$TARGET_SCRIPT")" && pwd)/$(basename "$TARGET_SCRIPT")"

TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/pi01_qa.XXXXXX")"
trap 'rm -rf "$TMP_ROOT"' EXIT

SHIM_BIN="$TMP_ROOT/bin"
mkdir -p "$SHIM_BIN"

cat > "$SHIM_BIN/luajit" <<'EOF'
#!/usr/bin/env bash
script="${1:-}"
shift || true
test_name="${script%.lua}"
arg_str="$*"
job_key="$test_name"
if [[ -n "$arg_str" ]]; then
  job_key="$test_name $arg_str"
fi

mkdir -p data

matches_target() {
  local target="$1"
  [[ "$test_name" == "$target" || "$job_key" == "$target" ]]
}

# Support multi-fault injection via semicolon-separated specs: mode:target
if [[ -n "${PI01_FAULTS:-}" ]]; then
  IFS=';' read -r -a specs <<< "$PI01_FAULTS"
  for spec in "${specs[@]}"; do
    mode="${spec%%:*}"
    target="${spec#*:}"
    if matches_target "$target"; then
      case "$mode" in
        exit42)
          printf 'offline mod ready\n' > data/offline_log.txt
          printf 'synthetic exit 42\n'
          exit 42
          ;;
        exit42_nolog)
          rm -rf data
          printf 'luajit: synthetic syntax error\n' >&2
          exit 42
          ;;
        fail_rc0)
          printf 'offline mod ready\n' > data/offline_log.txt
          printf 'FAIL: synthetic assertion mismatch\n'
          exit 0
          ;;
        notfound_rc0)
          printf 'offline mod ready\n' > data/offline_log.txt
          printf 'widget btnSynthetic not found\n'
          exit 0
          ;;
        errlog_rc0)
          printf 'offline mod ready\nERROR in synthetic handler\n' > data/offline_log.txt
          printf 'ok: synthetic\n'
          exit 0
          ;;
        noready_rc0)
          printf 'boot incomplete\n' > data/offline_log.txt
          printf 'ok: synthetic\n'
          exit 0
          ;;
        nodiag_rc0)
          printf 'offline mod ready\nno diagnostics\n' > data/offline_log.txt
          printf 'ok: synthetic\n'
          exit 0
          ;;
        timeout124)
          printf 'offline mod ready\n' > data/offline_log.txt
          exit 124
          ;;
        *)
          echo "unknown fault mode: $mode" >&2
          exit 99
          ;;
      esac
    fi
  done
fi

# Healthy default behavior
printf 'offline mod ready\n' > data/offline_log.txt
printf 'ok: synthetic %s\n' "$job_key"
exit 0
EOF
chmod +x "$SHIM_BIN/luajit"

PASS_COUNT=0
FAIL_COUNT=0

echo "PI-01 QA target: $TARGET_SCRIPT"
echo "Runtime: bash=${BASH_VERSION}, real_luajit=$(luajit -v 2>&1 || echo missing), timeout=$(timeout --version 2>/dev/null | head -n1 || echo missing)"
echo "---"

run_case() {
  local case_id="$1"
  local expect_rc="$2"   # "zero" or "nonzero"
  local faults="$3"
  local expect_grep="$4" # regex that must appear in runner output (optional)
  local use_bad_src="${5:-0}"

  local work="$TMP_ROOT/$case_id/work"
  local repo="$TMP_ROOT/$case_id/repo"
  local caller_root="$TMP_ROOT/$case_id/caller"
  local caller_cwd="$caller_root/sub"
  mkdir -p "$work" "$repo/mod" "$repo/test" "$caller_cwd"

  local src_arg="$repo/test"
  if [[ "$use_bad_src" == "1" ]]; then
    src_arg="$TMP_ROOT/$case_id/does_not_exist/test"
  fi

  local out_file="$TMP_ROOT/$case_id/runner.out"
  local rc=0
  (
    cd "$caller_cwd" || exit 98
    PATH="$SHIM_BIN:$PATH" PI01_FAULTS="$faults" bash "$TARGET_SCRIPT" "$work" "$src_arg" > "$out_file" 2>&1
  ) || rc=$?

  local ok=1
  local reason=""

  if [[ "$expect_rc" == "zero" && "$rc" -ne 0 ]]; then
    ok=0
    reason="expected rc=0, got rc=$rc"
  elif [[ "$expect_rc" == "nonzero" && "$rc" -eq 0 ]]; then
    ok=0
    reason="FALSE PASS: expected nonzero rc, got rc=0"
  fi

  if [[ -e "$caller_cwd/out.txt" || -e "$caller_cwd/data" || -e "$caller_root/sum.txt" ]]; then
    ok=0
    if [[ -n "$reason" ]]; then reason="$reason; "; fi
    reason="${reason}CWD LEAK: wrote out.txt, data/, or ../sum.txt outside sandbox"
  fi

  if [[ -n "$expect_grep" ]]; then
    if ! grep -Eq "$expect_grep" "$out_file"; then
      ok=0
      if [[ -n "$reason" ]]; then reason="$reason; "; fi
      reason="${reason}missing expected diagnostic matching /$expect_grep/"
    fi
  fi

  local sum_note=""
  if [[ -n "$expect_grep" ]] && grep -Eq "$expect_grep" "$out_file"; then
    sum_note="id_in_out=yes"
  elif [[ -n "$expect_grep" ]]; then
    sum_note="id_in_out=no"
  else
    sum_note="jobs=$(grep -c ' rc=' "$out_file" 2>/dev/null || true)"
  fi

  if [[ "$ok" -eq 1 ]]; then
    PASS_COUNT=$((PASS_COUNT + 1))
    printf 'PASS %-24s runner_rc=%-3s %s\n' "$case_id" "$rc" "$sum_note"
  else
    FAIL_COUNT=$((FAIL_COUNT + 1))
    printf 'FAIL %-24s runner_rc=%-3s %s | %s\n' "$case_id" "$rc" "$sum_note" "$reason"
  fi
}

# 0. Healthy control (all jobs return rc=0, ready=1, nodiag=0, fail=0, err=0)
run_case "healthy_control"       "zero"    ""                                                ""
# 1. Single job exits 42 with normal log and no FAIL text
run_case "exit_42_with_log"      "nonzero" "exit42:gear"                                     "gear rc=42"
# 2. Single job exits 42 before creating data/offline_log.txt
run_case "exit_42_no_log"        "nonzero" "exit42_nolog:login_ui"                           "login_ui rc=42"
# 3. Single job exits 0 but prints FAIL
run_case "fail_text_rc0"         "nonzero" "fail_rc0:tasks"                                  "tasks .*fail=1"
# 4. Single job exits 0 but prints 'not found'
run_case "not_found_rc0"         "nonzero" "notfound_rc0:shop"                               "shop .*fail=1"
# 5. Single job exits 0 but logs 'ERROR in'
run_case "log_error_rc0"         "nonzero" "errlog_rc0:carrier"                              "carrier .*err=1"
# 6. Single job exits 0 with missing 'offline mod ready'
run_case "missing_ready_rc0"     "nonzero" "noready_rc0:tower"                               "tower .*ready=0"
# 7. Single job exits 0 with 'no diagnostics'
run_case "nodiag_rc0"            "nonzero" "nodiag_rc0:mail"                                 "mail .*nodiag=1"
# 8. Simulated timeout (exit 124) on parameterized job
run_case "timeout_124"           "nonzero" "timeout124:fights campaign 2"                    "fights_campaign rc=124"
# 9. Early failure masked by all later jobs passing
run_case "early_fail_masked"     "nonzero" "exit42:login_ui"                                 "login_ui rc=42"
# 10. Two simultaneous failures (exit 42 + FAIL text) both reported
run_case "multi_fault"           "nonzero" "exit42:arena;fail_rc0:giant"                     "arena rc=42"
# 11. Invalid source directory (no valid run possible, no caller CWD leak)
run_case "missing_src_dir"       "nonzero" ""                                                "" 1

mf_out="$TMP_ROOT/multi_fault/runner.out"
if [[ -f "$mf_out" ]] && grep -Eq "giant .*fail=1" "$mf_out"; then
  echo "INFO multi_fault also identified giant fail=1"
else
  echo "WARN multi_fault missed giant fail=1"
fi

nl_out="$TMP_ROOT/exit_42_no_log/runner.out"
if [[ -f "$nl_out" ]] && grep -q "No such file or directory" "$nl_out"; then
  echo "INFO exit_42_no_log leaked grep stderr ('No such file or directory') into summary"
fi

real_rc=0
timeout 5 luajit -e 'os.exit(42)' > /dev/null 2>&1 || real_rc=$?
echo "INFO real_luajit_exit42_rc=$real_rc"

echo "---"
echo "QA SUMMARY: pass=$PASS_COUNT fail=$FAIL_COUNT total=$((PASS_COUNT + FAIL_COUNT))"
if [[ "$FAIL_COUNT" -gt 0 ]]; then
  exit 1
fi
exit 0
