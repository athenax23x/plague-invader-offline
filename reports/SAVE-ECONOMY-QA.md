# Build 7 Save Integrity and Economy Stress Test QA

23 December 2026 | Antigravity High | Plague Invader 1.0.38 (56) | Windows LuaJIT 2.1.1795877850

[Checkpoint register](CHECKPOINTS.md) | [Build 7 independent QA](INDEPENDENT-QA.md) | [Campaign](CAMPAIGN.md) | [Premium audit](PREMIUM.md)

Baseline tested: clean local Build 7 snapshot `85c137b28443173649fb5a5334bbeb3e7313d60b`, equivalent to GitHub `backup/build-7-85c137b` (`1678bed5011c250d74af8b3e904b673e238a4351`), verified tree `812d6bc80d56919d0f095c73b19f6e7309737ea8`. Synthetic saves only. No real transactions, live services, personal saves, code edits, merges, APK builds or signing were performed.

## Environment status

| Environment | Scope | Result |
| --- | --- | --- |
| Standalone LuaJIT (POSIX `rename(2)` emulation — Android semantics) | PI-02 125-state interruption matrix (`test/save.lua` logic) | **PASS** (21,726/21,726 checks) |
| Standalone LuaJIT (native Windows `os.rename`) | PI-02 125-state interruption matrix + `.bad` / `.tmp` collision | **FAIL** (825/16,548 failed; `test/save.lua:5` also fails on Windows `mkdir '...'`) |
| Standalone LuaJIT (adversarial negative save checks) | Corrupt variants, sandbox isolation, NaN/Inf keys, cycles, deep nesting, huge save | **8 PASS, 5 FAIL** (1 P1, 2 P3 + 2 Windows-only P3) |
| Build 7 simulator — Save migration, interrupted write & fallback | Synthetic Build 6 → 7 migration, retry throttle, backup fallback, sparse save | **11 PASS, 3 FAIL** (reconfirmed P2 B3.1 stale + absent cache; new P2 sparse save crash) |
| Build 7 simulator — Cold-reload subprocess (Save) | Fresh LuaJIT process reading saved disk state + post-reload double-claim | **PASS** (5/5 checks) |
| Build 7 simulator — Economy Stress Test | Currency model, double claims, invalid inputs, atomicity, limits, day rollover, clock rollback | **21 PASS, 19 FAIL** (1 P1, 10 P2 groups; normal double-claims & day rollover PASS) |
| Build 7 simulator — Cold-reload subprocess (Economy) | Fresh LuaJIT process verifying persisted item balances, sign-in, treasure, shop, wish, turntable | **PASS** (4/4 checks across main + follow-up) |
| Android device / APK install / real save upgrade | Device runtime | **NOT RUN** |

---

## Part 1: Save Integrity and PI-02

### Verified PASS controls

- **PI-02 Android/POSIX interruption resilience (`PI02_POSIX_rename_Android`):** 21,726/21,726 PASS across all 125 initial primary/tmp/backup disk states, single and double `killed`/`failed` interruptions at every I/O step (1–12), and subsequent writes.
- **Corrupt primary variants and sandbox isolation (`S_NEG_1`):** All 14 corrupt primary payloads (syntax error, empty, NUL bytes, binary garbage, `{}`, numeric/string/bool scalars, function, runtime `error()`, `_G` sandbox escape attempt, `heroes=false`, `heroes="bad"`, truncated string) fell back cleanly to `.bak`, left `_G` untouched, and allowed subsequent writes to persist.
- **All-corrupt recovery & invalid-data refusal (`S_NEG_4`, `S_NEG_5`, `S_NEG_10`, `S_NEG_11`):** All-corrupt disk returns `nil` and recovers cleanly on next write; 10 non-usable inputs (`nil`, `false`, `true`, `123`, `"text"`, `{}`, `{v=71}`, `heroes=false/""/99`) are refused without modifying `.bak`; write without prior `Save.Load()` still backs up existing primary; special strings (`\"`, `\\`, `\n`, `\r`, `\0`, `]]`, UTF-8) and large realistic saves (1,000 heroes + 2,000 gear + 1,000 items + 500 mails = 320 KB; and 70,000 entries = 2.15 MB) round-trip cleanly in LuaJIT 2.1.
- **Synthetic Build 6 → Build 7 migration (`M1_1`–`M1_5`, `M1_8`):** Role metadata, chapter, locked/starred heroes with `upStarExpend`, unreleased hero replacement (`30019 -> 30014`), inventory items, formations, mail claimed/unclaimed states, and Build 6 `daily.titan=1` (with `miniGame=nil`) for Daily #10008 all migrated cleanly.
- **Live interrupted write, retry throttle, fallback and cold reload (`M2_1`–`M2_5`, `COLD_1`–`COLD_5`):** `Server.Pump` throttles retries (`saveWait = 300`), logs `"save write failed"`, retries automatically without a new mutation once disk recovers, falls back to `.bak` on corrupt primary in `Server.Init()`, persists subsequent writes (inventory, secret treasure activation, gear, mail claims, sign-in), and blocks double claims after a fresh-process restart.

