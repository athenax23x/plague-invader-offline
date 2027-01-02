# Premium, top-up and Perks audit

Static comparison of Idle Survivors 1.0.22, Plague Invader 1.0.38 and offline Build 7. Research only: no code, save, price or live-service change was made, and nothing was run in a game client.

| Input | Version |
|---|---|
| Idle Survivors | 1.0.22, `install_time_pack.apk`, SHA-256 `811D31BF…CAC9E` (hash taken from the earlier Idle report, not recomputed) |
| Plague Invader | 1.0.38, decoded Lua and 1.0.38 tables |
| Offline | Build 7, `85c137b28443173649fb5a5334bbeb3e7313d60b` |
| Item list | [inventory.csv](inventory.csv), 181 rows |

Paths starting with `ui/`, `data/`, `model/` or `handler/` are game Lua (the real files end in `.lua.txt`). `Offline/` means `mod/lua/Offline/`. Line numbers are for Plague unless marked Idle.

## Main findings

1. **Perks can already be sold for Diamonds.** The Super Perks page supports a Diamond price in both games (`payType` 1). The offline server only has to send the Perk list and handle the purchase. Mecha Perk and Adventure Perk also have their own windows, and those are cash only.
2. **In Build 7, any Diamond price is free.** Every currency is fixed at 999,999,999. Paying deducts nothing and earning adds nothing (`Offline/Server.lua:8`, `:366-384`, `:457-484`). "Buy with existing Diamonds" therefore means "claim for free" unless Diamonds become a real balance.
3. **If Diamonds become a real balance, 17 products return Diamonds.** They include five Diamond weekly cards, the 100-Summons Box, the monthly cards, the funds and the Piggy Bank. Section 9 lists them.
4. **Most prices and pack contents are not in either client.** The server sent the payment list, the Perk list, pack contents, pass tracks and fund tables. Those contents would have to be designed or recovered elsewhere.
5. **Idle can sell passes for Diamonds and Plague cannot.** Idle has its own message for it (protocol 1228). It is the closest model for passes offline.
6. **Two claims in the earlier Idle report need correcting:** the 10,000 Draw Gift Box and the detail on the Ultimate Card. See section 8.

## 1. Coverage

| Group | Rows | Contents known from the client |
|---|---:|---|
| Perks | 8 | Benefits yes; price, days and bonus gift no |
| Event-only perks | 6 (2 Idle only) | No |
| Subscribe Perks | 2 | Yes; price no |
| Monthly cards and double benefit | 3 | Partly |
| Funds and Piggy Bank | 4 | No; banner totals only |
| First and cumulative top-up | 7 (3 Idle only) | Yes |
| V Levels and V gifts | 21 | Yes, including Diamond prices |
| Pack and top-up surfaces | 22 (2 Idle only) | No |
| Pass medals | 19 | Medal items only |
| Daily boxes and weekly cards | 22 (1 Idle only) | Yes; sale price no |
| Payment vouchers | 20 (1 Idle only, unnamed) | Yes |
| Rewarded ads, Ad Coupon | 5 + 1 | Limits yes |
| Deluxe Shop and Ultimate Card | 8 + 1 (Idle only) | Yes |
| Monthly Card Shop | 9 | Yes |
| Vehicles and parts | 8 + 5 (1 of each Idle only) | Yes |
| Community rewards, gift codes, lucky boxes | 6 + 1 + 3 | Mostly |

A "surface" is a sales window whose products came from the server, so its individual packs cannot be counted. General Diamond shops are summarised in section 7 and are not in the CSV one by one.

Names alone were not used to decide what costs real money. A product is marked cash only where the code starts a payment order or the table gives a `payId`.

## 2. Perks

### Where they are

| | Idle | Plague | Build 7 |
|---|---|---|---|
| System 76 | Named "Perks", opens at stage 1-3 | Named "Super Perks", opens at stage 2-6 | Locked |
| System 135, Subscribe Perks | Condition 9990000, effectively closed | Same | Locked |

The page is `ui/privilegemain/comprivilegemain`, with the tabs "Super Perks" and "Subscribe Perks". Idle's English text also uses "AFK Perk", "Main Stage Perk", "Mecha Perk", "Adventure Perk" and "Ad Perk". Plague's interface text file was not available locally, so exact Plague wording is unconfirmed outside its tables.

### Super Perks

