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
check("an equal has the player's strength", sum / S.heroPower > 0.99 and sum / S.heroPower < 1.051, sum / S.heroPower)
check("same heroes every time", api.botTeams(1, 0)[1][1].hero.baseId == api.botTeams(1, 0)[1][1].hero.baseId, "")

local dressed, lower, orders = true, true, {}
for gap = 0, 5 do
    local teams, single, mixed, outlaws, order = {}, {}, 0, false, {}
    for id = 1, 8 do
        local names, camps = {}, {}
        for _, m in ipairs(api.botTeams(id, gap)[1]) do
            names[#names + 1] = m.hero.baseId
            local r, camp = m.record, BASE:GetById(m.hero.baseId).camp
            camps[camp] = (camps[camp] or 0) + 1
            if m.hero.star ~= 9 - gap and m.hero.star ~= BASE:GetById(m.hero.baseId).star or m.hero.lv ~= 150 - gap then lower = false end
            for slot = 1, 6 do if (r["equip" .. slot] or 0) == 0 then dressed = false end end
        end
        teams[table.concat(names, " ")] = true
        if count(camps) == 1 and #names == 5 then
            single[next(camps)] = true
            order[id] = next(camps)
        elseif camps[6] == 4 and camps[4] == 1 then
            outlaws = true
            order[id] = 6
        elseif camps[4] == 3 and count(camps) == 2 and #names == 5 then
            mixed = mixed + 1
            order[id] = "m"
        end
    end
    orders[table.concat(order, " ")] = true
    check("level " .. gap .. ": eight different teams", count(teams) == 8, table.concat(order, " "))
    check("level " .. gap .. ": a whole team of factions 1 to 5", count(single) == 5, count(single))
    check("level " .. gap .. ": the four of faction 6 with one of the strongest", outlaws, "")
    check("level " .. gap .. ": two of the strongest faction with another", mixed == 2, mixed)
end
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
for i = 1, 6, 5 do
    local target = data:GetTargetList()[i]
    local wanted = target:Power() / mine
    step("attack offer " .. i, function() HandlerArena.SendArenaAttack(target:RoleId(), target:Rank(), S.arena.rank) end)
    local me, them, n = strength(1), strength(2)
    check("offer " .. i .. ": five fighters", n == 5, n)
    check("offer " .. i .. ": strength in the fight", math.abs(them / me - wanted) < 0.01, them / me .. " " .. wanted)
    step("over", function() HandlerBattle.SendBattleEndResult(0, BattleType.ENArena, fightId(BattleType.ENArena)) end)
end
report("bots")
