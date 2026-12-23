# Resume Plague Invader Offline in Claude Code

**23 December 2026 · Build 7 · Plague Invader 1.0.38 (56) · ARM64**

**Owner decision, 23 December 2026.** After campaign work, make every premium item in Plague Offline purchasable with existing Diamonds, including paid Perks. This supersedes the Idle audit recommendation to skip paid packs. **Diamonds remain unlimited (`999,999,999`),** confirmed by the owner on 23 December 2026 — so Diamond-returning products do not create finite-currency loops, and "buy with Diamonds" acts as an unlock/claim flow. Prices are undecided. Build 7 does not include this change.

The owner's first priority is **campaign progression and the side quests it requires**. Check the latest [checkpoint register](reports/CHECKPOINTS.md) before choosing work. Reply to the owner in Indonesian. Write repository reports in English.

## Start on the correct source

| GitHub branch | Purpose |
| --- | --- |
| [docs/claude-cloud-handoff](https://github.com/athenax23x/plague-invader-offline/tree/docs/claude-cloud-handoff) | This guide and the reports. Read the latest remote copy. |
| [backup/build-7-85c137b](https://github.com/athenax23x/plague-invader-offline/tree/backup/build-7-85c137b) | Verified source for the unsigned Build 7 APKs. Preserve this snapshot. |
| main | Build 6 at `29f52a6` at handoff. PRs 9–20 merged. Build 7 remains separate. |

Use a clean cloud workspace with access to this repository. Check current branches and open PRs before changing code. If the register names a newer candidate, review its diff and status before resuming. Otherwise use the verified backup. The earlier [workspace guide](https://github.com/athenax23x/plague-invader-offline/blob/1678bed5011c250d74af8b3e904b673e238a4351/HANDOFF.md) and the active queue are historical snapshots for release status.

```bash
git status --short --branch
git fetch origin refs/heads/docs/claude-cloud-handoff:refs/remotes/origin/docs/claude-cloud-handoff refs/heads/backup/build-7-85c137b:refs/remotes/origin/backup/build-7-85c137b
git show origin/docs/claude-cloud-handoff:reports/CHECKPOINTS.md
base=origin/backup/build-7-85c137b
test "$(git rev-parse "$base")" = 1678bed5011c250d74af8b3e904b673e238a4351 || exit 1
test "$(git rev-parse "$base^{tree}")" = 812d6bc80d56919d0f095c73b19f6e7309737ea8 || exit 1
```

If starting new work from this baseline, create a separate branch for the specific issue from `$base`. Keep any existing changes. Read [AGENTS.md](AGENTS.md), [the queue](TASKS.md#active-queue), and only the relevant code map and tests. Access reports from a source branch with `git show origin/docs/claude-cloud-handoff:reports/QA.md`. The Windows checkout, T3 sessions and private Drive connections do not automatically follow you into the cloud.

## Work order

1. [Campaign and quest audit](reports/CAMPAIGN.md) & [Independent QA on `56e6eee`](reports/CAMPAIGN-QA-56e6eee.md). Independent QA on local-only candidate `56e6eee` completed: 69/69 suite PASS, 48/48 `adv_b7` PASS, 3/3 cold reload PASS, with 2 edge-case defects (`Q2.7` P2 AFK tickets `10021–10026` leaking raw `30004` fragments; `Q1.3b` P3 inflated stale `S.resonanceSlots`). Awaits owner decision on follow-up fix vs push/PR.
2. [Save Integrity and Economy Stress Test QA](reports/SAVE-ECONOMY-QA.md), [Build 7 independent QA](reports/INDEPENDENT-QA.md), [Build 7 QA](reports/QA.md) and [all 67 simulator results](reports/SUITE.md). Review the Save Integrity (1 P1, 2 P2, 3 P3) and Economy Stress Test (1 P1, 10 P2) findings before hardening or finite-currency changes. [Crawler triage](reports/CRAWLER.md) explains the 18 diagnostic errors and 13 unsupported request types.
3. [Premium, top-up and Perks audit](reports/PREMIUM.md) and [181-row product inventory](reports/inventory.csv). Static mapping complete. Owner confirmed **Diamonds stay unlimited (`999,999,999`)**; implementation remains queued after campaign work, with prices and server-only pack contents to be defined.
4. [Private inputs and reproduction](reports/INPUTS.md). Two standalone checks can run without Drive. Keep private input files, APKs, keys, extracted game data, personal saves and raw logs outside Git.
5. [Idle Survivors audit](reports/IDLE.md). Backlog after campaign (corrected for 10,000 Draw Gift Box and Ultimate Card). No Idle features are in Build 7.

## Keeping this handoff usable

The owner wants checkpoints and reports on GitHub. Record each new checkpoint on this documentation branch with its remote source SHA, input version, reproduction, changes, checks, remaining issues and next action. Link the corresponding report. Keep local-only changes explicitly marked until their source is available on GitHub. Keep code changes on separate issue branches. A backup or audit does not authorize merging, releasing an APK, publishing private assets, or changing signing credentials.
