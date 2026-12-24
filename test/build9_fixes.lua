-- What the owner reported after playing build 9: offers the shops already cover, Mecha Evolution, cells of the Titan Core,
-- missing pictures, and what was asked for: a hero raised to the maximum in one go, and the stage where all is open.
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 37, 10, 81 end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local api, S = Server.Api, Server.Data()
local H = api.H
local function check(what, good, value) print((good and "ok   " or "FAIL ") .. what .. (good and "" or " (" .. tostring(value) .. ")")) end
local function hear(name, fn)
    local got
    local function listen(code, result) if code == 1 then got = result end end
    Event.AddListener(name, listen) fn() frames(5) Event.RemoveListener(name, listen)
    return got
end

---------------------------------------------------------------- offers
local inShop = {}
for _, info in ipairs(api.allShops()) do
    for _, item in ipairs(info.shopItemList) do inShop[api.cfg("BaseShop", item.shopId).itemID] = true end
end
local function missing(gift)
    for _, r in ipairs(api.giftRewards(gift)) do if not api.isCurrency(r.a) and not inShop[r.a] then return r.a end end
end
local list = hear("ProtoID_DrechargePackage", H.ProtoID_DrechargePackage).activityDRechargePackageList
local here, bare = {}, {}
for _, pack in ipairs(list) do
    here[pack.id] = true
    if not missing(pack.reward) then bare[#bare + 1] = pack.id end
end
check("every pack has something the shops do not have", #list > 0 and #bare == 0, table.concat(bare, " "))
check("packs with goods of the shops are gone", not here[202] and not here[204] and not here[212] and not here[231] and not here[303] and not here[602], "")
check("packs with other goods stay", here[203] and here[241] and here[252] and here[502] and here[503], "")
check("a pack that is gone cannot be bought", hear("ProtoID_ReceiveDrechargeGift", function() H.ProtoID_GetDrechargePackageGift({ id = 202 }) end) == nil, "bought")
local activities = DataMgr.Get(ActivityData)
local function activity(id) return activities:GetActivityInfoByActivityId(id) end
local function there(id) local a = activity(id) return type(a) == "table" and next(a) ~= nil end
for id, name in pairs({ [9201] = "Super Weekly Card", [9303] = "Hero Battle Pass", [9309] = "Wish Pass" }) do check(name .. " is gone", not there(id), "") end
for id, name in pairs({ [9101] = "Valuable Fund", [9102] = "Supreme Fund", [9202] = "Piggy Bank", [9203] = "Campaign Packs", [9301] = "Activity Pass",
    [9302] = "Expedition Pass", [9304] = "Tower Pass", [9431] = "Weekly Missions" }) do check(name .. " stays", there(id), "") end
local steps = hear("ProtoID_GetConditionPackageInfo", function() H.ProtoID_GetConditionPackageInfo({ activityId = 9203 }) end).activityConditionPackageList
local good = #steps > 0
for _, step in ipairs(steps) do good = good and (missing(step.freeGift) or missing(step.payGift)) end
check("campaign packs only for other goods", good, #steps)
local offers = DataMgr.Get(FirstRechargeData)
check("top-up offers: only two are left", not offers:GetServerFirstRecharge(1001) and offers:GetServerFirstRecharge(10011)
    and not offers:GetServerFirstRecharge(10012) and offers:GetServerFirstRecharge(10013), "")
check("their button is still there", FirstRechargeModel.CheckShowTime(FirstRecharge_Type.OldFirstRecharge), "")
check("the later offers have none", not FirstRechargeModel.CheckShowTime(FirstRecharge_Type.NewFirstRecharge)
    and not FirstRechargeModel.CheckShowTime(FirstRecharge_Type.OldSecondRecharge), "")
step("top-up window", function() UIWindManage.ShowWind("WndFirstCharge", { baseId = FirstRecharge_Type.OldFirstRecharge }) frames(5) end)
local first = shown.WndFirstCharge
check("the window lists the two", first and #first.baseFirstRechargeGroups == 2, first and #first.baseFirstRechargeGroups)
UIWindManage.CloseWind("WndFirstCharge")
-- paid before the change: the other days can still be collected
S.firstOffers = { o1001 = { time = os.time(), got = { d1 = 1 } } }
H.ProtoID_RoleFirstRecharge() frames(3)
check("a paid offer stays until it is collected", offers:GetServerFirstRecharge(1001), "")
S.firstOffers.o1001.got = { d1 = 1, d2 = 1, d3 = 1 }
H.ProtoID_RoleFirstRecharge() frames(3)
check("and goes afterwards", not offers:GetServerFirstRecharge(1001), "")
S.passes = S.passes or {}
S.passes.campaign = { since = api.period("month"), exp = 0, lane1 = 1, got = {} }
H.ProtoID_ActivityInfoList() frames(3)
check("a paid pass runs on", there(9303), "")
S.passes.campaign = nil
H.ProtoID_ActivityInfoList() frames(3)
check("the buttons of the wish and behemoth packs lead to the shop", api.shopInstead("WndDirectPurchaseLocal", { page = 30 }) == 401
    and api.shopInstead("WndDirectPurchaseLocal", { page = 60 }) == 409, "")
check("those of the core packs to the packs", api.shopInstead("WndDirectPurchaseLocal", { page = 50 }) == nil, "")
check("Super Perks stay", #hear("ProtoID_ActivityPrivilegeList", H.ProtoID_ActivityPrivilegeList).activityPrivilegeList == 8, "")

---------------------------------------------------------------- pictures: 06 to 08 are in a folder of their own
local wrong = {}
for _, a in ipairs(hear("ProtoID_ActivityInfoList", H.ProtoID_ActivityInfoList).activities) do
    for _, field in ipairs({ "activityButton", "bannerPic1", "bannerPic2" }) do
        if tostring(a[field]):find("Activity1/anniu_icon_0[678]") then wrong[#wrong + 1] = a.id end
    end
end
check("event buttons point to pictures that exist", there(9431) and activity(9431).activityButton:find("Activity1_01/anniu_icon_07", 1, true) and #wrong == 0, table.concat(wrong, " "))

---------------------------------------------------------------- Mecha Evolution
local kind = MainIconModel.FunctionType.CarrierEvolution
local found = 0
for _, place in pairs(RoleSystemOpenModel.OpenType) do
    if type(place) == "number" then
        for tab = 0, 6 do
            local good, icons = pcall(ActivityModel.GetMainShowList, place, tab)
            local at, sorted = 0, true
            for i, icon in ipairs(good and icons or {}) do
                local sort = icon.base and icon.base.iconPosition or icon.activity.sort
                sorted, at = sorted and sort >= at, sort
                if icon.base and icon.base.type == kind then found = found + 1 end
            end
            if not good then check("icons of place " .. place .. "/" .. tab, false, icons) elseif not sorted then check("icons are in order", false, place) end
        end
    end
end
check("the main map has the icon of Mecha Evolution", found > 0, found)
local most = 0
for place = 0, 6 do
    for tab = 0, 6 do
        local seen = {}
        for _, icon in ipairs(MainIconModel.GetMainIconByArenaAndTab(place, tab, false)) do
            seen[icon.id] = (seen[icon.id] or 0) + 1
            most = math.max(most, seen[icon.id])
        end
    end
end
check("every icon is there once, also after places without icons", most == 1, most)

---------------------------------------------------------------- the main window turns to a page that is still being loaded
local main = require(uiTable.WndMainUI.script)
local function turn(current)
    local window = { curSelectIndex = MainIconModel.MenuType.City, curWind = current, GetIsMoveOutScreen = function() return true end }
    return pcall(main.MoveOutScreenCallBack, window, true)
end
local moved
check("the page before it does not know the call: nothing happens", (turn(setmetatable({}, { __index = function(_, key) error("field or property " .. key .. " does not exist") end }))))
check("a page that knows it is called", turn({ MoveOutScreenCallBack = function() moved = true end }) and moved, moved)
check("its own errors are not hidden", not turn({ MoveOutScreenCallBack = function() error("broken") end }))
require "UI/CarrierMain/ComCarrierMain"
local page = { BtnSkin = { visible = false } }
page = setmetatable(page, { __index = function(_, key) return ComCarrierMain[key] or Mock(key) end })
pcall(page.RefrreshInfo_MenuInfo, page)
check("the vehicle page has its button", page.BtnSkin.visible == true, page.BtnSkin.visible)

---------------------------------------------------------------- cells of the Titan Core
local core = DataMgr.Get(CarrierNuclearData)
HandlerCarrierNuclear.SendGetTitanCoreInfo() frames(5)
for _, case in ipairs({ { 0, SHOP_TYPE.CarrierNuclearBoard, "board" }, { 1, SHOP_TYPE.CarrierNuclearBag, "bag" } }) do
    local pos, kindOfShop, name = unpack(case)
    local before, bought = core:GetGridUnlockNum(pos), 0
    check(name .. " starts as the rules say", before == (pos == 0 and 54 or 12), before)
    while core:GetGridUnlockNum(pos) < 60 and bought < 60 do
        local row = core:GetUnlolcGridShopCfg(kindOfShop, CarrierNuclearModel:GetGridUnlockTime(pos))
        HandlerShop.SendShopBuy({ row.id }, { 1 }) frames(3)
        bought = bought + 1
    end
    check(name .. ": one cell for each purchase", bought == 60 - before, bought)
    check(name .. ": nothing is left to sell", api.buyCoreCell(pos == 1, 1, 100) ~= nil, "sold")
end

-- no bank has anything to offer: the client still gets its answer
local inShops, answer = api.inShops
local function listen(code) answer = code end
api.inShops = function() return true end
Event.AddListener("ProtoID_ActivityRolePiggyBankPack", listen)
H.ProtoID_ActivityRolePiggyBankPack() frames(3)
Event.RemoveListener("ProtoID_ActivityRolePiggyBankPack", listen)
api.inShops = inShops
check("an empty Piggy Bank answers with a refusal", answer and answer ~= 1, answer)

-- another save in the same run: its first cells are opened as well
local record = S.nuclear
S.nuclear = nil
api.buyCoreCell(false, 1, 100)
for _, pos in ipairs({ 0, 1 }) do for i, cell in ipairs(S.nuclear[pos] or {}) do cell.state = i <= 12 and 1 or 0 end end
local older = {}
for key, value in pairs(S.nuclear) do older[key] = value end
S.nuclear = older
HandlerCarrierNuclear.SendGetTitanCoreInfo() frames(5)
check("a second older save gets its cells too", core:GetGridUnlockNum(0) == 54 and core:GetGridUnlockNum(1) == 12, core:GetGridUnlockNum(0))
S.nuclear = record
HandlerCarrierNuclear.SendGetTitanCoreInfo() frames(5)

---------------------------------------------------------------- a hero raised to the maximum
local function hero(baseId)
    api.grant({ { a = api.cfg("BaseHero", baseId).itemId, b = 1 } })
    local new
    for _, h in pairs(S.heroes) do if h.baseId == baseId and (not new or h.id > new.id) then new = h end end
    frames(3)
    return new
end
-- the hero button, pressed until it goes away
local function maxHero(id)
    for _ = 1, 100 do
        local step = api.steppers.hero(id)
        if not step then break end
        step.go()
    end
end
local tried, bad = 0, {}
local heroes = ConfigMgr.Get(ConfigData.BaseHero)
local last
for i = 1, heroes:GetCount() do
    local base = heroes:GetByIndex(i)
    local item = base and base.itemId and base.itemId > 0 and api.cfg("BaseItem", base.itemId)
    local h = item and item.type == ITEM_TYPE.Hero and hero(base.id)
    if h then
        tried = tried + 1
        maxHero(h.id) frames(2)
        local entity = DataMgr.Get(HeroData):GetHeroEntityById(h.id)
        local top = api.cfg("BaseHeroStar", h.baseId * 100 + h.star)
        local fine = h.star == base.maxStar and h.lv >= top.maxLv and entity:Star() == h.star
        for sort, own in pairs(S.progress.potential[h.id] or {}) do fine = fine and own.level > 0 end
        if not fine then bad[#bad + 1] = base.id .. ":" .. h.star .. "/" .. base.maxStar .. ":" .. h.lv end
        if S.progress.potential[h.id] and next(S.progress.potential[h.id]) then last = h end
    end
end
check("every kind of hero reaches its top (" .. tried .. ")", tried > 20 and #bad == 0, table.concat(bad, " "))
check("no such hero: nothing happens", api.steppers.hero(987654321) == nil, "")
-- gear: worn pieces go up, free places are filled from the bag
local places, items = {}, ConfigMgr.Get(ConfigData.BaseItem)
for i = 1, items:GetCount() do
    local item = items:GetByIndex(i)
    local rune = item and item.type == ITEM_TYPE.Rune and api.cfg("BaseRune", item.effectValue1)
    if rune and rune.attrId > 0 and not places[rune.type] then
        places[rune.type] = true
        api.grant({ { a = item.id, b = 1 } })
    end
end
local before = S.gear and (function() local n = 0 for _, g in pairs(S.gear.rune) do n = n + (g.count or 1) end return n end)()
maxHero(last.id) frames(5)
local worn, sets, after = 0, 0, 0
for _, g in pairs(S.gear.rune) do
    after = after + (g.count or 1)
    if g.heroId == last.id then
        worn = worn + 1
        if g.setId > 0 and not api.cfg("BaseEquipmentSetStar", g.setId * 100 + g.setStar + 1) and g.star > 0 then sets = sets + 1 end
    end
end
check("gear from the bag is worn and at its top", worn == 4 and sets == 4, worn .. "/" .. sets)
check("no piece appears or is lost", before == after, tostring(before) .. "/" .. after)
local lv, star, power = last.lv, last.star, api.heroRecord(last).power
maxHero(last.id) frames(5)
check("a second time changes nothing", last.lv == lv and last.star == star and api.heroRecord(last).power == power, api.heroRecord(last).power)

-- the button in the hero window
local fresh = hero(last.baseId)
local entity = DataMgr.Get(HeroData):GetHeroEntityById(fresh.id)
local create, press = UIPackage.CreateObject
UIPackage.CreateObject = function(package, name, ...)
    local object = create(package, name, ...)
    if name == "BtnCommon" then object = Mock("max") rawset(object, "onClick", { Set = function(_, fn, owner) press = function() fn(owner) end end }) end
    return object
end
step("hero window", function() UIWindManage.ShowWind("WndHeroMain", { heroEntity = entity, heroEntityList = { entity }, showIndex = 1, showType = COM_HERO_TYPE.Hero }) frames(5) end)
UIPackage.CreateObject = create
local window = shown.WndHeroMain
step("level tab", function() window:OnListMenuClick(HREO_TAB.LevelUp) end)
check("the button is there", window and window.offlineMax and window.offlineMax.visible == true, window and window.offlineMax)
local tip, ask = UIModel.ShowCommonTip
UIModel.ShowCommonTip = function(data) ask = data end
if press then press() end
UIModel.ShowCommonTip = tip
check("it asks first", ask ~= nil and fresh.star < last.star, fresh.star)
local star = fresh.star
if ask then step("yes", function() ask.sureFun() frames(20) end) end
check("and raises the hero by one star", fresh.star == math.min(star + 1, last.star), fresh.star)
step("the rest", function() maxHero(fresh.id) frames(20) window:UpdateView(fresh.id) end)
check("to the top in the end", fresh.star == last.star and fresh.lv == last.lv, fresh.star .. "/" .. fresh.lv)
check("the window shows it", window.heroEntity:Star() == last.star, window.heroEntity:Star())
UIWindManage.CloseWind("WndHeroMain")

---------------------------------------------------------------- the purse after its window is gone
require "UI/CommonUI/ComMoneyMain"
local gone, calls = false, 0
local purse = setmetatable({}, { __index = function(_, key)
    if gone then error("field or property " .. key .. " does not exist") end
    if key == "UpdateMoneyList" then return function() calls = calls + 1 end end
end })
ComMoneyMain.OnShownRegisterEvent(purse)
WindEvent.Broadcast(HandlerBag.WND_EVENT_UPDATE_MONEY, { [2] = 1 })
check("a purse follows the money", calls == 1, calls)
gone = true
local quiet, why = pcall(WindEvent.Broadcast, HandlerBag.WND_EVENT_UPDATE_MONEY, { [2] = 1 })
check("a purse that is gone keeps still", quiet and calls == 1, why)
report("build9_fixes")
