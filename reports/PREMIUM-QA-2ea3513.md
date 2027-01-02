# Independent QA — Premium Items & Perks for Diamonds (`2ea3513`)

23 December 2026 | Antigravity High (Independent QA) | Plague Invader 1.0.38 (56) | Windows LuaJIT 2.1.1795877850

[Checkpoint register](CHECKPOINTS.md) | [Premium audit](PREMIUM.md) | [Campaign QA `a7b4538`](CAMPAIGN-QA-a7b4538.md) | [Save & economy QA](SAVE-ECONOMY-QA.md)

Reviewed on a clean exported snapshot of local branch `feat/premium-diamond-perks` at `2ea35135545b06ecc4130fc2a303ff6f490aa286` (tree `40dbcddae219d536678a4cab59294e37c9f99dee`), built on verified campaign polish head `a7b45380a3aff4dabe8d759625483811f4f84c16` (tree `9755a63f0eb9ca1471f1d199d06440a60221d327`). Covers four commits (`61cc05a` Tab 408 Premium Packs, `bc92dce` Super Perks 76, `70efe93` Subscribe Perks 135 / Monthly Cards 139 / Card Shop 174 / V13–V21 / 30h–60h AFK cap, `2ea3513` `test/premium.lua`). Diamonds remain unlimited (`BIG = 999,999,999`) per owner decision. Synthetic saves only; no repository edits, pushes, merges, APK builds, or signing were performed.

## Environment verdicts

| Environment | Verdict | Evidence |
| --- | --- | --- |
| Diff / SHA / tree audit (`a7b4538..2ea3513`, 16 files, +979/-20) | **PASS** | `2ea3513^{tree}` == `40dbcddae219d536678a4cab59294e37c9f99dee`; zero weakened assertions (`test/event_shop.lua` strengthened `> 250` → `> 390`); zero real-money SDK / store calls reachable; Build 6/7 save backward-compatible |
| Full simulator suite (`test/run_all.sh`) | **PASS** | **70/70** (`rc=0`, `ready=1`, `nodiag=0`, `fail=0`, `err=0` on every case, including `premium` and `crawl_all`) |
| Build 7 independent adversarial suite (`adv_b7.lua`) | **PASS** | **48/48** (`0 failed`) |
| Independent negative & adversarial QA | **PASS** | **30/30** (`0 failed`, 0 log errors, `cashCalls = 0`) |
| 2-process Build 6 migration + cold-reload subprocess | **PASS** | **19/19** (`10/10` seed + `9/9` fresh-process verification, 0 log errors, `cashCalls = 0`) |
| Android device / APK / real save upgrade | **NOT RUN** | Simulator-only scope; no APK built or signed |

## Non-blocking low-severity observations

1. **P3 (Low) — Monthly Card backward-clock check (`mod/lua/Offline/Premium.lua:206`):** `H.ProtoID_GetMonthFundGift` checks `c.day == today` rather than `(c.day or "") >= today`. Moving the device clock backward 1 day (`20270212 -> 20270211`) allows an extra daily claim (`rc=1`). Same family as Build 7's existing `E5_6` daily-reset pattern; optional 1-line guard.
2. **P3 (Low) — `look()` mid-session Double Benefit expiry push (`mod/lua/Offline/Premium.lua:222`):** `look()` checks `subscribed()`, `running(1)`, `running(2)`, and `os.date("%d")` (omitting `running(3)` and `%Y%m%d`). If Double Benefit expires mid-session on the same day while Card 1 stays active, `onRequest` skips pushing `ProtoID_RoleMonthFundInfo`; server claim payout and client `expireTime`-derived state remain accurate, so no wrong payout occurs.
3. **Info (By-design) — Monthly Card Shop (`174`) gating (`mod/lua/Offline/Shop.lua:128`):** Client UI gates tab `174` until Deluxe Monthly Card is owned (`MonthCarActivated == false`), while direct `ProtoID_ShopBuy` RPC is ungated server-side (as documented by author).

## Independent verification matrix

