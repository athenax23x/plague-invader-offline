-- Things the game sold for real money, now for diamonds: Super Perks, Subscribe Perks, Monthly Cards and V levels.
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150 end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local api = Server.Api
local welfare, role = DataMgr.Get(WelfareData), DataMgr.Get(RoleData)
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local function open(name, data)
    UIWindManage.ShowWind(name, data or {})
    frames(5)
    return shown[name]
end
local function close(name) UIWindManage.CloseWind(name) frames(3) end
-- the answer to one request: worked or not, and what came with it
local function answer(protocol, ask)
    local code, result
    local function listen(c, r) code, result = c, r end
    Event.AddListener(protocol, listen)
    local good, err = pcall(ask)
    frames(3)
    Event.RemoveListener(protocol, listen)
    if not good then print("FAIL " .. protocol .. " " .. tostring(err)) end
    return code == 1, result or {}, code
end
local function count(list, id)
    local n = 0
    for _, r in ipairs(list or {}) do if r.a == id then n = n + r.b end end
    return n
end
local function reload()
    frames(40)
    Server.Init()
    HandlerServer.SendClientCall(netEventIDs.ProtoID_EnterGame, "os", 2)
    frames(20)
end
-- the store of the phone must never be asked for money
local cash = 0
function HandlerRecharge:OnRecharge() cash = cash + 1 end

---------------------------------------------------------------- the page with both kinds of perks
for _, id in ipairs({ 76, 135, 139, 174 }) do
    expect("system " .. id .. " is open", RoleSystemOpenModel.CheckSystemOpenByType(id, false, false), id)
