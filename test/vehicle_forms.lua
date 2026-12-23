-- The vehicle's forms: six tasks give the six points for the next form. After every claim the open page shows it,
-- and all five forms can be reached through the game's own page.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 6, 9, 60
    S.heroes, S.nextHeroId = {}, 200
    local gold, t = {}, ConfigMgr.Get(ConfigData.BaseHero)
    for i = 1, t:GetCount() do
        local r = t:GetByIndex(i)
        if r and r.officialHero == 1 and r.quality >= 8 and r.name ~= "" and #gold < 20 then gold[#gold + 1] = r.id end
    end
    for i, id in ipairs(gold) do S.heroes[100 + i] = { id = 100 + i, baseId = id, star = i == 1 and 8 or 5, lv = 60, lock = 0 } end
    S.formations[100].heroListStr = "101,1;102,2;103,3;"
end)
local shown = live()
local S = package.loaded["Offline/Server"].Data()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. " (" .. tostring(value) .. ")") end
local page
local function openPage()
    open("WndCarrierEvolutionMain")
    page = shown.WndCarrierEvolutionMain
end
local function states()
    local n = { 0, 0, 0 }
    for _, t in ipairs(page.ShowList) do n[t.data.state] = n[t.data.state] + 1 end
    return n
end
-- what a player does: tap the first task the page shows as done
local function claimFirst()
    for i, t in ipairs(page.ShowList) do
        if t.data.state == 2 then
            TaskModel.lastGetRewardTime = 0
            step("claim", function() page:OnItemClick({ data = { iTag = i } }) end, 60)
            return true
        end
    end
end

-- straight from the main screen: the vehicle tab was not opened since the game started
local pushed = DataMgr.Get(CarrierData):GetEntityByBaseId():GetTaskList()
check("login brings the tasks, for the red dot", table.len(pushed) == 6, table.len(pushed))
openPage()
check("the page has its six tasks at once", #page.ShowList == 6, #page.ShowList)
UIWindManage.HideWind("WndCarrierEvolutionMain")

step("vehicle to level 60 and 2 stars", function() HandlerCarrier.Send_CarrierLevelUp(60) HandlerCarrier.Send_CarrierUpStar(2) end)
openPage()
check("chapter 6 is not cleared yet", states()[1] == 1 and states()[2] == 5, table.concat(states(), " "))
for i = 1, 5 do
    claimFirst()
    check("claim " .. i .. " is seen on the page", states()[3] == i and S.carrier.carPoint == i, table.concat(states(), " ") .. " points " .. S.carrier.carPoint)
end
step("look at the next form too early", function() page:CarClick(2) end, 60)
check("five points are not enough", S.carrier.evolveRank == 1, S.carrier.evolveRank)
-- the same page stays open: the last task is done, and the form that was looked at is tapped again
S.chapter.curChapter, S.chapter.curFloor = 7, 1
step("tasks again", function() HandlerCarrier.Send_DrawCarrierEvolveTaskReward(10001) end, 60)
step("tap the form that was looked at", function() page:CarClick(2) end, 200)
check("the form that was looked at can be taken", S.carrier.carPoint == 6 and S.carrier.evolveRank == 2, S.carrier.evolveRank)
UIWindManage.HideWind("WndCarrierEvolutionMain")

S.chapter.curChapter, S.chapter.curFloor = 40, 1
step("the rest of the vehicle", function() HandlerCarrier.Send_CarrierUpStar(6) HandlerCarrier.Send_CarrierTransform(37) end)
-- chapters and heroes were won since the last list; the page asks for nothing itself
UIWindManage.HideWind("WndCarrierEvolutionMain")
S.chapter.curChapter = 41
for form = 3, 5 do
    openPage()
    local taps = 0
    while taps < 12 and claimFirst() do taps = taps + 1 end
    check("form " .. form .. ": one tap for each task", taps == 6, taps)
    check("form " .. form .. ": the points are there", S.carrier.carPoint == 6 * (form - 1), S.carrier.carPoint)
    step("tap the form", function() page:CarClick(form) end, 200)
    check("the vehicle has form " .. form, S.carrier.evolveRank == form and CarrierModel.GetCarrier_EvolveRank() == form, S.carrier.evolveRank)
    UIWindManage.HideWind("WndCarrierEvolutionMain")
    frames(10)
end
report("vehicle_forms")
