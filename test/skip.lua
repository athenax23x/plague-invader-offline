-- The skip button: a fight that the strengths of the two teams do not give to the player is not decided by them. It
-- plays itself out fast and what happens counts; a fight the player surely wins still ends at once.
dofile("crawl.lua")
dofile("world.lua")
local TEAM = { 10019, 20019, 30019, 40006, 50006 }      -- five factions and no one in front: the strengths say "weaker"
local WHOLE = { 30014, 30015, 30016, 30017, 30018 }     -- one faction, every role: the strengths say "stronger"
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    for i, baseId in ipairs(TEAM) do S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 248, lock = 0 } end
    for i, baseId in ipairs(WHOLE) do S.heroes[110 + i] = { id = 110 + i, baseId = baseId, star = 13, lv = 248, lock = 0 } end
end)
local shown = live()
open("WndMainUI")
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end

-- puts five of the heroes above into the team the arena fights with
local function field_team(first)
    local places = {}
    for pos = 1, 5 do places[pos] = (first + pos) .. "," .. pos .. ";" end
    S.formations[100].heroListStr = table.concat(places)
    S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = table.concat(places) }
    api.roleRecord()      -- the power the list is made from
end
field_team(100)

local sent, result
Event.AddListener("ProtoID_GoToBattle", function(_, r) sent = r end)
Event.AddListener("ProtoID_ArenaAttackResult", function(_, r) result = r end)
open("ArenaMain")
step("arena tab", function() UIWindManage.GetWind("ArenaMain"):OnListMenuClick(ARENA_TAB.Arena) end)
local data = DataMgr.Get(ArenaData)
local field = Battlefield:Instance()
check("six opponents in the arena list", data:GetTargetList() and #data:GetTargetList() == 6, "")
local function challenge(index)
    local target, me = data:GetTargetList()[index], data:GetSelfData()
    sent, result = nil, nil
    math.randomseed(index)
    step("attack " .. index, function() HandlerArena.SendArenaAttack(target:RoleId(), target:Rank(), me:Rank()) end, 20)
    return target
end
-- lets the battle engine run until the result is there; returns the seconds it took
local function playOut(limit) return play(limit, function() return result ~= nil end) end
local function close()
    play(5, function() return shown.WndBattleSettlement ~= nil end)
    step("close the result", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
    play(3)
end

challenge(1)      -- the hardest offered opponent: the first of the list
-- skip: the strengths alone say this fight is lost, so it has to be fought
step("skip the hardest", function() shown.WndBattleFighting:OnPassClick({ sender = shown.WndBattleFighting.btnPass }) end, 5)
check("a skip that the strengths call lost does not end the fight at once", result == nil, result and result.isWin)
check("it runs fast", field:GetTimeScale() >= 4, field:GetTimeScale())
check("and on its own", GameMain:Instance():SkillTag() == 2, GameMain:Instance():SkillTag())
Time:SetDeltaTime(0.1, 0.1)      -- the longest frame the engine counts
check("a slow frame is no longer a step than the engine's own longest", field:BattleDeltaTime() <= 0.2001, field:BattleDeltaTime())
local took = playOut(120)
check("it is played to its end", result ~= nil, took)
print(string.format("the rushed fight took %.1f s", took))
local ended = DataMgr.Get(BattleRecordData):GetClientReport(sent.bfId, 1)
check("what happened in the fight counts", result and ended and result.isWin == (tonumber(ended.iResult) == 1),
    result and tostring(result.isWin) .. " " .. tostring(ended and ended.iResult))
close()

-- a fight the strengths clearly give to the player: the skip button answers at once, as before
field_team(110)
local easiest = #data:GetTargetList()
local matched = api.matched
api.matched = function() return 1, 0.5 end          -- opponents are always above the player; this one is made weak
challenge(easiest)
api.matched = matched
step("skip the easiest", function() shown.WndBattleFighting:OnPassClick({ sender = shown.WndBattleFighting.btnPass }) end, 5)
check("a skip that is surely won ends the fight at once", result and result.isWin == true, result and result.isWin)
close()
check("the speed is back to normal", field:GetTimeScale() <= 2, field:GetTimeScale())

worldErrors(5)
report("skip")
