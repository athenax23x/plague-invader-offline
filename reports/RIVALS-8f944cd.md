# Computer opponents and early features, `8f944cd`

23 December 2026 · Claude Code Cloud · source `origin/feat/championship` `8f944cd2c23170cdbfdd2cbbf8829ab7b0f4eec7`, tree `0b33adf7ede770ad0d49ca6025e43b98a39e46dd` · Plague Invader 1.0.38

[Checkpoint register](CHECKPOINTS.md) · [Handoff](../HANDOFF.md)

## What the owner asked for

- Every feature available at the current stage, without finishing the campaign.
- Opponents in the arena, challenge and championship modes, from five steps below the player up to an equal, with full unimproved gear. Every level has five to eight teams: one whole team of each faction, then the strongest faction mixed with another, in shuffled order. The strongest level has the player's hero level, ascension and total power, or slightly more.

## Branches, each on top of the one before

| Branch | Commit | Tree | Change |
| --- | --- | --- | --- |
| `feat/open-all-features` | `10d2e9e` | `f18b8368` | Stage, player level and account age no longer lock a feature. Features the game never finished stay closed. |
| `feat/rivals` | `8fd95cc` | | `Bots.lua`: six levels, eight teams each. Normal Arena uses it. |
| `feat/pinnacle-sky-arena` | `3e94f59` | `c884b4e0` | `Arena3.lua`: Pinnacle Arena (172, shop 103) and 3v3 Arena (80, shop 101), three live rounds each. |
| `feat/championship` | `8f944cd` | `0b33adf7` | `Championship.lua`: Championship (98, shop 109). **Latest combined tip.** |

## How it plays

- One level is one hero level, one ascension and 5% of the team's strength. Equals are 0–5% stronger than the player.
- The sixth faction has only four heroes in the game, so one hero of the strongest faction completes its team.
- Pinnacle Arena: 10 fights a day. 3v3 Arena: 20 free fights a day. Both use weekly seasons, Monday to Sunday, with rewards by mail.
- Championship: 96 players. Eight rounds for points, then quarter final, semifinal and final. The server used to play these at fixed hours and show recordings; here each round of the player starts with the button on My Battle and the other pairs are settled by strength. A new championship opens the day after the last one ended.
- Skip gives rounds that were not fought to the stronger team.
- There are no recordings. The replay buttons only show a message.

## Checks

| Check | Environment | Result |
| --- | --- | --- |
| `test/run_all.sh` | Linux simulator | PASS, 90/90 |
| `test/save.lua` | Linux simulator | PASS, 57,638/57,638 |
| `test/champion.lua`, and with `fights` (three live fights, one skipped) | Linux simulator | PASS |
| `test/arena3.lua`, and with `fights` | Linux simulator | PASS |
| `adv_b7`, Windows | | NOT RUN |
| Android 16, Poco X5 5G | | NOT RUN |
| Independent QA | | NOT RUN |

## Open points for QA

- Balance was measured only in simulated Normal Arena fights before the final faction mix: 12 wins to 16 losses against equals, 8 to 6 three levels below, 11 to 3 five levels below.
- On the phone, check the button on My Battle, the result window after a Championship fight, and Skip in all three modes.

## Next action

Build 8 waits for the Idle Survivors features the owner asked for, without Explore the Street. Merging, building for the phone and signing need the owner's word.
