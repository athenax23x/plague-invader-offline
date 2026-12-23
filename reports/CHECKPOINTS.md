# Checkpoint register

Last reconciled 23 December 2026 (Antigravity High coordinator). [Start here](../HANDOFF.md) · [QA](QA.md) · [Independent QA](INDEPENDENT-QA.md) · [Save & economy QA](SAVE-ECONOMY-QA.md) · [Campaign](CAMPAIGN.md) · [Campaign QA `56e6eee`](CAMPAIGN-QA-56e6eee.md) · [Campaign QA `a7b4538`](CAMPAIGN-QA-a7b4538.md) · [Premium audit](PREMIUM.md) · [Premium QA `2ea3513`](PREMIUM-QA-2ea3513.md) · [Inventory CSV](inventory.csv) · [Crawler](CRAWLER.md) · [Idle audit](IDLE.md) · [Inputs](INPUTS.md)

## Active coordinator reconciliation (23 December 2026)

All three Build 7 follow-up assignments from the 23 December handoff have completed and been reconciled here without modifying `main`, `backup/build-7-85c137b`, or any release package:

1. **Save Integrity & Economy Stress Test QA — COMPLETE (Antigravity High).** Published in [SAVE-ECONOMY-QA.md](SAVE-ECONOMY-QA.md) on clean Build 7 `85c137b` (`1678bed`, tree `812d6bc80d56919d0f095c73b19f6e7309737ea8`).
   - Save Integrity: PI-02 POSIX/Android matrix **21,726/21,726 PASS**; Windows-native rename **825/16,548 FAIL** (P3 portability); cold reload **5/5 PASS**. Found **1 P1** (`S_NEG_9`: `Save.Write` does not validate `parse()` on serialized output before rotating `.bak`, so two consecutive unparseable writes overwrite the last good backup), **2 P2** (`M3_1`: sparse save `{heroes={...}}` crashes `ProtoID_EnterGame` at `Server.lua:532`; `M1_6`/`M1_7`: confirmed B3.1 on both stale `resonanceSlots=1` and absent `nil`), and **3 P3** (`S_NEG_6b`, `S_NEG_7a`, Windows rename). Android device **NOT RUN**.
   - Economy Stress Test: Standard double-claim protections, finite-item boundaries, day rollover (`+86400s`), and cold-reload persistence **PASS** (21 PASS + 4/4 cold reload). Confirmed Build 7 fixes all 61 currencies (including Diamonds, Wish tickets, Turntable tickets) at `BIG = 999,999,999`. Found **1 P1** (`E3_5`: `ProtoID_TransformSecretTreasure` free arbitrary item minting via currency source, `math.huge`, and `1e15` scientific-notation split bypass) and **10 P2** findings (Choice box protocol multiplier, non-atomic multi-item `ShopBuy` stock loss on hero cap, `api.pay` duplicate-ID bypass, invalid qty coercion/`inf`, unpassed future chapter box claims, backward-clock daily reset via `~= today`, nil/bogus Hero Book IDs, nil-gift mail crash, unlimited Quick AFK & free shop refreshes). Android device **NOT RUN**.
2. **Campaign & Main Quest polish + independent QA on `a7b4538` — VERIFIED IN SIMULATOR (Claude Code High + Antigravity High).** Reconciled in [CAMPAIGN.md](CAMPAIGN.md) and [CAMPAIGN-QA-a7b4538.md](CAMPAIGN-QA-a7b4538.md) (superseding [CAMPAIGN-QA-56e6eee.md](CAMPAIGN-QA-56e6eee.md)).
   - Local-only branch `fix/campaign-quest-polish` at `a7b45380a3aff4dabe8d759625483811f4f84c16` (tree `9755a63f0eb9ca1471f1d199d06440a60221d327`) extends `56e6eee` with 3 commits: `83b2dd3` (Q2.7 AFK tickets `10021–10026` through `api.assemble`), `84cbdef` (Q1.3b `Tasks.lua:70` uses `api.openSlots()`), and `a7b4538` (Q4.1 `Arena.lua` `math.floor` + `api.event("arena", count)`).
   - Independent QA verdict: **PASS** — **69/69** simulator suite PASS, **48/48** `adv_b7.lua` PASS, **36/36** independent negative/edge-case QA PASS, **4/4** cold reload PASS, **0 regressions / 0 new defects**. **Local-only; not pushed, not merged, Android NOT RUN.**
