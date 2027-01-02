-- The two arenas with three teams on each side: Pinnacle Arena (stars) and the 3v3 Arena (points). Opponents come from
-- Bots.lua; the higher the player stands, the closer they are to an equal. All three rounds are fought on the phone and
-- the better of three wins. A season lasts from Monday to Sunday.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local BOT = 700000000            -- bots here have numbers above zero: the game looks others up in its own robot table
    local ROBOTS = 4999              -- names and faces
    local BOARD = 100                -- places of a ranking held by bots
    local PLAYER_ZONE = 10
    local DAY = 86400

    local SKY = { key = "sky", fight = BattleType.ESkyArena, board = RANK_TYPE.SkyArena, start = 1000,
        teams = { FORMATION_LOG_TYPE.SkyArenaOne, FORMATION_LOG_TYPE.SkyArenaTwo, FORMATION_LOG_TYPE.SkyArenaThree },
        top = 2000, low = 1500 }     -- points of the first and of the last place on the ranking
    local PEAK = { key = "peak", fight = BattleType.PinnacleArena, board = RANK_TYPE.PinnacleArena, start = 0,
        teams = { FORMATION_LOG_TYPE.pinnacleArenaOne, FORMATION_LOG_TYPE.pinnacleArenaTwo, FORMATION_LOG_TYPE.PinnacleArenaThree },
        top = 110, low = 46 }
    local MODES = { SKY, PEAK }

    -- how far below the player the opponents of a score stand
    local PEAK_STEPS = { 10, 19, 31, 46, 61 }      -- where the game's own star rewards begin
    function SKY.gap(score) return math.max(math.min(5 - math.floor((score - SKY.start) / 100), 5), 0) end
    function PEAK.gap(score)
        local gap = 5
        for _, stars in ipairs(PEAK_STEPS) do if score >= stars then gap = gap - 1 end end
        return gap
    end

    local function week()
        local t = os.date("*t")
        local from = os.time({ year = t.year, month = t.month, day = t.day - (t.wday + 5) % 7, hour = 0 })
        return from, from + 7 * DAY - 1
    end

    local function maxStars() return ConfigMgr.Get(ConfigData.BasePeakArenaDivision):GetCount() - 1 end

    -- the power of an opponent split over its teams as the player's is, without losing a point to rounding
    local function split(power, each)
        local out, sum, own, given = {}, 0, 0, 0
        for _, one in ipairs(each) do sum = sum + one end
        for i, one in ipairs(each) do
            own = own + one
            out[i] = math.floor(power * own / math.max(sum, 1)) - given
            given = given + out[i]
        end
        return out
    end

    ------------------------------------------------------------ bots
    local function botRole(gap, npc) return BOT + gap * 10000 + npc end
    local function botOf(roleId)
        local n = (tonumber(roleId) or 0) - BOT
        local gap, npc = math.floor(n / 10000), n % 10000
        if n < 0 or n ~= math.floor(n) or gap > api.BOT_GAPS or npc < 1 or npc > ROBOTS then return end
        return gap, npc
    end

    -- own: what the player's teams are measured by, or power: what this opponent had in a fight
    local function botRecord(roleId, score, own, power)
        local gap, npc = botOf(roleId)
        return { id = roleId, roleId = roleId, serId = 1, name = api.robotName(npc), icon = (cfg("BaseArenaNpc", npc) or {}).icon or 0,
            headFrame = 0, curHead = 0, designation = 0, lv = math.max(api.save().roleLevel - gap, 1), vipLv = 0, viplv = 0,
            power = power or api.rivalPower(own, api.botEdge(gap, npc)), score = score, rank = 0, evolveRank = npc % 5 + 1,
            carrierSkin = 0, carrierPartId = 0, image = 0, guildId = 0, guildName = "", worshipNum = 0,
            heroId = 0, heroLv = 0, heroStar = 0 }
    end

    local function selfRecord(mode, score, rank, sum)
        local me, carrier = api.roleRecord(), api.carrierRecord and api.carrierRecord() or {}
        return { id = me.id, roleId = me.id, serId = 1, name = me.name, icon = me.icon, headFrame = me.headFrame, curHead = 0,
            designation = me.designation, lv = me.level, vipLv = me.vipLv, viplv = me.vipLv, power = sum, score = score, rank = rank,
            evolveRank = math.max(tonumber(carrier.evolveRank) or 1, 1), carrierSkin = 0, carrierPartId = 0, image = me.image,
            guildId = 0, guildName = "", worshipNum = 0, heroId = 0, heroLv = 0, heroStar = 0 }
    end

    -- the player's place: among the bots of the ranking, or below them down to 4999
    local function placeOf(mode, score, fought)
        if not fought then return 0 end
        for i = 1, BOARD do
            if score >= math.floor(mode.top - (mode.top - mode.low) * (i - 1) / (BOARD - 1)) then return i end
        end
        return math.min(BOARD + 1 + math.floor((mode.low - score) * (4998 - BOARD) / (mode.low - mode.start)), 4999)
    end

    local function board(mode, score, rank, seed)
        local reference, sum = api.reference(mode.teams)
        local own, list = selfRecord(mode, score, rank, sum), {}
        for i = 1, BOARD do
            local points = math.floor(mode.top - (mode.top - mode.low) * (i - 1) / (BOARD - 1))
            if i == rank then list[#list + 1] = own end
            if #list < BOARD then
                local r = botRecord(botRole(mode.gap(points), (i * 37 + seed * 101) % ROBOTS + 1), points, reference)
                list[#list + 1] = r
                r.rank = #list
            end
        end
        return list, own
    end

    -- the Championship brings one team by the same rules
    api.botRole, api.botRecord, api.selfRecord = botRole, botRecord, selfRecord
    api.botOf, api.ROBOTS = botOf, ROBOTS
    api.cardModes = { SKY, PEAK }

    ------------------------------------------------------------ the player's standing, new days and seasons
    local function gift(name, kind, value, by)
        local t = ConfigMgr.Get(ConfigData[name])
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            if row and row.type == kind and value >= row.min and value <= row.max
                and (not row.season or by == nil or row.season == by) then return api.giftRewards(row.reward) end
        end
        return {}
    end

    local TITLE = { sky = "Hadiah arena 3v3", peak = "Hadiah Pinnacle Arena" }
    local TABLE = { sky = "BaseSkyArenaReward", peak = "BasePeakArenaReward" }

    local function data(mode)
        local S, today = api.save(), os.date("%Y%m%d")
        S.arena3 = S.arena3 or {}
        local a = S.arena3[mode.key]
        local from = week()
        if not a then
            a = { score = mode.start, best = mode.start, seasonBest = mode.start, first = from, season = 1, week = os.date("%Y%m%d", from), records = {}, nextRecord = 1,
                history = {}, used = 0, dayWins = 0, weekWins = 0, weekFights = 0, fights = 0, wins = 0, streak = 0,
                dayGifts = {}, winGifts = {}, seasonGifts = {}, seasonFights = 0 }
            S.arena3[mode.key] = a
        end
        local rank = placeOf(mode, a.score, a.seasonFights > 0)
        if api.newDay(a.day, today) then
            -- yesterday's stars are paid once, on the next day the game is opened
            if a.day and mode == PEAK and a.seasonFights > 0 then
                api.mail(TITLE.peak, "Bintang kamu: " .. a.score, gift(TABLE.peak, 2, a.score))
            end
            a.day, a.used, a.dayWins, a.dayGifts, a.winGifts = today, 0, 0, {}, {}
            api.markDirty()
        end
        local thisWeek = os.date("%Y%m%d", from)
        if api.newDay(a.week, thisWeek) then
            if rank > 0 then
                api.mail(TITLE[mode.key], "Musim selesai, peringkat kamu: " .. rank,
                    gift(TABLE[mode.key], mode == PEAK and 3 or 4, rank, mode == SKY and "1#1" or nil))
            end
            a.history[tostring(a.season)] = { score = a.score, rank = rank }
            a.season = math.max(math.floor((from - a.first) / (7 * DAY) + 0.5) + 1, a.season + 1)
            if mode == PEAK then a.score = (cfg("BasePeakArenaDivision", a.score + 1001) or {}).seasonReset or 0
            else a.score = mode.start + math.floor((a.score - mode.start) / 2) end
            a.week, a.weekWins, a.weekFights, a.seasonGifts, a.seasonFights, a.seasonBest = thisWeek, 0, 0, {}, 0, a.score
            api.markDirty()
        end
        return a
    end

    local function myPlace(mode)
        local a = data(mode)
        return placeOf(mode, a.score, a.seasonFights > 0)
    end

    api.boards = api.boards or {}
    for _, mode in ipairs(MODES) do
        api.boards[mode.board] = function()
            local a = data(mode)
            return board(mode, a.score, myPlace(mode), a.season)
        end
    end
    api.boards[RANK_TYPE.PinnacleArenaCur] = api.boards[RANK_TYPE.PinnacleArena]
    -- earlier seasons
    api.boards[RANK_TYPE.PinnacleArenaRecord] = function(p)
        local a = data(PEAK)
        local season = math.floor(tonumber(p and p.groupID) or a.season - 1)
        local then_ = a.history[tostring(season)] or { score = 0, rank = 0 }
        return board(PEAK, then_.score, then_.rank, season)
    end

    -- the card of an opponent, one request for each of its teams
    function api.botCard(roleId, formationType)
        local gap, npc = botOf(roleId)
        if not gap then return end
        for _, mode in ipairs(api.cardModes) do
            for team, kind in ipairs(mode.teams) do
                if kind == formationType then
                    local power, _, each = api.matched(mode.teams, api.botEdge(gap, npc))
                    -- a mode of single teams says itself how strong its opponent is
                    if mode.power then power = mode.power(roleId) end
                    local formation, list, titan, carriers = api.botFormation(npc, gap, kind, team,
                        mode.power and power or split(power, each)[team], roleId, mode.teams, mode.fight)
                    local info = api.roleRecord()
                    for key, value in pairs(botRecord(roleId, 0, nil, power)) do info[key] = value end
                    info.heroPower, info.maxPower = info.power, info.power
                    return { formation = formation, heroList = list, titan = titan, carrierList = carriers, roleInfo = info,
                        power = formation.power }
                end
            end
        end
    end

    -- one of three opponents is a step harder than the player's score asks for
    local function pickBot(mode)
        local gap = mode.gap(data(mode).score)
        if math.random(3) == 1 then gap = math.max(gap - 1, 0) end
        return botRole(gap, math.random(ROBOTS))
    end

    ------------------------------------------------------------ fights
    local pending

    local function begin(mode, roleId)
        local gap, npc = botOf(roleId)
        local power, share = api.matched(mode.teams, api.botEdge(gap, npc))
        pending = { mode = mode, id = roleId, power = power }
        return api.startBattle(mode.fight, { PLAYER_ZONE, PLAYER_ZONE, PLAYER_ZONE }, mode.teams,
            { rivals = api.botTeams(npc, gap, 3, mode.teams), share = share })
    end

    local function record(a, mode, r, isWin, change)
        table.insert(a.records, 1, { id = a.nextRecord, lv = r.lv, icon = r.icon, name = r.name, vipLv = 0, headFrame = 0,
            designation = 0, isWin = isWin, time = os.time() * 1000, score = change, scoreChange = change, serId = 1,
            isAttack = 1, bfId = 0, roleId = r.roleId, targetId = r.roleId, power = r.power, arenaPower = r.power })
        a.nextRecord = a.nextRecord + 1
        while #a.records > 30 do table.remove(a.records) end
    end

    -- Ends the running fight once and pays it. isWin nil: skipped, rounds that were not fought go to the stronger team.
    local function settle(mode, isWin)
        local fight = pending
        pending = nil
        local a = data(mode)
        local target = botRecord(fight.id, 0, nil, fight.power)
        local rounds, wins = api.fightReport(mode.fight, target, isWin), 0
        for _, round in ipairs(rounds) do if round.result == 1 then wins = wins + 1 end end
        isWin = wins * 2 > #rounds
        a.fights, a.seasonFights, a.weekFights = a.fights + 1, a.seasonFights + 1, a.weekFights + 1
        a.streak = isWin and a.streak + 1 or 0
        if isWin then a.wins, a.dayWins, a.weekWins = a.wins + 1, a.dayWins + 1, a.weekWins + 1 end
        local before = a.score
        a.score = mode.change(a, isWin)
        a.best, a.seasonBest = math.max(a.best, a.score), math.max(a.seasonBest, a.score)
        record(a, mode, target, isWin, a.score - before)
        api.markDirty()
        api.event("arena")
        return isWin, a.score - before, rounds, target
    end

    function PEAK.change(a, isWin)
        local rule = cfg("BaseGameConfig", 185) or { param1 = 3, param2 = 1 }
        if not isWin then return math.max(a.score - 1, 0) end
        return math.min(a.score + 1 + (a.streak >= rule.param1 and rule.param2 or 0), maxStars())
    end
    function SKY.change(a, isWin) return isWin and a.score + 25 + math.random(0, 10) or math.max(a.score - 15, 0) end

    ------------------------------------------------------------ Pinnacle Arena
    local COIN = { sky = 60, peak = 12 }         -- what the arena's own shop takes

    local function peakRole()
        local a = data(PEAK)
        return { id = api.ROLE_ID, score = a.score, dayChallengeCnt = a.used, dayWinCnt = a.dayWins, maxRank = myPlace(PEAK),
            challengeCnt = a.fights, winCnt = a.wins, historyScore = a.best, seasonMaxScore = a.seasonBest, continueLost = 0,
            continueWin = a.streak, worshipStr = "", drawWeekChallengeGiftStr = "", weekChallengeCnt = a.weekFights, buyTimes = 0,
            drawDayChallengeGiftStr = table.concat(a.dayGifts, ","), drawDayWinGiftStr = table.concat(a.winGifts, ","),
            drawScoreGiftStr = table.concat(a.seasonGifts, ","), offlineScore = 0 }
    end

    function H.ProtoID_newRoleCrossArenaInfo()
        local role, a, from, to = peakRole(), data(PEAK), week()
        ok("ProtoID_newRoleCrossArenaInfo", { roleCrossArena = role, offlineScore = 0,
            globalPeakArenaCrossTime = 4102444800,      -- from here on a season would last two weeks: never
            crossArenaInfo = { id = 1, season = a.season, openTime = a.first * 1000, beginTime = from * 1000, endTime = to * 1000 } })
    end

    -- the game asks the server list for the server's first day, which the list does not have
    for _, class in ipairs({ CrossArenaData, CrossPinnacleArenaData }) do
        function class:SetOpenDay(value) self.nOpenTime, self.nOpenDay = math.floor(value / 1000), 0 end
    end

    -- the old cross-server arena stays closed, but its shop hangs on this day and is Pinnacle Arena's shop now
    function H.ProtoID_CrossArenaOpenDay()
        ok("ProtoID_CrossArenaOpenDay", { openTime = data(PEAK).first * 1000, isOpen = false })
    end
    function H.ProtoID_newGetCrossArenaOpenDay()
        ok("ProtoID_newGetCrossArenaOpenDay", { openTime = data(PEAK).first * 1000, isOpen = true })
    end

    -- gifts of both arenas: which counter opens them and where they are remembered
    local function claim(mode, baseId, kinds)
        local a, row = data(mode), cfg(TABLE[mode.key], tonumber(baseId))
        local kind = row and kinds[row.type]
        if not kind or (row.season and row.season ~= "1#1" and row.season ~= "1#9999") then return end
        if a[kind[1]] < row.param then return end
        for _, id in ipairs(a[kind[2]]) do if id == row.id then return end end
        table.insert(a[kind[2]], row.id)
        local rewards = api.giftRewards(row.reward)
        api.grant(rewards)
        api.markDirty()
        return rewards
    end

    function H.ProtoID_newDrawCrossArenaReward(p)
        local rewards = claim(PEAK, p.baseId, { [6] = { "used", "dayGifts" }, [7] = { "dayWins", "winGifts" }, [8] = { "seasonBest", "seasonGifts" } })
        if not rewards then return send("ProtoID_newDrawCrossArenaReward", 0, { msg = "belum bisa diambil" }) end
        ok("ProtoID_newDrawCrossArenaReward", { roleCrossArena = peakRole(), rewardList = rewards })
    end

    local offered
    function H.ProtoID_newMatchCrossArena()
        local a = data(PEAK)
        if a.used >= PinnacleArenaModel.GetDayChallengeLimit() then
            return send("ProtoID_newMatchCrossArena", 0, { msg = "jatah tanding hari ini habis" })
        end
        api.rescout(PEAK.teams)
        local own = api.reference(PEAK.teams)
        offered = pickBot(PEAK)
        -- the window runs through a few faces before it stops at the opponent
        local list = { botRecord(offered, math.max(a.score + math.random(-2, 2), 0), own) }
        for i = 2, 5 do list[i] = botRecord(pickBot(PEAK), a.score, own) end
        for _, r in ipairs(list) do r.score = math.min(r.score, maxStars()) end
        ok("ProtoID_newMatchCrossArena", { targetId = offered, randomList = list })
    end

    function H.ProtoID_newFightCrossArena(p)
        local a, roleId = data(PEAK), tonumber(p.targetId)
        if not roleId or roleId ~= offered or a.used >= PinnacleArenaModel.GetDayChallengeLimit() then
            UIWindManage.HideWind("WndCrossArenaMatch")
            return send("ProtoID_newFightCrossArena", 0, { msg = "lawan tidak ada" })
        end
        offered, a.used = nil, a.used + 1
        api.markDirty()
        DataMgr.Get(CrossPinnacleArenaData):ClearAttackResult()
        -- the game takes a recorded fight for the answer; without one it would hold back every later challenge
        HandlerServer.ReceiveClientCallBack(netEventIDs.ProtoID_newFightCrossArena)
        begin(PEAK, roleId)
    end

    local function endPeak(isWin)
        local won, change = settle(PEAK, isWin)
        local rewards = { { a = COIN.peak, b = won and 60 or 20 } }
        api.grant(rewards)
        ok("ProtoID_newFightCrossArenaResult", { isWin = won, scoreChange = change, roleCrossArena = peakRole(), rewardList = rewards })
    end

    -- the skip button asks for the result while the fight still runs
    function H.ProtoID_newFightCrossArenaResult()
        if not pending or pending.mode ~= PEAK then return send("ProtoID_newFightCrossArenaResult", 0, { msg = "" }) end
        api.skipResult(PEAK.fight)
        endPeak()
    end

    local function resultWindow()
        -- fights between players were replays: the same signal opens the result window here
        api.later(function() WindEvent.Broadcast(HandlerBattle.WND_EVENT_BATTLEPLAYBACK_OVER) end)
    end

    api.battles[PEAK.fight] = function(_, isWin)
        ok("ProtoID_BattleEnd", {})
        if not pending or pending.mode ~= PEAK then return end
        endPeak(isWin)
        resultWindow()
    end

    function H.ProtoID_newCrossArenaRecordList()
        ok("ProtoID_newCrossArenaRecordList", { recordList = api.copy(data(PEAK).records) })
    end

    ------------------------------------------------------------ 3v3 Arena
    local FREE = 20                  -- free fights a day, as in the normal arena
    local function freeLimit() return (cfg("BaseGameConfig", 35) or {}).param2 or 3 end

    local function skyRole()
        local a = data(SKY)
        return { id = api.ROLE_ID, roleId = api.ROLE_ID, dayWinCnt = a.dayWins, dayChallengeCnt = a.used, weekWinCnt = a.weekWins,
            integral = a.score, dayBuyCnt = 0, useFreeCnt = math.min(a.used, FREE) - FREE + freeLimit(),
            drawWeekWinGiftStr = table.concat(a.seasonGifts, ","), drawDayWinGiftStr = table.concat(a.winGifts, ","),
            drawDayChallengeGiftStr = table.concat(a.dayGifts, ",") }
    end
    -- season 1 for ever: from the second on the game wants other servers
    local function skySeason()
        local from, to = week()
        return { id = 1, season = 1, beginTime = from, endTime = to }
    end

    function H.ProtoID_SkyArenaInfo() ok("ProtoID_SkyArenaInfo", { roleSkyArena = skyRole(), serverSkyArenaInfo = skySeason() }) end
    -- the game reads this answer as if it were the arena's info
    function H.ProtoID_SkyArenaOpenTimeStamp()
        ok("ProtoID_SkyArenaOpenTimeStamp", { openTime = { roleSkyArena = skyRole(), serverSkyArenaInfo = skySeason() } })
    end

    function H.ProtoID_GetSkyArenaReward(p)
        local rewards = claim(SKY, p.baseId, { { "weekWins", "seasonGifts" }, { "used", "dayGifts" }, { "dayWins", "winGifts" } })
        if not rewards then return send("ProtoID_GetSkyArenaReward", 0, { msg = "belum bisa diambil" }) end
        ok("ProtoID_GetSkyArenaReward", { rewardList = rewards, roleSkyArena = skyRole() })
    end

    local function ticket()
        local row = cfg("BaseGameConfig", 35) or {}
        return row.param3 or 39, row.param4 or 1
    end
    local function canFight()
        local id, n = ticket()
        return data(SKY).used < FREE or (api.save().items[id] or 0) >= n
    end

    function H.ProtoID_MatchingSkyArena()
        if not canFight() then
            UIWindManage.HideWind("WndArena33Loading")
            return send("ProtoID_MatchingSkyArena", 0, { msg = "jatah tanding hari ini habis" })
        end
        local a = data(SKY)
        api.rescout(SKY.teams)
        offered = pickBot(SKY)
        local gap, npc = botOf(offered)
        local power, _, each = api.matched(SKY.teams, api.botEdge(gap, npc))
        local target, powers = botRecord(offered, math.max(a.score + math.random(-20, 20), 0), nil, power), split(power, each)
        target.integral = target.score
        target.carrierSkinList, target.skinPartList = {}, {}
        local formations, heroes, titans = {}, {}, {}
        for team, kind in ipairs(SKY.teams) do
            local formation, list, titan, carriers = api.botFormation(npc, gap, kind, team, powers[team], offered, SKY.teams,
                SKY.fight)
            formations[team] = formation
            for _, r in ipairs(list) do heroes[#heroes + 1] = r end
            -- the screen wants a vehicle and a behemoth of every team or of none
            if titan.a then titans[#titans + 1] = titan end
            if carriers[1] then
                target.carrierSkinList[team], target.skinPartList[team] = carriers[1].skinId, carriers[1].partId
            end
        end
        SKY.enemyScore = target.score
        ok("ProtoID_MatchingSkyArena", { targetInfo = target, formationInfoList = formations, formationHeroList = heroes,
            titanList = #titans == #SKY.teams and titans or {} })
    end

    function H.ProtoID_SkyArenaBattle(p)
        local a, roleId = data(SKY), tonumber(p.targetId)
        if not roleId or roleId ~= offered or not canFight() then
            UIWindManage.HideWind("WndArena33LoadingEnd")
            return send("ProtoID_SkyArenaBattle", 0, { msg = "lawan tidak ada" })
        end
        offered = nil
        if a.used >= FREE then
            local id, n = ticket()
            api.addItem(id, -n)
        end
        a.used = a.used + 1
        api.markDirty()
        DataMgr.Get(Arena33Data):SaveResult({})
        begin(SKY, roleId)
    end

    -- one card out of the game's own pile, by its weights
    local function card()
        local rows, total = ArenaModel.GetGiftFilterByType(9998), 0
        for _, row in ipairs(rows) do total = total + row.quality end
        for _ = 1, 20 do
            local roll = math.random(math.max(total, 1))
            for _, row in ipairs(rows) do
                roll = roll - row.quality
                if roll <= 0 then
                    local rewards = api.giftRewards(row.giftId)
                    if rewards[1] then return { rewards[1] } end
                    break
                end
            end
        end
        return { { a = COIN.sky, b = 100 } }
    end

    local function endSky(isWin)
        local won, change, rounds = settle(SKY, isWin)
        local rewards = card()
        api.grant(rewards)
        local result = { isWin = won, scoreChange = change, enemyScore = math.max((SKY.enemyScore or SKY.start) - change, 0),
            enemyScoreChange = -change, roleSkyArena = skyRole(), rewardList = rewards }
        -- the result window reads both at once, before the queue gets there
        DataMgr.Get(Arena33Data):SaveResult(result)
        DataMgr.Get(BattleRecordData):Set_BattleAction({ fightType = SKY.fight, recordList = rounds, formationTypeList = SKY.teams })
        ok("ProtoID_SkyArenaResult", result)
    end
    -- the skip button opens the result window straight away
    function api.finishSky()
        if not pending or pending.mode ~= SKY then return end
        api.skipResult(SKY.fight)
        endSky()
    end

    api.battles[SKY.fight] = function(_, isWin)
        ok("ProtoID_BattleEnd", {})
        if not pending or pending.mode ~= SKY then return end
        endSky(isWin)
        resultWindow()
    end

    function H.ProtoID_SkyArenaRecord() ok("ProtoID_SkyArenaRecord", { recordList = api.copy(data(SKY).records) }) end

    ------------------------------------------------------------ season popups: none, the mail tells the result
    function H.ProtoID_IsShowRanksBySeason(p)
        ok("ProtoID_IsShowRanksBySeason", { id = tonumber(p.id), season = tonumber(p.season) or 1, isShowRanks = 0 })
    end
    function H.ProtoID_SetRoleMatchTips() ok("ProtoID_SetRoleMatchTips", {}) end

    api.onEnterGame[#api.onEnterGame + 1] = function()
        for _, mode in ipairs(MODES) do data(mode) end
        H.ProtoID_CrossArenaOpenDay()
        H.ProtoID_newGetCrossArenaOpenDay()
        H.ProtoID_newRoleCrossArenaInfo()
        H.ProtoID_SkyArenaInfo()
    end
end
