-- World Crusade (system 187): a boss on the world map that every fight wears down further. Offline there is always one:
-- a new boss arrives at midnight, 12:00 and 18:00. The other commanders on the ranking are computer players.
return function(api)
    local H, ok, cfg = api.H, api.ok, api.cfg
    local KIND, TEAM, RESERVE, PERK = BattleType.EWorldBoss, FORMATION_LOG_TYPE.WorldBoss, FORMATION_LOG_TYPE.WorldBossStarting, 11
    local HOUR, STARTS = 3600, { 0, 12, 18, 24 }
    local TRIES, LEVELS, OTHERS = 3, 12, 100
    local FREE, PREMIUM = 329, 330                            -- what the Behemoth Factory runs on
    local PERK_BUFF = "810031"                                -- stronger heroes against the boss
    local HERO = { 92011, 92012, 92013 }
    -- a whole server wore the real one down; this one lives as long as FIGHTS good fights of this player. Before the first
    -- fight a good one is guessed from the attack of the team: about BLOWS times that, with a full bench.
    local FIGHTS, BLOWS = 4, 40

    ------------------------------------------------------------ which boss, and until when
    local function slotAt(time)
        local t = os.date("*t", time)
        local midnight = os.time({ year = t.year, month = t.month, day = t.day, hour = 0, min = 0, sec = 0 })
        local number = 3
        while t.hour < STARTS[number] do number = number - 1 end
        local days = math.floor((midnight + 12 * HOUR) / (24 * HOUR))
        return { id = days * 3 + number, opens = midnight + STARTS[number] * HOUR, ends = midnight + STARTS[number + 1] * HOUR }
    end
    local function typeOf(id) return id % 3 + 1 end

    local function form(level, kind) return cfg("BaseMonsterFormation", (5000 + level) * 1000 + kind * 10) end

    -- the strongest level whose blows the main team can take, and the attack of that team
    local function levelFor(kind)
        local S, life, attack, n = api.save(), 0, 0, 0
        for id in tostring((S.formations[TEAM] or S.formations[100] or {}).heroListStr or ""):gmatch("(%d+),%d+") do
            local h = S.heroes[tonumber(id)]
            local r = h and api.heroRecord(h)
            if r then life, attack, n = life + r.hp, attack + r.atk, n + 1 end
        end
        local base, best = cfg("BaseHero", 100000000 + HERO[kind]), 1
        for level = 1, LEVELS do
            local row = form(level, kind)
            if row and n > 0 and base.atk * row.atkParam * 8 <= life / n then best = level end
        end
        return best, attack
    end

    -- places on the map that the game keeps for the boss; one near the player's stage
    local function placeFor(id, last)
        local list, rows = {}, ConfigMgr.Get(ConfigData.BaseChapter)
        for i = 1, rows:GetCount() do
            local row = rows:GetByIndex(i)
            if row and row.isWorldBoss == 1 and tostring(row.coordinate2):find("|") then list[#list + 1] = row.id end
        end
        table.sort(list)
        local near = 1
        for i, chapter in ipairs(list) do if chapter <= math.max(api.save().chapter.curChapter, 1) then near = i end end
        local from = math.max(near - 2, 1)
        local span = math.min(from + 2, #list) - from + 1
        local place = list[from + id % math.max(span, 1)]
        if place == last then place = list[from + (id + 1) % math.max(span, 1)] end
        return place or 4
    end

    ------------------------------------------------------------ what is saved
    -- S.worldBoss = { id = the raid, level, hp, max, place, tries = fights left, best = most damage in one fight,
    --   kills, day = { key, harm, claimed = { t1 = true } } }
    local function newBoss(w, id)
        local attack
        w.level, attack = levelFor(typeOf(id))
        w.max = math.max(math.floor(FIGHTS * (w.best > 0 and w.best or attack * BLOWS)), 1000)
        w.hp, w.place = w.max, placeFor(id + (w.kills or 0), w.place)
    end

    local settle
    local function data()
        local S, slot, today = api.save(), slotAt(os.time()), os.date("%Y%m%d")
        local w = S.worldBoss
        if not w then
            w = { best = 0, kills = 0, day = { key = today, harm = 0, claimed = {} } }
            S.worldBoss = w
        end
        if api.newDay(w.day.key, today) then
            settle(w)
            w.day = { key = today, harm = 0, claimed = {}, size = w.max }
            api.markDirty()
        end
        -- later than, not different from: a clock set back brings no new boss
        if (w.id or 0) < slot.id then
            w.id, w.tries = slot.id, TRIES + (api.hasPerk(PERK) and 1 or 0)
            newBoss(w, slot.id)
            w.day.size = w.day.size or w.max
            api.markDirty()
        end
        return w, slot
    end

    ------------------------------------------------------------ damage of the day: ranking and targets
    local function others(w, whole)
        local size, now = w.day.size or w.max or 1, os.date("*t")
        local gone = whole and 1 or (now.hour * 60 + now.min) / 1440
        local list = {}
        for i = 1, OTHERS do
            local share = 3 * (1 - (i - 1) / OTHERS) ^ 2.5 + 0.002
            list[i] = { i = i, harm = math.floor(size * share * (0.15 + 0.85 * gone)) }
        end
        return list
    end
    local function rankOf(w, whole)
        if w.day.harm <= 0 then return 0 end
        local rank = 1
        for _, one in ipairs(others(w, whole)) do if one.harm > w.day.harm then rank = rank + 1 end end
        return rank
    end

    -- parts of a boss's life, and what they pay
    local TARGETS = { { 0.05, FREE, 2, 37186, 1 }, { 0.15, FREE, 3, 37186, 2 }, { 0.3, FREE, 5, 1, 300 }, { 0.6, FREE, 5, 37187, 1 },
        { 1, PREMIUM, 2, 1, 500 }, { 2, PREMIUM, 3, 37187, 2 } }
    for i, t in ipairs(TARGETS) do t.gift = api.gift(990007000 + i, unpack(t, 2)) end
    local KILL = api.gift(990007100, PREMIUM, 5, FREE, 5, 54101, 1)
    local function goal(w, i) return math.max(math.floor((w.day.size or w.max) * TARGETS[i][1]), 1) end
    local function open(w)
        for i in ipairs(TARGETS) do if w.day.harm >= goal(w, i) and not w.day.claimed["t" .. i] then return 1 end end
        return 0
    end

    -- yesterday's place and what was not collected come by mail
    function settle(w)
        if (w.day.harm or 0) <= 0 then return end
        local rank, rows = rankOf(w, true), ConfigMgr.Get(ConfigData.BaseWorldBossRank)
        for i = 1, rows:GetCount() do
            local row = rows:GetByIndex(i)
            if row and rank >= row.minRank and rank <= row.maxRank then
                api.mail(L(17661), (L(17662):gsub("{0}", tostring(rank))), api.giftRewards(row.reward))
            end
        end
        local left = {}
        for i, t in ipairs(TARGETS) do
            if w.day.harm >= goal(w, i) and not w.day.claimed["t" .. i] then
                for _, r in ipairs(api.giftRewards(t.gift)) do left[#left + 1] = r end
            end
        end
        if #left > 0 then api.mail(L(17673), L(17674), left) end
    end

    local function red() ok("ProtoID_WorldBossRed", { redDot = open(data()) }) end
    function H.ProtoID_WorldBossRed() red() end

    function H.ProtoID_WorldBossTargetList()
        local w = data()
        local list, gifts = {}, {}
        for i, t in ipairs(TARGETS) do
            local need = goal(w, i)
            list[i] = { id = i, order = i, des = "Deal {0} damage to World Bosses today", maxProgress = need,
                progress = math.min(w.day.harm, need), reward = t.gift,
                state = w.day.claimed["t" .. i] and 2 or w.day.harm >= need and 0 or 1 }
            gifts[i] = t.gift
        end
        ok("ProtoID_WorldBossTargetList", { targetList = list, activityGiftList = api.giftRows(gifts) })
    end

    function H.ProtoID_WorldBossReceiveReward(p)
        local w, id = data(), tonumber(p.id) or 0
        if not TARGETS[id] or w.day.claimed["t" .. id] or w.day.harm < goal(w, id) then
            return api.refuse("ProtoID_WorldBossReceiveReward", "belum tercapai")
        end
        w.day.claimed["t" .. id] = true
        local rewards = api.giftRewards(TARGETS[id].gift)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_WorldBossReceiveReward", { id = id, rewardList = rewards })
        red()
    end

    api.boards = api.boards or {}
    api.boards[RANK_TYPE.WorldBossDamage] = function()
        local w, role = data(), api.roleRecord()
        local function row(id, name, icon, lv, power, score)
            return { id = id, roleId = id, serId = 1, name = name, icon = icon, headFrame = 0, curHead = 0, designation = 0, lv = lv,
                vipLv = 0, power = power, score = score, image = 0, guildId = 0, guildName = "", heroId = 0, heroLv = 0, heroStar = 0, rank = 0 }
        end
        local own = row(role.id, role.name, role.icon, role.level, role.power, w.day.harm)
        own.headFrame, own.designation, own.vipLv = role.headFrame, role.designation, role.vipLv
        local list = {}
        for _, one in ipairs(others(w)) do
            local npc = cfg("BaseArenaNpc", one.i) or {}
            list[#list + 1] = row(-one.i, api.robotName(one.i), npc.icon or 0, npc.lv or 1, npc.arenaPower or 0, one.harm)
        end
        if own.score > 0 then list[#list + 1] = own end
        table.sort(list, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.roleId > b.roleId end)
        for i, r in ipairs(list) do r.rank = i end
        return list, own
    end

    ------------------------------------------------------------ the boss itself
    local function pictures(kind)
        local hero = HERO[kind]
        return { id = kind, heroId = 100000000 + hero, showReward = "", bossMapModel = "Assets/ResSource/Model/Monster/u" .. hero .. ".prefab",
            bossImage = "Assets/ResSource/Model/HeroUI/UI_" .. hero .. "/UI_" .. hero .. ".prefab" }
    end

    function H.ProtoID_WorldBossList()
        local w, slot = data()
        local list, at = {}, slot
        for i = 1, 3 do
            list[i] = { id = at.id, openUtc = at.opens, endUtc = at.ends - 1, position = i == 1 and w.place or placeFor(at.id) }
            at = slotAt(at.ends)
        end
        ok("ProtoID_WorldBossList", { bossTipsList = list, baseWorldBossConfig = pictures(typeOf(slot.id)) })
    end

    local function info()
        local w, slot = data()
        ok("ProtoID_WorldBossInfo", { id = slot.id, hp = w.hp, maxHp = w.max, leftPlayCount = w.tries, roleMaxHarm = w.best,
            roleTodayHarm = w.day.harm, endUtc = slot.ends - 1, roleBuff = { buffId = api.hasPerk(PERK) and PERK_BUFF or "" },
            bossBuff = { buffId = "" } })
    end
    function H.ProtoID_WorldBossInfo() info() end

    function H.ProtoID_Get_WorldBossSubstitute() ok("ProtoID_Get_WorldBossSubstitute", { heroIdList = {} }) end

    function H.ProtoID_FightWorldBoss(p)
        local w = data()
        if tonumber(p.id) ~= w.id or w.tries <= 0 then return api.refuse("ProtoID_FightWorldBoss", "boss sudah pergi") end
        local zone = 500000 + w.level * 100 + typeOf(w.id)
        ok("ProtoID_FightWorldBoss", { id = w.id })
        if api.startBattle(KIND, zone, TEAM, { reserve = RESERVE, enemyHp = w.hp, enemyMax = w.max,
            buffs = api.hasPerk(PERK) and { { id = tonumber(PERK_BUFF) } } or nil }) then
            w.fight = { id = w.id, hp = w.hp }
            w.tries = w.tries - 1
            api.markDirty()
        end
    end

    api.battles[KIND] = function(p)
        local w = data()
        local fight = w.fight
        w.fight = nil
        if not fight then return end
        local harm = math.floor(math.max(tonumber(p.damageStr) or 0, 0))
        harm = harm < math.huge and harm or 0
        local record = harm > w.best and 1 or 0
        w.best, w.day.harm = math.max(w.best, harm), w.day.harm + harm
        local drops, reborn = {}, false
        -- a boss that left during the fight is not hurt any more
        if fight.id == w.id then
            w.hp = math.max(math.min(fight.hp - harm, math.floor(tonumber(p.wb_endHp) or fight.hp)), 0)
            if w.hp <= 0 then
                w.kills, reborn = w.kills + 1, true
                drops = api.giftRewards(KILL)
                api.grant(drops)
                api.event("worldBoss")
                newBoss(w, w.id)
            end
        end
        api.markDirty()
        ok("ProtoID_FightWorldBossResult", { harm = harm, newRecord = record, rank = math.max(rankOf(w), 1), rankListCount = OTHERS + 1,
            killReward = drops })
        info()
        red()
        if reborn then ok("ProtoID_WorldBossReborn_Call", { id = w.id, bossState = 1 }) end
    end

    function H.ProtoID_WorldBossReborn(p) ok("ProtoID_WorldBossReborn", { id = tonumber(p.id), newPosition = data().place }) end

    -- the perk's extra fight counts at once
    function api.moreWorldBoss()
        local w = data()
        w.tries = w.tries + 1
        api.markDirty()
        ok("ProtoID_WorldBossPri", { leftPlayCount = w.tries })
    end

    api.onEnterGame[#api.onEnterGame + 1] = function()
        H.ProtoID_WorldBossList()
        red()
    end
end
