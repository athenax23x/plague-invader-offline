#!/bin/bash
# Compares two states of the mod over the same Arena fights (lab.lua), four at a time.
# usage: PI_WORK=... tools/dev/lab.sh SHARE FROM TO TREE[:n] ...       TREE holds mod/ (a copy: do not edit it while this
#        runs), ":n" switches the opponent's commander off             e.g. lab.sh 1.15 1 32 /tmp/old /tmp/new /tmp/new:n
# margin: life the player's team has left minus the other one's. With 32 fights only gaps above two se mean anything.
: "${PI_WORK:?the merged client, see README.md}"
export PI_WORK HERE=$(cd "$(dirname "$0")/../.." && pwd) PI_RUN=${PI_RUN:-${TMPDIR:-/tmp}/pi-run}
export share=$1; from=$2; to=$3; shift 3
part(){ tree=${1%:n}; off=; [ "$1" = "$tree" ] || off=n; d=$PI_RUN/lab_$(tr '/:' '__' <<< "$1")@$2; rm -rf "$d"; mkdir -p "$d"; cp -r "$HERE/test" "$d/test"
cp "$HERE/tools/dev/lab.lua" "$d/test/"; ln -sfn "$(realpath "$tree")/mod" "$d/mod"; cd "$d/test" || return; rm -rf data; timeout 300 luajit lab.lua "$2" "$3" "$share" $off > lab.txt 2>&1; }
export -f part
for t in "$@"; do for p in $(seq "$from" 4 "$to"); do e=$((p + 3)); echo "$t $p $((e < to ? e : to))"; done; done | xargs -P4 -L1 bash -c 'part "$@"' _
for t in "$@"; do
  cat "$PI_RUN/lab_$(tr '/:' '__' <<< "$t")"@*/test/lab.txt | awk -v t="$t" -F'\t' '/^Z/{split($3,b," "); n++; d=b[1]-b[2]; s+=d; q+=d*d; o+=b[3]; if(d>0)w++}
    END{if(!n){print t " no fights, see lab.txt"; exit} printf "%s fights=%d won=%d margin=%.3f (se %.3f) orders=%.1f\n",t,n,w,s/n,sqrt((q/n-(s/n)^2)/n),o/n}'
done
