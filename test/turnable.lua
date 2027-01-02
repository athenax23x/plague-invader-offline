-- Ordinary and Senior Turntable (systems 86 and 87): pool info, 1x/10x spin, refresh, luck bar wrap.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
live()
local Server = package.loaded["Offline/Server"]
local S = Server.Data()
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- 1. Both systems unlocked
check("system 86 not in PENDING", not Server.PENDING[8600], Server.PENDING[8600])
check("system 87 not in PENDING", not Server.PENDING[8700], Server.PENDING[8700])

local td = DataMgr.Get(TurnableData)
local function countIds(csv)
    local n = 0
    for _ in tostring(csv or ""):gmatch("%d+") do n = n + 1 end
    return n
end

-- 2. Ordinary and Senior pools load 12 valid slots each
for _, kind in ipairs({ 1, 2 }) do
    step("turntable info " .. kind, function() HandlerTurnable.SendGetTurnableInfo(kind) end)
    local pool = td:GetPrizePool(kind)
    check("pool " .. kind .. " has 12 slots", pool and countIds(pool.turntablePools) == 12, pool and pool.turntablePools)
end

-- 3. 1x spin and 10x spin on Ordinary wheel
local drawsBefore = (S.stats and S.stats.draw) or 0
step("ordinary spin 1x", function() HandlerTurnable.SendTurnable(1, 1) end)
local res1 = td:GetTurnableData()
check("1x spin returned 1 reward and updated normalIds",
    res1 and res1.rewards and #res1.rewards == 1 and countIds(res1.roleTurntable.normalIds) == 1,
    res1 and res1.rewards and #res1.rewards)

step("ordinary spin 10x", function() HandlerTurnable.SendTurnable(1, 2) end)
local res10 = td:GetTurnableData()
check("10x spin returned 10 rewards and updated normalIds",
    res10 and res10.rewards and #res10.rewards == 10 and countIds(res10.roleTurntable.normalIds) == 10,
    res10 and res10.rewards and #res10.rewards)
check("draw event counted 11 spins", ((S.stats and S.stats.draw) or 0) == drawsBefore + 11, S.stats and S.stats.draw)

-- 4. Refresh builds a new pool and sets a future reset timer in milliseconds
step("refresh ordinary", function() HandlerTurnable.SendRefreshTurnable(1) end)
local refreshed = td:GetPrizePool(1)
check("refresh keeps 12 slots and clears rareIds",
    refreshed and countIds(refreshed.turntablePools) == 12 and refreshed.rareIds == "" and refreshed.rareReset == 0,
    refreshed and refreshed.rareIds)
check("turntableResetTime is in future milliseconds",
    refreshed and refreshed.turntableResetTime > os.time() * 1000,
    refreshed and refreshed.turntableResetTime)

-- 5. Senior 1x spin + luck bar rollover grants bonus reward
S.turnable[2].luck = 199
step("senior spin rollover", function() HandlerTurnable.SendTurnable(2, 1) end)
local sr = td:GetTurnableData()
check("luck bar rollover resets to 0 and grants bonus reward",
    sr and sr.roleTurntable.luckNum == 0 and #sr.rewards == 2,
    sr and (tostring(sr.roleTurntable.luckNum) .. ":" .. #sr.rewards))

-- 6. The bonus of the luck bar is the prize in the middle of the wheel
local prize = BagModel.GetAwardListByGiftId(ConfigMgr.Get(ConfigData.BaseTurntableCost):GetById(2).prize)[1]
check("the luck bar gives the prize the wheel shows", sr.rewards[2].a == prize:BaseId() and sr.rewards[2].b == prize:Num(), sr.rewards[2].a)

-- 7. One big prize does not end the wheel; the last one does, and the game says so
local w = S.turnable[1]
local rares = {}
for _, id in ipairs(w.pool) do if ConfigMgr.Get(ConfigData.BaseTurntableReward):GetById(id).rare == 1 then rares[#rares + 1] = id end end
check("the wheel has several big prizes", #rares > 2, #rares)
w.rareHit = { rares[1] }
local pool = table.concat(w.pool, ",")
step("a spin with big prizes left", function() HandlerTurnable.SendTurnable(1, 1) end)
local after = td:GetTurnableData().roleTurntable
check("the wheel stays while big prizes are left", after.rareReset == 0 and after.turntablePools == pool, after.rareReset)
w.rareHit = {}
for i, id in ipairs(rares) do w.rareHit[i] = id end
step("a spin after the last big prize", function() HandlerTurnable.SendTurnable(1, 1) end)
after = td:GetTurnableData().roleTurntable
check("then the wheel is new", after.rareReset == 1 and after.rareIds == "", after.rareReset .. " " .. after.rareIds)
step("the next spin", function() HandlerTurnable.SendTurnable(1, 1) end)
check("the message comes once", td:GetTurnableData().roleTurntable.rareReset == 0)

-- 8. Every slot of both wheels holds a prize the game shows, of the rows meant for this account's age
local day = 9999
for kind = 1, 2 do
    local bad = {}
    for _ = 1, 30 do
        HandlerTurnable.SendRefreshTurnable(kind) frames(1)
        for id in td:GetPrizePool(kind).turntablePools:gmatch("%d+") do
            local r = ConfigMgr.Get(ConfigData.BaseTurntableReward):GetById(tonumber(id))
            local from, to = r.openDay:match("(%d+)#(%d+)")
            local item = ConfigMgr.Get(ConfigData.BaseItem):GetById(r.itemId)
            if r.type ~= kind or day < tonumber(from) or day > tonumber(to) or not item or item.name == "" then bad[#bad + 1] = id end
        end
    end
    check("wheel " .. kind .. " holds only real prizes", #bad == 0, table.concat(bad, " "):sub(1, 100))
    step("chances of wheel " .. kind, function() UIWindManage.ShowWind("WndTurnableDetail", { type = kind }) frames(3) end)
    check("the page of chances of wheel " .. kind .. " lists them", #UIWindManage.GetWind("WndTurnableDetail").tbCfg > 2, #UIWindManage.GetWind("WndTurnableDetail").tbCfg)
    UIWindManage.CloseWind("WndTurnableDetail")
end

-- 9. The way in: the city's Airship building, and both wheels as tabs of their window
require "UI/MainUI/ComCityMain"
local lock
local label = { GetController = function() return { SetSelectedIndex = function(_, i) lock = i end } end }
ComCityMain.AddSystemOpen({ comBuildNameUIMap = { [BUILD_TYPE.Airship] = label }, MainIconList = {} })
check("the building is named Spin and is open", label.title == "Spin" and lock == 0, tostring(label.title) .. " " .. tostring(lock))
step("press the Airship", function() ComCityMain.OnBuildingClick({}, BUILD_TYPE.Airship) frames(5) end)
local page = UIWindManage.GetWind("WndTurntableMain")
check("it opens the wheel", page and UIWindManage.IsShowWind("WndTurntableMain") , page)
local tabs = {}
for i, tab in ipairs(page and page.tMenu or {}) do tabs[i] = tab.iTag end
check("its tabs: Spin, Senior Spin and what else is open", table.concat(tabs, " "):find("^1 4") and not table.concat(tabs, " "):find("2"), table.concat(tabs, " "))
for tag, kind in pairs({ [4] = 2, [1] = 1 }) do
    step("tab " .. tag, function() page.List_Menu:SelectByTag(tag) page:OnListMenuClick(tag) frames(3) end)
    check("tab " .. tag .. " shows wheel " .. kind, page.nCurType == tag and page.curItem.curPoolType == kind, page.curItem.curPoolType)
    check("with its own prizes", page.curItem.roleTurntable == td:GetPrizePool(kind))
    local spins, luck = S.turnable[kind].spins, S.turnable[kind].luck
    step("press Draw x1", function() page.curItem:OnExtractOneClick() frames(8) end)
    check("one press spins once", S.turnable[kind].spins == spins + 1 and S.turnable[kind].luck == (luck + 1) % 200, S.turnable[kind].spins - spins)
    if UIWindManage.IsShowWind("WndShowReward") then UIWindManage.CloseWind("WndShowReward") end
end
step("close and reopen", function()
    page.List_Menu:SelectByTag(4) page:OnListMenuClick(4) frames(3)
    UIWindManage.HideWind("WndTurntableMain") frames(3)
    UIWindManage.ShowWind("WndTurntableMain") frames(5)
end)
check("it opens again", UIWindManage.IsShowWind("WndTurntableMain"))

-- 10. Keys are money of the player, which never runs out; the second one has a name now
for _, id in ipairs({ 43, 44 }) do check("key " .. id .. " has a name and is there", BagModel.GetItemName(id) ~= "" and BagModel.GetHaveNum(id) > 1000000, BagModel.GetItemName(id)) end

report("turnable")
