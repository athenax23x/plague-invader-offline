#!/bin/bash
# runs every simulator test at the same time, each in its own copy of the folder
export PI_WORK=$1; src=$2
run(){ d=$PI_WORK/par/$1; rm -rf "$d"; mkdir -p "$d"; cp -r "$src" "$d/test"; ln -sfn "$src/../mod" "$d/mod"; cd "$d/test" && rm -rf data; timeout 110 luajit $1.lua ${@:2} > out.txt 2>&1; rc=$?; L=data/offline_log.txt
{ echo "$1 rc=$rc ready=$(grep -c 'offline mod ready' $L) nodiag=$(grep -c 'no diagnostics' $L) fail=$(grep -cE 'FAIL|not found' out.txt) err=$(grep -cE 'ERROR in|lua error' $L)"; grep -E -A5 'ERROR in|lua error|no diag' $L | head -12 | cut -c1-220; } > ../sum.txt; }
for t in login_ui guide phone_bugs campaign story expedition arena march misc battle tasks shop mail tower gear progress starup; do run $t & done; run crawl_all 2000 0 & wait
cat $PI_WORK/par/*/sum.txt
