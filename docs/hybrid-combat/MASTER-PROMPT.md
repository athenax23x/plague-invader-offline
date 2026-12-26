# Master prompt · Hybrid Tactical Combat

Read [the fresh-session handoff](START-HERE.md) first. Treat this as a design and implementation brief. Check each engine capability against the project before promising it.

**Player experience.** I want to see who targets my healer, slow the fight, direct one tank to help and watch the opponent respond. Sometimes I want to watch a whole fight without touching the screen. Preserve Full Auto in every round, including unattended play. Keep the fight on the same battlefield as I switch between automatic play, individual orders and team commands.

## Decisions confirmed by the owner

| ID | Required behavior |
| --- | --- |
| A3 | Point to a legal destination. Respect speed, navigation, collision, range, arena bounds, cast locks and crowd control. No teleporting. |
| B2 | Individual instructions are free. Team commands cost Command Points (CP). Every action still requires its real resources, valid targets and cooldown. |
| C3 | Unlimited full pause and 0.1× tactical slow motion. Offer both, allow the selection behavior to be changed, and let the player turn automatic slowing off. |
| D3 | Lock equipment and watch configuration throughout each round. Allow changes between rounds of a BO3 or BO5 series. |
| E3 | Both sides get the same actions, validation, cost, cooldowns and access to public battle information. Personality and difficulty govern timing, mistakes, adaptation and decision quality. |
| F3 | Offer optional manual zoom, pan, hero tracking, cinematic ultimates and dynamic slow motion. Each has a separate toggle. Restore the original camera on request. |

Numbers below are starting values for playtests. These decisions do not require stronger bots, new currencies or changes to combat stats.

## Phase 1 · Watch the battle

**First patch.** Trace timing, then prototype speed in ordinary Arena behind a reversible setting. Scope dispatch by verified battle type. Keep PvE, existing combat effects, rewards and save data intact. Follow the [QA cases](QA.md). Introduce inspection in a separate small change once the timing path is understood.

- Offer 0.25×, 0.5×, **0.75×**, 1×, 1.5× and 2×. Try 0.75× as the new PvP default after validation. Keep the original 1× behavior selectable and remember the player's base speed. Preserve the existing conditional 4× Skip path.
- In [Boot.lua](https://github.com/athenax23x/plague-invader-offline/blob/be48682/mod/lua/Offline/Boot.lua#L329-L382) trace SetSpeedScale, SetTimeScale, SetAuto, BattleDeltaTime and skipUnsure into the actual client. The existing rush path proves neither fractional rates nor safe full pause. Inspect timer sources, RNG, fixed versus variable updates, frame limits, animations, effect expiry, victory checks and round setup.
- Use one effective rate. Manual pause takes priority, then active tactical inspection, then optional cinematic slow motion, then base preference. Never multiply slow effects together. Suspend both sides and the battle clock on pause. Keep input responsive and discard paused wall time. Stop temporary effects when their owner disappears. A confirmed Skip exits temporary controls, clears unapplied orders and follows the existing resolution path. Restore the base preference after rush or exit. Do not accelerate unrelated modes.
- Compare identical fights across frame rates and speeds. If timing changes the outcome, locate the earliest divergent event. Explore a bounded fixed-step simulation only in isolation if needed. Account for the original behavior at 1×. Document any unavoidable differences. Keep the experiment off by default while unresolved.
- Tap a portrait or unit for its HP, energy, current target, incoming attackers and available CC status. Use distinct icons and directions for attacks, healing and shields. Show links only while selected. Distinguish target intent from a landed hit. Show actual watch procs, immunity, cleanse, interrupt, revive, shield break, lifesteal and other effects only from verified events. Omit unsupported readings. Offer a compact optional event feed, number filters and a clean view with a visible way to restore controls.
- Preserve existing faction effects, role penalties, awakening, bonds, watch skills, toys, mecha, Behemoth, PvP bonuses and hero-based defeat rules.

## Phase 2 · Direct one hero and control the camera

Trace target acquisition, forced Auto, navigation, movement locks, skill selection, camera bounds and hit testing in the real client. Prototype one legal target and one legal move before expanding. Record unsupported capabilities. A visual sprite displacement cannot satisfy A3.

| Input | Result |
| --- | --- |
| Tap own portrait or unit | Inspect the hero and open individual actions using the chosen C3 setting |
| Tap enemy | Inspect its public state, or choose it as the target of an armed command |
| Drag selected hero onto an enemy, ally or legal ground | Request target, assist or reposition according to available abilities |
| Tap Move then a location | Perform the same reposition without dragging |
| Drag empty ground or pinch | Pan or zoom. Cancel any uncommitted move on a pinch |
| Hold portrait or use the ultimate button | Inspect details or release a ready ultimate. Make double-tap release optional |
| Cancel, tap empty ground when idle, or choose Auto | Dismiss selection, restore speed or hand control back as indicated |

Preview orders during pause. Keep only the latest individual order per hero. Validate again at execution. Explain a rejected order briefly and avoid charging CP for it. Return to automatic behavior after a one-shot instruction unless the player explicitly holds an ultimate or locks a stance. No invented taunt, shield, heal or interrupt. Preserve casting and range rules. A hero can still be stunned, killed or interrupted.

Add Hold and Release Ultimate, then a manual Behemoth call when ready. Later try conditional rules and synchronized ultimates with a visible fallback if a participant cannot act. Consider Aggressive, Defensive, Balanced, Guardian, Assassin, Support and Hold Position stances. Test target priorities for nearest, lowest HP, highest attack, highest energy, healer, backline, carry and marked enemy using information actually available.

Tracking yields to a manual pan and releases on death. Cinematics must yield to aiming. Test optional brief slow motion around a revive, overlapping ultimates, Behemoth arrival, the last duel or a finishing hit. Use a minimum interval between triggers and never let them alter game stats. Avoid obscuring touch controls on small Android screens.

## Phase 3 · Command both sides fairly

Start with 3 CP, cap 5, regenerate 1 per 20 seconds of simulated combat. Prototype Focus Fire for 1 CP and four simulation seconds of shared targeting priority. Respect individual overrides. Check whether free individual orders during pause make it redundant. Test the value of coordinated retargeting before tuning price or duration. Keep individual orders free.

Use the same validator for AI and player. Charge once when accepted, with protection against duplicate input. AI reaction time uses simulated time. It sees public effects and completed history, never preview orders, hidden edits or future RNG. Test an aggressive opener, a defensive saver and a patient counter. Expand to Protect and Coordinated Strike. Evaluate backline pursuit, execution, formation pressure, regroup, defensive stance, emergency healing, disengage and interrupt only where actual abilities support them. A single hero's free ultimate remains an individual action.

For series, inspect [Arena3.lua](https://github.com/athenax23x/plague-invader-offline/blob/be48682/mod/lua/Offline/Arena3.lua) and [Battle.lua](https://github.com/athenax23x/plague-invader-offline/blob/be48682/mod/lua/Offline/Battle.lua) for prebuilt rounds. Freeze immutable snapshots. Validate ownership and unique item use. Lock both sides' choices before revealing changes. If a mode prebuilds three teams, introduce an explicit intermission boundary before enabling edits. Preserve the existing uninterrupted option. Cover interruption, resume and exactly-once settlement.

Expand beyond ordinary Arena to Pinnacle, 3v3, Championship and Polar March one mode at a time. Keep independent changes reviewable. See [future PvP work](PVP-ROADMAP.md) after these foundations.