### Save Integrity findings

| ID | Severity | File / Symbol | Summary and reproduction |
| --- | --- | --- | --- |
| `S_NEG_9` | **P1** | `mod/lua/Offline/Save.lua:69-99` (`Save.Write`) | **`Save.Write` does not validate `parse()` on serialized output before rotating backups.** Seed valid primary (`v=600`) and `.bak` (`v=599`). Call `Save.Write(deep)` where `deep` exceeds LuaJIT's 200-level parser nesting limit (250 nested tables). Write #1 returns `true` and replaces primary with an unparseable file (`Save.Load()` falls back to `.bak` `v=600`). Calling `Save.Write(deep)` a second time returns `true`, removes `.bak`, renames the unparseable primary onto `.bak`, and puts another unparseable file in primary — destroying the last good backup (`Save.Load()` returns `nil`). Affects both Android/POSIX and Windows. |
| `M3_1` | **P2** | `mod/lua/Offline/Save.lua:45`, `Server.lua:532, 1089` (`usable`, `Server.Init`) | **Sparse/minimal save passing `usable(t)` crashes `ProtoID_EnterGame`.** Write `{["heroes"]={[101]={["id"]=101,["baseId"]=10001,["star"]=5,["lv"]=1}}}` to `offline_save.lua`. `Save.Load()` accepts it (`type(t.heroes) == "table"`), `Server.Init()` does not backfill missing top-level tables (`formations`, `chapter`, `items`, `drawCount`, `roleLevel`, `regTime`, `hangBegin`, `nextHeroId`), and `ProtoID_EnterGame` fails with `mod/lua/Offline/Server.lua:532: attempt to index field 'formations' (a nil value)`. |
| `M1_6`, `M1_7` | **P2** | `mod/lua/Offline/Tasks.lua:63`, `Progress.lua` | **B3.1 confirmed for both stale (`resonanceSlots = 1`) and absent (`resonanceSlots = nil`) Build 6 caches.** With 6 slots in `S.progress.slots` and Task 49 active, `ProtoID_UpdateMainTask` returns `state=1, progress=0` in both cases. Targeted by local unverified Claude branch `fix/quest-old-save-progress` (`dbbcb92`) / combined `56e6eee` (pending independent QA). |
| `S_NEG_2`, `S_NEG_3`, `PI02_Win` | **P3** (Windows only) | `mod/lua/Offline/Save.lua:76, 92`, `test/save.lua:5` | **Windows `os.rename` fails with `EEXIST` when destination exists.** When primary is corrupt and `.bad` already exists, `os.rename(path, unreadable)` fails silently and `os.rename(tmp, path)` fails; similarly when `current == tmp` and primary exists, `os.rename(tmp, path)` fails permanently (825/16,548 matrix checks failed under native Windows rename). Android uses POSIX `rename(2)` and is unaffected. `test/save.lua:5` also fails on Windows LuaJIT due to POSIX single-quoted `mkdir '...'`. |
| `S_NEG_6b` | **P3** | `mod/lua/Offline/Save.lua:10, 20-26` (`ser`) | **Non-finite numeric keys (`math.huge`, `-math.huge`, `NaN`) serialize as `[0]=...`**, colliding with and silently overwriting an existing `[0]` key on reload. |
| `S_NEG_7a` | **P3** | `mod/lua/Offline/Save.lua:8-33` (`ser`) | **Cyclic table triggers unhandled `stack overflow`** inside `ser()`. Existing on-disk save survives intact (`S_NEG_7b` PASS). |

---

## Part 2: Economy Stress Test

### Architecture baseline (Build 7 `85c137b`)

