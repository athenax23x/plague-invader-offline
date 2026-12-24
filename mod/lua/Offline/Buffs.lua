-- Account bonuses (VIP level, portraits, treasures): the game shows them and counts with them itself,
-- so it gets the list; the rest of the server asks here for the same values.
return function(api)
    local H, ok, cfg = api.H, api.ok, api.cfg

    -- functions that return BaseBuff ids
    api.buffSources = api.buffSources or {}

    api.buffSources[#api.buffSources + 1] = function()
        local row = cfg("BaseVip", api.vipLevel())
        return row and api.split(row.buff) or {}
    end

    local function parts()
        local list, byId = {}, {}
        for _, source in ipairs(api.buffSources) do
            for _, buffId in ipairs(source()) do
                local buff = cfg("BaseBuff", buffId)
                for part in tostring(buff and buff.itemList or ""):gmatch("%d+") do
                    local id = tonumber(part)
                    local row = cfg("BaseBuffPart", id)
                    -- skills of a buff are given in fights by whoever owns the buff; in the game's list the same
                    -- number means an expedition bonus
                    if row and row.type ~= BUFFPART_TYPE.skill and not byId[id] then
                        byId[id] = true
                        list[#list + 1] = { id = id, baseBuffId = buffId, roleId = api.ROLE_ID, expireTime = -1,
                            leftUseTime = buff.useTime }
                    end
                end
            end
        end
        return list
    end

    api.buffParts = parts

    -- sum of one kind of bonus; percent bonuses as a fraction (0.9 = 90%)
    function api.buffValue(kind)
        local total = 0
        for _, r in ipairs(parts()) do
            local p = cfg("BaseBuffPart", r.id)
            if p.type == kind then total = total + (p.param1Type == 1 and p.param1 / 10000 or p.param1) end
        end
        return total
    end

    -- the game's own copy is set at once, because hero stats are computed from it
    function api.syncBuffs()
        local list = parts()
        DataMgr.Get(RoleBuffData):SetRoleBuff({ roleBuffList = list })
        return list
    end

    function api.refreshBuffs()
        ok("ProtoID_RoleBuffList", { roleBuffList = api.syncBuffs() })
        api.refreshHeroes()
    end

    function H.ProtoID_RoleBuffList() ok("ProtoID_RoleBuffList", { roleBuffList = api.syncBuffs() }) end

    api.accountSources[#api.accountSources + 1] = function(total)
        for _, r in ipairs(parts()) do
            local p = cfg("BaseBuffPart", r.id)
            if p.type == RoleBuffModel.BuffType.Attr and p.subType <= 0 then api.addAttr(total, p.param1) end
        end
    end

    api.onEnterGame[#api.onEnterGame + 1] = H.ProtoID_RoleBuffList
end
