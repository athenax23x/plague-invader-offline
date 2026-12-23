# Build 7 QA report

[Register](CHECKPOINTS.md) · [67 cases](SUITE.md) · [Inputs](INPUTS.md)

**Scope** · Windows LuaJIT simulator · 1.0.38 (56) · local `85c137b` = GitHub `1678bed` by tree. These are the implementation team's results. Independent review and Android evidence have separate statuses in the register.

## Independent follow-up

[Antigravity report and 48 additional checks](INDEPENDENT-QA.md). Standard suite 67/67. The extra checks found one P2 issue affecting MAIN 49 on old saves. No Android run.

## Results

- **PASS** 67/67 runner cases. All emitted a readiness marker and passed the runner checks. The four previous per-case exceptions were removed. [Crawler diagnostics](CRAWLER.md) use a separate reporting path.
- **PASS** 28 Arena checks, including the player's own card, exactly one complete chat update per successful request, both arena updates and a missing-team failure. The original handler emitted an extra empty event.
- **PASS** 15 bag checks, including the probability display for item 732. The simulator previously treated a commented assignment as live code and hid a list component.
- **PASS** normal and weak Expedition battles. During exit a stale UI update could run after the zone ID became negative. The fix only skips that Expedition update. Two active transitions still handled five units each.
- **PASS** 27 quest-event checks, including failed-request controls. See [the open campaign questions](CAMPAIGN.md).
- **PASS** 84 checks across Game Machine (48), Mini Game (8), Giant (10), God Gun (9) and Digital Storm (9). PI-14 was addressed in Build 6. The generic daily counter needed a separate Build 7 fix.
- **PASS** 35 hero checks. Highest Ascend keeps one per base ID, ordered by stars, level and lowest ID. Duplicate mode selects up to 100 spares. A synthetic set of 130 yielded batches of 100 and 29, retaining one. Tests include filtering by camp, locked and assigned heroes, Resonance slots, mixed batch rejection, confirmation changes, gear and rewards. The older manual selection path remains distinct.
- **PASS** both unsigned APKs passed ZIP CRC and zipalign verification. The main APK contained the 33 exact tracked Lua files plus the generated hook. Comparison with the previous Build 7 candidate found matching disassembly for 8,695 classes despite a binary DEX difference. ARM64 matched the previous candidate byte for byte.
- **NOT RUN** Android update, signature compatibility, real save migration, touch targets and display on the owner's POCO X5 5G (Android 16). No phone result is implied by simulator success.

## Device checklist

The owner handles signing in MT Manager. Preserve the old installation and back up the save where supported. Sign every required split with the same key as the existing installation and update together via SAI. Stop on signature mismatch. Never uninstall or clear app data to resolve an update issue.

Verify the old profile and inventory after restart. Try a required side quest, return to campaign, claim once and reload. Play all three minigames. Check the Arena card, Expedition exit, gift odds, highest Ascend filtering and duplicate preview. Cancel the first dismissal and verify all copies remain. Avoid risking valuable heroes.