| ID | Verdict | Detail |
| --- | --- | --- |
| `SP-1` | PASS | All 7 Super Perks (`2,3,5,6,7,8,10`) present with `payType=1` (Diamonds) |
| `SP-2` | PASS | Invalid perk IDs (`0, -1, 999, nil, "abc"`) rejected `rc=0`, nothing saved, 0 errors |
| `SP-3` | PASS | Unowned `IsDoubleWelfare()=false`, `CheckIsHavePrivilege()=false` |
| `SP-4` | PASS | Unowned City/Map/LevelBox/WeeklyBox all pay 1× (`7/7`) |
| `SP-5` | PASS | Event Perk (2) purchased; `IsDoubleWelfare()=true` (permanent `expireTime=0`) |
| `SP-6` | PASS | Event Perk doubles City & Map events (`14/14`), leaves Level & Weekly boxes 1× (`7/7`) |
| `SP-7` | PASS | Event Perk timed future (`+3600s`) `true`, timed expired (`-3600s`) `false` |
| `SP-8` | PASS | AFK Perk (3) doubles AFK (`1345200->2690400`) & Quick AFK (`269040->538080`); `0` raw `Chapter_Chip` leaked |
| `SP-9` | PASS | Main Stage Perk (5) retroactive mail pays ONLY 5 collected tasks (`35`), excludes deferred `waiting` task (`waitId=1`) |
| `SP-10` | PASS | Main Stage Perk (5) double-buy rejected (`rc=0`), no 2nd retroactive mail |
| `SP-11` | PASS | Claiming deferred `waiting` task after buying Perk 5 pays 2× once (`14/14`), clears `waiting`, no extra mail |
| `SP-12` | PASS | Ad Perk (10) client fix: `false` unowned, `true` permanent, `true` timed future, `false` timed expired |
| `SP-13` | PASS | Remaining perks (`6,7,8`) buy cleanly; all 7 perks reject double-buy (`rc=0`) |
| `SUB-1..4` | PASS | Invalid plans rejected; 7d/30d/renewal extend accurately (`cash=0`); all 5 buffs active (`80111` + `80114–80117` +10%, control `EBoss` 1×) and cleanly disable on expiry (`+50d`) |
| `MC-1..5` | PASS | Invalid card IDs rejected; Monthly & Deluxe Cards buy/claim once per day, same-day dup rejected, Double Benefit doubles next-day claim, expired cards reject claims; all 9 Monthly Card Shop goods (`115001..115009`) buy cleanly |
| `VIP-1..4` | PASS | Old save (`vipLv=nil`) defaults to V12 / `100000` pt / `30h` AFK cap; invalid upgrades rejected; V12→V21 scales AFK cap `30h -> 36h (V15) -> 60h (V21)`; V22 rejected; V Gifts `1..21` claim once each, duplicates & invalid IDs rejected |
| `TAB408-1..2` | PASS | Premium Packs Tab (`408`) has `37` named `BaseItem` goods, all 37 buy cleanly, and all `26` usable/daily boxes open cleanly |
| `SDK-0` | PASS | Zero real-money SDK / `OnRecharge` calls across entire suite |
| `COLD-P1/P2` | PASS | Synthetic Build 6 save upgraded & persisted (Perks `2,3,5,10`, Sub 7d, Cards `1+2+3`, V15 `36h` cap, 15 V gifts); fresh LuaJIT process preserved all states and blocked post-reload duplicate mail, re-buys, double claims, and over-level V gifts |

## Handoff

**PREMIUM-DIAMOND-2ea3513 · Antigravity High (Independent QA) · `a7b4538` → `2ea3513` (tree `40dbcdda`, local-only) · Plague Invader 1.0.38 (56) synthetic Build 6/7 saves · before: systems 76/135/139/174 locked, V12 fixed, 12h AFK cap → after: Super Perks (76), Subscribe Perks (135), Monthly Cards (139), Card Shop (174), V13–V21 + 30–60h AFK cap, and Tab 408 (37 goods) all purchasable with unlimited Diamonds and verified in simulator · evidence: diff/tree audit PASS, 70/70 `run_all.sh` PASS, 48/48 `adv_b7` PASS, 30/30 negative QA PASS, 19/19 2-process cold reload PASS, 0 log errors, Android NOT RUN · ruled out: SDK/real-money store triggers, weakened test assertions, Build 6/7 save regressions, double-buy/duplicate-retroactive-mail/waiting-task triple-pay, raw `Chapter_Chip` leak, expired buff leakage · next action: owner decides next step — Save/Economy P1–P2 hardening, Phase 2 cash windows/server-less packs, pushing local verified branches to GitHub, or phone testing.**
