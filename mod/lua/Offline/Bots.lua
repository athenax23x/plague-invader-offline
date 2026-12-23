-- Computer opponents that grow with the player, for every mode against other players. The owner set the levels:
-- gap 5 is five steps below the player, gap 0 an equal or slightly stronger, by a million at most. Each step is one hero level, one ascension
-- and 5% of the team's strength. Every level has eight teams in its own order: one of each faction, and two that put the
-- strongest faction together with another one. All wear a whole set that nobody has improved.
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

    -- Each team as faction and number of heroes, 0 = any other faction. The sixth faction has only four heroes, so one of
    -- the strongest joins them. The fourth has the best stats at the same level and ascension.
    local STRONGEST = 4
    local TEAMS = { { { 1, 5 } }, { { 2, 5 } }, { { 3, 5 } }, { { 4, 5 } }, { { 5, 5 } }, { { 6, 4 }, { STRONGEST, 1 } },
        { { STRONGEST, 3 }, { 0, 2 } }, { { STRONGEST, 3 }, { 0, 2 } } }
    api.BOT_TEAMS = #TEAMS

    -- the teams of a level, shuffled the same way every time
    local orders = {}
    local function order(gap)
        if not orders[gap] then
            local roll, list = dice(gap + 11), {}
            for i = 1, #TEAMS do list[i] = i end
            for i = #list, 2, -1 do
                local k = roll(i)
                list[i], list[k] = list[k], list[i]
            end
            orders[gap] = list
        end
        return orders[gap]
    end

    -- heroes of a faction: front row and back row
    local pool
    local function heroes(faction)
        if not pool then
            pool = {}
            local t = ConfigMgr.Get(ConfigData.BaseHero)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and r.officialHero == 1 and r.quality >= 8 and tostring(r.name) ~= "" then
                    pool[r.camp] = pool[r.camp] or { front = {}, back = {} }
                    table.insert(pool[r.camp][(tonumber(r.firstPosition) or 3) < 3 and "front" or "back"], r)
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
        local number = order(gap)[(botId + team - 1) % #TEAMS + 1]
        local roll, picked = dice(gap * 1000 + number * 10 + team), {}
        -- heroes that can reach the wanted ascension go first
        local function take(list, n)
            for _, able in ipairs({ true, false }) do
                local left = {}
                for _, r in ipairs(list) do
                    if not used[r.id] and (r.maxStar >= star) == able then left[#left + 1] = r end
                end
                for _ = 1, math.min(n, #left) do
                    local r = table.remove(left, roll(#left))
                    used[r.id], n = true, n - 1
                    picked[#picked + 1] = r
                end
            end
            return n
        end
        -- up to two in front, the rest behind them
        local function join(faction, n)
            local rows = heroes(faction)
            local front = math.min(n, math.max(2 - #picked, 0))
            n = n - front + take(rows.front, front)
            return take(rows.front, take(rows.back, n))
        end
        for _, part in ipairs(TEAMS[number]) do
            local faction = part[1]
            if faction == 0 then
                faction = roll(5)
                if faction >= STRONGEST then faction = faction + 1 end
            end
            join(faction, part[2])
        end
        -- a second or third team can find its faction used up
        for faction = 1, 6 do
            if #picked < SIZE then join(faction, SIZE - #picked) end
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