3. **Premium, Top-Up & Perks (Phase 1) — IMPLEMENTED & VERIFIED IN SIMULATOR (Claude Code High + Antigravity High).** Static audit in [PREMIUM.md](PREMIUM.md) & [inventory.csv](inventory.csv) (181 rows); [IDLE.md](IDLE.md) corrected; owner confirmed **Diamonds remain unlimited (`999,999,999`)**.
   - Local-only branch `feat/premium-diamond-perks` at `2ea35135545b06ecc4130fc2a303ff6f490aa286` (tree `40dbcddae219d536678a4cab59294e37c9f99dee`, 4 commits on top of `a7b4538`: `61cc05a`, `bc92dce`, `70efe93`, `2ea3513`) unlocks Super Perks (76), Subscribe Perks (135), Monthly Cards (139) + Monthly Card Shop (174), V13–V21 + V Gifts 1–21 + 30–60h AFK cap, Premium Packs Tab 408 (37 goods), and fixes Plague's inverted timed Ad/Event Perk checks.
   - Independent QA verdict ([PREMIUM-QA-2ea3513.md](PREMIUM-QA-2ea3513.md)): **PASS** — **70/70** simulator suite PASS, **48/48** `adv_b7` PASS, **30/30** independent negative QA PASS, **19/19** 2-process Build 6 migration + cold reload PASS, zero SDK/cash calls, 2 non-blocking Low notes (`Premium.lua:206` backward clock, `Premium.lua:222` `look()`). **Local-only; not pushed, not merged, Android NOT RUN.**

## Current work

| Work | Evidence and status | Next decision |
| --- | --- | --- |
| Build 7 source | GitHub `backup/build-7-85c137b` (`1678bed`) verified identical to local `85c137b` (`tree 812d6bc80d56919d0f095c73b19f6e7309737ea8`). | Keep the release branch unchanged. |
| Build 7 package | Unsigned pair in private Drive. Simulator 67/67. Phone testing and real-save upgrade NOT RUN. | Obtain device evidence before declaring device readiness. |
| Independent QA (Build 7 features), Antigravity High | [INDEPENDENT-QA.md](INDEPENDENT-QA.md) at `85c137b`: suite 67/67, extra checks 47/48 (P2 B3.1 FAIL), unsigned packages PASS, Android NOT RUN. | B3.1 fix submitted locally in `dbbcb92` / `56e6eee`; needs independent QA. |
| Save Integrity & Economy QA, Antigravity High | [SAVE-ECONOMY-QA.md](SAVE-ECONOMY-QA.md) at `85c137b`: PI-02 POSIX 21,726/21,726 PASS; cold reloads PASS; 2 P1 + 12 P2 + 3 P3 findings documented; Android NOT RUN. | Owner prioritizes Save/Economy hardening fixes after campaign QA. |
| Campaign & Main Quest, Claude High + Antigravity QA | [CAMPAIGN.md](CAMPAIGN.md) & [CAMPAIGN-QA-a7b4538.md](CAMPAIGN-QA-a7b4538.md): local `a7b4538` (`fix/campaign-quest-polish`) **VERIFIED** — 69/69 suite PASS, 48/48 `adv_b7` PASS, 36/36 negative QA PASS, 4/4 cold reload PASS, 0 regressions. Android NOT RUN. | **Next action #1:** Owner decides on pushing/PRing `fix/campaign-quest-polish` (`a7b4538`) and chooses next focus (Save/Economy P1–P2 hardening or Premium & Perks for unlimited Diamonds). |
| Premium items and Perks, Claude High + Antigravity QA | [PREMIUM.md](PREMIUM.md), [inventory.csv](inventory.csv) & [PREMIUM-QA-2ea3513.md](PREMIUM-QA-2ea3513.md): **Diamonds unlimited (`999,999,999`)**. Local `2ea3513` (`feat/premium-diamond-perks`) **VERIFIED** — 70/70 suite, 48/48 `adv_b7`, 30/30 negative, 19/19 cold reload PASS; 2 Low notes. Android NOT RUN. | **Next action:** Owner chooses between Save/Economy P1–P2 hardening, Phase 2 server-less cash windows, pushing verified local branch `2ea3513` to GitHub, or phone testing. |
| Idle Survivors comparison, Claude High | [IDLE.md](IDLE.md) complete and corrected (10,000 Draw Gift Box & Ultimate Card). | Backlog after campaign and premium pricing decision. |

