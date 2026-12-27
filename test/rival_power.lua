-- How strong opponents are in every mode against other players, for a player far above the point where the bound counts:
-- the power on the lists, on the cards and in the fight lies between the player's own and 2 million more. A hero taken
-- out for a moment does not change them, new opponents do, and a round keeps the opponent it began with.
dofile("crawl.lua")
local MORE = 2000000
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    for i, baseId in ipairs({ 30014, 30015, 30016, 30017, 30018, 30019, 10014, 10015, 10016, 10017, 20014, 20015, 20016, 20017, 20018 }) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 248, lock = 0 }
    end
    for team, kind in ipairs({ 100, FORMATION_LOG_TYPE.pinnacleArenaTwo, FORMATION_LOG_TYPE.PinnacleArenaThree }) do
        local places = {}
        for i = 1, 5 do places[i] = (100 + (team - 1) * 5 + i) .. "," .. i .. ";" end
        S.formations[kind] = { type = kind, heroListStr = table.concat(places) }
    end
end)
live()
open("WndMainUI")
local api = package.loaded["Offline/Server"].Api
local S, DefineEnum = api.save(), require("Battle/DefineEnum")
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
-- every hero 40 times as strong, so that a team stands where the owner's does
local TIMES = tonumber(arg[1]) or 40
local base = api.heroRecord
local whole = api.wholePower
api.wholePower = function(kind) local all, heroes = whole(kind) return all * TIMES, heroes * TIMES end
local own = math.floor((api.wholePower(FORMATION_LOG_TYPE.Attack)))
check("the player is above the point where the bound counts", own > 42857143, own)
print(string.format("the player's team: %.0f", own))

