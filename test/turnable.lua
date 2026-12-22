-- Ordinary and Senior Turntable (systems 86 and 87): pool info, 1x/10x spin, refresh, luck bar wrap.
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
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

report("turnable")
