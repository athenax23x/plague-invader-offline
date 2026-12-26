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

## Build 18 playtest revision · Direct control first

The owner played Build 18 on Android. The fight still felt like unattended Auto with extra buttons. The owner wants to read attack direction, then point a hero straight at a rival or a location. This revision supersedes conflicting controls and first-session sequencing in the original brief. Preserve A3–F3. Reuse Build 18. Defer new modes and permanent HUD additions.

### One fight worth playing twice

Prototype a rescue and counterattack in ordinary Arena. Start with a support hero in danger and a friendly damage dealer occupied by a frontliner. First watch Auto. Repeat from the same starting state. Show the attacker winding up. In one tactical pause let the player steer the support to a safe flank and direct the damage dealer at the exposed attacker. On resume, let both orders unfold together and watch the rival respond. Each ally gives up its next alternative action. The opponent can pursue or complete a legal hit. No guaranteed win.

The signature playtest is **baiting a committed attack**. Find a real ability that locks a point or direction ahead of impact. Show its public wind-up, then freeze its danger footprint at the real commit event. Allow a hero to leave that area at its actual speed while a second hero turns on the caster. A late dodge can fail. A tracking shot still tracks. Never turn a targeted ability into a dodgeable one by drawing a circle. If no suitable skill can be verified, demonstrate breaking a real range check before commitment and record the precise limitation. Treat a new dodge, body block or interrupt rule as a separate proposal. Do not silently change damage or targeting rules.

### Control the fight on the field

1. Tap a living allied portrait or body. Slow to 0.1× by default, honoring C3 and any existing manual pause. Show a bright foot ring, a matching portrait rim and only that unit's relationships. Gold arrow outward for the current target, thin dashed red arrows inward from actual attackers aiming at it. Offset reciprocal arrows. Pulse on a verified impact, show a brief green cross from a real heal, and keep intent distinct from damage. Handle overlapping models, camera motion and high VFX. No walls of labels.
2. Tap ground to move or tap an enemy to attack. Drag from an ally directly without preselection for the same actions. Resolve the release against the highlighted unit **before** ground projection. A friendly tap changes selection, Guard needs explicit intent. Preserve idle enemy inspection, ground drag to pan, pinch to zoom and native UI ownership. Never pass a canceled or invalid gesture through to a move, mecha action or ultimate.
3. While aiming, preview **before release**. A chain of cyan chevrons starts at the hero's feet and follows the finger to a pulsing destination ring with a ghost footprint. Keep the marker visible around the thumb. Show a suggested bearing only if no actual route is available. Use a crosshair and enemy rim for attack. Invalid ground, control locks and invalid targets show a crossed marker with a short reason. Never imply a safe destination or a guaranteed hit without engine evidence.
4. A valid release leaves a waypoint or target pin. In manual pause, keep one editable intent per hero, allow switching heroes, cancel or replace an intent, then resume together. Outside pause, exit selection-owned slowdown upon commit. Never release an independent pause. Revalidate on execution. Keep pending intent distinct from actual targeting. Shrink the route with real movement, pulse on arrival and show blocked, interrupted or expired orders briefly. Avoid instant Auto reversal before observable execution. No teleporting, permanent lock or free extra cast.
5. Preserve individual priority through a confirmed legal action or explicit failure. Do not clear at entry to the skill function. Trace the actual chosen recipient, cast commitment and hit or miss independently. Do not recast on miss. Return to Auto after the action, preserving explicit stances. If an earlier cast cannot be interrupted, distinguish waiting from refusal. Keep both sides on the same rules.

### Match the shipped interface

- Restore the native battlefield composition. Remove the production grid, floating text plates and long attacker lists. Leave portraits, Behemoth, mecha, Skip and faction help unobstructed. Keep a single effective speed or pause state at the native speed control. Put CP and team actions behind one compact native entry. Keep advanced hero actions contextual. Hide diagnostic UI in normal play.
- Inspect the real FairyGUI package and item identities, state controllers and scaling. Reuse the actual Arena button family seen on x5 and x1 for series selection with an anchored lobby slot. Use the combat toolbar family inside fights. Match font, contour, shadow, pressed and disabled states and touch bounds. Create fresh instances with only the intended listener. Never clone purchase or challenge handlers. If unavailable, report the missing resource and keep the native view usable.
- Build 18 references in `mod/lua/Offline/` at `f30bf48` include the raw rectangle factory in `Pace.lua` (234–260), `Series.lua` (24–47), and the grid and text markers in `Tactics.lua` (199–247, 313–342). See `ClientFixes.lua` (195) for `UIPackage.CreateObject("公共ICON", "BtnCommon")` as a construction example only. Verify the exact skin in the client.
- Treat the missing left faction badge as a separate defect. In the owner's sample the details still count four Reconstructors. Verify the source of the team badge, special faction count, ordinary aura eligibility and applied attributes independently. Never manufacture an ordinary aura or modify balance to make the badge appear.

Run the [paired playtest and failure cases](QA.md) before claiming a gameplay improvement. Keep experimental behavior reversible. Report any missing client evidence in Indonesian.

## Earlier phase plan · Regression reference

### Phase 1 · Watch the battle

**Original timing baseline.** Trace timing, then prototype speed in ordinary Arena behind a reversible setting. Scope dispatch by verified battle type. Keep PvE, existing combat effects, rewards and save data intact. Follow the [QA cases](QA.md). Introduce inspection in a separate small change once the timing path is understood.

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
| Tap own portrait or unit | Select and reveal directional links using the chosen C3 setting |
| Tap enemy | Direct the selected ally to attack, otherwise inspect or complete an explicit command |
| Drag an ally onto an enemy or legal ground | Preview and request attack or movement on release |
| Tap legal ground with an ally selected | Move directly without an extra mode button |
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
