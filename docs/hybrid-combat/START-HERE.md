# Plague Invader Offline · Tactical Arena

**Design reset after Build 18.** The owner retired the earlier gameplay plans. These five files on `docs/hybrid-combat` replace earlier questionnaires, old master prompts and inherited phase plans. The [previous snapshot](https://github.com/athenax23x/plague-invader-offline/tree/8eb0f752df61dbdeb7a795f18b782e5dbe8a3b4e/docs/hybrid-combat) is historical only. Existing code, saves and working modes remain intact. The owner is designing the mode. This change concerns documentation only.

Start with [the player's experience](Plague-Invader-Hybrid-Combat-Claude.md), then [the current design](MASTER-PROMPT.md), [implementation sequence](PVP-ROADMAP.md) and [acceptance tests](QA.md). Use Indonesian with the owner and English in repository notes. If project instructions mention approved earlier decisions, use this revision for current gameplay scope. Do not import old feature lists.

The central test is whether five heroes are worth watching with no input after preparation. Then prove that redirecting one hero makes a visible difference while the other four keep thinking.

## Find the right starting point

1. Inspect the working tree, active branch, remotes and open work. Preserve local edits. Read `CLAUDE.md`, `AGENTS.md` and the relevant queue entry. Reconcile earlier priorities against this owner request.
2. Locate the latest combined source via the **remote** [handoff](https://github.com/athenax23x/plague-invader-offline/blob/docs/claude-cloud-handoff/HANDOFF.md) and [checkpoint register](https://github.com/athenax23x/plague-invader-offline/blob/docs/claude-cloud-handoff/reports/CHECKPOINTS.md). The source branch can have an older root handoff. The docs branch carries reports separately.
3. The reviewed Build 18 combined source is `fix/behemoth-collectible` at `f30bf481febcbd66d0364474e38ae289e7f0018b` after PR #22. Older handoff material names Build 17 (`be48682`). Verify current ancestry before continuing. Preserve newer combined changes. Do not start from `main`, the instructions branch, or a stale Build 17 checkout.
4. Keep the current remote docs ref available when switching to the source checkout. Record the source and brief SHAs separately.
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

When implementation begins, prototype ordinary offline Arena on a separate candidate. Show a hands-off fight, the same match with a single intervention, and a crowded late-fight case. Do this before adding additional modes or expanding the HUD. Keep an untouched fallback. A test harness cannot establish what a player sees on a phone.

Consult [private input setup](https://github.com/athenax23x/plague-invader-offline/blob/docs/claude-cloud-handoff/reports/INPUTS.md) for a clean simulator. A cloud session may lack private bundles or a phone. Run independent checks where possible and give the precise missing input for each blocked check. Never commit binaries, extracted original content, private archives, signing material, personal saves or raw logs.

Finish each session with the verified base, candidate branch and SHA if committed, input version, actual tests and results, separate Android status, next action and a short Indonesian phone test. Record whether changes are local or on GitHub. The owner authorized this instructions upload. Follow the current owner's scope for later code publication. No direct main push, merge, signing, APK release or distribution is part of this handoff.