- `Server.lua:8, 354-370` puts all `MONEY_TYPE` entries and every `BaseShop.cointype` / `BaseShopRefresh.refreshItemId` (61 currencies, including Diamonds `1`, Gold `2`, Wish Recruit ticket `57`, Turntable ticket `43`) into `currencySet()`. All currencies are fixed at `BIG = 999999999`: `api.pay`, `api.addItem` and `api.grant` are no-ops for currencies (`E1_1`, `E4_4`, `E4_5`).
- Non-currency items in `S.items` (shards, gift boxes, choice boxes, secret treasure fragments, etc.) have finite tracked balances (`E1_2`, `E4_1`, `E4_6`).
- This aligns with the [Premium audit](PREMIUM.md): before implementing Diamond-priced premium items and Perks, the owner must decide whether Diamonds stay infinite or become a real finite balance.

### Verified PASS controls

- **Double-claim & replay protection (`E2_1`–`E2_5`, `E2_6a`, `E2_7a`, `E2_8`):** Single mail claim, Receive-All mail, daily Sign-In, Daily Task #10010, Weekly Activity Chest #20001, same-chapter Chapter Box, same-ID Hero Book gift, and same-day Repeat/Daily Gift Box (#40001, returning `1610`) all rejected duplicate claims with zero extra rewards.
- **Exact finite-item deductions (`E1_2`, `E4_1`, `E4_6`):** `api.pay` and `ProtoID_UpgradeSecretTreasure` reject `cost - 1` without mutating state, deduct exact `cost`, and remove depleted items (`<= 0`) cleanly from `S.items`.
- **Caps & day rollover (`E5_1a`, `E5_2`, `E5_4`, `E5_5a/b`):** Limited shop stock rejects purchases at `leftCnt == 0`; `ProtoID_MoneyExchange` enforces `frequency1`; repeated same-day queries do not spuriously reset; advancing clock `+86400s` cleanly resets Money Exchange, Sign-In (advancing `no` 1→2 and blocking day-2 duplicate), Shop stock/refreshTimes, Daily Tasks, and advances Repeat/Daily Box #40001 to day 2 (once only).
- **Cold-reload persistence (`E6_1`–`E6_4`):** Item balances, Sign-In state, Secret Treasure star, Shop state, Wish Recruit selection and Turntable spin count all persisted across a clean LuaJIT restart.

### Economy Stress Test findings

