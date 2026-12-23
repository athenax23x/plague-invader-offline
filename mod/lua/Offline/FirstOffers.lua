-- First Recharge (system 56), now unlocked with diamonds: offers that pay on three days and, behind two of them, a
-- great gift that pays at once. S.firstOffers = { o1001 = { time = second of the purchase, got = { d1 = 1, ... } }, ... }
return function(api)
    local H, ok, cfg = api.H, api.ok, api.cfg
    local NEVER = -1
    local V_EXP = 26
    -- payId: what the great gift windows ask the shop server for; after: the offer that has to be bought first
    local OFFERS = {
        { id = 1001, price = 600, payId = 9000011, days = 3 },
        { id = 10011, price = 900, payId = 9000013, days = 3 },
        { id = 10012, price = 1800, payId = 9000014, days = 3 },
        { id = 10013, price = 3600, payId = 9000015, days = 3 },
        { id = 1011, price = 1500, payId = tonumber(cfg("BaseFirstRecharge", 1011).payId), after = 1001 },
        { id = 2001, price = 1200, payId = 9000012, days = 3, after = 1011 },
        { id = 2011, price = 3000, payId = tonumber(cfg("BaseFirstRecharge", 2011).payId), after = 2001 },
    }
    local byId = {}
    for _, offer in ipairs(OFFERS) do
        byId[offer.id] = offer
        api.sell(offer.payId, offer.price)
    end

    local function bought(id) return (api.save().firstOffers or {})["o" .. id] end
    local function gift(offer, day) return api.split(cfg("BaseFirstRecharge", offer.id).reward)[day] end
    -- offers whose rewards are all in the shops are gone
    local function needless(offer)
        for day = 1, offer.days or 1 do if not api.giftInShops(gift(offer, day)) then return false end end
        return true
    end
    local function available(offer) return (not offer.after or bought(offer.after) ~= nil) and not needless(offer) end
    -- what was paid for stays until it is collected
    local function shown(offer)
        local mine = bought(offer.id)
        for day = 1, mine and (offer.days or 1) or 0 do if not mine.got["d" .. day] then return true end end
        return available(offer)
    end
    -- the game asks offer 1001 whether the window of all offers of its kind is there
    local FIRST, KIND = 1001, 1
    local function kind(offer) return cfg("BaseFirstRecharge", offer.id).type end
    local function windowOpen()
        for _, offer in ipairs(OFFERS) do if kind(offer) == KIND and shown(offer) then return true end end
        return false
    end

    -- An offer that is not there yet ends in the past, which hides its button. The others never run out:
    -- the original few days after registration are long over in most saves.
    local function record(offer)
        local mine = bought(offer.id)
        local flags = {}
        for day = 1, offer.days or 1 do flags[day] = mine and mine.got["d" .. day] or 0 end
        local here = shown(offer)
        return { id = offer.id, type = here and kind(offer) or 0, rewardListStr = table.concat(flags, "#"), completeTime = mine and mine.time or 0,
            endTime = (here or offer.id == FIRST and windowOpen()) and NEVER or 1, createTime = 0, progress = mine and 1 or 0, targetValue = 1 }
    end

    function H.ProtoID_RoleFirstRecharge()
        local list, base = {}, {}
        for i, offer in ipairs(OFFERS) do
            list[i], base[i] = record(offer), { id = offer.id }
        end
        ok("ProtoID_RoleFirstRecharge", { roleFirstRechargeList = list, baseFirstRechargeList = base })
    end

    local function pay(offer, day)
        local rewards = api.giftRewards(gift(offer, day))
        bought(offer.id).got["d" .. day] = 1
        api.grant(rewards)
        for _, r in ipairs(rewards) do
            if r.a == V_EXP then api.addVipPoint(r.b) end       -- grant takes it for one of the endless currencies
        end
        api.markDirty()
        ok("ProtoID_ReceiveSecondRechargeGift", { rewardList = rewards, roleFirstRecharge = record(offer) })
    end

    function api.orders.BaseFirstRecharge(payId, id)
        local offer = byId[id or 0]
        if not offer or offer.payId ~= payId then return "barang tidak ada" end
        if api.locked[5600] or not available(offer) then return "belum tersedia" end
        if bought(id) then return "sudah dibeli" end
        local S = api.save()
        S.firstOffers = S.firstOffers or {}
        S.firstOffers["o" .. id] = { time = os.time(), got = {} }
        api.markDirty()
        if not offer.days then pay(offer, 1) end
        H.ProtoID_RoleFirstRecharge()
        api.paid(payId)
    end

    function H.ProtoID_ReceiveSecondRechargeGift(p)
        local offer, day = byId[tonumber(p.id) or 0], api.whole(p.drawDay)
        local mine = offer and bought(offer.id)
        local problem = not mine and "beli dulu"
            or (not offer.days or not day or day > offer.days) and "hadiah tidak ada"
            or mine.got["d" .. day] and "sudah diambil"
            or api.daysSince(mine.time) < day - 1 and "belum waktunya"
        if problem then return api.refuse("ProtoID_ReceiveSecondRechargeGift", problem) end
        pay(offer, day)
    end

    ------------------------------------------------------------ the window led to the top-up shop
    -- the window lists every offer of its kind that was sent
    local listed = FirstRechargeData.GetServerFirstRecharge
    function FirstRechargeData:GetServerFirstRecharge(id)
        return listed(self, id) and (not byId[id] or shown(byId[id]))
    end
    function FirstRechargeModel.ShowFirstRechargeLogin() end          -- no advertising at login
    local function patchWindow()
        local window = require(uiTable.WndFirstCharge.script)
        local info, list, click, tab = window.InitBaseInfo, window.UpdateListReward, window.OnGoClick, window.CellOfTabItem
        local function price(self) return byId[self.baseFirstRecharge.id].price .. " Diamonds" end
        local function unpaid(self)
            return DataMgr.Get(FirstRechargeData):GetDrawReward(self.baseFirstRecharge.id, self.curDay)
                == FirstRechargeBtnState.no
        end
        function window:InitBaseInfo(...)
            info(self, ...)
            self.Com_ActReward:GetChild("price1_2").text = price(self)
        end
        function window:UpdateListReward(...)
            list(self, ...)
            if unpaid(self) then self.btnGo.title = price(self) end
        end
        function window:CellOfTabItem(index, item, ...)
            tab(self, index, item, ...)
            local text = byId[self.baseFirstRechargeGroups[index].id].price .. "\nDiamonds"
            item:GetChild("txtTitle").text, item:GetChild("txtTitle1").text = text, text
        end
        function window:OnGoClick(...)
            if not unpaid(self) then return click(self, ...) end
            local offer = byId[self.baseFirstRecharge.id]
            HandlerServer.SendClientCall(netEventIDs.ProtoID_GetOrderId, "payId", offer.payId, "channelId", 0,
                "extendParam", "BaseFirstRecharge#" .. offer.id)
        end
    end
    api.patchWindows({ firstOffers = patchWindow })
    api.onEnterGame[#api.onEnterGame + 1] = H.ProtoID_RoleFirstRecharge
end
