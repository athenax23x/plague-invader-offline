-- Using items: every item with a "use" button in the bag gives what its text says.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 40, 1, 150
    S.items = {}
end)
local shown = live()
local api = package.loaded["Offline/Server"].Api
local bag = DataMgr.Get(BagData)
local bad = 0
local function expect(what, good, value)
    if not good then bad = bad + 1 end
    print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")")
end
local items = ConfigMgr.Get(ConfigData.BaseItem)

-- open the window of an item and press "use"; returns the rewards shown
local function use(id, count, choose)
    local rewards
    local plain = BagModel.OnShowReward
    BagModel.OnShowReward = function(_, list) rewards = list end
    api.grant({ { a = id, b = count } })
    frames(3)
    local entity
    for _, e in pairs(bag:MapBagEntity():MapTable()) do if e:ItemId() == id then entity = e end end
    if not entity then BagModel.OnShowReward = plain return nil, "not in the bag" end
    UIWindManage.ShowWind("WndBagPropDetail", { id = entity:Id(), itemId = id })
    frames(2)
    local wnd = shown.WndBagPropDetail
    if not wnd then BagModel.OnShowReward = plain return nil, "window did not open" end
    if choose then wnd.SelectItemTage = choose end
    wnd.ComSlider.data = { value = count }
    if BagModel.ChkBagItem_IsFragment(wnd.cfgItem.type, wnd.cfgItem.effectType1) then
        wnd.ComSlider.data.value = math.floor(count / wnd.cfgItem.synthesisCount)
    end
    wnd:OnSureClick()
    frames(5)
    BagModel.OnShowReward = plain
    if shown.WndBagPropDetail then UIWindManage.HideWind("WndBagPropDetail") end
    return rewards
end
local function total(rewards)
    local n = 0
    for _, r in ipairs(rewards or {}) do n = n + r:Num() end
    return n
end
local function clear() for id in pairs(api.save().items) do api.save().items[id] = nil end end

