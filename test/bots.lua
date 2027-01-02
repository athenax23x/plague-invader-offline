-- Opponents grow with the player, always a little above and never by more than 2 million, measured on the whole team (heroes, vehicle, Behemoth). Their heroes are awakened, fully ascended, at the highest level and in
-- raised armour and watches; their line-up answers the player's factions. tough.lua covers the fight itself.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 1, 90
    S.heroes, S.nextHeroId = {}, 110
    local places = {}
    for pos, baseId in ipairs({ 30014, 40002, 50004, 40003, 10014 }) do
        S.heroes[100 + pos] = { id = 100 + pos, baseId = baseId, star = 9, lv = 150, lock = 0 }
        places[pos] = (100 + pos) .. "," .. pos .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
end)
live()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. " (" .. tostring(value) .. ")") end
local data = DataMgr.Get(ArenaData)
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

local before = { count(S.heroes), S.gear and count(S.gear.rune) or 0, S.gear and count(S.gear.equip) or 0 }
api.roleRecord()
local mine, heroPart = api.wholePower(100)
local LOW, HIGH = 151 / 150, 157 / 150
local function within(share) return share >= LOW - 0.0001 and share <= HIGH + 0.0001 end
local edge = api.botEdge
check("the last place is near a seventh of what they may have more", edge(api.botGap(5000, 5000), 7) >= 1 / 7 and edge(api.botGap(5000, 5000), 7) < 2 / 7,
    edge(api.botGap(5000, 5000), 7))
check("the top ten are the strongest", api.botGap(10, 5000) == 0 and api.botGap(1, 5000) == 0, "")
local least, most, all = 2, 0, true
for gap = 0, 5 do for id = 1, 50 do all = all and edge(gap, id) >= 1 / 7 and edge(gap, id) <= 1 end end
for id = 1, 50 do least, most = math.min(least, edge(0, id)), math.max(most, edge(0, id)) end
check("every level and every bot stays between a seventh and all of it", all, "")
check("the strongest have five sevenths or more", least >= 5 / 7 and most > least, least .. " " .. most)
-- the owner's bound, on whole numbers: P up to P + 2,000,000, both included
for _, own in ipairs({ 0, 1, 999, 1000000, 42857142, 42857143, 150000000, 180000000, 185000000, 185000000.7, 1000000000 }) do
    local P, low, high, whole = math.floor(own), math.huge, 0, true
    for gap = 0, 5 do
        for id = 1, 60 do
            local power = api.rivalPower(own, edge(gap, id))
            low, high, whole = math.min(low, power), math.max(high, power), whole and power == math.floor(power)
        end
    end
    check(string.format("a player with %.1f meets %.0f to %.0f", own, low, high), whole and low >= P and high <= P + 2000000, high - P)
    check("the top of it is reached, not passed", P < 42857143 or api.rivalPower(own, 1) == P + 2000000, api.rivalPower(own, 1) - P)
end
check("180 million meet 180 to 182", api.rivalPower(180000000, 0) == 180000000 and api.rivalPower(180000000, 1) == 182000000, "")
check("a wrong edge changes nothing of that", api.rivalPower(180000000, 9) == 182000000 and api.rivalPower(180000000, -9) == 180000000, "")
local falling, last = true, 2
for place = 1, 5000 do
    local share = edge(api.botGap(place, 5000))
    if share > last then falling = false end
    last = share
end
check("strength only rises on the way up", falling, last)
step("ranking", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_ArenaAllRank, "minRank", 1, "maxRank", 20) end)
step("targets", function() HandlerArena.SendGetArenaAttack() end)
local offered, steps, previous = data:GetTargetList(), {}, 2
for i, target in ipairs(offered) do
    local share = target:Power() / mine
    steps[i] = string.format("%.3f", share)
    check("offer " .. i .. " is between 151 and 157, none above the one before", within(share) and share <= previous + 0.0001, steps[i])
    previous = share
