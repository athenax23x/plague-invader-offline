-- Invading Titan (system 118): info, battle begin/stage/end, sweep, and titan task event (MainTask #30).
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local Server = package.loaded["Offline/Server"]
local S = Server.Data()
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- 1. System 118 unlocked
check("system 118 not in PENDING", not Server.PENDING[11800], Server.PENDING[11800])

S.stats = S.stats or {}
S.stats.titan = 0
S.tasks = nil

local gd = DataMgr.Get(GiantRoleData)
step("giant info", function() HandlerGiant.RoleKyojinInfo() end)
local r = gd:GetRoleData()
check("giant open with 3 tries", r.todayIsOpen == 1 and r.playTimes == 3, r.playTimes)
check("giant has 10 difficulty entries", gd:GetRoleGiantOpenById(1001) ~= nil and gd:GetRoleGiantOpenById(1010) ~= nil)

-- 2. Full battle flow: begin -> stage -> end
step("giant begin", function() HandlerGiant.KyojinBattleBegin(1001, 0) end)
check("battle sets baseId=1001 and decrements playTimes", gd:BaseId() == 1001 and gd:GetRoleData().playTimes == 2, gd:GetRoleData().playTimes)
check("titan event incremented", S.stats.titan == 1, S.stats.titan)

step("giant stage", function() HandlerGiant.KyojinBattleStage(1001, 2, 4, 60, 0) end)
check("stage progress saved", gd:GetRoleData().stage == 2 and gd:GetRoleData().bossHp == 60, gd:GetRoleData().stage)

step("giant end", function() HandlerGiant.KyojinBattleEnd(1001, 2) end)
check("end clears baseId, grants score, marks cleared",
    gd:BaseId() == 0 and gd:GetRoleData().intearal > 0 and gd:GetPassMap()[1001] == true,
    gd:GetRoleData().intearal)

-- 3. Sweep flow
step("giant sweep", function() HandlerGiant.KyojinBattleBegin(1001, 1) end)
check("sweep decrements playTimes and counts passNum=2",
    gd:GetRoleData().playTimes == 1 and gd:GetRoleGiantOpenById(1001).passNum == 2,
    gd:GetRoleGiantOpenById(1001).passNum)

-- 4. MainTask #30 (type 238, titan) is now claimable
S.tasks.mainId = 30
step("check main task 30", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask) end)
local m30 = DataMgr.Get(TaskData):GetTaskEntityMain()
check("main task 30 claimable", m30:MainTaskId() == 30 and m30:State() == 2, m30:MainTaskId() .. ":" .. m30:State())

-- 5. The page shows no daily limit (a run costs a voucher, and those do not run out), so none may block it (PI-14)
step("giant sweep 3rd", function() HandlerGiant.KyojinBattleBegin(1001, 1) end)
local before = S.stats.titan
step("giant after three runs", function() HandlerGiant.KyojinBattleBegin(1001, 1) end)
check("a fourth run still works", S.stats.titan == before + 1, S.stats.titan)

report("giant")
