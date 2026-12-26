# Offline PvP roadmap

This is the design backlog for future sessions. Start with [Hybrid Tactical Combat](MASTER-PROMPT.md) and [its checks](QA.md). The owner has maxed resources and wants tactical choices, memorable opponents and reasons to watch complete fights. Treat the figures and match formats below as playtest proposals. Keep the experience playable offline.

## Existing foundation at Build 17

| System | Starting point |
| --- | --- |
| Arena | A 5,000-place bot ladder, opponent preview and rank swaps |
| Pinnacle and 3v3 | Three lineups per side, best of three, stars or points and weekly seasons |
| Championship | 96 entrants, eight scoring rounds and a top-eight knockout. Other pairs currently settle by strength. |
| Polar March | Four daily stages with three opponents per stage |
| Bots and Battle | Faction scouting, role checks, developed SSS and SSS+ lineups, equipment, mecha, Behemoth and battle reports |

Recheck these against the selected candidate. Follow the relevant code in `mod/lua/Offline/`. Preserve the existing modes and old saves. Keep new systems modular and optional.

## First extensions

### D · AI personality and adaptation

Use observable history and a small set of transparent presets before adding broad adaptation. Examples include burst, sustain, shield, backline pressure, control, faction specialist, opportunist, risk taker, synergy specialist and anti-meta. Distinguish them by targeting, watch choices, timing and CP use. Validate the available skills against game data. A profile that repeatedly loses to healing may try burst, legal healing reduction or control in a later encounter. Preserve the visible lineup after it is locked. Measure action diversity and response delays against the same opponents.

### A · Nemesis

Give selected rivals persistent identities, signature heroes, preferred factions, head-to-head records, adaptations and title history. A rival that lost twice can change one tactical choice before a rematch, challenge the player or return in a later Championship. Explain the visible change in a short scouting note. Keep a stable identity independent of rank. Verify that saving and reopening preserves rivalry records and that a rival cannot respond to an uncommitted edit.

### B · Pick and ban

Prototype alternating picks with two bans per side and exclusive hero picks. Show remaining legal choices before confirming. Offer classic, blind and Fearless variants. In a full Fearless BO5 with five heroes per round and no reuse by a side, each side needs 25 distinct legal heroes. Define whether bans reset, whether prior opposing picks are reusable and whether the available roster supports the selected rules. Prevent dead ends before starting. Apply D3 to inter-round gear changes. Make bot drafting respect identical visibility and restrictions.

### Battle analysis and presets

Use verified damage, healing and damage received as the base. Add a timeline for actual deaths, CC, ultimate casts, shield breaks, revives and watch procs where measurable. Label estimates and avoid attributing unmeasured bonus damage to an item. Offer a repeatable practice rematch with frozen opponent, equipment and seed so one controlled change can be studied without ladder rewards. Save conditional behavior presets such as protect carry, hold cleanse or prioritize a low-HP target. Validate every conditional action against current skill state.

## Longer-term modes

### C · World League

Reuse the 5,000-place population where practical. A possible division split is Bronze 2,000, Silver 1,500, Gold 900, Platinum 400, Diamond 150, Master 40 and Grandmaster 10. Include promotion, relegation, streaks and season champions. Link actual results to news and Nemesis history. Run full battles for meaningful encounters and validate lighter matchup-aware settlement for background matches against sampled full battles. Limit CPU and save growth. Avoid running thousands of full fights on mobile startup.

### E · King of the Hill

Test 15 heroes, five active and ten reserves. Carry HP and energy forward, retire defeated heroes for the run and offer recovery or a tactical choice every three wins. Try elite rivals every five and champions every ten. Inspect `Expedition.lua` for reusable state handling. Specify champion precedence at multiples of ten and verify that saves resume at the correct opponent without duplicate rewards.

### F · Offline Guild War

Prototype eight guilds of twenty participants, with AI members, recruitment, formation placement, target selection and defense. Test routes through a gate, medical center, arsenal, command center and headquarters. Preserve territory effects and resolve concurrent-looking offline events in a reproducible order. Start with one small map and a single war before building a season.

## Motivation and boundaries

Favor cosmetic trophies, rivalry records, title history and saved winning formations. Example achievements include winning undefeated, winning a Fearless series, winning without SSS+ and defending a league title across seasons. Avoid permanent combat boosts from prestige. Shadow Arena (G) is outside the current priorities. A controlled practice rematch remains useful for measuring equipment and commands.
