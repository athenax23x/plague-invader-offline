-- War Orders: one pass for each thing to play. A pass runs for a month and has 30 levels; everybody collects the first
-- lane, the others are opened with diamonds. Levels come from playing and can be bought too.
-- S.passes = { active = { since = first day of the month, exp, lane1 = 1, lane2 = 1, got = { free, lane1, lane2 } }, ... }
--   got: the last level collected in that lane
return function(api)
    local H, ok = api.H, api.ok
    local WAR_ORDER, STAGE = 11, 1
    local LEVELS, LEVEL_EXP, LEVEL_PRICE = 30, 100, 150
    local DIAMOND, STAR5, STAR6 = 1, 205, 206
    local SHARD, SSS_SHARD, SS_CARD, SSS_CARD = 55011, 55041, 50002, 50003
    local CORE, GOLD_CORE, AWAKEN, IRON, TOY = 320, 321, 317, 701, 52322
    local GOLD_GEAR, RED_GEAR, PLATINUM_GEAR, RAINBOW_GEAR = 37010, 35111, 35114, 52166
    local PICTURE, BUTTON = "ui://资源_VIP/bg_tequan_0", "tex://UIDynamic/Activity1/Activity1_01/anniu_icon_0"

    local kinds = RoleSystemOpenModel.BaseSystemType
    local function system(id) return function() return (RoleSystemOpenModel.CheckSystemOpenByType(id, false, false)) end end

    -- gain: pass EXP for one of: a point of play, a wave, a stage, a floor, a summon
    -- items: small, medium, large and the last prize of the pass
    local PASSES = {
        { key = "active", id = 9301, entry = 601, name = "Activity Pass", des = "Play anything to raise this pass",
            jump = "All#WndTaskMain#1", gain = 10, lanes = 2, items = { { GOLD_GEAR, 1 }, { CORE, 1 }, { SS_CARD, 1 }, { SSS_CARD, 2 } } },
        { key = "expedition", id = 9302, entry = 602, name = "Expedition Pass", des = "Win waves of the Expedition",
            jump = "All#WndFightMain#1", gain = 25, lanes = 2, open = system(kinds.Expedition),
            items = { { IRON, 20 }, { AWAKEN, 5 }, { RED_GEAR, 1 }, { PLATINUM_GEAR, 1 } } },
        { key = "campaign", id = 9303, entry = 603, name = "Hero Battle Pass", des = "Clear stages of the Hero Battles",
            jump = "All#WndFightMain#3", gain = 50, lanes = 2, open = system(kinds.HeroBattle),
            items = { { SHARD, 20 }, { STAR5, 1 }, { STAR6, 1 }, { RAINBOW_GEAR, 1 } } },
        { key = "recruit", id = 9309, entry = 609, name = "Wish Pass", des = "Summon heroes to raise this pass",
            jump = "All#WndPermanentRecruitHero", gain = 5, lanes = 2, open = system(kinds.PermanentRecruitHero),
            items = { { SHARD, 20 }, { SSS_SHARD, 10 }, { SS_CARD, 1 }, { SSS_CARD, 2 } } },
    }
    for camp, name in ipairs({ "Bounty", "Empire", "City", "Awakener", "Reconstructor" }) do
        local shard = 55041 + camp
        PASSES[#PASSES + 1] = { key = "camp" .. camp, id = 9303 + camp, entry = 603 + camp, name = name .. " Tower Pass",
            des = "Clear floors of the " .. name .. " Tower", jump = "All#WndCampTower#" .. camp, gain = 50, lanes = 1,
            open = system(kinds.TowerCamp), items = { { shard, 10 }, { CORE, 1 }, { shard, 40 }, { SSS_CARD, 1 } } }
    end
    PASSES[#PASSES + 1] = { key = "camp98", id = 9310, entry = 610, name = "Sky Tower Pass", des = "Clear floors of the Sky Tower",
        jump = "All#WndCampTower#98", gain = 50, lanes = 1, open = function() return (api.save().tower or {}).openSky == true end,
        items = { { CORE, 1 }, { GOLD_CORE, 1 }, { TOY, 1 }, { RAINBOW_GEAR, 1 } } }
    local PRICE = { [1] = 1500, [2] = 3000 }

    -- What one level pays. Free: a little of everything, twice on every fifth level. The lanes for diamonds: more, a
    -- large prize on every fifth level and the last prize at the end.
    local function prize(pass, lane, level)
        local small, medium, large, last = unpack(pass.items)
        local step = level % 5
        if lane == 0 then
            if level == LEVELS then return large[1], large[2] end
            if step == 0 then return medium[1], medium[2] * 2 end
            if step == 3 then return small[1], small[2] end
            return DIAMOND, 100
        end
        if level == LEVELS then return last[1], last[2] * lane end
        if step == 0 then return large[1], large[2] * lane end
        if step == 2 then return small[1], small[2] * lane end
        if step == 4 then return medium[1], medium[2] * lane end
        return DIAMOND, 300 * lane
    end

    local byId, byKey, gifts, giftCount = {}, {}, {}, 0
    local function gift(item, count)
        local name = item .. "x" .. count
        if not gifts[name] then
            giftCount = giftCount + 1
            gifts[name] = api.gift(990006000 + giftCount, item, count)
        end
        return gifts[name]
    end

    local function monthEnd() return (select(2, api.period("month"))) end
    local LANES = { [0] = "free", "lane1", "lane2" }

    local function progress(pass)
        local own, since = (api.save().passes or {})[pass.key], api.period("month")
        if not own or own.since < since then own = { since = since, exp = 0 } end
        own.got = own.got or {}
        return own
    end
    local function keep(pass, own)
        local S = api.save()
        S.passes = S.passes or {}
        S.passes[pass.key] = own
        api.markDirty()
    end
    local FULL = (LEVELS - 1) * LEVEL_EXP
    local function levelOf(own) return math.floor(own.exp / LEVEL_EXP) + 1 end
    -- a pass whose prizes are all in the shops is gone, but one that was paid for runs to the end of its month
    local function needless(pass)
        local own, ids = progress(pass), {}
        if own.lane1 or own.lane2 then return false end
        for i, item in ipairs(pass.items) do ids[i] = item[1] end
        return api.inShops(ids)
    end
    local function isOpen(pass) return api.packsOpen() and (not pass.open or pass.open()) and not needless(pass) end

    local function waiting(pass, own)
        for lane = 0, pass.lanes do
            if (lane == 0 or own[LANES[lane]]) and (own.got[LANES[lane]] or 0) < levelOf(own) then return true end
        end
        return false
    end

    for _, pass in ipairs(PASSES) do
        byId[pass.id], byKey[pass.key] = pass, pass
        pass.rows, pass.gifts, pass.pay = {}, {}, {}
        local listed = {}
        local function add(lane, level)
            local id = gift(prize(pass, lane, level))
            if not listed[id] then
                listed[id] = true
                pass.gifts[#pass.gifts + 1] = id
            end
            return id
        end
        for level = 1, LEVELS do
            pass.rows[level] = { id = pass.id * 100 + level, activityId = pass.id, lv = level, stage = STAGE,
                exp = level < LEVELS and LEVEL_EXP or 0, cost = LEVEL_PRICE, reward = add(0, level), advReward = add(1, level),
                advReward2 = pass.lanes == 2 and add(2, level) or 0, sign = level % 5 == 0 and 1 or 0, isCirculate = 0,
                circulateNeedLv = 0, circulateMaxLv = 0 }
        end
        for lane = 1, pass.lanes do
            pass.pay[lane] = 9000000 + (pass.id - 9300) * 10 + 100 + lane
            api.sell(pass.pay[lane], PRICE[lane])
        end
        api.activity({ id = pass.id, activityType = WAR_ORDER, entryClassify = "6", entryType = pass.entry, name = pass.name,
            sort = 950 + pass.id % 100, paramStr = "#FFD45E", endTime = monthEnd, activityButton = BUTTON .. "7",
            bannerPic1 = table.concat({ PICTURE .. "3", BUTTON .. "8", PICTURE .. "4", PICTURE .. "3" }, "#"),
            bannerPic2 = BUTTON .. "7", open = function() return isOpen(pass) end,
            red = function() return waiting(pass, progress(pass)) end })
    end

    local function record(pass)
        local own = progress(pass)
        local level, got = levelOf(own), {}
        for lane = 0, 2 do
            local ids = {}
            for i = 1, own.got[LANES[lane]] or 0 do ids[i] = pass.rows[i].id end
            got[lane] = table.concat(ids, ",")
        end
        return { id = pass.id, activityId = pass.id, relateId = pass.id, lv = level, exp = own.exp - (level - 1) * LEVEL_EXP,
            isBuy = (own.lane1 or own.lane2) and 1 or 0, buyStage = own.lane1 and "1" or "", buyStage2 = own.lane2 and "1" or "",
            strRewardList = got[0], strAdvReward = got[1], strAdvReward2 = got[2], expireTime = monthEnd(),
            circulateRewardNum = 0, circulateAdvRewardNum = 0, circulateAdvReward2Num = 0 }
    end

    function H.ProtoID_RoleActivityWarOrderInfo(p)
        local pass = byId[tonumber(p.activityId) or 0]
        if not pass then return api.refuse("ProtoID_RoleActivityWarOrderInfo", "pass tidak ada") end
        ok("ProtoID_RoleActivityWarOrderInfo", { activityId = pass.id, activityWarOrder = { id = pass.id, group = pass.id,
            type = pass.lanes - 1, stage = tostring(STAGE), payid = tostring(pass.pay[1]), payId2 = tostring(pass.pay[2] or ""), payType = "2", payType2 = "2",
            jumpDes = pass.des, jump = pass.jump, shopDay = 99 },        -- levels are on sale on the last 99 days: always
            activityWarOrderReward = pass.rows, activityGiftList = api.giftRows(pass.gifts), activityAdvGiftList = {},
            roleActivity = record(pass) })
    end

    local function update(pass)
        ok("ProtoID_RoleActivityWarOrderUpdate", { activityId = pass.id, roleActivityWarOrder = record(pass) })
        api.pushRed()
    end

    ------------------------------------------------------------ levels
    -- `times` things done that raise the pass `key`
    function api.passExp(key, times)
        local pass = byKey[key]
        if not pass or not isOpen(pass) then return end
        local own = progress(pass)
        if own.exp >= FULL then return end
        own.exp = math.min(own.exp + pass.gain * times, FULL)
        keep(pass, own)
        update(pass)
    end
    api.onPlay[#api.onPlay + 1] = function(points) api.passExp("active", points) end
    api.onEvent[#api.onEvent + 1] = function(what, count) if what == "draw" then api.passExp("recruit", count) end end

    function H.ProtoID_BuyWarOrderLevel(p)
        local name, pass = "ProtoID_BuyWarOrderLevel", byId[tonumber(p.id) or 0]
        if not pass or not isOpen(pass) then return api.refuse(name, "pass tidak ada") end
        local own = progress(pass)
        if own.exp >= FULL then return api.refuse(name, "level sudah penuh") end
        if not api.pay(tostring(DIAMOND), tostring(LEVEL_PRICE)) then return api.refuse(name, "berlian kurang") end
        own.exp = math.min(own.exp + LEVEL_EXP, FULL)
        keep(pass, own)
        ok(name, { activityId = pass.id, roleActivityWarOrder = record(pass) })
        api.pushRed()
    end

    ------------------------------------------------------------ lanes and prizes
    function api.orders.ActivityWarOrder(payId, id, stage, lane)
        local pass = byId[id or 0]
        if not pass or stage ~= STAGE or not pass.pay[lane or 0] or pass.pay[lane] ~= payId then return "barang tidak ada" end
        if not isOpen(pass) then return "belum tersedia" end
        local own = progress(pass)
        if own[LANES[lane]] then return "sudah dibeli" end
        own[LANES[lane]] = 1
        keep(pass, own)
        update(pass)
        api.paid(payId)
    end

    -- one tap collects everything that is ready
    function H.ProtoID_GetActivityWarOrderAllGift(p)
        local name, pass = "ProtoID_GetActivityWarOrderAllGift", byId[tonumber(p.id) or 0]
        if not pass or not isOpen(pass) or tonumber(p.stage) ~= STAGE then return api.refuse(name, "hadiah tidak ada") end
        local own, rewards = progress(pass), {}
        if not waiting(pass, own) then return api.refuse(name, "tidak ada hadiah") end
        local level = levelOf(own)
        for lane = 0, pass.lanes do
            local key = LANES[lane]
            if lane == 0 or own[key] then
                for i = (own.got[key] or 0) + 1, level do
                    local item, count = prize(pass, lane, i)
                    rewards[#rewards + 1] = { a = item, b = count }
                end
                own.got[key] = level
            end
        end
        keep(pass, own)
        api.grant(rewards)
        update(pass)
        ok(name, { rewardList = rewards })
    end

    ------------------------------------------------------------ the game's side
    -- Both handlers end by asking for the tasks of a pass for merged servers. There is never one, and they fail on that.
    function HandlerWarOder.onNetRoleActivityWarOrderInfo(code, result)
        NetLoader.HideLoading("ProtoID_RoleActivityWarOrderInfo", code)
        if code ~= 1 then return end
        DataMgr.Get(WarOderData):SetWarOrderActivityData(result)
        WindEvent.Broadcast(HandlerWarOder.WAR_ORDER_INFO, result)
    end
    function HandlerWarOder.onNetRoleActivityWarOrderUpdate(code, result)
        -- not asked for yet: the whole pass comes when its window opens
        if code ~= 1 or not DataMgr.Get(WarOderData):GetWarOrderActivity(result.activityId) then return end
        DataMgr.Get(WarOderData):RefreshWarOrderData(result)
        WindEvent.Broadcast(HandlerWarOder.WAR_ORDER_INFO_UPDATE, result)
        RedPointSys:Broadcast(RedPointIds.WarOrderAlliance)
        RedPointSys:Broadcast(RedPointIds.WarOrderRecruit)
    end
end
