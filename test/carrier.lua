-- Mecha stats fallback when client HeroData is not populated or lacks a formation hero.
dofile("lib.lua")
login()
local A = package.loaded["Offline/Server"].Api
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- Check login did not emit mecha stats errors
local f = io.open("data/offline_log.txt", "r")
local logText = f and f:read("*a") or ""
if f then f:close() end
local hits = 0
for _ in logText:gmatch("mecha stats:") do hits = hits + 1 end
check("no mecha stats error during login", hits == 0, hits)

-- Simulate a formation referencing a hero missing from HeroData
local form = DataMgr.Get(RoleData):GetFormationEntityByType(FORMATION_LOG_TYPE.Attack)
local origGet = form.GetHeroList
form.GetHeroList = function() return { [999999] = 1 } end
local r = A.carrierRecord()
form.GetHeroList = origGet
check("carrier keeps base stats when formation hero missing", r.power > 0 and r.hp > 0, r.power .. "/" .. r.hp)

f = io.open("data/offline_log.txt", "r")
logText = f and f:read("*a") or ""
if f then f:close() end
hits = 0
for _ in logText:gmatch("mecha stats:") do hits = hits + 1 end
check("no mecha stats error when formation hero missing", hits == 0, hits)

report("carrier")
