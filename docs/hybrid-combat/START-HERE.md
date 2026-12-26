# Hybrid Tactical Combat · Claude Code session handoff

Work in `athenax23x/plague-invader-offline` for personal offline Android play. This brief is self-contained. No previous conversation, local checkout, session memory or installed APK is required to understand the assignment. Reply to the owner in Indonesian. Write repository notes in English.

**Owner priority** — Slow PvP down enough to watch who attacks, heals or protects whom. Keep Full Auto enjoyable. Let the owner intervene for one hero, issue a team order, then return to Auto without restarting. The first playable change is ordinary Arena speed and observation. No gameplay change is included in this documentation branch.

## Find the right starting point

1. Inspect the working tree, active branch, remotes and open work. Preserve local edits. Read `CLAUDE.md`, `AGENTS.md` and the relevant queue entry. Reconcile earlier priorities against this owner request.
2. Locate the latest combined source via the **remote** [handoff](https://github.com/athenax23x/plague-invader-offline/blob/docs/claude-cloud-handoff/HANDOFF.md) and [checkpoint register](https://github.com/athenax23x/plague-invader-offline/blob/docs/claude-cloud-handoff/reports/CHECKPOINTS.md). The source branch can have an older root handoff. The docs branch carries reports separately.
3. At preparation on 27 December 2026, Build 17 came from `fix/behemoth-collectible` at `be4868297b5d95445b45ff8a3749c6c6e1731481`. At that time `main` was Build 6 (`29f52a6`). Check for later combined work and inspect the diff before picking a base. Do not roll back subsequent fixes.
4. Read [the master prompt](MASTER-PROMPT.md) and [acceptance checks](QA.md). Keep the remote docs ref available after switching to the source. [PvP roadmap](PVP-ROADMAP.md) is for later sessions.
5. Resume an existing matching candidate if one exists. Otherwise create a separate feature branch from the verified combined source for Arena speed. Keep the instructions branch and source baseline intact. Do not overwrite another session's changes.

### Reading from a fresh clone

These commands fetch reference material without changing the current checkout. If the remote has another name, substitute it for `origin`. If a branch has moved, compare against the recorded SHAs. If SSH or Git access is unavailable, use the connected repository reader for these same paths.

```bash
git status --short --branch
git fetch origin refs/heads/docs/hybrid-combat:refs/remotes/origin/docs/hybrid-combat refs/heads/docs/claude-cloud-handoff:refs/remotes/origin/docs/claude-cloud-handoff
git show origin/docs/claude-cloud-handoff:HANDOFF.md | head -n 24
git show origin/docs/claude-cloud-handoff:reports/CHECKPOINTS.md | head -n 35
git show origin/docs/hybrid-combat:docs/hybrid-combat/MASTER-PROMPT.md
git show origin/docs/hybrid-combat:docs/hybrid-combat/QA.md
```

## First session outcome

Start by tracing the battle clock and reproducing the baseline. Continue into the smallest reversible Arena prototype and regression tests where the actual interfaces can be verified. Keep the original 1× setting. Test 0.75× as the proposed PvP default. Record the first divergence if changing speed changes a fight. Keep unverified behavior opt-in. Avoid folding camera, movement and rival AI into this patch.

Consult [private input setup](https://github.com/athenax23x/plague-invader-offline/blob/docs/claude-cloud-handoff/reports/INPUTS.md) for a clean simulator. A cloud session may lack private bundles or a phone. Run independent checks where possible and give the precise missing input for each blocked check. Never commit binaries, extracted original content, private archives, signing material, personal saves or raw logs.

Finish each session with the verified base, candidate branch and SHA if committed, input version, actual tests and results, separate Android status, next action and a short Indonesian phone test. Record whether changes are local or on GitHub. The owner authorized this instructions upload. Follow the current owner's scope for later code publication. No direct main push, merge, signing, APK release or distribution is part of this handoff.
