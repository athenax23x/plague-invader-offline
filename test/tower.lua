-- Towers: which page shows, daily limits, instant wins, the way up to the Sky tower and its buffs
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 60, 10, 200 end)
local shown = live()
local api, S = package.loaded["Offline/Server"].Api, package.loaded["Offline/Server"].Data()
local data = DataMgr.Get(CampTowerData)
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local function info() return data:GetRoleCampTowerInfo() end
local function floor(c) return info()["camp" .. c .. "Floor"] end
local fights = {}
local start = api.startBattle
api.startBattle = function(kind, zone, team, opts) fights[#fights + 1] = { kind = kind, zone = zone, team = team, opts = opts } return true end

step("tower page", function() open("WndCampTowerMain") frames(5) end)
expect("a new player sees the normal towers", shown.WndCampTowerMain.Ctrl_Pass.selectedIndex == 0, shown.WndCampTowerMain.Ctrl_Pass.selectedIndex)
for _, c in ipairs({ 99, 1, 2, 3 }) do
    expect("tower " .. c .. " may be fought", not CampTowerModel.IsAttackMaxFloor(c), CampTowerModel.IsAttackMaxFloor(c))
    step("challenge " .. c, function() HandlerCampTower.SendCampTowerChallenge(c, 1) frames(3) end)
    local kind = c == 99 and BattleType.EMainTower or BattleType.ECampTower
    expect("fight starts", #fights > 0 and fights[#fights].kind == kind, fights[#fights] and fights[#fights].kind)
    step("win " .. c, function() api.battles[kind]({}, true) frames(3) end)
    expect("floor 1 is cleared", floor(c) == 1, floor(c))
end
-- two towers at once: a fight left running in the background and one of another tower keep their own results
local function finish(camp, kind, isWin) step("result of tower " .. camp, function() api.battles[kind]({}, isWin) frames(3) end) end
step("main tower", function() HandlerCampTower.SendCampTowerChallenge(99, 2) frames(3) end)
step("faction tower", function() HandlerCampTower.SendCampTowerChallenge(3, 2) frames(3) end)
finish(99, BattleType.EMainTower, true)
expect("the main tower won, and only that one", floor(99) == 2 and floor(3) == 1, floor(99) .. ":" .. floor(3))
finish(3, BattleType.ECampTower, false)
expect("the faction tower was lost", floor(99) == 2 and floor(3) == 1, floor(99) .. ":" .. floor(3))
finish(99, BattleType.EMainTower, true)
finish(3, BattleType.ECampTower, true)
expect("no fight, no floor", floor(99) == 2 and floor(3) == 1, floor(99) .. ":" .. floor(3))
step("faction tower first", function() HandlerCampTower.SendCampTowerChallenge(3, 2) HandlerCampTower.SendCampTowerChallenge(99, 3) frames(3) end)
finish(3, BattleType.ECampTower, true)
finish(99, BattleType.EMainTower, false)
expect("the other way round", floor(99) == 2 and floor(3) == 2, floor(99) .. ":" .. floor(3))
S.tower.camp99, S.tower.camp3 = 1, 1
S.tower.dayPass[99], S.tower.dayPass[3] = 1, 1

step("daily", function() S.tower.day = "20200101" HandlerCampTower.SendRoleCampTowerInfo() frames(3) end)
expect("a new day counts yesterday's floors", info().camp99YesterdayFloor == 1 and data:GetYesterdayReward() == 0, info().camp99YesterdayFloor)
step("daily reward", function() HandlerCampTower.SendGetDailyReward() frames(3) end)
expect("daily reward taken", data:GetYesterdayReward() == 1, data:GetYesterdayReward())

-- instant wins when far stronger than the enemy
local checkOpen = RoleSystemOpenModel.CheckSystemOpenByType
RoleSystemOpenModel.CheckSystemOpenByType = function(kind, ...) if kind == 136 then return true end return checkOpen(kind, ...) end
step("asks for the instant wins", function() HandlerRoleCombatTranscend.SendRoleCombatTranscendInfo() frames(3) end)
local plainItem = CombatTranscendModel.CheckQuickItem
CombatTranscendModel.CheckQuickItem = function() return true end
local many, row = CombatTranscendModel.CheckQuick(21)
expect("20 floors at once", many == 20 and row and row.floor == 21, many)
step("instant win", function() HandlerCampTower.SendCampTowerQuickChallenge(99, row and row.floor or 21) frames(5) end)
expect("the tower is at 21", floor(99) == 21, floor(99))
expect("used up for today", CombatTranscendModel.CheckQuick(21) == 0, (CombatTranscendModel.CheckQuick(21)))
step("too many", function() HandlerCampTower.SendCampTowerQuickChallenge(99, 41) frames(5) end)
expect("no more than the daily number", floor(99) == 21, floor(99))
CombatTranscendModel.CheckQuickItem = plainItem

-- the Sky tower opens once the four towers are cleared
step("too early", function() HandlerCampTower.SendOpenCamp98Tower() frames(3) end)
expect("Sky stays shut", info().isOpen98Tower == 0, info().isOpen98Tower)
S.tower.camp99, S.tower.camp1, S.tower.camp2, S.tower.camp3 = 1100, 800, 800, 800
step("all cleared", function() UIWindManage.HideWind("WndCampTowerMain") HandlerCampTower.SendRoleCampTowerInfo() frames(3) open("WndCampTowerMain") frames(5) end)
expect("the page offers the flight", shown.WndCampTowerMain.Ctrl_Pass.selectedIndex == 1, shown.WndCampTowerMain.Ctrl_Pass.selectedIndex)
step("fly", function() shown.WndCampTowerMain:OnGoSeniorTowerClick() frames(5) end)
expect("Sky is open", info().isOpen98Tower == 1 and floor(98) == 1100, floor(98))
expect("Sky may be fought", not CampTowerModel.IsAttackMaxFloor(98), CampTowerModel.IsAttackMaxFloor(98))
local first = CampTowerModel.GetCurBuffId()
expect("a buff is there from the start", first > 0, first)
step("Sky page", function() open("WndSeniorCampTower", { baseCamp = ConfigMgr.Get(ConfigData.BaseCampType):GetById(98) }) shown.WndSeniorCampTower:OnListMenuClick(98) frames(5) end)
expect("the page shows floor 1101", shown.WndSeniorCampTower.nCurFloor == 1101, shown.WndSeniorCampTower.nCurFloor)

-- buffs: one free draw a day, then diamonds, five draws in all
step("buff window", function() open("WndCampTowerBuffSelect") frames(3) end)
local seen = {}
for i = 1, 5 do
    step("draw " .. i, function() shown.WndCampTowerBuffSelect:OnBtnRefreshClick() frames(3) end)
    seen[i] = CampTowerModel.GetRefreshBuffId()
    expect("draw " .. i .. " gives a buff", ConfigMgr.Get(ConfigData.BaseCampBuff):GetById(seen[i]) ~= nil and seen[i] ~= first, seen[i])
end
expect("five draws a day", not CampTowerModel.CheckSkyTowerBuffIsCanRefresh(), data:GetCampTowerRefreshBuffTimes())
HandlerCampTower.SendRefreshCampTowerBuff() frames(3)
expect("a sixth draw is refused", CampTowerModel.GetRefreshBuffId() == seen[5], CampTowerModel.GetRefreshBuffId())
step("choose", function() shown.WndCampTowerBuffSelect:OnBtnSelectClick() frames(3) end)
expect("the new buff counts", CampTowerModel.GetCurBuffId() == seen[5] and CampTowerModel.GetRefreshBuffId() == 0, CampTowerModel.GetCurBuffId())
step("Sky fight", function() HandlerCampTower.SendCampTowerChallenge(98, 1101) frames(3) end)
local fight = fights[#fights]
local buff = ConfigMgr.Get(ConfigData.BaseCampBuff):GetById(seen[5])
expect("the buff goes into the fight", fight.kind == BattleType.Camp98Tower and fight.opts and fight.opts.buffs[1].id == (buff and buff.buffId), fight.kind)
step("win", function() api.battles[BattleType.Camp98Tower]({}, true) frames(3) end)
expect("floor 1101 is cleared", floor(98) == 1101, floor(98))
expect("the ranking counts Sky floors", api.towerFloor(99) == 1101, api.towerFloor and api.towerFloor(99))

-- every buff does something in a fight
api.startBattle = start
local C, B, quiet = ConfigMgr.Get(ConfigData.BaseCampBuff), 0, {}
for i = 1, C:GetCount() do
    local c = C:GetByIndex(i)
    local skills, add = api.fightBuffs({ { id = c.buffId } })
    local changed = #skills > 0
    if not changed then
        for camp = 1, 5 do for job = 1, 5 do
            local u = { side = 1, objType = require("Battle/DefineEnum").EUnitType.Hero, camp = camp, profession = job, attrInfo = { hp = 1000, maxHp = 1000, atk = 1000, def = 1000 } }
            add({ u })
            local n = 0
            for k, v in pairs(u.attrInfo) do if v ~= 1000 then n = n + 1 end end
            if n > 0 then changed = true end
        end end
    end
    if not changed then quiet[#quiet + 1] = c.id end
end
expect("every Sky buff has an effect", #quiet == 0, table.concat(quiet, " "))
report("tower")
