-- Live UI smoke test for the 6 new modules: WishRecruit, Turnable, Giant, GodGun, DigitalStorm, MapEvent.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local shown = live()
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- 1. WishRecruit (178): WndPermanentRecruitHeroSelect
step("wish info", function() HandlerPermanentRecruitHero.SendWishSummonInfo() end)
open("WndPermanentRecruitHeroSelect")
check("WndPermanentRecruitHeroSelect opened", shown.WndPermanentRecruitHeroSelect ~= nil)
if shown.WndPermanentRecruitHeroSelect then
    local pool = DataMgr.Get(PermanentRecruitHeroData):GetHeroPool()
    check("wish select has pool", pool and #pool >= 20, pool and #pool)
    UIWindManage.HideWind("WndPermanentRecruitHeroSelect")
end

-- 2. Turnable (86, 87): WndTurntableMain & WndTurntableDetail
step("turnable info 1", function() HandlerTurnable.SendGetTurnableInfo(1) end)
step("turnable info 2", function() HandlerTurnable.SendGetTurnableInfo(2) end)
open("WndTurntableMain", { type = 1 })
check("WndTurntableMain opened", shown.WndTurntableMain ~= nil)
if shown.WndTurntableMain then UIWindManage.HideWind("WndTurntableMain") end
open("WndTurnableDetail", { type = 1 })
check("WndTurnableDetail opened", shown.WndTurnableDetail ~= nil)
if shown.WndTurnableDetail then UIWindManage.HideWind("WndTurnableDetail") end

-- 3. Giant (118) + GodGun (124) + DigitalStorm (138): WndHappyTownMain & WndMiniGameMain
step("giant info", function() HandlerGiant.RoleKyojinInfo() end)
step("godgun info", function() HandlerGodGun.SendRoleSuperShot() end)
step("digital info", function() HandlerDigital.SendPlayerLevelData() end)
step("mini game challenge info", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_MiniGameChallengeInfo) end)
open("WndHappyTownMain", { type = 1 })
FguiTimeModel.RemoveTime(FguiTimeModel.Type.HappyTown)
check("WndHappyTownMain opened", shown.WndHappyTownMain ~= nil)
if shown.WndHappyTownMain then UIWindManage.HideWind("WndHappyTownMain") end
open("WndMiniGameMain", { type = 1 })
check("WndMiniGameMain opened", shown.WndMiniGameMain ~= nil)
if shown.WndMiniGameMain then UIWindManage.HideWind("WndMiniGameMain") end

-- 4. MapEvent (151): verify every spawned eventId exists in BaseSceneEvent and resolves a gift
step("map event info", function() HandlerMapEvent.SendRoleSceneEventInfo() end)
local list = DataMgr.Get(MapEventData):GetData()
local allValid = #list >= 3
for _, ev in ipairs(list) do
    local row = ConfigMgr.Get(ConfigData.BaseSceneEvent):GetById(ev.eventId)
    if not row or (row.gift or 0) <= 0 then allValid = false end
end
check("all spawned MapEvents valid in BaseSceneEvent", allValid, #list)

-- Check zero errors recorded in offline_log.txt
local f = io.open("data/offline_log.txt", "r")
local txt = f and f:read("*a") or ""
if f then f:close() end
local errs = 0
for line in txt:gmatch("[^\n]+") do
    if line:find("ERROR in") or line:find("lua error") then
        errs = errs + 1
        print("LOGERR:", line)
    end
end
check("zero UI errors across new modules", errs == 0, errs)

report("new_modules_ui")
