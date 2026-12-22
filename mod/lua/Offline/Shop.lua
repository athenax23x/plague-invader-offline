-- Every shop: goods picked from the shop tables, restocked daily, refresh is free.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local unreleased = require("Offline/Unreleased")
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
            and cfg("BaseItem", row.itemID) ~= nil and unreleased.item(row.itemID) == row.itemID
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
        if not s or s.day ~= today then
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

    -- Sent at login. The shop window puts shops it has no goods for at the end of its tabs, and then opens the wrong one.
    function api.allShops()
        if api.openEventShops then
            local good, why = pcall(api.openEventShops)
            if not good then api.olog("event shop failed: " .. tostring(why)) end
        end
        local list, seen, data = {}, {}, DataMgr.Get(ShopData)
        local function put(shopType)
            local system = data.shopTabOpenMap[shopType]
            local id = system and RoleSystemOpenModel.GetBaseSystemOpenIdByType(system)
            if seen[shopType] or (id and api.locked[id]) or #rowsFor(shopType) == 0 then return end
            seen[shopType] = true
            list[#list + 1] = shopInfo(shopType)
        end
        for _, style in ipairs({ SHOP_STYLE.City, SHOP_STYLE.Special, SHOP_STYLE.Friend }) do
            for _, shopType in ipairs(data:GetShopMenuListByStyle(style)) do put(shopType) end
        end
        put(SHOP_TYPE.MonthCarShop)
        return list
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

    function H.ProtoID_ShopBuy(p)
        local ids, numbers = p.shopIdList or {}, p.numberList or {}
        if type(ids) ~= "table" then ids = api.split(ids) end
        if type(numbers) ~= "table" then numbers = api.split(numbers) end
        local S, rewards, touched, shopType = api.save(), {}, {}, nil
        for i, shopId in ipairs(ids) do
            local row = cfg("BaseShop", tonumber(shopId))
            local n = math.max(math.floor(tonumber(numbers[i]) or 1), 1)
            if row and cfg("BaseItem", row.itemID).type == ITEM_TYPE.Hero then      -- heroes above the limit would be lost
                local heroes = 0
                for _ in pairs(S.heroes) do heroes = heroes + 1 end
                if heroes + n * row.itemNum > HeroModel.MaxHaveNum() then
                    send("ProtoID_ShopBuy", 0, { msg = "tempat hero penuh" })
                    return
                end
            end
            if row then
                for _, item in ipairs(shop(row.shopType).items) do
                    if item.shopId == row.id then
                        if item.leftCnt >= 0 then n = math.min(n, item.leftCnt) end
                        local cost = (row.coinNum or 0) * n
                        local paid = api.isCurrency(row.cointype) or cost == 0
                        if not paid and (S.items[row.cointype] or 0) >= cost then
                            api.addItem(row.cointype, -cost)
                            paid = true
                        end
                        if paid and n > 0 then
                            if item.leftCnt >= 0 then item.leftCnt = item.leftCnt - n end
                            rewards[#rewards + 1] = { a = row.itemID, b = row.itemNum * n }
                            shopType = row.shopType
                            touched[row.shopType] = true
                        end
                        break
                    end
                end
            end
        end
        if #rewards == 0 then
            send("ProtoID_ShopBuy", 0, { msg = "stok habis atau bahan kurang" })
            return
        end
        api.grant(rewards)
        api.event("shopBuy")
        for st in pairs(touched) do
            ok("ProtoID_PushShopInfo", { shopInfo = shopInfo(st) })
        end
        ok("ProtoID_ShopBuy", { rewardList = rewards, shopInfo = shopInfo(shopType) })
    end
end
