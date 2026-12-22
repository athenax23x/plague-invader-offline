-- The mecha's ultimate in a real fight: by hand (with its movie: watched, skipped or paused) and on automatic.
-- Optional arguments: mecha rank 1-5, hand|auto, watch|skip|pause. Without arguments a few of them are run.
dofile("crawl.lua")
dofile("world.lua")
arg = arg or {}
local rank, how, movie = tonumber(arg[1]) or 5, arg[2] or "hand", arg[3] or "watch"
math.randomseed(1)
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    S.heroes, S.nextHeroId = {}, 110
    local list = {}
    for pos, baseId in ipairs({ 30014, 40002, 50004, 40003, 50006 }) do
        S.heroes[100 + pos] = { id = 100 + pos, baseId = baseId, star = 6, lv = 60, lock = 0 }
        list[pos] = (100 + pos) .. "," .. pos .. ";"
    end
    S.formations[100].heroListStr = table.concat(list)
    S.carrier = { level = 100, star = 3, evolveRank = rank, smallGrade = 0, transformRank = 1, gemLv = 0, skinId = 0,
        carPoint = 0, taskGroup = 1, claimed = {}, skins = {} }
end)
local shown = live()
open("WndMainUI")
LOGS = {}
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local field = Battlefield:Instance()
CampTowerModel.SetCampType(99)
HandlerCampTower.SendCampTowerChallenge(99, 1)
local function zone() return field:GetBFZone(field:GetBattlefiledID(BattleType.EMainTower)) end
play(20, function() return zone() and zone()._bfZoneState == 5 end)
local z = zone()
local leader = z and z._attackerTeam and z._attackerTeam._teamLeader
expect("the mecha is in the fight", leader and leader:GetBaseCfgID() == 1000 + rank, leader and leader:GetBaseCfgID())
if not leader then return report("mecha") end
-- enemies that never die
for _, u in pairs(z._curTargetTeam._tbUnits) do u:SetParam("hpBase", 1e9) u:SetParam("hp", 1e9) end
local skills = leader:GetSkillMgr()
local bar = leader:GetParam("curMp")
play(3)
expect("its energy fills up", leader:GetParam("curMp") > bar, leader:GetParam("curMp"))

-- a phone that shows the movie, and a full energy bar
PlayerPrefsModel.GetBattleShowCarrier = function() return 1 end
field.IsLowFps = function() return false end
GameMain:Instance():SetSkillTag(how == "auto" and 2 or 0)
local function full() leader:SetParam("curMp", leader:GetParam("maxMp")) skills:SetIsFullMp(true) end
for round = 1, 2 do
    full()
    local clips, before = WORLD.clips or 0, WORLD.time
    if how == "hand" then
        -- what a tap on the mecha does (BaseBFZone:OnClick)
        step("tap the mecha", function()
            leader:EnterFsm(require("Battle.DefineEnum").EFsmType.EIdleFsm)
            skills:SetSkillTag(true)
        end, 0)
    end
    local function used() return leader:GetParam("curMp") < leader:GetParam("maxMp") / 2 end
    play(15, used)
    expect("ultimate " .. round .. " is fired", used(), string.format("%.1f s", WORLD.time - before))
    if how == "hand" then
        play(5, function() return (WORLD.clips or 0) > clips end)
        expect("movie " .. round .. " starts", (WORLD.clips or 0) > clips, WORLD.clips)
        play(0.3)
        local wnd = shown.WndBattleFighting
        if movie == "skip" then step("skip the movie", function() wnd:OnSkillShowSkip() end, 0) end
        if movie == "pause" then
            step("pause", function() wnd:OnBtnPauseClick() end, 0)
            play(1)
            if shown.WndBattlePause then step("resume", function() shown.WndBattlePause:OnBtnContinueClick() end, 0) end
        end
    end
    play(15, function() return not z._pauseMgr:CarrierShow() and not field:IsPause() end)
    expect("fight goes on after ultimate " .. round, not z._pauseMgr:CarrierShow() and not field:IsPause(), field:IsPause())
    local clock = z._battleTime
    play(8)
    expect("its clock runs", z._battleTime < clock, z._battleTime)
end
worldErrors(3)
report("mecha")
