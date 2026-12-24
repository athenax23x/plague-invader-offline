-- Opponents grow with the player. The arena always offers six: from five steps below the player (one hero level, one
-- ascension and 5% of strength each) up to an equal or slightly stronger one. Every level has eight teams: one
-- of each faction and two of the strongest with another one, in a whole set and two watches that nobody has improved.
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
local mine = api.roleRecord().power
check("the last place is five steps weaker", math.abs(api.botShare(api.botGap(5000, 5000)) - 0.75) < 0.001, api.botShare(api.botGap(5000, 5000)))
check("the top ten are equals", api.botGap(10, 5000) == 0 and api.botGap(1, 5000) == 0, "")
local least, most = 2, 0
for id = 1, 50 do least, most = math.min(least, api.botShare(0, id)), math.max(most, api.botShare(0, id)) end
check("an equal is as strong or up to 5% stronger", least == 1 and math.abs(most - 1.05) < 0.001, least .. " " .. most)
local falling, last = true, 2
for place = 1, 5000 do
    local share = api.botShare(api.botGap(place, 5000))
    if share > last then falling = false end
    last = share
end
check("strength only rises on the way up", falling, last)
step("ranking", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_ArenaAllRank, "minRank", 1, "maxRank", 20) end)
step("targets", function() HandlerArena.SendGetArenaAttack() end)
local offered, steps = data:GetTargetList(), {}
for i, target in ipairs(offered) do
    local gap = i - 1
    steps[i] = string.format("%.2f/%d", target:Power() / mine, target:Lv())
    check("offer " .. i .. " stands " .. gap .. " below", target:Lv() == S.roleLevel - gap and (gap == 0
        and target:Power() >= mine - 1 and target:Power() <= mine * 1.051 or gap > 0 and math.abs(target:Power() / mine - 1 + gap * 0.05) < 0.001), steps[i])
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
    if r.star ~= 9 or r.heroLv ~= 150 then full = false end
    sum = sum + r.power
end
check("an equal has the player's hero level and ascension", full, "")
-- the card carries the power the list shows for that place, which counts everything the player has
check("an equal has the player's strength", sum / mine > 0.99 and sum / mine < 1.051, sum / mine)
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
local dressed, lower, orders = true, true, {}
for gap = 0, 5 do
    local teams, full, short, biggest, faction, order = {}, 0, 0, 0, 0, {}
    for id = 1, 8 do
        local names = {}
        local team = api.botTeams(id, gap)[1]
        for _, m in ipairs(team) do
            names[#names + 1] = m.hero.baseId
            local r = m.record
            if m.hero.star ~= 9 - gap and m.hero.star ~= BASE:GetById(m.hero.baseId).star or m.hero.lv ~= 150 - gap then lower = false end
            for slot = 1, 6 do if (r["equip" .. slot] or 0) == 0 then dressed = false end end
        end
        teams[table.concat(names, " ")] = true
        order[id] = names[1]
        local lineup, most = made(team)
        if #names == 5 and #lineup.lack == 0 then full = full + 1 elseif #lineup.lack > 0 then short = short + 1 end
        biggest, faction = biggest + most, faction + lineup.faction
    end
    orders[table.concat(order, " ")] = true
    check("level " .. gap .. ": different teams", count(teams) >= 7, count(teams))
    if gap == 0 then
        check("level 0: every role", full == 8, full)
        check("level 0: five of one faction, or three of the sixth with two", biggest == 38, biggest)
    elseif gap == 1 then
        check("level 1: every role", full == 8, full)
        check("level 1: three and two of a faction", biggest == 24, biggest)
    elseif gap <= 3 then
        check("level " .. gap .. ": a role is missing", short == 8, short)
        check("level " .. gap .. ": factions mixed", biggest < 24, biggest)
    else
        check("level " .. gap .. ": mostly without a plan", short >= 3, short)
    end
    if gap == 0 then check("level 0: the biggest faction bonus on average", faction / 8 > 0.15, faction / 8) end
end
-- every opponent hero is of rank SSS or SSS+, and only a few of a team are SSS+
local lowest, plus = 9, {}
for gap = 0, 5 do
    plus[gap] = { most = 0, sum = 0 }
    for id = 1, 40 do
        for _, team in ipairs(api.botTeams(id, gap, 3)) do
            local n = 0
            for _, m in ipairs(team) do
                local rank = BASE:GetById(m.hero.baseId).quality1
                lowest = math.min(lowest, rank)
                if rank >= 5 then n = n + 1 end
            end
            plus[gap].most, plus[gap].sum = math.max(plus[gap].most, n), plus[gap].sum + n
        end
    end
end
check("no opponent brings a hero below SSS", lowest == 4, lowest)
for gap = 0, 5 do
    local top = gap <= 1 and 2 or gap <= 3 and 1 or 0
    check("level " .. gap .. ": at most " .. top .. " SSS+ in a team", plus[gap].most <= top, plus[gap].most)
end
check("level 0: the main team usually has SSS+", plus[0].sum >= 60, plus[0].sum / 120)
check("the order differs between levels", count(orders) >= 5, count(orders))
check("each level is one hero level and one ascension lower", lower, "")
check("armour and both watches on everyone", dressed, "")
local complete = true
for id = 1, 8 do for gap = 0, 5 do
    local met = {}
    for _, team in ipairs(api.botTeams(id, gap, 3)) do for _, m in ipairs(team) do met[m.hero.baseId] = true end end
    if count(met) ~= 15 then complete = false end
end end
check("three teams of any level, no hero twice", complete, "")
local three, seen3, twice = api.botTeams(7, 0, 3), {}, false
for _, team in ipairs(three) do for _, m in ipairs(team) do twice = twice or seen3[m.hero.baseId] seen3[m.hero.baseId] = true end end
check("three teams for the bigger arenas, no hero twice", count(seen3) == 15 and not twice, count(seen3))
check("nothing of it stays in the save", count(S.heroes) == before[1] and count(S.gear.rune) == before[2]
    and count(S.gear.equip) == before[3], count(S.heroes) .. " " .. count(S.gear.rune))

-- in the fight
local fighters
Event.AddListener("ProtoID_GoToBattle", function(_, result) fighters = result.battleHeros end)
local function strength(side)
    local hp, atk, n = 0, 0, 0
    for _, u in ipairs(fighters or {}) do
        if u.side == side and u.isFighting ~= false and u.objType ~= 6 then      -- 6: the Titan Behemoth, a bonus for the player
            hp, atk, n = hp + (u.attrInfo.hp or 0), atk + (u.attrInfo.atk or 0), n + 1
        end
    end
    return math.sqrt(hp) * math.sqrt(atk), n
end
-- what the line-up of a side is worth: faction bonus, and what a missing role costs
local DefineEnum = require("Battle/DefineEnum")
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
    check("offer " .. i .. ": five fighters", n == 5, n)
    -- the heroes carry their line-up on top of the value; the vehicle of the player does not
    local low, high = wanted * worth(2) / worth(1), wanted * worth(2)
    check("offer " .. i .. ": strength in the fight", them / me > math.min(low, high) - 0.01 and them / me < math.max(low, high) + 0.01,
        them / me .. " " .. low .. " " .. high)
    step("over", function() HandlerBattle.SendBattleEndResult(0, BattleType.ENArena, fightId(BattleType.ENArena)) end)
end
report("bots")