| ID | Severity | File / Symbol | Summary and reproduction |
| --- | --- | --- | --- |
| `E3_5a/b/c` | **P1** | `mod/lua/Offline/Misc.lua:269-279` (`ProtoID_TransformSecretTreasure`) | **Arbitrary free item minting via three bypasses.** (a) Sending any infinite currency as `treasureItem` (e.g., `Diamond = 1`, `universalItemId = 203`, `count = 500`) passes `api.pay` for free and mints `500` of item `203`. (b) Sending `count = math.huge` formats `tostring(count) == "inf"`, so `split("inf")` returns `{}` (`need = 0`), paying `0` source items while storing `inf` in `S.items[dst]` (which wipes to `0` on save). (c) Sending `count = 1e15` formats `"1e+15"`, so `split` parses `{1, 15}` and deducts only `1` source item while minting `1e15`. Also lacks validation that `srcId`/`dstId` are secret treasure items. |
| `E3_4a/b/c` | **P2** | `mod/lua/Offline/Bag.lua:129-134` (`ProtoID_UseItemGift`) | **Choice box server-side reward multiplier / duplication.** For choice boxes (`effectType1 == 2`, e.g. item `736`, pick `45025`, `minNum1 = 50`), the handler computes `each * count * math.max(tonumber(amounts[i]) or 1, 1)` without bounding `chooseCountList` or deduplicating `chooseItemIDList`. Owning 1 box and sending `chooseCountList={999}` yields `49,950` (expected `<=50`); `count=5, chooseCountList={5}` yields `1,250` (expected `250`); duplicate picks `{45025, 45025}` yield `100`. Verified client UI `WndBagPropDetail:673-674` sends `nSelectItemCount = {1}`, so normal single-pick UI is unaffected, but the server handler is unguarded. |
| `E4_3` | **P2** | `mod/lua/Offline/Shop.lua:133-163` (`ProtoID_ShopBuy`) | **Non-atomic multi-item shop batch loses stock on late abort.** Send `shopIdList = { 101018, 401001 }`, `numberList = { 1, overHeroCap }`. Iteration 1 mutates `101018.leftCnt` (`1 -> 0`) (and deducts non-currency cost if any); iteration 2 aborts on `HeroModel.MaxHaveNum()` returning `rc=0` with 0 rewards granted, leaving item 1's stock permanently lost. |
| `E4_2` | **P2** | `mod/lua/Offline/Server.lua:432-450` (`api.pay`) | **Duplicate item IDs in a single `api.pay` call bypass balance checks.** With `S.items[203] = 4`, `api.pay("203#203", "3#3")` checks `4 < 3` twice (passing), subtracts `3` twice (`-2`), deletes the key, and returns `true` despite a shortfall of 2. |
| `E3_1`, `E3_2a/b` | **P2** | `mod/lua/Offline/Shop.lua:135` (`ProtoID_ShopBuy`) | **Invalid quantity coercion and `math.huge` injection.** `math.max(math.floor(tonumber(numbers[i]) or 1), 1)` silently coerces `0`, `-5`, `"abc"`, `0.5`, and `NaN` to `1` (executing a purchase instead of rejecting), and accepts `math.huge` on unlimited-stock items (`shopId = 21001`), storing `S.items[itemID] = inf` (wiped to `0` on next save). |
| `E3_3a/b` | **P2** | `mod/lua/Offline/Bag.lua:119` (`ProtoID_UseItemGift`) | **Invalid item-use count silently clamped instead of rejected.** `count = 0` or `-10` coerces to `1` and consumes a box (`rem 3 -> 2 -> 1`); `count = 10` when `have = 2` silently consumes both instead of rejecting. |
| `E2_6b` | **P2** | `mod/lua/Offline/Server.lua:859-880` (`ProtoID_ReceiveChapterBox`) | **Unpassed future chapter boxes are claimable.** An account at Chapter `1-0` requesting `baseId = 10` receives Chapter 10's box rewards with no chapter progress check. |
| `E5_6` | **P2** | `Tasks.lua:18`, `Shop.lua:71`, `Welfare.lua:23`, `Misc.lua:93`, `Server.lua:671` | **Backward device clock triggers spurious daily resets.** All daily reset guards compare `day ~= today` instead of monotonic `< today`. Moving clock backward `20261224 -> 20261223` allowed an extra `ProtoID_SignInReward` claim (`rc=1`, `signIn.no` 2→3). |
| `E2_7b/c` | **P2** | `mod/lua/Offline/Misc.lua:209-217` (`ProtoID_GetHeroRollbackGift`) | **Nil payload crashes handler (`offline error`); bogus IDs accepted.** Nil `type`/`baseId` fails string concatenation; nonexistent `(9999, 99999999)` succeeds (`rc=1`) and increments `S.bookStar`. |
| `E3_6` | **P2** | `mod/lua/Offline/Welfare.lua:91` (`ProtoID_ReceiveMailGift`) | **Mail with `gift = nil` crashes handler (`offline error`)** because `api.grant(m.gift)` iterates `ipairs(nil)`. |
| `E5_3`, `E5_1b` | **P2** (design / post-campaign) | `Server.lua:882-890`, `Shop.lua:117-127` | **No daily cap on `ProtoID_ChapterQuickly` or `ProtoID_RefreshShop`.** 5/5 rapid Quick AFK calls and 10/10 free shop refreshes (restocking limited daily items) succeeded. Directly impacts future finite-Diamond economy and AFK Perk value (also flagged in [Premium audit](PREMIUM.md)). |

---

## Handoff

**SAVE-ECONOMY-QA · Antigravity High (QA & Coordinator) · `85c137b` (`1678bed`, tree `812d6bc80d56919d0f095c73b19f6e7309737ea8`) → no code changes · Plague Invader 1.0.38 (56) synthetic saves · before: PI-02 unit & Build 7 economy stress unverified on Build 7 → after: Save Integrity (21,726 POSIX PASS, 825 Windows-only FAIL, 1 P1 + 2 P2 + 3 P3 save findings, 5/5 cold reload PASS) and Economy Stress Test (21 PASS, 19 FAIL: 1 P1 + 10 P2 economy findings, 4/4 cold reload PASS) documented · evidence: this report (private raw logs kept outside Git) · ruled out: PI-02 POSIX rename regression, 65536-constant failure on realistic 1000-hero/2000-gear saves, normal single-pick choice box UI multiplication, standard mail/sign-in/daily/weekly/box double-claim regressions, Android device verification (NOT RUN) · next action: run independent QA on Claude High's local campaign candidate `56e6eee`, then obtain owner decision on finite vs unlimited Diamonds and fix prioritization.**
