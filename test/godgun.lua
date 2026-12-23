-- Happy Gun God / Super Shot (system 124): info, fight/save/reward, sweep, no hidden daily limit.
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local Server = package.loaded["Offline/Server"]
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- 1. System 124 unlocked
check("system 124 not in PENDING", not Server.PENDING[12400], Server.PENDING[12400])

-- 2. RoleSuperShot initializes 10 difficulties and 3 daily tries
step("godgun info", function() HandlerGodGun.SendRoleSuperShot() end)
local d = GodGunModel.GetSave_PlayerData()
check("godgun open with 3 tries", GodGunModel.GetTodayIsOpen() and d.playTimes == 3, d.playTimes)
check("godgun has 10 passInfo rows", type(d.passInfo) == "table" and #d.passInfo == 10, d.passInfo and #d.passInfo)

-- 3. Fight -> Save -> Reward flow
step("godgun fight", function() HandlerGodGun.SendFightSuperShot(1, 0) end)
d = GodGunModel.GetSave_PlayerData()
check("fight sets diff=1 and decrements playTimes", d.diff == 1 and d.playTimes == 2, tostring(d.diff) .. ":" .. tostring(d.playTimes))

step("godgun save", function() HandlerGodGun.SendSetSuperShotInfo(150, "", 1) end)
d = GodGunModel.GetSave_PlayerData()
check("save stores integral and pause", d.integral == 150 and d.pause == 1, tostring(d.integral) .. ":" .. tostring(d.pause))

step("godgun reward", function() HandlerGodGun.SendGetSuperShotReward(150, 1) end)
local clears, best = GodGunModel.GetDiffPassCount(1)
check("reward clears diff 1 with best score 150", clears == 1 and best == 150, tostring(clears) .. ":" .. tostring(best))
check("sweep unlocked after clearing diff 1", GodGunModel.ChkCanSweep(1) == true)

-- 4. Sweep flow (initialize mini-game entity as the HappyTown UI does before sweep)
HappyTownModel.InitValue_GodGunEntity()
MiniGameModel.GetMiniGameEntity("GodGunEntity")._SelectDiff = 1
step("godgun sweep", function() HandlerGodGun.SendFightSuperShot(1, 1) end)
clears, best = GodGunModel.GetDiffPassCount(1)
d = GodGunModel.GetSave_PlayerData()
check("sweep increments clears and decrements playTimes", clears == 2 and d.playTimes == 1, tostring(clears) .. ":" .. tostring(d.playTimes))

-- 5. The page shows no daily limit (a run costs a voucher, and those do not run out), so none may block it (PI-14)
step("godgun sweep 3rd", function() HandlerGodGun.SendFightSuperShot(1, 1) end)
step("godgun after three runs", function() HandlerGodGun.SendFightSuperShot(1, 1) end)
clears = GodGunModel.GetDiffPassCount(1)
check("a fourth run still works", clears == 4, clears)

report("godgun")
