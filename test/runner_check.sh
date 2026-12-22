#!/bin/bash
# PI-01: does run_all.sh notice every kind of failure? Uses a stand-in for luajit, so no game files are needed.
# usage: test/runner_check.sh [runner to check]
here=$(cd "$(dirname "$0")" && pwd); runner=$(realpath "${1:-$here/run_all.sh}")
tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat > "$tmp/bin/luajit" <<'EOF'
#!/bin/bash
# one job (FAKE_JOB) misbehaves as FAKE_MODE says, all others are healthy
job=$(basename "$(dirname "$PWD")"); mode=healthy; [ "$job" = "$FAKE_JOB" ] && mode=$FAKE_MODE
log(){ echo "12:00:00 $1" >> data/offline_log.txt; }
mkdir -p data; echo "ok   something"
[ $mode = nolog ] && { rm -rf data; exit 0; }
[ $mode = notready ] && { log "offline mod start"; exit 0; }
log "offline mod ready"
case $mode in
    exit42) exit 42 ;;
    crash) kill -SEGV $$ ;;
    hang) exec sleep 30 ;;
    fail) echo "FAIL something (nil)" ;;
    notfound) echo "button not found" ;;
    module) log "module Offline/Gear failed: gear.lua:1: boom" ;;
    handler) log "handler ProtoID_X failed: gear.lua:1: boom" ;;
    nodiag) log "no diagnostics: boom" ;;
    error) log "ERROR in InitWind WndNew: new.lua.txt:1: boom" ;;
    known) log "lua error: known.lua.txt:20: old problem" ;;
    otherline) log "lua error: known.lua.txt:21: old problem" ;;
    othertext) log "lua error: known.lua.txt:20: old problem, and more" ;;
    knownplus) log "lua error: known.lua.txt:20: old problem"; log "lua error: new.lua.txt:1: boom" ;;
    vanish) rm -rf "$(dirname "$PWD")" ;;
esac
exit 0
EOF
chmod +x "$tmp/bin/luajit"
nr=0
# four checks at a time; the results are printed in order at the end
# expect <0 or 1> <what> <job> <mode> [text the output must contain] [runner]
expect(){ nr=$((nr + 1)); check "$tmp/$(printf %02d $nr)" "$@" & [ $((nr % 4)) = 0 ] && wait; }
check(){ local dir=$1; shift; mkdir -p "$dir/work" "$dir/repo/test" "$dir/repo/mod"
    printf '# a comment\narena|lua error: known.lua.txt:20: old problem\n' > "$dir/repo/test/known_errors.txt"
    FAKE_JOB=$3 FAKE_MODE=$4 JOB_TIMEOUT=2 PATH="$tmp/bin:$PATH" bash "${6:-$runner}" "$dir/work" "$dir/repo/test" > "$dir/out" 2>&1
    local rc=$?; [ $rc -ne 0 ] && rc=1
    if [ $rc = "$1" ] && { [ -z "$5" ] || grep -qE -- "$5" "$dir/out"; }; then echo "ok   $2"
    else echo "FAIL $2 (runner exit $rc, wanted $1${5:+, output must show: $5})"; fi > "$dir/result"; }

expect 0 "healthy run" - healthy
expect 0 "known error in its own case" arena known
expect 1 "process exits 42" login_ui exit42 'FAILED login_ui:.*rc=42'
expect 1 "process crashes" login_ui crash 'FAILED login_ui:.*rc=139'
expect 1 "process hangs" login_ui hang 'FAILED login_ui:.*rc=124'
expect 1 "FAIL line" login_ui fail 'FAILED login_ui:'
expect 1 "not found line" login_ui notfound 'FAILED login_ui:'
expect 1 "log missing" login_ui nolog 'FAILED login_ui:'
expect 1 "mod never ready" login_ui notready 'FAILED login_ui:'
expect 1 "diagnostics missing" login_ui nodiag 'FAILED login_ui:'
expect 1 "module does not load" login_ui module 'FAILED login_ui:.*Offline/Gear'
expect 1 "request handler fails" login_ui handler 'FAILED login_ui:.*ProtoID_X'
expect 1 "new error in the log" login_ui error 'FAILED login_ui:.*new.lua.txt:1'
expect 1 "known error in another case" city known 'FAILED city:.*known.lua.txt:20'
expect 1 "known text at another line" arena otherline 'FAILED arena:.*known.lua.txt:21'
expect 1 "known line with another text" arena othertext 'FAILED arena:.*and more'
expect 1 "new error beside a known one" arena knownplus 'FAILED arena:.*new.lua.txt:1'
expect 1 "case leaves no summary" login_ui vanish 'FAILED login_ui:'
sed 's/ login_ui guide / login_ui login_ui guide /' "$runner" > "$tmp/twice.sh"
expect 1 "case listed twice" - healthy 'FAILED login_ui: listed twice' "$tmp/twice.sh"
sed 's/ login_ui guide / no_such_test guide /' "$runner" > "$tmp/typo.sh"
expect 1 "case without a script" no_such_test exit42 'FAILED no_such_test:' "$tmp/typo.sh"
wait
cat "$tmp"/*/result
[ "$(cat "$tmp"/*/result | grep -c '^ok ')" = $nr ]