| ID | Perk | Benefit | Build 7 |
|---:|---|---|---|
| 2 | Event | Double City and Map Event rewards | Not present |
| 3 | AFK | 2 more free and 4 more paid Fast Rewards a day; double daily AFK claims | No value yet: Fast Rewards are free and unlimited |
| 5 | Main Stage | Extra campaign task rewards, with earlier tasks paid retroactively by mail | Not present |
| 6 | Daily Pack | Buy all daily packs in one tap | Not present |
| 7 | Mecha | Timed. Opens restricted vehicle redemption and Mecha Coin tasks | Always on (`Offline/EventShop.lua:105`) |
| 8 | Adventure | Guild dungeon stamina every 1,800 s instead of 3,600 s; cap 40 instead of 20 | Mode blocked |
| 10 | Ad | Ad rewards without the video | No ads |
| 11 | World Boss (Idle only) | Not described; listed only while World Boss is open | Mode absent |

- **Price:** `payType` 1 is Diamonds, with the amount in `payId`. `payType` 2 is real money (`ui/privilegemain/subscribeitem.lua:32-47`, `:144-155`).
- **Duration:** the server sends `day` and `expireTime`. Both at 0 means permanent. Whether buying a timed Perk again adds days is decided by the server and is unknown.
- **Extra gift:** a cash Perk also credits the Diamonds of its payment row and a server gift.
- **Messages:** 1131 sends the list, 1130 buys, 1132 updates ownership.
- **Cash-only windows:** Mecha (`ui/carrierskin/wndcarrierskinprivileges.lua:180`) and Adventure (`ui/dungeon/wnddnfprivilege.lua:179`) do nothing on a Diamond price. Selling both from the Super Perks page avoids a client patch.
- **Possible price or sale changes in Idle:** Idle-only mail texts announce compensation for Event, Mecha, Main Stage and Adventure Perk adjustments. Current sale status needs the live server.

**Plague bug to handle:** the Ad Perk ownership check is reversed for a timed Perk. It returns true after expiry and false before it (`model/advertisementmodel.lua:86-97`). Idle fixed this. A permanent Ad Perk is unaffected.

### Subscribe Perks

Two real-money periods exist: 7 days (`payId` 18) and 30 days (`payId` 56). Both give the same five buffs in both games: one buff choice at Expedition start, and +10% stats in Skyscraper Rescue, Faction Rescue, Heroic Course and Alien Campaign. The first-purchase bonus is 0 days. Idle's rule text says this purchase gives no V EXP and does not count for top-up events.

### Event-only perks

Lost Treasure, Alien Baby, Treasure Hunt and Assault Operation exist in both. Collect Game and Dragon Boat Race are Idle only. All are cash only in `ui/losttreasure/wndtreasureprivilege.lua` and depend on events that Build 7 does not have.

## 3. V Levels

Both games have 21 levels with the same V EXP needs (60 at level 1, 2,000,000 at level 21), the same gifts and the same gift prices (18 to 28,888 Diamonds, one purchase per level). Benefits include higher AFK income, a longer AFK cap, more hero slots, vehicle stats, battle skip at level 3, speed ×3 at level 6 and level skipping at 11.

Plague has 237 benefit rows and Idle 206. The 31 extra rows are free Game Machine sweeps from level 2 and higher Lottery Coin output from level 11. Every level's buff list differs for this reason.

Build 7 fixes the account at V12:

- Gifts 1 to 12 can be claimed once each. The Diamond price is shown by the table but not checked or charged (`Offline/Profile.lua:134-143`).
- Gifts and levels 13 to 21 cannot be reached.
- The V12 table gives a 30-hour AFK cap, but the server stops at 12 hours (`Offline/Server.lua:587`, `:593`). This is a separate offline mismatch.

## 4. Top-ups

**Diamond packs.** The payment list comes from the server. A Korean product list in both clients names packs `gem60`, `300`, `680`, `1280`, `3280` and `6480`. Its price suffixes are not a safe source for other regions.

**First and cumulative top-up.** The threshold is a configuration value that the game converts to local currency. It is not a verified price.

| ID | Offer | Trigger | Window | Games |
|---:|---|---|---|---|
| 1001 | 1st Top-Up, 3 daily rewards | 6 cumulative | Idle 7 days, Plague 4 days | Both, contents differ |
| 1011 | Great Offers | One purchase, value 45 | 48 h | Both; `payId` 55 Idle, 57 Plague |
| 2001 | Fancy 1st Top-Up, 3 daily rewards | 6 cumulative | From account day 8 Idle, 5 Plague | Both, contents differ |
| 2011 | Fancy Gifts | One purchase, value 45 | 48 h | Both; Idle gives an SSS choice card, Plague a random faction SSS hero |
| 10011, 10012, 10013 | Accumulated Recharge | 30, 98, 328 | 7 days | Idle only |

