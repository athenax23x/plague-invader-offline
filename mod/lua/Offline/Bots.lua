-- Computer opponents that grow with the player, for every mode against other players. The owner set the levels:
-- gap 5 is five steps below the player, gap 0 an equal or slightly stronger, by a million at most. Each step is one hero level, one ascension
-- and 5% of the team's strength. They build their teams like players of their level: the best (gap 0) with every role
-- and one faction, the next (gap 1) with every role and three and two of a faction, the middle ones (gap 2 and 3)
-- with a role missing and factions mixed, the weakest (gap 4 and 5) as it comes. Every level has eight teams in its
-- own order. All wear a whole set that nobody has improved.
return function(api)
    local cfg, copy = api.cfg, api.copy
    local GAPS, STEP, MOST = 5, 0.05, 1000000
    local TOP_SET, TOP_WATCH, SIZE = 18, 501, 5
    local HERO_ID = 900000000          -- the player's own heroes count up from 100

    -- the same opponent always brings the same team, so its choices come from its own number
    local function dice(seed)
        local state = (math.floor(seed) * 7919 + 104729) % 2147483647
        return function(n)
            state = (state * 48271) % 2147483647
            return n and state % n + 1 or state / 2147483647
        end
    end

    -- place 1-10 of a ladder: equals; from there down to its last place five steps weaker
    function api.botGap(place, places)
        if place <= 10 then return 0 end
        return math.min(math.floor(GAPS * math.log(place / 10) / math.log(places / 10) + 0.5), GAPS)
    end
    -- how much stronger the hardest opponent may be: 5%, but not more than a million of the power own that it is a part
    -- of. Without own, of three teams like the main one or of everything the player has.
    function api.botMost(own)
        local S = api.save()
        own = own or math.max(S.power or 0, 3 * (S.heroPower or 0))
        return math.min(STEP, MOST / math.max(own, 1))
    end
    -- the part of the player's strength; equals are up to that much stronger, by their own number
    function api.botShare(gap, botId, own)
        if gap <= 0 then return 1 + api.botMost(own) * ((botId or 0) % 11) / 10 end
        return 1 - STEP * math.min(gap, GAPS)
    end
    api.BOT_GAPS = GAPS

    -- The eight teams of each way to build one, as faction and number of heroes, 0 = a faction of chance. The sixth
    -- faction has only three heroes of rank SSS and no healer, so two of the fourth join them: it has the best stats at
    -- the same level and ascension.
    local ONE = { { { 1, 5 } }, { { 2, 5 } }, { { 3, 5 } }, { { 4, 5 } }, { { 5, 5 } }, { { 6, 3 }, { 4, 2 } },
        { { 1, 5 } }, { { 2, 5 } } }
    local TWO = { { { 4, 3 }, { 2, 2 } }, { { 1, 3 }, { 3, 2 } }, { { 2, 3 }, { 1, 2 } }, { { 3, 3 }, { 4, 2 } },
        { { 5, 3 }, { 1, 2 } }, { { 1, 3 }, { 4, 2 } }, { { 2, 3 }, { 3, 2 } }, { { 3, 3 }, { 1, 2 } } }
    local MIXED = { { { 1, 2 }, { 2, 2 }, { 0, 1 } }, { { 2, 2 }, { 3, 2 }, { 0, 1 } }, { { 3, 2 }, { 1, 2 }, { 0, 1 } },
        { { 4, 2 }, { 1, 2 }, { 0, 1 } }, { { 1, 3 }, { 0, 1 }, { 0, 1 } }, { { 2, 3 }, { 0, 1 }, { 0, 1 } },
        { { 3, 3 }, { 0, 1 }, { 0, 1 } }, { { 4, 2 }, { 3, 2 }, { 0, 1 } } }
    local ANY = {}
    for i = 1, 8 do ANY[i] = { { 0, 1 }, { 0, 1 }, { 0, 1 }, { 0, 1 }, { 0, 1 } } end
    local BUILDS = { [0] = ONE, [1] = TWO, [2] = MIXED, [3] = MIXED, [4] = ANY, [5] = ANY }
    local TEAMS = #ONE
    api.BOT_TEAMS = TEAMS

    local function role(r) return r.profession == 1 and "tank" or r.profession == 4 and "healer" or "other" end
    -- the roles a level picks: how many of each it wants, and which it leaves out
    local function roles(gap, number)
        if gap <= 1 then return { tank = 1, healer = 1, other = 3 }, {} end
        if gap >= 4 then return {}, {} end
        local out = number % 2 == 0 and "healer" or "tank"
        return { tank = out ~= "tank" and 1 or 0, healer = out ~= "healer" and 1 or 0, other = 4 }, { [out] = true }
    end

    -- the teams of a level, shuffled the same way every time
    local orders = {}
    local function order(gap)
        if not orders[gap] then
            local roll, list = dice(gap + 11), {}
            for i = 1, TEAMS do list[i] = i end
            for i = #list, 2, -1 do
                local k = roll(i)
                list[i], list[k] = list[k], list[i]
            end
            orders[gap] = list
        end
        return orders[gap]
    end

    -- Opponents bring heroes of rank SSS and SSS+ (quality1 of the tables) only; of SSS+ as many as the level allows.
    local SSS, PLUS = 4, 5
    local MOST_PLUS = { [0] = 2, [1] = 2, [2] = 1, [3] = 1 }

    -- heroes of a faction
    local pool
    local function heroes(faction)
        if not pool then
            pool = {}
            local t = ConfigMgr.Get(ConfigData.BaseHero)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and r.officialHero == 1 and r.quality >= 8 and r.quality1 >= SSS and tostring(r.name) ~= "" then
                    pool[r.camp] = pool[r.camp] or {}
                    table.insert(pool[r.camp], r)
                end
            end
        end
        return pool[faction]
    end

    -- whole armour sets by the profession they are made for
    local sets
    local function armour(profession, roll)
        if not sets then
            sets = {}
            local t = ConfigMgr.Get(ConfigData.BaseEquipmentSet)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and r.setType == TOP_SET then
                    sets[r.setId] = sets[r.setId] or { profession = r.profession }
                    table.insert(sets[r.setId], r)
                end
            end
        end
        local fit, any = {}, {}
        for id, set in pairs(sets) do
            any[#any + 1] = id
            if set.profession == profession then fit[#fit + 1] = id end
        end
        local list = #fit > 0 and fit or any
        table.sort(list)
        return sets[list[roll(#list)]] or {}
    end

    local toys
    local function toyOf(baseId)
        if not toys then
            toys = {}
            local t = ConfigMgr.Get(ConfigData.BaseToy)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and r.exclusiveHeroId > 0 and cfg("BaseToyStar", r.id * 100) then toys[r.exclusiveHeroId] = r.id end
            end
        end
        return toys[baseId]
    end

    -- the highest level and ascension in the player's main team
    local function best()
        local S, lv, star = api.save(), 1, 1
        for id in tostring((S.formations[100] or {}).heroListStr or ""):gmatch("(%d+),%d+") do
            local h = S.heroes[tonumber(id)]
            if h then lv, star = math.max(lv, (api.heroLevel(h)) or h.lv), math.max(star, h.star or 1) end
        end
        return lv, star
    end

    -- Who the opponent brings: heroes with their gear, in the save's own form. used keeps heroes from coming twice.
    local function lineup(botId, gap, team, used)
        local topLevel, topStar = best()
        local star = math.max(topStar - gap, 1)
        local number = order(gap)[(botId + team - 1) % TEAMS + 1]
        local roll, picked = dice(gap * 1000 + number * 10 + team), {}
        local way = math.max(math.min(gap, GAPS), 0)          -- the last of the Championship stand a step further down
        local wanted, without = roles(way, number)
        local plus, mostPlus = 0, MOST_PLUS[way] or 0
        -- one of the faction: a role still wanted first, none that is left out, and able to reach the wanted ascension
        local function take(faction)
            local best, fit = -1, {}
            for _, r in ipairs(heroes(faction) or {}) do
                local top = r.quality1 >= PLUS
                if not used[r.id] and not (top and plus >= mostPlus) then
                    local kind = role(r)
                    -- where an SSS+ is allowed and fits as well as an SSS, it comes
                    local score = (without[kind] and 0 or 4) + ((wanted[kind] or 0) > 0 and 2 or 0) + (r.maxStar >= star and 1 or 0)
                        + (top and 0.5 or 0)
                    if score > best then best, fit = score, { r } elseif score == best then fit[#fit + 1] = r end
                end
            end
            if #fit == 0 then return end
            local r = fit[roll(#fit)]
            used[r.id] = true
            if r.quality1 >= PLUS then plus = plus + 1 end
            wanted[role(r)] = (wanted[role(r)] or 0) - 1
            picked[#picked + 1] = r
        end
        for _, part in ipairs(BUILDS[way][number]) do
            local faction = part[1] > 0 and part[1] or roll(6)
            for _ = 1, part[2] do take(faction) end
        end
        -- a second or third team can find its faction used up
        for faction = 1, 6 do
            while #picked < SIZE do
                local before = #picked
                take(faction)
                if #picked == before then break end
            end
        end
        table.sort(picked, function(a, b)
            if a.firstPosition ~= b.firstPosition then return tostring(a.firstPosition) < tostring(b.firstPosition) end
            return a.id < b.id
        end)
        local level, out = math.max(topLevel - gap, 1), {}
        for pos, r in ipairs(picked) do
            local lv = level
            while lv > 1 and not HeroModel.GetBaseHeroLevelByIdAndLevel(r.id, lv) do lv = lv - 1 end
            local id = HERO_ID + (botId % 100000) * 100 + team * 10 + pos
            local gear = { rune = {}, equip = {}, toy = {} }
            for i, piece in ipairs(armour(r.profession, roll)) do
                gear.rune[i] = { equipId = piece.equipPool, quality = piece.setType, setId = piece.id, setStar = 0, starExp = 0 }
            end
            for i = 1, 2 do
                local watch = { equipId = TOP_WATCH, quality = 8, place = 4 + i }
                watch.skills = api.rollWatchSkills(watch, roll)
                gear.equip[i] = watch
            end
            local toy = toyOf(r.id)
            if toy then gear.toy[1] = { toyId = toy } end
            local at = 0
            for _, kind in ipairs({ "rune", "equip", "toy" }) do
                for _, g in ipairs(gear[kind]) do
                    at = at + 1
                    g.id, g.heroId, g.star, g.count = id * 10 + at, id, 0, 1
                end
            end
            out[pos] = { hero = { id = id, baseId = r.id, star = math.max(math.min(star, r.maxStar), r.star), lv = lv, lock = 0 }, pos = pos, gear = gear }
        end
        return out
    end

    -- Stats are worked out by the same code as the player's, which looks heroes and gear up in the save. The opponent's
    -- are there only while fn runs; nothing is written in between.
    local function visiting(list, fn)
        local S = api.save()
        api.gearReady()
        local function each(put)
            for _, m in ipairs(list) do
                S.heroes[m.hero.id] = put and m.hero or nil
                if m.awake then api.awaken(m.hero, put and m.awake or nil, m.path) end
                for kind, pieces in pairs(m.gear or {}) do
                    for _, g in ipairs(pieces) do S.gear[kind][g.id] = put and g or nil end
                end
            end
        end
        each(true)
        local good, result = pcall(fn)
        each(false)
        if not good then
            api.olog("opponent's team: " .. tostring(result))
            return
        end
        return result
    end

    -- One fighter for the battle each: its record, extra skills and total of stats. Entries of the list: hero as the save
    -- keeps it, pos, and maybe gear, awake = how often it is awakened, path = on which of the two paths.
    function api.fighters(list)
        return visiting(list, function()
            local out = {}
            for _, m in ipairs(list) do
                local r = api.heroRecord(m.hero)
                if r then
                    out[#out + 1] = { hero = m.hero, pos = m.pos, record = r, skills = api.extraSkills(m.hero),
                        total = api.heroTotal(m.hero) }
                end
            end
            return out
        end) or {}
    end

    -- Battle.lua fits the teams to their strength.
    function api.botTeams(botId, gap, count)
        local used, teams = {}, {}
        for team = 1, count or 1 do teams[team] = api.fighters(lineup(botId, gap, team, used)) end
        return teams
    end

    -- What the game shows when an opponent's card is opened. ownPower: the power of the player's team it is measured by,
    -- roleId: its number in modes that do not use the arena's.
    function api.botFormation(botId, gap, formationType, team, ownPower, roleId)
        local list, sum = api.botTeams(botId, gap, team or 1)[team or 1], 0
        local heroList, places = {}, {}
        for _, m in ipairs(list) do sum = sum + (tonumber(m.record.power) or 0) end
        local power = math.floor((ownPower or api.save().heroPower or 0) * api.botShare(gap, botId))
        local scale = sum > 0 and power / sum or 1
        roleId = roleId or -botId
        for i, m in ipairs(list) do
            local r = copy(m.record)
            r.ownerId, r.key = roleId, roleId
            for _, name in ipairs({ "hp", "atk", "def", "power" }) do r[name] = math.floor((tonumber(r[name]) or 0) * scale) end
            heroList[i], places[i] = r, m.hero.id .. "," .. m.pos
        end
        return { type = formationType, roleId = roleId, heroListStr = table.concat(places, ";"), carrierListStr = "",
            supportHeroListStr = "", hideHeroStr = "", autoHidePosStr = "", coachListStr = "", leaderPos = 6, shape = 1,
            power = power }, heroList
    end
end