end
local packs = DataMgr.Get(DrechargeData)
expect("the main screen shows the pack button", next(packs:GetDrechargeInfo()) ~= nil, "")
api.locked[7600], api.locked[13500] = true, true
expect("but not before the perks are unlocked", next(packs:GetDrechargeInfo()) == nil, "")
api.locked[7600], api.locked[13500] = nil, nil
step("shortcut to the perks", function() HandlerJumpTo:JumpFunction("Main#DrechargeMain#60") frames(10) end)
expect("the shortcut opens the pack window", shown.DrechargeMain ~= nil, "")
local main = shown.DrechargeMain or open("DrechargeMain")
local page = main.m_curItem
expect("with the perk page", type(page) == "table" and #page.tbAllGiftTab == 2, type(page) == "table" and #page.tbAllGiftTab)
page:onClickGiftLab(WelfareModel.Type.Subscribe)
frames(3)
local PERKS = { 2, 3, 5, 6, 7, 8, 10, 11 }
local perkList = page.m_curItem.mapSubscribe
expect("eight perks are listed", perkList:Size() == 8, perkList:Size())
local function row(id)
    local item = SubscribeItem:New()
    item:InitInfo(perkList:Find(id))
    return item
end
for _, id in ipairs(PERKS) do
    local info = perkList:Find(id)
    local item = row(id)
    expect("perk " .. id .. " shows a diamond price", info and info.payType == 1 and info.payId >= 500 and info.payId <= 3000
        and tostring(item.btnGet.title):find(tostring(info.payId), 1, true) ~= nil, item.btnGet.title)
    expect("perk " .. id .. " has name, texts and picture", info.name ~= "" and info.title ~= "" and info.des ~= ""
        and tostring(info.icon):find("^tex://") ~= nil, info.name .. " " .. tostring(info.icon))
    expect("perk " .. id .. " is not owned yet", WelfareModel.GetSubscribeState(info) == 0 and not welfare:HaveRolePrivilege(id), "")
end
expect("no double welfare, no ad perk yet", not welfare:IsDoubleWelfare() and not AdvertisementModel.CheckIsHavePrivilege(), "")

---------------------------------------------------------------- measuring what the perks change
local ITEM, SEVEN = 55041, 7
-- every gift row pays the same while this runs, so that rewards can be compared
local plainRewards = api.giftRewards
local function fixedGifts(fn)
    api.giftRewards = function() return { { a = ITEM, b = SEVEN } } end
    local good, a, b, c = pcall(fn)
    api.giftRewards = plainRewards
    if not good then print("FAIL " .. tostring(a)) end
    return a, b, c
end
-- one request: how many of the item the answer names, and how many arrived
local function pays(protocol, ...)
    local args, n, before = { ... }, select("#", ...), BagModel.GetHaveNum(ITEM)
    return fixedGifts(function()
        local good, result = answer(protocol, function()
            HandlerServer.SendClientCall(netEventIDs[protocol], unpack(args, 1, n))
        end)
        return good and count(result.rewardList, ITEM) or -1, BagModel.GetHaveNum(ITEM) - before, result
    end)
end
local function cityEvent()
    api.save().city.nodes = {}
    local node = api.addCityEvent(100201, 2)
    return pays("ProtoID_BranchFinish", "nodeId", node.id, "eventId", 100201, "isWin", 1, "resultParam", 1)
end
local function slotMachine()
    api.save().city.nodes = {}
    local id
    local rows = ConfigMgr.Get(ConfigData.BaseBranchEvent)
    for i = 1, rows:GetCount() do
        local r = rows:GetByIndex(i)
        local e = r and ConfigMgr.Get(ConfigData.BaseEvent):GetById(r.eventId)
        if e and e.type == EventSystemModel.Type.Luck777 then id = r.id break end
    end
    local node, got = api.addCityEvent(id, 2), {}
    local grant = api.grant
    api.grant = function(list) for _, r in ipairs(list) do got[r.a] = (got[r.a] or 0) + r.b end return grant(list) end
    local good, result = answer("ProtoID_BranchFinish", function()
        HandlerServer.SendClientCall(netEventIDs.ProtoID_BranchFinish, "nodeId", node.id, "eventId", id, "isWin", 1)
    end)
    api.grant = grant
    local named = {}
    for _, key in ipairs({ "luckSevenList", "rewardList", "deductionRewardList" }) do
        for _, r in ipairs(result[key] or {}) do named[r.a] = (named[r.a] or 0) + r.b end
    end
    local same = good
    for k, v in pairs(got) do same = same and named[k] == v end
    return same, #(result.luckSevenList or {}), #(result.deductionRewardList or {})
end
local function mapEvent()
    HandlerServer.SendClientCall(netEventIDs.ProtoID_RoleSceneEventInfo)
    frames(3)
    return pays("ProtoID_FinishRoleSceneEvent", "id", api.save().mapEvent.list[1].id)
end
local function gold(protocol, hours)
    api.save().hangBegin = os.time() - (hours or 0) * 3600
    local _, result = answer(protocol, function() HandlerServer.SendClientCall(netEventIDs[protocol]) end)
    return count(result.rewardList, MONEY_TYPE.Gold)
end
local function buyPerk(id)
    return answer("ProtoID_GetActivityPrivilegeGift", function() HandlerWelfare.SendPrivilegeGift(id) end)
end

local afk, fast = gold("ProtoID_ChapterReward", 10), gold("ProtoID_ChapterQuickly")
expect("AFK pays before the perk", afk > 0 and fast > 0, afk .. " " .. fast)
local said, got = cityEvent()
expect("a city event pays once without the perk", said == SEVEN and got == SEVEN, said .. " " .. got)
said, got = mapEvent()
expect("a map event pays once without the perk", said == SEVEN and got == SEVEN, said .. " " .. got)
-- goes on to the next main task that only asks for a stage, which is reached; returns how many come before it
local function mainTask(after)
    local tasks, id, place = ConfigMgr.Get(ConfigData.BaseMainTask), 1, 0
    while id > 0 do
        local r = tasks:GetById(id)
        local c = ConfigMgr.Get(ConfigData.BaseCondition):GetById(r.condition)
        if place > after and c.type == 2 and c.param1 < 100000 then
            api.save().tasks.mainId = id
            return place
        end
        id, place = r.nextTask or 0, place + 1
    end
end
local done = mainTask(3)
said, got = pays("ProtoID_GetMainTaskReward")
expect("a main task pays once without the perk", said == SEVEN and got == SEVEN, said .. " " .. got)
done = mainTask(done)

---------------------------------------------------------------- buying perks
for _, id in ipairs({ 0, 1, 4, 9, 99, -2 }) do
    expect("no perk " .. id .. " can be bought", not buyPerk(id), "")
end
expect("nor one without a number", not answer("ProtoID_GetActivityPrivilegeGift", function()
    HandlerServer.SendClientCall(netEventIDs.ProtoID_GetActivityPrivilegeGift, "id", "x") end), "")
expect("nothing was saved for those", next(api.save().perks or {}) == nil, "")

HandlerServer.SendClientCall(netEventIDs.ProtoID_GetMailList)
frames(3)
local mails = #(api.save().mail or {})
for _, id in ipairs({ 2, 3, 5, 6, 8, 10, 11 }) do
    local item = row(id)
    local good = answer("ProtoID_GetActivityPrivilegeGift", function() fixedGifts(function() item:OnGetClick() frames(3) end) end)
    expect("perk " .. id .. " is bought with its button", good, "")
    item = row(id)
    expect("perk " .. id .. " shows as owned", item.Ctrl_State.selectedIndex == 1 and welfare:HaveRolePrivilege(id), item.Ctrl_State.selectedIndex)
    expect("perk " .. id .. " is not sold twice", not buyPerk(id), "")
end
local mecha = open("WndCarrierSkinPrivileges")
expect("the vehicle perk has a diamond price in its window", tostring(mecha.comBg:GetChild("btnSure").title):find("3000 Diamonds") ~= nil
    and mecha.comBg:GetController("Ctrl_Button").selectedIndex == 1, mecha.comBg:GetChild("btnSure").title)
expect("the vehicle perk is bought there", answer("ProtoID_GetActivityPrivilegeGift", function() mecha:OnPayClick() end), "")
expect("and is owned", api.hasPerk(7) and mecha.comBg:GetController("Ctrl_Button").selectedIndex == 0
    and mecha.Text_Time.text == "Permanent", mecha.Text_Time.text)
mecha:OnPayClick()
frames(3)
expect("the vehicle perk is not sold twice", not buyPerk(7), "")
close("WndCarrierSkinPrivileges")
perkList = welfare:GetActivityPrivilegeList()

---------------------------------------------------------------- what the perks change
expect("event perk: the game sees double welfare", welfare:IsDoubleWelfare(), "")
expect("ad perk: the game sees it", AdvertisementModel.CheckIsHavePrivilege(), "")
said, got = cityEvent()
expect("event perk: a city event pays twice", said == 2 * SEVEN and got == 2 * SEVEN, said .. " " .. got)
said, got = mapEvent()
expect("event perk: a map event pays twice", said == 2 * SEVEN and got == 2 * SEVEN, said .. " " .. got)
for _ = 1, 5 do
    local same, reels, extra = slotMachine()
    expect("event perk: 777 shows what it pays, reels untouched", same and reels >= 1 and extra == reels, reels .. " " .. extra)
end
local afk2, fast2 = gold("ProtoID_ChapterReward", 10), gold("ProtoID_ChapterQuickly")
expect("AFK perk: AFK rewards double", afk2 == 2 * afk, afk .. " -> " .. afk2)
expect("AFK perk: fast rewards double", fast2 == 2 * fast, fast .. " -> " .. fast2)
said, got = pays("ProtoID_GetMainTaskReward")
expect("main stage perk: a main task pays twice", said == 2 * SEVEN and got == 2 * SEVEN, said .. " " .. got)
local list = api.save().mail
expect("main stage perk: finished tasks come by mail", #list == mails + 1 and count(list[1].gift, ITEM) == done * SEVEN,
    #list - mails .. " " .. count(list[1].gift, ITEM))
-- a perk that runs out: both checks of the game had it the wrong way round
for text, seconds in pairs({ running = 3600, ended = -3600 }) do
    api.save().perks.p10, api.save().perks.p2 = os.time() + seconds, os.time() + seconds
    api.H.ProtoID_ActivityPrivilegeList()
    frames(3)
    local want = seconds > 0
    expect(text .. " ad perk", AdvertisementModel.CheckIsHavePrivilege() == want and api.hasPerk(10) == want, "")
    expect(text .. " event perk", welfare:IsDoubleWelfare() == want and api.hasPerk(2) == want, "")
end
api.save().perks.p10, api.save().perks.p2 = 0, 0
api.H.ProtoID_ActivityPrivilegeList()
frames(3)

---------------------------------------------------------------- Subscribe Perks
page:onClickGiftLab(WelfareModel.Type.SubscribePri)
frames(3)
local sub = page.m_curItem
expect("prices of both subscriptions", sub.BtnSeven:GetChild("textPrice").text == "1000 Diamonds"
    and sub.BtnMonth:GetChild("textPrice").text == "3000 Diamonds", sub.BtnSeven:GetChild("textPrice").text)
expect("not subscribed yet", not WelfareModel.CheckSubPriActived() and not api.subscribed(), "")
-- units of the player in a fight, without playing it
local UNIT = require("Battle/DefineEnum").EUnitType
local function units(kind)
    local zone = ChapterModel.GetCheckPointByCAndF(3, 3).formationId
    local deliver, found = MinaClientLua.OnNetPacket, {}
    frames(3)
    MinaClientLua.OnNetPacket = function(_, id, _, result)
        if id == netEventIDs.ProtoID_GoToBattle then
            for _, u in ipairs(result.battleHeros) do
                if u.side == 1 and u.objType ~= UNIT.Behemoth and u.attrInfo and u.attrInfo.maxHp then found[#found + 1] = { u.attrInfo.atk, u.attrInfo.def, u.attrInfo.maxHp, u.attrInfo.hp,
                    vehicle = u.objType == UNIT.Carrier } end
            end
        end
    end
    api.startBattle(kind, zone, 100)
    frames(1)
    MinaClientLua.OnNetPacket = deliver
    return found
end
local HEROES_ONLY = { [BattleType.HeroMemory] = true, [BattleType.EHeroBattle] = true }
local MODES = { [BattleType.HeroMemory] = 1.1, [BattleType.EHeroBattle] = 1.1, [BattleType.EMainTower] = 1.1,
    [BattleType.ECampTower] = 1.1, [BattleType.EBoss] = 1, [BattleType.EExpedition] = 1 }
local plain = {}
for kind in pairs(MODES) do plain[kind] = units(kind) end
local function subscribe(days, press)
    local before = math.max(api.save().subscribe and api.save().subscribe.untilTime or 0, os.time())
    press()
    frames(3)
    expect("the game asks before it buys", shown.ComBuyConfirm ~= nil and shown.ComBuyConfirm.data.day == days, "")
    shown.ComBuyConfirm:OnSureClick()
    frames(3)
    local gained = (api.save().subscribe and api.save().subscribe.untilTime or 0) - before
    expect(days .. " days of Subscribe Perks", math.abs(gained - days * 86400) <= 10 and WelfareModel.CheckSubPriActived(), gained / 86400)
    expect("no waiting sign is left", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
end
subscribe(7, function() sub:OnBtnBuyClick(WelfareModel.SubPriType.Week) end)
subscribe(30, function() sub:OnBtnBuyClick(WelfareModel.SubPriType.Month) end)
local active = {}
for _, part in ipairs(api.buffParts()) do active[part.baseBuffId] = true end
for _, id in ipairs({ 80111, 80114, 80115, 80116, 80117 }) do expect("buff " .. id .. " is active", active[id], "") end
for kind, times in pairs(MODES) do
    local now, good, seenUnits, vehicles = units(kind), true, 0, 0
    for i, stats in ipairs(now) do
        local more = stats.vehicle and HEROES_ONLY[kind] and 1 or times
        -- the faction bonus of the line-up is counted after this one, each rounded down: a point or two apart
        for k, v in ipairs(stats) do
            local off = math.abs(v - math.floor(plain[kind][i][k] * more))
            if off > 2 then print("info " .. kind .. " unit " .. i .. " stat " .. k .. " off by " .. off) end
            good = good and off <= 2
        end
        seenUnits, vehicles = seenUnits + 1, vehicles + (stats.vehicle and 1 or 0)
    end
    expect("fight " .. kind .. ": stats x" .. times, good and seenUnits > 1 and vehicles == 1 and #now == #plain[kind], seenUnits)
end
local function expeditionBuffs()
    api.save().expedition.run = nil
    local deliver = MinaClientLua.OnNetPacket
    MinaClientLua.OnNetPacket = function() end
    api.H.ProtoID_ExpeditionBattleBegin({ group = 1 })
    frames(1)
    MinaClientLua.OnNetPacket = deliver
    local n = #api.save().expedition.run.buffs
    api.save().expedition.run = nil
    return n
end
expect("an expedition starts with one buff", expeditionBuffs() == 1, "")
local until0 = api.save().subscribe.untilTime
api.save().subscribe.untilTime = os.time() - 5
HandlerWelfare.SendGetSubscribePriInfo()
frames(5)
active = {}
for _, part in ipairs(api.buffParts()) do active[part.baseBuffId] = true end
expect("the buffs end with the subscription", not active[80111] and not WelfareModel.CheckSubPriActived(), "")
expect("then an expedition starts with none", expeditionBuffs() == 0, "")
api.save().subscribe.untilTime = until0
HandlerWelfare.SendGetSubscribePriInfo()
frames(5)
close("DrechargeMain")

---------------------------------------------------------------- Monthly Cards
step("shortcut to the cards", function() HandlerJumpTo:JumpFunction("Main#WndWelfareMain#" .. WelfareModel.Type.MonthCard) frames(10) end)
expect("the shortcut opens the welfare window", shown.WndWelfareMain ~= nil, "")
local cards = ComMonthCard:New()
cards:OnShown()
local mine = welfare:GetMonthCardRoleData()
local function claimCard(id) return answer("ProtoID_GetMonthFundGift", function() HandlerWelfare.SendGetMonthFundGift(id) end) end
expect("both cards show a price", cards.month1:GetChild("btnBuy").title == "1000 Diamonds"
    and cards.month2:GetChild("btnBuy").title == "3000 Diamonds", cards.month1:GetChild("btnBuy").title)
expect("no card is running, no red dot", mine[1].state == 1 and mine[2].state == 1 and not WelfareModel.GetMonthCardRed(), mine[1].state)
expect("no daily reward without a card", not claimCard(1) and not claimCard(2), "")
expect("no double reward without a card", not answer("ProtoID_ActiveMonthFund", function() HandlerWelfare.SendActiveMonthFund(3) end), "")
for id, want in ipairs({ 50011, 55041 }) do
    cards:OnActiveClick({ sender = cards["month" .. id]:GetChild("btnBuy") })
    frames(5)
    mine = welfare:GetMonthCardRoleData()
    expect("card " .. id .. " is bought for 30 days", mine[id].state == 3 and mine[id].lastCount == 29, mine[id].state .. " " .. mine[id].lastCount)
    local good, result = claimCard(id)
    expect("card " .. id .. " pays today", good and count(result.rewardList, want) > 0, count(result.rewardList, want))
    expect("card " .. id .. " pays once a day", not claimCard(id) and welfare:GetMonthCardRoleData()[id].state == 4, "")
end
expect("double rewards are switched on", answer("ProtoID_ActiveMonthFund", function() cards:OnGotoRechargeClick() end)
    and welfare:GetMonthCardRoleData()[3].state == 3, "")
expect("but not twice", not answer("ProtoID_ActiveMonthFund", function() HandlerWelfare.SendActiveMonthFund(3) end), "")
api.save().monthCards.c2.day = "20000101"       -- the next day
local _, tomorrow = claimCard(2)
expect("the next day pays twice", count(tomorrow.rewardList, 55041) == 20, count(tomorrow.rewardList, 55041))
local ends = api.save().monthCards.c1.untilTime
cards:OnActiveClick({ sender = cards.month1:GetChild("btnBuy") })
frames(3)
expect("buying again adds 30 days", api.save().monthCards.c1.untilTime == ends + 30 * 86400, "")
expect("there is no card 4 to claim", not claimCard(4) and not claimCard(3), "")
cards:OnHide()
close("WndWelfareMain")

---------------------------------------------------------------- Monthly Card Shop
local store = open("WndShopMain", { type = SHOP_TYPE.MonthCarShop })
expect("the card shop has nine goods", store and store.curShopType == SHOP_TYPE.MonthCarShop and #store.shopList == 9, store and #store.shopList)
expect("and is unlocked by the card", store.MonthCarActivated == true, store.MonthCarActivated)
for i = 1, 9 do
    local good = answer("ProtoID_ShopBuy", function() HandlerShop.SendShopBuy({ 115000 + i }, { 1 }) end)
    expect("card shop: " .. 115000 + i .. " is bought", good, "")
end
close("WndShopMain")

---------------------------------------------------------------- V levels, their gifts and the AFK time
local function hangHours() local h = role and DataMgr.Get(RoleChapterData)._roleHangInfo return (h.hangEndTime - h.hangBeginTime) / 3600 end
local function gift(level) return answer("ProtoID_GetVipGift", function() HandlerVip.SendGetVipGift(level) end) end
local function buyLevel(level)
    HandlerServer.SendClientCall(netEventIDs.ProtoID_GetOrderId, "payId", 0, "channelId", 0, "extendParam", "VipLevel#" .. level)
    frames(5)
end
local startLevel, startPoints = role:GetVipLv(), role:GetVipPoint()
expect("subscriptions and cards gave V EXP", startLevel == 12 and startPoints == 100000 + 1000 + 3000 + 1000 + 3000 + 1000, startPoints)
expect("V12 collects AFK for 30 hours", hangHours() == 30, hangHours())
expect("V13 gift is refused at V12", not gift(13), "")
for _, level in ipairs({ 12, 14, 21, 22 }) do buyLevel(level) end
expect("levels cannot be skipped or repeated", role:GetVipLv() == 12, role:GetVipLv())
-- the reward windows from above are still waiting for a tap; the level window comes after them
for _ = 1, 200 do
    if #HandlerMessage.MessageMgrData == 0 then break end
    HandlerMessage:ShowNextMessageImmediately()
    frames(1)
end
local vip, press = open("WndVipPrivileges"), nil
rawset(vip.comExpTip:GetChild("btnGain"), "onClick", { Set = function(_, fn) press = fn end })
vip:BindEvent()
press()
frames(3)
expect("the button asks first", shown.WndCommonTip ~= nil and shown.WndCommonTip.data.des:find("V13 for 91000 Diamonds", 1, true) ~= nil,
    shown.WndCommonTip and shown.WndCommonTip.data.des)
shown.WndCommonTip.data.sureFun()
frames(10)
expect("V13 is reached", role:GetVipLv() == 13 and role:GetVipPoint() == 200000, role:GetVipLv() .. " " .. role:GetVipPoint())
expect("the level window celebrates it", shown.WndVipLevelUp ~= nil, "")
UIWindManage.CloseWind("WndCommonTip")
if shown.WndVipLevelUp then shown.WndVipLevelUp:OnCloseClick() end
frames(10)
expect("and lets the next window through", shown.WndVipLevelUp == nil and #HandlerMessage.MessageMgrData == 0, #HandlerMessage.MessageMgrData)
UIWindManage.CloseWind("WndVipPrivileges")
expect("V13 collects AFK for 32 hours", hangHours() == 32, hangHours())
local part13
for _, p in ipairs(api.buffParts()) do part13 = part13 or p.baseBuffId == 70113 end
expect("V13 bonuses are active", part13, "")
for level = 14, 21 do
    buyLevel(level)
    UIWindManage.CloseWind("WndVipLevelUp")
end
expect("V21 is reached", role:GetVipLv() == 21 and role:GetVipPoint() == 2000000, role:GetVipLv())
expect("V21 collects AFK for 60 hours", hangHours() == 60, hangHours())
buyLevel(22)
expect("there is no V22", role:GetVipLv() == 21, role:GetVipLv())
local h60, h100 = gold("ProtoID_ChapterReward", 60), gold("ProtoID_ChapterReward", 100)
expect("60 hours of AFK are paid, not more", h60 > afk2 * 5 and h100 == h60, h60 .. " " .. h100)
for level = 1, 21 do
    local good, result = gift(level)
    expect("V" .. level .. " gift", good and #result.rewardList > 0, result.rewardList and #result.rewardList)
    expect("V" .. level .. " gift only once", not gift(level), "")
end
for _, level in ipairs({ 0, 22, 99 }) do expect("no V" .. level .. " gift", not gift(level), "") end

---------------------------------------------------------------- orders for things that do not exist
local before = #api.save().mail
for _, order in ipairs({ { 18, "" }, { 1, "Privilege" }, { 9000001, "ActivityMonthFund#2" }, { 9000001, "ActivityMonthFund#3" },
    { 2001, "ActivityDrechargePackage#5" }, { 0, "VipLevel" } }) do
    local good, _, code = answer("ProtoID_GetOrderId", function() HandlerRecharge:SendGetOrderId(order[1], 100, order[2]) end)
    expect("order " .. order[1] .. " '" .. order[2] .. "' is refused", not good and code == 0, code)
end
expect("the phone's store was never opened", cash == 0, cash)

---------------------------------------------------------------- after a restart
local perks, sub0 = api.copy(api.save().perks), api.save().subscribe.untilTime
welfare:Clear()
reload()
expect("it is really another copy of the save", api.save().perks ~= nil and api.save().perks ~= perks, "")
for _, id in ipairs(PERKS) do expect("perk " .. id .. " is still owned", api.hasPerk(id) and welfare:HaveRolePrivilege(id), "") end
expect("still subscribed", api.save().subscribe.untilTime == sub0 and WelfareModel.CheckSubPriActived(), "")
expect("cards still running and claimed", welfare:GetMonthCardRoleData()[1].state == 4 and welfare:GetMonthCardRoleData()[3].state == 3, "")
expect("still V21 with its gifts taken", role:GetVipLv() == 21 and #role:RoleExtendEntity():Raw().drawVipGiftList == 21, role:GetVipLv())
expect("still not sold twice", not buyPerk(2) and not gift(21), "")
-- a save from before all this
local S = api.save()
S.perks, S.subscribe, S.monthCards, S.vipLv, S.vipPoint = nil, nil, nil, nil, nil
api.markDirty()
welfare:Clear()
reload()
expect("an old save starts at V12 and owns nothing", api.vipLevel() == 12 and role:GetVipLv() == 12 and role:GetVipPoint() == 100000
    and not welfare:HaveRolePrivilege(2) and not WelfareModel.CheckSubPriActived() and welfare:GetMonthCardRoleData()[1].state == 1, role:GetVipLv())
expect("no window or handler broke", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
report("premium")