Full contents are in the CSV. Build 7 locks the system and blocks its window.

## 5. Cards, funds and passes

| Product | Evidence | Unknown |
|---|---|---|
| Monthly Card | 30 days, renewal extends; daily Diamonds; double guild red packets | Daily amount, price |
| Deluxe Monthly Card | 30 days; daily Diamonds; opens Monthly Card Shop | Daily amount, price |
| Double Benefit | 30 days after a cumulative payment; can be repeated | Threshold |
| Monthly Fund: Valuable, Supreme | Daily claims; the Supreme banner advertises 59,400 Diamonds | Reward table, price |
| Growth Fund | `payId` 117; the banner advertises 83,000 Diamonds | Reward table, price |
| Piggy Bank | Battles fill it; payment releases the Diamonds | Size, grades, price |
| Passes | 19 medal items in both games; free and paid tracks; levels can be bought | Tracks, tasks, prices |

The Monthly Card Shop has 9 goods in both games: 50 free Diamonds a day and eight items for 750 to 2,500 Diamonds. Build 7 tries to add this shop but skips it because system 174 is locked (`Offline/Shop.lua:100-107`).

For passes, Idle checks a `payType` for each stage and sends protocol 1228 for Diamonds (Idle `ui/waroder/wndwarodermain.lua:802-809`). Plague always opens a cash order (`:757`).

## 6. Pack surfaces and daily boxes

**Can already show a Diamond price:** direct packs, direct purchase, series gift, recruit gift, star recruit gift, guild stamina shop, time-limited packs and choose-your-own packs.

**Cash only in the client:** one-tap daily packs, Super Weekly Card, God of Wealth, daily pay, 7-day upgrade packs, hero training, cards, funds and event perks.

**Two traps:**

- In stage gifts, `payType` 1 means cumulative top-up, not Diamonds (`ui/jieduanlibao/comstagegiftpackageitem.lua:39-61`).
- In condition packs, a Diamond price above 0 reads an undefined variable, so the row would raise a Lua error (`ui/conditiongiftpack/comconditiongiftpack.lua:260`; Idle `:461`).

**Daily boxes** are normal bag items that pay once a day, and their contents are in the client. There are 21 shared boxes and one Idle-only box. No shop row or gift in either client sells or grants them, so their source was the server. Opening them already works in Build 7. Three are on sale in the offline Event Packs tab: 40001 100-Summons Box, 40105 Recast Weekly Card and 40113 SSS Hero Shard Weekly Card.

In Build 7, 16 of the 21 shared boxes contain only unlimited currencies, so opening them has no effect. The other five are 40001, 40105, 40106, 40113 and 40116.

Item 40103 "Weekly Summon Card" points to the same reward row as 40102 and pays **Faction** Summon Tickets in both games.

## 7. Ads, vouchers, codes and shops

**Rewarded ads** have the same five rows in both games:

| IDs | Reward | Limit |
|---|---|---|
| 101, 102, 103 | One extra ATM exchange for tier 1, 2 or 3 | 1 a day each |
| 201 | One Fast Rewards claim | 1 a day, 300 s cooldown |
| 301 | One ad-priced daily pack | The pack's own limit, 300 s cooldown |

A server switch turns all ads on or off. The World Boss revive ad is set to 0 in both. Item 100 "Ad Coupon" exists in both and its text says it skips ad videos, but no client code using it was found. The offline ATM works with its daily limits, without ads.

**Payment vouchers** (items 9000 to 9019) replace cash when a pack is bought. Seventeen are tied to a `payId`, two more are named "Eternal Coins" and "Vouchers", and 9019 is an unnamed Idle-only row. The server switches them on. Nothing in the client tables grants them.

**Gift codes** are a separate feature: the player types a code and the server validates it (protocol 1070). Build 7 blocks that window.

**Diamond shops.** Plague has 28 shop types with Diamond prices, led by Discount (636 rows), Adventure (135) and Daily (16). The only extra Idle shop type is 121, the Deluxe Shop. Build 7 adds seven Diamond tabs of event and paid items, with prices set by quality.

**Vehicles.** Four shared vehicles cost Mecha Coins in Plague and Earth Coins in Idle, or are free. Three shared parts have a cash price. Build 7 replaces it with 200 Mecha Coins, which are also unlimited.

