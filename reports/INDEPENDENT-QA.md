# Build 7 independent QA

23 December 2026 | Antigravity High | Plague Invader 1.0.38 (56) | Windows LuaJIT 2.1.1795877850

[Checkpoint register](CHECKPOINTS.md) | [Package checksums](INPUTS.md) | [Campaign](CAMPAIGN.md)

Local Build 6 candidate `c864c52` to Build 7 `85c137b`, equivalent to GitHub `29f52a6` to `1678bed`. Verified source tree `812d6bc80d56919d0f095c73b19f6e7309737ea8`. Synthetic save data.

| Environment | Result |
| --- | --- |
| Independent [standard suite](SUITE.md) | 67/67 PASS. Every case recorded rc=0, ready=1 and zero missing diagnostics, failed checks or runner errors. |
| Hero controls and dismissal | 28/28 PASS |
| Campaign and daily counters | 16/17 PASS. B3.1 failed. |
| Arena, Expedition exit and gift odds | 3/3 PASS |
| Unsigned package verification | PASS on both splits |
| Android, signing and real save upgrade | NOT RUN |

The 47/48 total comes from the individual checks below. Group counts correct a one-case allocation error in the initial reviewer summary. No P0 or P1 was identified in these checks. The reviewer recommends device testing with one known P2.

## P2 B3.1 - MAIN 49 on an existing save

1. Use a synthetic Build 6 save with six records in `S.progress.slots`, one occupied. Set `S.resonanceSlots = 1`. Make task 49 current.
2. Request `ProtoID_UpdateMainTask` before making a Resonance change. Condition 120049 requires four slots. Expected state 2. Observed state 1, progress 0.
3. A valid ResonanceUp recalculated six slots and made the quest claimable. Unlocking slot seven also gave state 2. Invalid actions earned no credit.

[Tasks.lua](../mod/lua/Offline/Tasks.lua) reads the cached count. [Progress.lua](../mod/lua/Offline/Progress.lua) updates it after a valid action. First-load reconciliation is still needed. Retest with an absent cache separately. No release files were modified.

## Package evidence

Both packages passed ZIP integrity and alignment checks. The 33 source scripts, generated hook, index, game configuration and rebuilt classes3.dex matched. The main DEX contains one installer hook and disassembles identically to Build 6. The ARM64 library matched a fresh loader patch and the ARM64 package matched Build 6.

## Additional checks

| ID | Verdict | Scenario |
| --- | --- | --- |
| A1.1 | PASS | narrow btnLineup places Ascend button without negative x or overlap |
| A1.2 | PASS | wide btnLineup places Ascend button inline |
| A1.3 | PASS | higher star beats higher level (7* lv1 > 6* lv120) |
| A1.4 | PASS | equal star: higher level beats lower level (6* lv50 > 6* lv10) |
| A1.5 | PASS | equal star+level: lower ID wins |
| A1.6 | PASS | empty filter under Highest Ascend does not crash |
| A1.7 | PASS | hide/re-show preserves Highest Ascend filter |
| A1.8 | PASS | toggle off restores full count |
| A2.1 | PASS | protected heroes excluded from duplicate list (form101, form102, resonance, locked) |
| A2.2 | PASS | tied lower-id unprotected + higher-id locked stays safe (locked hidden) |
| A2.3a | PASS | mixed arena formation rejected atomically |
| A2.3b | PASS | mixed defense formation rejected atomically |
| A2.3c | PASS | mixed resonance rejected atomically |
| A2.3d | PASS | mixed locked rejected atomically |
| A2.3e | PASS | mixed nonexistent ID rejected atomically |
| A2.3f | PASS | duplicate heroId in one request rejected atomically (no double reward) |
| A2.3g | PASS | empty heroIdList does not crash or grant or count |
| A2.3h | PASS | leading-comma pair dismissed, exact rewards paid (nonCur=0), dismiss+=2, gear/toy returned |
| A2.3i | PASS | rejected HeroBreak sends empty resolveRewardList (no crash, 0 rewards) |
| A3.1 | PASS | duplicate confirm dialog opens |
| A3.2 | PASS | swapped selection (same count=1) blocked by stale-confirm guard |
| A3.3 | PASS | mode change (duplicates true->false) with same ID still blocked |
| A3.4 | PASS | hero locked while popup open blocked by stale-confirm guard |
| A3.5 | PASS | hero placed in resonance while popup open blocked |
| A3.6 | PASS | double-invoking sureFun dismisses once only |
| A4.1 | PASS | server rejects 101-hero batch atomically |
| A4.2 | PASS | mass duplicate batches (215 -> 100,100,14,0) retain oldest copy only |
| A5.1 | PASS | Server.assignedHeroes safe on old save with nil formations/progress |
| B1.1 | PASS | invalid/locked HeroMemory requests give 0 credit |
| B1.2 | PASS | skip-ahead stage 302 rejected with 0 credit |
| B1.3 | PASS | valid HeroMemory fight + battle end counts EXACTLY 1 (no double count) |
| B1.4 | PASS | replaying already-cleared stage 301 gives 0 extra credit |
| B1.5 | PASS | MainTask #42 claimable (state=2) |
| B2.1 | PASS | invalid expedition groups give 0 credit |
| B2.2 | PASS | valid expedition + mismatched group + BattleEnd counts EXACTLY 1 (no double count) |
| B2.3 | PASS | MainTask #51 and Daily #10010 both claimable |
| B3.1 | FAIL | OLD BUILD 6 SAVE check: MainTask #49 reflects existing 6 slots without needing another click (state=1 progress=0) |
| B3.2 | PASS | invalid ResonanceUnlockPos / ResonanceUp give 0 credit |
| B3.3 | PASS | valid ResonanceUp sets resonanceSlots=6 and completes MainTask #49 |
| B3.4 | PASS | valid ResonanceUnlockPos sets resonanceSlots=7 and completes MainTask #49 |
| B4.1 | PASS | invalid requests across Titan/GodGun/DigitalStorm give 0 credit |
| B4.2 | PASS | Titan normal + resume counts EXACTLY 1 (not 2) on both Daily #10008 and MainTask #30 |
| B4.3 | PASS | one sweep each -> miniGame=3, titan=1, godGun=1, digitalStorm=1 (no double count) |
| B4.4 | PASS | old save (daily.titan=1, daily.miniGame=nil) preserves Daily #10008 completion |
| B4.5 | PASS | old save + GodGun does not double count (daily titan=1, godGun=1, miniGame=1) |
| C1.1 | PASS | Arena handler handles (1,nil), (1,{}), (0,{msg}) without Lua error or spurious chat event |
| C2.1 | PASS | late PutAwayView on EExpedition with zone=-1 returns safely |
| C3.1 | PASS | WndGiftProbability opens cleanly across multiple effectType3==1 items |
