-- The rest of what the game sold for real money, now for diamonds: First Top-Up offers, Monthly and Growth Fund, packs,
-- Super Weekly Card, Piggy Bank, Campaign Packs, War Orders and Core Modules. Every purchase and claim goes through the
-- game's own windows; broken and repeated requests are sent directly.
dofile("crawl.lua")

-- The clock of the phone, moved by whole days. The test starts at noon of a Wednesday in the middle of a month, so that a
-- few days more stay in the same month and never touch midnight.
local plainTime, moved = os.time, 0
os.time = function(t) if t then return plainTime(t) end return plainTime() + moved end
do
    local t = os.date("*t")
    local day = os.time({ year = t.year, month = t.month + 1, day = 8, hour = 12 })
    while os.date("*t", day).wday ~= 4 do day = day + 86400 end
    moved = day - plainTime()
end
local function days(n) moved = moved + n * 86400 end

-- as if the shops had none of the goods: every offer is there and its machinery can be tried (build9_fixes.lua: which stay)
package.loaded["Offline/Server"].Api.inShops = function() return false end
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150 end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local api = Server.Api
local H, S = api.H, api.save()
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local function open(name, data)
    UIWindManage.ShowWind(name, data or {})
    frames(5)
    expect(name .. " opens", shown[name] ~= nil and not OfflineBlockedWindows[name], shown[name])
    return shown[name]
end
local function close(name) UIWindManage.CloseWind(name) frames(3) end
-- the answer to one request: worked or not, and what came with it
local function hear(protocol, ask)
    local code, result
    local function listen(c, r) code, result = c, r end
    Event.AddListener(protocol, listen)
    local good, err = pcall(ask)
    frames(3)
    Event.RemoveListener(protocol, listen)
    if not good then print("FAIL " .. protocol .. " " .. tostring(err)) end
    return code == 1, result or {}, code
end
local function ask(protocol, ...)
    local args, n = { ... }, select("#", ...)
    return hear(protocol, function() HandlerServer.SendClientCall(netEventIDs[protocol], unpack(args, 1, n)) end)
