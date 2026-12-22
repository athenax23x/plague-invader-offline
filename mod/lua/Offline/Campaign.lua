-- Hero campaign: chapters of 18 two-round stages with stars and chapter star boxes.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local TEAMS = { 111, 112 }        -- the two campaign formations
    local TRIES = 999

    local function chapters()
        local S = api.save()
        S.campaign = S.campaign or {}
        return S.campaign
    end

    local function chapter(group)
        local list = chapters()
        -- saved by chapter number as text, so the save file keeps them as a map
        local key = "c" .. group
        list[key] = list[key] or { point = 0, stars = {}, drawn = {} }
        return list[key]
    end

    local function record(group)
        local c, stars = chapter(group), {}
        for order = 1, c.point do
            local row = cfg("BaseHeroBattlePoint", group * 100 + order)
            if row and row.cruxPoint == 1 and c.stars["p" .. order] then stars[#stars + 1] = order .. ":1,1,1" end
        end
        return { id = group, roleId = api.ROLE_ID, groupId = group, nowPoint = c.point,
            drawStarRewardStr = table.concat(c.drawn, ","), cruxPointStar = table.concat(stars, "#") }
    end

    local function complete(group)
        return chapter(group).point >= 18 or not cfg("BaseHeroBattlePoint", group * 100 + chapter(group).point + 1)
    end

    -- the first stage not cleared yet may be fought, and any cleared one again
    local function playable(row)
        if not row then return false end
        if row.group > 1 and not complete(row.group - 1) then return false end
        return row.order <= chapter(row.group).point + 1
    end

    local function info()
        local list = {}
        for group = 1, 90 do
            local c = chapters()["c" .. group]
            if c then list[#list + 1] = record(group) end
        end
        return list
    end

    function H.ProtoID_HeroBattleGetInfo()
        ok("ProtoID_HeroBattleGetInfo", { heroBattleInfoList = info(), leftChallengeTimes = TRIES })
    end

    -- marks the stage cleared and pays what has not been paid before
    local function win(row)
        local c, rewards = chapter(row.group), {}
        local function pay(giftId)
            for _, r in ipairs(api.giftRewards(giftId)) do rewards[#rewards + 1] = r end
        end
        if row.order == c.point + 1 then
            c.point = row.order
            pay(row.passReward)
        end
        if row.cruxPoint == 1 and not c.stars["p" .. row.order] then
            c.stars["p" .. row.order] = true
            pay(row.starReward2)
            pay(row.starReward3)
        end
        api.grant(rewards)
        api.markDirty()
        return rewards
    end

    local function announce(row)
        if row.order == 18 and cfg("BaseHeroBattlePoint", (row.group + 1) * 100 + 1)
            and not chapters()["c" .. (row.group + 1)] then
            chapter(row.group + 1)
            api.markDirty()
            ok("ProtoID_HeroBattlePushNew", { roleHeroBattle = record(row.group + 1) })
        end
    end

    local pending

    function H.ProtoID_HeroBattleAttack(p)
        local row = cfg("BaseHeroBattlePoint", tonumber(p.id))
        if not playable(row) then
            send("ProtoID_HeroBattleAttack", 2, { msg = "stage belum terbuka" })
            return
        end
        pending = row.id
        ok("ProtoID_HeroBattleAttack", {})
        api.startBattle(BattleType.EHeroBattle, { row.formationId, row.formationId2 }, TEAMS)
    end

    api.battles[BattleType.EHeroBattle] = function(_, isWin)
        local row = pending and cfg("BaseHeroBattlePoint", pending)
        pending = nil
        if not row then
            send("ProtoID_HeroBattleAttackResult", 0, { msg = "" })
            return
        end
        local rewards = isWin and win(row) or {}
        ok("ProtoID_HeroBattleAttackResult", { isWin = isWin, heroBattleObj = record(row.group),
            leftChallengeTimes = TRIES, rewardList = rewards, boxRewardList = {},
            starList = isWin and { 1, 1, 1 } or { 0, 0, 0 } })
        if isWin then announce(row) end
    end

    function H.ProtoID_HeroBattleAttackQuick(p)
        local row = cfg("BaseHeroBattlePoint", tonumber(p.id))
        if not playable(row) or row.order > chapter(row.group).point then
            send("ProtoID_HeroBattleAttackQuick", 0, { msg = "selesaikan stage ini dulu" })
            return
        end
        ok("ProtoID_HeroBattleAttackQuick", { rewardList = win(row), heroBattleObj = record(row.group),
            leftChallengeTimes = TRIES, boxRewardList = {} })
    end

    function H.ProtoID_HeroBattleGetStarReward(p)
        local group, index = tonumber(p.id), tonumber(p.starIndex)
        local row = group and cfg("BaseHeroBattle", group)
        local c = row and chapter(group)
        local have = 0
        for _ in pairs(c and c.stars or {}) do have = have + 3 end
        local need = row and row["battleStar" .. tostring(index)]
        for _, i in ipairs(c and c.drawn or {}) do
            if i == index then need = nil end
        end
        if not need or need <= 0 or have < need then
            send("ProtoID_HeroBattleGetStarReward", 0, { msg = "belum bisa diambil" })
            return
        end
        c.drawn[#c.drawn + 1] = index
        local rewards = api.giftRewards(row["starReward" .. index])
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_HeroBattleGetStarReward", { rewardList = rewards, heroBattleObj = record(group) })
    end

    api.onEnterGame[#api.onEnterGame + 1] = function() H.ProtoID_HeroBattleGetInfo() end
end
