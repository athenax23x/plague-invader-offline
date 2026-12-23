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

-- 4. MainTask #42 (type 74, heroic) -> FightHeroMemoryPoint
S.stats.heroic = 0
S.story = { group = 0, order = 0, chapter = 0, talk = 0 }
step("heroic invalid stage before unlock", function()
    Server.OnRequest(netEventIDs.ProtoID_FightHeroMemoryPoint, "pointId", 301)
end)
check("invalid HeroMemory fight does not count heroic", (S.stats.heroic or 0) == 0, S.stats.heroic)
step("unlock hero memory chapter 1", function() HandlerHeroMemory.SendUnlockGroup(1) end)
step("fight hero memory stage 1", function()
    Server.OnRequest(netEventIDs.ProtoID_FightHeroMemoryPoint, "pointId", 301)
end)
check("heroic counted after FightHeroMemoryPoint", (S.stats.heroic or 0) == 1, S.stats.heroic)
S.tasks.mainId, S.tasks.waiting = 42, nil
step("check main task 42", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask) end)
local m42 = DataMgr.Get(TaskData):GetTaskEntityMain()
check("main task 42 claimable", m42:MainTaskId() == 42 and m42:State() == 2, m42:MainTaskId() .. ":" .. m42:State())

-- 5. MainTask #51 and Daily #10010 (type 235, expedition) -> ExpeditionBattleBegin
S.stats.expedition = 0
S.tasks.daily.expedition = 0
S.expedition = { pass = {}, best = {}, fights = 0 }
step("expedition invalid level", function()
    Server.OnRequest(netEventIDs.ProtoID_ExpeditionBattleBegin, "group", 99)
end)
check("invalid expedition does not count", (S.stats.expedition or 0) == 0, S.stats.expedition)
step("expedition begin level 1", function()
    Server.OnRequest(netEventIDs.ProtoID_ExpeditionBattleBegin, "group", 1)
end)
check("expedition counted after ExpeditionBattleBegin", (S.stats.expedition or 0) == 1 and (S.tasks.daily.expedition or 0) == 1, S.stats.expedition)
S.tasks.mainId, S.tasks.waiting = 51, nil
step("check main task 51 and daily 10010", function()
    HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask)
    HandlerTask.SendRoleDailyTaskList()
end)
local m51 = DataMgr.Get(TaskData):GetTaskEntityMain()
check("main task 51 claimable", m51:MainTaskId() == 51 and m51:State() == 2, m51:MainTaskId() .. ":" .. m51:State())
local d10010
for _, v in DataMgr.Get(TaskData):MapDailyTask():pairs() do if v:Id() == 10010 then d10010 = v end end
check("daily task 10010 claimable", d10010 ~= nil and d10010:State() == 2, d10010 and d10010:State())

-- 6. MainTask #49 (type 45, resonanceSlots >= 4) -> ResonanceUnlockPos / ResonanceUp
S.resonanceSlots = nil
S.progress = nil
step("resonance unlock invalid slot", function()
    Server.OnRequest(netEventIDs.ProtoID_ResonanceUnlockPos, "baseId", 999999)
end)
check("invalid resonance unlock does not raise resonanceSlots", (S.resonanceSlots or 0) == 0, S.resonanceSlots)
step("resonance unlock slot 7", function()
    Server.OnRequest(netEventIDs.ProtoID_ResonanceUnlockPos, "baseId", 7)
end)
check("resonanceSlots tracks unlocked count", (S.resonanceSlots or 0) >= 4, S.resonanceSlots)
S.tasks.mainId, S.tasks.waiting = 49, nil
step("check main task 49", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask) end)
local m49 = DataMgr.Get(TaskData):GetTaskEntityMain()
check("main task 49 claimable", m49:MainTaskId() == 49 and m49:State() == 2, m49:MainTaskId() .. ":" .. m49:State())

-- 7. Daily #10008 (type 238, p2=0) counts GodGun and DigitalStorm without falsely counting MainTask #30 (p2=1, Titan)
local function daily10008()
    HandlerTask.SendRoleDailyTaskList()
    frames(2)
    for _, v in DataMgr.Get(TaskData):MapDailyTask():pairs() do if v:Id() == 10008 then return v end end
end
local function resetMiniCounters()
    S.stats.titan, S.stats.godGun, S.stats.digitalStorm, S.stats.miniGame = 0, 0, 0, 0
    S.tasks.daily.titan, S.tasks.daily.godGun, S.tasks.daily.digitalStorm, S.tasks.daily.miniGame = 0, 0, 0, 0
end
resetMiniCounters()
step("invalid godgun does not count", function()
    Server.OnRequest(netEventIDs.ProtoID_FightSuperShot, "difficulty", 999, "sweep", 0)
end)
check("invalid godgun leaves miniGame at 0", (S.stats.miniGame or 0) == 0, S.stats.miniGame)
step("godgun run completes daily 10008 only", function()
    Server.OnRequest(netEventIDs.ProtoID_FightSuperShot, "difficulty", 1, "sweep", 0)
    S.tasks.mainId, S.tasks.waiting = 30, nil
    HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask)
end)
local d10008 = daily10008()
local m30 = DataMgr.Get(TaskData):GetTaskEntityMain()
check("daily 10008 claimable after godgun", d10008 ~= nil and d10008:State() == 2, d10008 and d10008:State())
check("godgun counts godGun not titan", (S.stats.godGun or 0) == 1 and (S.stats.titan or 0) == 0, tostring(S.stats.godGun) .. ":" .. tostring(S.stats.titan))
check("main task 30 (titan) stays incomplete after godgun", m30:MainTaskId() == 30 and m30:State() == 1, m30:MainTaskId() .. ":" .. m30:State())

resetMiniCounters()
local dsRow = ConfigMgr.Get(ConfigData.BaseBlockBasics):GetByIndex(1)
step("invalid digital storm does not count", function()
    Server.OnRequest(netEventIDs.ProtoID_PlayerDigitalStormBattleBegan, "id", 999999, "isSweep", 0)
end)
check("invalid digital storm leaves miniGame at 0", (S.stats.miniGame or 0) == 0, S.stats.miniGame)
step("digital storm run completes daily 10008 only", function()
    Server.OnRequest(netEventIDs.ProtoID_PlayerDigitalStormBattleBegan, "id", dsRow.id, "isSweep", 0)
    S.tasks.mainId, S.tasks.waiting = 30, nil
    HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask)
end)
d10008 = daily10008()
m30 = DataMgr.Get(TaskData):GetTaskEntityMain()
check("daily 10008 claimable after digital storm", d10008 ~= nil and d10008:State() == 2, d10008 and d10008:State())
check("digital storm counts digitalStorm not titan", (S.stats.digitalStorm or 0) == 1 and (S.stats.titan or 0) == 0, tostring(S.stats.digitalStorm) .. ":" .. tostring(S.stats.titan))
check("main task 30 (titan) stays incomplete after digital storm", m30:MainTaskId() == 30 and m30:State() == 1, m30:MainTaskId() .. ":" .. m30:State())

report("task_events")