## 8. Earlier claims rechecked

| Claim | Result |
|---|---|
| 7-day upgrade packs are Idle only and paid | **Confirmed.** The window creates cash orders. One pack is offered per day slot and group, and earlier days stay on sale. Contents and prices come from the server. |
| The Ultimate Card is the Deluxe Shop currency | **Confirmed, with detail.** Item 818 pays for eight goods costing 1 to 10 cards. It is not a payment card, membership or Perk. No client table shows how it is earned; its text says an event. |
| The 10,000 Draw Gift Box gives a gift a day for 7 days | **Incorrect.** The item text says ten draws a day for 1,000 days. The seven gifts are a repeating week: six days of Talents tickets ×10, then one of Faction tickets ×10. The server decides when it ends. |

### Differences in both directions

- **Idle only:** 7-day upgrade packs, three cumulative top-ups, Deluxe Shop and Ultimate Card, 10,000 Draw Gift Box, Diamond pass purchase, World Boss Perk, two event perks, Behemoth Factory pack page, hero choice in condition packs, Fairy Queen and one vehicle part. Three lucky boxes (777 to 779) are named in Idle; Plague has the same item IDs without names.
- **Plague only:** 31 V Level benefits, and the Mecha Coin prices for vehicles. No premium-named item ID exists only in Plague. Item 776, "Time and space recruitment vouchers", is a summon ticket that Idle renamed, not a payment voucher.
- **Same in both:** Perks 2 to 10, Subscribe Perks, ad table, gift codes, voucher code, Monthly Card Shop, V gifts and 21 daily boxes.

## 9. Selling everything for Diamonds

This maps the owner's decision to what is technically needed. It sets no prices.

| Route | Meaning | Applies to |
|---|---|---|
| Price only | The client can show a Diamond price; the offline server supplies the data and the grant | Super Perks 2, 3, 5, 6, 10; most direct packs; time-limited and choose-your-own packs |
| Sell from the list | As above, but only from the Super Perks page | Mecha Perk, Adventure Perk |
| Shop row | Add the item to an offline Diamond tab | Daily boxes, Deluxe Shop goods that exist in Plague, Ad Coupon |
| Client patch | The window only knows cash | Cards, funds, Piggy Bank, Subscribe Perks, event perks, Great Offers, Fancy Gifts, one-tap daily packs, Super Weekly Card |
| New rule | The benefit depends on payment progress | V Levels, 1st and accumulated top-up, Double Benefit, daily and continuous top-up, turntable |
| Port | Missing from Plague | 7-day packs, Diamond pass purchase, Ultimate Card, 10,000 Draw Gift Box, SSS+ card, Behemoth Choice |
| Leave out | No sensible Diamond version | Diamond top-up packs, vouchers, gift codes |

| Product | Offline grant | Limit to keep | Still missing |
|---|---|---|---|
| Event Perk | Double City and Map Event rewards | Once, or by days | Price, days |
| AFK Perk | +2 free, +4 paid claims; double AFK | Needs a daily Fast Rewards limit first | Price, days |
| Main Stage Perk | Extra task reward, plus earlier tasks | Pay each task once | Price, exact multiplier per task |
| Daily Pack Perk | One-tap purchase | Needs daily packs | Price, pack contents |
| Mecha Perk | Vehicle access, extra Mecha Coins | Timed | Price, days. Today it is free and always on |
| Adventure Perk | Faster stamina, cap 40 | Timed or permanent | Price; mode is not playable offline |
| Ad Perk | Claim ad rewards directly | Keep the ad limits | Price; decide whether offline needs it |
| Subscribe Perks | Five known buffs | 7 or 30 days, extendable | Price |
| Monthly cards | Daily reward and shop access | 30 days, one claim a day | Daily amounts, price |
| Funds | Stage or daily rewards | Once per cycle | All reward rows |
| Passes | Paid track | Once per season | Tracks, tasks, season length |
| V Levels | Level benefits and gifts 13 to 21 | Each level and gift once | Rule for gaining a level |
| Top-up offers 1001 to 10013 | Contents known | Once per account | Trigger that replaces payment |
| Daily boxes | Contents known | One claim a day; purchase limit | Price |
| Direct and event packs | Unknown | Server `buyLimit` | Contents, price |

### Diamond loops

These return Diamonds. They have no effect today and become exploits if Diamonds turn into a real balance.

