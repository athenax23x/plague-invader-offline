# Acceptance checks · Hybrid Tactical Combat

Use with [the master prompt](MASTER-PROMPT.md). These are proposed checks. No new gameplay test has been run for this documentation change.

## Reproduce before changing behavior

- Record source SHA, input version, environment, simulation step, RNG seed and actual FPS. Use the [input guide](https://github.com/athenax23x/plague-invader-offline/blob/docs/claude-cloud-handoff/reports/INPUTS.md) with isolated disposable work directories. Private files stay outside Git.
- The [Build 17 report](https://github.com/athenax23x/plague-invader-offline/blob/17aac27/reports/BATTLE-FIXES-be48682.md) recorded 124/126 Linux simulator cases passing. Recheck `bots` and `tough` on the selected baseline. Treat prior failure explanations as hypotheses to verify. The report did not verify Android.
- The [older PvP audit](https://github.com/athenax23x/plague-invader-offline/blob/17aac27/reports/PVP-AUDIT-8ca4c74.md) saw different winners in 12 of 24 seeded fights at 30 versus 60 FPS. Reproduce on the selected source before attributing any difference to this feature.
- Begin with the applicable cases in `test/skip.lua`, `test/arena.lua`, `test/arena3.lua` and `test/tough.lua`. Confirm test paths on the selected branch. Use WORKPLAN.md for wider coverage. Never drop an assertion to make a case pass. Standalone runner and save checks cannot verify a battle.

## Timing matrix

Freeze both teams, gear, skills, bot scouting state, initial RNG and commands. First run at 1× with no commands or inspection. Repeat the exact same case to detect background variability. Run the same seed bank at 30 and 60 FPS. Within each FPS, compare each supported speed against 1×. Test repeated mid-fight speed changes as well. Replay commands by simulation tick, not wall time. Track the winner, first death, cast order, watch activation, Behemoth arrival, timeout, remaining HP and first divergent event. Report paired differences and number of cases tested.

| Case | Pass condition |
| --- | --- |
| Base speed | A 48-second simulation takes approximately 64 real seconds at 0.75× without loading, pauses or cinematic effects. At 0.5× it takes about 96. Original 1× remains selectable. |
| Fairness | At fixed FPS, changing display speed alone leaves the outcome and material event sequence unchanged for the same seed and input. Report cross-FPS variation separately. Keep unresolved timing discrepancies experimental. |
| Full pause | During 10 seconds of wall time, game timers, AI, CP, energy, cooldowns, buffs, projectiles and both teams remain frozen. UI responds. Resume has no catch-up burst. |
| Tactical slow | Ten real seconds at 0.1× advance about one simulation second. A cinematic cannot unpause, stack or overwrite the base speed. |
| State transitions | Test cancel, hero death, round change, app background and resume, quit, timeout, victory, defeat and a following PvE battle. No stale overlays, queued commands, altered PvE tempo or unintended Auto overrides. |
| Skip | Test both an immediately resolvable case and an uncertain result through the existing rush path. Check Skip All, round transitions, exactly one reward and restored preference on the next fight. |

## Controls and later phases

- A3 and B2 — Move a tank toward a healer on legal ground. Observe travel, collision and unchanged CP. Repeat under stun, with an invalid location and a target that dies before resume. No phantom effect or stored invalid command.
- B2 and E3 — Issue Focus Fire, double tap, then try insufficient CP. Compare both sides' cost, cooldown, target validation and rejection behavior. Confirm a bot cannot react to preview changes while paused.
- C3 and F3 — Select a unit during a cinematic. Pinch, pan, return to Auto, kill the tracked target, disable each camera option independently and reset. Verify screen-to-world targeting after zoom. Test with UI hidden and a way to restore it.
- D3 — Try to swap a watch mid-round, between rounds and after locking. Validate series restart, interruption and recovery. Check no duplicated item, changed prior-round snapshot, double settlement or mutation of an unrelated team.

## Short Android playtest

1. Watch at 0.75×. Tap the healer and identify its attacker. Dismiss the panel and watch at normal 1×.
2. Pause. Preview a legal tank move. Resume and check actual travel and CP. Use this step only once individual controls are available.
3. Switch selection to 0.1×, hold an ultimate until an enemy shield expires, then release it if legal. Try one team order.
4. Restore Full Auto, use Skip and enter another battle. Check the saved speed, camera, selection and pending orders.
5. Watch one full unattended fight with optional effects disabled. Confirm that no mandatory input interrupts it.

## Return a usable checkpoint

Report base and candidate SHAs, branch, scope, inputs, before/after counts, first divergence, known failures, new regressions, rollback method and next action. Use PASS, FAIL, BLOCKED or NOT RUN for each of simulator, independent QA and physical Android. Mark unavailable gestures and camera checks honestly. Keep raw traces private.
