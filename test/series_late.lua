-- A result of round one that arrives while round two is being fought: it belongs to a fight that is over and may not
-- settle, close or pay anything. The same for one that arrives twice, at once or later, by either of the two requests a
-- fight can end with.
dofile("crawl.lua")
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    local places = {}
    for i, baseId in ipairs({ 30014, 30015, 30016, 30017, 30018 }) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 248, lock = 0 }
        places[i] = (100 + i) .. "," .. i .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
end)
live()
open("WndMainUI")
local api = package.loaded["Offline/Server"].Api
local series, S = api.series, api.save()
S.arena = nil
local data, results, overs = DataMgr.Get(ArenaData), {}, 0
Event.AddListener("ProtoID_ArenaAttackResult", function(code, r) if code == 1 then results[#results + 1] = r end end)
WindEvent.AddListener(HandlerBattle.WND_EVENT_BATTLEPLAYBACK_OVER, function() overs = overs + 1 end)
HandlerArena.SendGetArenaAttack() frames(5)

local function attack()
    local t, run = data:GetTargetList()[1], series.state()
    HandlerArena.SendArenaAttack(run and -run.id or t:RoleId(), run and run.rank or t:Rank(), data:GetSelfData():Rank())
    frames(20)
    return fightId(BattleType.ENArena)
end
local function ended(won, id) HandlerBattle.SendBattleEndResult(won and 1 or 0, BattleType.ENArena, id) end
local function asked(id) HandlerArena.SendArenaAttackResult(id) end
local function state()
    local run, a = series.state(), S.arena
    return (run and series.score(run) .. " r" .. run.round .. (run.fight and " fighting" or "") or "none")
        .. string.format(" used %d points %d rank %d records %d results %d windows %d", a.used, a.points, a.rank, #a.records, #results, overs)
end
local function unchanged(name, fn)
    local before = state()
    fn() frames(10)
    check(name, state() == before, before .. " -> " .. state())
end

for _, length in ipairs({ 1, 3, 5 }) do
    while series.length() ~= length do series.nextLength() end
    local name = "BO" .. length .. ": "
    local first = attack()
    check(name .. "the fight has a number, the window knows it", first > 0 and UIWindManage.GetWind("WndBattleFighting")._bfId == first,
        UIWindManage.GetWind("WndBattleFighting")._bfId)
    ended(true, first) ended(true, first) frames(10)          -- twice at once
    local after = state()
    unchanged(name .. "the same end later", function() ended(false, first) end)
    unchanged(name .. "asked again later", function() asked(first) end)
    if length > 1 then
        local run = series.state()
        check(name .. "one round is counted once", run.wins == 1 and run.losses == 0 and run.round == 2, after)
        -- in the frame round two is asked for, and when it is on the screen
        local before = state()
        HandlerArena.SendArenaAttack(-run.id, run.rank, data:GetSelfData():Rank())
        ended(false, first) asked(first) frames(20)
        check(name .. "round one ends again while round two loads", state() == before:gsub("r2 ", "r2 fighting "), before .. " -> " .. state())
        local second = fightId(BattleType.ENArena)
        check(name .. "round two is on the screen", second > first and Battlefield:Instance():GetBFZone(second) ~= nil, second)
        unchanged(name .. "round one is lost late", function() ended(false, first) end)
        unchanged(name .. "round one is won late", function() ended(true, first) end)
        unchanged(name .. "round one is asked for late", function() asked(first) end)
        check(name .. "nothing old is shown for round two", next(data:GetAttackResult() or {}) == nil, "")
        -- cut off and fought again: the same round under another number, which counts once whichever of the two ends
        Battlefield:Instance():DestroyBattleFileZone(second)
        local again = attack()
        check(name .. "the round is fought again", again > second, again)
        unchanged(name .. "round one is lost late again", function() ended(false, first) asked(first) end)
        ended(false, second) ended(false, again) frames(10)
        check(name .. "round two itself counts", run.wins == 1 and run.losses == 1 and run.round == 3, state())
        unchanged(name .. "round two twice", function() ended(false, again) asked(again) ended(true, second) end)
        for _ = 1, 6 do if series.state() then ended(true, attack()) frames(10) end end
        check(name .. "it ends with one record", #S.arena.records == (length == 3 and 2 or 3), #S.arena.records)
    else
        check(name .. "one record", #S.arena.records == 1 and S.arena.points == 2, after)
    end
    check(name .. "one ticket", S.arena.used == (length == 1 and 1 or length == 3 and 2 or 3), S.arena.used)
    unchanged(name .. "after the last round", function() ended(true, first) asked(first) end)
end

-- what a won battle fills up besides the Arena is not filled by an old one either
local filled = 0
api.onPlay[#api.onPlay + 1] = function(points) filled = filled + points end
local old = attack()
ended(true, old) frames(10)
filled = 0
ended(true, old) frames(10)
check("an old win fills nothing", filled == 0, filled)

report("series_late")
