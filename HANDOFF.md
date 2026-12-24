# Resume Plague Invader Offline in Claude Code

**23 December 2026 · Build 7 · Plague Invader 1.0.38 (56) · ARM64**

**Owner decision, 23 December 2026.** After campaign work, make every premium item in Plague Offline purchasable with existing Diamonds, including paid Perks. This supersedes the Idle audit recommendation to skip paid packs. **Diamonds remain unlimited (`999,999,999`),** confirmed by the owner on 23 December 2026 — so Diamond-returning products do not create finite-currency loops, and "buy with Diamonds" acts as an unlock/claim flow. Prices are undecided. Build 7 does not include this change.

The owner's first priority is **campaign progression and the side quests it requires**. Check the latest [checkpoint register](reports/CHECKPOINTS.md) before choosing work. Reply to the owner in Indonesian. Write repository reports in English.

**PvP direction (23 December 2026).** The owner gave a master prompt for offline Hero-vs-Hero play. The first deliverable, an audit, is in [reports/PVP-AUDIT-8ca4c74.md](reports/PVP-AUDIT-8ca4c74.md). The owner approved the recommended first fix: the watch effects now work in fights ([reports/WATCH-EFFECTS-3d51e19.md](reports/WATCH-EFFECTS-3d51e19.md)). Nothing else from the audit is approved yet.

## Start on the correct source