local fights, cards, answer = {}, {}, {}
local start = api.startBattle
api.startBattle = function(kind, zone, team, opts) fights[#fights + 1] = { kind = kind, team = team, opts = opts } return start(kind, zone, team, opts) end
local sent = {}
Event.AddListener("ProtoID_GoToBattle", function(_, r) sent[#sent + 1] = api.copy(r) end)
Event.AddListener("ProtoID_GetRoleFormation", function(_, r) if r.formation then cards[r.formation.type] = r end end)
for _, name in ipairs({ "ProtoID_newMatchCrossArena", "ProtoID_MatchingSkyArena", "ProtoID_ChampionRoleInfo", "ProtoID_ArenaAllRank" }) do
    Event.AddListener(name, function(_, r) answer[name] = r end)
end
local function inside(power, P) return power == math.floor(power) and power >= P and power <= P + MORE end
local function band(name, power, P) check(string.format("%s: %.0f over the player", name, power - P), inside(power, P), power .. " of " .. P) end
-- heroes, vehicle and Behemoth of a card together; each of them is rounded down
local function parts(card)
    local sum = 0
    for _, h in ipairs(card.heroList) do sum = sum + h.power end
    for _, c in ipairs(card.carrierList or {}) do sum = sum + (tonumber(c.power) or 0) * TIMES end
    return sum
end
local function strength(units, side, kind)
    local hp, atk = 0, 0
    for _, u in ipairs(units) do if u.side == side and u.objType == kind then hp, atk = hp + u.attrInfo.hp, atk + u.attrInfo.atk end end
    return math.sqrt(hp) * math.sqrt(atk)
end
-- What a fight really brings, without what the line-ups add. Watches and passive skills of both sides count in it: they are not
-- part of the power of either.
local function real(name, units, power, P)
    local function worth(side)
        local list = {}
        for _, u in ipairs(units) do if u.side == side and u.objType == DefineEnum.EUnitType.Hero then list[#list + 1] = u end end
        local made = api.lineup(list)
        return (1 + made.faction) * (1 - 0.05 * #made.lack)
    end
    local heroes = strength(units, 2, DefineEnum.EUnitType.Hero) / worth(2) / (strength(units, 1, DefineEnum.EUnitType.Hero) / worth(1))
    check(name .. ": its heroes are as strong as its power says", heroes > power / P * 0.95 and heroes < power / P * 1.18, heroes .. " for " .. power / P)
    local mine, theirs = strength(units, 1, DefineEnum.EUnitType.Carrier) / worth(1), strength(units, 2, DefineEnum.EUnitType.Carrier)
    if mine > 0 then check(name .. ": so is its vehicle", math.abs(theirs / mine - power / P) < 0.002, theirs / mine .. " for " .. power / P) end
end

---------------------------------------------------------------- the Arena
S.arena = nil
HandlerArena.SendRefreshArenaAttack() frames(5)
local data = DataMgr.Get(ArenaData)
local listed = {}
for i, t in ipairs(data:GetTargetList()) do listed[i] = t:Power() band("arena offer " .. i, t:Power(), own) end
HandlerServer.SendClientCall(netEventIDs.ProtoID_ArenaAllRank, "minRank", 1, "maxRank", 60) frames(5)
local fine = true
for _, r in ipairs(answer.ProtoID_ArenaAllRank.fixedList) do fine = fine and inside(r.power, own) end
check("everyone on the ladder", fine and #answer.ProtoID_ArenaAllRank.fixedList == 60, #answer.ProtoID_ArenaAllRank.fixedList)
HandlerArena.SendGetRoleFormation(data:GetTargetList()[1]:RoleId(), 101) frames(5)
check("the card has the power of the list", cards[101].formation.power == listed[1] and cards[101].roleInfo.power == listed[1], cards[101].formation.power)

-- a hero is taken out and put back
local kept = S.formations[100].heroListStr
S.formations[100].heroListStr = kept:gsub("105,5;", "")
local less = math.floor((api.wholePower(FORMATION_LOG_TYPE.Attack)))
HandlerArena.SendGetArenaAttack() frames(5)
local same = less < own
for i, t in ipairs(data:GetTargetList()) do same = same and t:Power() == listed[i] end
check("a hero taken out for a moment changes nobody", same, less)
local function attack()
    Battlefield:Instance():DestroyBattleFileZone(fightId(BattleType.ENArena))
    local run, t = api.series.state(), data:GetTargetList()[1]
    HandlerArena.SendArenaAttack(run and -run.id or t:RoleId(), run and run.rank or t:Rank(), data:GetSelfData():Rank())
    frames(20)
    return fights[#fights], sent[#sent]
end
local function over(won) HandlerBattle.SendBattleEndResult(won and 1 or 0, BattleType.ENArena, fightId(BattleType.ENArena)) frames(10) end
local fight, r = attack()
real("arena with four heroes", r.battleHeros, listed[1], less)
over(false)
check("the log has the power of the list", S.arena.records[1].power == listed[1], S.arena.records[1].power)
HandlerArena.SendRefreshArenaAttack() frames(5)
for i, t in ipairs(data:GetTargetList()) do band("new opponents answer the smaller team, " .. i, t:Power(), less) end
S.formations[100].heroListStr = kept
HandlerArena.SendGetArenaAttack() frames(5)
for i, t in ipairs(data:GetTargetList()) do band("a stronger team is answered at once, " .. i, t:Power(), own) end
fight, r = attack()
real("arena", r.battleHeros, data:GetTargetList()[1]:Power(), own)
over(false)

---------------------------------------------------------------- a series: the round keeps its opponent, the next one is matched again
api.series.nextLength()
attack()
local run = api.series.state()
local power = run.power
band("round one", power, own)
TIMES = TIMES * 1.2          -- gear put on during the round
local more = math.floor((api.wholePower(FORMATION_LOG_TYPE.Attack)))
api.robotCard(run.id, 101)
over(true)
check("round one kept its opponent", run.power == power, run.power)
attack()
band("round two answers the stronger team", run.power, more)
over(true)
check("the series is over with the last opponent's power", S.arena.records[1].power == run.power, S.arena.records[1].power)
-- a series that began before this build kept a share instead
api.series.giveUp()
attack()
run = api.series.state()
run.edge, run.share, run.fight, run.power = nil, 157 / 150, nil, nil
attack()
band("a series from an older save", run.power, more)
check("the hardest of it is 2 million", run.power >= more + MORE - 1, run.power - more)
over(false) api.series.giveUp()
own = more

---------------------------------------------------------------- three teams: the bound is for all of them together
for _, mode in ipairs({ { "Pinnacle Arena", PinnacleArenaModel.FormationList, HandlerPinnacleArena.SendMatch, "ProtoID_newMatchCrossArena" } }) do
    local P = 0
    for _, kind in ipairs(mode[2]) do P = P + math.floor((api.wholePower(kind))) end
    for try = 1, 6 do
        mode[3]() frames(3)
        local r = answer[mode[4]]
        band(mode[1] .. " " .. try, r.randomList[1].power, P)
        local sum = 0
        for _, kind in ipairs(mode[2]) do
            HandlerChat.SendGetRoleFormation(r.targetId, kind) frames(2)
            sum = sum + cards[kind].power
        end
        check("its three cards add up to the point", sum == r.randomList[1].power, sum - r.randomList[1].power)
    end
end
api.H.ProtoID_MatchingSkyArena() frames(3)
local sky, P, sum = answer.ProtoID_MatchingSkyArena, 0, 0
for _, kind in ipairs({ FORMATION_LOG_TYPE.SkyArenaOne, FORMATION_LOG_TYPE.SkyArenaTwo, FORMATION_LOG_TYPE.SkyArenaThree }) do P = P + math.floor((api.wholePower(kind))) end
for _, f in ipairs(sky.formationInfoList) do sum = sum + f.power end
band("3v3 Arena", sky.targetInfo.power, P)
check("its three teams add up to the point", sum == sky.targetInfo.power, sum - sky.targetInfo.power)
api.H.ProtoID_SkyArenaBattle({ targetId = sky.targetInfo.roleId }) frames(3)
local each = {}
for i = #sent - 2, #sent do each[#each + 1] = sent[i] end
for i, one in ipairs(each) do real("3v3 round " .. i, one.battleHeros, sky.targetInfo.power, P) end

---------------------------------------------------------------- Polar March and the Championship
api.H.ProtoID_CampaignSetDifficulty({ difficulty = 4 }) frames(3)
local stage = answer.ProtoID_ChampionRoleInfo.roleCampaignNodeList
P = math.floor((api.wholePower(140)))
for node = 1, 4 do for slot = 1, 3 do band("march " .. node .. "-" .. slot, stage[node]["target" .. slot .. "Power"], P) end end
api.H.ProtoID_ChampionChallenge({ nodeId = stage[1].baseId, fightIndex = 1, formationType = 140 }) frames(3)
fight = fights[#fights]
check("march: the fight has the power of the page", math.abs(fight.opts.share * P - stage[1].target1Power) < 1, fight.opts.share * P)
api.startCup() frames(3)
fight = fights[#fights]
P = math.floor((api.wholePower(FORMATION_LOG_TYPE.ChampionBattle)))
check("championship", fight.kind == BattleType.EChampione and fight.opts.share >= 1 and fight.opts.share * P <= P + MORE + 0.5, fight.opts.share * P - P)

report("rival_power")
