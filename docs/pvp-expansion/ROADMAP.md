# Post-Build 19 release plan

The [audit gate](MASTER-PROMPT.md) comes first. The [native interface rules](NATIVE-UI.md) apply to every build. Preserve the Tactical Arena gameplay approved on the owner's phone. Keep releases independently reversible.

## 19.1 · Stabilization and visibility

1. Reproduce the delayed round-one result while round two is pending in Arena.lua. Test both BattleEnd and ArenaAttackResult. Bind settlement to the correct live fight and round. Trace real payloads and the validated Skip path before relying on bfId. Reject obsolete results without closing a later round. Verify BO1/3/5, immediate and delayed duplicates, retry, exit, resume and single ticket, rank, reward and history changes.
2. Implement the approved visibility adjustments and native settings. Check collisions, movement, targeting, active skills, gear effects, faction badges, power after reload and PvE isolation. Re-run bots and tough across seeds, documenting prior failures separately.
3. Replace proportional rival inflation with an absolute bound. For matched PvP opponents use the player's reference power P through P + 2,000,000 inclusive. At 180M this means 180–182M, at 185M it means 185–187M. Test exact integers before display rounding. Proposed reference is the highest validated full formation power for the relevant mode, recomputed from legitimate sources after balance migrations. Avoid rerolling rivals on temporary lineup edits. Freeze the matchup through the round. Prefer legal loadouts within the band. Report unreachable bounds instead of silently giving hidden bonuses. Inspect Bots.lua, Arena.lua, Battle.lua and all shared callers. Check displayed and actual strength including vehicle and Behemoth.
4. Preserve player-only simultaneous Light and Dark for eligible heroes. AI may choose exactly one legal path where applicable. Verify the real skill list in normal battles, saved series and later modes. Test both sides for equal access to all other approved content.

## 19.2 · Conditional content

Only activate specifically approved discoveries with verified dependencies. Give usable approved heroes and equipment to both the player and AI. Preserve prior saves and verify ownership, actual effects, power, thumbnails and unlock paths. Skip this milestone when there is no approved content.

## 19.3 · Progression

Reforging for secondary attributes, role-aware hero specializations and hero-specific signature equipment. Prefer meaningful tradeoffs, shared availability and actual battle effects. Check native content first to avoid duplicates. Numbers and specific effects remain design proposals. No inflation beyond the opponent cap.

## 20 · Adaptive AI and dynamic rivals

Pilot 100–500 active rivals, with a proposed top 500 and reduced detail outside the most active group. Stable identity independent of rank, personal roster, equipment, personality, history, career and activity patterns. Use bounded offline catch-up, individual progression and a hybrid power band. Combine decision scoring, memory, observation of opponents and offline learning. Adapt during fights and between rounds using public evidence only. Respect resource costs, cooldowns, reaction delays and mistakes. Never inspect uncommitted player choices. Allow imitation, modification and counters to successful strategies. Include rivalries between bots, rematches, news and leaderboard history. Provide profiles, statistics and match history without a detailed scouting report.

## Later priorities

21 Pick and Ban and Fearless Draft. 22 World League. 23 King of the Hill. 24 Offline Guild War. Porting Tactical Arena to legacy 3v3, Pinnacle or Polar March is lower priority. Do not start these releases as part of the audit.
