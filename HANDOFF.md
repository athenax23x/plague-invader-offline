# Resume Plague Invader Offline in Claude Code

**23 December 2026 · Build 7 · Plague Invader 1.0.38 (56) · ARM64**

**Owner decision, 23 December 2026.** After campaign work, make every premium item in Plague Offline purchasable with existing Diamonds, including paid Perks. This supersedes the Idle audit recommendation to skip paid packs. **Diamonds remain unlimited (`999,999,999`),** confirmed by the owner on 23 December 2026 — so Diamond-returning products do not create finite-currency loops, and "buy with Diamonds" acts as an unlock/claim flow. Prices are undecided. Build 7 does not include this change.

The owner's first priority is **campaign progression and the side quests it requires**. Check the latest [checkpoint register](reports/CHECKPOINTS.md) before choosing work. Reply to the owner in Indonesian. Write repository reports in English.

## Start on the correct source

| GitHub branch | Purpose |
| --- | --- |
| [docs/claude-cloud-handoff](https://github.com/athenax23x/plague-invader-offline/tree/docs/claude-cloud-handoff) | This guide and all verified reports. Always read the latest remote copy first. |
| [feat/premium-phase-2](https://github.com/athenax23x/plague-invader-offline/tree/feat/premium-phase-2) | **Latest combined source tip** (`71af4f4`, tree `d7e72660`). Contains Campaign Polish + Premium Phase 1 + Save/Economy Hardening + Premium Phase 2. Author 72/72 PASS; independent QA in progress (check `CHECKPOINTS.md`). |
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
  refs/heads/feat/premium-phase-2:refs/remotes/origin/feat/premium-phase-2 \
  refs/heads/fix/save-economy-hardening:refs/remotes/origin/fix/save-economy-hardening
git show origin/docs/claude-cloud-handoff:reports/CHECKPOINTS.md

# Verify latest combined tip (Campaign Polish + Premium Phase 1 + Save/Economy Hardening + Premium Phase 2)
tip=origin/feat/premium-phase-2
test "$(git rev-parse "$tip")" = 71af4f45184437a4b2829eb14cdfca52d811eab5 || exit 1
test "$(git rev-parse "$tip^{tree}")" = d7e726607ea379408339e7f1b5bd97117ab89b96 || exit 1
```

If starting new work from the latest tip, create a separate branch from `$tip` (check `reports/CHECKPOINTS.md` first to see whether `71af4f4` independent QA passed or flagged any small fix!). Keep `main` (`29f52a6`) and `backup/build-7-85c137b` (`1678bed`) untouched. Read [AGENTS.md](AGENTS.md), [CODEMAP.md](CODEMAP.md), and only the relevant module/test files. Access any report from a source branch with `git show origin/docs/claude-cloud-handoff:reports/<FILE>.md`. The Windows checkout, T3 sessions and private Drive connections do not follow you into the cloud — remember **no merge to `main`, no force push, no APK signing, and no private assets/logs/saves/keys in Git**.

## What is already done (stacked cleanly on Build 7 `85c137b` → `71af4f4`)

1. **Campaign & Main Quest polish** (`origin/fix/campaign-quest-polish` @ `a7b4538`, tree `9755a63f`) — **VERIFIED** ([CAMPAIGN.md](reports/CAMPAIGN.md), [CAMPAIGN-QA-a7b4538.md](reports/CAMPAIGN-QA-a7b4538.md)): B3.1 MAIN 49 & old-save MAIN 42/51, AFK fragments + all 6 AFK tickets `10021–10026` + MAIN 17, concurrent Main/Faction Tower result isolation, Arena 5× quick-fight counter. 69/69 suite, 48/48 `adv_b7`, 36/36 negative, 4/4 cold reload PASS.
2. **Premium Items & Perks Phase 1** (`origin/feat/premium-diamond-perks` @ `2ea3513`, tree `40dbcdda`) — **VERIFIED** ([PREMIUM.md](reports/PREMIUM.md), [PREMIUM-QA-2ea3513.md](reports/PREMIUM-QA-2ea3513.md), [inventory.csv](reports/inventory.csv)): Super Perks (76), Subscribe Perks (135) with all 5 buffs, Monthly Cards (139) + Monthly Card Shop (174), V Levels 13–21 + V Gifts 1–21 + 30–60h AFK cap, Premium Packs Tab 408 (37 goods), Ad/Event Perk client bug fixes. Diamonds stay **unlimited (`999,999,999`)**. 70/70 suite, 48/48 `adv_b7`, 30/30 negative, 19/19 cold reload PASS.
3. **Save Integrity & Economy Hardening** (`origin/fix/save-economy-hardening` @ `d4af552`, tree `a66b9cc2`) — **VERIFIED** ([SAVE-ECONOMY-QA.md](reports/SAVE-ECONOMY-QA.md), [HARDENING-QA-d4af552.md](reports/HARDENING-QA-d4af552.md)): `Save.Write` pre-rotation `parse()` validation + cycle/non-finite-key/Windows-rename safety, minimal-save `Server.Init` backfill, `TransformSecretTreasure` client-window direction & validation, Choice Box / `ShopBuy` atomicity / `api.pay` duplicate-ID / Chapter Box / Hero Book / nil-gift Mail / `Profile.lua` portrait deduction, monotonic daily/weekly reset guards. `test/save.lua` 57,638/57,638 PASS (POSIX+Windows), 71/71 suite, 48/48 `adv_b7`, 21/21 negative + 3/3 cold reload PASS.
4. **Premium Phase 2 + remaining monotonic clocks** (`origin/feat/premium-phase-2` @ `71af4f4`, tree `d7e72660`, 11 commits) — **Pushed to GitHub; author 72/72 PASS; independent QA in progress (check `reports/CHECKPOINTS.md` for `PREMIUM-PHASE2-QA-71af4f4.md`)**: First Top-Up / Great Offers / Fancy Gifts (56) + real V EXP, Monthly & Growth Funds (140/141), Daily/Weekly/One-Tap Packs + Super Weekly Card + Piggy Bank + Campaign Packs, War Order Passes, Core Modules `37150–37158` → Titan Cores, remaining 7 monotonic clock guards, `test/premium_phase2.lua`, `CODEMAP.md`.
5. **Backlog / Next work for Claude Code Cloud:**
   - Check `reports/CHECKPOINTS.md` for the final `71af4f4` independent QA verdict; fix any flagged findings first on a branch from `origin/feat/premium-phase-2`.
   - When the owner approves, prepare clean PR(s) from the verified branch(es) toward `main` (never merge or push `main` directly) and coordinate Android Build 8 device checklist (owner signs APKs themselves).
   - Later backlog (only if owner prioritizes): [Idle Survivors audit](reports/IDLE.md) features, or any remaining event-only cash windows needing custom offline event schedules.
   - Always keep [Private inputs and reproduction](reports/INPUTS.md) rules: no APKs, keys, extracted game data, personal saves, or raw logs in Git.

## Keeping this handoff usable

The owner wants checkpoints and reports on GitHub. Record each new checkpoint on this documentation branch with its remote source SHA, input version, reproduction, changes, checks, remaining issues and next action. Link the corresponding report. Keep local-only changes explicitly marked until their source is available on GitHub. Keep code changes on separate issue branches. A backup or audit does not authorize merging, releasing an APK, publishing private assets, or changing signing credentials.
