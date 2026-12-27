# Tactical Arena · Implementation sequence

The current [design](MASTER-PROMPT.md) replaces the previous backlog for this mode. The scope is ordinary offline Arena. Start from the combined source identified in [START-HERE](START-HERE.md). Keep the existing path intact for regression comparisons. Preserve user saves. A feature switch belongs in setup or a development configuration, away from the battle surface.

## 1 · Trace the first fight

At Build 18 source `f30bf48`, inspect the following boundaries in the merged client. Record the actual callback or data field for each boundary. Private client code is outside the documentation branch.

- `mod/lua/Offline/Battle.lua` lines 26–47 and 82–93 pass a formation slot to HeroCfgToHeroInfo and mark heroes with isPos zero. Lines 143–150 describe a separate coordinate path for monsters. Verify real hero support before using it. Keep native hero identity and portrait slot separate from deployment coordinates. Trace entrance, regroup and first target selection.
- Follow `Battle.lua` startBattle and the locked round data in `Arena.lua`. Include validated placements in a backward-compatible round snapshot. Never rebuild the rival's power as the player drags. Preserve team bonuses and one settlement.
- Trace movement and target acquisition through `Orders.lua` and the real client AI. Inspect who owns movement, when a target is reacquired and which active skills choose a different recipient. Separate the speed switch from enabling the new control logic. Survey camera, navigation bounds and the largest hero footprints.
- Capture a baseline normal, crowded and last-survivor encounter. Measure in simulation ticks and wall seconds. Use the same seeded rivals and hero equipment in later comparisons.

## 2 · First playable milestone

Build a timed preparation screen and a battle that is enjoyable with no intervention. Use real battlefield coordinates, a stable camera, free attack positions and role decisions. Start with a representative five-unit composition on each side. Change one placement at a time. Verify the new world position survives until the first meaningful action. A polished board that returns everyone to the old formation at combat start fails.

## 3 · Direct commands

In Build 18, `Tactics.lua` lines 67–90 and 114–151 require a move mode for ground taps and treat drags from a selected hero as walks. Replace the dispatch in the new path. Check release over an actual unit before projecting to terrain. Keep native UI touch ownership and cancel interrupted gestures. Use `Lens.lua` ground mapping only after verifying camera and touch coordinates.

In `Orders.lua` lines 95–104 one order replaces another. Lines 272–278 release an attack at entry to UseSkill. Replace that policy for this mode. A position request changes the desired area. A target request persists across legal attacks. Skill execution has a separate lifecycle. Store intent per battle and unit. Resolve it before autonomous selection instead of repeatedly resetting the native state machine. Prove a tank advance, a healer withdrawal and an assassin retarget while the rest of the team continues independently.

## 4 · Supported abilities

For one diver, shooter and healer, record hero ID, skill ID, trigger, legal targets, selection time, actual landing point, recipients, cost and cooldown. In Build 18 the hook in `Orders.lua` lines 143–150 gates ultimate readiness. A skill may reacquire its own target. Verify the actual skill selector and damage or healing event before showing manual aim. Validate Auto and Manual on the same board. Report unsupported skills explicitly. Expand only after these cases work.

## 5 · Ship evidence before adding features

Trace the actual FairyGUI resources for the existing buttons. `ClientFixes.lua` line 195 illustrates creating an existing package object. Check the correct Arena or combat skin and remove unrelated click handlers. The raw plates in `Pace.lua`, `Series.lua` and `Tactics.lua` are evidence of the prior UI problem.

Run the [acceptance tests](QA.md). Record integration blockers by function, including any hard-coded native movement or resolver boundary. If a larger replacement is needed, describe which system must change and keep the current Auto path playable. Never pass off a scripted animation as a working fight.