-- Item 732 exposes the probability button. Exercise the real item dialog and list renderer.
step("inspect a random skill book", function()
    api.grant({ { a = 732, b = 1 } })
    frames(3)
    UIWindManage.ShowWind("WndBagPropDetail", { id = 10000732, itemId = 732 })
    local detail = shown.WndBagPropDetail
    assert(detail.Ctrl_BtnPro.selectedIndex == 1)
    detail:OnProClick()
    local odds = shown.WndGiftProbability
    local rewards = BagModel.GetAwardListByGiftId(items:GetById(732).effectValue1, 1)
    local total = 0
    for _, reward in ipairs(rewards) do total = total + reward:Ratio() end
    assert(total > 0 and odds.totalProb == total and odds.listReward.numItems == #rewards)
    local row = odds.listReward:GetChildAt(0)
    local expected = string.format("%.2f%%", rewards[1]:Ratio() / total * 100)
    expect("first gift probability", row:GetChild("txtPro").text == expected, expected)
    UIWindManage.HideWind("WndGiftProbability")
    UIWindManage.HideWind("WndBagPropDetail")
end)

-- one example of each kind
local r, why = use(708, 3)
expect("random box: 3 candy boxes", r and #r == 1 and r[1]:BaseId() == 707 and total(r) >= 3 and total(r) <= 30, why or total(r))
expect("the boxes are gone", (api.save().items[708] or 0) == 0 and BagModel.GetHaveNum(708) == 0, BagModel.GetHaveNum(708))
expect("used-up items leave the bag", bag:MapBagEntity():Find(10000708) == nil, "")
expect("the candy is there", BagModel.GetHaveNum(707) == total(r), BagModel.GetHaveNum(707))
r, why = use(737, 1, 1114002)
expect("choice box: the chosen part", r and #r == 1 and r[1]:BaseId() == 1114002, why or r and #r)
r, why = use(738, 45)
expect("shards: 45 make 2 coins, 5 stay", r and total(r) == 2 and BagModel.GetHaveNum(738) == 5, why or BagModel.GetHaveNum(738))
local heroes = DataMgr.Get(HeroData):MapHaveHero():Size()
r, why = use(55001, 60)
expect("hero shards: 60 make 2 heroes", r and DataMgr.Get(HeroData):MapHaveHero():Size() == heroes + 2, why)
r, why = use(10004, 2)
local hour = 0
for _, e in ipairs(api.afkRewards(3600)) do if e.a == 2 then hour = e.b end end
expect("8 h of banknotes, twice", r and #r == 1 and r[1]:BaseId() == 2 and math.abs(total(r) - 16 * hour) <= 16 and hour > 0,
    why or total(r))
r, why = use(37161, 1)
expect("new year box", r and #r > 0, why)

-- a box with one reward per day
api.grant({ { a = 40101, b = 1 } })
frames(3)
r, why = use(40101, 1)
expect("daily box: today's reward", r and #r > 0, why)
expect("the box stays for tomorrow", BagModel.GetHaveNum(40101) == 2, BagModel.GetHaveNum(40101))
r = use(40102, 1)
api.save().boxes["b40102"].created = os.time() - 9 * 86400
api.pushBoxes()
frames(3)
UIWindManage.ShowWind("WndBagPropDetail", { id = 10040102, itemId = 40102 })
frames(2)
step("the rest of the week", function() shown.WndBagPropDetail:OnSureClick() frames(5) end)
expect("an empty daily box disappears", BagModel.GetHaveNum(40102) == 0, BagModel.GetHaveNum(40102))

-- gear packages open by themselves
clear()
local gear = 0
for _, g in pairs(api.save().gear.rune) do gear = gear + (g.count or 1) end
api.grant({ { a = 30030, b = 2 } })
local after = 0
for _, g in pairs(api.save().gear.rune) do after = after + (g.count or 1) end
expect("random gear becomes gear", after == gear + 2 and not api.save().items[30030], after - gear)

-- however many are opened or merged at once, every piece arrives
local function pieces(kind, all)
    local n = 0
    for _, g in pairs(api.save().gear[kind]) do if all or (g.setId or 0) > 0 then n = n + (g.count or 1) end end
    return n
end
clear()
local had = pieces("equip", true)
r, why = use(45001, 300 * items:GetById(45001).synthesisCount)
expect("300 watches from shards", r and total(r) == 300 and pieces("equip", true) == had + 300, why or pieces("equip", true) - had)
had = pieces("rune")
r, why = use(52166, 300, 1114001)
expect("300 boxes of rainbow gear", r and pieces("rune") == had + 300, why or pieces("rune") - had)
local below                                                     -- a plain piece whose next colour is a set piece
local colours = ConfigMgr.Get(ConfigData.BaseRune)
for i = 1, colours:GetCount() do
    local row = colours:GetByIndex(i)
    local next = row and colours:GetById(row.id + 1)
    if not below and next and next.attrId == 0 and row.attrId ~= 0 then below = row end
end
if below.materialId > 0 then api.save().items[below.materialId] = 1e6 end
api.save().gear.rune[5] = { id = 5, equipId = math.floor(below.id / 100), quality = below.id % 100, setId = 0, setStar = 0, star = 0,
    starExp = 0, heroId = 0, count = 300 * (below.equipCount + 1) }
had = pieces("rune")
api.H.ProtoID_RuneUpLv({ idListStr = "5", countListStr = "300" })
frames(5)
expect("300 merged at once", pieces("rune") == had + 300 and not api.save().gear.rune[5], pieces("rune") - had)

-- heroes above the limit: a box stays closed, a reward is paid all the same
local function heroCount() local n = 0 for _ in pairs(api.save().heroes) do n = n + 1 end return n end
local some = api.copy(select(2, next(api.save().heroes)))
for i = 1, HeroModel.MaxHaveNum() - 5 - heroCount() do
    api.save().heroes[900000 + i] = api.copy(some)
    api.save().heroes[900000 + i].id = 900000 + i
end
clear()
r = use(55001, 300)
expect("ten heroes and five places: the shards stay", not r and heroCount() == HeroModel.MaxHaveNum() - 5
    and api.save().items[55001] == 300, heroCount())
clear()
r = use(55001, 150)
expect("five heroes fill the places", r and heroCount() == HeroModel.MaxHaveNum(), heroCount())
local prize
for i = 1, items:GetCount() do
    local c = items:GetByIndex(i)
    if not prize and c and c.type == ITEM_TYPE.Hero and api.cfg("BaseHero", c.effectValue2) then prize = c.id end
end
api.grant({ { a = prize, b = 3 } })
expect("a prize of three heroes comes on top", heroCount() == HeroModel.MaxHaveNum() + 3, heroCount())

-- and every other item with a button, sent the way the window sends it
local tested, failed = 0, {}
for i = 1, items:GetCount() do
    local c = items:GetByIndex(i)
    local shard = c and BagModel.ChkBagItem_IsFragment(c.type, c.effectType1)
    if c and (c.type == ITEM_TYPE.Item_Use or shard) and c.autoUse ~= 1 and c.effectValue1 ~= 0 then
        tested = tested + 1
        clear()
        api.save().boxes = {}
        for id in pairs(api.save().heroes) do api.save().heroes[id] = nil end
        local answer
        local listen = function(code, result) answer = code == 1 and result.rewardList or {} end
        Event.AddListener("ProtoID_UseItemGift", listen)
        Event.AddListener("ProtoID_UseRepeatGift", listen)
        api.save().items[c.id] = shard and c.synthesisCount or 1
        if c.effectType1 == 7 then
            HandlerBag.SendUseRepeatGift(10000000 + c.id)
        else
            local list = c.effectType1 == 2 and BagModel.GetAwardListByGiftId(c.effectValue1, 1) or {}
            HandlerBag.SendUseGift(10000000 + c.id, shard and c.synthesisCount or 1, { list[1] and list[1].raw.id }, { 1 })
        end
        frames(2)
        Event.RemoveListener("ProtoID_UseItemGift", listen)
        Event.RemoveListener("ProtoID_UseRepeatGift", listen)
        if not answer or #answer == 0 then failed[#failed + 1] = c.id .. " type " .. c.effectType1 .. " gift " .. c.effectValue1 end
    end
end
expect("every usable item answers", tested > 700 and #failed == 0, #failed .. " of " .. tested)
for i = 1, math.min(#failed, 40) do print("     " .. failed[i]:sub(1, 200)) end
report("bag")
