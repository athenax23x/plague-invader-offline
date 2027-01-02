-- BvB (Build 21): six against six in the Arena. Beside the five places of its formation each team brings one more
-- hero: the player's is the strongest saved hero not already on the field, the opponent's is the sixth hero of its
-- own roster (Bots.lua). Both wait outside and join the fight as the engine calls them (battleReinforceHeros).
return function(api)
    local FORMATION, POS = FORMATION_LOG_TYPE.Attack, 5
    local bvb = {}
    api.bvb = bvb

    -- the formation the Arena team is built from: Attack, or the ordinary one when Attack is still empty (Battle.lua)
    local function field()
        local S = api.save()
        local f = S.formations[FORMATION]
        if not f or not tostring(f.heroListStr):find("%d") then f = S.formations[100] end
        return f
    end

    -- every hero not already on the field, strongest first: star, then level, then the lower id
    function bvb.candidates()
        local used, list = {}, {}
        for hero in string.gmatch(tostring(field() and field().heroListStr or ""), "(%d+),%d+") do used[tonumber(hero)] = true end
        for id, h in pairs(api.save().heroes) do
            if not used[id] then list[#list + 1] = { id = id, star = tonumber(h.star) or 0, lv = tonumber(h.lv) or 0 } end
        end
        table.sort(list, function(a, b)
            if a.star ~= b.star then return a.star > b.star end
            if a.lv ~= b.lv then return a.lv > b.lv end
            return a.id < b.id
        end)
        return list
    end

    -- the strongest hero off the field, what automatic reserve takes
    function bvb.recommended()
        local first = bvb.candidates()[1]
        return first and first.id
    end

    -- the hero the player pinned as the reserve (Build 21.3); it stands only while it is still off the field
    function bvb.picked()
        local want = tonumber(api.save().bvbReserve)
        if not want then return nil end
        for _, c in ipairs(bvb.candidates()) do
            if c.id == want then return want end
        end
    end

    function bvb.reserveHero() return bvb.picked() or bvb.recommended() end

    -- nil puts the choice back on automatic; an id already on the field is refused
    function bvb.setReserve(id)
        local S = api.save()
        if id == nil then
            S.bvbReserve = nil
        else
            id = tonumber(id)
            local ok = false
            for _, c in ipairs(bvb.candidates()) do
                if c.id == id then ok = true break end
            end
            if not ok then return false end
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

    -- the game's own name of a hero, its id when the table is absent
    function bvb.name(id)
        local good, name = pcall(function()
            local c = ConfigMgr.Get(ConfigData.BaseHero):GetById(id)
            return c and c.name
        end)
        if good and name and name ~= "" then return tostring(name) end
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