## Source checkpoints

The original local chain used Build 6 candidate `c864c52`. Its tree matched GitHub main. The GitHub connector recreated five commits on top of [main at Build 6](https://github.com/athenax23x/plague-invader-offline/commit/29f52a6574c59028d982dac5d7d82309e1cb628a). Each recreated tree was checked against its local counterpart. Use the **GitHub** IDs in the cloud. The total change was 17 files, 370 additions and 25 deletions.

| Local | GitHub | Delivered change |
| --- | --- | --- |
| 4c8bab9 | [2e8c0e4](https://github.com/athenax23x/plague-invader-offline/commit/2e8c0e440aecd66a9365ee3a863e7147517fe23c) | Arena formation response preserves cache and emits one complete chat event. |
| dfac087 | [ea0bf30](https://github.com/athenax23x/plague-invader-offline/commit/ea0bf30c1071434c52140ba2199b81f007fca721) | Simulator gift probability list and visibility handling. |
| 7e78d01 | [b115bb0](https://github.com/athenax23x/plague-invader-offline/commit/b115bb0ff23d1e7eec483a08ace0548d873233bf) | Expedition late view update after zone destruction. Baseline for the earlier campaign audit. |
| a183997 | [53425ad](https://github.com/athenax23x/plague-invader-offline/commit/53425ad90a3b2ed925a633176a701a202583cc1e) | Heroic, Expedition, Resonance and Game Machine counters. |
| 85c137b | [1678bed](https://github.com/athenax23x/plague-invader-offline/commit/1678bed5011c250d74af8b3e904b673e238a4351) | Highest Ascend roster and duplicate dismissal protection. This is the Build 7 source. |

**Local-only post-Build 7 candidates (NOT on GitHub):**
- **Latest combined verified candidate (Campaign + Premium Phase 1):** `feat/premium-diamond-perks` `2ea35135545b06ecc4130fc2a303ff6f490aa286` (tree `40dbcddae219d536678a4cab59294e37c9f99dee`, commits `61cc05a`, `bc92dce`, `70efe93`, `2ea3513` on top of `a7b4538`) — **simulator QA PASS (70/70 suite, 48/48 `adv_b7`, 30/30 negative, 19/19 cold reload)**, see [PREMIUM-QA-2ea3513.md](PREMIUM-QA-2ea3513.md).
- Campaign-only verified candidate: `fix/campaign-quest-polish` `a7b45380a3aff4dabe8d759625483811f4f84c16` (tree `9755a63f0eb9ca1471f1d199d06440a60221d327`, commits `83b2dd3`, `84cbdef`, `a7b4538` on top of `56e6eee`) — **simulator QA PASS (0 regressions)**, see [CAMPAIGN-QA-a7b4538.md](CAMPAIGN-QA-a7b4538.md).
- Prior candidate: `fix/campaign-quest-flows` `56e6eee7a72d4e4f5f51f025a34c6f6a3e957c82` (tree `10226ef8edc00b4410cba267735c9e187fd54de1`) combining `fix/quest-old-save-progress` (`dbbcb92`), `fix/afk-fragments` (`542bac2`), and `fix/tower-result-per-fight` (`119986f`).

**Verified Build 7 tree** `812d6bc80d56919d0f095c73b19f6e7309737ea8`. The documentation branch has additional Markdown/CSV changes. Do not use its tree hash to check the APK.
