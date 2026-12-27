-- The event tabs of the city shop: every tab opens, every item can be bought, and what was bought can be used.
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150 end)
local shown = live()
local api = package.loaded["Offline/Server"].Api
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local data, S = DataMgr.Get(ShopData), api.save()
local TABS, isTab = { 409, 408, 401, 402, 403, 404, 405, 406, 407, 410 }, {}
for _, tab in ipairs(TABS) do isTab[tab] = true end

---------------------------------------------------------------- the window
local menu = data:GetShopMenuListByStyle(SHOP_STYLE.City)
local tail = {}
for i = math.max(#menu - #TABS + 1, 1), #menu do tail[#tail + 1] = menu[i] end
expect("the new tabs follow the game's own", table.concat(tail, " ") == table.concat(TABS, " "), table.concat(tail, " "))
step("city shop", function() UIWindManage.ShowWind("WndShopMain") frames(5) end)
local first = UIWindManage.GetWind("WndShopMain")
expect("the shop still opens on a tab of the game", first and not isTab[first.curShopType], first and first.curShopType)
UIWindManage.CloseWind("WndShopMain")
for _, tab in ipairs(TABS) do
    step("tab " .. tab, function() UIWindManage.ShowWind("WndShopMain", { type = tab, style = SHOP_STYLE.City }) frames(5) end)
    local w = UIWindManage.GetWind("WndShopMain")
    expect("tab " .. tab .. " opens with goods", w and w.curShopType == tab and #w.shopList > 0, w and w.curShopType .. ": " .. #w.shopList)
    UIWindManage.CloseWind("WndShopMain")
end

---------------------------------------------------------------- buying, the way the purchase window does it
local function owned()
    local n = 0
    for _ in pairs(S.heroes) do n = n + 1 end
    for _, kind in pairs({ "rune", "equip", "toy" }) do
        for _, g in pairs(S.gear and S.gear[kind] or {}) do n = n + (g.count or 1) end
    end
    for _, v in pairs(S.items) do n = n + v end
    for _, v in pairs(S.misc and S.misc.treasure or {}) do n = n + v end
    for _, v in pairs(S.behemoth and S.behemoth.own or {}) do n = n + 1 + v.count end
    return n
end
local bought, missing, stale, boxes, twice, seen = 0, {}, {}, {}, {}, {}
local items = ConfigMgr.Get(ConfigData.BaseItem)
for _, tab in ipairs(TABS) do
    for _, row in ipairs((api.eventShops or {})[tab] or {}) do
        local answer
        local listen = function(code, result) answer = code == 1 and result.rewardList end
        for id in pairs(S.heroes) do S.heroes[id] = nil end      -- room for the next one
        local before = owned()
        Event.AddListener("ProtoID_ShopBuy", listen)
        local good, err = pcall(ShopModel.ShopBuy, row.id, 1)
        frames(2)
        Event.RemoveListener("ProtoID_ShopBuy", listen)
        bought = bought + 1
        if not good or not answer or #answer ~= 1 or answer[1].a ~= row.itemID or owned() <= before then
            missing[#missing + 1] = row.itemID .. " " .. tostring(good and (answer and "nothing new" or "no answer") or err)
        end
        if data:GetShopLeftCntByShopId(row.id) ~= 99 then stale[#stale + 1] = row.itemID end
        if seen[row.itemID] then twice[#twice + 1] = row.itemID end
        seen[row.itemID] = true
        if items:GetById(row.itemID).type == ITEM_TYPE.Item_Use then boxes[#boxes + 1] = items:GetById(row.itemID) end
    end
end
expect("everything on sale arrives", bought > 390 and #missing == 0, #missing .. " of " .. bought .. ": " .. table.concat(missing, "; "):sub(1, 400))
expect("nothing sells out", bought > 0 and #stale == 0, table.concat(stale, " "))
expect("nothing is listed twice", bought > 0 and #twice == 0, table.concat(twice, " "))

---------------------------------------------------------------- boxes and choice cards give something
local empty = {}
for _, c in ipairs(boxes) do
    if (S.items[c.id] or 0) > 0 then      -- some open by themselves
        local answer
        local listen = function(code, result) answer = code == 1 and result.rewardList or {} end
        Event.AddListener("ProtoID_UseItemGift", listen)
        Event.AddListener("ProtoID_UseRepeatGift", listen)
        for id in pairs(S.heroes) do S.heroes[id] = nil end
        if c.effectType1 == 7 then
            HandlerBag.SendUseRepeatGift(10000000 + c.id)
        else
            local list = c.effectType1 == 2 and BagModel.GetAwardListByGiftId(c.effectValue1, 1) or {}
            HandlerBag.SendUseGift(10000000 + c.id, 1, { list[1] and list[1].raw.id }, { 1 })
        end
        frames(2)
        Event.RemoveListener("ProtoID_UseItemGift", listen)
        Event.RemoveListener("ProtoID_UseRepeatGift", listen)
        if not answer or #answer == 0 then empty[#empty + 1] = c.id end
    end
end
expect("every box gives something", #boxes > 50 and #empty == 0, #boxes .. " boxes, empty: " .. table.concat(empty, " "))

---------------------------------------------------------------- limits and the save
for id in pairs(S.heroes) do S.heroes[id] = nil end
api.grant({ { a = 160001, b = 1 } })
local base = S.heroes[next(S.heroes)]
for i = 1, HeroModel.MaxHaveNum() do S.heroes[900000 + i] = base end
local refused
local listen = function(code) refused = code ~= 1 end
Event.AddListener("ProtoID_ShopBuy", listen)
HandlerShop.SendShopBuy({ 401001 }, { 1 })
frames(2)
Event.RemoveListener("ProtoID_ShopBuy", listen)
expect("a hero that would not fit is refused", refused == true, refused)
for id in pairs(S.heroes) do S.heroes[id] = nil end
local kept = {}
for shopType in pairs(S.shop or {}) do if isTab[shopType] then kept[#kept + 1] = shopType end end
expect("the save holds none of the new shops", #kept == 0, table.concat(kept, " "))

---------------------------------------------------------------- avatars and vehicle parts
local skins, dressed, bare = ConfigMgr.Get(ConfigData.BaseSkin), 0, {}
for i = 1, skins:GetCount() do
    local row = skins:GetByIndex(i)
    if row and row.skinLv <= 1 and seen[row.upLvItemId] and not S.profile.skins["s" .. row.skinId] then
        S.items[row.upLvItemId] = math.max(S.items[row.upLvItemId] or 0, row.upLvItemCnt)
        local good
        local hear = function(code) good = code == 1 end
        Event.AddListener("ProtoID_ActiveHeadSkin", hear)
        HandlerServer.SendClientCall(netEventIDs.ProtoID_ActiveHeadSkin, "id", row.id)
        frames(1)
        Event.RemoveListener("ProtoID_ActiveHeadSkin", hear)
        dressed = dressed + 1
        if not good then bare[#bare + 1] = row.id end
    end
end
expect("every avatar, frame and title can be put on", dressed > 60 and #bare == 0, dressed .. ", refused: " .. table.concat(bare, " "))
-- what vehicles and awakening are paid with is a currency or on sale here
local unpaid = {}
local function payable(name, row, ids)
    for id in tostring(ids):gmatch("%d+") do
        id = tonumber(id)
        if id > 0 and not api.isCurrency(id) and not seen[id] then unpaid[#unpaid + 1] = name .. " " .. row.id .. ":" .. id end
    end
end
for _, name in ipairs({ "BaseCarrierSkin", "BaseCarrierParts" }) do
    local t = ConfigMgr.Get(ConfigData[name])
    for i = 1, t:GetCount() do local row = t:GetByIndex(i) if row then payable(name, row, row.costId) end end
end
for _, id in ipairs({ 317, 328 }) do if not seen[id] then unpaid[#unpaid + 1] = "awaken stone " .. id end end
expect("vehicles and awakening can be paid", #unpaid == 0, table.concat(unpaid, " "))
local forMoney, parts, skinOf = {}, ConfigMgr.Get(ConfigData.BaseCarrierParts), {}
local vehicles = ConfigMgr.Get(ConfigData.BaseCarrierSkin)
for i = 1, vehicles:GetCount() do local v = vehicles:GetByIndex(i) if v and v.partsId > 0 then skinOf[v.partsId] = v.id end end
for i = 1, parts:GetCount() do
    local row = parts:GetByIndex(i)
    if row and tostring(row.payType):find("1") then forMoney[#forMoney + 1] = row.id end
end
expect("no vehicle part costs real money", #forMoney == 0, table.concat(forMoney, " "))
S.carrier = S.carrier or {}
for part = 1, 3 do
    local skin = skinOf[part]
    step("vehicle " .. tostring(skin), function()
        HandlerServer.SendClientCall(netEventIDs.ProtoID_BuyCarrierSkin, "skinId", skin) frames(3)
        UIWindManage.ShowWind("WndCarrierSkinLiftingStage", { SkinId = skin, skinId = skin }) frames(5)
        local w = shown.WndCarrierSkinLiftingStage
        w.SkinId = skin
        w.PartsCfg = parts:GetById(part)
        w:OnBtnConfirmClick({ sender = { iTag = w.PayType.Pay } })
        frames(5)
    end)
    local mine = DataMgr.Get(CarrierData) and api.save().carrier.skins and api.save().carrier.skins[skin]
    expect("vehicle part " .. part .. " can be bought", mine and mine.partId == part, mine and mine.partId)
end
report("event_shop")
