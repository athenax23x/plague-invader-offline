-- Best of three or five in the ordinary Arena: one ticket and one reward for the whole series, the team and its gear can
-- change between two rounds but not during one, the opponent's change stays its secret, and closing the app in the middle
-- of a round fights the same round again. What the screens show is in phone_arena.lua.
dofile("crawl.lua")
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    local places = {}
    for i, baseId in ipairs({ 30014, 30015, 30016, 30017, 30018, 30019 }) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 248, lock = 0 }
        if i <= 5 then places[i] = (100 + i) .. "," .. i .. ";" end
    end
    S.formations[100].heroListStr = table.concat(places)
end)
live()
open("WndMainUI")
local api = package.loaded["Offline/Server"].Api
local series, S = api.series, api.save()
local data, tips, fights, results = DataMgr.Get(ArenaData), {}, {}, {}
GlobalFunc.ShowTipWin = function(text) tips[#tips + 1] = tostring(text) end
Event.AddListener("ProtoID_GoToBattle", function(_, r) if r.fightType == BattleType.ENArena then fights[#fights + 1] = api.copy(r) end end)
Event.AddListener("ProtoID_ArenaAttackResult", function(_, r) results[#results + 1] = r end)
api.save().arena = nil
HandlerArena.SendGetArenaAttack() frames(5)

local function attack(i)
    local t = data:GetTargetList()[i]
    HandlerArena.SendArenaAttack(t:RoleId(), t:Rank(), data:GetSelfData():Rank())
    frames(20)
    return t
end
local function over(won) HandlerBattle.SendBattleEndResult(won and 1 or 0, BattleType.ENArena, fightId(BattleType.ENArena)) frames(20) end
local function side(fight, n)
    local list = {}
    for _, u in ipairs(fight.battleHeros) do
        if u.side == n and u.objType == 1 then list[#list + 1] = u end
    end
    return list
end
local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if type(v) ~= "function" and type(v) ~= "userdata" and not same(v, b[k]) then return false, k end end
    for k in pairs(b) do if a[k] == nil then return false, k end end
    return true
end
local function names(fight, n)
    local list = {}
    for _, u in ipairs(side(fight, n)) do list[#list + 1] = tostring(u.baseId or u.heroId or u.id) end
    table.sort(list)
    return table.concat(list, ",")
end
local function purse() return { used = S.arena.used, points = S.arena.points, records = #S.arena.records, rank = S.arena.rank, count = S.stats and S.stats.arena or 0 } end
local function moved(before, key) return purse()[key] - before[key] end

---------------------------------------------------------------- one fight stays as it was
check("one fight is the default", series.length() == 1, series.length())
local before = purse()
attack(#data:GetTargetList())
check("no series for one fight", series.state() == nil, "")
over(false)
check("it pays at once", moved(before, "used") == 1 and moved(before, "points") == 1 and moved(before, "records") == 1, moved(before, "points"))

---------------------------------------------------------------- best of three
series.nextLength()
check("best of three can be chosen", series.length() == 3, series.length())
before = purse()
local own = names(fights[1], 1)
local target = attack(1)
local run = series.state()
check("a series starts", run and run.length == 3 and run.round == 1, run and run.round)
local first = fights[#fights]
check("one ticket is taken", moved(before, "used") == 1, moved(before, "used"))
HandlerArena.SendArenaAttack(data:GetTargetList()[2]:RoleId(), data:GetTargetList()[2]:Rank(), data:GetSelfData():Rank()) frames(10)
check("another opponent has to wait", fights[#fights] == first or same(fights[#fights], first), #fights)
check("and the game says why", tips[#tips] and tips[#tips]:find("Selesaikan dulu", 1, true), tips[#tips])
check("no giving up during a round", series.giveUp() == false, "")
over(true)
check("round one: the score", run.wins == 1 and run.losses == 0 and run.round == 2, series.score(run))
check("round one pays nothing", moved(before, "points") == 0 and moved(before, "records") == 0 and moved(before, "rank") == 0
    and moved(before, "count") == 0 and #results[#results].rewardList == 0, moved(before, "points"))
check("the result carries the score", results[#results].series.on and results[#results].series.score == "1-0", "")

---------------------------------------------------------------- changes between two rounds
local function card()
    data.roleFormationInfo = {}
    local got
    local function heard(_, r) if r.formation then got = r end end
    Event.AddListener("ProtoID_GetRoleFormation", heard)
    HandlerArena.SendGetRoleFormation(target:RoleId(), 101) frames(5)
    Event.RemoveListener("ProtoID_GetRoleFormation", heard)
    local list = {}
    for _, h in ipairs(got and got.heroList or {}) do list[#list + 1] = tostring(h.baseId) end
    table.sort(list)
    return table.concat(list, ",")
end
local met = card()
local places = S.formations[100].heroListStr
S.formations[100].heroListStr = places:gsub("105,5", "106,5")
local pieces = 0
for _, kind in pairs(S.gear) do if type(kind) == "table" then for _ in pairs(kind) do pieces = pieces + 1 end end end
attack(1)
local second = fights[#fights]
check("the next round takes the new team", names(second, 1) ~= own and names(second, 1):find("30019") ~= nil, names(second, 1))
check("no second ticket", moved(before, "used") == 1, moved(before, "used"))
check("the opponent lost and changed its team", names(second, 2) ~= names(first, 2), names(second, 2))
local listed = {}
for id in met:gmatch("%d+") do listed[id] = true end
local old, new = 0, 0
for id in names(first, 2):gmatch("%d+") do if listed[id] then old = old + 1 end end
for id in names(second, 2):gmatch("%d+") do if listed[id] then new = new + 1 end end
check("its card showed the team the player had met", old > new, old .. "/" .. new .. " " .. met .. " | " .. names(first, 2))

---------------------------------------------------------------- the app is closed in the middle of round two
S.formations[100].heroListStr = places                        -- an edit during the round
S.heroes[106].lv = 1
local Save = require "Offline/Save"
check("the save can hold the round", Save.Write(S) == true, "")
local loaded = Save.Load()
S.arena, S.scout = loaded.arena, loaded.scout
run = series.state()
check("the series is in the save", run and run.round == 2 and run.fight and run.fight[1] ~= nil, run and run.round)
attack(1)
local good, where = same(second.battleHeros, fights[#fights].battleHeros)
check("the same round is fought again", good, where)
check("with the same team skills", same(second.formationBuffList, fights[#fights].formationBuffList), "")
check("still one ticket", moved(before, "used") == 1, moved(before, "used"))
S.heroes[106].lv = 248
over(false)
check("one all", run.wins == 1 and run.losses == 1 and run.round == 3, series.score(run))
attack(1)
local third = fights[#fights]
check("after its win the opponent keeps its team", names(third, 2) == names(second, 2), names(third, 2))
check("the edit counts from this round on", names(third, 1) == own, names(third, 1))
over(true)
check("the series is over", series.state() == nil, "")
check("one reward card", #results[#results].rewardList == 1 and results[#results].isWin == true, #results[#results].rewardList)
check("points, log and task once", moved(before, "points") == 2 and moved(before, "records") == 1 and moved(before, "count") == 1,
    moved(before, "points") .. "/" .. moved(before, "records") .. "/" .. moved(before, "count"))
check("the place is taken", S.arena.rank == target:Rank(), S.arena.rank)
local after, answers = purse(), #results
over(true)
HandlerArena.SendArenaAttackResult(fightId(BattleType.ENArena)) frames(5)
check("nothing is paid twice", same(after, purse()) , "")
local now = 0
for _, kind in pairs(S.gear) do if type(kind) == "table" then for _ in pairs(kind) do now = now + 1 end end end
check("no gear was made or lost", now == pieces, now .. "/" .. pieces)

---------------------------------------------------------------- lost, given up, over midnight, skipped
before = purse()
attack(1) over(false) attack(1) over(false)
check("two losses end it", series.state() == nil and results[#results].isWin == false and #results[#results].rewardList == 0, "")
check("a lost series pays one point", moved(before, "points") == 1 and moved(before, "used") == 1 and moved(before, "rank") == 0, moved(before, "points"))
series.nextLength()
check("best of five can be chosen", series.length() == 5, series.length())
before = purse()
attack(1) over(true) attack(1) over(true)
check("two wins of five are not enough", series.state() and series.state().wins == 2, "")
local kept = api.copy(S.scout.teams["series" .. series.state().team])
S.scout.day = "20000101"
api.botTeams(series.state().id, 1)
check("what the opponent knows lasts over midnight", kept and same(kept, S.scout.teams["series" .. series.state().team]), "")
check("giving up works between two rounds", series.giveUp() == true and series.state() == nil, "")
check("and is one lost series", moved(before, "points") == 1 and moved(before, "records") == 1, moved(before, "points"))
check("only once", series.giveUp() == false and moved(before, "points") == 1, "")
before = purse()
for _ = 1, 5 do
    if not series.state() and moved(before, "used") > 0 then break end
    Battlefield:Instance():DestroyBattleFileZone(fightId(BattleType.ENArena))          -- as closing the result window does
    attack(1)
    data:ClearAttackResult()
    HandlerArena.SendArenaAttackResult(fightId(BattleType.ENArena)) frames(10)
end
check("skipped rounds count too", series.state() == nil and moved(before, "records") == 1 and moved(before, "used") == 1, moved(before, "records"))
series.nextLength()
check("back to one fight", series.length() == 1, series.length())

report("series")
