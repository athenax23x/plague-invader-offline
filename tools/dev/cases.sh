#!/bin/bash
# Runs single simulator tests, each in a fresh copy of test/, four at a time. A quick look while working; the verdict that
# counts is test/run_all.sh, which also knows the accepted log lines.
# usage: PI_WORK=... tools/dev/cases.sh "name args" ...          e.g. cases.sh "series" "fights arena 2"
#        SRC=/other/checkout: tests that tree instead            SEEDS="1 20": every case once for each start seed
# Full output: $PI_RUN/<case>/test/out.txt and data/offline_log.txt
: "${PI_WORK:?the merged client, see README.md}"
export PI_WORK SRC=$(cd "${SRC:-$(dirname "$0")/../..}" && pwd) PI_RUN=${PI_RUN:-${TMPDIR:-/tmp}/pi-run}
one(){ seed=$1; set -- $2; name=$1; d=$PI_RUN/$(basename "$SRC")_$(tr ' /' '__' <<< "$*")${seed:+_s$seed}; shift
rm -rf "$d"; mkdir -p "$d"; cp -r "$SRC/test" "$d/test"; ln -sfn "$SRC/mod" "$d/mod"; cd "$d/test" || return; rm -rf data
# the mod starts its dice from the clock: a seed takes the clock's place
[ -z "$seed" ] || sed -i "1i do local o=math.randomseed math.randomseed=function(s) return o(s and s>1e8 and $seed or s) end end" "$name.lua"
timeout "${JOB_TIMEOUT:-580}" luajit "$name.lua" "$@" > out.txt 2>&1
echo "$name $* ${seed:+seed $seed }rc=$? ok=$(grep -c '^ok' out.txt) fail=$(grep -cE 'FAIL|not found' out.txt) $(grep -E 'FAIL|not found|luajit:' out.txt | head -4 | cut -c1-160 | tr '\n' ';') $(grep -E 'ERROR in|lua error|failed(:|$)' data/offline_log.txt 2>/dev/null | sed 's/^[0-9:]* //' | sort -u | head -3 | cut -c1-160 | tr '\n' ';')"; }
export -f one
for c in "$@"; do for s in $([ -n "$SEEDS" ] && seq $SEEDS || echo -); do printf '%s\t%s\n' "${s#-}" "$c"; done; done |
  xargs -d '\n' -P4 -I{} bash -c 'one "${1%%	*}" "${1#*	}"' _ {}
