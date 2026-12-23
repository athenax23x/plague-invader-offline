-- The weekly events of Idle Survivors behind one icon: Dragon Boat Race, Hero Photo, Lucky Raffle, a collecting game and
-- the shop for the badges they pay. Everything but the badges starts again on Monday; the other commanders on the two
-- rankings are computer players.
return function(api)
    local H, ok, cfg = api.H, api.ok, api.cfg
    local TYPE = { target = 1, shop = 2, rank = 6, page = 65, raffle = 66, photo = 67, collect = 69, boat = 70 }
    local PAGE, PHOTO, BOAT, COLLECT, RAFFLE, SHOP = 9400, 9401, 9402, 9403, 9404, 9405
    local BOAT_RANK, RAFFLE_RANK, BOAT_GOALS, COLLECT_GOALS = 9412, 9414, 9422, 9423
    local IN_PAGE, BADGE, DIAMOND, OTHERS = "32", 835, 1, 100
    local PAGE_ART, EVENT_ART = "ui://资源_主题场景活动/", "tex://UIDynamic/Activity1/Activity1_01/anniu_"
    local function open() return api.packsOpen() end
    local function weekEnd() return (select(2, api.period("week"))) end

    ------------------------------------------------------------ gifts
    local lastGift = 990008000
    local function gift(...)
        lastGift = lastGift + 1
        return api.gift(lastGift, ...)
    end
    -- what both rankings pay: from place, to place, gift
    local PLACES = {
        { 1, 1, gift(BADGE, 3000, 54031, 1, 54101, 1, 206, 5, DIAMOND, 10000) },
        { 2, 2, gift(BADGE, 2000, 54031, 1, 206, 4, DIAMOND, 8000) },
        { 3, 3, gift(BADGE, 1500, 52166, 1, 206, 3, DIAMOND, 6000) },
        { 4, 10, gift(BADGE, 1000, 50315, 1, 206, 2, DIAMOND, 4000) },
        { 11, 50, gift(BADGE, 600, 50003, 1, 206, 1, DIAMOND, 2000) },
        { 51, 101, gift(BADGE, 300, 50003, 1, DIAMOND, 1000) },
    }

    ------------------------------------------------------------ what is saved
    -- S.events = { since = first day of the week, photos = { p1 = true }, cake = true, fight = photo being fought for,
    --   boat = { score, races, day, free = races used today, perk, claimed = { t1 = true } }, collect = the same with
    --   score = the sum of all games, raffle = { draws, luck, day, free }, shop = { e1 = times } }
    local settle
    local function data()
        local S, week, today = api.save(), api.period("week"), os.date("%Y%m%d")
        local e = S.events
        -- later than, not different from: a clock set back starts no new week
        if not e or e.since < week then
            if e then settle(e) end
            local function game() return { score = 0, races = 0, day = today, free = 0, claimed = {} } end
            e = { since = week, photos = {}, boat = game(), collect = game(), raffle = { draws = 0, luck = 0, day = today, free = 0 }, shop = {} }
            S.events = e
            api.markDirty()
        end
        for _, name in ipairs({ "boat", "collect", "raffle" }) do
            if api.newDay(e[name].day, today) then e[name].day, e[name].free = today, 0 end
        end
        return e
    end
    -- how much of the week has gone, 0 to 1
    local function gone()
        local ends = weekEnd()
        return math.max(math.min(1 - (ends - os.time()) / (7 * 86400), 1), 0)
    end

    local function refuse(name, text) return api.refuse(name, text or "belum tersedia") end
    local function mine(p, id) return open() and tonumber(p.activityId) == id end

    ------------------------------------------------------------ targets
    -- { how much, item, count, ... }
    local GOALS = {
        [BOAT_GOALS] = { game = "boat", name = "Voyage Rewards", list = {
            { 1, "races", 206, 1, BADGE, 50 }, { 5, "races", 317, 5, BADGE, 100 }, { 1000, "score", 50002, 1, BADGE, 100 },
            { 3000, "score", 330, 5, BADGE, 150 }, { 6000, "score", 52303, 1, BADGE, 200 }, { 10000, "score", 52323, 1, BADGE, 300 } },
            text = { races = "Finish {0} races", score = "Travel {0} meters in all" } },
        [COLLECT_GOALS] = { game = "collect", name = "Collector Rewards", list = {
            { 1, "races", 206, 1, BADGE, 50 }, { 5, "races", 317, 5, BADGE, 100 }, { 500, "score", 50002, 1, BADGE, 100 },
            { 1500, "score", 330, 5, BADGE, 150 }, { 3000, "score", 52322, 1, BADGE, 200 }, { 6000, "score", 52304, 1, BADGE, 300 } },
            text = { races = "Finish {0} games", score = "Collect {0} points in all" } },
    }
    for _, set in pairs(GOALS) do for _, goal in ipairs(set.list) do goal.gift = gift(unpack(goal, 3)) end end

    -- 0 can be collected, 1 not reached, 2 collected
    local function stateOf(own, i, goal)
        return own.claimed["t" .. i] and 2 or own[goal[2]] >= goal[1] and 0 or 1
    end
    local function toCollect(id)
        local set = GOALS[id]
        local own = data()[set.game]
        for i, goal in ipairs(set.list) do if stateOf(own, i, goal) == 0 then return true end end
        return false
    end
    local function goalRecord(id, i)
        local set = GOALS[id]
        local own, goal = data()[set.game], set.list[i]
        return { id = id * 100 + i, baseId = id * 100 + i, round = 1, state = stateOf(own, i, goal),
            progress = math.min(own[goal[2]], goal[1]), targetValue = goal[1] }
    end
    local function targets(id)
        local set, rows, own, gifts = GOALS[id], {}, {}, {}
        for i, goal in ipairs(set.list) do
            rows[i] = { id = id * 100 + i, text = (set.text[goal[2]]:gsub("{0}", tostring(goal[1]))), jumpTarget = "", taskType = 0,
                goodsGroupId = goal.gift, frontGear = 0 }
            own[i], gifts[i] = goalRecord(id, i), goal.gift
        end
        ok("ProtoID_TargetActivityInfo", { activityId = id, activityTargetType = {}, roleActivityTargetType = {},
            activityTargetList = rows, activityGiftList = api.giftRows(gifts), roleActivityList = own })
    end
    function H.ProtoID_TargetActivityInfo(p)
        local id = tonumber(p.activityId)
        if not open() or not GOALS[id] then return refuse("ProtoID_TargetActivityInfo") end
        targets(id)
    end
    function H.ProtoID_GetTargetActivityReward(p)
        local id = tonumber(p.activityId)
        local set, i = GOALS[id], (tonumber(p.id) or 0) - (id or 0) * 100
        local goal = open() and set and set.list[i]
        if not goal or stateOf(data()[set.game], i, goal) ~= 0 then return refuse("ProtoID_GetTargetActivityReward", "belum tercapai") end
        data()[set.game].claimed["t" .. i] = true
        local rewards = api.giftRewards(goal.gift)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetTargetActivityReward", { activityId = id, rewardList = rewards, roleActivityTarget = goalRecord(id, i) })
        api.pushRed()
    end

    ------------------------------------------------------------ rankings
    -- best = what the first one has at the end of the week, least = what it takes to be on the list
    local RANKS = {
        [BOAT_RANK] = { type = RANK_TYPE.ActivityConsume, name = "Dragon Boat Race", best = 24000, least = 500, value = function(e) return e.boat.score end },
        [RAFFLE_RANK] = { type = RANK_TYPE.SRTurntable, name = "Lucky Raffle", best = 1500, least = 10, value = function(e) return e.raffle.draws end },
    }
    local function others(rank, part)
        local list = {}
        for i = 1, OTHERS do
            list[i] = { i = (i * 37 + rank.type) % OTHERS + 1, score = math.floor(rank.best * (0.08 + 0.92 * part)
                * (0.03 + 0.97 * (1 - (i - 1) / OTHERS) ^ 2)) }
        end
        return list
    end
    local function placeOf(rank, e, part)
        local score = rank.value(e)
        if score < rank.least then return 0 end
        local place = 1
        for _, one in ipairs(others(rank, part)) do if one.score > score then place = place + 1 end end
        return place
    end

    api.boards = api.boards or {}
    for _, rank in pairs(RANKS) do
        api.boards[rank.type] = function()
            local role = api.roleRecord()
            local function row(id, name, icon, lv, power, score)
                return { id = id, roleId = id, serId = 1, name = name, icon = icon, headFrame = 0, curHead = 0, designation = 0, lv = lv,
                    vipLv = 0, power = power, score = score, image = 0, guildId = 0, guildName = "", heroId = 0, heroLv = 0, heroStar = 0, rank = 0 }
            end
            local own = row(role.id, role.name, role.icon, role.level, role.power, rank.value(data()))
            own.headFrame, own.designation, own.vipLv = role.headFrame, role.designation, role.vipLv
            local list = {}
            for _, one in ipairs(others(rank, gone())) do
                local npc = cfg("BaseArenaNpc", one.i) or {}
                list[#list + 1] = row(-one.i, api.robotName(one.i), npc.icon or 0, npc.lv or 1, npc.arenaPower or 0, one.score)
            end
            if own.score >= rank.least then list[#list + 1] = own end
            table.sort(list, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.roleId > b.roleId end)
            for i, r in ipairs(list) do r.rank = i end
            return list, own
        end
    end

    function H.ProtoID_RankActivityInfo(p)
        local id = tonumber(p.activityId)
        local rank = open() and RANKS[id]
        if not rank then return refuse("ProtoID_RankActivityInfo") end
        local rows, gifts = {}, {}
        for i, place in ipairs(PLACES) do
            rows[i] = { id = i, rankMin = place[1], rankMax = place[2], reward1 = place[3], des = "" }
            gifts[i] = place[3]
        end
        ok("ProtoID_RankActivityInfo", { activityId = id, activityRank = { id = id, type = rank.type, rankCondition = rank.least },
            activityRankRewardList = rows, activityGiftList = api.giftRows(gifts), roleActivityRank = { drawPeopleRewardStr = "" },
            activityRankPeopleRewardList = {} })
    end

    -- last week's places and what was not collected come by mail
    function settle(e)
        for _, id in ipairs({ BOAT_RANK, RAFFLE_RANK }) do
            local rank = RANKS[id]
            local at = placeOf(rank, e, 1)
            for _, place in ipairs(PLACES) do
                if at >= place[1] and at <= place[2] then
                    api.mail(rank.name, "Peringkat kamu minggu lalu: " .. at, api.giftRewards(place[3]))
                end
            end
        end
        local left = {}
        for _, id in ipairs({ BOAT_GOALS, COLLECT_GOALS }) do
            local own = e[GOALS[id].game]
            for i, goal in ipairs(GOALS[id].list) do
                if stateOf(own, i, goal) == 0 then
                    for _, r in ipairs(api.giftRewards(goal.gift)) do left[#left + 1] = r end
                end
            end
        end
        if #left > 0 then api.mail("Weekly Events", "Hadiah event minggu lalu yang belum diambil", left) end
    end

    ------------------------------------------------------------ the two games
    -- free = free games a day, price = diamonds for one more; badges for a game: some for taking part, the rest by score
    local perkBoat = gift(BADGE, 500, 206, 2, 317, 10)
    local perkCollect = gift(BADGE, 500, 206, 2, 330, 5)
    local GAMES = {
        boat = { id = BOAT, free = 3, price = 100, payId = 9000401, cost = 1500, extra = 1000, gift = perkBoat, more = 20, top = 900, per = 10 },
        collect = { id = COLLECT, free = 3, price = 100, payId = 9000402, cost = 1500, extra = 1000, gift = perkCollect, more = 20, top = 3000, per = 5 },
    }
    for _, game in pairs(GAMES) do api.sell(game.payId, game.cost, game.extra) end
    local GRADES = { 300, 900, 1800, 3000, 4500, 6500, 9000, 12000 }
    local PERK_ICON = "tex://UIDynamic/ItemIcon1/ItemIcon_729"

    local function freeLeft(name) return math.max(GAMES[name].free - data()[name].free, 0) end
    local function grade()
        local level = 0
        for i, need in ipairs(GRADES) do if data().boat.score >= need then level = i end end
        return level
    end

    local function boatInfo()
        local own = data().boat
        ok("ProtoID_DragonBoatRaceInfo", { type = 0, activityId = BOAT, leftFreeNum = freeLeft("boat"), buyPrivilege = own.perk and 1 or 0,
            score = own.score, lv = grade(), activityGiftList = api.giftRows({ GAMES.boat.gift }),
            activityGameCollection = { id = BOAT, privilegeParamStr = "1#" .. GAMES.boat.more * 100 .. "#" .. GAMES.boat.more,
                itemCost = DIAMOND .. "#" .. GAMES.boat.price, pointGrade = table.concat(GRADES, "#"), gameParamStr1 = "4000",
                gameParamStr2 = "10#25#40", time = 60, privilegeIcon = PERK_ICON, privilegeGift = GAMES.boat.gift, payId = GAMES.boat.payId,
                privilegeDesc = "1. Every race starts with {0} free Perfect.\n2. The distance of every race [color=#33ff29]+{1}%[/color].\nBoth last until the end of the week." } })
    end

    -- what falls down: the two themes take turns
    local function theme() return math.floor(weekEnd() / (7 * 86400)) % 2 end
    local THINGS = { [0] = "icon_284mqjjh_flower_", "icon_284yyj_music_" }
    local BIG = { [0] = "icon_284mqjjh_flower_b_", "icon_284yyj_music_b_" }
    local function collectInfo()
        local own, look, things = data().collect, theme(), {}
        for i = 1, 6 do
            things[i] = { id = i, collectRes = string.format("ui://资源_下落小游戏/%s%02d", THINGS[look], i),
                compoundRes = string.format("ui://资源_下落小游戏/%s%02d", BIG[look], i), point = 10 }
        end
        ok("ProtoID_CollectGameInfo", { activityId = COLLECT, leftFreeNum = freeLeft("collect"), buyPrivilege = own.perk and 1 or 0,
            activityCollectDropPropList = things, activityGiftList = api.giftRows({ GAMES.collect.gift }),
            activityCollectDropGame = { id = COLLECT, senceRes = "", preform = "", itemCost = DIAMOND .. "#" .. GAMES.collect.price, time = 60,
                privilegeTime = 15, unlockCell = 2, privilegeNum = 2, privilegePoint = GAMES.collect.more * 100, privilegeIcon = PERK_ICON,
                privilegeGift = GAMES.collect.gift, payId = GAMES.collect.payId,
                privilegeDesc = "1. {0} more places on the table.\n2. The points of every game [color=#33ff29]+{1}%[/color].\n3. Every game lasts {2} seconds longer.\nAll last until the end of the week." } })
    end

    function H.ProtoID_DragonBoatRaceInfo(p)
        if not mine(p, BOAT) then return refuse("ProtoID_DragonBoatRaceInfo") end
        boatInfo()
    end
    function H.ProtoID_CollectGameInfo(p)
        if not mine(p, COLLECT) then return refuse("ProtoID_CollectGameInfo") end
        collectInfo()
    end

    -- a finished game: returns its score with the perk, the bonus and the rewards
    local function played(name, value)
        local game, own = GAMES[name], data()[name]
        value = tonumber(value) or 0
        local score = value > 0 and math.floor(math.min(value, game.top)) or 0
        local bonus = own.perk and math.floor(score * game.more / 100) or 0
        if freeLeft(name) > 0 then own.free = own.free + 1
        elseif not api.pay(tostring(DIAMOND), tostring(game.price)) then return end
        own.score, own.races = own.score + score + bonus, own.races + 1
        local rewards = { { a = BADGE, b = 10 + math.floor((score + bonus) / game.per) }, { a = 701, b = 50 }, { a = 55011, b = 5 } }
        api.grant(rewards)
        api.markDirty()
        return score, bonus, rewards
    end

    function H.ProtoID_DragonBoatRaceReport(p)
        if not mine(p, BOAT) then return refuse("ProtoID_DragonBoatRaceReport") end
        local before = grade()
        local score, bonus, rewards = played("boat", p.score)
        if not score then return refuse("ProtoID_DragonBoatRaceReport", "diamond kurang") end
        ok("ProtoID_DragonBoatRaceReport", { activityId = BOAT, rewards = rewards, score = score, privilegeAddScore = bonus,
            oldLv = before, newLv = grade(), leftFreeNum = freeLeft("boat") })
        api.pushRed()
    end
    function H.ProtoID_CollectGameReport(p)
        if not mine(p, COLLECT) then return refuse("ProtoID_CollectGameReport") end
        local score, bonus, rewards = played("collect", p.score)
        if not score then return refuse("ProtoID_CollectGameReport", "diamond kurang") end
        ok("ProtoID_CollectGameReport", { activityId = COLLECT, rewards = rewards, score = score, privilegeAddScore = bonus })
        api.pushRed()
    end

    local function perk(name, reply, info)
        return function(payId, activityId)
            local game = GAMES[name]
            if payId ~= game.payId or activityId ~= game.id or not open() then return "barang tidak ada" end
            local own = data()[name]
            if own.perk then return "sudah aktif" end
            own.perk = true
            local rewards = api.giftRewards(game.gift)
            rewards[#rewards + 1] = { a = DIAMOND, b = game.extra }
            api.grant(rewards)
            api.markDirty()
            ok(reply, { activityId = game.id, rewardList = rewards })
            info()
            api.paid(payId)
        end
    end
    api.orders.ActivityGameCollection = perk("boat", "ProtoID_DragonBoatRacePrivilege", boatInfo)
    api.orders.ActivityCollectDropGame = perk("collect", "ProtoID_CollectGamePrivilege", collectInfo)

    ------------------------------------------------------------ Lucky Raffle
    -- item, count, chance in 1/100 %, big one
    local PRIZES = { { 54031, 1, 30, 1 }, { 54101, 1, 50, 1 }, { 52166, 1, 70, 1 }, { 50315, 1, 150 }, { 206, 1, 300 }, { 52323, 1, 200 },
        { 52304, 1, 200 }, { 50003, 1, 400 }, { 330, 2, 800 }, { 317, 2, 1000 }, { 55041, 2, 1300 }, { 205, 1, 1500 }, { 55011, 5, 2000 }, { 701, 50, 2000 } }
    local LUCK, PRICE, FREE = 200, 300, 1
    local STEPS, BONUS, CROWD = { 2000, 8000, 20000 }, { 1, 2, 3 }, 30000          -- draws of everybody, more luck for each draw
    local function crowd() return math.floor(CROWD * gone()) + data().raffle.draws end
    local function luckNow()
        local more = 0
        for i, step in ipairs(STEPS) do if crowd() >= step then more = BONUS[i] end end
        return 1 + more
    end
    local function raffleInfo()
        local own, shown = data().raffle, {}
        for i, prize in ipairs(PRIZES) do shown[i] = table.concat({ prize[1], prize[2], prize[3], prize[4] }, "#") end
        ok("ProtoID_GetLuckyRaffleInfo", { activityId = RAFFLE, roleRaffle = { useFreeNum = own.free, luck = own.luck }, serverCount = crowd(),
            activityLuckyRaffle = { id = RAFFLE, costItem = DIAMOND, costNum = PRICE, freeNum = FREE, luckyMax = LUCK, showReward = table.concat(shown, "|"),
                serverStep = table.concat(STEPS, "#"), serverBonus = table.concat(BONUS, "#"), bonusTitle = "Everybody's Luck",
                bonusDesc = "{0} draws of all commanders this week: Luck {1} for every draw" } })
    end
    function H.ProtoID_GetLuckyRaffleInfo(p)
        if not mine(p, RAFFLE) then return refuse("ProtoID_GetLuckyRaffleInfo") end
        raffleInfo()
    end
    local function drawOne(bigOnly)
        local total = 0
        for _, prize in ipairs(PRIZES) do if prize[4] or not bigOnly then total = total + prize[3] end end
        local roll = math.random(total)
        for _, prize in ipairs(PRIZES) do
            if prize[4] or not bigOnly then
                roll = roll - prize[3]
                if roll <= 0 then return prize end
            end
        end
    end
    function H.ProtoID_LuckyRaffleDraw(p)
        local kind = tonumber(p.type)
        if not mine(p, RAFFLE) or kind ~= 1 and kind ~= 2 then return refuse("ProtoID_LuckyRaffleDraw") end
        local own, count = data().raffle, kind == 2 and 10 or 1
        if count == 1 and own.free < FREE then own.free = own.free + 1
        elseif not api.pay(tostring(DIAMOND), tostring(PRICE * count)) then return refuse("ProtoID_LuckyRaffleDraw", "diamond kurang") end
        local rewards, big, luck = {}, {}, 0
        for i = 1, count do
            local more = luckNow()
            local prize = drawOne(own.luck + more >= LUCK)
            own.draws, own.luck, luck = own.draws + 1, math.min(own.luck + more, LUCK), luck + more
            if prize[4] then own.luck, big[#big + 1] = 0, i end
            rewards[i] = { a = prize[1], b = prize[2] }
        end
        api.grant(rewards)
        api.grant({ { a = BADGE, b = 5 * count } })
        api.markDirty()
        ok("ProtoID_LuckyRaffleDraw", { activityId = RAFFLE, rewardList = rewards, bigRewardIndex = big, addLuck = luck })
        raffleInfo()
        api.pushRed()
    end

    ------------------------------------------------------------ Hero Photo
    -- Seven photos, each behind a fight with lent heroes against the team of its stage.
    -- The share of the lent team's strength is measured in real fights: the fourth team wins with less than the others.
    local TEAM, FIRST = FORMATION_LOG_TYPE.HeroMemoryActive, 25900
    local PHOTOS = {
        { 10014, 0.45, 206, 1, 317, 5 }, { 10015, 0.48, 50002, 1, 330, 3 }, { 20014, 0.51, 52322, 1, 55041, 5 }, { 20015, 0.44, 50003, 1, 330, 5 },
        { 30014, 0.62, 52303, 1, 55041, 10 }, { 30016, 0.62, 206, 2, 317, 10 }, { 30019, 0.68, 50315, 1, 330, 10 } }
    for _, photo in ipairs(PHOTOS) do photo.gift = gift(BADGE, 100, unpack(photo, 3)) end
    local CAKE = gift(BADGE, 500, 54031, 1, 52166, 1, 206, 3, DIAMOND, 3000)
    local LENT = { 510014, 610015, 510018, 520014, 620015, 530014, 630019, 540001, 640002, 550001, 650005, 560001, 560004 }

    local function photosDone()
        local n = 0
        for i in ipairs(PHOTOS) do if data().photos["p" .. i] then n = n + 1 end end
        return n
    end
    local function photoInfo()
        local e, rows, own, gifts = data(), {}, {}, { CAKE }
        for i, photo in ipairs(PHOTOS) do
            rows[i] = { id = i, heroPic = "tex://UIDynamic/HeroPhoto/img_277hztz_photo_" .. photo[1], reward = photo.gift,
                optionalRoles = table.concat(LENT, "#"), formationId = TEAM, targetForm = FIRST + i, againReward = 0, againValue = 0 }
            own[i] = { activityDailyPhotoId = i, state = e.photos["p" .. i] and 4 or 0, leftValue = 0 }
            gifts[#gifts + 1] = photo.gift
        end
        ok("ProtoID_HeroPhotoInfo", { activityId = PHOTO, activityGroupPhoto = { id = PHOTO, ultimateReward = CAKE, againReward = CAKE, againValue = 0 },
            activityDailyPhotoList = rows, roleActivityDailyPhotoList = own, activityGiftList = api.giftRows(gifts),
            bigRewardState = { state = e.cake and 4 or photosDone() == #PHOTOS and 1 or 0, leftValue = 0 }, leftChallengeCount = #PHOTOS - photosDone() })
    end
    function H.ProtoID_HeroPhotoInfo(p)
        if not mine(p, PHOTO) then return refuse("ProtoID_HeroPhotoInfo") end
        photoInfo()
    end

    -- the lent heroes as the save would keep them
    local FIGHTER = 800000000
    local function lent(id, slot)
        local row = cfg("BaseSupportHero", id)
        return row and { hero = { id = FIGHTER + slot, baseId = row.supportHero, star = row.supportStar, lv = row.supportLv, lock = 0 }, pos = slot,
            awake = row.awakeTime, path = row.awakeBranch, attack = row.atkParam / 10000 }
    end
    local function myTeam()
        local may, list, taken = {}, {}, {}
        for _, id in ipairs(LENT) do may[id] = true end
        for id, pos in tostring((api.save().formations[TEAM] or {}).supportHeroListStr or ""):gmatch("(%d+),(%d+)") do
            id, pos = tonumber(id), tonumber(pos)
            if may[id] and pos >= 1 and pos <= 5 and not taken[pos] and not taken[id] then
                taken[pos], taken[id] = true, true
                list[#list + 1] = lent(id, pos)
            end
        end
        return list
    end
    local function theirTeam(i)
        local form, list = cfg("BaseMonsterFormation", FIRST + i), {}
        for pos = 1, 5 do
            local level, star = tostring(form["info" .. pos]):match("^(%d+)#(%d+)")
            if form["monster" .. pos] > 0 and level then
                list[#list + 1] = { hero = { id = FIGHTER + 10 + pos, baseId = form["monster" .. pos], star = tonumber(star), lv = tonumber(level), lock = 0 },
                    pos = pos, awake = 2, path = (i + pos) % 2 + 1 }
            end
        end
        return list
    end

    function H.ProtoID_HeroPhotoFight(p)
        local i, e = tonumber(p.id) or 0, data()
        local photo = mine(p, PHOTO) and PHOTOS[i]
        if not photo or e.photos["p" .. i] then return refuse("ProtoID_HeroPhotoFight", "foto ini sudah jadi") end
        local list = myTeam()
        if #list == 0 then return refuse("ProtoID_HeroPhotoFight", "pilih hero dulu") end
        local team = api.fighters(list)
        for n, m in ipairs(team) do m.record.atk = math.floor(m.record.atk * (list[n].attack or 1)) end
        ok("ProtoID_HeroPhotoFight", { activityId = PHOTO, id = i })
        if api.startBattle(BattleType.EHeroPhoto, FIRST + i, TEAM, { team = team, rivals = { api.fighters(theirTeam(i)) }, share = photo[2] }) then
            e.fight = i
        end
    end

    api.battles[BattleType.EHeroPhoto] = function(_, isWin)
        local e, rewards = data(), {}
        local i = e.fight
        e.fight = nil
        -- a fight from last week wins nothing any more
        if isWin and i and not e.photos["p" .. i] then
            e.photos["p" .. i] = true
            rewards = api.giftRewards(PHOTOS[i].gift)
            api.grant(rewards)
            api.markDirty()
        end
        ok("ProtoID_HeroPhotoFightResult", { activityId = PHOTO, isWin = isWin, rewardList = rewards })
        api.pushRed()
    end

    -- each photo pays right after its fight, so only the cake is left to collect
    function H.ProtoID_HeroPhotoPickReward(p)
        local e = data()
        if not mine(p, PHOTO) or tonumber(p.receiveBigReward) ~= 1 or e.cake or photosDone() < #PHOTOS then
            return refuse("ProtoID_HeroPhotoPickReward", "belum tersedia")
        end
        e.cake = true
        local rewards = api.giftRewards(CAKE)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_HeroPhotoPickReward", { activityId = PHOTO, rewardList = rewards })
        photoInfo()
        api.pushRed()
    end

    -- the page never takes the "collected" sign off a photo again, which a new week needs
    local function patchPhotoPage()
        require("UI/Activity/ComHeroPhoto")
        local show = ComHeroPhoto.InitComPhoto
        function ComHeroPhoto:InitComPhoto(...)
            for i in ipairs(self.activityDailyPhotoList) do
                self["photo_" .. i].touchable = true
                self["photo_" .. i]:GetController("Ctrl_ShowGift").selectedIndex = 0
            end
            return show(self, ...)
        end
    end

    ------------------------------------------------------------ Badge Shop
    -- item, count, badges, times a week; the first one is the big one on top
    local GOODS = { { 54031, 1, 4000, 1 }, { 52166, 1, 2500, 1 }, { 54101, 1, 2000, 2 }, { 50315, 1, 1000, 2 }, { 206, 1, 500, 5 }, { 52323, 1, 800, 2 },
        { 52304, 1, 800, 2 }, { 50003, 1, 400, 5 }, { 35114, 1, 600, 3 }, { 35111, 1, 300, 5 }, { 37010, 1, 200, 5 }, { 320, 1, 100, 10 },
        { 330, 5, 100, 20 }, { 317, 5, 100, 20 }, { 55041, 10, 100, 20 }, { 701, 100, 50, 20 } }
    local function shopRecord()
        local bought = {}
        for i in ipairs(GOODS) do bought[i] = i .. ":" .. (data().shop["e" .. i] or 0) end
        return { id = SHOP, baseId = SHOP, exchangeInfo = table.concat(bought, "#"), remindListStr = "" }
    end
    local function shopInfo()
        local rows = {}
        for i, one in ipairs(GOODS) do
            rows[i] = { id = i, sort = i, openDay = 0, grade = 0, recommendedSign = i == 1 and 3 or 0, exchangeTimes = one[4],
                requireItem = tostring(BADGE), requireCount = tostring(one[3]), acquireItem = tostring(one[1]), acquireCount = tostring(one[2]),
                requires = { { a = BADGE, b = one[3] } }, acquires = { { a = one[1], b = one[2] } } }
        end
        ok("ProtoID_ExchangeActivityInfo", { activityId = SHOP, activityExchange = { id = SHOP }, groupList = rows, roleActivityExchange = shopRecord() })
    end
    function H.ProtoID_ExchangeActivityInfo(p)
        if not mine(p, SHOP) then return refuse("ProtoID_ExchangeActivityInfo") end
        shopInfo()
    end
    function H.ProtoID_GetExchangeActivityReward(p)
        local i, count, e = tonumber(p.levelId) or 0, api.whole(p.count), data()
        local one = mine(p, SHOP) and GOODS[i]
        if not one or not count then return refuse("ProtoID_GetExchangeActivityReward", "barang tidak ada") end
        local had = e.shop["e" .. i] or 0
        if had + count > one[4] then return refuse("ProtoID_GetExchangeActivityReward", "sudah habis minggu ini") end
        if not api.pay(tostring(BADGE), tostring(one[3] * count)) then return refuse("ProtoID_GetExchangeActivityReward", "badge kurang") end
        e.shop["e" .. i] = had + count
        local rewards = { { a = one[1], b = one[2] * count } }
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetExchangeActivityReward", { activityId = SHOP, rewardList = rewards, roleActivityExchange = shopRecord() })
    end

    ------------------------------------------------------------ packs of the boat race and the raffle
    for i, id in ipairs({ BOAT, RAFFLE }) do
        local names = i == 1 and { "Free Supplies", "Sailor's Pack", "Captain's Pack" } or { "Free Ticket", "Lucky Pack", "Jackpot Pack" }
        api.eventPack({ id = 9500 + i * 10 + 1, relateId = id, name = names[1], price = 0, limit = 1, reset = "day", gift = gift(BADGE, 30, DIAMOND, 200, 317, 2) })
        api.eventPack({ id = 9500 + i * 10 + 2, relateId = id, name = names[2], price = 3000, limit = 3, reset = "week",
            gift = gift(BADGE, 300, 206, 1, 330, 5, 317, 5) })
        api.eventPack({ id = 9500 + i * 10 + 3, relateId = id, name = names[3], price = 10000, limit = 1, reset = "week",
            gift = gift(BADGE, 1000, 50315, 1, 206, 3, 330, 20) })
    end

    ------------------------------------------------------------ the page they are all on
    -- the five places of the page: upper left and right, middle, lower left and right
    local PLACE = { BOAT, SHOP, PHOTO, RAFFLE, COLLECT }
    local MODEL, ICON = { "01", "02", "05", "03", "04" }, { "01", "02", "05", "03", "04" }
    function H.ProtoID_SceneThemeInfo(p)
        if not mine(p, PAGE) then return refuse("ProtoID_SceneThemeInfo") end
        local models, icons = {}, {}
        for i = 1, #PLACE do
            models[i], icons[i] = "UI_Anniversary_Act_" .. MODEL[i], PAGE_ART .. "icon_275znqzt_activity_" .. ICON[i]
        end
        ok("ProtoID_SceneThemeInfo", { activityId = PAGE, activitySceneTheme = { id = PAGE, subActivityGroup = table.concat(PLACE, "#"),
            prefab = table.concat(models, "#"), subActivityIcon = table.concat(icons, "#"), coordinate = "0_0#0_0#0_0#0_0#0_0",
            background = PAGE_ART .. "bg_275znqzt_scene_01", title = "" } })
    end

    local function event(fields)
        fields.open, fields.endTime, fields.showEndTime, fields.sort = open, weekEnd, 0, fields.sort or 900
        return api.activity(fields)
    end
    event({ id = PAGE, activityType = TYPE.page, entryClassify = "0#2", entryType = PAGE, name = "Weekly Events", sort = 904,
        activityButton = EVENT_ART .. "icon_06", content = "Five events that start again every Monday. They all pay Veteran Badges for the Badge Shop,"
            .. " and badges you keep. The rankings pay by mail when the week is over." })
    event({ id = BOAT, activityType = TYPE.boat, entryClassify = IN_PAGE, entryType = BOAT, name = "Dragon Boat Race",
        red = function() return freeLeft("boat") > 0 or toCollect(BOAT_GOALS) end })
    event({ id = SHOP, activityType = TYPE.shop, subType = 3, entryClassify = IN_PAGE, entryType = SHOP, name = "Badge Shop" })
    event({ id = PHOTO, activityType = TYPE.photo, entryClassify = IN_PAGE, entryType = PHOTO, name = "Hero Photo",
        content = "Take seven photos by winning seven fights. You fight with lent heroes, so your own team does not matter; if one"
            .. " fight is lost, try five others. Each photo pays at once; all seven open the cake.",
        red = function() local n = photosDone() return n < #PHOTOS or not data().cake end })
    event({ id = RAFFLE, activityType = TYPE.raffle, entryClassify = IN_PAGE, entryType = RAFFLE, name = "Lucky Raffle",
        content = "The first draw of every day is free. Every draw fills the Luck bar; when it is full the next draw is one of the big prizes. A big prize"
            .. " empties the bar. The more all commanders draw this week, the faster it fills.",
        red = function() return data().raffle.free < FREE end })
    event({ id = COLLECT, activityType = TYPE.collect, entryClassify = IN_PAGE, entryType = COLLECT, subType = theme, name = "Collector's Table",
        red = function() return freeLeft("collect") > 0 or toCollect(COLLECT_GOALS) end })
    event({ id = BOAT_RANK, exId = BOAT, activityType = TYPE.rank, name = RANKS[BOAT_RANK].name })
    event({ id = RAFFLE_RANK, exId = RAFFLE, activityType = TYPE.rank, name = RANKS[RAFFLE_RANK].name })
    event({ id = BOAT_GOALS, activityType = TYPE.target, entryClassify = "34", entryType = BOAT, name = GOALS[BOAT_GOALS].name,
        red = function() return toCollect(BOAT_GOALS) end })
    event({ id = COLLECT_GOALS, activityType = TYPE.target, entryClassify = "33", entryType = COLLECT, name = GOALS[COLLECT_GOALS].name,
        red = function() return toCollect(COLLECT_GOALS) end })
    -- the tab of the page in the event window
    api.entryTypes[#api.entryTypes + 1] = { id = PAGE, showType = 15, entryName = "Weekly Events", entryIcon = EVENT_ART .. "icon_06", sort = 1 }

    ------------------------------------------------------------ login, and Monday while playing
    api.patchWindows({ heroPhoto = patchPhotoPage })
    local week
    api.onRequest[#api.onRequest + 1] = function()
        if not week or week == api.period("week") then return end
        week = api.period("week")
        data()
        H.ProtoID_ActivityInfoList()
        H.ProtoID_RepeatPackageList()
        raffleInfo()
    end
    api.onEnterGame[#api.onEnterGame + 1] = function()
        week = api.period("week")
        data()
        -- the red dots ask for these before the pages do
        if open() then raffleInfo() shopInfo() end
    end
end
