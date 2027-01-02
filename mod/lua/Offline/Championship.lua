-- Championship: 96 players, eight rounds for points, then the best eight knock each other out. The server used to fight all
-- of it in one week at fixed hours; here a round starts when the player taps the button and is fought on the phone. The
-- other pairs are settled at the same time by their strength. A new championship opens the day after the last one ended.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local OWN = 1                                   -- the only kind: the one between servers stays closed
    local CUP = { teams = { FORMATION_LOG_TYPE.ChampionBattle }, fight = BattleType.EChampione }
    local ZONE, PLAYERS, ROUNDS, POINTS = 10, 96, 8, 10
    local SCORE, KNOCKOUT, OVER = 1, 2, 0           -- the game's own numbers for the part that is running
    local GAPS = { 5, 5, 4, 4, 3, 3, 2, 2 }         -- how far below the player the opponent of each round stands
    table.insert(api.cardModes, CUP)

    ------------------------------------------------------------ players: 0 is the owner, 1 to 95 are bots, strongest first
    local function gapOf(i) return math.floor((i - 1) * (api.BOT_GAPS + 1) / (PLAYERS - 1)) end
    local function npcOf(i, season) return (i * 37 + season * 101) % api.ROBOTS + 1 end
    local function idOf(i, season) return i == 0 and api.ROLE_ID or api.botRole(gapOf(i), npcOf(i, season)) end
    -- how strong a player is for the odds of a fight nobody sees
    local function shareOf(i, season) return i == 0 and 0 or api.botEdge(gapOf(i), npcOf(i, season)) * 7 / 150 end

    local function rowOf(i, season, score, rank)
        local own, sum = api.reference(CUP.teams)
        local r = i == 0 and api.selfRecord(CUP, score or 0, rank or 0, sum) or api.botRecord(idOf(i, season), score or 0, own)
        r.rank, r.groupID = rank or 0, season
        return r
    end

    local function beats(a, b, season)
        local chance = 0.5 + 1.2 * (shareOf(a, season) - shareOf(b, season))
        return math.random() < math.max(math.min(chance, 0.9), 0.1)
    end

    ------------------------------------------------------------ the running championship
    local function pointsOf(c, i) return i == 0 and c.own or c.points[i] end
    local function shuffle(list)
        for i = #list, 2, -1 do
            local k = math.random(i)
            list[i], list[k] = list[k], list[i]
        end
        return list
    end

    -- everybody from the first place to the last: whoever got further, then points; the owner is ahead of equals
    local function standings(c)
        local depth, list = {}, {}
        for level, name in ipairs({ "top8", "top4", "top2", "top1" }) do
            for _, i in ipairs(c[name]) do depth[i] = level end
        end
        for i = 0, PLAYERS - 1 do list[#list + 1] = i end
        table.sort(list, function(a, b)
            local da, db = depth[a] or 0, depth[b] or 0
            if da ~= db then return da > db end
            local pa, pb = pointsOf(c, a), pointsOf(c, b)
            if pa ~= pb then return pa > pb end
            return a < b
        end)
        return list, depth
    end
    local function placeOf(c)
        for rank, i in ipairs((standings(c))) do if i == 0 then return rank end end
    end

    local LISTS = { "top8", "top4", "top2", "top1" }
    -- the pairs of a knockout round, in the order of the page
    local function pairsOf(c)
        local list, out = c[LISTS[c.round]], {}
        for i = 1, #list, 2 do out[#out + 1] = { list[i], list[i + 1] } end
        return out
    end

    -- the owner's opponent and the pair to bet on
    local function openRound(c)
        c.wager, c.coinTaken = nil, false
        if c.phase == SCORE then
            local met, choice, rest = {}, {}, {}
            for _, i in ipairs(c.met) do met[i] = true end
            for i = 1, PLAYERS - 1 do
                if not met[i] and gapOf(i) == GAPS[c.round] then choice[#choice + 1] = i end
            end
            c.rival = choice[math.random(#choice)]
            for i = 1, PLAYERS - 1 do if i ~= c.rival then rest[#rest + 1] = i end end
            local a = rest[math.random(#rest)]
            repeat c.bet = { a, rest[math.random(#rest)] } until c.bet[2] ~= a
        else
            local others = {}
            for _, pair in ipairs(pairsOf(c)) do
                if pair[1] == 0 or pair[2] == 0 then c.rival = pair[1] + pair[2] else others[#others + 1] = pair end
            end
            -- only the final is left: the owner's own fight
            c.bet = others[math.random(math.max(#others, 1))] or { 0, c.rival }
        end
        local a, b = shareOf(c.bet[1], c.season), shareOf(c.bet[2], c.season)
        local crowd = math.random(40, 90)
        c.crowd = { math.floor(crowd * (0.5 + (a - b))), 0 }
        c.crowd[2] = crowd - c.crowd[1]
        api.markDirty()
    end

    local function begin(old, today)
        local c = { season = old and old.season + 1 or 1, phase = SCORE, round = 1, day = today, points = {}, own = 0, met = {},
            top8 = {}, top4 = {}, top2 = {}, top1 = {}, records = {}, guesses = old and old.guesses or {}, nextId = old and old.nextId or 1,
            fights = old and old.fights or 0, wins = old and old.wins or 0, best = old and old.best or 0, bestPoints = old and old.bestPoints or 0,
            lastRank = old and old.lastRank or 0, history = old and old.history or {} }
        for i = 1, PLAYERS - 1 do c.points[i] = 0 end
        api.save().champion = c
        openRound(c)
        return c
    end

    local function data()
        local c, today = api.save().champion, os.date("%Y%m%d")
        if not c then return begin(nil, today) end
        if c.phase == OVER and api.newDay(c.day, today) then return begin(c, today) end
        return c
    end

    ------------------------------------------------------------ what the game is told
    local function midnight(days)
        local t = os.date("*t")
        return os.time({ year = t.year, month = t.month, day = t.day + (days or 0), hour = 0 }) * 1000
    end

    local function serverInfo(c)
        local over = c.phase == OVER
        local ids = {}
        for i = 0, PLAYERS - 1 do ids[#ids + 1] = string.format("%d", idOf(i, c.season)) end
        return { id = 1, season = c.season, round = c.round, maxRound = c.phase == SCORE and ROUNDS or 3, state = c.phase,
            state2 = over and 0 or 1, beginTime = midnight(over and 1 or 0), endTime = midnight(over and 2 or 1), beginTime8 = midnight(1),
            endTime2 = midnight(1), beginTimeNow = midnight(), endTimeNow = over and midnight() or midnight(1),
            wagerCount1 = c.crowd[1], wagerCount2 = c.crowd[2], mergeFlag = 0, scorePlayerListStr = table.concat(ids, ","),
            wagerPlayerStr = string.format("%d,%d", idOf(c.bet[1], c.season), idOf(c.bet[2], c.season)) }
    end

    local function roleInfo(c)
        return { id = api.ROLE_ID, totalChallengeCnt = c.fights, wagerStr = c.wager and string.format("%d", idOf(c.wager.on, c.season)) or "",
            worshipStr = "", highestInteger = c.bestPoints, winCount = 0, matchEnemy = "", highestRank = c.best, lastRank = c.lastRank,
            totalWinCnt = c.wins, rankCoun = 0, season = c.season, integral = c.own, coin = c.wager and c.wager.coin or 0,
            isGetCoin = c.coinTaken and 1 or 0, isGetBestThree = 1, wagerListStr = "",
            rdmPlayerObj = c.phase == SCORE and rowOf(c.rival, c.season, c.points[c.rival]) or nil }
    end

    local sent
    local function push()
        local c = data()
        local function rows(list)
            local out = {}
            for k, i in ipairs(list) do out[k] = rowOf(i, c.season, pointsOf(c, i)) end
            return out
        end
        sent = c.season
        ok("ProtoID_GetChampionBattleData", { championType = OWN, roleChampion = roleInfo(c), serverChampionInfo = serverInfo(c),
            wagerPlayInfoList = rows(c.bet), playInfoList8 = rows(c.top8), playInfoList4 = rows(c.top4), playInfoList2 = rows(c.top2),
            playInfoList1 = rows(c.top1) })
    end
    H.ProtoID_GetChampionBattleData = push

    ------------------------------------------------------------ bets
    local function betRule() return cfg("BaseGameConfig", GameConfigModel.ChampionBattle2) end

    function H.ProtoID_DrawChampionBattleGuessCoin()
        local c, rule = data(), betRule()
        if c.coinTaken or c.phase == OVER then return send("ProtoID_DrawChampionBattleGuessCoin", 0, { msg = "" }) end
        c.coinTaken = true
        local rewards = { { a = rule.param1, b = rule.param2 } }
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_DrawChampionBattleGuessCoin", { championType = OWN, roleChampion = roleInfo(c), rewardList = rewards })
    end

    function H.ProtoID_DoChampionBattleGuess(p)
        local c, rule, coin, on = data(), betRule(), math.floor(tonumber(p.coin) or 0), nil
        for _, i in ipairs(c.bet) do if idOf(i, c.season) == tonumber(p.id) then on = i end end
        if c.phase == OVER or c.wager or not on or not (coin >= 1 and coin <= rule.param3) or not api.pay(rule.param1, coin) then
            return send("ProtoID_DoChampionBattleGuess", 0, { msg = "tebakan ditolak" })
        end
        c.wager = { on = on, coin = coin }
        local side = on == c.bet[1] and 1 or 2
        c.crowd[side] = c.crowd[side] + 1
        api.markDirty()
        ok("ProtoID_DoChampionBattleGuess", { championType = OWN, roleChampion = roleInfo(c), serverChampionInfo = serverInfo(c) })
    end

    function H.ProtoID_GetChampionBattleWagerInfo()
        local c = data()
        ok("ProtoID_GetChampionBattleWagerInfo", { championType = OWN, wagerCount1 = c.crowd[1], wagerCount2 = c.crowd[2] })
    end

    -- asked for whenever the main window opens, so a new day is noticed here as well
    function H.ProtoID_GetChampionBattleGuessRecord()
        local c, list = data(), {}
        if sent ~= c.season then push() end
        for k, g in ipairs(c.guesses) do
            list[k] = { isWin = g.win and 1 or 0, recordId = g.id, wagerRoleId = idOf(g.on, g.season), state = g.win and 2 or 1,
                season = g.season, round = g.round, stage = g.stage, score = g.score,
                roleDataObj1 = rowOf(g.a, g.season), roleDataObj2 = rowOf(g.b, g.season) }
        end
        ok("ProtoID_GetChampionBattleGuessRecord", { championType = OWN, championWagerList = list })
    end

    local function payBet(c, winner)
        if not c.wager then return end
        local rule = betRule()
        local factor = tonumber(StringUtils.Split(rule.paramStr, "#")[c.phase]) or 15000
        local win = c.wager.on == winner
        local score = win and math.ceil(c.wager.coin * factor / 10000) or -c.wager.coin
        if win then api.grant({ { a = rule.param1, b = score } }) end
        table.insert(c.guesses, { id = c.nextId, win = win, on = c.wager.on, a = c.bet[1], b = c.bet[2], season = c.season, round = c.round,
            stage = c.phase, score = score })
        while #c.guesses > 30 do table.remove(c.guesses, 1) end
    end

    ------------------------------------------------------------ settling a round
    local function finish(c)
        -- without the owner the rest is played out at once
        while #c.top1 == 0 and #c.top8 > 0 do
            local from, to = #c.top4 == 0 and "top8" or #c.top2 == 0 and "top4" or "top2", nil
            to = from == "top8" and "top4" or from == "top4" and "top2" or "top1"
            for i = 1, #c[from], 2 do
                local a, b = c[from][i], c[from][i + 1]
                table.insert(c[to], beats(a, b, c.season) and a or b)
            end
        end
        c.phase, c.day = OVER, os.date("%Y%m%d")
        local order = standings(c)
        local place = placeOf(c)
        c.lastRank, c.best = place, c.best == 0 and place or math.min(c.best, place)
        c.history[tostring(c.season)] = { best = { order[1], order[2], order[3] }, likes = { false, false, false } }
        c.history[tostring(c.season - 2)] = nil
        local t = ConfigMgr.Get(ConfigData.BaseArenaDaliyReward)
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            if row and row.type == 3 and place >= row.minRank and place <= row.maxRank then
                api.mail("Hadiah Championship", "Championship ke-" .. c.season .. " selesai, peringkat kamu: " .. place, api.giftRewards(row.weekGiftId))
            end
        end
    end

    local function settleRound(c, isWin)
        local winners = {}
        local function fight(a, b)
            local first = beats(a, b, c.season)
            if a == 0 then first = isWin elseif b == 0 then first = not isWin end
            local winner = first and a or b
            if (a == c.bet[1] and b == c.bet[2]) or (a == c.bet[2] and b == c.bet[1]) then winners.bet = winner end
            return winner
        end
        table.insert(c.records, 1, { id = c.nextId, foe = c.rival, win = isWin, phase = c.phase, round = c.round, time = os.time() })
        if c.phase == SCORE then
            local function pay(i)
                if i == 0 then c.own = c.own + POINTS else c.points[i] = c.points[i] + POINTS end
            end
            c.met[#c.met + 1] = c.rival
            pay(fight(0, c.rival))
            pay(fight(c.bet[1], c.bet[2]))
            -- the others meet somebody with about as many points
            local rest = {}
            for i = 1, PLAYERS - 1 do if i ~= c.rival and i ~= c.bet[1] and i ~= c.bet[2] then rest[#rest + 1] = i end end
            shuffle(rest)
            local seat = {}
            for k, i in ipairs(rest) do seat[i] = k end
            table.sort(rest, function(a, b)
                if c.points[a] ~= c.points[b] then return c.points[a] > c.points[b] end
                return seat[a] < seat[b]
            end)
            for k = 1, #rest - 1, 2 do pay(fight(rest[k], rest[k + 1])) end
        else
            for _, pair in ipairs(pairsOf(c)) do table.insert(c[LISTS[c.round + 1]], fight(pair[1], pair[2])) end
        end
        payBet(c, winners.bet)
        c.nextId = c.nextId + 1
        c.fights, c.wins, c.bestPoints = c.fights + 1, c.wins + (isWin and 1 or 0), math.max(c.bestPoints, c.own)
        if c.phase == SCORE and c.round < ROUNDS then
            c.round = c.round + 1
            return openRound(c)
        elseif c.phase == SCORE then
            local order, seeds, inside = standings(c), {}, false
            for k = 1, 8 do seeds[k], inside = order[k], inside or order[k] == 0 end
            -- first against last, so that the best two can only meet in the final
            for k, place in ipairs({ 1, 8, 4, 5, 2, 7, 3, 6 }) do c.top8[k] = seeds[place] end
            if inside then
                c.phase, c.round = KNOCKOUT, 1
                return openRound(c)
            end
        elseif isWin and c.round < 3 then
            c.round = c.round + 1
            return openRound(c)
        end
        finish(c)
    end

    ------------------------------------------------------------ the owner's fight
    local pending
    function api.startCup()
        local c = data()
        if c.phase == OVER then return push() end
        pending = { season = c.season, phase = c.phase, round = c.round }
        local gap, npc = gapOf(c.rival), npcOf(c.rival, c.season)
        local _, share = api.matched(CUP.teams, api.botEdge(gap, npc))
        return api.startBattle(CUP.fight, ZONE, CUP.teams[1], { rivals = api.botTeams(npc, gap, 1, CUP.teams), share = share })
    end

    local function settle(isWin)
        pending = nil
        local c = data()
        local foe, own = rowOf(c.rival, c.season), rowOf(0, c.season)
        local rounds = api.fightReport(CUP.fight, foe, isWin)
        local id = rounds[1] and rounds[1].bfId
        if id then
            -- the result window and its statistics read what a recorded fight would have left here
            local stats, result = DataMgr.Get(BattleStatisticsData), isWin and 1 or 0
            DataMgr.Get(BattleRecordData):AnalysisBattleRecordData(id, {}, result, 0, 1)
            stats:SaveHeroData(id, rounds[1].battleHeros, 1, result, CUP.fight)
            stats:SaveData(id, { rounds[1].statistics }, foe, own, CUP.fight)
        end
        settleRound(c, isWin)
        api.markDirty()
        api.event("arena")
        push()
        H.ProtoID_GetChampionBattleGuessRecord()
    end

    -- the skip button: the stronger team wins
    function api.finishCup()
        if pending then settle(api.skipResult(CUP.fight)) end
    end

    api.battles[CUP.fight] = function(_, isWin)
        ok("ProtoID_BattleEnd", {})
        if not pending then return end
        settle(isWin)
        -- fights between players were replays: the same signal opens the result window here
        api.later(function() WindEvent.Broadcast(HandlerBattle.WND_EVENT_BATTLEPLAYBACK_OVER) end)
    end

    ------------------------------------------------------------ records
    local function record(c, id, a, b, isWin, stage, round, time)
        return { id = id, roleId = idOf(a, c.season), targetId = idOf(b, c.season), winCamp = isWin and 1 or 0, time = (time or os.time()) * 1000,
            season = c.season, type = stage, winCount = 0, rankCount = round, score = stage == SCORE and isWin and POINTS or 0, randomValuesObj = {},
            result = isWin and 1 or 0, roleDataObj1 = rowOf(a, c.season), roleDataObj2 = rowOf(b, c.season), hpInfo = "", battleHeros = {},
            statistics = "[]", optRecord = "", endFrame = 0 }
    end

    function H.ProtoID_GetChampionBattleRecordList()
        local c, list = data(), {}
        -- the game turns the list around
        for k = #c.records, 1, -1 do
            local r = c.records[k]
            list[#list + 1] = record(c, r.id, 0, r.foe, r.win, r.phase, r.round, r.time)
        end
        ok("ProtoID_GetChampionBattleRecordList", { championType = OWN, recordList = list })
    end

    -- the teams of one knockout fight, with the losers down
    local function units(c, i, side, won)
        local list = {}
        if i == 0 then
            local S = api.save()
            local f = S.formations[CUP.teams[1]]
            if not f or not tostring(f.heroListStr):find("%d") then f = S.formations[100] end
            for id, pos in string.gmatch(tostring(f and f.heroListStr or ""), "(%d+),(%d+)") do
                local h = S.heroes[tonumber(id)]
                if h then list[#list + 1] = { api.heroRecord(h), tonumber(pos) } end
            end
        else
            for _, m in ipairs(api.botTeams(npcOf(i, c.season), gapOf(i))[1]) do list[#list + 1] = { m.record, m.pos } end
        end
        local out, life = {}, {}
        for k, u in ipairs(list) do
            local objId = side * 100 + k
            out[k] = { objId = objId, side = side, objType = 1, clientPos = u[2], id = u[1].baseId, level = u[1].heroLv, star = u[1].star,
                attrInfo = { maxHp = u[1].hp, hp = u[1].hp } }
            life[k] = string.format("%d:%.2f", objId, won and 1 - k * 0.12 or 0)
        end
        return out, life
    end

    function H.ProtoID_GetChampionBattleRecord(p)
        local c, round = data(), tonumber(p.rankCount) or 0
        local from, to = c[LISTS[round] or ""], c[LISTS[round + 1] or ""]
        for k = 1, tonumber(p.type) == KNOCKOUT and to and #to or 0 do
            local a, b = from[k * 2 - 1], from[k * 2]
            if idOf(a, c.season) == tonumber(p.roleId1) and idOf(b, c.season) == tonumber(p.roleId2) then
                local first = to[k] == a
                local r = record(c, 900000 + round * 10 + k, a, b, first, KNOCKOUT, round)
                local heroes, life = units(c, a, 1, first)
                local others, left = units(c, b, 2, not first)
                for _, u in ipairs(others) do heroes[#heroes + 1] = u end
                for _, text in ipairs(left) do life[#life + 1] = text end
                r.battleHeros, r.hpInfo = heroes, table.concat(life, ",")
                return ok("ProtoID_GetChampionBattleRecord", { championType = OWN, record = r })
            end
        end
        send("ProtoID_GetChampionBattleRecord", 0, { msg = "belum tanding" })
    end

    -- there is no recording to play
    local function noReplay(name)
        return function()
            GlobalFunc.ShowTipWin("Rekaman fight tidak ada di mode offline")
            send(name, 0, { msg = "" })
        end
    end
    H.ProtoID_ChampionBattleOptRecord = noReplay("ProtoID_ChampionBattleOptRecord")
    -- the game shows its own message for this one
    function H.ProtoID_ChampionBattleRecord() send("ProtoID_ChampionBattleRecord", 0, { msg = "" }) end
    function H.ProtoID_PushChampionBattleRecordData() send("ProtoID_PushChampionBattleRecordData", 0, { msg = "" }) end

    function H.ProtoID_GetChampionBattleTopThree()
        local c, list = data(), {}
        for rank, i in ipairs((c.history[tostring(c.season - 1)] or {}).best or {}) do list[rank] = rowOf(i, c.season - 1, 0, rank) end
        ok("ProtoID_GetChampionBattleTopThree", { championType = OWN, roleChampion = roleInfo(c), serverChampionInfo = serverInfo(c),
            lastBestThreeInfoList = list })
    end

    ------------------------------------------------------------ rankings
    api.boards[RANK_TYPE.ChampionBattleScore] = function()
        local c, list = data(), {}
        for i = 0, PLAYERS - 1 do list[#list + 1] = i end
        table.sort(list, function(a, b)
            if pointsOf(c, a) ~= pointsOf(c, b) then return pointsOf(c, a) > pointsOf(c, b) end
            return a < b
        end)
        local own
        for rank, i in ipairs(list) do
            list[rank] = rowOf(i, c.season, pointsOf(c, i), rank)
            if i == 0 then own = list[rank] end
        end
        return list, own
    end
    api.boards[RANK_TYPE.ChampionBattleTop] = function()
        local c, own = data(), nil
        local list, depth = standings(c)
        for rank, i in ipairs(list) do
            list[rank] = rowOf(i, c.season, math.max((depth[i] or 1) - 1, 0), rank)
            if i == 0 then own = list[rank] end
        end
        return list, own
    end
    -- the palace: the best three of the last championship that is over
    local function palace(c)
        local season = c.phase == OVER and c.season or c.season - 1
        return c.history[tostring(season)] or { best = {}, likes = {} }, season
    end
    local function palaceRow(c, rank)
        local three, season = palace(c)
        local r = rowOf(three.best[rank], season, 4 - rank, rank)
        r.groupID, r.isWorship = c.season, three.likes[rank] == true
        r.worshipNum = 20 + (season * 7 + rank * 13) % 60 + (r.isWorship and 1 or 0)
        return r
    end
    api.boards[RANK_TYPE.ChampionBattle] = function()
        local c, list = data(), {}
        for rank = 1, #palace(c).best do list[rank] = palaceRow(c, rank) end
        return list, rowOf(0, c.season, 0, c.lastRank)
    end

    local great = H.ProtoID_RankGreat
    function H.ProtoID_RankGreat(p)
        if tonumber(p.rankType) ~= RANK_TYPE.ChampionBattle then
            if great then return great(p) end
            return send("ProtoID_RankGreat", 0, { msg = "" })
        end
        local c, rank = data(), tonumber(p.rank)
        local three = palace(c)
        if not rank or not three.best[rank] or three.likes[rank] then return send("ProtoID_RankGreat", 0, { msg = "" }) end
        three.likes[rank] = true
        api.markDirty()
        ok("ProtoID_RankGreat", { rankType = RANK_TYPE.ChampionBattle, roleRankObj = palaceRow(c, rank), rewardList = {} })
    end

    api.onEnterGame[#api.onEnterGame + 1] = push
end
