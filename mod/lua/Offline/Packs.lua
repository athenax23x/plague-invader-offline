-- Packs the game sold for real money, now for diamonds: daily, weekly and monthly packs, the packs of Wish Summon and
-- of the Titan Core, the Super Weekly Card, the Piggy Bank and the campaign packs.
return function(api)
    local H, ok, cfg = api.H, api.ok, api.cfg
    local PAY_DIAMOND, PAY_ID = 1, 2
    local DIAMOND, STAR5, STAR6 = 1, 205, 206
    local SHARD, SSS_SHARD, SS_CARD, SSS_CARD = 55011, 55041, 50002, 50003
    local CORE, GOLD_CORE, AWAKEN, IRON = 320, 321, 317, 701
    local GOLD_GEAR, RED_GEAR, PLATINUM_GEAR, RAINBOW_GEAR = 37010, 35111, 35114, 52166
    local TOY, RED_TOY, COLLECTIBLE, RED_COLLECTIBLE = 52322, 52323, 52303, 52304
    local WIDE_1, WIDE_2 = "ui://资源_VIP/bg_tequan_03", "ui://资源_VIP/bg_tequan_04"
    local CARD_1, CARD_2 = "tex://UIDynamic/ZhiGouLiBao/zhigoulibao_01", "tex://UIDynamic/ZhiGouLiBao/zhigoulibao_02"
    local ICON = "tex://UIDynamic/Activity1/anniu_"

    ------------------------------------------------------------ daily, weekly and monthly packs
    -- S.packs = { p201 = { n = times bought, since = first day of that period }, ... }
    local RESET = { day = 1, week = 2, month = 3 }
    local DAILY, POWER, WISH, TITAN, FACTORY = 20, 21, 30, 50, 60   -- from 30 on the game's own numbers for these windows
    local ONE_TAP = 200
    -- sort: the number that shortcuts of the game look for
    -- every tab: page, its name and icon, then its labels with { id, price, times, quality, name, item, count, ... }
    local PAGES = {
        { page = DAILY, sort = 20, name = "Daily Packs", icon = ICON .. "icon_01", labs = {
            { name = "Daily", reset = "day", head = "Daily Packs#New ones every day", pic = WIDE_1, packs = {
                { ONE_TAP, 0, 1, 12, "One-Tap Pack" },         -- price and contents: what is left of the others
                { 201, 0, 1, 4, "Free Daily Gift", DIAMOND, 100, SHARD, 10 },
                { 202, 300, 2, 6, "Hero Shard Pack", DIAMOND, 300, SHARD, 60 },
                { 203, 500, 2, 8, "Gear Pack", DIAMOND, 500, GOLD_GEAR, 2 },
                { 204, 1000, 1, 10, "Elite Pack", DIAMOND, 1000, SS_CARD, 1, STAR5, 1 } } },
            { name = "Weekly", reset = "week", head = "Weekly Packs#New ones every Monday", pic = WIDE_2, packs = {
                { 211, 0, 1, 4, "Free Weekly Gift", DIAMOND, 500, STAR5, 1, SHARD, 30 },
                { 212, 1500, 1, 8, "Weekly Hero Pack", DIAMOND, 1500, SSS_CARD, 1, STAR6, 1 },
                { 213, 2500, 1, 10, "Weekly Gear Pack", DIAMOND, 2500, RED_GEAR, 2, PLATINUM_GEAR, 1 },
                { 214, 3500, 1, 12, "Weekly Treasure Pack", DIAMOND, 3500, RED_TOY, 1, RED_COLLECTIBLE, 1 } } },
            { name = "Monthly", reset = "month", head = "Monthly Packs#New ones every month", pic = WIDE_1, packs = {
                { 221, 0, 1, 6, "Free Monthly Gift", DIAMOND, 1000, SSS_SHARD, 30, STAR6, 1 },
                { 222, 5000, 1, 10, "Monthly Hero Pack", DIAMOND, 5000, 50315, 1, STAR6, 3 },
                { 223, 6000, 1, 12, "Monthly Rainbow Pack", DIAMOND, 6000, RAINBOW_GEAR, 1 },
                { 224, 6000, 1, 12, "Monthly Supreme Pack", DIAMOND, 6000, 54031, 1 } } } } },
        { page = POWER, sort = 30, name = "Power Packs", icon = ICON .. "icon_02", labs = {
            { name = "Heroes", reset = "week", head = "Hero Packs#Shards of every faction", pic = WIDE_2, packs = {
                { 231, 1000, 2, 8, "Bounty Hero Pack", DIAMOND, 500, 55042, 60 },
                { 232, 1000, 2, 8, "Empire Hero Pack", DIAMOND, 500, 55043, 60 },
                { 233, 1000, 2, 8, "City Hero Pack", DIAMOND, 500, 55044, 60 },
                { 234, 1000, 2, 8, "Awakener Hero Pack", DIAMOND, 500, 55045, 60 },
                { 235, 1000, 2, 8, "Reconstructor Hero Pack", DIAMOND, 500, 55046, 60 } } },
            { name = "Gear", reset = "week", head = "Gear Packs#From gold to rainbow", pic = WIDE_1, packs = {
                { 241, 500, 3, 8, "Golden Gear Pack", GOLD_GEAR, 4 },
                { 242, 1500, 3, 10, "Red Gear Pack", RED_GEAR, 2 },
                { 243, 3000, 2, 12, "Platinum Gear Pack", PLATINUM_GEAR, 2 } } },
            { name = "Materials", reset = "week", head = "Material Packs#For heroes and vehicles", pic = WIDE_2, packs = {
                { 251, 1000, 3, 8, "Awaken Stone Pack", AWAKEN, 10 },
                { 252, 1000, 3, 8, "Meteoric Iron Pack", IRON, 50 },
                { 253, 1500, 2, 10, "Toy Pack", TOY, 2 },
                { 254, 1500, 2, 10, "Collectible Pack", COLLECTIBLE, 2 } } } } },
        { page = WISH, name = "Wish Packs", icon = "", labs = {
            { name = "Wish Packs", reset = "week", pic = "", background = WIDE_1, packs = {
                { 301, 0, 1, 4, "Free Wish Gift", DIAMOND, 300, SHARD, 20 },
                { 302, 1500, 2, 8, "Wish Shard Pack", DIAMOND, 1000, SSS_SHARD, 60 },
                { 303, 3000, 1, 10, "Wish Hero Pack", DIAMOND, 2000, SSS_CARD, 2, STAR6, 1 } } } } },
        { page = TITAN, name = "Titan Core Packs", icon = "", labs = {
            { name = "Titan Core Packs", reset = "week", pic = "", background = WIDE_2, packs = {
                { 501, 0, 1, 4, "Free Core Gift", DIAMOND, 300, CORE, 1 },
                { 502, 1000, 3, 8, "Core Module Pack", DIAMOND, 500, CORE, 5 },
                { 503, 2500, 2, 10, "Golden Core Pack", DIAMOND, 1000, GOLD_CORE, 5 } } } } },
        { page = FACTORY, name = "Behemoth Packs", icon = "", labs = {
            { name = "Behemoth Packs", reset = "week", pic = "", background = WIDE_1, packs = {
                { 601, 0, 1, 4, "Free Behemoth Gift", DIAMOND, 300, 329, 2 },
                { 602, 1000, 3, 8, "Factory Pack", DIAMOND, 500, 329, 25 },
                { 603, 2500, 2, 10, "Premium Factory Pack", DIAMOND, 1000, 330, 25 },
                { 604, 4000, 1, 12, "Behemoth Pack", DIAMOND, 1000, 54101, 5 } } } } },
    }

    local packs, order, days = {}, {}, {}
    for _, page in ipairs(PAGES) do
        for _, lab in ipairs(page.labs) do
            for i, row in ipairs(lab.packs) do
                local pack = { id = row[1], price = row[2], limit = row[3], quality = row[4], name = row[5], reset = lab.reset,
                    items = { unpack(row, 6) }, gift = api.gift(990003000 + row[1], unpack(row, 6)), page = page, lab = lab, rank = i }
                packs[pack.id], order[#order + 1] = pack, pack
                if lab.reset == "day" and pack.id ~= ONE_TAP then days[#days + 1] = pack end
            end
        end
    end

    local function bought(pack)
        local own = (api.save().packs or {})["p" .. pack.id]
        if not own or own.since < api.period(pack.reset) then return 0 end
        return own.n
    end

    local function count(pack, times)
        local S, since = api.save(), api.period(pack.reset)
        S.packs = S.packs or {}
        local own = S.packs["p" .. pack.id]
        if not own or own.since < since then own = { n = 0, since = since } end
        own.n = own.n + times
        S.packs["p" .. pack.id] = own
        api.markDirty()
    end

    -- a pack is only there for what the shops do not have
    local function daily()
        local list = {}
        for _, pack in ipairs(days) do if not api.giftInShops(pack.gift) then list[#list + 1] = pack end end
        return list
    end
    local function left(pack) return math.max(pack.limit - bought(pack), 0) end
    -- the One-Tap Pack is there for those who own the perk, and used up when nothing else is left for today
    local function restOfToday()
        local price, items, at = 0, {}, {}
        for _, pack in ipairs(daily()) do
            local times = left(pack)
            price = price + pack.price * times
            for i = 1, times > 0 and #pack.items or 0, 2 do
                local item, n = pack.items[i], pack.items[i + 1] * times
                if not at[item] then
                    at[item] = #items + 2
                    items[#items + 1], items[#items + 2] = item, 0
                end
                items[at[item]] = items[at[item]] + n
            end
        end
        return price, items
    end
    local function onOffer(pack)
        if pack.id == ONE_TAP then return api.hasPerk(api.PERK.Daily) and #daily() > 0 end
        return not api.giftInShops(pack.gift)
    end
    local function sold(pack)
        if pack.id ~= ONE_TAP then return bought(pack) end
        for _, other in ipairs(daily()) do if left(other) > 0 then return 0 end end
        return 1
    end

    local function roleRecords()
        local list = {}
        for _, pack in ipairs(order) do
            if onOffer(pack) then
                local _, ends = api.period(pack.reset)
                list[#list + 1] = { id = pack.id, baseId = pack.id, buyTimes = sold(pack), beginTime = 0, endTime = ends,
                    nextReTime = ends }
            end
        end
        return list
    end

    function H.ProtoID_DrechargePackage()
        local base, gifts = {}, {}
        local labels, count = {}, {}                -- the labels of a page are numbered without gaps
        for _, pack in ipairs(order) do
            if onOffer(pack) then
                local page, lab = pack.page, pack.lab
                if not labels[lab] then
                    count[page] = (count[page] or 0) + 1
                    labels[lab] = count[page]
                end
                if pack.id == ONE_TAP then
                    local price, items = restOfToday()
                    pack.price = price
                    api.gift(pack.gift, unpack(items))
                end
                gifts[#gifts + 1] = pack.gift
                base[#base + 1] = { id = pack.id, page = page.page, pageName = page.name, pagePic = page.icon, lab = labels[lab],
                    labName = lab.name, name = pack.name, background = lab.background or (pack.rank % 2 == 1 and CARD_1 or CARD_2),
                    quality = pack.quality, payType = PAY_DIAMOND, payId = pack.price, buyLimit = pack.limit,
                    reward = pack.gift, rank = pack.rank, sort = page.sort or 99, discount = "none", isShow = 1,
                    reTimeType = RESET[pack.reset], vipCondition = "", relateId = 0, testShow = "", param = "",
                    nextPackageId = 0, pic = lab.pic, title = "", advert = lab.head or "", skillInfo = "", icon = "" }
            end
        end
        ok("ProtoID_DrechargePackage", { roleActivityDRechargePackageList = roleRecords(),
            activityGift = api.giftRows(gifts), activityDRechargePackageList = base })
    end

    function H.ProtoID_GetDrechargePackageGift(p)
        local name, pack = "ProtoID_GetDrechargePackageGift", packs[tonumber(p.id) or 0]
        local problem = (not pack or not onOffer(pack) or not api.packsOpen()) and "paket tidak ada"
            or sold(pack) >= pack.limit and "sudah habis"
        if problem then return api.refuse(name, problem) end
        local rewards = {}
        for _, one in ipairs(pack.id == ONE_TAP and daily() or { pack }) do
            for _ = 1, pack.id == ONE_TAP and left(one) or 1 do
                for _, r in ipairs(api.giftRewards(one.gift)) do rewards[#rewards + 1] = r end
                count(one, 1)
            end
        end
        api.grant(rewards)
        ok(name, {})
        local mine
        local records = roleRecords()
        for _, r in ipairs(records) do if r.id == pack.id then mine = r end end
        ok("ProtoID_ReceiveDrechargeGift", { roleActivityDRechargePackageList = records, roleActivitys = { mine },
            rewardList = rewards })
        -- the One-Tap Pack got smaller
        if pack.reset == "day" and onOffer(packs[ONE_TAP]) then H.ProtoID_DrechargePackage() end
    end

    -- the packs of the factory have their own window; the shop would show them as one more tab, without a picture
    local function patchPackTabs()
        local pages = DrechargeModel.GeneratePageData
        function DrechargeModel.GeneratePageData()
            local list = {}
            for _, page in ipairs(pages()) do
                if page.pageType ~= DrechargeModel.PageType.Drecharge or page.page ~= FACTORY then list[#list + 1] = page end
            end
            return list
        end
    end

    -- the title above the packs has two parts; the game splits it only on its page 20
    local function patchPackPage()
        require "UI/SeriesGift/ComSeriesGiftMain"
        -- a page opened while its packs are on their way has nothing to show yet: it opens when they are there
        local enter = ComSeriesGiftMain.OnShown
        function ComSeriesGiftMain:OnShown(pageInfo, ...)
            if pageInfo and #DataMgr.Get(DrechargeData):GetDrechargeInfo(pageInfo.page) == 0 then
                local more, count = { ... }, select("#", ...)
                HandlerDrecharge.SendDrechargePackage()
                api.later(function()
                    if #DataMgr.Get(DrechargeData):GetDrechargeInfo(pageInfo.page) > 0 then
                        enter(self, pageInfo, unpack(more, 1, count))
                    end
                end)
                return
            end
            return enter(self, pageInfo, ...)
        end
        local head = ComSeriesGiftMain.SetHeadImg
        function ComSeriesGiftMain:SetHeadImg()
            local rows = {}
            for _, row in pairs(self.tbSelectGift) do if row.page == POWER then rows[#rows + 1], row.page = row, DAILY end end
            local good, why = pcall(head, self)
            for _, row in ipairs(rows) do row.page = POWER end
            if not good then error(why, 0) end
        end
    end

    -- the buttons of a small window whose packs are all in the shops lead to the shop
    local SHOP_FOR = { [WISH] = 401, [TITAN] = 408, [FACTORY] = 409 }
    function api.shopInstead(name, data)
        local page = name == "WndDirectPurchaseLocal" and type(data) == "table" and tonumber(data.page)
        if page and SHOP_FOR[page] and #DataMgr.Get(DrechargeData):GetDrechargeInfo(page) == 0 then return SHOP_FOR[page] end
    end
    local show = UIWindManage.ShowWind
    function UIWindManage.ShowWind(name, data, ...)
        local shop = api.shopInstead(name, data)
        if shop then return show("WndShopMain", { type = shop, style = SHOP_STYLE.City }) end
        return show(name, data, ...)
    end

    -- the two small windows end with a message every second when a week runs out while they are open
    local function patchSmallWindow()
        local window = require(uiTable.WndDirectPurchaseLocal.script)
        local update, receive = window.OnUpdate, window.ReceiveGift
        function window:OnUpdate(...)
            if self.leftTime <= TimeModel.WorldTime() then
                self.leftTime = select(2, api.period("week"))
                HandlerDrecharge.SendDrechargePackage()
            end
            return update(self, ...)
        end
        function window:ReceiveGift(...)
            local fresh = self.drechargeData:GetDrechargeInfo(self.page)
            if #fresh > 0 then self.drechargePackageInfo = fresh end
            return receive(self, ...)
        end
        -- the list is gone for a moment while the new one is on its way: the window stays as it is until then
        local refresh = window.RefreshInfo
        function window:RefreshInfo(...)
            if #self.drechargeData:GetDrechargeInfo(self.page) > 0 then return refresh(self, ...) end
        end
    end

    ------------------------------------------------------------ Super Weekly Card
    -- S.weekCard = { n = bought, since = first day of the week }
    local CARD_ACTIVITY, CARD, CARD_PAY, CARD_PRICE, CARD_LIMIT = 9201, 9001, 9000031, 2000, 1
    local CARD_ITEM = 40104                                -- a box that pays on seven days
    local cardGift = api.gift(990004001, CARD_ITEM, 1, DIAMOND, 1000, SSS_SHARD, 30)
    api.sell(CARD_PAY, CARD_PRICE)
    local function weekEnd() return (select(2, api.period("week"))) end
    local function cardOpen() return api.packsOpen() and not api.giftInShops(cardGift) end
    api.activity({ id = CARD_ACTIVITY, activityType = 17, entryClassify = "0", name = "Super Weekly Card", sort = 901,
        activityButton = ICON .. "icon_03", endTime = weekEnd, open = cardOpen })

    local function cardsBought()
        local own = api.save().weekCard
        return own and own.since >= api.period("week") and own.n or 0
    end
    local function cardRecord()
        return { id = CARD, baseId = CARD, relateId = CARD_ACTIVITY, buyTimes = cardsBought(), beginTime = 0, endTime = weekEnd() }
    end

    ------------------------------------------------------------ packs of the events
    -- api.eventPack{ id, relateId = the activity, name, price = diamonds or 0, limit, reset = "day" or "week", gift, worth }
    -- S.eventPacks = { p<id> = { n = bought, since = first day of that day or week } }
    local eventPacks = {}
    function api.eventPack(pack)
        eventPacks[#eventPacks + 1] = pack
        eventPacks[pack.id] = pack
    end
    local function packsBought(pack)
        local own = (api.save().eventPacks or {})["p" .. pack.id]
        return own and own.since >= api.period(pack.reset) and own.n or 0
    end
    local function eventRecord(pack)
        return { id = pack.id, baseId = pack.id, relateId = pack.relateId, buyTimes = packsBought(pack), beginTime = 0, endTime = weekEnd() }
    end

    function H.ProtoID_GetRepeatPackageGift(p)
        local pack = eventPacks[tonumber(p.id) or 0]
        if not pack or not api.packsOpen() then return api.refuse("ProtoID_GetRepeatPackageGift", "paket tidak ada") end
        if packsBought(pack) >= pack.limit then return api.refuse("ProtoID_GetRepeatPackageGift", "sudah habis") end
        local S = api.save()
        S.eventPacks = S.eventPacks or {}
        S.eventPacks["p" .. pack.id] = { n = packsBought(pack) + 1, since = (api.period(pack.reset)) }
        local rewards = api.giftRewards(pack.gift)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_ActivityRepeatGiftUpdate", { roleActivity = { eventRecord(pack) }, rewardList = rewards })
        ok("ProtoID_GetRepeatPackageGift", {})
    end

    local cardWeek
    function H.ProtoID_RepeatPackageList()
        -- a new week: the activity carries the time at which the card ends
        local week = api.period("week")
        if cardWeek and cardWeek ~= week then H.ProtoID_ActivityInfoList() end
        cardWeek = week
        local mine, gifts = { cardRecord() }, { cardGift }
        local rows = { { id = CARD, relateId = CARD_ACTIVITY, name = "Super Weekly Card", param = "1#1000",
            background = "", background1 = WIDE_1, background2 = "", background3 = "", payType = PAY_ID, payId = CARD_PAY,
            discount = CARD_PRICE * 3 .. " Diamonds", buyLimit = CARD_LIMIT, reward = cardGift, vipCondition = "0#999", lvmin = 0,
            lvmax = 99999, reTimeType = RESET.week, exBuyLimit = "", quality = 10, sort = 1, rank = 1 } }
        for i, pack in ipairs(eventPacks) do
            mine[#mine + 1], gifts[#gifts + 1] = eventRecord(pack), pack.gift
            rows[#rows + 1] = { id = pack.id, relateId = pack.relateId, name = pack.name, param = "", background = "",
                background1 = WIDE_1, background2 = "", background3 = "", payType = PAY_DIAMOND, payId = pack.price,
                discount = pack.worth or "", buyLimit = pack.limit, reward = pack.gift, vipCondition = "0#999", lvmin = 0,
                lvmax = 99999, reTimeType = RESET[pack.reset], exBuyLimit = "", quality = 8, sort = i, rank = i }
        end
        ok("ProtoID_RepeatPackageList", { roleActivityRepeatPackageList = mine, activityGift = api.giftRows(gifts),
            activityRepeatPackageList = rows })
    end

    function api.orders.ActivityRepeatPackage(payId, id, activityId)
        if id ~= CARD or activityId ~= CARD_ACTIVITY or payId ~= CARD_PAY then return "barang tidak ada" end
        if not cardOpen() then return "belum tersedia" end
        if cardsBought() >= CARD_LIMIT then return "sudah dibeli minggu ini" end
        api.save().weekCard = { n = cardsBought() + 1, since = api.period("week") }
        local rewards = api.giftRewards(cardGift)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_ActivityRepeatGiftUpdate", { roleActivity = { cardRecord() }, rewardList = rewards })
        api.paid(payId)
    end

    local function patchCardWindow()
        local window = require(uiTable.SuperWeekCard.script)
        local update = window.OnUpdate
        function window:OnUpdate(...)
            if self.activityEndTime <= TimeModel.WorldTime() then
                self.activityEndTime = weekEnd()
                HandlerDrechargeActivity.SendDrechargeActivityPackage()
            end
            return update(self, ...)
        end
    end

    ------------------------------------------------------------ Piggy Bank
    -- S.piggy = { points = diamonds inside, n = opened this week, since = first day of that week }
    local BANK, PER_POINT = 9202, 20
    local ALL_BANKS = {
        { full = 1000, price = 500, payId = 9000041, items = { SHARD, 60, CORE, 1 }, text = "Golden Hero Shard x60, Core Module x1" },
        { full = 3000, price = 1500, payId = 9000042, items = { SSS_CARD, 1, RED_GEAR, 1 }, text = "SSS Hero Choice Card x1, Red Gear Set x1" },
        { full = 6000, price = 3000, payId = 9000043, items = { 50315, 1, STAR6, 1, PLATINUM_GEAR, 1 },
            text = "Five Factions SSS Card x1, 6-Star Reserve Officer x1, Platinum Gear Set x1" },
    }
    for i, bank in ipairs(ALL_BANKS) do
        api.sell(bank.payId, bank.price)
        bank.gift = api.gift(990004010 + i, DIAMOND, bank.full, unpack(bank.items))
    end

    local function banks()
        local list = {}
        for _, bank in ipairs(ALL_BANKS) do if not api.giftInShops(bank.gift) then list[#list + 1] = bank end end
        return list
    end
    local function bankOpen() return api.packsOpen() and #banks() > 0 end

    local function piggy()
        local own, since = api.save().piggy, api.period("week")
        if not own then return { points = 0, n = 0, since = since } end
        -- what is inside stays; only the number of banks starts again
        if own.since < since then return { points = own.points, n = 0, since = since } end
        return own
    end
    local function bankNow()
        local list = banks()
        return list[math.min(piggy().n + 1, #list)]
    end
    api.activity({ id = BANK, activityType = 36, entryClassify = "0", name = "Piggy Bank", sort = 902, paramStr = function() return tostring(#banks()) end,
        activityButton = ICON .. "icon_04", endTime = weekEnd, open = bankOpen,
        content = "Playing fills the bank: every action adds 20 diamonds and every battle won 100. A full bank can be opened"
            .. " and also holds what the shops do not sell. The banks start again every Monday.",
        red = function() return piggy().n < #banks() and piggy().points >= bankNow().full end })

    function H.ProtoID_ActivityRolePiggyBankPack()
        local own, bank = piggy(), bankNow()
        if not bank then return api.refuse("ProtoID_ActivityRolePiggyBankPack", "barang tidak ada") end
        local grade = math.min(own.n + 1, #banks())
        ok("ProtoID_ActivityRolePiggyBankPack", {
            rolePiggyBankPack = { id = grade, activityId = BANK, progress = math.min(own.points, bank.full), endTime = weekEnd(),
                buyCount = own.n, addProgress = 0, firstActivationPrompt = 0 },
            activityPiggyBankPack = { id = grade, activityId = BANK, beginNum = 0, endNum = bank.full, grade = grade, sort = grade,
                labelDisplay = "Also inside: " .. bank.text, payId = bank.payId } })
    end
    -- only a bank without a price is opened this way
    function H.ProtoID_ActivityPiggyBankPackBuy() api.refuse("ProtoID_ActivityPiggyBankPackBuy", "barang tidak ada") end

    function api.orders.ActivityPiggyBankPack(payId, grade)
        local own, list = piggy(), banks()
        local bank = list[grade or 0]
        if not bank or bank.payId ~= payId then return "barang tidak ada" end
        if not api.packsOpen() then return "belum tersedia" end
        if own.n >= #list or grade ~= own.n + 1 then return "sudah dibeli" end
        if own.points < bank.full then return "belum penuh" end
        own.points, own.n = 0, own.n + 1
        api.save().piggy = own
        local rewards = api.giftRewards(bank.gift)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_ActivityPiggyBankPackBuy", { rewardList = rewards })
        H.ProtoID_ActivityRolePiggyBankPack()
        api.pushRed()
        api.paid(payId)
    end

    -- the button on the main screen shows what is inside; during a fight the game would play its own animation for it
    local bankMoved
    api.onPlay[#api.onPlay + 1] = function(points)
        local own = piggy()
        if own.n >= #banks() or own.points >= bankNow().full then return end
        own.points = math.min(own.points + points * PER_POINT, bankNow().full)
        api.save().piggy = own
        api.markDirty()
        bankMoved = true
    end
    api.onRequest[#api.onRequest + 1] = function()
        if not bankMoved or UIWindManage.IsShowWind("WndBattleFighting") then return end
        bankMoved = false
        H.ProtoID_ActivityRolePiggyBankPack()
        api.pushRed()
    end

    ------------------------------------------------------------ campaign packs
    -- S.chapterPacks = { free = { c5 = 1, ... }, paid = { c5 = times bought, ... } }
    local CHAPTERS, CHAPTER_LIMIT = 9203, 1
    local STEPS = {
        { 5, 500, { SHARD, 20 }, { DIAMOND, 500, SHARD, 60, GOLD_GEAR, 1 } },
        { 10, 800, { GOLD_GEAR, 1 }, { DIAMOND, 800, SS_CARD, 1, GOLD_GEAR, 2 } },
        { 15, 1000, { SHARD, 40 }, { DIAMOND, 1000, STAR5, 2, CORE, 1 } },
        { 20, 1200, { STAR5, 1 }, { DIAMOND, 1200, SSS_SHARD, 60, RED_GEAR, 1 } },
        { 30, 1500, { CORE, 1 }, { DIAMOND, 1500, SSS_CARD, 1, STAR5, 2 } },
        { 40, 2000, { SS_CARD, 1 }, { DIAMOND, 2000, SSS_CARD, 1, TOY, 1 } },
        { 60, 2500, { RED_GEAR, 1 }, { DIAMOND, 2500, 50315, 1, STAR6, 1 } },
        { 80, 3000, { STAR6, 1 }, { DIAMOND, 3000, PLATINUM_GEAR, 1, GOLD_CORE, 3 } },
        { 100, 4000, { SSS_CARD, 1 }, { DIAMOND, 4000, RAINBOW_GEAR, 1, STAR6, 2 } },
    }
    for i, step in ipairs(STEPS) do
        step.id, step.chapter, step.key, step.price = CHAPTERS * 100 + i, step[1], "c" .. step[1], step[2]
        step.free, step.paid = api.gift(990005000 + i, unpack(step[3])), api.gift(990005100 + i, unpack(step[4]))
    end

    local function offered(step) return not (api.giftInShops(step.free) and api.giftInShops(step.paid)) end
    local function steps()
        local list = {}
        for _, step in ipairs(STEPS) do if offered(step) then list[#list + 1] = step end end
        return list
    end

    local function chapterPacks()
        local own = api.save().chapterPacks or {}
        return { free = own.free or {}, paid = own.paid or {} }
    end
    local function reached(step) return api.save().chapter.curChapter >= step.chapter end
    local function stepRecord(step)
        local own = chapterPacks()
        return { id = step.id, baseId = step.id, activityId = CHAPTERS, isFinish = reached(step) and 1 or 0,
            freeReward = own.free[step.key] and 1 or 0, buyPackageTimes = own.paid[step.key] or 0,
            progress = api.save().chapter.curChapter, type2Progress = "0", type2IsFinish = "0" }
    end
    local function stepRecords()
        local list = {}
        for i, step in ipairs(steps()) do list[i] = stepRecord(step) end
        return list
    end
    api.activity({ id = CHAPTERS, activityType = 60, entryClassify = "0", name = "Campaign Packs", sort = 903,
        activityButton = ICON .. "icon_05", bannerPic1 = WIDE_2, bannerText4 = "Reach chapters to open packs",
        content = "Every chapter in this list opens a free gift and a pack for diamonds. Each can be taken once.",
        open = function() return api.packsOpen() and #steps() > 0 end, red = function()
            local own = chapterPacks()
            for _, step in ipairs(steps()) do if reached(step) and not own.free[step.key] then return true end end
            return false
        end })

    function H.ProtoID_GetConditionPackageInfo(p)
        if tonumber(p.activityId) ~= CHAPTERS then return api.refuse("ProtoID_GetConditionPackageInfo", "paket tidak ada") end
        local list, gifts = {}, {}
        for i, step in ipairs(steps()) do
            list[i] = { id = step.id, activityId = CHAPTERS, type = 1, param1 = step.chapter, paramStr = "0#0", pic = "",
                freeReplaceItem = "", payReplaceItem = "", freeGift = step.free,
                payGift = step.paid, buyLimit = CHAPTER_LIMIT, payType = PAY_DIAMOND, payId = step.price }
            gifts[#gifts + 1], gifts[#gifts + 2] = step.free, step.paid
        end
        ok("ProtoID_GetConditionPackageInfo", { activityId = CHAPTERS, activityConditionPackageList = list,
            roleConditionPackageList = stepRecords(), roleActivityConditionPackageMain = { activityId = CHAPTERS, baseHeroId = 0 },
            rewardList = api.giftRows(gifts) })
    end

    -- one tap collects the free gifts of every chapter reached
    function H.ProtoID_DrawConditionPackage(p)
        local own, rewards, some = chapterPacks(), {}, false
        for _, step in ipairs(tonumber(p.activityId) == CHAPTERS and api.packsOpen() and steps() or {}) do
            if reached(step) and not own.free[step.key] then
                own.free[step.key], some = 1, true
                for _, r in ipairs(api.giftRewards(step.free)) do rewards[#rewards + 1] = r end
            end
        end
        if not some then return api.refuse("ProtoID_DrawConditionPackage", "tidak ada hadiah") end
        api.save().chapterPacks = own
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_DrawConditionPackage", { activityId = CHAPTERS, roleConditionPackageList = stepRecords(), rewardList = rewards })
        api.pushRed()
    end

    function H.ProtoID_ConditionPackageItemBuy(p)
        local name, step = "ProtoID_ConditionPackageItemBuy", STEPS[(tonumber(p.baseId) or 0) - CHAPTERS * 100]
        local own = chapterPacks()
        local problem = (not step or not offered(step) or tonumber(p.activityId) ~= CHAPTERS or not api.packsOpen()) and "paket tidak ada"
            or not reached(step) and "belum terbuka" or (own.paid[step.key] or 0) >= CHAPTER_LIMIT and "sudah dibeli"
        if problem then return api.refuse(name, problem) end
        own.paid[step.key] = (own.paid[step.key] or 0) + 1
        api.save().chapterPacks = own
        local rewards = api.giftRewards(step.paid)
        api.grant(rewards)
        api.markDirty()
        ok(name, { roleConditionPackageList = { stepRecord(step) } })
        ok("ProtoID_PushBuyConditionPackage", { roleConditionPackage = stepRecord(step), giftRewards = rewards })
    end

    -- For a price in diamonds this page reads two variables that do not exist. A free row works, so the row is drawn as
    -- one and gets its price afterwards; the button asks with the real row.
    local function patchChapterPage()
        require "UI/ConditionGiftPack/ComConditionGiftPack"
        local cell, times = ComConditionGiftPack.CellOfListReward, ComConditionGiftPack.UpdateTimeTextList
        function ComConditionGiftPack:CellOfListReward(index, item)
            local pack = self.ConditionPackageList[index]
            local price = pack.payId
            if pack.payType ~= PAY_DIAMOND or price == 0 then return cell(self, index, item) end
            pack.payId = 0
            local good, why = pcall(cell, self, index, item)
            pack.payId = price
            if not good then error(why, 0) end
            item:GetChild("buyBtn"):GetChild("title").text = price .. " Diamonds"
        end
        -- these packs belong to no hero, so there is no fight to try and no hero page to open
        local update = ComConditionGiftPack.UpdateConditionGiftPack
        function ComConditionGiftPack:UpdateConditionGiftPack(...)
            update(self, ...)
            if self.activityInfo and self.activityInfo.id == CHAPTERS then
                self.playBtn.visible, self.detailBtn.visible, self.Ctrl_GotoBtn.selectedIndex = false, false, 0
            end
        end
        function ComConditionGiftPack:UpdateTimeTextList(...)       -- these packs do not run out
            if self.activityInfo and self.activityInfo.id == CHAPTERS then self.leftTime.text = "" return end
            return times(self, ...)
        end
    end

    local chapter
    api.onRequest[#api.onRequest + 1] = function()
        local now = api.save().chapter.curChapter
        if chapter and chapter ~= now then api.pushRed() end
        chapter = now
    end

    ------------------------------------------------------------ login
    api.patchWindows({ packTabs = patchPackTabs, packPage = patchPackPage, smallPacks = patchSmallWindow, weekCard = patchCardWindow, chapterPacks = patchChapterPage })
    api.onEnterGame[#api.onEnterGame + 1] = function()
        chapter = api.save().chapter.curChapter
        H.ProtoID_DrechargePackage()
        H.ProtoID_RepeatPackageList()
        H.ProtoID_ActivityRolePiggyBankPack()
    end
end
