-- Every shop: goods picked from the shop tables, restocked daily, refresh is free.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local OPEN_DAY = 30
    local byType

    local function rowsFor(shopType)
        if api.eventShops and api.eventShops[shopType] then return api.eventShops[shopType] end
        if not byType then
            byType = {}
            local t = ConfigMgr.Get(ConfigData.BaseShop)
            for i = 1, t:GetCount() do
                local row = t:GetByIndex(i)
                if row then
                    byType[row.shopType] = byType[row.shopType] or {}
                    table.insert(byType[row.shopType], row)
                end
            end
        end
        return byType[shopType] or {}
    end

    local function within(range, value)
        local low, high = tostring(range or ""):match("^(-?%d+)#(-?%d+)")
        if not low then return true end
        return value >= tonumber(low) and value <= tonumber(high)
    end

    local function available(row)
        local level = api.save().roleLevel
        return (row.lvneed or 0) <= level and within(row.lvRange, level) and within(row.openDay, OPEN_DAY)
            and cfg("BaseItem", row.itemID) ~= nil
    end

    local function stock(shopType)
        local slots, order = {}, {}
        for _, row in ipairs(rowsFor(shopType)) do
            if available(row) then
                if not slots[row.sort] then
                    slots[row.sort] = {}
                    order[#order + 1] = row.sort
                end
                table.insert(slots[row.sort], row)
            end
        end
        table.sort(order)
        local list = {}
        for _, sort in ipairs(order) do
            local choices, total = slots[sort], 0
            for _, row in ipairs(choices) do total = total + math.max(row.weight or 0, 1) end
            local roll = math.random(total)
            for _, row in ipairs(choices) do
                roll = roll - math.max(row.weight or 0, 1)
                if roll <= 0 then
                    local left = row.restricCount or -1
                    if (row.restricType or 0) == 0 or left <= 0 then left = -1 end
                    list[#list + 1] = { shopId = row.id, leftCnt = left, cumulateNum = 0 }
                    break
                end
            end
        end
        return list
    end

    local function shop(shopType)
        if api.eventShops and api.eventShops[shopType] then return { items = stock(shopType), refreshTimes = 0 } end   -- always full
        local S = api.save()
        S.shop = S.shop or {}
        local s, today = S.shop[shopType], os.date("%Y%m%d")
        if not s or (s.day or "") < today then        -- a clock set back brings no new goods
            s = { day = today, items = stock(shopType), refreshTimes = 0 }
            S.shop[shopType] = s
            api.markDirty()
        end
        return s
    end

    local function shopInfo(shopType)
        local s, now = shop(shopType), os.time()
        local t = os.date("*t", now)
        local midnight = now + 86400 - (t.hour * 3600 + t.min * 60 + t.sec)
        local items = api.copy(s.items)
        for i, item in ipairs(items) do item.sort = i end      -- the shop between expedition fights looks goods up by place
        return { id = shopType, shopType = shopType, roleId = api.ROLE_ID, shopItemList = items,
            refreshTimes = s.refreshTimes, freeRefreshTimes = 5, freeRefreshMax = 5, addFreeTime = 0,
            lastAutoRefreshDate = now, forceRefreshDat = now, nextRefreshTime = midnight }
    end

    -- the shops the player can walk into
    local function shopTypes()
        if api.openEventShops then
            local good, why = pcall(api.openEventShops)
            if not good then api.olog("event shop failed: " .. tostring(why)) end
        end
        local list, seen, data = {}, {}, DataMgr.Get(ShopData)
        -- the Pinnacle Arena pays its own coins, and the game sells for them in the shop it files under the
        -- cross-server arena
        data.shopTabOpenMap[SHOP_TYPE.CrossServer] = RoleSystemOpenModel.BaseSystemType.PinnacleArena
        local function put(shopType)
            local system = data.shopTabOpenMap[shopType]
            local id = system and RoleSystemOpenModel.GetBaseSystemOpenIdByType(system)
            if seen[shopType] or (id and api.locked[id]) or #rowsFor(shopType) == 0 then return end
            seen[shopType] = true
            list[#list + 1] = shopType
        end
        for _, style in ipairs({ SHOP_STYLE.City, SHOP_STYLE.Special, SHOP_STYLE.Friend }) do
            for _, shopType in ipairs(data:GetShopMenuListByStyle(style)) do put(shopType) end
        end
        put(SHOP_TYPE.MonthCarShop)
        return list
    end

    -- Sent at login. The shop window puts shops it has no goods for at the end of its tabs, and then opens the wrong one.
    function api.allShops()
        local list = shopTypes()
        for i, shopType in ipairs(list) do list[i] = shopInfo(shopType) end
        return list
    end

    -- Everything the shops always have for an endless currency; goods that share their place with others come and go.
    local sold, soldAt
    local function goods()
        if sold and soldAt == api.save().roleLevel then return sold end
        sold, soldAt = {}, api.save().roleLevel
        for _, shopType in ipairs(shopTypes()) do
            local places = {}
            for _, row in ipairs(rowsFor(shopType)) do
                if available(row) then places[row.sort] = places[row.sort] == nil and row end
            end
            for _, row in pairs(places) do
                if row and api.isCurrency(row.cointype) then sold[row.itemID] = true end
            end
        end
        return sold
    end
    -- item ids: true when the shops have every one of them, so an offer with these contents adds nothing
    function api.inShops(ids)
        for _, id in ipairs(ids) do
            if not api.isCurrency(id) and not goods()[id] then return false end
        end
        return true
    end
    function api.giftInShops(gift)
        local ids = {}
        for i, r in ipairs(api.giftRewards(gift)) do ids[i] = r.a end
        return api.inShops(ids)
    end

    function H.ProtoID_PushShopInfo(p)
        local shopType = tonumber(p.shopType)
        if shopType and shopType > 0 then
            ok("ProtoID_PushShopInfo", { shopInfo = shopInfo(shopType) })
        end
    end

    function H.ProtoID_RefreshShop(p)
        local shopType = tonumber(p.shopType)
        if not shopType or shopType <= 0 then
            send("ProtoID_RefreshShop", 0, { msg = "toko tidak ada" })
            return
        end
        local s = shop(shopType)
        s.items, s.refreshTimes = stock(shopType), s.refreshTimes + 1
        api.markDirty()
        ok("ProtoID_RefreshShop", { shopInfo = shopInfo(shopType) })
    end

    -- lists arrive as tables or as "5#6" texts; what is no number stays as it is and is refused later
    local function asList(value)
        if type(value) == "table" then return value end
        local list = {}
        for part in tostring(value or ""):gmatch("[^#,;|%s]+") do list[#list + 1] = part end
        return list
    end

    -- All or nothing: the whole order is checked before any stock, cost or reward changes.
    function H.ProtoID_ShopBuy(p)
        local ids, numbers = asList(p.shopIdList), asList(p.numberList)
        local function no(text) return send("ProtoID_ShopBuy", 0, { msg = text }) end
        -- a cell of the Titan Core is a row of a shop without goods: what it sells is the cell
        local cell = #ids == 1 and api.whole(ids[1]) and cfg("BaseShop", api.whole(ids[1]))
        if cell and (cell.shopType == SHOP_TYPE.CarrierNuclearBoard or cell.shopType == SHOP_TYPE.CarrierNuclearBag) then
            local problem = api.buyCoreCell(cell.shopType == SHOP_TYPE.CarrierNuclearBag, cell.cointype, cell.coinNum)
            if problem then return no(problem) end
            return ok("ProtoID_ShopBuy", { rewardList = {}, shopInfo = shopInfo(cell.shopType) })
        end
        local shelves, order, taken = {}, {}, {}
        local newHeroes, coins, costs = 0, {}, {}

        local function onShelf(row)
            shelves[row.shopType] = shelves[row.shopType] or shop(row.shopType).items
            for _, item in ipairs(shelves[row.shopType]) do if item.shopId == row.id then return item end end
        end

        for i, shopId in ipairs(ids) do
            local id, n = api.whole(shopId), 1
            if numbers[i] ~= nil then n = api.whole(numbers[i]) end
            local row = id and cfg("BaseShop", id)
            local base = row and cfg("BaseItem", row.itemID)
            local item = base and onShelf(row)
            if not n or not item then return no("barang tidak valid") end
            taken[item] = (taken[item] or 0) + n
            if item.leftCnt >= 0 and taken[item] > item.leftCnt then return no("stok habis") end
            if base.type == ITEM_TYPE.Hero then newHeroes = newHeroes + n * row.itemNum end
            local coin, cost = row.cointype, (row.coinNum or 0) * n
            if cost > 0 and not api.isCurrency(coin) then
                if not costs[coin] then coins[#coins + 1] = coin end
                costs[coin] = (costs[coin] or 0) + cost
            end
            order[#order + 1] = { row = row, item = item, n = n }
        end
        if #order == 0 then return no("barang tidak valid") end
        if newHeroes > 0 then                                    -- heroes above the limit would be lost
            for _ in pairs(api.save().heroes) do newHeroes = newHeroes + 1 end
            if newHeroes > HeroModel.MaxHaveNum() then return no("tempat hero penuh") end
        end
        local amounts = {}
        for i, coin in ipairs(coins) do amounts[i] = string.format("%.0f", costs[coin]) end
        if #coins > 0 and not api.pay(table.concat(coins, "#"), table.concat(amounts, "#")) then return no("bahan kurang") end

        local rewards, touched, shopType = {}, {}, nil
        for i, o in ipairs(order) do
            if o.item.leftCnt >= 0 then o.item.leftCnt = o.item.leftCnt - o.n end
            rewards[i] = { a = o.row.itemID, b = o.row.itemNum * o.n }
            shopType = o.row.shopType
            touched[shopType] = true
        end
        api.markDirty()
        api.grant(rewards)
        api.event("shopBuy")
        for st in pairs(touched) do
            ok("ProtoID_PushShopInfo", { shopInfo = shopInfo(st) })
        end
        ok("ProtoID_ShopBuy", { rewardList = rewards, shopInfo = shopInfo(shopType) })
    end
end
