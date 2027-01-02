# Tactical Arena · Acceptance tests

This document defines evidence for a future candidate. It contains no claim that these tests have passed. Log source and candidate SHAs, client input version, battle ID, hero IDs, gear, initial placements, skill settings, simulation step, RNG seed, frame rate and input ticks. Use a deterministic fixture first, then ordinary opponents with live skills and crowd control. Keep private media and raw traces outside Git.

## One variable at a time

| Trial | Change | Observable pass condition |
| --- | --- | --- |
| Unattended | Give no orders, leave skills on Auto | Preparation expires, both teams move and fight, support contributes, battle resolves once. No prompt or menu interrupts the fight. |
| Placement | Move one assassin from left to right, preserving the other nine positions | Actual starting coordinate remains correct after entrance. A suitable fixture shows a different approach and first legal engagement without hidden stat changes. |
| Space | Five enemies converge on one hero | Melee approaches reserve different usable positions, ranged units stop in reach and the survivor remains visible. No permanent stack, frozen attacker, forced delay or reserved slot leak. |
| Withdrawal | Move a healer away from danger | It travels there, maintains useful separation and heals an eligible ally from its new area. It avoids an immediate return to the old pursuit. Other allies continue. |
| Advance | Order the tank into an opening | Real displacement changes the line of engagement. Repeat with an obstacle, a stun, an out-of-bounds point and a canceled drag. |
| Retarget | Choose a reachable opponent behind a closer decoy | Record actual victims on three legal basic attacks when possible. Check target loss, hero switch, taunt, return from taunt, death and explicit release. |
| Skill control | Same board, Auto versus two legal Manual targets | Trace real leap destination or heal recipient, resource spend and cooldown. Test a higher-HP ally, an invalid target, a canceled aim and movement orders with Auto skills on. |
| Late fight | Use a real last-survivor case with a ready ultimate | A viewer can identify the caster, direction, impact, victims and any kills. The hero may lose. No invulnerability, staged kill or artificial winner. |

## Pacing and visibility

- Time preparation separately. Test Ready on the expiry frame, interrupted drag, invalid swap, background and resume, no input and a following round. No pre-fight skill, timer drift or duplicate ticket.
- Repeat at 1× and 0.75×, at 30 and 60 FPS, with the same seed bank. Report median and spread for first contact, first ultimate, first elimination and total real time. Record the earliest divergent simulation event at identical inputs. Isolate clock changes from changes to rules.
- Where a reference clip is available, compare visible intervals from first autonomous motion to first hit, cast wind-up to impact and time for one unit to cross its own body width. Compare like-for-like fights at original playback speed. Do not claim a measured match from a speed label.
- Test on a tall Android phone and a 16:9 viewport. Capture preparation, opening, a crowded exchange with Behemoth and a 1v5. Review at normal playback without labels. Count obscured heroes and overlapping health bars. A second viewer should be able to point out the caster, target and last knockout without opening a log.
- Confirm ground taps, hero drags, unit release, overlapping targets, portrait selection, cancel, zoom and pan. Check the destination stays visible past the thumb and aiming never causes a second action. No clipped text, contradictory speeds or action grid over the field.

## Regression safeguards

- Reproduce the empty faction tile with the owner's four-Reconstructor composition. Compare Build 17 and 18 with the candidate, swap sides, try a mixed team and a conventional aura. Verify unit counts, sprite binding, help panel, real buff thresholds and actual stats separately. The screenshot establishes a visual discrepancy. It does not establish when it began or whether attributes were lost.
- Cover old saves, round retries, BO3 and BO5, Skip, delayed previous-round results, single settlement, next battle input after errors, Behemoth behavior and unaffected PvE. Keep legacy tests separate. At f30bf48, `test/orders.lua` lines 101–115 inspect a target before native execution and expect release after one attack. That assertion cannot validate persistent control or the victim of a hit.
- Record PASS, FAIL, BLOCKED or NOT RUN by simulation, integrated client and physical Android. A straight-line simulator cannot verify steering, screen spacing, gestures, character motion or animation quality. Return before and after evidence and the smallest reproducible failure.