end
local function order(payId, text) return ask("ProtoID_GetOrderId", "payId", payId, "channelId", 0, "extendParam", text) end
local function flat(v)
    if type(v) ~= "table" then return tostring(v) end
    local keys, out = {}, {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. flat(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end
-- everything this server keeps about sold goods and what they paid
local KEPT = { "firstOffers", "monthFunds", "growthFund", "packs", "weekCard", "piggy", "chapterPacks", "passes", "boxes",
    "vipPoint", "vipLv", "items", "nuclear" }
local function kept()
    local all = {}
    for _, key in ipairs(KEPT) do all[key] = api.save()[key] or "none" end
    return flat(all)
end
-- a request that must change nothing
local function refused(what, fn)
    local before = kept()
    local good = fn()
    expect(what .. " is refused", good ~= true and kept() == before, good)
end
local function reload()
    api.markDirty()                                 -- the test writes into the save itself, too
    frames(40)
    local before = kept()
    Server.Init()
    S = api.save()
    -- what the client forgets and asks for at a login
    DataMgr.Get(WarOderData):ClearWarorderMap()
    HandlerServer.SendClientCall(netEventIDs.ProtoID_EnterGame, "os", 2)
    HandlerCampTower.SendRoleCampTowerInfo()
    HandlerActivity.SendActivityInfoList()
    frames(20)
    return kept() == before
end
-- a list of rewards arrived in the bag; diamonds and other endless currencies are only shown
local function arrived(before, rewards)
    local sum = {}
    for _, r in ipairs(rewards) do sum[r.a] = (sum[r.a] or 0) + r.b end
    for id, count in pairs(sum) do
        if not api.isCurrency(id) and not api.grantByType[api.cfg("BaseItem", id).type]
            and (S.items[id] or 0) - (before[id] or 0) < count then return false, id end
    end
    return next(sum) ~= nil
end
local function bag() local all = {} for id, n in pairs(S.items) do all[id] = n end return all end
-- the store of the phone must never be asked for money
local cashCalls = 0
function HandlerRecharge:OnRecharge() cashCalls = cashCalls + 1 end
local BROKEN = { 0, -1, 0.5, "abc", 1e15, 0 / 0 }

for _, id in ipairs({ 56, 140, 141 }) do
    expect("system " .. id .. " is open", RoleSystemOpenModel.CheckSystemOpenByType(id, false, false), id)
end

---------------------------------------------------------------- First Top-Up offers
local function firstOffer(id)
    local w = open("WndFirstCharge", { baseId = id })
    expect("offer " .. id .. " costs diamonds", tostring(w.btnGo.title):find("^%d+ Diamonds$") ~= nil, w.btnGo.title)
    refused("day 1 of " .. id .. " before it is bought", function() return (ask("ProtoID_ReceiveSecondRechargeGift", "drawDay", 1, "id", id)) end)
    local points = S.vipPoint or 0
    w:OnGoClick({ sender = w.btnGo }) frames(5)
    expect("offer " .. id .. " is bought", S.firstOffers and S.firstOffers["o" .. id] ~= nil, "")
    expect("and gives V EXP", (S.vipPoint or 0) > points, S.vipPoint)
    for day = 1, 3 do
        if day > 1 then
            refused("day " .. day .. " of " .. id .. " a day early", function() return (ask("ProtoID_ReceiveSecondRechargeGift", "drawDay", day, "id", id)) end)
            days(1)
            DataMgr.Get(FirstRechargeData):FreshDrawState()     -- what the client does at midnight
        end
        w:RefeshShowDay() w:SetDayState(day)
        points = S.vipPoint
        local before, good, result = bag()
        good, result = hear("ProtoID_ReceiveSecondRechargeGift", function() w:OnGoClick({ sender = w.btnGo }) end)
        expect("day " .. day .. " of " .. id .. " pays", good and arrived(before, result.rewardList), result.rewardList and #result.rewardList)
        if day == 1 then expect("with the 1000 V EXP in it", S.vipPoint == points + 1000, S.vipPoint - points) end
        refused("day " .. day .. " of " .. id .. " twice", function() return (ask("ProtoID_ReceiveSecondRechargeGift", "drawDay", day, "id", id)) end)
    end
    days(-2)
    close("WndFirstCharge")
end
local function greatGift(id)
    local w = open("WndGreatGift", { baseId = id })
    local before, points, good, result = bag(), S.vipPoint or 0
    good, result = hear("ProtoID_ReceiveSecondRechargeGift", function() w:OnGoClick({ sender = w.btnGo }) end)
    expect("great gift " .. id .. " pays at once", good and arrived(before, result.rewardList), result.rewardList and #result.rewardList)
    expect("and its price gives V EXP", S.vipPoint > points, S.vipPoint - points)
    close("WndGreatGift")
    refused("great gift " .. id .. " twice", function() order(tonumber(ConfigMgr.Get(ConfigData.BaseFirstRecharge):GetById(id).payId), "BaseFirstRecharge#" .. id) return false end)
end
refused("the second offer before the first", function() order(9000012, "BaseFirstRecharge#2001") return false end)
refused("the great gift before its offer", function() order(55, "BaseFirstRecharge#1011") return false end)
refused("an offer for the price of another", function() order(55, "BaseFirstRecharge#1001") return false end)
firstOffer(1001) greatGift(1011) firstOffer(2001) greatGift(2011)
for _, wrong in ipairs(BROKEN) do
    refused("day " .. tostring(wrong), function() return (ask("ProtoID_ReceiveSecondRechargeGift", "drawDay", wrong, "id", 1001)) end)
end
expect("the offers are saved", reload(), "")

---------------------------------------------------------------- Monthly Fund
local T = WelfareModel.Type
local function welfare(tab)
    close("WndWelfareMain")
    local w = open("WndWelfareMain", { type = tab })
    return w and w.curItem
end
local month = welfare(T.MonthFund)
expect("two funds", #month.activityFundList == 2, #month.activityFundList)
for number, price in ipairs({ 1500, 4500 }) do
    if number == 1 then month:OnBtnFund() else month:OnBtnVipFund() end
    frames(4)
    local id = month.activityId
    expect("fund " .. number .. " has 28 days and a price", #month.rewardList == 28 and month.btnBuy.title == price .. " Diamonds", month.btnBuy.title)
    refused("collecting fund " .. number .. " before it is bought", function() return (ask("ProtoID_GetActivitySignFundAllGift", "relateId", id)) end)
    month:OnBtnBuy() frames(5)
    expect("fund " .. number .. " is bought", S.monthFunds and S.monthFunds["f" .. number] ~= nil, "")
    refused("fund " .. number .. " twice", function() order(9000020 + number, "ActivitySignFund#" .. id * 100 + 1) return false end)
    local before, good, result = bag()
    good, result = hear("ProtoID_GetActivitySignFundAllGift", function() month:OnBtnBuy() end)
    expect("its first day pays", good and arrived(before, result.rewardList), result.rewardList and #result.rewardList)
    refused("the first day twice", function() return (ask("ProtoID_GetActivitySignFundAllGift", "relateId", id)) end)
    refused("the second day early", function() return (ask("ProtoID_GetSignFundReward", "id", id * 100 + 2)) end)
    days(3)
    good, result = ask("ProtoID_GetActivitySignFundAllGift", "relateId", id)
    expect("three days later three days pay", good and #result.rewardList == 3 and S.monthFunds["f" .. number].got == 4, #(result.rewardList or {}))
    days(-3)
    refused("the clock set back pays nothing", function() return (ask("ProtoID_GetActivitySignFundAllGift", "relateId", id)) end)
    days(40)
    good, result = ask("ProtoID_GetActivitySignFundAllGift", "relateId", id)
    expect("in the end all 28 days are paid", good and #result.rewardList == 24 and S.monthFunds["f" .. number].got == 28, #(result.rewardList or {}))
    refused("and nothing after them", function() return (ask("ProtoID_GetActivitySignFundAllGift", "relateId", id)) end)
    days(-40)
end
refused("a fund that does not exist", function() order(9000021, "ActivitySignFund#5") return (ask("ProtoID_GetActivitySignFundAllGift", "relateId", 1)) end)

---------------------------------------------------------------- Growth Fund
S.roleLevel = 65
local growth = welfare(T.GrowthFund)
expect("twelve steps", #growth.tbFundData == 12, #growth.tbFundData)
expect("the fund has a price", growth.btnBuyFund.title == "2000 Diamonds", growth.btnBuyFund.title)
local function step2(id)
    local item = GrowFundItem:New()
    for _, data in ipairs(growth.tbFundData) do if data.baseId == id then item:InitFundItemInfo(data) end end
    return item
end
refused("the paid half before it is bought", function() return (ask("ProtoID_GetRoleFundGift", "id", 1, "type", 2)) end)
growth:BuyFundGift() frames(5)
expect("the fund is bought", RoleModel.IsBuyFund() and S.growthFund.bought == 1, "")
refused("the fund twice", function() order(117, "GrowthFund") return false end)
for id = 1, 6 do
    for kind, press in ipairs({ "OnBtnReward", "OnBtnContinue" }) do
        local before, good, result = bag()
        good, result = hear("ProtoID_GetRoleFundGift", function() local item = step2(id) item[press](item) end)
        expect("step " .. id .. " pays its half " .. kind, good and arrived(before, result.rewardList), "")
        refused("step " .. id .. " half " .. kind .. " twice", function() return (ask("ProtoID_GetRoleFundGift", "id", id, "type", kind)) end)
    end
end
refused("a level that was not reached", function() return (ask("ProtoID_GetRoleFundGift", "id", 7, "type", 1)) end)
for _, wrong in ipairs(BROKEN) do
    refused("step " .. tostring(wrong), function() return (ask("ProtoID_GetRoleFundGift", "id", wrong, "type", 1)) end)
    refused("half " .. tostring(wrong), function() return (ask("ProtoID_GetRoleFundGift", "id", 1, "type", wrong)) end)
end
S.roleLevel = 150
close("WndWelfareMain")
expect("both funds are saved", reload(), "")

---------------------------------------------------------------- packs
local main = open("DrechargeMain")
local PAGES = { "Daily Packs", "Power Packs" }
local total = 0
local function buy(page, info)
    local item = ComSeriesGifItem:New()
    item:InitInfo(info)
    local before, good, result = bag()
    good, result = hear("ProtoID_ReceiveDrechargeGift", function() item:OnBuyClick() end)
    return good and arrived(before, result.rewardList), item, result
end
for number, name in ipairs(PAGES) do
    if main.m_curPage ~= number then main:onClickGiftPage(number) frames(5) end
    local page = main.m_curItem
    expect("page " .. number .. " is " .. name, main.txtTitle.text == name and #page.tbLabData == 3, main.txtTitle.text)
    for lab = 1, 3 do
        page:onClickGiftLab(lab) frames(3)
        local list = {}
        for i, info in ipairs(page.tbShowGiftList) do list[i] = info end
        expect(name .. " " .. lab .. " has a title and packs", #list >= 3 and page.BigHead1:GetChild("txtAdvert").text ~= "", #list)
        for _, info in ipairs(list) do
            local good, item = buy(page, info)
            expect(info.name .. " pays", good and (info.payId == 0 or item.txtCost.text ~= "") and #item.tbRewardData > 0, info.payId)
            for _ = 2, info.buyLimit do ask("ProtoID_GetDrechargePackageGift", "id", info.id) end
            refused(info.name .. " more often than allowed", function() return (ask("ProtoID_GetDrechargePackageGift", "id", info.id)) end)
            total = total + 1
        end
    end
end
expect("every pack was bought", total == 24, total)
refused("the One-Tap Pack without its perk", function() return (ask("ProtoID_GetDrechargePackageGift", "id", 200)) end)
for _, wrong in ipairs(BROKEN) do
    refused("pack " .. tostring(wrong), function() return (ask("ProtoID_GetDrechargePackageGift", "id", wrong)) end)
end
days(1)
ask("ProtoID_DrechargePackage")
expect("tomorrow the daily packs are back, the weekly ones are not", (ask("ProtoID_GetDrechargePackageGift", "id", 201))
    and not ask("ProtoID_GetDrechargePackageGift", "id", 211), "")
HandlerWelfare.SendPrivilegeGift(6) frames(20)
main:onClickGiftPage(1) frames(5)
main.m_curItem:onClickGiftLab(1) frames(5)
local oneTap
for _, info in ipairs(main.m_curItem.tbShowGiftList) do if info.id == 200 then oneTap = info end end
expect("the perk brings the One-Tap Pack: the price of what is left", oneTap and oneTap.payId == 2600, oneTap and oneTap.payId)
if oneTap then
    expect("it pays", (buy(main.m_curItem, oneTap)), "")
    expect("and uses the others up", S.packs.p202.n == 2 and S.packs.p203.n == 2 and S.packs.p204.n == 1, S.packs.p202.n)
end
refused("a daily pack after it", function() return (ask("ProtoID_GetDrechargePackageGift", "id", 202)) end)
refused("the One-Tap Pack twice", function() return (ask("ProtoID_GetDrechargePackageGift", "id", 200)) end)
days(-1)
refused("the clock set back: a daily pack", function() return (ask("ProtoID_GetDrechargePackageGift", "id", 202)) end)
days(8)
expect("next week a weekly pack is back", (ask("ProtoID_GetDrechargePackageGift", "id", 211)), "")
refused("but not a monthly one", function() return (ask("ProtoID_GetDrechargePackageGift", "id", 221)) end)
days(-8)
for _, page in ipairs({ 30, 50, 60 }) do
    local w = open("WndDirectPurchaseLocal", { page = page })
    expect("the packs on page " .. page, #w.drechargeDataList == (page == 60 and 4 or 3), #w.drechargeDataList)
    for _, one in ipairs({ unpack(w.drechargeDataList) }) do
        local item = ComDirectPurchaseItem:New()
        item:InitInfo(one.roleData, nil, one, true)
        local before, good, result = bag()
        good, result = hear("ProtoID_ReceiveDrechargeGift", function() item:GetBuyFunc(true) end)
        expect(one.name .. " pays", good and arrived(before, result.rewardList), one.payId)
    end
    close("WndDirectPurchaseLocal")
end
expect("the packs are saved", reload(), "")

---------------------------------------------------------------- the three buttons of the main screen
local A = DataMgr.Get(ActivityData)
local buttons = {}
for place = 1, 6 do
    for _, one in ipairs(ActivityModel.GetMainShowList(RoleSystemOpenModel.OpenType.LeftMenu, place)) do
        if one.activity then buttons[one.activity.id] = true end
    end
end
expect("card, bank and campaign packs are on the main screen", buttons[9201] and buttons[9202] and buttons[9203], flat(buttons))
local function press(id, name)
    close(name)
    ActivityModel.OnActivityClick(A:GetBaseActivityById(id)) frames(5)
    expect(name .. " opens", shown[name] ~= nil, "")
    return shown[name]
end
local card = press(9201, "SuperWeekCard")
expect("the card costs diamonds", card.txtCurPrice.text == "2000 Diamonds" and #card.tbGiftEntity == 3, card.txtCurPrice.text)
local before = bag()
card:OnBtnBuy() frames(5)
expect("the Super Weekly Card is bought", S.weekCard and S.weekCard.n == 1 and (S.items[40104] or 0) > (before[40104] or 0), S.items[40104])
refused("a second one this week", function() order(9000031, "ActivityRepeatPackage#9001,9201") return false end)
refused("a card that does not exist", function() order(9000031, "ActivityRepeatPackage#9002,9201") return false end)
expect("its box pays today", (ask("ProtoID_UseRepeatGift", "id", 10040104)), "")
refused("and not twice", function() return (ask("ProtoID_UseRepeatGift", "id", 10040104)) end)
days(7)
close("SuperWeekCard") card = press(9201, "SuperWeekCard")
card:OnBtnBuy() frames(5)
expect("next week there is another", S.weekCard.n == 1 and S.weekCard.since == api.period("week"), S.weekCard.since)
days(-7)
refused("the clock set back brings none", function() order(9000031, "ActivityRepeatPackage#9001,9201") return false end)
close("SuperWeekCard")

---------------------------------------------------------------- Piggy Bank
S.piggy = nil
local bank = press(9202, "WndPiggyBank")
refused("an empty bank", function() order(9000041, "ActivityPiggyBankPack#1") return false end)
for grade, full in ipairs({ 1000, 3000, 6000 }) do
    expect("bank " .. grade .. " holds " .. full, bank.progressBar.max == full, bank.progressBar.max)
    refused("bank " .. grade .. " half full", function() order(9000040 + grade, "ActivityPiggyBankPack#" .. grade) return false end)
    for _ = 1, full / 200 do api.event("shopBuy", 10) end
    ask("ProtoID_ActivityOnClick", "actId", 1)
    expect("playing fills it", S.piggy.points == full and A:GetActivityRedById(9202) and bank.progressBar.value == full, S.piggy.points)
    local had, good, result = bag()
    good, result = hear("ProtoID_ActivityPiggyBankPackBuy", function() bank:OnBtnBuy() end)
    expect("bank " .. grade .. " pays", good and arrived(had, result.rewardList) and S.piggy.n == grade, S.piggy.n)
    refused("bank " .. grade .. " twice", function() order(9000040 + grade, "ActivityPiggyBankPack#" .. grade) return false end)
end
api.event("shopBuy", 10)
expect("three banks a week", S.piggy.n == 3 and S.piggy.points == 0, S.piggy.points)
refused("a fourth", function() order(9000043, "ActivityPiggyBankPack#4") return false end)
days(7)
api.event("shopBuy", 10)
expect("next week the first one fills again", S.piggy.n == 0 and S.piggy.points == 200, S.piggy.points)
days(-7)
close("WndPiggyBank")
local wins = S.piggy.points
api.battles[-77] = function() end
ask("ProtoID_BattleEnd", "fightType", -77, "isWin", true)
expect("a battle won fills it by 100", S.piggy.points == wins + 100, S.piggy.points)
ask("ProtoID_BattleEnd", "fightType", -77, "isWin", false)
expect("a battle lost does not", S.piggy.points == wins + 100, S.piggy.points)
api.battles[-77] = nil

---------------------------------------------------------------- Campaign Packs
S.chapter.curChapter = 45
local chapters = press(9203, "WndConditionGiftPack").ComTunrtable
expect("nine packs", #chapters.ConditionPackageList == 9 and A:GetActivityRedById(9203), #chapters.ConditionPackageList)
for i, one in ipairs({ unpack(chapters.ConditionPackageList) }) do
    local row = GComponent:New()
    local good, why = pcall(chapters.CellOfListReward, chapters, i, row)
    expect("row " .. i .. " is drawn with its price", good and row:GetChild("buyBtn"):GetChild("title").text == one.payId .. " Diamonds" and one.payId > 0, why or one.payId)
end
local free, had = hear("ProtoID_DrawConditionPackage", function() chapters:GetRewardClick() end)
expect("one tap takes the six free gifts", free and #had.rewardList == 6, had.rewardList and #had.rewardList)
expect("the red dot goes away", not A:GetActivityRedById(9203), "")
refused("the free gifts twice", function() return (ask("ProtoID_DrawConditionPackage", "activityId", 9203)) end)
for i = 1, 6 do
    local now, good, result = bag()
    good, result = hear("ProtoID_PushBuyConditionPackage", function() chapters:BuyPackage(nil, chapters.ConditionPackageList[i], 1, true) end)
    expect("pack " .. i .. " pays", good and arrived(now, result.giftRewards), "")
    refused("pack " .. i .. " twice", function() return (ask("ProtoID_ConditionPackageItemBuy", "activityId", 9203, "baseId", 920300 + i)) end)
end
refused("a chapter that was not reached", function() return (ask("ProtoID_ConditionPackageItemBuy", "activityId", 9203, "baseId", 920307)) end)
for _, wrong in ipairs(BROKEN) do
    refused("chapter pack " .. tostring(wrong), function() return (ask("ProtoID_ConditionPackageItemBuy", "activityId", 9203, "baseId", wrong)) end)
    refused("free gifts of " .. tostring(wrong), function() return (ask("ProtoID_DrawConditionPackage", "activityId", wrong)) end)
end
S.chapter.curChapter = 100
ask("ProtoID_ActivityOnClick", "actId", 1)
expect("new chapters light the red dot", A:GetActivityRedById(9203), "")
close("WndConditionGiftPack")
expect("card, bank and campaign packs are saved", reload(), "")

---------------------------------------------------------------- War Orders
S.tower = S.tower or { day = "", dayPass = {}, exDrawn = {} }
local function shown98() return ActivityModel.GetShowActivityListByActivityType(ActivityModel.ActivityType.WarOrder) end
local without = #shown98()
S.tower.openSky, S.tower.camp98 = true, 1100
ask("ProtoID_ActivityOnClick", "actId", 1)
expect("opening the Sky Tower lists its pass at once", #shown98() == without + 1, #shown98())
S.regTime = S.regTime - 30 * 86400 * 1000          -- Wish Summon opens on the 22nd day
S.passes = nil                                      -- everything above counted for the Activity Pass
expect("reload with the Sky Tower and Wish Summon open", reload(), "")
close("DrechargeMain")
main = open("DrechargeMain")
local at
for i, tab in ipairs(main.tbAllGiftTab) do if tab.pageType == DrechargeModel.PageType.warOrder then at = i end end
expect("the pack window has a page for passes", at ~= nil, at)
main:onClickGiftPage(at) frames(10)
local list = main.m_curItem
expect("all ten passes are listed", #list.warorderInfos == 10, #list.warorderInfos)
local names = {}
for i, info in ipairs({ unpack(list.warorderInfos) }) do
    names[info.name] = info
    list:JumtoWarorder(i) frames(5)
    local w = shown.WndWarOderMain
    local id, role = info.id, w.warOderInfo.roleActivity
    expect(info.name .. " opens with 30 levels", w.activityInfo.id == id and #w.showRewardList == 30 and role.lv >= 1, role.lv)
    local empty = 0
    for _, row in ipairs(w.showRewardList) do
        for _, key in ipairs({ "reward", "advReward", w.buyType == 1 and "advReward2" or nil }) do
            local gift = w.warOderInfo.activityGiftListMap[row[key]]
            if not gift or #BagModel.GetAwardListByGiftCfg(gift) == 0 then empty = empty + 1 end
        end
    end
    expect(info.name .. ": every level pays something", empty == 0, empty)
    refused(info.name .. ": a lane for the price of another", function() order(9000031, "ActivityWarOrder#" .. id .. "#1#1") return false end)
    local good, result = hear("ProtoID_GetActivityWarOrderAllGift", function() w:GetRewardClick(true) end)
    expect(info.name .. ": the first free level pays", good and #result.rewardList == role.lv, result.rewardList and #result.rewardList)
    refused(info.name .. ": the free level twice", function() return (ask("ProtoID_GetActivityWarOrderAllGift", "id", id, "stage", 1, "isCirculate", 0)) end)
    -- one more level from the window that sells them
    local level = role.lv
    UIWindManage.ShowWind("WndWarOderExp", { rewardInfoBefore = w.showRewardList[level], roleActivity = role, imgBgList = w.imgBgList })
    frames(3)
    shown.WndWarOderExp:OnBtnBuy() frames(4)
    expect(info.name .. ": a level is bought", w.warOderInfo.roleActivity.lv == level + 1 and not UIWindManage.IsShowWind("WndWarOderExp"), w.warOderInfo.roleActivity.lv)
    -- the lanes: the button of the first one, the window with all prizes for the second
    w:OnBuyClick() frames(4)
    expect(info.name .. ": the first lane is bought", w:ChkStageIsBuy(1) == true, "")
    if w.buyType == 1 then
        w:OnGoToBuyOder(w.Stage2List[1], true, nil, nil, 2) frames(3)
        local prizes = shown.WndWarOderBuy
        expect(info.name .. ": all prizes are shown", #prizes.allRewardList > 3 and prizes.btnBuy.title == "3000 Diamonds", prizes.btnBuy.title)
        prizes:OnBtnBuy() frames(4)
        expect(info.name .. ": the second lane is bought", w:ChkStage2IsBuy(1) == true and not UIWindManage.IsShowWind("WndWarOderBuy"), "")
    end
    local pays = w.warOderInfo.activityWarOrder
    refused(info.name .. ": the first lane twice", function() order(tonumber(pays.payid), "ActivityWarOrder#" .. id .. "#1#1") return false end)
    refused(info.name .. ": a lane that does not exist", function() order(tonumber(pays.payid), "ActivityWarOrder#" .. id .. "#1#3") return false end)
    local now = bag()
    good, result = hear("ProtoID_GetActivityWarOrderAllGift", function() w:GetRewardClick(true) end)
    local want = 1 + (level + 1) * (w.buyType + 1)
    expect(info.name .. ": one tap collects all lanes", good and #result.rewardList == want and arrived(now, result.rewardList), #(result.rewardList or {}))
    refused(info.name .. ": the prizes twice", function() return (ask("ProtoID_GetActivityWarOrderAllGift", "id", id, "stage", 1, "isCirculate", 0)) end)
    w:OnCloseClick() frames(2)
end
for _, wrong in ipairs(BROKEN) do
    refused("pass " .. tostring(wrong), function() return (ask("ProtoID_GetActivityWarOrderAllGift", "id", wrong, "stage", 1)) end)
    refused("a level of pass " .. tostring(wrong), function() return (ask("ProtoID_BuyWarOrderLevel", "id", wrong)) end)
    refused("the lists of pass " .. tostring(wrong), function() return (ask("ProtoID_RoleActivityWarOrderInfo", "activityId", wrong)) end)
end
-- playing raises them
local function exp(key) return S.passes[key] and S.passes[key].exp or 0 end
local was = exp("active")
api.event("shopBuy", 2)
expect("playing raises the Activity Pass", exp("active") == was + 20, exp("active") - was)
was = exp("recruit")
api.event("draw", 10)
expect("summons raise the Wish Pass", exp("recruit") == was + 50, exp("recruit") - was)
was = exp("camp1")
S.tower.camp1 = 0
S.instant = nil
expect("an instant tower win", (ask("ProtoID_QuickChallengeCampTower", "camp", 1, "floor", 2)), "")
expect("two floors raise the pass of that tower", exp("camp1") == was + 100, exp("camp1") - was)
expect("and it shows", DataMgr.Get(WarOderData):GetWarOrderActivity(9304).roleActivity.lv == math.floor(exp("camp1") / 100) + 1, "")
for _ = 1, 40 do ask("ProtoID_BuyWarOrderLevel", "id", 9301) end
expect("a pass ends at level 30", exp("active") == 2900, exp("active"))
refused("a level above 30", function() return (ask("ProtoID_BuyWarOrderLevel", "id", 9301)) end)
expect("the last prize is there", (ask("ProtoID_GetActivityWarOrderAllGift", "id", 9301, "stage", 1, "isCirculate", 0)) and S.passes.active.got.lane2 == 30, "")
-- the buttons next to what the passes are about
local tower = open("WndCampTower", { baseCamp = api.cfg("BaseCampType", 1), roleCampTowerInfo = DataMgr.Get(CampTowerData):GetRoleCampTowerInfo() })
for camp, name in ipairs({ "Bounty", "Empire", "City", "Awakener", "Reconstructor" }) do
    tower.nCampType = camp                          -- each faction has its own weekdays
    tower:CheckWarOder()
    expect("the " .. name .. " Tower has its button", tower.btnWarOder.visible and tower.btnWarOder.title == name .. " Tower Pass", tower.btnWarOder.title)
    tower:OnBtnWarOderClick({ sender = tower.btnWarOder }) frames(4)
    expect("which opens its pass", shown.WndWarOderMain and shown.WndWarOderMain.activityInfo.id == 9303 + camp, camp)
    close("WndWarOderMain")
end
close("WndCampTower")
expect("the passes are saved", reload(), "")
days(31)
local _, info = ask("ProtoID_RoleActivityWarOrderInfo", "activityId", 9301)
expect("a new month starts a new pass", info.roleActivity and info.roleActivity.lv == 1 and info.roleActivity.isBuy == 0 and info.roleActivity.strRewardList == "", "")
api.event("shopBuy", 1)
expect("from the beginning", S.passes.active.exp == 10 and not S.passes.active.lane1, S.passes.active.exp)
days(-31)
_, info = ask("ProtoID_RoleActivityWarOrderInfo", "activityId", 9301)
expect("the clock set back brings the old one not back", info.roleActivity.isBuy == 0 and S.passes.active.exp == 10, S.passes.active.exp)

---------------------------------------------------------------- Core Modules
local OPENINGS = { [37150] = 3, [37151] = 6, [37152] = 9, [37153] = 9, [37154] = 1, [37155] = 1, [37156] = 1, [37157] = 1, [37158] = 12 }
local KIND = { [37154] = 1, [37155] = 2, [37156] = 3, [37157] = 4 }
local shop = {}
local goods = ConfigMgr.Get(ConfigData.BaseShop)
for number = 408001, 408060 do
    local row = goods:GetById(number)
    if row and OPENINGS[row.itemID] then shop[row.itemID] = row.id end
end
S.nuclear, S.boxes = nil, nil
ask("ProtoID_GetTitanCoreInfo")
local function cores() local n, last = 0, nil for id, c in pairs(S.nuclear.cores) do n = n + 1 if not last or id > last.id then last = c end end return n, last end
local function clear() for id in pairs(S.nuclear.cores) do H.ProtoID_TitanCoreDestroy({ id = id }) end frames(2) end
for id = 37150, 37158 do
    expect("module " .. id .. " is sold with the Premium Packs", shop[id] and (hear("ProtoID_ShopBuy", function() HandlerShop.SendShopBuy({ shop[id] }, { 1 }) end))
        and S.items[id] == 1, S.items[id])
    clear()
    local nuclear = open("WndCarrierNuclear")
    local taps = 0
    while (S.items[id] or 0) > 0 and taps < 15 do
        local n = cores()
        expect("opening " .. taps + 1 .. " of " .. id .. " is counted", tonumber(nuclear.Btn_Box:GetChild("red").title) == OPENINGS[id] - taps, nuclear.Btn_Box:GetChild("red").title)
        nuclear:OnBoxClick() frames(3)
        local now, last = cores()
        taps = taps + 1
        if now ~= n + 1 or KIND[id] and last.type ~= KIND[id] then print("FAIL module " .. id .. " gave no core or the wrong one") end
        if now > 6 then clear() end
    end
    expect("module " .. id .. " opens " .. OPENINGS[id] .. " times", taps == OPENINGS[id] and (S.items[id] or 0) == 0, taps)
    refused("module " .. id .. " after the last opening", function() return (ask("ProtoID_UseRepeatGift", "id", 10000000 + id)) end)
    close("WndCarrierNuclear")
end
clear()
api.grant({ { a = 64001, b = 40 } })              -- the largest kind until nothing fits
local full = cores()
expect("cores without a place wait in the bag", full >= 2 and S.items[64001] == 40 - full, full)
api.grant({ { a = 37157, b = 1 } })
refused("a module with no place for its core", function() return (ask("ProtoID_UseRepeatGift", "id", 10037157)) end)
clear()
expect("a login puts the waiting ones on the board", reload() == false and (S.items[64001] or 0) < 40 - full, S.items[64001])
expect("cores and modules are saved", reload(), "")

---------------------------------------------------------------- the clock set back: seven modes
local MODES = { "arena", "tower", "instant", "march", "giant", "godgun", "digitalStorm", "miniGame" }
-- every mode is asked with the requests it knows; whatever counts for a day has to stay when the day does not get later
local SEVEN = { Arena = "arena", Tower = "tower", March = "march", Giant = "giant", GodGun = "godgun", DigitalStorm = "digitalStorm", MiniGame = "miniGame" }
local touch = {}
for file, key in pairs(SEVEN) do
    local module, hooks = require("Offline/" .. file), {}
    -- a second copy of the module on its own table of requests: the first one that creates or renews the day is the one to ask
    local own = setmetatable({ H = {}, battles = {}, onEnterGame = {}, onRequest = {}, onEvent = {}, grantByType = {}, ok = function() end, send = function() end }, { __index = api })
    module(own)
    touch[key] = function()
        for _, name in ipairs({ "Info", "List", "Data" }) do
            for request, fn in pairs(own.H) do
                if request:find(name) then pcall(fn, {}) end
            end
        end
        if key == "tower" then own.instantWins(21, 0) end
    end
end
local today = os.date("%Y%m%d")
for _, key in ipairs(MODES) do
    S[key == "instant" and "tower" or key] = nil
end
S.instant = nil
for _, fn in pairs(touch) do fn() end
api.instantWins(21, 3)
for _, key in ipairs(MODES) do expect(key .. " knows today", S[key] and S[key].day == today, S[key] and S[key].day) end
-- marks that only a new day takes away
S.arena.used, S.arena.points = 7, 7
S.tower.draws, S.tower.dayPass = 2, { [99] = 4 }
S.march.resets, S.march.refreshes = 1, 2
S.giant.playTimes, S.giant.buyDayTimes, S.godgun.playTimes, S.godgun.buyDayTimes = 0, 2, 0, 2
S.digitalStorm.playTimes, S.digitalStorm.buyDayTimes, S.miniGame.dayLotteryCnt, S.miniGame.buySweepCnt = 0, 2, 5, 5
local function marks()
    return table.concat({ S.arena.used, S.arena.points, S.tower.draws or 0, S.tower.dayPass[99] or 0, S.instant.used.s21 or 0, S.march.resets, S.march.refreshes,
        S.giant.playTimes, S.giant.buyDayTimes, S.godgun.playTimes, S.godgun.buyDayTimes, S.digitalStorm.playTimes, S.digitalStorm.buyDayTimes,
        S.miniGame.dayLotteryCnt, S.miniGame.buySweepCnt }, " ")
end
local function stamps() local all = {} for i, key in ipairs(MODES) do all[i] = S[key].day end return table.concat(all, " ") end
local MARKS, DAY = marks(), stamps()
for _, back in ipairs({ -1, -10, -400 }) do
    days(back)
    for _, fn in pairs(touch) do fn() end
    expect("the clock " .. back .. " days: no mode starts a new day", marks() == MARKS and stamps() == DAY, marks())
    days(-back)
end
for _, fn in pairs(touch) do fn() end
expect("back to today: still nothing", marks() == MARKS and stamps() == DAY, marks())
days(1)
for _, fn in pairs(touch) do fn() end
local fresh = marks()
expect("tomorrow all of them start again", S.arena.used == 0 and S.tower.dayPass[99] == nil and (S.instant.used.s21 or 0) == 0 and S.march.resets == 0
    and S.giant.buyDayTimes == 0 and S.godgun.buyDayTimes == 0 and S.digitalStorm.buyDayTimes == 0 and S.miniGame.dayLotteryCnt == 0, fresh)
days(-1)

---------------------------------------------------------------- what stays shut, and money
for _, name in ipairs({ "LostTreasure", "AlienBaby", "SearchTreasure", "Strike", "ContinueRecharge", "DailyRecharge", "DayRecharge", "StageGiftPackage", "MergeActivity" }) do
    local kind = ActivityModel.ActivityType[name]
    expect("no event " .. name .. " is running", kind and #ActivityModel.GetShowActivityListByActivityType(kind) == 0, kind)
end
for _, id in ipairs({ 125, 142, 147, 166, 176, 177 }) do
    expect("system " .. id .. " stays shut", RoleSystemOpenModel.CheckSystemOpenByType(id, false, false) == false, id)
end
for name in ("WndContinueRecharge WndDayRechargeIntegral WndDailyRecharge WndDailyPay WndMonthFundShop WndMergeActivityRank"):gmatch("%S+") do
    expect(name .. " stays shut", OfflineBlockedWindows[name] == true, "")
end
local passes = {}
for _, one in ipairs(shown98()) do passes[one.entryType] = true end
expect("no pass for the Hive Tower", passes[610] and not passes[611], "")
refused("a pass for the Hive Tower", function() order(9000211, "ActivityWarOrder#9311#1#1") return (ask("ProtoID_BuyWarOrderLevel", "id", 9311)) end)
expect("cashCalls == 0", cashCalls == 0, cashCalls)
