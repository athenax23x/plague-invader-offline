# Bug resolution workflow

This is a reference for exceptions and handoffs. Start each session with [AGENTS.md](AGENTS.md) and the [active queue](TASKS.md#active-queue). No new planning document is needed for a routine bug.

## From report to verified fix

1. **Triage.** ChatGPT looks for the same symptom, failing test or PR. For a new report, capture one example of expected versus actual behavior, the environment, and the smallest useful log excerpt. Use the nearest [code map entry](CODEMAP.md) to locate a starting point.
2. **Reproduce.** Antigravity investigates uncertain reports and prepares independent negative cases. For a READY ticket, Claude can reproduce the bug while QA prepares its control. If the baseline does not fail, compare inputs, revisions and runtime before changing anything.
3. **Fix.** Claude adds a failing regression where feasible, changes only the responsible code, and reruns the same case. Record the base and candidate SHA. Keep fixes independent so each can be verified and reverted separately.
4. **Review.** Antigravity checks out the submitted SHA in a clean workspace. Compare the baseline and candidate with matching inputs. Test a case that the patch author did not rely on. Send any failure back to Claude on the same PR.
5. **Decide.** ChatGPT checks that the evidence matches the latest head. Summarize the result, open risk and one next action for the owner. The owner chooses whether to merge and when to request a phone build. Record device status separately.

Workspaces share published Git history and authorized GitHub records. Each has its own runtime, local files and chat. Start the relevant session manually unless automation has been configured. When GitHub writes are unavailable, send the same compact handoff through chat. A named QA comment is useful when agents share one GitHub identity. It cannot serve as independent GitHub approval by the PR author.

## Verification by impact

| Change | Claude Code | Antigravity |
| --- | --- | --- |
| Documentation | Check paths, links, terminology and commands | Confirm that the start instructions lead to the correct scope |
| Localized behavior | Reproduce and run the targeted regression | Repeat on a clean checkout and add a negative case |
| Runner, shared server, save or timing | Controlled failures and affected regressions | Verify controls independently and run the relevant full suite on the candidate |
| Android or release candidate | Identify source revision, input hashes and build prerequisites | Match the artifact to its evidence and complete the required regression checks |

Reuse a complete report for the same check, SHA, runtime and inputs. Reassess any change to those conditions. A full regression run does not require reading all the source files. Use output summaries to select the failures worth opening. Hold a merge recommendation for an unresolved P0, a new regression or missing required evidence.

## Phone checklist

- [ ] Record device model, Android version, approved main SHA, input version, artifact hash and installation state.
- [ ] Verify a separate backup. Use disposable test data. Never erase the only known-good save.
- [ ] Start the app, inspect the main menu, hero screen and faction cards.
- [ ] Complete two consecutive battles and return to the menu. Watch for a black screen.
- [ ] Close and reopen offline. Compare saved progress and capture the last successful step.
- [ ] Report device PASS, FAIL, BLOCKED or NOT RUN separately. Hold the release for a crash, black screen or lost progress.

## Minimal handoff

```text
PI-01 | Claude Code → Antigravity | IN QA
Base / head / environment    <SHA> / <SHA> / <runtime and input identity>
Expected / observed         <observable condition> / <baseline result>
Changed / checked           <path and symbol> / <test and evidence>
Already ruled out           <hypothesis and reason>
Open checks / next action   <one owner and one next step>
```

Keep only the latest relevant evidence. Link to a longer trace if necessary. Include the exact SHA before reusing a previous conclusion.

## Short prompts for separate sessions

**Claude Code**

> Read the shared rules and active queue. Resume failed QA or take the first eligible READY bug. Read only its mapped section and relevant code. Reproduce, add a focused regression, fix and report the exact SHA. Do not merge or publish a build.

**Antigravity**

> Review the oldest candidate that needs QA. If none is ready, reproduce the current bug or investigate the first eligible NEEDS REPRO report. Start with the mapped test and the evidence, design an independent negative case, and return a verdict per check. Leave the implementation branch unchanged.

**ChatGPT**

> Check the current ticket, PR head and QA handoff. Reuse existing evidence when the SHA and inputs match. State what was independently verified, what was reported by others, what remains unknown, and one next action. Do not update GitHub unless authorized.

## Adoption and review

This workflow replaces the earlier two-writer split and the requirement to build on every push. Use the verification table above to select checks for each change. Leave old task records in [HISTORY.md](HISTORY.md). For the first three PRs, count repeated runs on identical inputs, avoidable file conflicts, reopened bugs and review rounds. Use those observations to decide if more automation is worthwhile.

## References

- [GitHub Flow](https://docs.github.com/en/get-started/using-github/github-flow) and [pull request approvals](https://docs.github.com/en/pull-requests/how-tos/review-pull-requests/approving-a-pull-request-with-required-reviews)
- [GitHub Spec Kit](https://github.com/github/spec-kit) and [GitHub's study of agent instructions](https://github.blog/ai-and-ml/github-copilot/how-to-write-a-great-agents-md-lessons-from-over-2500-repositories/)
- [Anthropic on incremental work across sessions](https://www.anthropic.com/research/effective-harnesses-for-long-running-agents)
- [Codex project instructions](https://learn.chatgpt.com/docs/agent-configuration/agents-md), [Claude Code memory](https://code.claude.com/docs/en/memory) and [Antigravity rules](https://antigravity.google/docs/rules/)
