#!/bin/bash
# runs every simulator test, four at a time, each in its own copy of the folder
export PI_WORK=$1; src=$2
run(){ n=$1; t=$2; shift 2; d=$PI_WORK/par/$n; rm -rf "$d"; mkdir -p "$d"; cp -r "$src" "$d/test"; ln -sfn "$src/../mod" "$d/mod"; cd "$d/test" && rm -rf data; timeout 110 luajit $t.lua "$@" > out.txt 2>&1; rc=$?; L=data/offline_log.txt
{ echo "$n rc=$rc ready=$(grep -c 'offline mod ready' $L) nodiag=$(grep -c 'no diagnostics' $L) fail=$(grep -cE 'FAIL|not found' out.txt) err=$(grep -cE 'ERROR in|lua error' $L)"; grep -E 'FAIL|not found' out.txt | head -5 | cut -c1-220; grep -E -A5 'ERROR in|lua error|no diag' $L | head -12 | cut -c1-220; } > ../sum.txt; }
export -f run; export src
rm -f "$PI_WORK"/par/*/sum.txt
{ for t in login_ui guide phone_bugs campaign story expedition expedition_buffs arena march city bag profile gifts gearsets stats resonance shop_tabs misc battle carrier carrier_nuclear tasks task_events shop mail tower gear progress starup hero_return wish_recruit turnable giant godgun digital_storm map_event mini_game new_modules_ui; do echo "$t $t"; done
  echo "crawl_all crawl_all 2000 0"
  for m in campaign tower hero_campaign story arena expedition march; do echo "fights_$m fights $m 2"; echo "weak_$m fights $m 1 3 20"; done
  echo "mecha_watch mecha 5 hand watch"; echo "mecha_skip mecha 3 hand skip"; echo "mecha_pause mecha 1 hand pause"; echo "mecha_auto mecha 4 auto"
} | xargs -P4 -I{} bash -c 'run {}'
cat "$PI_WORK"/par/*/sum.txt
