-- Invading Titan mini game (system 118): daily tries, battle begin/stage/end, sweep, and titan task event.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local DAILY_TRIES = 3

    local function state()
        local S = api.save()
        if not S.giant then
            S.giant = { day = "", playTimes = DAILY_TRIES, buyDayTimes = 0, intearal = 0, stage = 0,
                baseId = 0, hp = 0, bossHp = 0, pause = 0, pass = {} }
        end
        local today = os.date("%Y%m%d")
        if S.giant.day ~= today then
            S.giant.day = today
            S.giant.playTimes = DAILY_TRIES
            S.giant.buyDayTimes = 0
            S.giant.intearal = 0
            api.markDirty()
        end
        return S.giant
    end

    local function roleRecord(g)
        return {
            id = api.ROLE_ID,
            playTimes = g.playTimes,
            buyDayTimes = g.buyDayTimes,
            intearal = g.intearal,
            stage = g.stage,
            baseId = g.baseId,
            todayIsOpen = 1,
            nextRefreshTime = 0,
            hp = g.hp,
            bossHp = g.bossHp,
            pause = g.pause,
        }
    end

    local function passLists(g)
        local ids, entries = {}, {}
        local t = ConfigMgr.Get(ConfigData.BaseGiantLevel)
        for i = 1, t:GetCount() do
            local r = t:GetByIndex(i)
            if r then
                local info = g.pass[r.id]
                entries[#entries + 1] = {
                    giantPassId = r.id,
                    passNum = info and info.passNum or 0,
                    passTime = info and info.passTime or 0,
                }
                if info and info.passNum > 0 then ids[#ids + 1] = r.id end
            end
        end
        table.sort(ids)
        return ids, entries
    end

    local function rewardFor(row, score)
        local t = ConfigMgr.Get(ConfigData.BaseGiantReward)
        local giftId
        for i = 1, t:GetCount() do
            local r = t:GetByIndex(i)
            if r and r.intgInterval then
                local lo, hi = tostring(r.intgInterval):match("(%d+)#(%d+)")
                if lo and hi and score >= tonumber(lo) and score <= tonumber(hi) then
                    giftId = r.intgReward
                    break
                end
            end
        end
        if not giftId or giftId <= 0 then giftId = row.rewardPreview or 0 end
        return giftId > 0 and api.giftRewards(giftId) or {}
    end

    local function recordClear(g, id)
        local info = g.pass[id] or { passNum = 0, passTime = 0 }
        info.passNum = info.passNum + 1
        info.passTime = os.time()
        g.pass[id] = info
    end

    local function scoreOf(row)
        local total = 0
        for s in tostring(row.integral or "0"):gmatch("%d+") do total = total + (tonumber(s) or 0) end
        return math.max(total, 50)
    end

    function H.ProtoID_RoleKyojinInfo()
        local g = state()
        local ids, entries = passLists(g)
        ok("ProtoID_RoleKyojinInfo", {
            roleGiant = roleRecord(g),
            passIdList = ids,
            roleGiantPass = entries,
        })
    end

    function H.ProtoID_KyojinBattleBegin(p)
        local g = state()
        local id = tonumber(p.id)
        local isSweep = tonumber(p.isSweep) or 0
        local row = id and cfg("BaseGiantLevel", id)
        if not row then return send("ProtoID_KyojinBattleBegin", 0, { msg = "level tidak ditemukan" }) end
        if g.playTimes <= 0 then return send("ProtoID_KyojinBattleBegin", 0, { msg = "kesempatan habis" }) end
        g.playTimes = g.playTimes - 1
        api.event("titan")
        if isSweep == 1 then
            local score = scoreOf(row)
            local rewards = rewardFor(row, score)
            g.intearal = g.intearal + score
            recordClear(g, id)
            api.grant(rewards)
            api.markDirty()
            local _, entries = passLists(g)
            ok("ProtoID_KyojinBattleBegin", {
                roleGiant = roleRecord(g),
                roleGiantPass = entries,
                reward = rewards,
            })
        else
            g.baseId = id
            g.stage = 1
            g.hp = tonumber(row.lifeNum) or 5
            g.bossHp = 100
            g.pause = 0
            api.markDirty()
            local _, entries = passLists(g)
            ok("ProtoID_KyojinBattleBegin", {
                roleGiant = roleRecord(g),
                roleGiantPass = entries,
            })
        end
    end

    function H.ProtoID_KyojinBattleStage(p)
        local g = state()
        if p.stage ~= nil then g.stage = tonumber(p.stage) or g.stage end
        if p.hp ~= nil then g.hp = tonumber(p.hp) or g.hp end
        if p.bossHp ~= nil then g.bossHp = tonumber(p.bossHp) or g.bossHp end
        if p.pause ~= nil then g.pause = tonumber(p.pause) or g.pause end
        api.markDirty()
        ok("ProtoID_KyojinBattleStage", { roleGiant = roleRecord(g) })
    end

    function H.ProtoID_KyojinBattleEnd(p)
        local g = state()
        local id = tonumber(p.id) or g.baseId
        local row = id and cfg("BaseGiantLevel", id)
        if not row then return send("ProtoID_KyojinBattleEnd", 0, { msg = "tidak bisa" }) end
        local score = scoreOf(row)
        local rewards = rewardFor(row, score)
        g.intearal = g.intearal + score
        recordClear(g, id)
        g.baseId, g.stage, g.hp, g.bossHp, g.pause = 0, 0, 0, 0, 0
        api.grant(rewards)
        api.markDirty()
        local ids, entries = passLists(g)
        ok("ProtoID_KyojinBattleEnd", {
            roleGiant = roleRecord(g),
            passIdList = ids,
            roleGiantPass = entries,
            reward = rewards,
        })
    end
end
