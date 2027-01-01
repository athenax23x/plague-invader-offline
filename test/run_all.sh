#!/bin/bash
# runs every simulator test, four at a time, each in its own copy of the folder
# usage: run_all.sh <work directory> <test directory> [phone]; exits 0 only when every case ran and passed
# phone: only the walks that press every button on the strict user interface (some minutes; needs ui.lua, see phone_ui.lua)
export PI_WORK=$1 src=$2; group=$3
[ -d "$PI_WORK" ] && [ -d "$src" ] || { echo "usage: $0 <work directory> <test directory> [phone]"; exit 2; }
# log lines that mean trouble; the ones in known_errors.txt are accepted, only in the case they belong to
export TROUBLE='ERROR in|lua error|no diagnostics|^[0-9:]+ .* failed(:|$)|^[0-9:]+ (hero build error|cannot build hero|(account stats|hero stats|power|after [^:]+): )'
run(){ n=$1; t=$2; shift 2; d=$PI_WORK/par/$n; rm -rf "$d"; mkdir -p "$d"; cp -r "$src" "$d/test"; ln -sfn "$src/../mod" "$d/mod"; cd "$d/test" || return; rm -rf data; timeout "${JOB_TIMEOUT:-110}" luajit $t.lua "$@" > out.txt 2>&1; rc=$?; L=data/offline_log.txt
[ -f $L ] || L=/dev/null
ready=$(grep -c 'offline mod ready' $L); fail=$(grep -cE 'FAIL|not found' out.txt)
new=$(grep -E "$TROUBLE" $L | sed -E 's/^[0-9:]+ //' | grep -vxFf <(sed -n "s/^$n|//p" "$src/known_errors.txt" 2>/dev/null) | sort -u)
case $t in phone|phone_pages|phone_results) new= ;; esac   # these judge the log themselves
why=; [ $rc = 0 ] || why="$why rc=$rc,"; [ "$ready" -gt 0 ] || why="$why mod not ready or no log,"; [ "$fail" = 0 ] || why="$why $fail failed checks,"
[ -z "$new" ] || why="$why new errors: $(head -3 <<< "$new" | cut -c1-220 | tr '\n' ';')"
{ echo "$n rc=$rc ready=$ready nodiag=$(grep -c 'no diagnostics' $L) fail=$fail err=$(grep -cE "$TROUBLE" $L) verdict=${why:+bad}${why:-ok}"; grep -E 'FAIL|not found' out.txt | head -5 | cut -c1-220; grep -E -A5 "$TROUBLE" $L | head -12 | cut -c1-220; } > ../sum.txt; }
export -f run
rm -f "$PI_WORK"/par/*/sum.txt
jobs=$({ for t in login_ui guide phone_bugs campaign story expedition expedition_buffs arena march city bag profile gifts gearsets stats resonance honor_core shop_tabs event_shop misc battle carrier carrier_nuclear tasks task_events shop mail tower gear progress starup hero_return wish_recruit turnable giant godgun digital_storm map_event mini_game new_modules_ui timers premium premium_phase2 hardening; do echo "$t $t"; done
  echo "crawl_all crawl_all 2000 0"
  echo "new_heroes new_heroes"
  echo "behemoth behemoth"
  echo "world_boss world_boss"; echo "world_boss_fights fights world_boss 2"
  echo "events events"; echo "tops tops"; echo "weekly weekly"; echo "events_fights fights hero_photo 3"
  for m in campaign tower hero_campaign story arena expedition march; do echo "fights_$m fights $m 2"; echo "weak_$m fights $m 1 3 20"; done
  echo "game_machine game_machine"
  echo "mecha_watch mecha 5 hand watch"; echo "mecha_skip mecha 3 hand skip"; echo "mecha_pause mecha 1 hand pause"; echo "mecha_auto mecha 4 auto"
  echo "starred_hero_items starred_hero_items"
  echo "campaign_not_held campaign_not_held"
  echo "old_save_quests old_save_quests"
  echo "build9_fixes build9_fixes"
  echo "build10_fixes build10_fixes"
  echo "lineup lineup"
  echo "guild_tech guild_tech"; echo "hero_combo hero_combo"; echo "costume costume"; echo "mastery mastery"; echo "rival_life rival_life"; echo "commander commander"; echo "watch watch"; echo "awaken_paths awaken_paths"; echo "one_path one_path"; echo "sight sight"; echo "hero_effects hero_effects"; echo "all_choices all_choices"
  echo "rivals rivals"; echo "skip skip"; echo "tough tough"
  echo "potential_cap potential_cap"
  echo "hero_bond hero_bond"
  echo "core_discard core_discard"
  echo "milestones milestones"; echo "watch_pick watch_pick"; echo "hero_steps hero_steps"; echo "role_gear role_gear"; echo "lineup_filter lineup_filter"; echo "role_filter role_filter"; echo "limits limits"
  echo "camp_six camp_six"
  echo "mecha_steps mecha_steps"
  echo "upgrades_power upgrades_power"; echo "power_audit power_audit"; echo "power_actions power_actions"
  for k in mid early far new; do echo "stage_skip_$k stage_skip $k"; done
  echo "hero_trash hero_trash"
  echo "afk_fragments afk_fragments"
  echo "second_watch second_watch"
  echo "core_login core_login"; echo "core_login_early core_login early"
  echo "daily_box daily_box"
  echo "vehicle_forms vehicle_forms"
  echo "bots bots"; echo "rival_power rival_power"
  echo "pace pace"; echo "tactical tactical"; echo "fetter_badge fetter_badge"; echo "series series"; echo "series_late series_late"
  echo "bvb bvb"
  echo "arena3 arena3"
  echo "arena3_fights arena3 fights"
  echo "champion champion"
  echo "champion_fights champion fights"
  echo "open_all_new open_all new"; echo "open_all_old open_all old"
  for m in campaign tower hero_campaign story arena expedition march; do echo "first_stage_$m fights $m 1 1 20 new"; done
})
jobs="$jobs"$'\nphone_log phone_log\nphone_pages phone_pages\nphone_results phone_results\nphone_arena phone_arena'
if [ "$group" = phone ]; then
  export JOB_TIMEOUT=${JOB_TIMEOUT:-600}
  jobs=$(for k in "new menu" "mid menu" "max menu" "mid heroes" "max heroes" "new jumps" "mid jumps" "max jumps"; do echo "phone_${k/ /_} phone $k"; done)
fi
names=$(cut -d' ' -f1 <<< "$jobs"); twice=$(sort <<< "$names" | uniq -d)
[ -z "$twice" ] || { for n in $twice; do echo "FAILED $n: listed twice"; done; exit 1; }
xargs -P4 -I{} bash -c 'run {}' <<< "$jobs"
cat "$PI_WORK"/par/*/sum.txt
echo; bad=0; total=0
for n in $names; do total=$((total + 1)); line=$(head -1 "$PI_WORK/par/$n/sum.txt" 2>/dev/null)
  case $line in *" verdict=ok") ;; "$n "*) bad=$((bad + 1)); echo "FAILED $n:${line#* verdict=bad}" ;; *) bad=$((bad + 1)); echo "FAILED $n: no result" ;; esac
done
echo "$total cases, $bad failed"
[ $total -gt 0 ] && [ $bad = 0 ]
