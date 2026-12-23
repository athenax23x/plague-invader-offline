-- Monthly Fund (system 140) with its two cards and Growth Fund (141), paid with diamonds.
-- S.monthFunds = { f1 = { start = second of the purchase, got = days collected, day = last claim }, f2 = ... }
-- S.growthFund = { bought = 1 or nil, common = { l10 = 1, ... }, fund = { l10 = 1, ... } }
return function(api)
    local H, ok, cfg = api.H, api.ok, api.cfg
    local MONTH_FUND = 9
    local DIAMOND, STAR5, STAR6 = 1, 205, 206
    local SHARD, SSS_SHARD, SS_CARD, SSS_CARD = 55011, 55041, 50002, 50003
    local CORE, GOLD_CORE, TOY, GOLD_GEAR, RED_GEAR, PLATINUM_GEAR = 320, 321, 52322, 37010, 35111, 35114

    ------------------------------------------------------------ Monthly Fund
    -- one item a day, because the calendar only shows the first one
    local FUNDS = {
        { id = 9101, kind = 1, payId = 9000021, price = 1500, name = "Valuable Fund", days = {
            { DIAMOND, 300 }, { SHARD, 30 }, { GOLD_GEAR, 1 }, { STAR5, 1 }, { DIAMOND, 500 }, { CORE, 1 }, { SS_CARD, 1 },
            { DIAMOND, 300 }, { SHARD, 30 }, { GOLD_GEAR, 2 }, { STAR5, 1 }, { DIAMOND, 500 }, { CORE, 2 }, { SS_CARD, 1 },
            { DIAMOND, 500 }, { SHARD, 60 }, { GOLD_GEAR, 2 }, { STAR5, 2 }, { DIAMOND, 800 }, { CORE, 2 }, { SS_CARD, 1 },
            { DIAMOND, 500 }, { SHARD, 60 }, { RED_GEAR, 1 }, { STAR5, 2 }, { DIAMOND, 1000 }, { CORE, 3 }, { SSS_CARD, 1 } } },
        { id = 9102, kind = 2, payId = 9000022, price = 4500, name = "Supreme Fund", days = {
            { DIAMOND, 1000 }, { SSS_SHARD, 20 }, { RED_GEAR, 1 }, { STAR6, 1 }, { TOY, 1 }, { GOLD_CORE, 1 }, { SSS_CARD, 1 },
            { DIAMOND, 1000 }, { SSS_SHARD, 20 }, { RED_GEAR, 1 }, { STAR6, 1 }, { TOY, 1 }, { GOLD_CORE, 2 }, { SSS_CARD, 1 },
            { DIAMOND, 2000 }, { SSS_SHARD, 30 }, { RED_GEAR, 2 }, { STAR6, 1 }, { TOY, 2 }, { GOLD_CORE, 2 }, { SSS_CARD, 1 },
            { DIAMOND, 3000 }, { SSS_SHARD, 30 }, { PLATINUM_GEAR, 1 }, { STAR6, 2 }, { TOY, 2 }, { GOLD_CORE, 3 }, { SSS_CARD, 2 } } },
    }
    local LIGHT = { [SS_CARD] = true, [SSS_CARD] = true }

    local function monthOpen() return not api.locked[14000] end
    local function mine(fund) return (api.save().monthFunds or {})["f" .. fund.kind] end

    -- a finished fund can be bought again from the next day on
    local function running(fund)
        local own = mine(fund)
        if own and (own.got < #fund.days or (own.day or "") >= os.date("%Y%m%d")) then return own end
    end

    local function reached(fund)
        local own = running(fund)
        return own and math.max(math.min(api.daysSince(own.start) + 1, #fund.days), own.got) or 1
    end

    local function sign(fund)
        local own = running(fund)
        return { id = fund.id, activityId = fund.id, relateId = fund.id, isBuy = own and 1 or 0, getDay = own and own.got or 0,
            canGetDay = reached(fund) }
    end

    -- everything a fund pays, for the window that offers it: item#count|item#count
    local function total(days)
        local sum, order, parts = {}, {}, {}
        for _, item in ipairs(days) do
            if not sum[item[1]] then order[#order + 1] = item[1] end
            sum[item[1]] = (sum[item[1]] or 0) + item[2]
        end
        for i, id in ipairs(order) do parts[i] = id .. "#" .. sum[id] end
        return table.concat(parts, "|")
    end

    local byId, byRow = {}, {}
    for _, fund in ipairs(FUNDS) do
        byId[fund.id] = fund
        api.sell(fund.payId, fund.price)
        fund.gifts = {}
        fund.total = total(fund.days)
        for day, item in ipairs(fund.days) do
            fund.gifts[day] = api.gift(990000000 + fund.kind * 100 + day, item[1], item[2])
            byRow[fund.id * 100 + day] = fund
        end
        api.activity({ id = fund.id, activityType = MONTH_FUND, name = fund.name, sort = fund.kind, open = monthOpen,
            red = function() return running(fund) ~= nil and reached(fund) > running(fund).got end })
    end

    function H.ProtoID_SignFundInfo(p)
        local fund = byId[tonumber(p.activityId) or 0]
        if not fund then return api.refuse("ProtoID_SignFundInfo", "dana tidak ada") end
        local days = {}
        for day, item in ipairs(fund.days) do
            days[day] = { id = fund.id * 100 + day, day = day, reward = fund.gifts[day], payId = fund.payId, type = fund.kind,
                light = LIGHT[item[1]] and 1 or 0, totalreward = fund.total }
        end
        ok("ProtoID_SignFundInfo", { activityId = fund.id, activityGiftList = api.giftRows(fund.gifts),
            activitySignFundList = days, roleSign = sign(fund) })
    end

    local function pushFund(fund)
        ok("ProtoID_PushSignFundInfo", { activityId = fund.id, roleSign = sign(fund) })
        api.pushRed()
    end

    function api.orders.ActivitySignFund(payId, row)
        local fund = byRow[row or 0]
        if not fund or fund.payId ~= payId then return "barang tidak ada" end
        if not monthOpen() then return "belum tersedia" end
        if running(fund) then return "sudah dibeli" end
        local S = api.save()
        S.monthFunds = S.monthFunds or {}
        S.monthFunds["f" .. fund.kind] = { start = os.time(), got = 0 }
        api.markDirty()
        pushFund(fund)
        api.paid(payId)
    end

    -- collects up to and including `last`; days come one after the other
    local function collect(name, fund, last)
        local own = fund and running(fund)
        local problem = not fund and "dana tidak ada" or not own and "beli dulu"
            or last <= own.got and "sudah diambil" or last > reached(fund) and "belum waktunya"
        if problem then return api.refuse(name, problem) end
        local rewards = {}
        for day = own.got + 1, last do
            for _, r in ipairs(api.giftRewards(fund.gifts[day])) do rewards[#rewards + 1] = r end
        end
        own.got, own.day = last, os.date("%Y%m%d")
        api.grant(rewards)
        api.markDirty()
        pushFund(fund)
        ok(name, { rewardList = rewards })
    end

    function H.ProtoID_GetActivitySignFundAllGift(p)
        local fund = byId[tonumber(p.relateId) or 0]
        collect("ProtoID_GetActivitySignFundAllGift", fund, fund and reached(fund) or 0)
    end

    function H.ProtoID_GetSignFundReward(p)
        local fund = byRow[tonumber(p.id) or 0]
        collect("ProtoID_GetSignFundReward", fund, fund and tonumber(p.id) - fund.id * 100 or 0)
    end

    ------------------------------------------------------------ Growth Fund
    local GROWTH_PRICE = 2000
    -- commander level, what everybody gets, what the fund pays on top. The window shows the fund as an amount of
    -- diamonds, so those come first.
    local STEPS = {
        { 10, { DIAMOND, 100, SHARD, 10 }, { DIAMOND, 500, STAR5, 1 } },
        { 20, { DIAMOND, 100, SHARD, 10 }, { DIAMOND, 500, SHARD, 60 } },
        { 30, { DIAMOND, 150, GOLD_GEAR, 1 }, { DIAMOND, 800, SS_CARD, 1 } },
        { 40, { DIAMOND, 150, SHARD, 20 }, { DIAMOND, 800, STAR5, 2 } },
        { 50, { DIAMOND, 200, GOLD_GEAR, 1 }, { DIAMOND, 1000, RED_GEAR, 1 } },
        { 60, { DIAMOND, 200, SHARD, 20 }, { DIAMOND, 1000, SS_CARD, 1 } },
        { 70, { DIAMOND, 250, GOLD_GEAR, 2 }, { DIAMOND, 1500, STAR6, 1 } },
        { 80, { DIAMOND, 250, SHARD, 30 }, { DIAMOND, 1500, SSS_SHARD, 30 } },
        { 90, { DIAMOND, 300, CORE, 1 }, { DIAMOND, 2000, RED_GEAR, 1 } },
        { 100, { DIAMOND, 300, STAR5, 1 }, { DIAMOND, 2000, SSS_CARD, 1 } },
        { 120, { DIAMOND, 400, CORE, 1 }, { DIAMOND, 2500, STAR6, 1 } },
        { 150, { DIAMOND, 500, STAR5, 1 }, { DIAMOND, 3000, SSS_CARD, 1 } },
    }
    local COMMON, FUND = 1, 2
    local CAN, NOT_YET, GOT = 0, 1, 2
    for i, step in ipairs(STEPS) do
        step.level = step[1]
        step[COMMON], step[FUND] = api.gift(990001000 + i, unpack(step[2])), api.gift(990002000 + i, unpack(step[3]))
    end

    local function growth()
        local own = api.save().growthFund or {}
        return { bought = own.bought, common = own.common or {}, fund = own.fund or {} }
    end
    local function payId() return cfg("BaseGameConfig", GameConfigModel.GrowFund).param1 end
    function api.growthBought() return growth().bought and 1 or 0 end

    local function stepRecord(i)
        local step, own, level = STEPS[i], growth(), api.save().roleLevel
        local key = "l" .. step.level
        local waiting = level >= step.level and CAN or NOT_YET
        return { id = i, baseId = i, commonStatus = own.common[key] and GOT or waiting,
            fundStatus = own.fund[key] and GOT or waiting, progress = math.min(level, step.level), targetValue = step.level }
    end
    local function stepRecords()
        local list = {}
        for i in ipairs(STEPS) do list[i] = stepRecord(i) end
        return list
    end

    function H.ProtoID_RoleFundList()
        local base, left, own = {}, 0, growth()
        for i, step in ipairs(STEPS) do
            local key = "l" .. step.level
            left = left + (own.common[key] and 0 or 1) + (own.fund[key] and 0 or 1)
            base[i] = { id = i, des = "Reach Commander Level " .. step.level, rewardIcon = cfg("BaseItem", DIAMOND).bIcon,
                commonReward = step[COMMON], fundReward = step[FUND] }
        end
        ok("ProtoID_RoleFundList", { roleFunds = stepRecords(), activityFundTypeList = base,
            rewardCount = left })          -- the tab goes away when nothing is left
    end

    function api.orders.GrowthFund(paid)
        if api.locked[14100] or paid ~= payId() then return "barang tidak ada" end
        local own = growth()
        if own.bought then return "sudah dibeli" end
        own.bought = 1
        api.save().growthFund = own
        api.markDirty()
        api.pushExtend()
        H.ProtoID_RoleFundList()
        api.paid(paid)
    end

    function H.ProtoID_GetRoleFundGift(p)
        local i, kind = api.whole(p.id), tonumber(p.type)
        local step, own = STEPS[i or 0], growth()
        local taken = kind == COMMON and own.common or kind == FUND and own.fund or nil
        local problem = (not step or not taken) and "hadiah tidak ada" or kind == FUND and not own.bought and "beli dulu"
            or api.save().roleLevel < step.level and "level belum cukup" or taken["l" .. step.level] and "sudah diambil"
        if problem then return api.refuse("ProtoID_GetRoleFundGift", problem) end
        taken["l" .. step.level] = 1
        api.save().growthFund = own
        local rewards = api.giftRewards(step[kind])
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetRoleFundGift", { roleFund = stepRecord(i), rewardList = rewards })
    end

    -- a new commander level reaches a step while the window is closed: the red dot has to know
    local level
    api.onRequest[#api.onRequest + 1] = function()
        local now = api.save().roleLevel
        if level and level ~= now then ok("ProtoID_RoleFundRedDotUpdate", { roleFunds = stepRecords() }) end
        level = now
    end
    api.onEnterGame[#api.onEnterGame + 1] = function()
        api.sell(payId(), GROWTH_PRICE)
        level = api.save().roleLevel
        -- the game only asks at login when the systems are open by then
        H.ProtoID_RoleFundList()
        for _, fund in ipairs(FUNDS) do H.ProtoID_SignFundInfo({ activityId = fund.id }) end
    end
end