| GitHub branch | Purpose |
| --- | --- |
| [docs/claude-cloud-handoff](https://github.com/athenax23x/plague-invader-offline/tree/docs/claude-cloud-handoff) | This guide and all verified reports. Always read the latest remote copy first. |
| [fix/tough-rivals](https://github.com/athenax23x/plague-invader-offline/tree/fix/tough-rivals) | **Latest combined source tip** (`e3729ab`). `fix/arena-rivals` plus fully developed PvP opponents worth 102–111% of the player, with mecha and Behemoth. 110/110 and 8/8 walks on Linux; Android and independent QA NOT RUN; source of Build 13. See [TOUGH-RIVALS-e3729ab.md](reports/TOUGH-RIVALS-e3729ab.md). |
| [fix/arena-rivals](https://github.com/athenax23x/plague-invader-offline/tree/fix/arena-rivals) | Contained in the tip (`e332afa`, tree `81d64b01`), source of Build 12. `fix/watch-attribute-skills` plus fights skipped against strong opponents, the shown arena opponents and SSS opponent teams. 109/109 and 8/8 walks on Linux; Android and independent QA NOT RUN. See [ARENA-RIVALS-e332afa.md](reports/ARENA-RIVALS-e332afa.md). |
| [fix/watch-attribute-skills](https://github.com/athenax23x/plague-invader-offline/tree/fix/watch-attribute-skills) | Previous combined tip, source of Build 11 (`3d51e19`, tree `6d140b74`). `fix/phone-build10` (`8ca4c74`) plus watch effects that work in fights. 107/107 and 8/8 walks on Linux; Android and independent QA NOT RUN. See [WATCH-EFFECTS-3d51e19.md](reports/WATCH-EFFECTS-3d51e19.md). |
| [fix/phone-build10](https://github.com/athenax23x/plague-invader-offline/tree/fix/phone-build10) | Previous combined tip (`8ca4c74`, tree `93301c11`). `8a3d6ae` plus the findings of the phone run of Build 10 and the feature audit (`e728e1a`), then line-ups that count in fights between heroes. 106/106 and 8/8 walks on Linux; Android and independent QA NOT RUN. See [BUILD10-AUDIT.md](reports/BUILD10-AUDIT.md) and [LINEUP-8ca4c74.md](reports/LINEUP-8ca4c74.md). |
| [fix/phone-build9](https://github.com/athenax23x/plague-invader-offline/tree/fix/phone-build9) | Contained in the tip, source of Build 10 (`8a3d6ae`, tree `6b2d317c`). `37f2d30` plus the findings of the phone run of Build 9. 104/104 and 8/8 walks on Linux. Its parent `06e693e` passed independent simulator QA; **Android and re-QA NOT RUN**. See [PHONE-BUILD9-FIX-06e693e.md](reports/PHONE-BUILD9-FIX-06e693e.md). |
| [fix/phone-build8](https://github.com/athenax23x/plague-invader-offline/tree/fix/phone-build8) | Contained in the tip, source of Build 9 (`37f2d30`, tree `b4c1a578`). `9bd924c` plus the fixes from the first phone run of Build 8 and a strict interface simulator. 99/99 and 8/8 walks on Linux; **Android and independent QA NOT RUN**. See [PHONE-BUILD8-FIX-37f2d30.md](reports/PHONE-BUILD8-FIX-37f2d30.md). |
| [feat/idle-client](https://github.com/athenax23x/plague-invader-offline/tree/feat/idle-client) | Contained in the tip, source of Build 8 (`9bd924c`, tree `9b08f8fb`). Everything below on the client and asset pack of Idle Survivors, with its features. Simulator 97/97 on Linux; **Android and independent QA NOT RUN**. See [IDLE-PORT-9bd924c.md](reports/IDLE-PORT-9bd924c.md). |
| [feat/championship](https://github.com/athenax23x/plague-invader-offline/tree/feat/championship) | Contained in the tip, and the fallback that still uses Plague's own asset pack (`8f944cd`, tree `0b33adf7`). Everything below plus all features open early and computer opponents in every arena and the Championship. Simulator 90/90 on Linux; **independent QA NOT RUN**. See [RIVALS-8f944cd.md](reports/RIVALS-8f944cd.md). |
| [test/strict-lists](https://github.com/athenax23x/plague-invader-offline/tree/test/strict-lists) | Contained in the tip (`1ff487f`, tree `7ff599ac`). `a4abc19` plus a stricter simulator; the mod is the same. |
| [fix/battle-late-fold](https://github.com/athenax23x/plague-invader-offline/tree/fix/battle-late-fold) | Contained in the tip (`a4abc19`, tree `d5cc8156`). `71af4f4` plus the three QA fixes and all owner reports so far. Simulator 76/76 on Linux; **independent re-QA NOT RUN**. See [PHONE-REPORT-FIX-a4abc19.md](reports/PHONE-REPORT-FIX-a4abc19.md). |
| [fix/vehicle-page-empty](https://github.com/athenax23x/plague-invader-offline/tree/fix/vehicle-page-empty) | Contained in the tip (`418ee40`). Vehicle evolution page. |
| [fix/hero-filter-overlap](https://github.com/athenax23x/plague-invader-offline/tree/fix/hero-filter-overlap) | Contained in the tip (`3b8f93c`). Place of the hero filter button. See [PREMIUM-PHASE2-FIX-3b8f93c.md](reports/PREMIUM-PHASE2-FIX-3b8f93c.md). |
| [fix/vehicle-task-list](https://github.com/athenax23x/plague-invader-offline/tree/fix/vehicle-task-list) | Contained in the tip (`27cb909`). Vehicle evolution task list. |
| [fix/premium-phase2-qa](https://github.com/athenax23x/plague-invader-offline/tree/fix/premium-phase2-qa) | Contained in the tip (`ca6fc84`). Only the three QA fixes. |
| [feat/premium-phase-2](https://github.com/athenax23x/plague-invader-offline/tree/feat/premium-phase-2) | Earlier candidate (`71af4f4`, tree `d7e72660`). Independent QA FAIL, 3 defects, fixed in the tip. |
| [fix/save-economy-hardening](https://github.com/athenax23x/plague-invader-offline/tree/fix/save-economy-hardening) | **Latest independently QA-verified source tip** (`d4af552`, tree `a66b9cc2`). Contains Campaign Polish + Premium Phase 1 + Save/Economy Hardening (71/71 suite, 57,638/57,638 `save.lua`, 48/48 `adv_b7` PASS). |
| [feat/premium-diamond-perks](https://github.com/athenax23x/plague-invader-offline/tree/feat/premium-diamond-perks) | Verified Campaign Polish + Premium Phase 1 checkpoint (`2ea3513`, tree `40dbcdda`). |
| [fix/campaign-quest-polish](https://github.com/athenax23x/plague-invader-offline/tree/fix/campaign-quest-polish) | Verified Campaign & Main Quest polish checkpoint (`a7b4538`, tree `9755a63f`). |
| [backup/build-7-85c137b](https://github.com/athenax23x/plague-invader-offline/tree/backup/build-7-85c137b) | Verified source for the unsigned Build 7 APKs (`1678bed`, tree `812d6bc8`). Preserve unchanged. |
| main | Build 6 at `29f52a6` (PRs 9–20 merged). Do not push or merge directly. |

Use a clean cloud workspace with access to this repository. Check current branches and open PRs before changing code. If the register names a newer candidate, review its diff and status before resuming. Otherwise use the verified backup. The earlier [workspace guide](https://github.com/athenax23x/plague-invader-offline/blob/1678bed5011c250d74af8b3e904b673e238a4351/HANDOFF.md) and the active queue are historical snapshots for release status.

```bash
git status --short --branch
git fetch origin \
  refs/heads/docs/claude-cloud-handoff:refs/remotes/origin/docs/claude-cloud-handoff \
  refs/heads/fix/phone-build10:refs/remotes/origin/fix/phone-build10 \
  refs/heads/fix/watch-attribute-skills:refs/remotes/origin/fix/watch-attribute-skills \
  refs/heads/fix/arena-rivals:refs/remotes/origin/fix/arena-rivals \
  refs/heads/fix/save-economy-hardening:refs/remotes/origin/fix/save-economy-hardening
git show origin/docs/claude-cloud-handoff:reports/CHECKPOINTS.md

# Verify latest combined tip (phone fixes on top of everything before)
tip=origin/fix/arena-rivals
test "$(git rev-parse "$tip")" = e332afa445e1105973ff8c9538ba19703cfb1345 || exit 1
test "$(git rev-parse "$tip^{tree}")" = 81d64b017af81bb2a1e3606c08c4171e99b0de26 || exit 1
```

If starting new work from the latest tip, create a separate branch from `$tip` (check `reports/CHECKPOINTS.md` first). Keep `main` (`29f52a6`) and `backup/build-7-85c137b` (`1678bed`) untouched. Read [AGENTS.md](AGENTS.md), [CODEMAP.md](CODEMAP.md), and only the relevant module/test files. Access any report from a source branch with `git show origin/docs/claude-cloud-handoff:reports/<FILE>.md`. The Windows checkout, T3 sessions and private Drive connections do not follow you into the cloud — remember **no merge to `main`, no force push, no APK signing, and no private assets/logs/saves/keys in Git**.

## What is already done (stacked cleanly on Build 7 `85c137b` → `71af4f4`)

1. **Campaign & Main Quest polish** (`origin/fix/campaign-quest-polish` @ `a7b4538`, tree `9755a63f`) — **VERIFIED** ([CAMPAIGN.md](reports/CAMPAIGN.md), [CAMPAIGN-QA-a7b4538.md](reports/CAMPAIGN-QA-a7b4538.md)): B3.1 MAIN 49 & old-save MAIN 42/51, AFK fragments + all 6 AFK tickets `10021–10026` + MAIN 17, concurrent Main/Faction Tower result isolation, Arena 5× quick-fight counter. 69/69 suite, 48/48 `adv_b7`, 36/36 negative, 4/4 cold reload PASS.
2. **Premium Items & Perks Phase 1** (`origin/feat/premium-diamond-perks` @ `2ea3513`, tree `40dbcdda`) — **VERIFIED** ([PREMIUM.md](reports/PREMIUM.md), [PREMIUM-QA-2ea3513.md](reports/PREMIUM-QA-2ea3513.md), [inventory.csv](reports/inventory.csv)): Super Perks (76), Subscribe Perks (135) with all 5 buffs, Monthly Cards (139) + Monthly Card Shop (174), V Levels 13–21 + V Gifts 1–21 + 30–60h AFK cap, Premium Packs Tab 408 (37 goods), Ad/Event Perk client bug fixes. Diamonds stay **unlimited (`999,999,999`)**. 70/70 suite, 48/48 `adv_b7`, 30/30 negative, 19/19 cold reload PASS.
3. **Save Integrity & Economy Hardening** (`origin/fix/save-economy-hardening` @ `d4af552`, tree `a66b9cc2`) — **VERIFIED** ([SAVE-ECONOMY-QA.md](reports/SAVE-ECONOMY-QA.md), [HARDENING-QA-d4af552.md](reports/HARDENING-QA-d4af552.md)): `Save.Write` pre-rotation `parse()` validation + cycle/non-finite-key/Windows-rename safety, minimal-save `Server.Init` backfill, `TransformSecretTreasure` client-window direction & validation, Choice Box / `ShopBuy` atomicity / `api.pay` duplicate-ID / Chapter Box / Hero Book / nil-gift Mail / `Profile.lua` portrait deduction, monotonic daily/weekly reset guards. `test/save.lua` 57,638/57,638 PASS (POSIX+Windows), 71/71 suite, 48/48 `adv_b7`, 21/21 negative + 3/3 cold reload PASS.
4. **Premium Phase 2 + remaining monotonic clocks** (`origin/feat/premium-phase-2` @ `71af4f4`, tree `d7e72660`, 11 commits) — **Pushed to GitHub; Independent QA FAIL (3 targeted defects, 0 regressions)** ([PREMIUM-PHASE2-QA-71af4f4.md](reports/PREMIUM-PHASE2-QA-71af4f4.md)): 72/72 suite, 48/48 `adv_b7`, 57,638/57,638 `test/save.lua`, and 8/8 cold reload PASS (`cashCalls=0`), **but 3 defects needed a follow-up fix; all three are fixed in `ca6fc84`, re-QA NOT RUN**:
   - **P1 (`CarrierNuclear.lua:197-253`):** Cold-boot login crash (`carriernucleardata.lua.txt:56`) when `onEnterGame` settles legacy waiting cores (`S.items[61001]`) and emits `ProtoID_PushCoreUpdate` before client calls `ProtoID_GetTitanCoreInfo`. Fix: suppress `PushCoreUpdate` during `onEnterGame` and guard uninitialized `coreGrid`.
   - **P2 (`Bag.lua:134`):** `TimeModel.GetOffDay` uses `math.abs`, so rolling clock backward pays out future days of Super Weekly Card (`40104`) and all `DAILY` repeat boxes. Fix: use signed `api.daysSince(box.created) + 1`.
   - **P3 (`Bag.lua:125`):** `ProtoID_UseRepeatGift` crashes with `table index is NaN` on `p.id = 0/0`. Fix: use `(api.whole(p.id) or 0) - ID`.
5. **QA fixes and owner reports** (`origin/fix/hero-filter-overlap` @ `3b8f93c`) — **PASS in the Linux simulator, re-QA NOT RUN** ([PREMIUM-PHASE2-FIX-3b8f93c.md](reports/PREMIUM-PHASE2-FIX-3b8f93c.md)): the three defects above, the vehicle evolution task list and the hidden hero filter button. 76/76 suite, 57,638/57,638 `test/save.lua`.
6. **Phone report** (`origin/fix/battle-late-fold` @ `a4abc19`) — **PASS in the Linux simulator, QA NOT RUN** ([PHONE-REPORT-FIX-a4abc19.md](reports/PHONE-REPORT-FIX-a4abc19.md)): the vehicle evolution page was empty or stale, and an error after fights. 76/76 suite.
7. **Early features and computer opponents** (`origin/feat/championship` @ `8f944cd`) — **PASS in the Linux simulator, QA NOT RUN** ([RIVALS-8f944cd.md](reports/RIVALS-8f944cd.md)): no feature waits for the campaign, and Normal, Pinnacle and 3v3 Arena and the Championship have opponents in six levels. 90/90 suite, 57,638/57,638 `test/save.lua`.
8. **Idle Survivors features and asset pack** (`origin/feat/idle-client` @ `9bd924c`) — **PASS in the Linux simulator, Android and QA NOT RUN** ([IDLE-PORT-9bd924c.md](reports/IDLE-PORT-9bd924c.md)): everything from Idle Survivors except Explore the Street and features that need other players. Tests need the merged client, see README on that branch. 97/97 suite, 57,638/57,638 `test/save.lua`.
9. **First phone run of Build 8** (`origin/fix/phone-build8` @ `37f2d30`) — **PASS in the Linux simulator, Android and QA NOT RUN** ([PHONE-BUILD8-FIX-37f2d30.md](reports/PHONE-BUILD8-FIX-37f2d30.md)): black map and city pages and ten smaller faults.
10. **Next work:**
   - Build 8 loads its asset pack on the phone but is not playable. Build 9 was made from `37f2d30` and given to the owner unsigned; the owner ran it and called it good overall; the findings are fixed in `06e693e` ([PHONE-BUILD9-FIX-06e693e.md](reports/PHONE-BUILD9-FIX-06e693e.md)), and Build 10 was made from `8a3d6ae`. The owner ran it; the findings and the gaps of a feature audit are fixed in `e728e1a` ([BUILD10-AUDIT.md](reports/BUILD10-AUDIT.md)). Line-ups count in fights between heroes since `8ca4c74` ([LINEUP-8ca4c74.md](reports/LINEUP-8ca4c74.md)). No Build 11 yet. Independent QA of `71af4f4..37f2d30` is still open. A PR toward `main` needs the owner's word. The owner signs APKs. Build 11 was made from `3d51e19` (line-ups and watch effects) and given to the owner unsigned; it has not been run on the phone yet ([WATCH-EFFECTS-3d51e19.md](reports/WATCH-EFFECTS-3d51e19.md)).
   - Later backlog: any remaining event-only cash windows needing custom offline event schedules.
   - Always keep [Private inputs and reproduction](reports/INPUTS.md) rules: no APKs, keys, extracted game data, personal saves, or raw logs in Git.

## Keeping this handoff usable

The owner wants checkpoints and reports on GitHub. Record each new checkpoint on this documentation branch with its remote source SHA, input version, reproduction, changes, checks, remaining issues and next action. Link the corresponding report. Keep local-only changes explicitly marked until their source is available on GitHub. Keep code changes on separate issue branches. A backup or audit does not authorize merging, releasing an APK, publishing private assets, or changing signing credentials.
