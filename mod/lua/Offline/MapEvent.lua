-- World map clickable scene events (system 151): spawn, collect rewards, refill.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local START_COUNT, MAX_ACTIVE = 3, 5

    local function state()
        local S = api.save()
        if not S.mapEvent then
            S.mapEvent = { nextId = 1, list = {} }
        end
        return S.mapEvent
    end

    local poolCache, totalWeight
    local function pool()
        if not poolCache then
            poolCache, totalWeight = {}, 0
            local t = ConfigMgr.Get(ConfigData.BaseSceneEvent)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and r.gift and r.gift > 0 then
                    local w = math.max(tonumber(r.weight) or 100, 1)
                    poolCache[#poolCache + 1] = { id = r.id, weight = w }
                    totalWeight = totalWeight + w
                end
            end
        end
        return poolCache, totalWeight
    end

    local function spawn(m)
        local list, total = pool()
        if #list == 0 or total <= 0 then return nil end
        local roll, picked = math.random(total), list[#list].id
        for _, e in ipairs(list) do
            roll = roll - e.weight
            if roll <= 0 then
                picked = e.id
                break
            end
        end
        local ev = { id = m.nextId, eventId = picked }
        m.nextId = m.nextId + 1
        m.list[#m.list + 1] = ev
        return ev
    end

    function H.ProtoID_RoleSceneEventInfo()
        local m = state()
        if #m.list == 0 then
            for _ = 1, START_COUNT do spawn(m) end
            api.markDirty()
        end
        ok("ProtoID_RoleSceneEventInfo", { eventList = api.copy(m.list) })
    end

    function H.ProtoID_AddRoleSceneEvent()
        local m = state()
        local added = {}
        if #m.list < MAX_ACTIVE then
            local ev = spawn(m)
            if ev then
                added[1] = api.copy(ev)
                api.markDirty()
            end
        end
        ok("ProtoID_AddRoleSceneEvent", { eventList = added })
    end

    function H.ProtoID_FinishRoleSceneEvent(p)
        local m = state()
        local id = tonumber(p.id)
        local idx, ev
        for i, item in ipairs(m.list) do
            if item.id == id then
                idx, ev = i, item
                break
            end
        end
        if not ev then return send("ProtoID_FinishRoleSceneEvent", 0, { msg = "event tidak ditemukan" }) end
        table.remove(m.list, idx)
        local row = cfg("BaseSceneEvent", ev.eventId)
        local rewards = (row and row.gift and row.gift > 0) and api.giftRewards(row.gift) or {}
        rewards = api.perkRewards(api.PERK.Event, rewards)
        if #rewards > 0 then api.grant(rewards) end
        api.markDirty()
        ok("ProtoID_FinishRoleSceneEvent", { id = id, rewardList = rewards })
    end
end
