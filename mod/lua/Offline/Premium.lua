-- What the game sold for real money, now for diamonds: Subscribe Perks (system 135), Monthly Cards (139) with
-- their shop (174), and V levels.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local DAY = 86400

    local function midnight(days)          -- so many days after today's 00:00
        local t = os.date("*t")
        return os.time({ year = t.year, month = t.month, day = t.day + days, hour = 0 })
    end

    -- whole days since the day of `time`; below 0 when the clock was set back
    function api.daysSince(time)
        return math.floor((TimeModel.GetTheDayZeroTime(os.time()) - TimeModel.GetTheDayZeroTime(time)) / DAY + 0.5)
    end

    ------------------------------------------------------------ paying
    -- The windows look the price up in the shop server's list and then ask for an order number. That list stays
    -- empty, so nothing else in the game believes there is a cash shop; only these entries are found in it.
    local prices, orders = {}, {}
    -- extra: diamonds that come with it, for the windows that show them
    local function sell(payId, diamonds, extra)
        prices[payId] = { id = payId, payId = payId, type = 2, name = "", goodsId = "", price = diamonds .. " Diamonds",
            diamond = extra or 0, vipExp = diamonds }          -- one V EXP for every diamond
    end
    -- for the other modules that sell something: orders.<name>(payId, number, ...) returns a text when it refuses
    api.sell, api.orders = sell, orders
    for _, name in ipairs({ "GetActivityPayItemById", "GetPayItemById" }) do
        local original = RechargeDataMgr[name]
        RechargeDataMgr[name] = function(self, id) return prices[id] or original(self, id) end
    end

    -- "worth" and similar amounts: there is no currency of a phone store to turn them into
    function RechargeDataMgr:GetShowRecharge(amount, plain)
        return plain and tostring(amount) or amount .. " Diamonds"
    end

    -- An accepted order number would start the store of the phone, so the answer is always "no order";
    -- that also takes the waiting sign away.
    function H.ProtoID_GetOrderId(p)
        local kind, numbers = tostring(p.extendParam or ""):match("^(%a+)#?(.*)$")
        local problem = "barang tidak ada"
        if orders[kind] then problem = orders[kind](tonumber(p.payId), unpack(api.split(numbers))) end
        if problem then GlobalFunc.ShowTipWin(problem) end
        send("ProtoID_GetOrderId", 0, { msg = problem or "" })
    end

    ------------------------------------------------------------ V levels
    -- S.vipPoint: V EXP; a save from before has the start level and exactly the points for it
    local function vipPoint()
        return math.max(api.save().vipPoint or 0, cfg("BaseVip", api.vipLevel()).vipExp)
    end
    api.vipPoint = vipPoint

    local function addVipPoint(count)
        local S, before = api.save(), api.vipLevel()
        local level, points = before, vipPoint() + count
        while cfg("BaseVip", level + 1) and points >= cfg("BaseVip", level + 1).vipExp do level = level + 1 end
        S.vipLv, S.vipPoint = level, points
        api.markDirty()
        ok("ProtoID_PushRoleAttr", { vipLv = level, vipPoint = points })
        if level == before then return end
        api.pushOpen()
        api.refreshBuffs()
        api.pushHang()
    end

    api.addVipPoint = addVipPoint

    -- V EXP for something that was sold under this pay number
    function api.paid(payId) addVipPoint(prices[payId].vipExp) end

    local function nextLevelPrice()
        local row = cfg("BaseVip", api.vipLevel() + 1)
        return row and row.vipExp - vipPoint(), row and row.id
    end

    function orders.VipLevel(_, wanted)
        local price, level = nextLevelPrice()
        if not price or wanted ~= level then return "level V tidak bisa dibeli" end
        addVipPoint(price)
    end

    -- "Get" next to the V EXP bar led to the top-up shop
    local function patchVipWindow()
        local window = require(uiTable.WndVipPrivileges.script)
        local bind = window.BindEvent
        function window:BindEvent(...)
            bind(self, ...)
            self.comExpTip:GetChild("btnGain").onClick:Set(function()
                local price, level = nextLevelPrice()
                if not price then return end
                UIModel.ShowCommonTip({ des = "Raise your V level to V" .. level .. " for " .. price .. " Diamonds?",
                    btnType = WND_COMMON_BTN_TYPE.TowButton, sureFun = function()
                        HandlerServer.SendClientCall(netEventIDs.ProtoID_GetOrderId, "payId", 0, "channelId", 0,
                            "extendParam", "VipLevel#" .. level)
                    end })
            end, self)
        end
    end

    ------------------------------------------------------------ Subscribe Perks
    -- S.subscribe = { untilTime = seconds, week = times bought, month = times bought }
    local plans                            -- pay number -> { days, extra days the first time, counter }
    local function loadPlans()
        if plans then return end
        plans = {}
        for name, price in pairs({ week = 1000, month = 3000 }) do
            local row = cfg("BaseGameConfig", name == "week" and GameConfigModel.SubscribePrivilege1
                or GameConfigModel.SubscribePrivilege2)
            plans[row.param2] = { days = row.param1, first = row.param3, counter = name }
            sell(row.param2, price)
        end
    end

    local function subscription()
        local s = api.save().subscribe or {}
        return { untilTime = s.untilTime or 0, week = s.week or 0, month = s.month or 0 }
    end
    local function subscribed() return subscription().untilTime > os.time() end
    api.subscribed = subscribed

    function H.ProtoID_SubscribePrivilegeInfo()
        local s = subscription()
        ok("ProtoID_SubscribePrivilegeInfo", { rolePrivilege = { expireTime = s.untilTime, weekCardBuyCnt = s.week,
            monthCardBuyCnt = s.month } })
    end

    function orders.Privilege(payId)
        local plan = plans and plans[payId]
        if not plan then return "barang tidak ada" end
        local s = subscription()
        local days = plan.days + (s[plan.counter] == 0 and plan.first or 0)
        s.untilTime = math.max(s.untilTime, os.time()) + days * DAY
        s[plan.counter] = s[plan.counter] + 1
        api.save().subscribe = s
        api.markDirty()
        H.ProtoID_SubscribePrivilegeInfo()
        api.refreshBuffs()
        addVipPoint(prices[payId].vipExp)
    end

    api.buffSources[#api.buffSources + 1] = function()
        return subscribed() and api.split(cfg("BaseGameConfig", GameConfigModel.SubscribePrivilege2).paramStr) or {}
    end

    ------------------------------------------------------------ Monthly Cards
    -- S.monthCards = { c1 = { untilTime, day = last claim }, c2 = ..., c3 = double rewards }
    local DOUBLE, DAYS = 3, 30
    local CARDS = {
        { id = 1, payId = 9000001, price = 1000, name = "Monthly Card", icon = 50011, item = 50011, count = 1 },
        { id = 2, payId = 9000002, price = 3000, name = "Deluxe Monthly Card", icon = 55041, item = 55041, count = 10 },
    }
    for _, card in ipairs(CARDS) do sell(card.payId, card.price) end

    local function cards() return api.save().monthCards or {} end
    local function running(id)
        local c = cards()["c" .. id]
        return c ~= nil and c.untilTime > os.time()
    end
    local function anyCard() return running(1) or running(2) end

    -- lastCount below 0: not running. Card 3 is always ready to be switched on; the others wait for money (1 of 0 paid).
    local function cardRecord(id)
        local c = cards()["c" .. id] or { untilTime = 0 }
        local left = running(id) and math.max(math.ceil((c.untilTime - os.time()) / DAY) - 1, 0) or -1
        return { id = id, roleId = api.ROLE_ID, lastCount = left, funRecharge = 0, expireTime = c.untilTime,
            todayGet = id ~= DOUBLE and (c.day or "") >= os.date("%Y%m%d") and 1 or 0 }
    end

    function H.ProtoID_MonthFundInfo()
        local base, gifts = {}, {}
        for i, card in ipairs(CARDS) do
            local item = cfg("BaseItem", card.item)
            base[i] = { id = card.id, fundtype = card.id, recharge = 1, reward = card.id, payId = card.payId,
                icon = cfg("BaseItem", card.icon).bIcon, name = card.name,
                des = "\n" .. item.name .. " x" .. card.count .. " every day for " .. DAYS .. " days."
                    .. (card.id == 2 and "\nOpens the Monthly Card Shop." or "") }
            gifts[i] = { id = card.id, item1 = card.item, minNum1 = card.count, maxNum1 = card.count, ratio1 = 10000,
                item2 = 0, item3 = 0, item4 = 0, item5 = 0 }
        end
        base[DOUBLE] = { id = DOUBLE, fundtype = DOUBLE, recharge = 0, reward = 0, payId = 0, icon = "",
            name = "Double Benefit", des = "" }
        ok("ProtoID_MonthFundInfo", { activityMonthFundList = base, goodgroup = gifts })
    end

    function H.ProtoID_RoleMonthFundInfo()
        ok("ProtoID_RoleMonthFundInfo", { RoleMonthFundList = { cardRecord(1), cardRecord(2), cardRecord(DOUBLE) } })
    end

    local function extend(id)
        local S = api.save()
        S.monthCards = S.monthCards or {}
        local c = S.monthCards["c" .. id] or {}
        -- a running card gets 30 days more; today counts as the first day of a new one
        c.untilTime = running(id) and c.untilTime + DAYS * DAY or midnight(DAYS)
        S.monthCards["c" .. id] = c
        api.markDirty()
    end

    function orders.ActivityMonthFund(payId, id)
        local card = CARDS[id or 0]
        if not card or card.payId ~= payId then return "barang tidak ada" end
        extend(id)
        H.ProtoID_RoleMonthFundInfo()
        addVipPoint(card.price)
    end

    local function refuse(name, text)
        GlobalFunc.ShowTipWin(text)
        send(name, 0, { msg = text })
    end
    api.refuse = refuse

    function H.ProtoID_ActiveMonthFund(p)
        if tonumber(p.id) ~= DOUBLE or running(DOUBLE) then return refuse("ProtoID_ActiveMonthFund", "sudah aktif") end
        if not anyCard() then return refuse("ProtoID_ActiveMonthFund", "beli kartu bulanan dulu") end
        extend(DOUBLE)
        ok("ProtoID_ActiveMonthFund", { RoleMonthFundItem = cardRecord(DOUBLE) })
    end

    function H.ProtoID_GetMonthFundGift(p)
        local card, today = CARDS[tonumber(p.id) or 0], os.date("%Y%m%d")
        if not card or not running(card.id) then return refuse("ProtoID_GetMonthFundGift", "kartu tidak aktif") end
        local c = cards()["c" .. card.id]
        if (c.day or "") >= today then return refuse("ProtoID_GetMonthFundGift", "sudah diambil") end
        c.day = today
        local rewards = { { a = card.item, b = card.count * (running(DOUBLE) and 2 or 1) } }
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetMonthFundGift", { RoleMonthFundItem = cardRecord(card.id), rewardList = rewards })
    end

    -- the red dot for "double rewards are ready" makes no sense before there is a card
    local red = WelfareModel.GetMonthCardRed
    function WelfareModel.GetMonthCardRed(...) return anyCard() and red(...) end
    -- asked for when the shops arrive at login, which is before the cards do
    local shopRed = WelfareModel.GetMonthCardShop
    function WelfareModel.GetMonthCardShop(...) return running(2) and shopRed(...) end

    ------------------------------------------------------------ login, and running out while playing
    local wasOn
    local function look()
        return table.concat({ tostring(subscribed()), tostring(running(1)), tostring(running(2)), tostring(running(DOUBLE)),
            os.date("%Y%m%d") }, " ")
    end
    api.onRequest[#api.onRequest + 1] = function()
        if not wasOn or wasOn == look() then return end
        wasOn = look()
        H.ProtoID_SubscribePrivilegeInfo()
        H.ProtoID_RoleMonthFundInfo()
        api.refreshBuffs()
    end
    api.patchWindows({ vip = patchVipWindow })
    api.onEnterGame[#api.onEnterGame + 1] = function()
        loadPlans()
        H.ProtoID_SubscribePrivilegeInfo()
        H.ProtoID_MonthFundInfo()
        H.ProtoID_RoleMonthFundInfo()
        wasOn = look()
    end
end
