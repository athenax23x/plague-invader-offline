-- Main quests whose work was done before the server counted it (saves from Build 6 and older): resonance slots (49),
-- a Heroic Course stage (42) and an expedition (51). What the save shows counts, and nothing else does.
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 60, 10, 200
    S.tasks, S.stats, S.resonanceSlots = nil, nil, nil
end)
local Server = package.loaded["Offline/Server"]
local S = Server.Data()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function quest() return DataMgr.Get(TaskData):GetTaskEntityMain() end
local function shows(id, state) return quest():MainTaskId() == id and quest():State() == state end
local function seen() return quest():MainTaskId() .. ":" .. quest():State() .. ":" .. quest():Progress() end
local function daily(id)
    HandlerTask.SendRoleDailyTaskList() frames(3)
    for _, v in DataMgr.Get(TaskData):MapDailyTask():pairs() do if v:Id() == id then return v:State() end end
end
-- the game is started again with this save
local function restart(name, id, prep)
    step(name, function()
        S.tasks.mainId, S.tasks.waiting = id, nil
        prep()
        HandlerServer.SendClientCall(netEventIDs.ProtoID_EnterGame)
    end)
end
local function slots(count, heroId)
    local list = {}
    for i = 1, count do list[i] = { heroId = i == 1 and heroId or 0 } end
    return list
end
local someHero = next(S.heroes)

-- 49: four slots open. The page gives six from the start, so there is nothing left to press on it
restart("a save that never used the slots", 49, function() S.progress, S.resonanceSlots = nil, nil end)
local open = 0
step("the page", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_GetResonanceInfo) end)
for _, slot in pairs(S.progress and S.progress.slots or {}) do open = open + 1 end
check("six slots are open from the start", open == 6, open)
check("quest 49 is done with them", shows(49, 2), seen())
for _, old in ipairs({ { "counter 1", 1 }, { "no counter" } }) do
    restart("Build 6 save, " .. old[1], 49, function() S.progress.slots, S.resonanceSlots = slots(6, someHero), old[2] end)
    check("quest 49 is done, " .. old[1], shows(49, 2), seen())
end
restart("three slots", 49, function() S.progress.slots, S.resonanceSlots = slots(3, someHero), 1 end)
check("three slots are not enough", shows(49, 1), seen())
-- a counter that is higher than what the save really has must not finish it
restart("three slots, counter 6", 49, function() S.progress.slots, S.resonanceSlots = slots(3, someHero), 6 end)
check("the counter alone is not enough", shows(49, 1), seen())
step("one more", function() Server.OnRequest(netEventIDs.ProtoID_ResonanceUnlockPos, "baseId", 4) end)
check("the fourth one is", shows(49, 2), seen())
step("collect", function() HandlerTask.SendGetMainTaskReward(49) end)
check("then the next quest", quest():MainTaskId() == 50, seen())
restart("after a restart", 50, function() end)
check("quest 49 does not come back", quest():MainTaskId() == 50, seen())

-- 42: a Heroic Course stage was won, by the save's own record
S.stats = {}
restart("no story stage won", 42, function() S.stats.heroic = nil S.story = { group = 0, order = 0, chapter = 1, talk = 0 } end)
check("quest 42 stays open", shows(42, 1), seen())
restart("a story stage won in an older build", 42, function() S.stats.heroic = nil S.story = { group = 3, order = 1, chapter = 1, talk = 0 } end)
check("quest 42 is done", shows(42, 2), seen())
restart("and counted since", 42, function() S.stats.heroic = 7 end)
check("the counter is not lowered", S.stats.heroic == 7, S.stats.heroic)

-- 51: an expedition was started; that must not finish today's daily task as well
restart("no expedition yet", 51, function() S.stats.expedition = nil S.expedition = { pass = {}, best = {}, fights = 0 } end)
check("quest 51 stays open", shows(51, 1), seen())
restart("an expedition in an older build", 51, function() S.stats.expedition = nil S.expedition = { pass = {}, best = { d1 = 3 }, fights = 2 } end)
check("quest 51 is done", shows(51, 2), seen())
check("the daily expedition is not", daily(10010) == 1, daily(10010))
report("old_save_quests")
