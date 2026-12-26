-- Daily tasks, achievements and the main quest line. Progress comes from the save.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local sent = {}            -- last record pushed for each task, to push only changes

    local function state()
        local S = api.save()
        local t = S.tasks
        if not t then
            t = { mainId = 1, day = "", week = "", daily = {}, claimed = {}, drawIDList = {}, weekValue = 0,
                accumulateValue = 0, achievementValue = 0, drawAchievementIDList = {}, achievement = {} }
            S.tasks = t
        end
        local today, week = os.date("%Y%m%d"), api.period("week")
        -- later than, not different from: a clock set back starts no new day or week
        if (t.day or "") < today then
            t.day, t.daily, t.claimed = today, {}, {}
            api.markDirty()
        end
        if api.newDay(t.week, week) then
            t.week, t.weekValue, t.drawIDList = week, 0, {}
            api.markDirty()
        end
        return t
    end

    ------------------------------------------------------------ progress
    -- condition type -> counter name
    local COUNTED = { [4] = "draw", [6] = "arena", [7] = "shopBuy", [17] = "afk", [18] = "quickAfk",
        [21] = "dailyDone", [30] = "carrierUp", [38] = "dismiss", [44] = "exchange", [48] = "faction",
        [57] = "institute", [74] = "heroic", [201] = "synthesize", [217] = "recast", [235] = "expedition",
        [240] = "cityEvent", [255] = "honorCore", [273] = "rename", [274] = "community", [320] = "worldBoss" }
    -- guild and world chat need other players, so these never block a quest chain
    local AUTO = { [110] = true, [291] = true }

    local function heroStat(field, min)
        local count, best = 0, 0
        for _, h in pairs(api.save().heroes) do
            local v = h[field] or 0
            if field == "quality" then
                local base = cfg("BaseHero", h.baseId)
                v = base and base.quality or 0
            end
            if v >= min then count = count + 1 end
            if v > best then best = v end
        end
        return count, best
    end

    local function towerBest(camps)
        local tower, best = api.save().tower or {}, 0
        for _, camp in ipairs(camps) do best = math.max(best, tower["camp" .. camp] or 0) end
        return best
    end

    local function raw(c, counts)
        local S = api.save()
        local kind, p1, p2 = c.type, c.param1, c.param2
        if COUNTED[kind] then return counts[COUNTED[kind]] or 0 end
        if kind == 1 then return S.roleLevel end
        if kind == 2 then return S.chapter.curChapter * 1000 + S.chapter.curFloor end
        if kind == 9 then return select(2, heroStat("lv", 0)) end
        if kind == 15 then return towerBest({ p2 }) end
        if kind == 22 then return 1 end
        if kind == 29 then return S.carrier and S.carrier.star or 1 end
        if kind == 37 then return (heroStat("star", p2)) end
        if kind == 41 then return (heroStat("lv", p2)) end
        if kind == 42 then return S.carrier and S.carrier.level or 1 end
        if kind == 43 then return towerBest({ 1, 2, 3, 4, 5 }) end
        -- the slots themselves: some are open from the start, and the count in a save can be missing or wrong
        if kind == 45 then return api.openSlots() end
        if kind == 104 then local n = 0 for _ in pairs(S.gear and S.gear.toy or {}) do n = n + 1 end return n end
        if kind == 222 then return (heroStat("quality", p2)) end
        if kind == 238 then
            if p2 == 1 then return counts.titan or 0 end
            if p2 == 2 then return counts.godGun or 0 end
            if p2 == 6 then return counts.digitalStorm or 0 end
            return math.max(counts.miniGame or 0, (counts.titan or 0) + (counts.godGun or 0) + (counts.digitalStorm or 0))
        end
        if kind == 239 then return S.bookStar or 0 end
        if kind == 251 then return S.carrier and S.carrier.evolveRank or 1 end
        if kind == 254 then return S.carrier and S.carrier.transformRank or 1 end
        return 0
    end

    -- returns progress, target
    local function measure(conditionId, counts)
        local c = cfg("BaseCondition", conditionId)
        if not c then return 0, 1 end
        local special = (c.spProgress or 0) > 0
        local target = special and c.spProgress or math.max(c.param1 or 1, 1)
        if AUTO[c.type] or (c.type == 6 and api.locked[2600]) then return target, target end
        local value = raw(c, counts)
        if special or c.type == 2 then
            if value >= c.param1 then return target, target end
            return 0, target
        end
        return math.min(value, target), target
    end

    local function rows(name)
        local t = ConfigMgr.Get(ConfigData[name])
        local list = {}
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            if row then list[#list + 1] = row end
        end
        return list
    end

    local function changed(key, record)
        local mark = record.state .. ":" .. record.progress .. ":" .. record.id
        if sent[key] == mark then return false end
        sent[key] = mark
        return true
    end

    ------------------------------------------------------------ main quest
    -- The quest bar is the button most players go on with. A quest that asks to try a feature leads there once and then
    -- waits ("waiting") behind the next one; when it is done it comes back so that its reward can be collected.
    local function mainState(row)
        local value, target = measure(row.condition, api.save().stats or {})
        return value >= target, value
    end

    local function mainRecord()
        local t = state()
        local row, done, value = cfg("BaseMainTask", t.mainId), false, 0
        if row then done, value = mainState(row) end
        for _, id in ipairs(t.waiting or {}) do
            local other = not done and cfg("BaseMainTask", id)
            if other then
                local good, n = mainState(other)
                if good or not row then row, done, value = other, good, n end
            end
        end
        if not row then
            return { id = api.ROLE_ID, roleId = api.ROLE_ID, mainTaskId = t.lastMainId or t.mainId, state = 3,
                progress = 0 }
        end
        return { id = api.ROLE_ID, roleId = api.ROLE_ID, mainTaskId = row.id, state = done and 2 or 1,
            progress = value }
    end

    -- a shortcut was used: if it is the one of the quest on the bar, the quest has been shown
    function api.questVisited(jumpTo)
        local t = state()
        local row = cfg("BaseMainTask", t.mainId)
        local c = row and cfg("BaseCondition", row.condition)
        if not c or c.type == 2 or row.jumpTo ~= jumpTo or mainRecord().mainTaskId ~= row.id or mainState(row) then return end
        t.waiting = t.waiting or {}
        t.waiting[#t.waiting + 1] = row.id
        t.lastMainId, t.mainId = row.id, row.nextTask or 0
        api.markDirty()
        H.ProtoID_UpdateMainTask()
    end

    local jump = HandlerJumpTo.JumpFunction
    function HandlerJumpTo:JumpFunction(jumpTo, ...)
        local result = jump(self, jumpTo, ...)
        api.questVisited(jumpTo)
        return result
    end

    -- main tasks whose reward was taken: all before the current one, except those still waiting
    function api.collectedMainTasks()
        local t, list, waiting, seen = state(), {}, {}, {}
        for _, id in ipairs(t.waiting or {}) do waiting[id] = true end
        local row = cfg("BaseMainTask", 1)
        while row and row.id ~= t.mainId and not seen[row.id] do
            seen[row.id] = true
            if not waiting[row.id] then list[#list + 1] = row.id end
            row = cfg("BaseMainTask", row.nextTask or 0)
        end
        return list
    end

    function H.ProtoID_UpdateMainTask() ok("ProtoID_UpdateMainTask", { roleMainTask = mainRecord() }) end

    function H.ProtoID_GetMainTaskReward()
        local t, record = state(), mainRecord()
        local row = cfg("BaseMainTask", record.mainTaskId)
        if record.state ~= 2 or not row then
            send("ProtoID_GetMainTaskReward", 0, { msg = "tugas belum selesai" })
            return
        end
        local rewards = api.perkRewards(api.PERK.Main, api.giftRewards(row.reward))
        t.lastMainId = row.id
        if row.id == t.mainId then
            t.mainId = row.nextTask or 0
        else
            for i, id in ipairs(t.waiting) do if id == row.id then table.remove(t.waiting, i) break end end
        end
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetMainTaskReward", { roleMainTask = mainRecord(), rewardList = rewards })
    end

    ------------------------------------------------------------ daily
    local function dailyRecord(row)
        local t = state()
        local value, target = measure(row.condition, t.daily)
        local st = t.claimed[row.id] and 3 or (value >= target and 2 or 1)
        return { id = row.id, roleId = api.ROLE_ID, state = st, progress = value }
    end

    local function dailyActive()
        local t = state()
        return { id = api.ROLE_ID, drawIDList = api.copy(t.drawIDList),
            drawIDListStr = table.concat(t.drawIDList, ","), achievementValue = t.achievementValue,
            drawAchievementIDList = api.copy(t.drawAchievementIDList),
            drawAchievementIDListStr = table.concat(t.drawAchievementIDList, ","),
            accumulateValue = t.accumulateValue, weekValue = t.weekValue }
    end

    function H.ProtoID_RoleDailyTaskList()
        local list = {}
        for _, row in ipairs(rows("BaseDailyTask")) do
            local r = dailyRecord(row)
            changed("d" .. row.id, r)
            list[#list + 1] = r
        end
        ok("ProtoID_RoleDailyTaskList", { roleDailyTaskList = list })
    end

    function H.ProtoID_RoleDailyTaskActivity()
        ok("ProtoID_RoleDailyTaskActivity", { roleDailyActive = dailyActive() })
    end

    function H.ProtoID_GetRoleDailyTaskReward(p)
        local t, row = state(), cfg("BaseDailyTask", tonumber(p.taskId))
        if not row or dailyRecord(row).state ~= 2 then
            send("ProtoID_GetRoleDailyTaskReward", 0, { msg = "tugas belum selesai" })
            return
        end
        t.claimed[row.id] = true
        t.weekValue = t.weekValue + (row.activeValue or 0)
        t.accumulateValue = t.accumulateValue + (row.activeValue or 0)
        local rewards = api.giftRewards(row.reward)
        api.grant(rewards)
        api.event("dailyDone")
        ok("ProtoID_GetRoleDailyTaskReward", { roleDailyTask = dailyRecord(row), rewardList = rewards })
        H.ProtoID_RoleDailyTaskActivity()
    end

    local function contains(list, id)
        for _, v in ipairs(list) do if v == id then return true end end
        return false
    end

    function H.ProtoID_GetRoleDailyTaskActivityReward(p)
        local t, row = state(), cfg("BaseDailyActive", tonumber(p.baseId))
        local good = false
        if row and row.type == 1 and t.accumulateValue >= row.activeValue then
            t.accumulateValue, good = t.accumulateValue - row.activeValue, true
        elseif row and row.type == 2 and t.weekValue >= row.activeValue and not contains(t.drawIDList, row.id) then
            t.drawIDList[#t.drawIDList + 1], good = row.id, true
        elseif row and row.type == 3 and t.achievementValue >= row.activeValue
            and not contains(t.drawAchievementIDList, row.id) then
            t.drawAchievementIDList[#t.drawAchievementIDList + 1], good = row.id, true
        end
        if not good then
            send("ProtoID_GetRoleDailyTaskActivityReward", 0, { msg = "belum bisa diambil" })
            return
        end
        local rewards = api.giftRewards(row.reward)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetRoleDailyTaskActivityReward",
            { roleDailyActive = dailyActive(), baseId = row.id, rewardList = rewards })
    end

    ------------------------------------------------------------ achievements
    -- one open achievement per group; claiming it opens the next one
    local function openAchievements()
        local t = state()
        if not t.achievementReady then
            for _, row in ipairs(rows("BaseAchievementTask")) do
                local forServer = (row.beginServerId == 0 and row.endServerId == 0)
                    or (row.beginServerId <= 1 and row.endServerId >= 1)
                if row.initial == 1 and forServer then t.achievement[row.group] = row.id end
            end
            t.achievementReady = true
            api.markDirty()
        end
        return t.achievement
    end

    local function achievementRecord(row)
        local value, target = measure(row.condition, api.save().stats or {})
        return { id = row.id, roleId = api.ROLE_ID, state = value >= target and 2 or 1, progress = value }
    end

    function H.ProtoID_AchievementTaskList()
        local list = {}
        for group, id in pairs(openAchievements()) do
            local row = cfg("BaseAchievementTask", id)
            if row then
                local r = achievementRecord(row)
                changed("a" .. group, r)
                list[#list + 1] = r
            end
        end
        ok("ProtoID_AchievementTaskList", { achievementTaskList = list })
    end

    function H.ProtoID_GetAchievementReward(p)
        local t, row = state(), cfg("BaseAchievementTask", tonumber(p.baseId))
        if not row or openAchievements()[row.group] ~= row.id or achievementRecord(row).state ~= 2 then
            send("ProtoID_GetAchievementReward", 0, { msg = "belum selesai" })
            return
        end
        local nextRow = row.nextTask and row.nextTask > 0 and cfg("BaseAchievementTask", row.nextTask)
        t.achievement[row.group] = nextRow and nextRow.id or nil
        t.achievementValue = t.achievementValue + (row.point or 0)
        local rewards = api.giftRewards(row.reward)
        api.grant(rewards)
        api.markDirty()
        if nextRow then
            ok("ProtoID_UpdateAchievementTaskInfo", { roleAchievementTask = achievementRecord(nextRow) })
        end
        -- the window looks up the row that was claimed by taskId and reloads its list from there
        ok("ProtoID_GetAchievementReward", { removeTaskId = row.id, taskId = row.id, rewardList = rewards })
        H.ProtoID_RoleDailyTaskActivity()
    end

    ------------------------------------------------------------ pushes
    api.onEvent[#api.onEvent + 1] = function(key, n)
        local t = state()
        t.daily[key] = (t.daily[key] or 0) + n
    end

    local dailyRows
    local function getDailyRows()
        if not dailyRows then dailyRows = rows("BaseDailyTask") end
        return dailyRows
    end

    api.onRequest[#api.onRequest + 1] = function()
        local main = mainRecord()
        if changed("main", { id = main.mainTaskId, state = main.state, progress = main.progress }) then
            ok("ProtoID_UpdateMainTask", { roleMainTask = main })
        end
        for _, row in ipairs(getDailyRows()) do
            if sent["d" .. row.id] then
                local r = dailyRecord(row)
                if changed("d" .. row.id, r) then ok("ProtoID_RoleDailyTaskInfo", { roleDailyTask = r }) end
            end
        end
        for group, id in pairs(openAchievements()) do
            local row = sent["a" .. group] and cfg("BaseAchievementTask", id)
            if row then
                local r = achievementRecord(row)
                if changed("a" .. group, r) then
                    ok("ProtoID_UpdateAchievementTaskInfo", { roleAchievementTask = r })
                end
            end
        end
    end

    -- Build 7 began to count these two; what an older save already shows is not asked for again
    local function countEarlier()
        local S = api.save()
        local before = { heroic = S.story and (S.story.group or 0) > 0 and 1 or 0,
            expedition = S.expedition and S.expedition.fights or 0 }
        S.stats = S.stats or {}
        for key, n in pairs(before) do
            if n > (S.stats[key] or 0) then
                S.stats[key] = n
                api.markDirty()
            end
        end
    end

    api.onEnterGame[#api.onEnterGame + 1] = function()
        sent = {}
        countEarlier()
        local main = mainRecord()
        changed("main", { id = main.mainTaskId, state = main.state, progress = main.progress })
        ok("ProtoID_UpdateMainTask", { roleMainTask = main })
    end
end
