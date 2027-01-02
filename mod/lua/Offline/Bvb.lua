-- BvB (Build 21): six against six in the Arena. Beside the five places of its formation each team brings one more
-- hero: the player's is the best saved hero off the field by worth() (or the one the player pinned), the opponent's
-- is the sixth hero of its own roster (Bots.lua). Both are sent as the engine's reinforcement team
-- (battleReinforceHeros). Build 21.4: the engine's Arena zone (BaseInstanceZone 10, type 1) is a plain BFZone and
-- never calls a reinforcement in, so the sixth travels in the payload but does not enter the fight
-- (docs/pvp-expansion/BUILD-21.4.md).
return function(api)
    local FORMATION, POS = FORMATION_LOG_TYPE.Attack, 5
    local TANK, HEALER = 1, 4          -- professions, as Battle.lua's api.lineup counts them
    local bvb = {}
    api.bvb = bvb

    -- the formation the Arena team is built from: Attack, or the ordinary one when Attack is still empty (Battle.lua)
    local function field()
        local S = api.save()
        local f = S.formations[FORMATION]
        if not f or not tostring(f.heroListStr):find("%d") then f = S.formations[100] end
        return f
    end

    -- the ids on the field, in one pass over the formation line
    local function onField()
        local used = {}
        for hero in string.gmatch(tostring(field() and field().heroListStr or ""), "(%d+),%d+") do used[tonumber(hero)] = true end
        return used
    end

    -- every hero not already on the field, strongest first: star, then level, then the lower id
    local function list(used)
        local out = {}
        for id, h in pairs(api.save().heroes) do
            if not used[id] then out[#out + 1] = { id = id, star = tonumber(h.star) or 0, lv = tonumber(h.lv) or 0 } end
        end
        table.sort(out, function(a, b)
            if a.star ~= b.star then return a.star > b.star end
            if a.lv ~= b.lv then return a.lv > b.lv end
            return a.id < b.id
        end)
        return out
    end

    function bvb.candidates()
        return list(onField())
    end

    -- what the five already on the field bring: their roles and the factions they belong to (Build 21.4). The role
    -- and the faction are the hero's configuration (BaseHero.profession and .camp), as Battle.lua's api.lineup
    -- counts them; the power is the hero's own, gear, watch and awakening included (api.heroRecord)
    local function formation()
        local five, camps, S = {}, {}, api.save()
        for id in string.gmatch(tostring(field() and field().heroListStr or ""), "(%d+),%d+") do
            local h = S.heroes[tonumber(id)]
            local base = h and api.cfg("BaseHero", h.baseId)
            if base then
                five[#five + 1] = { profession = base.profession, camp = base.camp }
                if base.camp then camps[base.camp] = (camps[base.camp] or 0) + 1 end
            end
        end
        return five, camps
    end

    -- Build 21.4: what the sixth hero is worth to the team, from the game's own data only: its power as the game
    -- counts it (api.heroRecord: gear, watch and awakening included), more when the formation lacks the role it brings
    -- (a healer none has, a tank none has, a third attacker for the back row), one of the formation's own factions on
    -- a tie. The same save and formation always give the same answer.
    local function worth(cand, five, camps)
        local h = api.save().heroes[cand.id]
        local base = h and api.cfg("BaseHero", h.baseId)
        local r = h and api.heroRecord and api.heroRecord(h)
        if not base or not r then return 0, "tidak bisa dihitung" end
        local tank, healer, others = false, false, 0
        for _, m in ipairs(five) do
            if m.profession == TANK then tank = true elseif m.profession == HEALER then healer = true else others = others + 1 end
        end
        local power = tonumber(r.power) or 0
        local mult, why = 1, "kekuatan tertinggi"
        if base.profession == HEALER and not healer then mult, why = 1.20, "penyembuh yang belum ada" end
        if base.profession == TANK and not tank then mult, why = 1.12, "tank yang belum ada" end
        if base.profession ~= TANK and base.profession ~= HEALER and others < 2 then mult, why = 1.06, "penyerang tambahan" end
        local same = base.camp and camps[base.camp] or 0
        return power * mult * (1 + (same > 0 and 0.01 or 0)), why
    end

    -- one look at the roster for the picker and the recommendation: the roster is scanned and the five are built
    -- once, not once for every candidate (Build 21.4)
    function bvb.snapshot()
        local used = onField()
        local cands = list(used)
        local five, camps = formation()
        local best, bestScore, bestWhy
        for _, c in ipairs(cands) do
            local score, why = worth(c, five, camps)
            if not bestScore or score > bestScore then best, bestScore, bestWhy = c.id, score, why end
        end
        local want, picked, index = tonumber(api.save().bvbReserve), nil, nil
        if want and api.save().heroes[want] and not used[want] then
            for i, c in ipairs(cands) do if c.id == want then index = i break end end
            if index then picked = want end
        end
        return { list = cands, rec = best, why = bestWhy, picked = picked, index = index }
    end

    -- the best hero off the field by worth(); star, level and id break a tie (candidates order)
    function bvb.recommended()
        return bvb.snapshot().rec
    end

    -- the reason the recommendation was made on, for the picker and the report
    function bvb.why(id)
        id = tonumber(id)
        if not id then return nil end
        local five, camps = formation()
        for _, c in ipairs(bvb.candidates()) do
            if c.id == id then local score, why = worth(c, five, camps); return why, score end
        end
    end

    -- the hero the player pinned as the reserve (Build 21.3); it stands only while it is still off the field
    function bvb.picked()
        local want = tonumber(api.save().bvbReserve)
        if not want or not api.save().heroes[want] then return nil end
        if onField()[want] then return nil end
        return want
    end

    function bvb.reserveHero() return bvb.picked() or bvb.recommended() end

    -- nil puts the choice back on automatic; an id on the field or not owned is refused
    function bvb.setReserve(id)
        local S = api.save()
        if id == nil then
            S.bvbReserve = nil
        else
            id = tonumber(id)
            if not id or not S.heroes[id] or onField()[id] then return false end
            S.bvbReserve = id
        end
        if api.markDirty then api.markDirty() end
        return true
    end

    -- the pick button's next choice: automatic, then every candidate in order, then automatic again
    function bvb.nextReserve()
        local list, cur = bvb.candidates(), bvb.picked()
        if not cur then
            local first = list[1]
            return first and first.id or nil
        end
        for i, c in ipairs(list) do
            if c.id == cur then return list[i + 1] and list[i + 1].id or nil end
        end
        return nil
    end

    -- the game's own name of a hero: the saved hero's configuration (its baseId, not the instance id), the id itself
    -- when there is no hero or no table (Build 21.4)
    function bvb.name(id)
        local n = tonumber(id)
        local h = n and api.save().heroes[n]
        local base = h and tonumber(h.baseId) or (not h and n) or nil
        if base then
            local good, name = pcall(function()
                local c = ConfigMgr.Get(ConfigData.BaseHero):GetById(base)
                return c and c.name
            end)
            if good and name and name ~= "" then return tostring(name) end
        end
        return tostring(id)
    end

    -- the two entry points Battle.lua takes for a sixth hero; only a round that was already built is kept as it
    -- was (an empty locked table is a round that is still to be created, see Battle.lua and Arena's fightSeries)
    function bvb.sixth(opts)
        if opts.locked and opts.locked[1] ~= nil then return opts end
        opts.reserveHero, opts.reservePos = bvb.reserveHero(), POS
        local team = opts.rivals and opts.rivals[1]
        opts.rivalReserve = team and team.reserve and { team.reserve } or nil
        return opts
    end
end
