-- Task events emitted by Progress.lua (honorCore, institute) and Gear.lua (recast).
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local Server = package.loaded["Offline/Server"]
local S, A = Server.Data(), Server.Api
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- ensure starting counters are 0
S.stats = S.stats or {}
S.stats.honorCore, S.stats.institute, S.stats.recast = 0, 0, 0
S.tasks = nil
step("load tasks", function()
    HandlerTask.SendRoleDailyTaskList()
    HandlerTask.SendAchievementTaskList()
    HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask)
end)

-- 1. MainTask #8 (type 255, honorCore) -> ActivateCore
step("activate core", function() HandlerCore.SendActivateCore() end)
-- one press lights every node that can be paid for, and each one counts
check("honorCore counted after ActivateCore", (S.stats.honorCore or 0) == 5, S.stats.honorCore)
S.tasks.mainId = 8
step("check main task 8", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask) end)
local m8 = DataMgr.Get(TaskData):GetTaskEntityMain()
check("main task 8 claimable", m8:MainTaskId() == 8 and m8:State() == 2, m8:MainTaskId() .. ":" .. m8:State())

-- failed ActivateCore (at max level) must not increment counter
local savedCore = S.progress.core
local beforeCore = S.stats.honorCore or 0
S.progress.core = { lv = 9999, active = {} }
step("activate core at max level", function() HandlerCore.SendActivateCore() end)
S.progress.core = savedCore
check("failed ActivateCore does not count", (S.stats.honorCore or 0) == beforeCore, S.stats.honorCore)

-- 2. MainTask #28 (type 57, institute) -> UpResonanceTrophy
step("upgrade trophy", function() HandlerResonance.SendUpResonanceTrophy(2) end)
check("institute counted after UpResonanceTrophy", (S.stats.institute or 0) == 1, S.stats.institute)
S.tasks.mainId = 28
step("check main task 28", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask) end)
local m28 = DataMgr.Get(TaskData):GetTaskEntityMain()
check("main task 28 claimable", m28:MainTaskId() == 28 and m28:State() == 2, m28:MainTaskId() .. ":" .. m28:State())

-- failed UpResonanceTrophy (at max level) must not increment counter
local savedTrophy = S.progress.trophy
local beforeTrophy = S.stats.institute or 0
S.progress.trophy = 9999
step("upgrade trophy at max level", function() HandlerResonance.SendUpResonanceTrophy(10000) end)
S.progress.trophy = savedTrophy
check("failed UpResonanceTrophy does not count", (S.stats.institute or 0) == beforeTrophy, S.stats.institute)

-- 3. Achievement 170001 (type 217, recast) -> RingRefineSkill
A.grant({ { a = 1502000, b = 1 }, { a = 46, b = 5000 } })
frames(5)
local ring
for id in pairs(S.gear.equip) do ring = id end
S.gear.equip[ring].quality = 3
S.gear.equip[ring].skills = nil
step("get equip", function() HandlerEquip.SendGetAllEquip() end)
step("recast watch", function() HandlerEquip.SendRingRefineSkill(ring) end)
check("recast counted after RingRefineSkill", (S.stats.recast or 0) == 1, S.stats.recast)
local ach = TaskModel.GetAchievementTaskList()
local a170001
for _, v in ipairs(ach) do if v:Id() == 170001 then a170001 = v end end
check("achievement 170001 claimable", a170001 ~= nil and a170001:State() == 2, a170001 and a170001:State())

-- failed RingRefineSkill (invalid id) must not increment counter
step("recast invalid watch", function() HandlerEquip.SendRingRefineSkill(9999999) end)
check("failed RingRefineSkill does not count", (S.stats.recast or 0) == 1, S.stats.recast)

report("task_events")
