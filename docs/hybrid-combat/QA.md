# Acceptance checks · Hybrid Tactical Combat

Use with [the master prompt](MASTER-PROMPT.md). The checks below are proposed acceptance criteria. Synthetic probes are identified separately. They cannot establish phone behavior.

## First checkpoint · Separate the effects of placement and manual aim

Use the same match seed, arena, five heroes, levels, gear, active faction bonuses, combat rate and locked opponent for all runs. The same fixture should give repeatable results. Run these comparisons before adding any joystick controls.

1. **Placement only.** Auto skills on. Start the same assassin on opposite legal flanks with all other positions held fixed. Verify actual world positions after entrance and at the first targeting tick. Compare path, time to contact and actual victim in a fixture where both choices are meaningful. An initial model offset erased on the next tick fails. No hidden stat modifiers.
2. **Aim only.** Keep positions identical. Compare an Auto cast with two legal Manual choices at the same simulation time. Record caster, skill ID, selected target or point, actual recipient, HP or status change, cooldown and resource spend. Check the same skill can be held and canceled without spending. Test a support choosing the higher-HP ally and an assassin choosing between two backliners.
3. **Formation integrity.** Verify swap, invalid drop, double occupancy, portrait identity, faction badges and actual bonuses, round retry, BO3 intermission, prior saves, mirror orientation and untouched PvE. Auto must finish unattended. Confirm no grid after start, no idle menu over the battlefield and no manual skill fired by AI.
4. **Release evidence.** Show the same Android encounter before and after each single change. Report simulation-only evidence separately. No forced win, hidden attack bonus or fabricated hit.

## Further tests for advanced control


Run the following tests on the integrated client. A mock can exercise command state, but cannot establish native action, motion, damage, healing or Android touch fidelity. Compare the same starting positions, gear, RNG and time of command. Record selected unit IDs, actual recipients and timing. Use a fixed opponent first, then repeat against the live opposing AI. Do not disable enemy skills, damage or crowd control for the final acceptance run.

| Test | Required evidence |
| --- | --- |
| Legacy Auto | No interaction required, no planning pause, matching baseline at the same rate and seed. Verify no manual orders or UI leak into the next round or PvE. |
| First decision | Lock formation before combat. No movement before Start. Basic movement and attacks resume on Start. Verify mixed per-skill overrides independently. |
| Assassin left vs right | Two runs varying only the chosen legal backliner. Inspect actual landing point and target-specific effect. A changed crosshair with the original victim fails. Include a target that dies during approach. |
| Shooter under pressure | Ignore the closer tank for at least three legal attacks on the selected target. Sidestep, switch to another hero and return. Verify recorded attack recipients, natural cadence, range and lock. Repeat with taunt, expiration and explicit cancellation. |
| Chosen heal | Two injured allies in legal range. Select the higher-HP ally. Verify who actually receives the single-target heal, HP delta, cost and cooldown. Repeat with an invalid recipient. Do not silently select the lowest ally. |
| Independent skills | Reserve a Manual active skill while another runs automatically. Check a basic attack cannot consume the reserve. Use the reserved skill once. Preserve passive triggers. |
| Queued play | Move then cast on one ally and retarget a second while paused. Resume together. Check order, cancellation, a failed prerequisite and no double spend. |
| Possession | Steer a hero away from its previous route, release, switch and return. Verify real displacement and no rubber-banding. The other four allies retain their instructions. |
| Spatial rules | Test a committed area attack with early and late evasions, a tracking exception and a verified interruptible cast. For a new intercept rule, compare a blocker in and out of the projectile path, including a piercing exception. |

Report capability per hero and skill as verified on Android, observed in simulation, blocked or untested. Identify any new mechanic and its effect on both teams. If a test only changes input, animation or labels, the corresponding gameplay feature remains unproven.

## Build 18 playtest follow-up

**A playable difference is the primary acceptance criterion.** Record the same starting fight with the same stats, teams, RNG, opponent settings and simulation tick for input. Use a controlled fixture without random opponents changing between attempts. Retain full traces privately. Compare these runs.

| Run | What to observe |
| --- | --- |
| A · Unattended | Which enemy commits, which ally is the target, frontliner attacked by the friendly damage dealer, first affected HP or status and timing. |
| B · Inspect then cancel | Same material sequence as A. Pausing alone confers no advantage. |
| C · Rescue and counter | Pick an endangered ally, move to a legal flank, switch ally, target the exposed attacker, resume. Capture first diverging tick, actual position, chosen recipient of the next eligible attack and a downstream difference such as an avoided area hit or different heal opportunity. No CP spent. |
| D · Too late | Repeat after commitment with too little travel time. Check a legal hit still lands. Also test a tracking skill that cannot be dodged by stepping away. |

Verify movement and targeting separately first. A route animation alone fails. A changed winner is neither necessary nor sufficient. A hero shown moving while its simulation position is unchanged fails. Reject fabricated evasion, bonus damage and forced victory. Document the exact ability and target evaluation event used. If none supports an area dodge, report that limit explicitly.

### Reproduce against f30bf48 before patching

- A synthetic Lua run of the actual Tactics and Orders modules with stubbed camera, input and native calls found that selection plus a ground tap without Move gave no order. Dragging the selected ally onto an enemy gave a move to its coordinates. A direct tap on that enemy produced an attack request. Cover all three paths and dragging an unselected ally. Check release over UI, stale targets, canceled input, overlap, pinch and zoom.
- In this fixture the attack order was already absent inside a stubbed native UseSkill that returned false. Inspect `Orders.lua` lines 272–295 against real engine events. Native failure semantics are unverified. Add tests for busy hero, taunt, late death, failed cast, successful cast with a miss, and explicitly handing control back to Auto. Verify selection pause does not hide execution indefinitely.
- Test the HUD on a tall phone and 16:9. Record idle, selection, live preview, release, execution and return to Auto. Include one crowded fight with three threats, a large Behemoth and a cinematic. Verify direction at a glance, legible endpoint outside thumb, speed display, button press states, no clipped names and no UI blocking native taps. Test lobby series selector separately.
- Repeat the same four-Reconstructor lineup on Build 17 and 18, with tactics on and off where available. Swap sides. Compare a mixed team and a normal aura. Capture raw faction counts, badge item or controller, help panel, enabled thresholds and resulting attributes. The screenshot shows four in detail with no ordinary aura. A blank badge alone proves neither lost buffs nor when the bug began.
- Isolate other Build 18 probe findings in separate regressions. Deliver a delayed R1 result after R2 starts and assert no extra settlement. Reset input after four synthetic touch failures and start a fresh fight. Replace a paused team order before a tick and count CP. Check all heroes guarding, rival AI switched off mid-plan, manual Behemoth during rush and a targetless move outside Arena. Preserve unrelated native behavior.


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

1. Watch at 0.75×. Tap the healer and identify its attacker. Dismiss selection and watch at normal 1×.
2. Pause. Preview a legal tank move. Resume and check actual travel and CP. Check the target persists through resume and disappears on arrival.
3. Switch selection to 0.1×, hold an ultimate until an enemy shield expires, then release it if legal. Try one team order.
4. Restore Full Auto, use Skip and enter another battle. Check the saved speed, camera, selection and pending orders.
5. Watch one full unattended fight with optional effects disabled. Confirm that no mandatory input interrupts it.

## Return a usable checkpoint

Report base and candidate SHAs, branch, scope, inputs, before/after counts, first divergence, known failures, new regressions, rollback method and next action. Use PASS, FAIL, BLOCKED or NOT RUN for each of simulator, independent QA and physical Android. Mark unavailable gestures and camera checks honestly. Keep raw traces private.
