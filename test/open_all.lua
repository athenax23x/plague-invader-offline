-- Every feature without the campaign: a new account at stage 1-1 has them all, an older save gets them without a queue
-- of "new feature" windows. What the game never finished and what needs a server stays shut.
-- usage: open_all.lua [new|old]
dofile("crawl.lua")
local old = arg[1] == "old"
login(function(S)
    if old then
        S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 6, 9, 60
        S.readSystems = { [1000] = true, [1600] = true }
        S.carrier = { level = 60, star = 20, evolveRank = 1, smallGrade = 0, transformRank = 3, gemLv = 0, skinId = 0,
            carPoint = 3, taskGroup = 1, claimed = { [10002] = true }, skins = {} }
    end
end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S = Server.Data()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. " (" .. tostring(value) .. ")") end
check("the campaign was not touched", S.chapter.curChapter == (old and 6 or 1), S.chapter.curChapter .. "-" .. S.chapter.curFloor)

-- these wait for something of their own: level 240 heroes, a level 240 vehicle, the last vehicle form
local OWN = { [9500] = true, [13400] = true, [17500] = true }
if not old then OWN[3300], OWN[7000] = true, true end     -- AFK pays by the last stage won
local CONDITIONS, SYSTEMS = ConfigMgr.Get(ConfigData.BaseCondition), ConfigMgr.Get(ConfigData.BaseSystem)
local shut, wrong, opened, pops = {}, {}, 0, 0
for i = 1, SYSTEMS:GetCount() do
    local row = SYSTEMS:GetByIndex(i)
    local unfinished = false
    for id in tostring(row.condition):gmatch("%d+") do
        local c = CONDITIONS:GetById(tonumber(id))
        if not c or c.type == 1 and c.param1 >= 9999 then unfinished = true end
    end
    local open = RoleSystemOpenModel.CheckSystemOpen(row.id, false, false)
    if row.id == 13500 or OWN[row.id] then unfinished = nil end
    if row.id == 8600 or row.id == 8700 then unfinished = false end      -- Spin and Senior Spin: opened on the owner's decision
    if Server.LOCKED[row.id] or unfinished then
        if open then wrong[#wrong + 1] = row.id end
    elseif unfinished == false then
        opened = opened + 1
        if not open then shut[#shut + 1] = row.id end
    end
end
check("every playable feature is open", #shut == 0 and opened >= 90, opened .. " open, shut: " .. table.concat(shut, " "))
check("unfinished and online features stay shut", #wrong == 0, table.concat(wrong, " "))
frames(60)
for id in pairs(DataMgr.Get(RoleSystemOpenData):GetNewOpenSystemMaps() or {}) do
    if SYSTEMS:GetById(id).isShowWin == 1 then pops = pops + 1 end
end
check("no queue of new feature windows", pops == 0 and not shown.WndSystemOpen, pops)

-- the vehicle: four taps to the last form, then its warehouse
open("WndCarrierEvolutionMain")
local page = shown.WndCarrierEvolutionMain
check("the points for the last form are there", CarrierModel.GetCarrier_CarPoint() == 24, CarrierModel.GetCarrier_CarPoint())
for form = 2, 5 do
    step("tap form " .. form, function() page:CarClick(form) end, 200)
    check("the vehicle has form " .. form, CarrierModel.GetCarrier_EvolveRank() == form, CarrierModel.GetCarrier_EvolveRank())
end
check("the Mecha Warehouse opens", RoleSystemOpenModel.CheckSystemOpen(17500, false, false), "")
for i, t in ipairs(page.ShowList) do
    if t.data.state == 2 then
        TaskModel.lastGetRewardTime = 0
        step("claim", function() page:OnItemClick({ data = { iTag = i } }) end, 60)
    end
end
check("tasks add no points on top", S.carrier.carPoint == 24, S.carrier.carPoint)
UIWindManage.HideWind("WndCarrierEvolutionMain")
if not old then
    check("AFK waits for the first win", not RoleSystemOpenModel.CheckSystemOpen(3300, false, false), "")
    S.chapter.curFloor = 1
    Server.PushOpen()
    frames(20)
    check("AFK and Fast Rewards open with it", RoleSystemOpenModel.CheckSystemOpen(3300, false, false)
        and RoleSystemOpenModel.CheckSystemOpen(7000, false, false), "")
end
report("open_all")
