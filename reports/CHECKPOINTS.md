# Checkpoint register

Last reconciled 23 December 2026. [Start here](../HANDOFF.md) · [QA](QA.md) · [Campaign](CAMPAIGN.md) · [Crawler](CRAWLER.md) · [Idle audit](IDLE.md) · [Inputs](INPUTS.md)

## Coordinator handoff to Antigravity High

Assigned 23 December 2026 by the owner. Keep this register as the shared record for standalone Claude Code. Existing Claude completion notifications still belong to the originating session. Reconcile finished reports from both assignments before dispatching duplicate work.

1. **Independent QA assigned, results pending.** Test synthetic Build 6 to 7 save recovery, interrupted writes, fallback and subsequent reload. Then stress Diamond and item balances, duplicate claims, failed purchases, resets and persistence. Check existing PI-02 fixes first. Record simulator and device results separately.
2. **Campaign remains the first implementation priority.** Claude High has the [MAIN 49 failure](INDEPENDENT-QA.md) and the required side quest audit. Verify the submitted SHA with the stale six-slot save before accepting a fix. Preserve the separate campaign and deferred reward checks.
3. **Premium audit assigned to Claude High.** Reconcile both games' products, ads, vouchers and Perks. Flag repeatable Diamond gains before pricing. No shop implementation yet.
4. Publish sanitized English reports here and link each from this register. Preserve main and the Build 7 backup. Owner decides merges and handles signing. Exclude private inputs, saves, keys and raw logs.

## Current work

| Work | Evidence and status | Next decision |
| --- | --- | --- |
| Build 7 source | GitHub backup verified by fetching the branch and comparing its entire tree with the local release. No diff. | Keep the release branch unchanged. |
| Build 7 package | Unsigned pair in private Drive. Simulator passed 67/67. Phone testing and update over an existing save have not run. | Obtain device evidence before declaring device readiness. |
| Independent QA, Antigravity High | [Independent results](INDEPENDENT-QA.md) at `85c137b`. Suite 67/67, extra checks 47/48, unsigned packages PASS, Android NOT RUN. | P2 B3.1 confirmed on a simulated Build 6 save. Sent to the campaign investigator for regression and repair. |
| Campaign, Claude High | Assigned a new player-flow audit and targeted fixes on the same baseline. No later source candidate incorporated at this checkpoint. | See [coverage and open checks](CAMPAIGN.md). Check the latest branches before repeating work. |
| Premium items and Perks | Owner requested Diamond purchases for all premium items in Plague Offline. Claude High audit assigned across both games. Implementation pending after campaign. | Map grants, limits and missing server data. Check packs returning Diamonds for repeatable profit before setting prices. |
| Idle Survivors comparison, Claude High | [Static report complete](IDLE.md). 10 gameplay systems, 6 event types plus 3 variants and 12 extensions identified. | Revisit after campaign. No server schedules or runtime compatibility verified. |

## Source checkpoints

The original local chain used Build 6 candidate `c864c52`. Its tree matched GitHub main. The GitHub connector recreated five commits on top of [main at Build 6](https://github.com/athenax23x/plague-invader-offline/commit/29f52a6574c59028d982dac5d7d82309e1cb628a). Each recreated tree was checked against its local counterpart. Use the **GitHub** IDs in the cloud. The total change was 17 files, 370 additions and 25 deletions.

| Local | GitHub | Delivered change |
| --- | --- | --- |
| 4c8bab9 | [2e8c0e4](https://github.com/athenax23x/plague-invader-offline/commit/2e8c0e440aecd66a9365ee3a863e7147517fe23c) | Arena formation response preserves cache and emits one complete chat event. |
| dfac087 | [ea0bf30](https://github.com/athenax23x/plague-invader-offline/commit/ea0bf30c1071434c52140ba2199b81f007fca721) | Simulator gift probability list and visibility handling. |
| 7e78d01 | [b115bb0](https://github.com/athenax23x/plague-invader-offline/commit/b115bb0ff23d1e7eec483a08ace0548d873233bf) | Expedition late view update after zone destruction. Baseline for the earlier campaign audit. |
| a183997 | [53425ad](https://github.com/athenax23x/plague-invader-offline/commit/53425ad90a3b2ed925a633176a701a202583cc1e) | Heroic, Expedition, Resonance and Game Machine counters. |
| 85c137b | [1678bed](https://github.com/athenax23x/plague-invader-offline/commit/1678bed5011c250d74af8b3e904b673e238a4351) | Highest Ascend roster and duplicate dismissal protection. This is the Build 7 source. |

**Verified tree** `812d6bc80d56919d0f095c73b19f6e7309737ea8`. The documentation branch has additional Markdown changes. Do not use its tree hash to check the APK.
