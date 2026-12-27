# Claude Code · Post-Build 19 master prompt

Work in the existing Plague Invader Offline project and implementation thread. Speak Indonesian to the owner. Write repo notes in English. Follow this brief for the new work. Earlier hybrid-combat documents are historical context. A generic instruction to continue autonomously cannot override the owner's audit decision below.

Read [the audit protocol](CLIENT-AUDIT.md), [native UI and combat visibility](NATIVE-UI.md) and [release plan](ROADMAP.md) on the same docs/pvp-expansion revision. Inspect the working tree and repository rules. Preserve all local edits.

## Establish the baseline

Build 19 is the gameplay baseline the owner likes. At handoff the candidate was claude/project-thread-phh5oa at 0f88cdd1de9e560544fb22cd00d6b5fafffe688e, PR #24. The build source was 2f1d42b3014cf83b8ba8213fa17800a33200593a. Only the report changed between those commits. Verify ancestry and preserve later combined fixes. At handoff main was Build 6 and fix/behemoth-collectible was Build 18. Read docs/claude-cloud-handoff for private input instructions only. Never build from the instructions branch. Do not roll back Tactical Arena.

## First task and stopping rule

Perform a fresh read-only comparison of both original clients against the current offline implementation. Use private disposable work directories. Start with the audit now, without waiting for a separate planning prompt. Return the Indonesian report and a decision list to the owner before any code work.

1. Any new candidate, partially implemented item, disabled effect or uncertain discovery in either client → report it and STOP. Await the owner's selection. Do not activate anything or start stabilization yet.
2. Missing, mismatched, unreadable or incompletely inspected inputs → finish independent checks, report BLOCKED or PARTIAL with precise gaps and STOP. Missing evidence never counts as zero findings.
3. Only a complete two-client audit with zero new candidates and no unresolved gaps → report that outcome and proceed directly to Build 19.1 on an isolated source candidate. Skip the empty content activation milestone.
4. After an owner decision, implement only the selected content at its scheduled stage. Never treat a discovery as approval. Do not independently start later roadmap milestones.

Keep private archives, extracted assets, logs, credentials, signing material and saves outside Git. No merge, force push, direct main changes, signing or distribution. Report scope, source SHA, candidate SHA if any, tests actually run, unresolved defects, rollback and Android verification separately. Preserve the owner's save and the original combat fallback.
