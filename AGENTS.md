# Working rules

For roadmap work (builds after 19) start with the [current handoff](docs/handoff/T3-CODE.md). For old bugs start with the [active queue](TASKS.md#active-queue). Do not read every Markdown file on startup. Work on one bug at a time. These conventions grant no permission to publish, merge, share assets or launch another agent.

## Select the next action

- **Claude Code** resumes failed QA first. Otherwise take the highest-priority READY bug with available inputs. Reproduce it, add a focused regression, make the smallest fix and return the candidate SHA. If the baseline passes, send the case back for investigation.
- **Antigravity** reviews the oldest waiting candidate on a clean checkout at the exact submitted SHA. Otherwise reproduce the active bug or investigate a NEEDS REPRO entry. Add an independent negative case. Report failures without editing Claude's branch.
- **ChatGPT** checks for duplicates, reconciles evidence with the PR head and recommends one next action. Update shared records only when authorized.
- **Owner** sets scope and decides merges and phone builds. Follow explicit owner priorities first.

## Limit what you read

1. Check the ticket ID, open PR, base and head SHA, latest handoff and changed paths. Resume existing work. Check local status before editing.
2. Open only the matching [code map](CODEMAP.md) section, the named function or line range and the nearest test. Use a line-range read or section search when available. Start with the failing assertion or first relevant log excerpt.
3. Do not load the entire repo, full history, all logs, unrelated modules or private archives by default. Expand one caller, dependency or adjacent test at a time when evidence points there. Record why. Prefer a symbol lookup if line numbers have moved.
4. On resume, inspect the diff since the last reviewed SHA. Reuse verified facts and eliminated hypotheses for unchanged inputs and code. QA still independently reproduces the critical behavior. Update the affected map entry if its route changes.

## Deliver evidence

- One branch and PR per independent fix. Preserve local work. No direct main pushes, force pushes or unrelated refactoring.
- Keep existing Lua data shapes and save compatibility. Use synthetic data for failure tests. Never discard a failing assertion to obtain a pass.
- Choose [checks by impact](WORKPLAN.md#verification-by-impact). A zero runner exit alone is insufficient. Record PASS, FAIL, BLOCKED or NOT RUN separately for each environment.
- Keep original game files, extracted data, APKs, keys, raw logs and personal saves outside Git. Keep Drive restricted.
- Write repository Markdown and handoffs in English. Preserve identifiers and exact error text. Reply to the owner in their language.

Return **ID · role · base → head · input version · before → after · evidence · ruled out · next action**. Keep the handoff on the PR or in chat when writes are unavailable. A blocked case needs a named prerequisite. Continue with the next independent eligible case.
