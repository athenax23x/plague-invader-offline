-- Expedition: waves of fights where life and energy carry over, with a buff to pick at each level.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local TEAM = FORMATION_LOG_TYPE.CrossSkyArenaOne
    local EVENT_SHOP = SHOP_TYPE.ExpeditionEvent
    local FULL = 10000
    local START_BUFF = 21                  -- kind of account bonus

    local function data()
        local S = api.save()
        S.expedition = S.expedition or { pass = {}, best = {}, fights = 0 }
        return S.expedition
    end

    -- "level,count;level,count" out of a map kept by level as text
    local function pairsText(map)
        local parts = {}
        for level = 1, 99 do
            if map["d" .. level] then parts[#parts + 1] = level .. "," .. map["d" .. level] end
        end
        return table.concat(parts, ";")
    end

    local function rowOf(level, wave) return cfg("BaseExpedition", level * 1000 + wave + 1) end

    local function nextMidnight()
        local now = os.time()
        local t = os.date("*t", now)
        return now + 86400 - (t.hour * 3600 + t.min * 60 + t.sec)
    end

    local function record()
        local d = data()
        local run, life = d.run or {}, {}
        for id, left in pairs(run.life or {}) do life[#life + 1] = id:sub(2) .. "," .. left end
        table.sort(life)
        return { id = api.ROLE_ID, roleId = api.ROLE_ID, chooseLevel = run.level or 0, wave = run.wave or 0,
            expeditionLevel = run.rank or 0, expeditionExp = run.exp or 0, passCntInfo = pairsText(d.pass),
            maxWaveInfo = pairsText(d.best), buffList = api.copy(run.buffs or {}),
            chooseBuffList = api.copy(run.choices or {}), leftHeroHpCache = table.concat(life, ";"),
            fightTime = d.fights, startBattle = run.level and 1 or 0, nextRefreshTime = nextMidnight(),
            power = 0, expeditionEvent = run.event or 0, stageInfo = "", reviveCount = run.revives or 0,
            haveShop = run.shop and 1 or 0, roundMaxWave = run.wave or d.lastWave or 0 }
    end

    function H.ProtoID_RoleExpeditionInfo()
        ok("ProtoID_RoleExpeditionInfo", { roleExpedition = record() })
    end

    local function levelOpen(level)
        local row = rowOf(level, 0)
        if not row then return false end
        if level == 1 then return true end
        return (row.condition == 0 or ConditionModel.CheckIsOpen(row.condition))
            and (data().pass["d" .. (level - 1)] or 0) >= row.passNum
    end

    ------------------------------------------------------------ buffs
    local buffsByGroup
    local function buffRows(group)
        if not buffsByGroup then
            buffsByGroup = {}
            local t = ConfigMgr.Get(ConfigData.BaseExpeditionBuff)
            for i = 1, t:GetCount() do
                local row = t:GetByIndex(i)
                if row then
                    buffsByGroup[row.diffGroup] = buffsByGroup[row.diffGroup] or {}
                    table.insert(buffsByGroup[row.diffGroup], row)
                end
            end
        end
        return buffsByGroup[group] or {}
    end

    local function teamHeroes()
        local S, found = api.save(), {}
        local f = S.formations[TEAM]
        if not f or not tostring(f.heroListStr):find("%d") then f = S.formations[100] end
        for id in string.gmatch(tostring(f and f.heroListStr or ""), "(%d+),%d+") do
            local h = S.heroes[tonumber(id)]
            if h then found[h.baseId] = true end
        end
        return found
    end

    local function drawChoices(run)
        local taken, heroes, pool = {}, teamHeroes(), {}
        for _, id in ipairs(run.buffs) do taken[id] = (taken[id] or 0) + 1 end
        for _, row in ipairs(buffRows(run.level)) do
            local low, high = tostring(row.adventLv):match("^(-?%d+)#(-?%d+)")
            low, high = tonumber(low) or -1, tonumber(high) or -1
            if (low < 0 or (run.rank >= low and run.rank <= high)) and (row.vipLv or 0) <= api.vipLevel()
                and (row.accessnumber <= 0 or (taken[row.id] or 0) < row.accessnumber)
                and (row.hero == 0 or heroes[row.hero]) and row.pro > 0 then
                pool[#pool + 1] = row
            end
        end
        local choices, groups = {}, {}
        while #choices < 3 do
            local total = 0
            for _, row in ipairs(pool) do
                if not groups[row.group] then total = total + row.pro end
            end
            if total <= 0 then break end
            local roll = math.random(total)
            for _, row in ipairs(pool) do
                if not groups[row.group] then
                    roll = roll - row.pro
                    if roll <= 0 then
                        choices[#choices + 1], groups[row.group] = row.id, true
                        break
                    end
                end
            end
        end
        return choices
    end

    -- run.at remembers after how many won waves each buff was picked: some grow with every win after that
    local function take(run, id)
        run.at = run.at or {}
        run.buffs[#run.buffs + 1], run.choices = id, {}
        run.at[#run.buffs] = run.wave
        api.markDirty()
    end

    local function battleBuffs(run)
        local list = {}
        for i, id in ipairs(run.buffs) do
            local row = cfg("BaseExpeditionBuff", id)
            if row then
                list[#list + 1] = { id = row.buffId, wins = run.wave - (run.at and run.at[i] or run.wave),
                    later = #run.buffs - i }
            end
        end
        return list
    end

    ------------------------------------------------------------ fights
    function H.ProtoID_ExpeditionBattleBegin(p)
        local d, level = data(), tonumber(p.group)
        if not d.run then
            if not level or not levelOpen(level) then
                send("ProtoID_ExpeditionBattleBegin", 2, { msg = "tingkat belum terbuka" })
                return
            end
            d.run = { level = level, wave = 0, rank = 0, exp = 0, buffs = {}, at = {}, choices = {}, life = {}, mp = {},
                revives = cfg("BaseGameConfig", 118).param3, rewards = {} }
            d.fights = d.fights + 1
            -- Subscribe Perks start every expedition with one buff
            if api.buffValue(START_BUFF) > 0 then
                local gift = drawChoices(d.run)[1]
                if gift then take(d.run, gift) end
            end
        end
        local run = d.run
        -- the game was closed before a buff was picked: take the first one
        if run.choices[1] then take(run, run.choices[1]) end
        local row = rowOf(run.level, run.wave)
        if run.level ~= level or not row then
            send("ProtoID_ExpeditionBattleBegin", 2, { msg = "selesaikan ekspedisi yang sedang berjalan" })
            return
        end
        run.shop = nil
        api.markDirty()
        api.event("expedition")
        ok("ProtoID_ExpeditionBattleBegin", { roleExpedition = record() })
        -- a team where every hero is down gets one last fight instead of an empty battle
        local someone = false
        for id in string.gmatch(tostring((api.save().formations[TEAM] or api.save().formations[100]).heroListStr), "(%d+),%d+") do
            if (run.life["h" .. id] or FULL) > 0 then someone = true end
        end
        api.startBattle(BattleType.EExpedition, row.formation, TEAM, { buffs = battleBuffs(run),
            state = function(id)
                local left = run.life["h" .. id] or FULL
                if not someone then left = FULL end
                return left, run.mp["h" .. id] or 0
            end })
    end

    local function collect(run, giftId)
        for _, r in ipairs(api.giftRewards(giftId)) do
            local known
            for _, have in ipairs(run.rewards) do
                if have.a == r.a then have.b, known = have.b + r.b, true end
            end
            if not known then run.rewards[#run.rewards + 1] = r end
        end
    end

    local function finish()
        local d = data()
        local run = d.run
        d.run, d.lastWave = nil, run.wave
        api.grant(run.rewards)
        api.markDirty()
        return run.rewards
    end

    local function pickEvent(run, group)
        local rows, total = {}, 0
        local t = ConfigMgr.Get(ConfigData.BaseExpeditionEvent)
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            if row and row.group == group then rows[#rows + 1], total = row, total + row.pro end
        end
        if total <= 0 then return end
        local roll, event = math.random(total), nil
        for _, row in ipairs(rows) do
            roll = roll - row.pro
            if roll <= 0 then event = row break end
        end
        run.event = event.id
        if event.eventType == 3 then
            run.shop = true
            local S, items = api.save(), {}
            for _, id in ipairs(StringUtils.SplitToNumber(event.eventValue, "#")) do
                if cfg("BaseShop", id) then items[#items + 1] = { shopId = id, leftCnt = 1, cumulateNum = 0 } end
            end
            S.shop = S.shop or {}
            S.shop[EVENT_SHOP] = { day = os.date("%Y%m%d"), items = items, refreshTimes = 0 }
        end
    end

    -- healing and reviving events offer the buffs of these groups
    local function eventChoices(eventId)
        local list, event = {}, cfg("BaseExpeditionEvent", eventId)
        if event and event.eventType == 1 then
            for _, group in ipairs(StringUtils.SplitToNumber(event.eventValue, "#")) do
                for _, row in ipairs(buffRows(group)) do list[#list + 1] = row.id end
            end
        end
        return list
    end

    local function pushEvent(run)
        if run.event then
            ok("ProtoID_ExpeditionEvent", { expeditionEventId = run.event, eventBuffList = eventChoices(run.event) })
        end
    end

    api.battles[BattleType.EExpedition] = function(p, isWin)
        local d = data()
        local run = d.run
        local row = run and rowOf(run.level, run.wave)
        if not row then
            send("ProtoID_ExpeditionBattleEnd", 0, { msg = "" })
            return
        end
        for part in string.gmatch(tostring(p.leftHpResult or ""), "[^,]+") do
            local n = StringUtils.SplitToNumber(part, "#")
            -- heroes are listed by their own number; monsters and the vehicle are not kept
            if n[1] and n[1] < 90 and n[2] and api.save().heroes[n[2]] then
                run.life["h" .. n[2]] = math.max(0, math.min(FULL, n[3] or 0))
                run.mp["h" .. n[2]] = n[4] or 0
            end
        end
        local boss = row.wave == 0
        local boxes = boss and math.max(tonumber(tostring(p.param or ""):match("^%d+,%d+,(%d+)")) or 0,
            isWin and 1 or 0) or 0
        if boss then
            local gifts = StringUtils.SplitToNumber(row.bossReward, "#")
            for i = 1, math.min(boxes, #gifts) do collect(run, gifts[i]) end
        end
        if (isWin and not boss) then
            run.wave = run.wave + 1
            api.passExp("expedition", 1)
            local key = "d" .. run.level
            d.best[key] = math.max(d.best[key] or 0, run.wave)
            collect(run, row.waveReward)
            run.exp = run.exp + (tonumber(row.experience) or 0)
            local rank = cfg("BaseExpeditionLv", run.level * 1000 + run.rank)
            if rank and rank.experience > 0 and run.exp >= rank.experience
                and cfg("BaseExpeditionLv", run.level * 1000 + run.rank + 1) then
                run.rank = run.rank + 1
                run.choices = drawChoices(run)
            end
            if row.eventGroup > 0 then pickEvent(run, row.eventGroup) end
            api.markDirty()
            pushEvent(run)
            ok("ProtoID_ExpeditionBattleEnd", { isWin = true, rewardList = {}, roleExpedition = record() })
            return
        end
        if boss and boxes > 0 then
            local key = "d" .. run.level
            d.pass[key] = (d.pass[key] or 0) + 1
            api.passExp("expedition", 1)
        end
        local rewards = finish()
        ok("ProtoID_ExpeditionBattleEnd", { isWin = isWin or boxes > 0, rewardList = rewards, roleExpedition = record() })
    end

    function H.ProtoID_ExpeditionReChallenge()
        if not data().run then
            send("ProtoID_ExpeditionReChallenge", 0, { msg = "tidak ada ekspedisi yang berjalan" })
            return
        end
        local rewards = finish()
        H.ProtoID_RoleExpeditionInfo()
        ok("ProtoID_ExpeditionReChallenge", { reward = rewards, isWin = false })
    end

    function H.ProtoID_ExpeditionChooseBuff(p)
        local run, id = data().run, tonumber(p.buffId)
        for _, choice in ipairs(run and run.choices or {}) do
            if choice == id then
                take(run, id)
                break
            end
        end
        ok("ProtoID_ExpeditionChooseBuff", { roleExpedition = record() })
    end

    -- the fight starts again with every hero healed
    function H.ProtoID_ExpeditionRevive(p)
        local run, S = data().run, api.save()
        if not run or run.revives <= 0 then
            send("ProtoID_ExpeditionRevive", 0, { msg = "kesempatan hidup lagi habis" })
            return
        end
        local item = cfg("BaseGameConfig", 118).param1
        if (S.items[item] or 0) > 0 then
            api.addItem(item, -1)
        end
        run.revives, run.life, run.mp = run.revives - 1, {}, {}
        api.markDirty()
        ok("ProtoID_ExpeditionRevive", { roleExpedition = record() })
    end

    ------------------------------------------------------------ events between fights
    function H.ProtoID_ExpeditionChooseEventBuff(p)
        local run, row = data().run, cfg("BaseExpeditionBuff", tonumber(p.buffId))
        if run and run.event and row then
            for id, left in pairs(run.life) do
                -- group 101 heals the living, 102 brings back the fallen
                if (row.diffGroup == 101 and left > 0) or (row.diffGroup == 102 and left <= 0) then
                    run.life[id] = FULL
                end
            end
            api.markDirty()
        end
        ok("ProtoID_ExpeditionChooseEventBuff", { roleExpedition = record() })
    end

    function H.ProtoID_ExpeditionEventEnd()
        local run = data().run
        if run then run.event = nil end
        api.markDirty()
        ok("ProtoID_ExpeditionEventEnd", { roleExpedition = record() })
    end

    api.onEnterGame[#api.onEnterGame + 1] = function()
        H.ProtoID_RoleExpeditionInfo()
        if data().run then pushEvent(data().run) end
    end
end
