-- Happy Gun God / Super Shot mini game (system 124): daily tries, fight/save/reward, sweep.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local DAILY_TRIES = 3

    local function state()
        local S = api.save()
        if not S.godgun then
            S.godgun = { day = "", playTimes = DAILY_TRIES, buyDayTimes = 0, integral = 0, diff = 0,
                chapterInfo = "", pause = 0, pass = {}, passTime = {} }
        end
        local today = os.date("%Y%m%d")
        if S.godgun.day ~= today then
            S.godgun.day = today
            S.godgun.playTimes = DAILY_TRIES
            S.godgun.buyDayTimes = 0
            S.godgun.integral = 0
            api.markDirty()
        end
        return S.godgun
    end

    local function diffRow(diff)
        if not diff or diff <= 0 then return nil end
        return cfg("BaseSuperShotDifficulty", 1000 + diff) or cfg("BaseSuperShotDifficulty", diff)
    end

    local function diffCount()
        local t = ConfigMgr.Get(ConfigData.BaseSuperShotDifficulty)
        return math.max(t:GetCount(), 10)
    end

    local function record(g)
        local n = diffCount()
        local passInfo, openList, timeList = {}, {}, {}
        for i = 1, n do
            local p = g.pass[i] or { count = 0, best = 0 }
            passInfo[i] = p.count .. "," .. p.best
            openList[i] = "1"
            timeList[i] = tostring(g.passTime[i] or 0)
        end
        return {
            id = api.ROLE_ID,
            todayIsOpen = 1,
            nextRefreshTime = 0,
            playTimes = g.playTimes,
            buyDayTimes = g.buyDayTimes,
            integral = g.integral,
            diff = g.diff,
            chapterInfo = g.chapterInfo or "",
            pause = g.pause or 0,
            passInfo = passInfo,
            openInfoStr = table.concat(openList, ","),
            passTimeInfo = table.concat(timeList, ","),
        }
    end

    local function rewardFor(diff)
        local row = diffRow(diff)
        if not row then return {} end
        local giftId = (row.reward and row.reward > 0) and row.reward or (row.rewardPreview or 0)
        return giftId > 0 and api.giftRewards(giftId) or {}
    end

    local function markClear(g, diff, score)
        local p = g.pass[diff] or { count = 0, best = 0 }
        local first = p.count == 0
        p.count = p.count + 1
        if score > p.best then p.best = score end
        g.pass[diff] = p
        g.passTime[diff] = os.time()
        return first
    end

    function H.ProtoID_RoleSuperShot()
        ok("ProtoID_RoleSuperShot", { roleSuperShot = record(state()) })
    end

    function H.ProtoID_FightSuperShot(p)
        local g = state()
        local diff = tonumber(p.difficulty) or 1
        local sweep = tonumber(p.sweep) or 0
        local row = diffRow(diff)
        if not row then return send("ProtoID_FightSuperShot", 0, { msg = "level tidak ditemukan" }) end
        if g.playTimes <= 0 then return send("ProtoID_FightSuperShot", 0, { msg = "kesempatan habis" }) end
        g.playTimes = g.playTimes - 1
        if sweep == 1 then
            local rewards = rewardFor(diff)
            local best = (g.pass[diff] and g.pass[diff].best) or 100
            g.integral = math.max(best, 100)
            markClear(g, diff, g.integral)
            api.grant(rewards)
            api.markDirty()
            ok("ProtoID_FightSuperShot", { roleSuperShot = record(g), rewards = rewards })
        else
            g.diff = diff
            g.integral = 0
            g.chapterInfo = ""
            g.pause = 0
            api.markDirty()
            ok("ProtoID_FightSuperShot", { roleSuperShot = record(g) })
        end
    end

    function H.ProtoID_SetSuperShotInfo(p)
        local g = state()
        if p.chapterInfo ~= nil then g.chapterInfo = tostring(p.chapterInfo) end
        if p.integral ~= nil then g.integral = tonumber(p.integral) or g.integral end
        if p.pause ~= nil then g.pause = tonumber(p.pause) or g.pause end
        api.markDirty()
        ok("ProtoID_SetSuperShotInfo", { roleSuperShot = record(g) })
    end

    function H.ProtoID_GetSuperShotReward(p)
        local g = state()
        local diff = g.diff > 0 and g.diff or 1
        local score = tonumber(p.integral) or g.integral or 0
        local isPass = tonumber(p.isPass) or 0
        local rewards = rewardFor(diff)
        local firstReward = {}
        g.integral = score
        if isPass == 1 then
            if markClear(g, diff, score) then firstReward = api.copy(rewards) end
        else
            local cur = g.pass[diff] or { count = 0, best = 0 }
            if score > cur.best then cur.best = score end
            g.pass[diff] = cur
        end
        g.chapterInfo = ""
        g.pause = 0
        g.diff = 0
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetSuperShotReward", {
            roleSuperShot = record(g),
            rewards = rewards,
            firstReward = firstReward,
        })
    end
end
