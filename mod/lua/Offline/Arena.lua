-- Arena: a ladder of 5000 computer players. Names and faces come from the game's own robot table, their teams from
-- Bots.lua: the offered opponents go from a little above the player up to well above, so there is always a choice.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local LAST = 5000          -- the ladder's last place; also "not ranked yet"
    local FREE = 20            -- free fights a day
    local TICKET = MONEY_TYPE.Arena_Battle
    local PLAYER_ZONE = 10     -- the battle map of fights between players
    local FIRST = { "Iron", "Night", "Steel", "Ghost", "Red", "Dust", "Storm", "Wolf", "Black", "Silent", "Cold",
        "Wild", "Grim", "Lone", "Rust", "Neon", "Ash", "Frost", "Mad" }
    local SECOND = { "Hunter", "Raven", "Viper", "Ranger", "Doctor", "Reaper", "Saint", "Baron", "Fox", "Titan",
        "Nomad", "Hawk", "Joker", "Bishop", "Falcon", "Shark", "Tiger" }

    local function data()
        local S, today = api.save(), os.date("%Y%m%d")
        S.arena = S.arena or { rank = LAST, best = LAST, moved = {}, records = {}, nextRecord = 1, vow = "" }
        local a = S.arena
        if api.newDay(a.day, today) then a.day, a.used, a.points, a.gifts = today, 0, 0, {} end
        return a
    end

    -- who holds a place: robots keep their own number unless the player pushed them down
    local function robotAt(rank) return data().moved["r" .. rank] or rank end

    -- after 323 names they come again, with a number
    function api.robotName(id)
        local again = math.floor((id - 1) / (#FIRST * #SECOND))
        return FIRST[id % #FIRST + 1] .. " " .. SECOND[id % #SECOND + 1] .. (again > 0 and " " .. again + 1 or "")
    end

    local OWN = { FORMATION_LOG_TYPE.Attack }

    -- how far below the hardest a place stands: the offered ones by their order, the rest by the ladder
    local function gapAt(rank)
        local targets = data().targets or {}
        for i, place in ipairs(targets) do
            if place == rank and #targets > 1 then
                return math.floor((i - 1) * api.BOT_GAPS / (#targets - 1) + 0.5)
            end
        end
        return api.botGap(rank, LAST)
    end
    local function edgeAt(rank, id)
        local run = data().series
        if run and run.rank == rank and run.id == id then
            return run.edge or (run.share - 1) * 150 / 7          -- one that began before Build 19.1 has a share
        end
        if rank <= 10 then return api.botEdge(gapAt(rank), 11 - rank) end
        local gap = gapAt(rank)          -- form and training stay within the step of the list: the hardest is still the hardest
        return math.max(math.min(api.botEdge(gap, id) + api.rivals.edge(id), (7 - gap) / 7), (5 - gap) / 7, 1 / 7)
    end

    local function robotRecord(id, rank, power)
        local row = cfg("BaseArenaNpc", id)
        if not row then return end
        local gap = gapAt(rank)
        power = power or (api.matched(OWN, edgeAt(rank, id)))
        return { id = -id, roleId = -id, serId = 1, rank = rank, power = power, score = power,
            name = api.robotName(id), lv = math.max(api.save().roleLevel - gap, 1), vipLv = 0,
            icon = row.icon, headFrame = 0, curHead = 0, image = 0, designation = 0, guildName = "", guildId = 0 }
    end

    local function selfRecord()
        local me, power = api.roleRecord(), math.floor((api.wholePower(OWN[1])))
        return { id = me.id, roleId = me.id, serId = 1, rank = data().rank, power = power, score = power,
            name = me.name, lv = me.level, vipLv = me.vipLv, icon = me.icon, headFrame = me.headFrame, curHead = 0,
            image = me.image, designation = 0, guildName = "", guildId = 0 }
    end

    local function placeRecord(rank)
        if rank == data().rank and rank < LAST then return selfRecord() end
        return robotRecord(robotAt(rank), rank)
    end

    local function roleArena()
        local a = data()
        return { roleId = api.ROLE_ID, integral = a.points, giftsGotList = api.copy(a.gifts), highestRank = a.best,
            timesRemain = math.max(FREE - a.used, 0), buyTimes = 0, strVow = a.vow, rank = a.rank }
    end

    function H.ProtoID_GetArenaInfo() ok("ProtoID_GetArenaInfo", { roleArena = roleArena() }) end

    -- opponents come from the game's matching table: one place out of each range
    local function pickTargets()
        local a, list, seen = data(), {}, {}
        local row = cfg("BaseArenaMatchRule", a.rank)
        for low, high in string.gmatch(row and row.ruleDetail or "", "(%d+),(%d+)") do
            low, high = tonumber(low), math.min(tonumber(high), LAST - 1)
            for _ = 1, 20 do
                local rank = math.random(low, math.max(low, high))
                if rank ~= a.rank and not seen[rank] then
                    seen[rank], list[#list + 1] = true, rank
                    break
                end
            end
        end
        table.sort(list)
        -- somebody near who wants a rematch comes in place of the nearest one
        local again = api.rivals.rematch(a.rank)
        if again and not seen[again] and #list > 0 then
            local near = 1
            for i, rank in ipairs(list) do if math.abs(rank - again) < math.abs(list[near] - again) then near = i end end
            list[near] = again
            table.sort(list)
        end
        a.targets = list
        api.markDirty()
    end

    local function sendTargets()
        local list = {}
        for _, rank in ipairs(data().targets or {}) do
            local r = placeRecord(rank)
            if r then list[#list + 1] = r end
        end
        ok("ProtoID_GetArenaAttack", { targetList = list, self = selfRecord() })
    end

    function H.ProtoID_GetArenaAttack()
        api.rivals.catchUp()
        if not data().targets then pickTargets() end
        H.ProtoID_GetArenaInfo()
        sendTargets()
    end

    function H.ProtoID_RefreshArenaAttack()
        api.rescout({ FORMATION_LOG_TYPE.Attack })          -- new opponents answer the team as it stands now
        pickTargets()
        sendTargets()
    end

    function H.ProtoID_ArenaAllRank(p)
        local low, high = math.max(tonumber(p.minRank) or 1, 1), math.min(tonumber(p.maxRank) or 1, LAST - 1)
        local list = {}
        for rank = low, math.min(high, low + 99) do list[#list + 1] = placeRecord(rank) end
        ok("ProtoID_ArenaAllRank", { fixedList = list, self = selfRecord(), roleArena = roleArena() })
    end

    function H.ProtoID_SetArenaDes(p)
        data().vow = tostring(p.strVow or "")
        api.markDirty()
        ok("ProtoID_SetArenaDes", { roleArena = roleArena() })
    end

    function H.ProtoID_GetArenaIntegralReward(p)
        local a, row = data(), cfg("BaseArenaGift", tonumber(p.arenaGiftId))
        for _, id in ipairs(a.gifts) do
            if row and id == row.id then row = nil end
        end
        if not row or a.points < row.integral then
            send("ProtoID_GetArenaIntegralReward", 0, { msg = "belum bisa diambil" })
            return
        end
        a.gifts[#a.gifts + 1] = row.id
        local rewards = api.giftRewards(row.giftid)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetArenaIntegralReward", { rewardList = rewards, roleArena = roleArena() })
    end

    ------------------------------------------------------------ fights
    local function pay(count)
        local a, S = data(), api.save()
        local free = math.min(count, math.max(FREE - a.used, 0))
        if (S.items[TICKET] or 0) < count - free then return false end
        a.used = a.used + free
        if count > free then
            api.addItem(TICKET, free - count)
        end
        api.markDirty()
        return true
    end

    -- the card shown after a win holds exactly one reward
    local cards
    local function card()
        if not cards then
            cards = {}
            for _, row in ipairs(ArenaModel.GetGiftFilterByType(9999)) do cards[#cards + 1] = row.giftId end
        end
        for _ = 1, 20 do
            local rewards = api.giftRewards(cards[math.random(math.max(#cards, 1))])
            if rewards[1] then return { rewards[1] } end
        end
        return { { a = MONEY_TYPE.Arena, b = 10 } }
    end

    -- coins for every place climbed above the best place so far
    local function climbReward(from, to)
        local coins, t = 0, ConfigMgr.Get(ConfigData.BaseArenaRankReward)
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            if row and row.minRank > 0 then
                local low, high = math.max(row.minRank, to), math.min(row.maxRank, from - 1)
                if high >= low then coins = coins + (high - low + 1) * row.coin4EachRank end
            end
        end
        return coins > 0 and { { a = MONEY_TYPE.Gold, b = coins } } or {}
    end

    local pending
    -- An end that names another fight is late or came twice: that fight is settled or was started again. -1 is a window
    -- that does not know its fight yet.
    local function outdated(p)
        local id = tonumber(p.bfId)
        return id and id ~= -1 and not (pending and pending.tries[id])
    end
    -- a fight begins without the result of the one before, also when that is still on its way to the game
    local function begin(opts)
        api.later(function() DataMgr.Get(ArenaData):ClearAttackResult() end)
        api.bvb.sixth(opts)          -- BvB: one more hero beside the formation, for each side
        api.startBattle(BattleType.ENArena, PLAYER_ZONE, FORMATION_LOG_TYPE.Attack, opts)
        pending.tries[api.fightId(BattleType.ENArena) or 0] = true
    end

    ------------------------------------------------------------ for Rivals.lua and Commander.lua
    api.ladder = { who = robotAt }
    function api.ladder.rank() return data().rank end
    -- as the list and the board show it
    function api.ladder.power(id) return (robotRecord(id, api.ladder.find(id)) or {}).power or 0 end
    function api.ladder.busy() return pending ~= nil or data().series ~= nil end
    function api.ladder.find(id)
        for key, robot in pairs(data().moved) do if robot == id then return tonumber(key:sub(2)) end end
        return id
    end
    function api.ladder.swap(a, b)
        local moved, x, y = data().moved, robotAt(a), robotAt(b)
        moved["r" .. a], moved["r" .. b] = y ~= a and y or nil, x ~= b and x or nil
    end
    -- who is being fought; the plans that failed it in this series
    function api.ladder.opponent()
        local run = pending and pending.series and data().series
        return pending and pending.id, run and run.shy
    end
    -- the faction most heroes of the player's team have
    local function mainFaction()
        local S, count, main = api.save(), {}, nil
        local f = S.formations[OWN[1]]
        if not f or not tostring(f.heroListStr):find("%d") then f = S.formations[100] end
        for id in tostring(f and f.heroListStr or ""):gmatch("(%d+),%d+") do
            local h = S.heroes[tonumber(id)]
            local camp = h and cfg("BaseHero", h.baseId).camp
            if camp then
                count[camp] = (count[camp] or 0) + 1
                if not main or count[camp] > count[main] then main = camp end
            end
        end
        return main
    end

    ------------------------------------------------------------ best of three or five
    -- Every round is a fight of its own, so the team and its gear can change between two rounds but never during one. One
    -- ticket pays for the whole series and only its last round moves the ladder and pays rewards. In the save, a.series:
    -- length, rank, id, gap, edge = the opponent as it stood at the start; wins, losses, round; team = the opponent's
    -- team for the next round, shown = the one the player has met; fight = the round being fought (see Battle.lua).
    local LENGTHS = { [1] = 3, [3] = 5, [5] = 1 }
    api.series = {}
    function api.series.state() return data().series end
    function api.series.length() return LENGTHS[data().length] and data().length or 1 end
    function api.series.nextLength()          -- counts from the next opponent on
        data().length = LENGTHS[api.series.length()]
        api.markDirty()
    end
    function api.series.score(run) return run.wins .. "-" .. run.losses end
    local function kinds(team)
        local list = {}
        for i = 1, team do list[i] = "series" .. i end
        return list
    end

    local function fightSeries(run)
        -- a round that was cut off is the same fight under another number
        local tries = pending and pending.series and run.fight and pending.tries or {}
        local power, share = api.matched(OWN, edgeAt(run.rank, run.id))
        if not (run.fight and run.fight[1]) then
            run.fight, run.power = {}, power          -- it stays the same for the whole round
            api.seriesScout(run.team + 1)          -- all the opponent may know when it changes its team after this round
        end
        pending = { rank = run.rank, id = run.id, series = true, tries = tries, power = run.power }
        H.ProtoID_GetArenaInfo()
        begin({ share = share, locked = run.fight,
            rivals = { api.botTeams(run.id, run.gap, run.team, kinds(run.team), true, true)[run.team] } })
        api.markDirty()
    end

    -- the round is over: true while the series goes on
    local function nextRound(run, isWin)
        local side = isWin and "wins" or "losses"
        run[side], run.fight, run.shown = run[side] + 1, nil, run.team
        api.markDirty()
        if run[side] * 2 > run.length then return false end
        -- the side that lost changes its team; the player does it on the game's own screens
        if isWin then run.team = run.team + 1 end
        run.round = run.round + 1
        return true
    end

    function H.ProtoID_ArenaAttack(p)
        local rank = tonumber(p.targetRank)
        local run = data().series
        if run then
            if rank ~= run.rank then
                GlobalFunc.ShowTipWin("Selesaikan dulu seri melawan " .. api.robotName(run.id) .. ", atau menyerah")
                send("ProtoID_ArenaAttack", 0, { msg = "seri belum selesai" })
                return
            end
            return fightSeries(run)
        end
        local robot = rank and rank >= 1 and rank < LAST and rank ~= data().rank and robotRecord(robotAt(rank), rank)
        if not robot then
            send("ProtoID_ArenaAttack", 21, { msg = "lawan sudah pindah peringkat" })
            return
        end
        if not pay(1) then
            send("ProtoID_ArenaAttack", 0, { msg = "tiket arena habis" })
            return
        end
        local edge = edgeAt(rank, -robot.roleId)
        local power, share = api.matched(OWN, edge)
        pending = { rank = rank, id = -robot.roleId, tries = {}, power = power }
        if api.series.length() > 1 then
            data().series = { length = api.series.length(), rank = rank, id = pending.id, gap = gapAt(rank),
                edge = edge, wins = 0, losses = 0, round = 1, team = 1, shown = 1 }
            api.seriesScout(1)
            return fightSeries(data().series)
        end
        -- the arena info is the answer: the game trips over a successful ProtoID_ArenaAttack
        H.ProtoID_GetArenaInfo()
        begin({ rivals = api.botTeams(pending.id, gapAt(rank), 1, nil, true, true), share = share })
    end

    -- moves the ladder and pays, once for each fight or series
    local function finish(fight, isWin)
        local a = data()
        a.series = nil
        local oldRank, upRank, climb, change = a.rank, 0, {}, 0
        a.points = a.points + (isWin and 2 or 1)
        local target = robotRecord(fight.id, fight.rank, fight.power)
        if isWin and fight.rank < a.rank then
            a.moved["r" .. a.rank] = fight.id
            a.moved["r" .. fight.rank] = nil
            a.rank, change = fight.rank, oldRank - fight.rank
            if a.rank < a.best then
                upRank, climb = a.best - a.rank, climbReward(a.best, a.rank)
                a.best = a.rank
            end
            pickTargets()
        end
        local rewards = isWin and card() or {}
        api.grant(rewards)
        api.grant(climb)
        table.insert(a.records, 1, { id = a.nextRecord, lv = target.lv, icon = target.icon, name = target.name,
            vipLv = 0, headFrame = 0, designation = 0, isWin = isWin, time = os.time() * 1000, score = change,
            scoreChange = change, serId = 1, isAttack = 1, bfId = 0, roleId = target.roleId,
            targetId = target.roleId, power = target.power, arenaPower = target.power })
        a.nextRecord = a.nextRecord + 1
        while #a.records > 30 do table.remove(a.records) end
        api.rivals.met(fight.id, isWin, mainFaction(), fight.seen)
        api.markDirty()
        api.event("arena")
        H.ProtoID_GetArenaInfo()
        sendTargets()
        return { isWin = isWin, rewardList = rewards, upRank = upRank, upRankRewardList = climb }
    end

    -- settles the running fight once; the game shows it when it asks or when the fight is over
    local function settle(isWin)
        local fight, run = pending, pending.series and data().series
        pending = nil
        fight.seen = api.commander and api.commander.seen()          -- nothing when the fight was skipped or not tactical
        if run and isWin and fight.seen then
            run.shy = run.shy or {}
            run.shy[fight.seen.plan] = (run.shy[fight.seen.plan] or 0) + 1
        end
        api.fightReport(BattleType.ENArena, robotRecord(fight.id, fight.rank, fight.power), isWin)
        local on = run and nextRound(run, isWin)
        local result = on and { isWin = isWin, rewardList = {}, upRank = 0, upRankRewardList = {} } or finish(fight, isWin)
        if on then sendTargets() end          -- the page draws the new score
        result.series = run and { on = on, score = api.series.score(run), length = run.length } or nil
        ok("ProtoID_ArenaAttackResult", result)
    end

    -- giving up between two rounds is a lost series; not while one is being fought
    function api.series.giveUp()
        local run = data().series
        if not run or pending then return false end
        finish(run, false)
        return true
    end

    api.battles[BattleType.ENArena] = function(p, isWin)
        -- the game waits for this answer; without it no later fight could be finished
        ok("ProtoID_BattleEnd", {})
        p.outdated = outdated(p)
        if not pending or p.outdated then return end
        settle(isWin)
        -- fights between players were replays: the same signal opens the result window here
        api.later(function() WindEvent.Broadcast(HandlerBattle.WND_EVENT_BATTLEPLAYBACK_OVER) end)
    end

    -- the skip button asks for the result while the fight still runs
    function H.ProtoID_ArenaAttackResult(p)
        if pending and not outdated(p) then
            settle(api.skipResult(BattleType.ENArena))
        else
            send("ProtoID_ArenaAttackResult", 0, { msg = "" })
        end
    end

    -- quick fights against a weaker place always win and do not move the ladder
    function H.ProtoID_ArenaAttackTimes(p)
        local count = math.max(1, math.min(math.floor(tonumber(p.count) or 1), 5))
        if (tonumber(p.targetRank) or 0) <= data().rank or not pay(count) then
            send("ProtoID_ArenaAttackTimes", 0, { msg = "tiket arena habis" })
            return
        end
        local list = {}
        for i = 1, count do
            list[i] = card()
            api.grant(list[i])
        end
        data().points = data().points + count * 2
        api.markDirty()
        api.event("arena", count)
        ok("ProtoID_ArenaAttackTimes", { rewardList = list, arenaInfo = roleArena() })
    end

    function H.ProtoID_GetWarReport()
        ok("ProtoID_GetWarReport", { battleRecordList = api.copy(data().records) })
    end

    -- what a screen shows of an opponent of the arena: the team it fights with, at the power its place in the list has
    function api.robotCard(npc, formationType)
        if not cfg("BaseArenaNpc", npc) then return end
        local rank = npc
        for key, robot in pairs(data().moved) do if robot == npc then rank = tonumber(key:sub(2)) end end
        local record, gap = robotRecord(npc, rank), gapAt(rank)
        -- between two rounds the opponent's card holds the team of the last one: a changed team stays its secret
        local run = data().series
        run = run and run.id == npc and run
        local formation, list, titan, carriers = api.botFormation(npc, gap, formationType, run and run.shown or 1,
            record.power, nil, run and kinds(run.shown) or nil, BattleType.ENArena)
        local info = api.roleRecord()
        for key, value in pairs(record) do info[key] = value end
        info.heroPower, info.maxPower = info.power, info.power
        return { formation = formation, heroList = list, titan = titan, carrierList = carriers, roleInfo = info,
            power = formation.power }
    end

    -- the player's own team, shown when the player's card is opened from a list
    function H.ProtoID_GetRoleFormation(p)
        local S, wanted, id = api.save(), tonumber(p.formationType) or 100, tonumber(p.roleId) or 0
        local other = api.botCard and api.botCard(id, wanted)
        if other then return ok("ProtoID_GetRoleFormation", other) end
        local robot = id < 0 and api.robotCard(-id, wanted)
        if robot then return ok("ProtoID_GetRoleFormation", robot) end
        local f = S.formations[wanted]
        if not f or not tostring(f.heroListStr):find("%d") then f = S.formations[100] end
        if tonumber(p.roleId) ~= api.ROLE_ID or not f then
            send("ProtoID_GetRoleFormation", 0, { msg = "tim tidak ada" })
            return
        end
        local heroes, power = {}, 0
        for id in string.gmatch(tostring(f.heroListStr), "(%d+),%d+") do
            local r = S.heroes[tonumber(id)] and api.heroRecord(S.heroes[tonumber(id)])
            if r then heroes[#heroes + 1], power = r, power + r.power end
        end
        local formation = api.formationRecord(f)
        formation.type, formation.roleId = wanted, api.ROLE_ID
        ok("ProtoID_GetRoleFormation", { formation = formation, heroList = heroes, titan = {}, carrierList = { api.carrierRecord and api.carrierRecord() or nil },
            roleInfo = api.roleRecord(), power = power })
    end

    -- yesterday's place is paid by mail on the first login of a new day
    api.onEnterGame[#api.onEnterGame + 1] = function()
        api.rivals.catchUp()
        local a = data()
        if api.newDay(a.paidDay, a.day) then
            if a.paidDay and a.rank < LAST then
                local t = ConfigMgr.Get(ConfigData.BaseArenaDaliyReward)
                for i = 1, t:GetCount() do
                    local row = t:GetByIndex(i)
                    if row and row.type == 1 and a.rank >= row.minRank and a.rank <= row.maxRank then
                        api.mail("Hadiah arena", "Peringkat arena kamu: " .. a.rank, api.giftRewards(row.giftid))
                    end
                end
            end
            a.paidDay = a.day
            api.markDirty()
        end
        H.ProtoID_GetArenaInfo()
        sendTargets()
    end
end
