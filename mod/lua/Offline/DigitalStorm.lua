-- Digital Storm mini game (system 138): daily tries, battle begin/stay/finish, sweep.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local DAILY_TRIES = 3

    local function state()
        local S = api.save()
        if not S.digitalStorm then
            S.digitalStorm = { day = "", playTimes = DAILY_TRIES, buyDayTimes = 0, difficulty = 0,
                baseId = 0, intearal = 0, stageInfo = "", levels = {} }
        end
        local today = os.date("%Y%m%d")
        if api.newDay(S.digitalStorm.day, today) then
            S.digitalStorm.day = today
            S.digitalStorm.playTimes = DAILY_TRIES
            S.digitalStorm.buyDayTimes = 0
            S.digitalStorm.intearal = 0
            api.markDirty()
        end
        return S.digitalStorm
    end

    local function roleRecord(g)
        return {
            id = api.ROLE_ID,
            key = api.ROLE_ID,
            arrayIndex = 0,
            todayIsOpen = 1,
            playTimes = g.playTimes,
            buyDayTimes = g.buyDayTimes,
            difficulty = (g.baseId or 0) > 0 and g.difficulty or 0,   -- the unfinished run, 0 when there is none
            baseId = g.baseId,
            intearal = g.intearal,
            stageInfo = g.stageInfo or "",
            time = 0,
        }
    end

    local function levelList(g)
        local list = {}
        local t = ConfigMgr.Get(ConfigData.BaseBlockBasics)
        for i = 1, t:GetCount() do
            local r = t:GetByIndex(i)
            if r then
                local info = g.levels[r.id] or { passNum = 0, perfectPassNum = 0, maxInteger = 0 }
                list[#list + 1] = {
                    roleId = api.ROLE_ID,
                    id = r.id,
                    key = r.id,
                    arrayIndex = 0,
                    isOpen = 1,
                    passNum = info.passNum,
                    perfectPassNum = info.perfectPassNum,
                    maxInteger = info.maxInteger,
                }
            end
        end
        return list
    end

    local function rewardFor(giftId)
        local id = tonumber(giftId) or 0
        return id > 0 and api.giftRewards(id) or {}
    end

    local function markClear(g, id, score, isPass)
        local info = g.levels[id] or { passNum = 0, perfectPassNum = 0, maxInteger = 0 }
        local first = isPass == 1 and info.passNum == 0
        if isPass == 1 then
            info.passNum = info.passNum + 1
            info.perfectPassNum = info.perfectPassNum + 1
        end
        if score > info.maxInteger then info.maxInteger = score end
        g.levels[id] = info
        return first
    end

    function H.ProtoID_PlayerDigitalStormLevelData()
        local g = state()
        ok("ProtoID_PlayerDigitalStormLevelData", { roleBlock = roleRecord(g), list = levelList(g) })
    end

    function H.ProtoID_PlayerDigitalStormBattleBegan(p)
        local g = state()
        local id = tonumber(p.id)
        local isSweep = tonumber(p.isSweep) or 0
        local row = id and cfg("BaseBlockBasics", id)
        if not row then return send("ProtoID_PlayerDigitalStormBattleBegan", 0, { msg = "level tidak ditemukan" }) end
        -- the page never shows this count: a run costs a game voucher and those do not run out
        g.playTimes = math.max(g.playTimes - 1, 0)
        api.event("digitalStorm")
        api.event("miniGame")
        if isSweep == 1 then
            local best = (g.levels[id] and g.levels[id].maxInteger) or (tonumber(row.needPoint) or 100)
            g.intearal = best   -- the score the page offers the sweep for
            local rewards = api.miniGameReward(MINI_GAME_TYPE.Digital, row.difficulty, g.intearal)
            markClear(g, id, g.intearal, 1)
            api.grant(rewards)
            api.markDirty()
            ok("ProtoID_PlayerDigitalStormOpenPush", { list = levelList(g) })
            ok("ProtoID_PlayerDigitalStormBattleBegan", { roleBlock = roleRecord(g), rewardList = rewards })
        else
            g.baseId = id
            g.difficulty = row.difficulty or 1
            g.intearal = 0
            g.stageInfo = ""
            api.markDirty()
            ok("ProtoID_PlayerDigitalStormBattleBegan", { roleBlock = roleRecord(g) })
        end
    end

    function H.ProtoID_PlayerDigitalStormBattleStay(p)
        local g = state()
        if p.integer ~= nil then g.intearal = tonumber(p.integer) or g.intearal end
        if p.stageInfo ~= nil then g.stageInfo = tostring(p.stageInfo) end
        api.markDirty()
        ok("ProtoID_PlayerDigitalStormBattleStay", { roleBlock = roleRecord(g) })
    end

    function H.ProtoID_PlayerDigitalStormBattleFinish(p)
        local g = state()
        local id = tonumber(p.id) or g.baseId
        local row = id and cfg("BaseBlockBasics", id)
        if not row then return send("ProtoID_PlayerDigitalStormBattleFinish", 0, { msg = "tidak bisa" }) end
        local score = tonumber(p.integer) or g.intearal or 0
        local isPass = tonumber(p.isPass) or 0
        local rewards = api.miniGameReward(MINI_GAME_TYPE.Digital, row.difficulty, score)
        local first = markClear(g, id, score, isPass)
        local firstReward = first and rewardFor(row.firstPassReward) or {}
        g.intearal = score
        g.baseId = 0
        g.stageInfo = ""
        api.grant(rewards)
        if #firstReward > 0 then api.grant(firstReward) end
        api.markDirty()
        ok("ProtoID_PlayerDigitalStormOpenPush", { list = levelList(g) })
        ok("ProtoID_PlayerDigitalStormBattleFinish", {
            roleBlock = roleRecord(g),
            rewardList = rewards,
            firstReward = firstReward,
            eventId = id,
            battleResult = isPass == 1 and 2 or 1,
        })
    end
end
