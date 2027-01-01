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

    function bvb.reserveHero()
        local used, best, bestStar, bestLv = {}, nil, -1, -1
        for hero in string.gmatch(tostring(field() and field().heroListStr or ""), "(%d+),%d+") do used[tonumber(hero)] = true end
        for id, h in pairs(api.save().heroes) do
            local star, lv = tonumber(h.star) or 0, tonumber(h.lv) or 0
            local better = star > bestStar or star == bestStar and (lv > bestLv or lv == bestLv and (best == nil or id < best))
            if not used[id] and better then best, bestStar, bestLv = id, star, lv end
        end
        return best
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