end
check("six opponents to choose from", #offered == 6, table.concat(steps, " "))

-- the card of an opponent
local seen
local listener = function(_, result) seen = result or _ end
WindEvent.AddListener(HandlerChat.WND_EVENT_ROLE_FORMATION_INFO, function(...) for _, v in ipairs({ ... }) do if type(v) == "table" and v.formation then seen = v end end end)
step("look at the first", function() HandlerChat.SendGetRoleFormation(-1, FORMATION_LOG_TYPE.Attack) end)
check("the card shows five heroes", seen and #seen.heroList == 5, seen and #seen.heroList)
local BASE = ConfigMgr.Get(ConfigData.BaseHero)
local full, sum = true, 0
for _, r in ipairs(seen and seen.heroList or {}) do
    if r.star ~= BASE:GetById(r.baseId).maxStar or r.heroLv < 240 then full = false end
    sum = sum + r.power
end
check("their heroes are fully ascended at the highest level", full, "")
-- the card carries the power the list shows for that place; its heroes carry the heroes' part of it
check("their heroes are stronger than the player's", sum / heroPart > LOW - 0.001 and sum / heroPart < HIGH + 0.001, sum / heroPart)
check("same heroes every time", api.botTeams(1, 0)[1][1].hero.baseId == api.botTeams(1, 0)[1][1].hero.baseId, "")

-- the roles and factions each way of building brings
local function made(team)
    local heroes = {}
    for _, m in ipairs(team) do
        local r = BASE:GetById(m.hero.baseId)
        heroes[#heroes + 1] = { profession = r.profession, camp = r.camp }
    end
    local camps, most = {}, 0
    for _, h in ipairs(heroes) do camps[h.camp] = (camps[h.camp] or 0) + 1 most = math.max(most, camps[h.camp]) end
    return api.lineup(heroes), most
end
local dressed, developed = true, true
local teams, full, biggest, faction = {}, 0, 0, 0
for id = 1, 8 do
    local names = {}
    for _, m in ipairs(api.botTeams(id, 0)[1]) do
        names[#names + 1] = m.hero.baseId
        local r = m.record
        if m.hero.star ~= BASE:GetById(m.hero.baseId).maxStar or (r.awakeningTimes or 0) < 3 then developed = false end
        for slot = 1, 6 do if (r["equip" .. slot] or 0) == 0 then dressed = false end end
    end
    teams[table.concat(names, " ")] = true
    local lineup, most = made(api.botTeams(id, 0)[1])
    if #names == 5 and #lineup.lack == 0 then full = full + 1 end
    biggest, faction = biggest + most, faction + lineup.faction
end
check("different teams", count(teams) >= 5, count(teams))
check("every role in every team", full == 8, full)
check("most of each team is of one answering faction", biggest == 28, biggest)
local plus = 0
for id = 1, 8 do
    local n = 0
    for _, m in ipairs(api.botTeams(id, 0)[1]) do if BASE:GetById(m.hero.baseId).quality1 >= 5 then n = n + 1 end end
    plus = math.max(plus, n)
end
check("never more than two SSS+ in a team", plus == 2, plus)
check("the biggest faction bonus on average", faction / 8 > 0.12, faction / 8)
check("awakened and fully ascended", developed, "")
check("armour and both watches on everyone", dressed, "")
local lowest = 9
for id = 1, 40 do
    for _, team in ipairs(api.botTeams(id, id % 6, 3)) do
        for _, m in ipairs(team) do lowest = math.min(lowest, BASE:GetById(m.hero.baseId).quality1) end
    end
end
check("no opponent brings a hero below SSS", lowest == 4, lowest)
local complete = true
for id = 1, 8 do
    local met = {}
    for _, team in ipairs(api.botTeams(id, 0, 3)) do for _, m in ipairs(team) do met[m.hero.baseId] = true end end
    if count(met) ~= 15 then complete = false end
end
check("three teams of any bot, no hero twice", complete, "")
local three, seen3, twice = api.botTeams(7, 0, 3), {}, false
for _, team in ipairs(three) do for _, m in ipairs(team) do twice = twice or seen3[m.hero.baseId] seen3[m.hero.baseId] = true end end
check("three teams for the bigger arenas, no hero twice", count(seen3) == 15 and not twice, count(seen3))
check("nothing of it stays in the save", count(S.heroes) == before[1] and count(S.gear.rune) == before[2]
    and count(S.gear.equip) == before[3], count(S.heroes) .. " " .. count(S.gear.rune))

-- in the fight
local fighters
Event.AddListener("ProtoID_GoToBattle", function(_, result) fighters = result.battleHeros end)
local DefineEnum = require("Battle/DefineEnum")
local function strength(side)
    local hp, atk, n = 0, 0, 0
    for _, u in ipairs(fighters or {}) do
        if u.side == side and u.objType == DefineEnum.EUnitType.Hero then
            hp, atk, n = hp + (u.attrInfo.hp or 0), atk + (u.attrInfo.atk or 0), n + 1
        end
    end
    return math.sqrt(hp) * math.sqrt(atk), n
end
-- what the line-up of a side is worth: faction bonus, and what a missing role costs
local function worth(side)
    local heroes = {}
    for _, u in ipairs(fighters or {}) do
        if u.side == side and u.objType == DefineEnum.EUnitType.Hero then heroes[#heroes + 1] = u end
    end
    local lineup = api.lineup(heroes)
    return (1 + lineup.faction) * (1 - 0.05 * #lineup.lack)
end
for i = 1, 6, 5 do
    local target = data:GetTargetList()[i]
    local wanted = target:Power() / mine
    step("attack offer " .. i, function() HandlerArena.SendArenaAttack(target:RoleId(), target:Rank(), S.arena.rank) end)
    local me, them, n = strength(1), strength(2)
    check("offer " .. i .. ": five heroes", n == 5, n)
    -- The heroes carry their line-up on top of the value, and their watches add life and attack to it as the
    -- player's do: up to 28% and 8%.
    local expected = wanted * worth(2) / worth(1)
    local above = them / me / expected
    check("offer " .. i .. ": strength of the heroes in the fight", above > 0.98 and above < math.sqrt(1.28 * 1.08) + 0.02,
        them / me .. " " .. expected)
    step("over", function() HandlerBattle.SendBattleEndResult(0, BattleType.ENArena, fightId(BattleType.ENArena)) end)
end
report("bots")
