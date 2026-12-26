# Hybrid Tactical Combat · Claude Code session handoff

Work in `athenax23x/plague-invader-offline` for personal offline Android play. This brief is self-contained. No previous conversation, local checkout, session memory or installed APK is required to understand the assignment. Reply to the owner in Indonesian. Write repository notes in English.

**Owner priority** — Read the current [combat redesign](MASTER-PROMPT.md) and [paired gameplay checks](QA.md) first. Start with real pre-battle positioning and two skill options, Auto and Manual, on the same board. Direct steering and tactical queues remain optional follow-up work. The two questionnaires reused numbers. Use the named choices in the current redesign to interpret them. The latest discussion is design work. The new mechanics are proposals for validation, with no claim of implementation or Android verification. This branch contains instructions only.

## Find the right starting point

1. Inspect the working tree, active branch, remotes and open work. Preserve local edits. Read `CLAUDE.md`, `AGENTS.md` and the relevant queue entry. Reconcile earlier priorities against this owner request.
2. Locate the latest combined source via the **remote** [handoff](https://github.com/athenax23x/plague-invader-offline/blob/docs/claude-cloud-handoff/HANDOFF.md) and [checkpoint register](https://github.com/athenax23x/plague-invader-offline/blob/docs/claude-cloud-handoff/reports/CHECKPOINTS.md). The source branch can have an older root handoff. The docs branch carries reports separately.
3. The reviewed Build 18 combined source is `fix/behemoth-collectible` at `f30bf481febcbd66d0364474e38ae289e7f0018b` after PR #22. Older handoff material names Build 17 (`be48682`). Verify current ancestry before continuing. Preserve newer combined changes. Do not start from `main`, the instructions branch, or a stale Build 17 checkout.
4. Read [the master prompt](MASTER-PROMPT.md) and [acceptance checks](QA.md). Keep the remote docs ref available after switching to the source. [PvP roadmap](PVP-ROADMAP.md) is for later sessions.
5. Resume an existing matching candidate if one exists. Otherwise create a separate feature branch from the verified combined source for the corrective work. Continue the existing implementation thread. Keep the instructions branch and source baseline intact. Do not overwrite another session's changes.

### Reading from a fresh clone

These commands fetch reference material without changing the current checkout. If the remote has another name, substitute it for `origin`. If a branch has moved, compare against the recorded SHAs. If SSH or Git access is unavailable, use the connected repository reader for these same paths.

```bash
git status --short --branch
git fetch origin refs/heads/docs/hybrid-combat:refs/remotes/origin/docs/hybrid-combat refs/heads/docs/claude-cloud-handoff:refs/remotes/origin/docs/claude-cloud-handoff
git show origin/docs/claude-cloud-handoff:HANDOFF.md | head -n 24
git show origin/docs/claude-cloud-handoff:reports/CHECKPOINTS.md | head -n 35
git fetch origin fix/behemoth-collectible
for f in START-HERE MASTER-PROMPT QA Plague-Invader-Hybrid-Combat-Claude PVP-ROADMAP; do
  git show "origin/docs/hybrid-combat:docs/hybrid-combat/$f.md"
done
```

## Next checkpoint

For the next implementation session, prove the placement-only and skill-only comparisons in the merged client first. Then test backline selection, repeated ranged attacks and directed healing. Preserve an independent legacy Auto path. Work in reversible increments. Preserve Full Auto and the original speed option. Keep the original brief's historical first-patch directions as background. Report missing proof rather than substituting new buttons. Keep separate regression fixes isolated.

Consult [private input setup](https://github.com/athenax23x/plague-invader-offline/blob/docs/claude-cloud-handoff/reports/INPUTS.md) for a clean simulator. A cloud session may lack private bundles or a phone. Run independent checks where possible and give the precise missing input for each blocked check. Never commit binaries, extracted original content, private archives, signing material, personal saves or raw logs.

Finish each session with the verified base, candidate branch and SHA if committed, input version, actual tests and results, separate Android status, next action and a short Indonesian phone test. Record whether changes are local or on GitHub. The owner authorized this instructions upload. Follow the current owner's scope for later code publication. No direct main push, merge, signing, APK release or distribution is part of this handoff.
