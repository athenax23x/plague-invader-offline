-- Ordinary and Senior Turntable (systems 86 and 87): 12-slot prize wheel with refresh and luck bar.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local SLOTS = 12
    local MAX_LUCK = 200
    local REFRESH_SECONDS = 7200

    local function state(kind)
        local S = api.save()
        S.turnable = S.turnable or {}
        if not S.turnable[kind] then
            S.turnable[kind] = { pool = {}, rareHit = {}, normalHit = {}, luck = 0, resetAt = 0, rareReset = 0,
                giftIds = 0, spins = 0 }
        end
        return S.turnable[kind]
    end

    local poolTable
    local function slotsFor(kind)
        if not poolTable then
            poolTable = {}
            local t = ConfigMgr.Get(ConfigData.BaseTurntableReward)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and r.itemId and r.itemId > 0 and cfg("BaseItem", r.itemId) then
                    local slot = math.floor((r.id % 10000) / 100)
                    if slot >= 1 and slot <= SLOTS then
                        poolTable[r.type] = poolTable[r.type] or {}
                        poolTable[r.type][slot] = poolTable[r.type][slot] or {}
                        table.insert(poolTable[r.type][slot], r)
                    end
                end
            end
        end
        return poolTable[kind] or {}
    end

    local function rollPool(kind)
        local bySlot, out = slotsFor(kind), {}
        for slot = 1, SLOTS do
            local candidates = bySlot[slot]
            if candidates and #candidates > 0 then
                local pick = candidates[math.random(#candidates)]
                out[slot] = pick.id
            end
        end
        return out
    end

    local function ensurePool(kind, w)
        if not w.pool or #w.pool < SLOTS then
            w.pool = rollPool(kind)
            w.rareHit, w.normalHit, w.rareReset, w.giftIds = {}, {}, 0, 0
            api.markDirty()
        end
    end

    local function costRow(kind)
        return cfg("BaseTurntableCost", kind)
    end

    local function record(kind)
        local w = state(kind)
        ensurePool(kind, w)
        return {
            id = kind,
            turntablePools = table.concat(w.pool, ","),
            rareIds = table.concat(w.rareHit or {}, ","),
            normalIds = table.concat(w.normalHit or {}, ","),
            luckNum = w.luck or 0,
            turntableResetTime = (w.resetAt or 0) * 1000,
            rareReset = w.rareReset or 0,
            giftIds = w.giftIds or 0,
        }
    end

    local function contains(list, id)
        for _, v in ipairs(list) do if v == id then return true end end
        return false
    end

    local function pickPrize(w)
        local candidates, total = {}, 0
        for _, id in ipairs(w.pool) do
            local r = cfg("BaseTurntableReward", id)
            if r and not (r.rare == 1 and contains(w.rareHit, id)) then
                local weight = math.max(tonumber(r.weightdes) or tonumber(r.weight) or 100, 1)
                candidates[#candidates + 1] = { row = r, weight = weight }
                total = total + weight
            end
        end
        if total <= 0 then return nil end
        local roll = math.random(total)
        for _, c in ipairs(candidates) do
            roll = roll - c.weight
            if roll <= 0 then return c.row end
        end
        return candidates[#candidates].row
    end

    function H.ProtoID_TurntableInfo(p)
        local kind = tonumber(p.type)
        if kind ~= 1 and kind ~= 2 then
            return send("ProtoID_TurntableInfo", 0, { msg = "tidak bisa" })
        end
        ok("ProtoID_TurntableInfo", { roleTurntable = record(kind) })
    end

    function H.ProtoID_RefreshTurntable(p)
        local kind = tonumber(p.type)
        local cost = costRow(kind)
        if (kind ~= 1 and kind ~= 2) or not cost then
            return send("ProtoID_RefreshTurntable", 0, { msg = "tidak bisa" })
        end
        local w = state(kind)
        local now = os.time()
        if (w.resetAt or 0) > now then
            api.pay(MONEY_TYPE.Diamond, cost.resetCost or 50)
        end
        w.pool = rollPool(kind)
        w.rareHit, w.normalHit, w.rareReset, w.giftIds = {}, {}, 0, 0
        w.resetAt = now + REFRESH_SECONDS
        api.markDirty()
        ok("ProtoID_RefreshTurntable", { roleTurntable = record(kind) })
    end

    function H.ProtoID_Turntable(p)
        local kind = tonumber(p.type)
        local countType = tonumber(p.countType) or 1
        local cost = costRow(kind)
        if (kind ~= 1 and kind ~= 2) or not cost then
            return send("ProtoID_Turntable", 0, { msg = "tidak bisa" })
        end
        local spins = countType == 2 and 10 or 1
        local item = countType == 2 and cost.tenCostItem or cost.signCostItem
        local need = countType == 2 and cost.tenCostCount or cost.signCostCount
        if not api.pay(item, need) then
            return send("ProtoID_Turntable", 0, { msg = "tiket kurang" })
        end
        local w = state(kind)
        ensurePool(kind, w)
        w.normalHit = {}
        local rewards = {}
        for _ = 1, spins do
            local r = pickPrize(w)
            if not r then break end
            rewards[#rewards + 1] = { a = r.itemId, b = r.itemCount }
            w.normalHit[#w.normalHit + 1] = r.id
            if r.rare == 1 then
                if not contains(w.rareHit, r.id) then w.rareHit[#w.rareHit + 1] = r.id end
                w.rareReset = 1
                w.giftIds = 1
            end
            w.spins = (w.spins or 0) + 1
            w.luck = (w.luck or 0) + 1
            if w.luck >= MAX_LUCK then
                w.luck = 0
                local bonus = cfg("BaseTurntableReward", w.pool[1])
                if bonus then rewards[#rewards + 1] = { a = bonus.itemId, b = bonus.itemCount } end
            end
        end
        api.grant(rewards)
        api.event("draw", spins)
        api.markDirty()
        ok("ProtoID_Turntable", { roleTurntable = record(kind), rewards = rewards })
    end

    function H.ProtoID_TurntableCountReward()
        ok("ProtoID_TurntableCountReward", { rewards = {} })
    end
end
