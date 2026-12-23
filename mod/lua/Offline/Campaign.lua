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
        chapter(1)      -- the chapter list of the game needs the first chapter even before any fight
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
        api.passExp("campaign", 1)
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
        local first = row and chapter(row.group).point + 1
        local count = row and math.max(row.order - first + 1, 0) or 0
        if not row or not playable(cfg("BaseHeroBattlePoint", row.group * 100 + math.min(first, row.order)))
            or count > api.instantWins(90) then
            send("ProtoID_HeroBattleAttackQuick", 0, { msg = "stage belum terbuka" })
            return
        end
        -- wins every stage up to the chosen one at once
        api.instantWins(90, count)
        local rewards = {}
        for order = math.min(first, row.order), row.order do
            for _, r in ipairs(win(cfg("BaseHeroBattlePoint", row.group * 100 + order))) do rewards[#rewards + 1] = r end
        end
        ok("ProtoID_HeroBattleAttackQuick", { rewardList = rewards, heroBattleObj = record(row.group),
            leftChallengeTimes = TRIES, boxRewardList = {} })
        if count > 0 then announce(row) end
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

    ------------------------------------------------------------ hero stories
    -- 49 chapters of 5 stages; "curGroup/curOrder" is the last stage won
    local function story()
        local S = api.save()
        S.story = S.story or { group = 0, order = 0, chapter = 0, talk = 0 }
        return S.story
    end

    local function storyRow(chapterNo)
        return cfg("BaseHeroMemory", chapterNo * 100 + 1)
    end

    local function lastOrder(group)
        return ConfigMgr.Get(ConfigData.BaseHeroMemoryPoint):GetMaxById(group) or 5
    end

    -- true when every stage of the chapter is won; chapter 0 counts as won
    local function storyDone(chapterNo)
        local st, row = story(), storyRow(chapterNo)
        if not row then return chapterNo == 0 end
        return st.group > row.group or (st.group == row.group and st.order >= lastOrder(row.group))
    end

    local function storyRecord()
        local st, drawn = story(), {}
        for n = 1, st.chapter do
            if storyDone(n) then drawn[#drawn + 1] = storyRow(n).group end
        end
        return { curGroup = st.group, curOrder = st.order, drawGroupList = drawn, talk = st.talk,
            memoryGroup = st.chapter }
    end

    local function canOpen(chapterNo)
        local row = chapterNo and storyRow(chapterNo)
        return row ~= nil and chapterNo == story().chapter + 1 and storyDone(chapterNo - 1)
            and (row.unlock == 0 or ConditionModel.CheckIsOpen(row.unlock))
    end

    local function storyInfo()
        ok("ProtoID_RoleHeroMemory", { roleHeroMemoryPoint = storyRecord(), redDot = canOpen(story().chapter + 1) })
    end
    H.ProtoID_RoleHeroMemory = storyInfo

    function H.ProtoID_CanJoin(p)
        ok("ProtoID_CanJoin", { bJoin = canOpen(math.floor((tonumber(p.baseId) or 0) / 100)) })
    end

    function H.ProtoID_UnlockGroup(p)
        local n = tonumber(p.memoryGroupId)
        local good = canOpen(n)
        if good then
            story().chapter = n
            api.markDirty()
        end
        ok("ProtoID_UnlockGroup", { bJoin = good, roleHeroMemoryPoint = storyRecord() })
    end

    function H.ProtoID_RecordeTalk(p)
        story().talk = tonumber(p.talkId) or 0
        api.markDirty()
        ok("ProtoID_RecordeTalk", { roleHeroMemoryPoint = storyRecord() })
    end

    local function nextStage(row)
        local st, chapterRow = story(), storyRow(story().chapter)
        if not row or not chapterRow or row.group ~= chapterRow.group then return false end
        return row.order == (st.group == row.group and st.order or 0) + 1
    end

    local pendingStory

    function H.ProtoID_FightHeroMemoryPoint(p)
        local row = cfg("BaseHeroMemoryPoint", tonumber(p.pointId))
        if not nextStage(row) then
            send("ProtoID_FightHeroMemoryPoint", 0, { msg = "stage belum terbuka" })
            return
        end
        pendingStory = row.id
        api.event("heroic")
        ok("ProtoID_FightHeroMemoryPoint", {})
        api.startBattle(BattleType.HeroMemory, row.formationId, FORMATION_LOG_TYPE.HeroMemory)
    end

    api.battles[BattleType.HeroMemory] = function(_, isWin)
        local row = pendingStory and cfg("BaseHeroMemoryPoint", pendingStory)
        pendingStory = nil
        if not nextStage(row) then
            send("ProtoID_FightHeroMemoryPointResult", 0, { msg = "" })
            return
        end
        local rewards = {}
        if isWin then
            story().group, story().order = row.group, row.order
            rewards = api.giftRewards(row.passReward)
            api.grant(rewards)
            api.markDirty()
        end
        ok("ProtoID_FightHeroMemoryPointResult", { isWin = isWin, isPerfectWin = isWin,
            conditionResult = { isWin and 1 or 0 }, rewardList = rewards, roleHeroMemoryPoint = storyRecord() })
        if isWin and row.order == lastOrder(row.group) then
            local gift = api.giftRewards(storyRow(story().chapter).gift)
            api.grant(gift)
            ok("ProtoID_DrawHeroMemoryGift", { rewardList = gift, roleHeroMemoryPoint = storyRecord() })
        end
    end

    api.onEnterGame[#api.onEnterGame + 1] = function()
        H.ProtoID_HeroBattleGetInfo()
        storyInfo()
    end
end
