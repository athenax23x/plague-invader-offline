-- City events: talks, quizzes, mini games and fights that appear in the cities already cleared.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local FEATURE = RoleSystemOpenModel.BaseSystemType.TaskBranch
    local KIND = EventSystemModel.Type
    local WEEK = 7 * 86400
    local BOX_GIFT, BOX_COUNT = 151001, 5   -- the table leaves the top level's box empty

    local function setting() return cfg("BaseGameConfig", GameConfigModel.BranchEvent) end
    local function numbers(text) return StringUtils.SplitToNumber(tostring(text or ""), "#") end

    -- Monday 00:00
    local function weekStart(now)
        local t = os.date("*t", now)
        local days = (t.wday + 5) % 7
        return os.time({ year = t.year, month = t.month, day = t.day - days, hour = 0 })
    end

    local function data()
        local S = api.save()
        local d = S.city
        if not d then
            d = { nodes = {}, nextId = math.max(os.time() % 100000000, 1), total = 0, boxes = 0, levels = {},
                done = {}, last = { count = 0 } }
            S.city = d
        end
        return d
    end

    ------------------------------------------------------------ cities
    local cityList
    local function cities()
        if not cityList then
            cityList = {}
            for _, id in ipairs(ChapterModel.GetCityBuildingList()) do
                local row = cfg("BaseChapter", id)
                if row and tostring(row.branchEvent):find("%d") then
                    cityList[#cityList + 1] = { id = id, events = numbers(row.branchEvent) }
                end
            end
        end
        return cityList
    end

    local function isOpen() return RoleSystemOpenModel.CheckSystemOpenByType(FEATURE, false, false) end

    local function level(total)
        local t, best = ConfigMgr.Get(ConfigData.BaseBranchLv), 1
        for i = 1, t:GetCount() do
            local row = t:GetById(i)
            if row and row.needNum <= total then best = i end
        end
        return best, t:GetCount()
    end

    local function room()
        local row = cfg("BaseBranchLv", (level(data().total)))
        local fine, extra = pcall(RoleBuffModel.GetBuffValueByType, RoleBuffModel.BuffType.EverydayBranchEventAdd)
        return (row and row.maxEvent or 6) + (fine and tonumber(extra) or 0) - #data().nodes
    end

    ------------------------------------------------------------ this week and last week
    local function week()
        local d, begin = data(), weekStart(os.time())
        local w = d.week
        if w and w.begin == begin then return w end
        if w then
            local cityCount = {}
            for key, list in pairs(w.cities) do cityCount[#cityCount + 1] = key:sub(2) .. ";" .. #list end
            table.sort(cityCount)
            local followed = weekStart(w.begin + WEEK + 43200) == begin
            d.last = { count = followed and w.count or 0, cities = followed and table.concat(cityCount, ",") or "",
                groups = followed and w.groups or {} }
        end
        d.week = { begin = begin, count = 0, cities = {}, groups = {}, from = api.save().chapter.curChapter }
        api.markDirty()
        return d.week
    end

    local function groupCount(groups, text)
        local n = 0
        for _, id in ipairs(numbers(text)) do n = n + (groups["g" .. id] or 0) end
        return n
    end

    -- the badge of the week: the best filled theme, else the plain "busy" or "idle" one
    local function badge(count, groups)
        if count == 0 then return "" end
        local t, best, share, fallback = ConfigMgr.Get(ConfigData.BaseWeeklyAchievement), nil, 1, nil
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            local own = row.eventGroup == "0" and count or groupCount(groups, row.eventGroup)
            if row.target == 0 then
                fallback = row.id .. "," .. count
            elseif own / row.target >= share then
                best, share = row.id .. "," .. own, own / row.target
            end
        end
        return best or fallback or ""
    end

    local function record()
        local d, w = data(), week()
        local now, passed, done, levels = api.save().chapter.curChapter, {}, {}, {}
        for _, city in ipairs(cities()) do
            if city.id >= w.from and city.id < now then passed[#passed + 1] = city.id end
        end
        for key in pairs(d.done) do done[#done + 1] = tonumber(key:sub(2)) end
        for key in pairs(d.levels) do levels[#levels + 1] = tonumber(key:sub(2)) end
        table.sort(done)
        table.sort(levels)
        local finished = {}
        for key, list in pairs(w.cities) do finished[#finished + 1] = key:sub(2) .. ":" .. table.concat(list, ",") end
        table.sort(finished)
        return { id = api.ROLE_ID, roleId = api.ROLE_ID, lv = (level(d.total)), finishCnt = w.count,
            totalFinishCnt = d.total, drawBoxCnt = d.boxes, drawLvReward = table.concat(levels, ","),
            finishEventStr = table.concat(done, ","), lastRefreshTime = d.next or 0, weekBeginTime = w.begin,
            lastPassChapterStr = "", lastFinishEvent = d.last.count, lastFinishChapterStr = d.last.cities or "",
            lastAchievementStr = badge(d.last.count, d.last.groups or {}), nowPassChapterStr = table.concat(passed, ","),
            nowFinishEvent = w.count, nowFinishChapterStr = table.concat(finished, "#"),
            nowAchievementStr = badge(w.count, w.groups), drawWeeklyReward = d.last.drawn and 1 or 0,
            drawWeeklyFinishReward = w.drawn and 1 or 0 }
    end
    api.cityRecord = record

    local function nodeRecord(node)
        return { id = node.id, roleId = api.ROLE_ID, eventId = node.eventId, chapter = node.chapter, module = 0,
            eventTriggersTimestamp = 0 }
    end

    local function nodeList()
        local list = {}
        for i, node in ipairs(data().nodes) do list[i] = nodeRecord(node) end
        return list
    end

    ------------------------------------------------------------ new events
    local function restock(row)
        local event = cfg("BaseEvent", row.eventId)
        if not event or event.type ~= KIND.Shop then return end
        H.ProtoID_PushShopInfo({ shopType = SHOP_TYPE.EventShop })
        local shop, wanted = api.save().shop[SHOP_TYPE.EventShop], {}
        for _, id in ipairs(numbers(event.param2)) do wanted[id] = true end
        for _, item in ipairs(shop.items) do
            if wanted[item.shopId] then item.leftCnt, wanted[item.shopId] = 1, nil end
        end
        for id in pairs(wanted) do shop.items[#shop.items + 1] = { shopId = id, leftCnt = 1, cumulateNum = 0 } end
        H.ProtoID_PushShopInfo({ shopType = SHOP_TYPE.EventShop })
    end

    local function add(eventId, chapter)
        local d, row = data(), cfg("BaseBranchEvent", eventId)
        if not row or not cfg("BaseEvent", row.eventId) then return end
        local node = { id = d.nextId, eventId = eventId, chapter = chapter }
        d.nextId = d.nextId + 1
        d.nodes[#d.nodes + 1] = node
        restock(row)
        api.markDirty()
        return node
    end
    api.addCityEvent = add

    local function candidates()
        local d, pool, total, waiting = data(), {}, 0, {}
        local reached = api.save().chapter.curChapter
        for _, node in ipairs(d.nodes) do waiting[node.eventId] = true end
        for i, city in ipairs(cities()) do
            if city.id < reached or i == 1 then
                for _, id in ipairs(city.events) do
                    local row = cfg("BaseBranchEvent", id)
                    local before = row and tonumber(row.preEvent) or 0
                    if row and not waiting[id] and not d.done["e" .. id]
                        and (before == 0 or before == id or d.done["e" .. before]) then
                        local weight = math.max(row.bonus or 1, 1)
                        total = total + weight
                        pool[#pool + 1] = { id = id, chapter = city.id, weight = weight }
                    end
                end
            end
        end
        return pool, total
    end

    local function addRandom()
        local pool, total = candidates()
        if total == 0 then return end
        local roll = math.random(total)
        for _, c in ipairs(pool) do
            roll = roll - c.weight
            if roll <= 0 then return add(c.id, c.chapter) end
        end
    end

    -- the first events are fixed: "1,event#2,event|chapter,chapter"
    local function firstEvents()
        local ids, places = tostring(setting().paramStr):match("^(.-)|(.*)$")
        local chapters = StringUtils.SplitToNumber(places or "", ",")
        for nth, id in string.gmatch(ids or "", "(%d+),(%d+)") do
            add(tonumber(id), chapters[tonumber(nth)] or 2)
        end
    end

    local function refresh()
        if not isOpen() then return end
        local d, now, wait = data(), os.time(), math.max(setting().param1, 60)
        if not d.next then
            firstEvents()
            d.next = now + wait
        end
        while d.next <= now and room() > 0 do
            if not addRandom() then break end
            d.next = d.next + wait
        end
        -- while the list is full the clock stands still
        if d.next <= now then d.next = now end
        if d.next > now + wait then d.next = now + wait end
        api.markDirty()
    end

    local function pushInfo()
        ok("ProtoID_BranchInfo", { roleBranchEvent = record(), roleBranchEventNodeList = nodeList() })
    end

    function H.ProtoID_BranchInfo()
        refresh()
        pushInfo()
    end

    ------------------------------------------------------------ finishing
    local function find(nodeId)
        for i, node in ipairs(data().nodes) do
            if node.id == nodeId then return node, i end
        end
    end

    local function copyRewards(list)
        local out = {}
        for i, r in ipairs(list) do out[i] = { a = r.a, b = r.b } end
        return out
    end

    -- removes the event from the list and counts it
    local function complete(node, row)
        local d, w = data(), week()
        local _, at = find(node.id)
        table.remove(d.nodes, at)
        d.total, w.count = d.total + 1, w.count + 1
        if row.type ~= BranchEventModel.EventType.normoal then d.done["e" .. row.id] = 1 end
        local city = "c" .. node.chapter
        w.cities[city] = w.cities[city] or {}
        table.insert(w.cities[city], row.id)
        w.groups["g" .. row.group] = (w.groups["g" .. row.group] or 0) + 1
        api.event("cityEvent")
        api.markDirty()
        ok("ProtoID_DelBranchEventNode", { nodeId = node.id })
    end

    local function reply(event, isWin, rewards, more)
        local double = api.hasPerk(api.PERK.Event)
        api.grant(rewards)
        if double then api.grant(rewards) end
        -- the 777 reels look their prizes up by number, so the second half has its own list there
        if more and more.luckSevenList then
            more.deductionRewardList = double and copyRewards(rewards) or {}
        else
            rewards = api.perkRewards(api.PERK.Event, rewards)
        end
        local result = { eventId = event.id, isWin = isWin, isFight = false, subType = 0, rewardList = copyRewards(rewards),
            deductionRewardList = {}, roleDeductionReward = "", roleBranchEvent = record() }
        for key, value in pairs(more or {}) do result[key] = value end
        ok("ProtoID_BranchFinish", result)
    end

    local function refuse(name, text) send(name, 0, { msg = text or "" }) end

    -- three reels; "7#4" is the chance of a triple and of the 777
    local function lucky(event)
        local reel, chance = {}, numbers(event.param3)
        for i, entry in ipairs(BagModel.GetAwardListByGiftId(tonumber(event.param1))) do
            reel[i] = { a = entry:BaseId(), b = entry:Num() }
        end
        local roll = math.random(100)
        if roll <= (chance[2] or 0) then
            local jackpot = api.giftRewards(event.param2)
            return jackpot, { luckSevenList = copyRewards(jackpot), rewardList = {}, luckSevenRewardLv = 2,
                multiples777 = 0 }
        end
        local picks, times, kind = {}, 0, 0
        if roll <= (chance[1] or 0) + (chance[2] or 0) then
            local entry = reel[math.random(#reel)]
            times, kind = 2, 1
            for i = 1, 3 do picks[i] = { a = entry.a, b = entry.b * times } end
        else
            for i = 1, 3 do picks[i] = reel[math.random(#reel)] end
            while picks[1] == picks[2] and picks[2] == picks[3] do picks[3] = reel[math.random(#reel)] end
        end
        return copyRewards(picks), { luckSevenList = copyRewards(picks), rewardList = {}, luckSevenRewardLv = kind,
            multiples777 = times }
    end

    local function gamePrize(event, isWin, choice)
        local gifts = numbers(event.reward)
        if event.type == KIND.SeaRobbery then return tonumber(event.param1) end
        if event.type == KIND.Talk or event.type == KIND.TalkNew then return gifts[choice] or gifts[1] end
        if event.type == KIND.LuckyBall then
            local weights, total = numbers(event.param1), 0
            for i = 1, #gifts do total = total + (weights[i] or 1) end
            local roll = math.random(math.max(total, 1))
            for i = 1, #gifts do
                roll = roll - (weights[i] or 1)
                if roll <= 0 then return gifts[i] end
            end
        end
        return isWin and gifts[1] or gifts[2] or gifts[1]
    end

    local function fight(node, zoneText)
        data().fighting = node.id
        if not api.startBattle(BattleType.EBranchEvent, tonumber(zoneText)) then
            data().fighting = nil
            return refuse("ProtoID_BranchFinish", "peta pertempuran tidak ada")
        end
        -- the real answer comes when the fight ends; until then the request must not count as waiting
        HandlerServer.ReceiveClientCallBack(netEventIDs.ProtoID_BranchFinish)
    end

    function H.ProtoID_BranchFinish(p)
        local node = find(tonumber(p.nodeId))
        local row = node and cfg("BaseBranchEvent", node.eventId)
        local event = row and cfg("BaseEvent", row.eventId)
        if not event then
            refuse("ProtoID_BranchFinish", "event sudah selesai")
            return pushInfo()
        end
        if event.type == KIND.Battle then return fight(node, event.param1) end
        -- some talks lead straight into a fight
        local follow = cfg("BaseEvent", tonumber(tostring(event.exId):match("^%d+")) or 0)
        if follow and follow.type == KIND.Battle then return fight(node, follow.param1) end
        local isWin, choice = tonumber(p.isWin) == 1, tonumber(p.resultParam) or 1
        local price, count = numbers(event.costItem)[choice], numbers(event.costCount)[choice]
        if (price or 0) > 0 and (count or 0) > 0 and not api.pay(price, count) then
            return refuse("ProtoID_BranchFinish", "bahan kurang")
        end
        complete(node, row)
        if event.type == KIND.Luck777 then
            local rewards, more = lucky(event)
            return reply(event, true, rewards, more)
        end
        reply(event, isWin, api.giftRewards(gamePrize(event, isWin, choice)))
    end

    api.battles[BattleType.EBranchEvent] = function(_, isWin)
        local d = data()
        local node = find(d.fighting)
        local row = node and cfg("BaseBranchEvent", node.eventId)
        local event = row and cfg("BaseEvent", row.eventId)
        d.fighting = nil
        if not event then return refuse("ProtoID_BranchFinish") end
        local rewards = {}
        if isWin then
            rewards = api.giftRewards(numbers(event.reward)[1])
            complete(node, row)
        end
        reply(event, isWin, rewards, { isFight = true })
    end

    -- puts one puzzle piece in place for diamonds
    function H.ProtoID_UseSawPuzzle(p)
        local event = cfg("BaseEvent", tonumber(p.id))
        if event and api.pay(MONEY_TYPE.Diamond, tonumber(event.param2) or 0) then
            ok("ProtoID_UseSawPuzzle", {})
        else
            refuse("ProtoID_UseSawPuzzle", "diamond kurang")
        end
    end

    ------------------------------------------------------------ level and weekly boxes
    local function pay(name, giftId)
        local rewards = api.giftRewards(giftId)
        api.grant(rewards)
        api.markDirty()
        ok(name, { roleBranchEvent = record(), rewardList = copyRewards(rewards) })
    end

    function H.ProtoID_DrawBranchEventLvReward(p)
        local d, wanted = data(), tonumber(p.level) or 0
        if wanted < 2 or wanted > (level(d.total)) or d.levels["l" .. wanted] then
            return refuse("ProtoID_DrawBranchEventLvReward", "hadiah level belum bisa diambil")
        end
        d.levels["l" .. wanted] = 1
        ok("ProtoID_DrawBranchEventLvReward", {})
        -- the game shows nothing for that reply; the box reply opens the reward window
        pay("ProtoID_DrawBranchBox", cfg("BaseBranchLv", wanted).reward)
    end

    function H.ProtoID_DrawBranchBox()
        local d = data()
        local now, top = level(d.total)
        if now < top or d.total - cfg("BaseBranchLv", top).needNum < (d.boxes + 1) * BOX_COUNT then
            return refuse("ProtoID_DrawBranchBox", "kotak belum penuh")
        end
        d.boxes = d.boxes + 1
        pay("ProtoID_DrawBranchBox", BOX_GIFT)
    end

    function H.ProtoID_LastWeekReward()
        local d = data()
        week()
        if d.last.count == 0 or d.last.drawn then return refuse("ProtoID_LastWeekReward", "sudah diambil") end
        d.last.drawn = true
        pay("ProtoID_LastWeekReward", cfg("BaseGameConfig", GameConfigModel.BranchWeekly).param1)
    end

    function H.ProtoID_NowWeekReward()
        local w, row = week(), cfg("BaseGameConfig", GameConfigModel.BranchWeekly)
        if w.drawn or w.count < row.param3 then return refuse("ProtoID_NowWeekReward", "event minggu ini kurang") end
        w.drawn = true
        pay("ProtoID_NowWeekReward", row.param2)
    end

    EventSystemModel.GetBoxId = function() return BOX_GIFT end
    EventSystemModel.GetBoxEndTimes = function() return BOX_COUNT end

    api.onEnterGame[#api.onEnterGame + 1] = function()
        data().fighting = nil
    end
end
