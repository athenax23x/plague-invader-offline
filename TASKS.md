# Bug queue

## Active queue

Snapshot [8d679e5](https://github.com/athenax23x/plague-invader-offline/commit/8d679e5ebd1d5b32a037c8b0493c76158ea8c460) · 22 December 2026 · PI IDs are local tracking IDs. Link GitHub issues or PRs when available.

**Start here.** Claude resumes failed QA or takes the highest-priority eligible READY bug in queue order. Antigravity independently checks its baseline or reviews the latest candidate. ChatGPT checks the current PR and summarizes the decision. For a new report of active data loss, handle that first.

| ID | Priority and state | Symptom | Read this first | Done when |
| --- | --- | --- | --- | --- |
| PI-18 | P0 · IN QA | The campaign cannot go on until a side quest or new feature has been tried | `Tasks.lua` · `mainRecord` · `test/campaign_not_held.lua` | A feature quest leaves the quest bar after one visit, the campaign quest is back, and the reward can still be collected later. |
| PI-01 | P0 · READY | A failed child process can leave the runner green | [Runner](CODEMAP.md#runner) · `test/run_all.sh:4–13` | Healthy control succeeds. Each injected failure stops a false pass and identifies the case. |
| PI-02 | P0 · READY | A usable backup can be ignored or lost | [Save](CODEMAP.md#save) · `Save.lua:45–74` | An existing valid save survives each tested interruption. Reload and a later write both work. |
| PI-03 | P1 · READY | A 34,000-second timer fires after one frame | [Timers](CODEMAP.md#timers) · `test/harness.lua:151–164,188–206` | Early, due, repeat, cancellation and day rollover cases pass without removing the timer under test. |
| PI-04A | P1 · NEEDS REPRO | Task counters may stall | [Progress](CODEMAP.md#progress) · `Tasks.lua:28–31` | Demonstrate or rule out missed or duplicate counts on tasks 42, 51 and daily 10010. |
| PI-04B | P1 · NEEDS REPRO | Missing rank type may break the ranking screen | [Ranking](CODEMAP.md#ranking) · `Rank.lua:96–105` | Test absent, invalid and normal values. Confirm the screen reopens. |
| PI-04C | P1 · NEEDS REPRO | Crawl reports may mix UI defects and mock failures | [Crawl](CODEMAP.md#crawl) · `test/crawl.lua:402–420` | Classify each reproduced failure with a trace and valid screen state. Split unrelated defects. |

## How to use the queue

- READY means there is enough evidence to start a focused reproduction. NEEDS REPRO goes to Antigravity before any code change. An isolated reproduction still needs confirmation in the target runtime where relevant.
- Use the current branch or PR as the live record. Check it before taking a ticket. When work is authorized, move through IN PROGRESS → IN QA → VERIFIED or back to IN PROGRESS with the failing case. Use BLOCKED with the missing input named. Only mark CLOSED after merge and required evidence.
- For new bugs, record the symptom, environment, expected and actual behavior, smallest reproduction, first file or symbol, and acceptance test. Reuse the ID for the same root cause. If the owner requests a new feature, keep it outside this queue until prioritized.
- The designated maintainer updates this table at intake and closure. Leave session-by-session notes in the PR. If there is no PR, carry one brief handoff in chat. Do not have all agents edit this file.

## Checks outside the bug queue

- **PI-00 · Workspace readiness.** Check access and inputs once per workspace or after an environment change. PI-01 can start without any game files.
- **PI-05 · Device verification.** Run the [phone checklist](WORKPLAN.md#phone-checklist) on an owner-approved build. Never treat a simulator result as phone evidence.
- **PI-06 · Scope review.** Revisit the [pending systems](HISTORY.md#pending-systems) only when there is new evidence or an owner decision. A missing feature alone is not a reproduced bug.

## Historical record

[HISTORY.md](HISTORY.md) contains the translated two-agent checklist, all 21 crawl entries and earlier technical decisions. [AUDIT.md](AUDIT.md) holds the evidence behind this queue. Neither needs to be read at session start.
