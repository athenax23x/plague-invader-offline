-- Two more activities of Idle Survivors with an icon of their own on the main page: Weekly Missions (three groups of
-- missions, each with a chest) and the 14-day sign-in. Both start again by themselves.
return function(api)
    local H, ok, cfg = api.H, api.ok, api.cfg
    local MISSIONS, SIGN_IN = 9431, 9432
    local ART, DIAMOND = "tex://UIDynamic/Activity1/Activity1_01/anniu_", 1
    local function open() return api.packsOpen() end
    local lastGift = 990009000
    local function gift(...)
        lastGift = lastGift + 1
        return api.gift(lastGift, ...)
    end

    ------------------------------------------------------------ Weekly Missions
    -- counter of api.event, condition (the game takes the number to reach from it), text, where the button leads, gift
    local GROUPS = {
        { name = "Fight", chest = gift(50315, 1, 206, 1, DIAMOND, 3000),
            { "arena", 110447, "Fight in the arenas", "Main#WndArenaMain", gift(DIAMOND, 500) },
            { "expedition", 3004, "Fight in the Expedition", "All#WndFightMain#1", gift(330, 5) },
            { "worldBoss", 1320005, "Fight the World Crusade boss", "All#ComWorldBOSS", gift(206, 1) } },
        { name = "Grow", chest = gift(50003, 1, 206, 1, 330, 10),
            { "synthesize", 110941, "Synthesize gear", "Main#WndEquipMain#1", gift(317, 5) },
            { "recast", 111049, "Recast a watch", "All#ComHeroMain", gift(DIAMOND, 500) },
            { "dismiss", 110346, "Dismiss heroes", "Main#WndRebirthMain#6", gift(330, 5) } },
        { name = "Collect", chest = gift(54031, 1, 206, 2, 55041, 10),
            { "draw", 3010, "Recruit heroes", "Main#WndDrawCardMain", gift(206, 1) },
            { "quickAfk", 504117, "Use the quick AFK reward", "Main#WndQuicklyHangUp", gift(DIAMOND, 500) },
            { "exchange", 200003, "Exchange for gold", "Main#MoneyExChangeMain", gift(330, 5) },
            { "dailyDone", 3004, "Complete daily tasks", "All#WndTaskMain", gift(317, 5) } } }
    local missions = {}                                    -- by id
    for g, group in ipairs(GROUPS) do
        for i, m in ipairs(group) do
            missions[MISSIONS * 100 + g * 10 + i] = m
            m.id, m.group, m.key = MISSIONS * 100 + g * 10 + i, g, "m" .. g .. "_" .. i
        end
    end

    -- S.missions = { since = first day of the week, from = the counters on that day, got = { m1_1 = true, g1 = true } }
    local function week()
        local S, since = api.save(), api.period("week")
        -- later than, not different from: a clock set back starts no new week
        if not S.missions or S.missions.since < since then
            S.missions = { since = since, from = api.copy(S.stats or {}), got = {} }
            api.markDirty()
        end
        return S.missions
    end
    local function reached(m)
        local target = cfg("BaseCondition", m[2]).param1
        return math.max(math.min(((api.save().stats or {})[m[1]] or 0) - (week().from[m[1]] or 0), target), 0), target
    end
    local function roleMission(m)
        local count, target = reached(m)
        return { id = m.id, baseId = m.id, activityId = MISSIONS, refreshNum = m.group - 1, progress1 = count, progress2 = 0, progress3 = 0,
            state = week().got[m.key] and 2 or count >= target and 0 or 1 }
    end
    local function chests()
        local list = {}
        for g in ipairs(GROUPS) do list[g] = week().got["g" .. g] and 1 or 0 end
        return { id = MISSIONS, activityId = MISSIONS, rewardStr = table.concat(list, "#") }
    end
    local function groupDone(g)
        for _, m in ipairs(GROUPS[g]) do if not week().got[m.key] then return false end end
        return true
    end
    local function missionsRed()
        for g, group in ipairs(GROUPS) do
            for _, m in ipairs(group) do if roleMission(m).state == 0 then return true end end
            if groupDone(g) and not week().got["g" .. g] then return true end
        end
        return false
    end

    function H.ProtoID_GetCombinationTaskInfo(p)
        if not open() or tonumber(p.activityId) ~= MISSIONS then return api.refuse("ProtoID_GetCombinationTaskInfo", "belum tersedia") end
        local base, own, gifts, titles, groups, big = {}, {}, {}, {}, {}, {}
        for g, group in ipairs(GROUPS) do
            titles[g], groups[g], big[g] = group.name, g, group.chest
            gifts[#gifts + 1] = group.chest
            for _, m in ipairs(group) do
                base[#base + 1] = { id = m.id, taskGroup = g, condition = tostring(m[2]), text = m[3] .. " ", jumpTarget = m[4], reward = m[5] }
                own[#own + 1] = roleMission(m)
                gifts[#gifts + 1] = m[5]
            end
        end
        ok("ProtoID_GetCombinationTaskInfo", { activityId = MISSIONS, baseTaskGroup = base, roleTaskGroup = own, allReward = api.giftRows(gifts),
            baseTask = { id = MISSIONS, type = 1, title = table.concat(titles, "#"), taskGroup = table.concat(groups, "#"),
                reward = table.concat(big, "#") }, roleTask = chests() })
    end
    function H.ProtoID_GetSingleTaskReward(p)
        local m = missions[tonumber(p.roleTaskGroupId)]
        if not open() or not m or roleMission(m).state ~= 0 then return api.refuse("ProtoID_GetSingleTaskReward", "belum tersedia") end
        week().got[m.key] = true
        local rewards = api.giftRewards(m[5])
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetSingleTaskReward", { rewardList = rewards, roleTaskGroup = roleMission(m) })
        api.pushRed()
    end
    function H.ProtoID_GetCombinationTaskReward(p)
        local g = (tonumber(p.round) or -1) + 1
        if not open() or tonumber(p.activityId) ~= MISSIONS or not GROUPS[g] or not groupDone(g) or week().got["g" .. g] then
            return api.refuse("ProtoID_GetCombinationTaskReward", "belum tersedia")
        end
        week().got["g" .. g] = true
        local rewards = api.giftRewards(GROUPS[g].chest)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetCombinationTaskReward", { rewardList = rewards, roleTask = chests() })
        api.pushRed()
    end

    ------------------------------------------------------------ 14-day sign-in
    -- S.twoWeeks = { since = first day of the two weeks, got = { d1 = true }, late = days made up for }
    local DAYS = { { DIAMOND, 1000 }, { 330, 10 }, { 206, 1 }, { 317, 10 }, { 55041, 10 }, { 50003, 1 }, { 54031, 1, "SSS" },
        { DIAMOND, 3000 }, { 330, 20 }, { 206, 2 }, { 317, 20 }, { 55041, 20 }, { 50315, 1 }, { 54101, 1, "GRAND" } }
    local LATE = { 200, 300, 500 }                         -- diamonds for a missed day: the first, the second, every other one
    local ROUND = #DAYS
    -- the Monday the running two weeks began on: seconds, date
    local function began()
        local t = os.date("*t")
        local monday = t.day - (t.wday + 5) % 7
        local function at(day) return os.time({ year = t.year, month = t.month, day = day, hour = 0 }) end
        local first = at(monday)
        if math.floor(first / 604800 + 0.5) % 2 == 1 then first = at(monday - 7) end
        return first, os.date("%Y%m%d", first)
    end
    local function ends()
        local t = os.date("*t", (began()))
        return os.time({ year = t.year, month = t.month, day = t.day + ROUND, hour = 0 })
    end
    local function today() return math.max(math.min(math.floor((os.time() - began()) / 86400 + 0.05) + 1, ROUND), 1) end
    local function signs()
        local S, _, since = api.save(), began()
        if not S.twoWeeks or S.twoWeeks.since < since then
            S.twoWeeks = { since = since, got = {}, late = 0 }
            api.markDirty()
        end
        return S.twoWeeks
    end
    local function roleDay(i)
        local got = signs().got["d" .. i]
        return { id = i, day = i, status = got and 3 or i == today() and 1 or 2, drawAgainStatus = got and 3 or 2, signNum = signs().late }
    end
    local function signInfo()
        local days, own, gifts, late = {}, {}, {}, {}
        for i, price in ipairs(LATE) do late[i] = DIAMOND .. "#" .. price end
        for i, day in ipairs(DAYS) do
            days[i] = { id = i, day = i, mark = day[3] and 1 or 0, rewardText = day[3] or "", repair = table.concat(late, "|"), isAgain = 0,
                showPic = "1#Assets/ResSource/Model/HeroUI/UI_20015/UI_20015_act.prefab",
                bannerTitleText1 = "[color=#FFE36E]14-DAY[/color]", bannerTitleValue1 = "",
                bannerTitleText2 = "[color=#FFFFFF]SIGN-IN[/color]", bannerTitleValue2 = "" }
            own[i], gifts[i] = roleDay(i), { { a = day[1], b = day[2] } }
        end
        ok("ProtoID_ContinuousLoginInfo", { activityId = SIGN_IN, activityContinuousLogin = days, roleActivityList = own, activityGiftList = gifts })
    end
    function H.ProtoID_ContinuousLoginInfo(p)
        if not open() or tonumber(p.activityId) ~= SIGN_IN then return api.refuse("ProtoID_ContinuousLoginInfo", "belum tersedia") end
        signInfo()
    end
    function H.ProtoID_GetContinuousLoginGift(p)
        local i = api.whole(p.id)
        local day, own = DAYS[i], signs()
        if not open() or not day or i > today() or own.got["d" .. i] then return api.refuse("ProtoID_GetContinuousLoginGift", "belum tersedia") end
        if i < today() then
            api.pay(tostring(DIAMOND), tostring(LATE[math.min(own.late + 1, #LATE)]))
            own.late = own.late + 1
        end
        own.got["d" .. i] = true
        local rewards = { { a = day[1], b = day[2] } }
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetContinuousLoginGift", { rewardList = rewards })
        signInfo()                                         -- every day shows the price of the next one made up for
        api.pushRed()
    end

    -- on the last day the page scrolls to the row after the last one, which FairyGUI answers with an error
    api.patchWindows({ signIn = function()
        local window = require("UI/MultiSign/WndMultiSign")
        local count = window.RefreshCurDay
        function window:RefreshCurDay()
            count(self)
            self.curDay = math.min(self.curDay, ROUND - 1)
        end
        -- it waits in the line of pop-ups but never says that it was closed, so every later pop-up would be stuck.
        -- A reward collected has already taken it off the line.
        local hide = window.OnHide
        function window:OnHide(...)
            hide(self, ...)
            local done = self.data and self.data.HideFunc
            if done and HandlerMessage:GetMessageBySoloKey("ComWorldMain.SevenDay") then done() end
        end
    end })

    ------------------------------------------------------------ the two icons
    api.activity({ id = MISSIONS, activityType = 56, entryClassify = "0", name = "Weekly Missions", sort = 903, activityButton = ART .. "icon_07",
        content = "Three groups of missions that start again every Monday. Collect every mission of a group to open its chest.",
        endTime = function() return (select(2, api.period("week"))) end, showEndTime = 0, open = open, red = missionsRed })
    api.activity({ id = SIGN_IN, activityType = 3, subType = 3, entryClassify = "0", name = "14-Day Sign-in", sort = 902, activityButton = ART .. "icon_08",
        beginTime = began, endTime = ends, showEndTime = 0, open = open, red = function() return not signs().got["d" .. today()] end })

    -- a new day or week while playing, and a mission that has just been completed
    local shown, red
    api.onRequest[#api.onRequest + 1] = function()
        if not shown or not open() then return end
        local now = os.date("%Y%m%d")
        if api.newDay(shown, now) then
            shown = now
            H.ProtoID_ActivityInfoList()
            signInfo()
            H.ProtoID_GetCombinationTaskInfo({ activityId = MISSIONS })
        elseif red ~= missionsRed() then
            red = missionsRed()
            api.pushRed()
        end
    end
    api.onEnterGame[#api.onEnterGame + 1] = function()
        week() signs()
        shown, red = os.date("%Y%m%d"), missionsRed()
        if open() then signInfo() end
    end
end
