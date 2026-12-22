-- Digital Storm (system 138): level data, begin/stay/finish, sweep, daily try limit.
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local Server = package.loaded["Offline/Server"]
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- 1. System 138 unlocked
check("system 138 not in PENDING", not Server.PENDING[13800], Server.PENDING[13800])

local dd = DataMgr.Get(DigitalRoleData)
step("digital info", function() HandlerDigital.SendPlayerLevelData() end)
local rb = dd:GetRoleBlock()
check("digital open with 3 tries", rb.todayIsOpen == 1 and dd:GetPlayerData_PlayTimes() == 3, dd:GetPlayerData_PlayTimes())
check("digital has 10 levels", dd:GetRoleList()[1001] ~= nil and dd:GetRoleList()[1010] ~= nil)

-- 2. Begin -> Stay -> Finish
step("digital begin", function() HandlerDigital.SendRoleBattleBegan(1001, 0) end)
rb = dd:GetRoleBlock()
check("begin sets baseId=1001 and decrements playTimes", rb.baseId == 1001 and rb.playTimes == 2, tostring(rb.baseId) .. ":" .. tostring(rb.playTimes))

step("digital stay", function() HandlerDigital.SendRoleBattleStay(1001, 120, "s1", 1) end)
rb = dd:GetRoleBlock()
check("stay saves score and stageInfo", rb.intearal == 120 and rb.stageInfo == "s1", tostring(rb.intearal) .. ":" .. tostring(rb.stageInfo))

-- Initialize match state as WndDigitalMain does before finishing
DigitalStomModel.GameInfo = DigitalStomModel.GameInfo or {}
DigitalStomModel.GameInfo.Info = DigitalStomModel.GameInfo.Info or { Id = 1001, Score = 200, PerfectScore = 100 }
step("digital finish", function() HandlerDigital.SendRoleBattleFinish(1001, 200, 1) end)
local lv1 = dd:GetRoleList()[1001]
check("finish marks level 1001 cleared with max score 200", lv1 and lv1.passNum == 1 and lv1.maxInteger == 200, lv1 and (tostring(lv1.passNum) .. ":" .. tostring(lv1.maxInteger)))
check("finish clears active baseId", dd:GetRoleBlock().baseId == 0, dd:GetRoleBlock().baseId)

-- 3. Sweep flow
step("digital sweep", function() HandlerDigital.SendRoleBattleBegan(1001, 1) end)
lv1 = dd:GetRoleList()[1001]
check("sweep increments passNum and decrements playTimes", lv1 and lv1.passNum == 2 and dd:GetPlayerData_PlayTimes() == 1, lv1 and (tostring(lv1.passNum) .. ":" .. tostring(dd:GetPlayerData_PlayTimes())))

-- 4. The page shows no daily limit (a run costs a voucher, and those do not run out), so none may block it (PI-14)
step("digital sweep 3rd", function() HandlerDigital.SendRoleBattleBegan(1001, 1) end)
step("digital after three runs", function() HandlerDigital.SendRoleBattleBegan(1001, 1) end)
lv1 = dd:GetRoleList()[1001]
check("a fourth run still works", lv1 and lv1.passNum == 4, lv1 and lv1.passNum)

report("digital_storm")