| Product | Diamonds returned |
|---|---:|
| 40101 Diamond Weekly Card | 8,500 |
| 40108 Diamond Weekly Card | 12,000 |
| 40111 Diamond Weekly Card | 20,000 |
| 40110 Diamond Weekly Card | 24,000 |
| 40118 Lunar New Year Weekly Card | 24,000 |
| 40001 100-Summons Box, **on sale offline, stock 99 that never runs out** | 300 |
| 779 Diamond Lucky Box | about 1,850 on average (5 openings; calculated from the gift weights) |
| Supreme Fund, Growth Fund | 59,400 and 83,000 (banner text) |
| Monthly Card, Deluxe Card, Double Benefit, Valuable Fund, Piggy Bank, Diamond packs | Unknown |
| Super Weekly Card | Depends on which box it sells |
| Monthly Card Shop, good 115001 | 50 a day, free |

Perks can loop too if the offline version copies the Diamond credit that came with cash purchases. Leaving that credit out removes the loop.

### Other repeatable gains

- **Fast Rewards:** each call pays 2 hours of AFK income with no daily limit (`Offline/Server.lua:914-926`). Currency has no effect now, but non-currency AFK items accumulate.
- **Event Shop tabs:** stock is not saved and is always full (`Offline/EventShop.lua:1-6`).
- **Free daily Diamonds:** Daily Shop good 102201 gives 50 a day. The Arena-type shop 110 sells Diamonds for Champion Coins with no limit, and that coin is also unlimited.
- **Shop refresh:** a manual refresh is free, never runs out and refills the shop, so daily purchase limits do not hold (`Offline/Shop.lua:117-127`).
- **Vehicles and parts:** priced in Mecha Coins, an unlimited currency.
- **Making only Diamonds finite is not enough:** tickets, War EXP, Gene Potions, AI Chips and Mecha Coins are in the same unlimited set of 61 currencies.

### Decision for the owner, after the campaign work

**Decided by owner (23 December 2026): Keep Diamonds unlimited (`999,999,999`).** Because Diamonds remain unlimited, "buy with Diamonds" acts as a free unlock/claim flow, the 17 Diamond-returning products above do not create finite-currency loops, and no finite-balance save migration is required.

**Phase 1 implementation complete & verified in simulator (23 December 2026):** Local branch `feat/premium-diamond-perks` (`a7b4538` → `2ea3513`, tree `40dbcdda`) implements Super Perks (76), Subscribe Perks (135), Monthly Cards (139) + Monthly Card Shop (174), V Levels 13–21 + V Gifts 1–21 + 30–60h AFK cap, Premium Packs Tab 408 (37 goods), and fixes Plague's inverted timed Ad Perk and Event Perk checks. See [PREMIUM-QA-2ea3513.md](PREMIUM-QA-2ea3513.md) (70/70 suite, 48/48 `adv_b7`, 30/30 negative, 19/19 cold reload PASS; Android NOT RUN). Remaining for Phase 2: server-only cash windows/packs without client reward tables (daily/weekly packs, first/cumulative top-up, funds, war orders, Piggy Bank, one-tap packs, event perks, Super Weekly Card) and `comconditiongiftpack.lua:260` (unreachable offline).

## 10. Unresolved

- Payment tiers, regional prices and Diamond amounts
- Perk prices, durations, gifts, and whether timed Perks stack
- Contents of every server-sent pack. The gift IDs named in the client banner table are missing from both gift tables
- Monthly Card amounts, fund tables, pass tracks and event schedules
- How the Ultimate Card, daily boxes, lucky boxes and vouchers were obtained
- What is on sale today in either live game
- Plague's exact interface wording

Resolving these needs old server captures, saved screenshots or an owner decision. No live service was contacted.

## Verification

| Check | Result |
|---|---|
| Table counts, contents and IDs in the CSV, generated from decoded tables | PASS |
| Unique CSV keys | PASS |
| Offline behaviour, by reading code at `85c137b` | READ, not executed |
| Desktop tests, phone, live game | NOT RUN |

**Handoff:** PREMIUM-AUDIT (owner request, outside the queue) · research · `85c137b`, no head commit · Idle 1.0.22 and Plague 1.0.38 · before: Perks and premium not mapped, two claims imprecise → after: 181 rows mapped · evidence: this file and `inventory.csv` · ruled out: Ultimate Card as a payment product; vouchers as gift codes; a client price table · next action: publish on the docs branch, finish the campaign work, then ask the owner about the Diamond balance.
