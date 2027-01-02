# Tactical Arena · Current gameplay design

**Owner direction.** Build an original offline 5v5 auto-battler around timed deployment, independent role behavior, clear combat and occasional direct orders. Formation, timing and position should change outcomes. The owner wants the readability of a board-based auto-battler while keeping Plague Invader's cast and existing 3D combat presentation. Earlier questionnaires and one-shot attack semantics no longer govern this mode.

**Design proposals.** Board dimensions, distances, controls, timing targets and skill policies below are starting points for a phone playtest. No exact speed equivalence to any other game has been established.

## 1 · Prepare

- Show both sides directly on the arena floor. Test a 30-second countdown with an early Ready action. Run the preparation timer independently of combat speed. Freeze battle movement, damage, AI, cooldowns and resource gain until the start. Clear transient touches on transition. Commit once even if Ready and timeout coincide.
- Try five heroes across five columns and three rows on each side, with an open approach between the two sides. Treat cells as valid deployment points. Allow dragging to an empty point or swapping, plus tap then tap. Validate bounds, footprint and occupancy. Restore the last legal arrangement on an invalid drop or timeout. The opponent cannot secretly counter every placement change.
- Selecting a hero previews its real range, likely first opponent and opening direction. Predictions can change with actual movement. The arrangement must determine simulation positions before target acquisition. Persist it with the round so that retry does not reshuffle it.
- Keep two skill preferences from the most recent discussion as a proposed option. Auto is the default and plays unattended. Manual reserves supported active skills for the player. Both use the same autonomous movement, basic attacks and right to intervene. Passive effects continue. Neither preference requires a joystick.

## 2 · Fight without input

Remove placement cells on start. Keep a stable view of the whole playable area. Heroes move continuously, using the same real movement, cost, range and combat rules on both sides. Separate the goal a hero wants from its legal approach point. For each hero, consider its actual loadout, current target, role, position, reach, nearby threats and ally needs. Hold a sensible choice through small changes in score so heroes do not oscillate between targets.

| Role | Natural behavior | Example player decision |
| --- | --- | --- |
| Tank | Meet the nearest credible threat to the backline. Hold the approach and avoid chasing a fleeing decoy across the map. | Advance to the opening or fall back to the threatened side. |
| Fighter | Join the front at an open angle and pressure an exposed target. | Close a flank or pursue a named enemy. |
| Assassin | Weigh reachable backliners, exposure, entry route and actual mobility skills. | Switch from the left support to the right shooter, or retreat. |
| Marksman | Stop within weapon range, stay separated from allies and seek space if threatened. | Maintain a chosen target across multiple attacks, even after sidestepping. |
| Mage | Seek a usable casting lane and evaluate real skill geometry. | Delay or aim a supported area skill. |
| Healer | Keep allies in heal range, favor a safer position and reposition when threatened. | Move to safety and keep healing from there. Direct a specific heal separately. |

Map behavior to real skills and role data. A class name never grants a free dash, taunt, dodge or shield. For a last survivor, drop invalid ally-dependent goals, use valid self or offensive actions and continue fighting.

## 3 · Give each hero space

- Compute a walkable footprint from each unit. Reserve distinct legal attack locations around a target for melee units. A waiting attacker can approach from another angle or pick a legal alternative. Ranged units should stop at firing distance. Keep support behind reachable allies. Release reservations on target change, death, displacement or exit.
- Penalize redundant crowding and paths through occupied space. Carry this through navigation and collision. Test bottlenecks, corners, five attackers on one target and very large units. Allow intentional clustering, forced pulls and brief overlaps during legitimate skills. Avoid rigid spacing that breaks attack range, healing or area effects.
- Validate both world separation and screen visibility. An angled camera can still stack separated units on screen. Adjust projection, safe framing and health-bar offsets before shrinking models. Keep attacks readable when a large summon enters. Preserve original silhouettes, weapon swings and signature ultimate effects. Reduce overlapping secondary flashes and repeated numbers first.
- During a late 1v5, keep the survivor and all active threats visible. Keep the caster visible through wind-up, impact and the native kill feed. Never force a win, adjust stats, shorten enemy reach or freeze four attackers to manufacture a highlight.

## 4 · Intervene without opening a panel

| Input | Effect |
| --- | --- |
| Tap an allied model or portrait | Select it. Reveal only its current outward target and incoming threats with directional arrows. |
| Tap a legal point with an ally selected, or drag the ally to it | Move or withdraw at real speed. Preview the path or bearing, with an endpoint ring visible beyond the thumb. The chosen area becomes the new local position from which to continue the role. |
| Tap a hostile with an ally selected, or drop the ally onto a hostile | Explicit attack objective. Highlight the resolved enemy first. Never silently turn a rejected enemy order into a ground move. |
| Aim a ready manual skill | From a distinct native skill affordance, show allowed target, area or direction for that ability. Release to request it. Cancel without spending. |
| Deselect or switch hero | Hide selection detail. Existing valid orders survive. A separate contextual release hands the current assignment back to the AI. |

An order works in either skill setting. No extra currency. A direct retreat supersedes pursuit so the hero does not immediately run back. On arrival, resume useful actions locally. Allow small adjustments for survival and range. Reconsider an anchor that is impossible to serve and show why. A named attack persists until replaced, released or invalidated. A temporary stun or forced target takes priority and the hero rechecks the assignment afterward. Never break a committed cast without an actual interrupt mechanic. Keep movement, attack priority and a requested skill distinct.

Use one source of decisions per hero. Validate preview, acceptance, movement, cast commitment, recipient and effect independently. Use concise on-field feedback for pending, reached, rejected and interrupted states. UI taps, canceled drags and a pinch cannot fire an order. An aiming preview must never conceal the actual target of an ongoing attack.

## 5 · Pace the action

Start by measuring the existing 1× and 0.75× on the same lineup. At 0.75×, a six-second sequence only stretches to eight seconds. If too many effects and ten units arrive together, slowing the whole fight preserves the overlap. Start with formation distance, routes, engagement spacing, camera and effect clarity. Then tune the presentation rate.

For initial balanced fixtures try first meaningful contact around 2–4 real seconds and an ordinary fight around 25–45 real seconds. Measure natural variation, opening leaps, time to first ultimate, first casualty and late duels separately. These are hypotheses, never minimum durations or externally verified reference timings. Do not stall a legal kill or silently change damage, resources, watch effects, faction bonuses or the victory timer. Separate any proposed balance changes from pacing tests.

Use a single visible effective speed. Keep speed independent of the preparation clock. Compare each run with identical inputs by simulation tick. Avoid mandatory slow motion or camera cuts on selection, ultimate or last stand. Preserve the battle's visual continuity.

## 6 · Visual language

Use the game's existing Arena and combat button families, native typography, pressed states and anchors. Keep primary interaction on the field. No persistent matrix of actions, diagnostic LOG button, stacked text markers or duplicated speeds. Protect the faction badges, timer, portraits, Behemoth and skill controls. See [QA](QA.md) for the separate missing-badge regression.
