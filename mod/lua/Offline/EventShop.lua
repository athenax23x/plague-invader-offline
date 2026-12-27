-- Extra tabs in the city shop: what the game only sold during events or for real money, now for diamonds.
-- The goods are items that already exist in the game's own tables; nothing here is saved.
return function(api)
    local cfg = api.cfg
    local DIAMOND, STOCK = 1, 99          -- 99 per purchase, never sold out
    local PRICE = { [2] = 50, [4] = 100, [6] = 300, [8] = 1000, [10] = 3000, [12] = 6000, [14] = 10000 }
    local HERO_PORTRAIT = 11000000        -- portraits from here on come with the hero

    -- first avatar, frame and title of every kind; more copies raise its level
    local function looks()
        local list, skins = {}, ConfigMgr.Get(ConfigData.BaseSkin)
        for i = 1, skins:GetCount() do
            local row = skins:GetByIndex(i)
            if row and row.skinLv <= 1 and row.upLvItemId < HERO_PORTRAIT then list[#list + 1] = row.upLvItemId end
        end
        table.sort(list)
        return list
    end

    -- { first, last } stands for every number in between
    local TABS = {
        -- Godzilla, Rampaging Ape and Immortal Flower first; more copies raise their stars
        { type = 409, name = "Behemoths", goods = {
            { 500001, 500003 }, { 510001, 510003 }, 54101, 329, 330, 37186, 37187, 520001 } },
        -- daily boxes and what came with top-ups
        { type = 408, name = "Premium Packs", goods = {
            40002, 40003, { 40101, 40104 }, { 40106, 40112 }, { 40114, 40118 },
            50002, 50003, 50004, 50007, 50008, 50143, 52324, 35001, 205, 206, 220,
            { 37150, 37158 },
            { 1108200, 1408200, 100000 }, { 1110100, 1410100, 100000 },
            40119, { 38001, 38005 }, 53063, 53066, 53067 } },
        { type = 401, name = "Event Heroes", goods = {
            { 160001, 160004 }, 50315, 50014, 50011, 50012, 50013, 50021, 50022, 50023,
            { 260001, 260004 }, 50316, { 55042, 55047 }, 55022, 55023,
            207, 208, 209, { 263, 268 }, 291,
            120019, 130019, 140006, 150006, 220019, 230019, 240006, 250006,
            { 310010, 310019 }, { 320010, 320019 }, { 330010, 330019 }, { 340001, 340006 }, { 350001, 350006 }, { 360001, 360004 } } },
        { type = 402, name = "Collectibles", goods = {
            { 2012050, 2012080, 10 }, { 2012010, 2012040, 10 }, { 2010010, 2010040, 10 }, { 2008010, 2008040, 10 },
            { 2006010, 2006040, 10 }, { 2004010, 2004040, 10 }, 2012090, 45509, { 251, 255 }, 52307, { 52301, 52304 }, { 37111, 37115 } } },
        { type = 403, name = "Event Toys", goods = {
            { 3111140, 3111190, 10 }, { 3112140, 3112190, 10 }, { 3113140, 3113190, 10 }, { 3114010, 3114060, 10 },
            { 3115010, 3115060, 10 }, { 3116010, 3116040, 10 }, { 3010060, 3010100, 10 }, { 401006, 401010 }, { 52321, 52323 }, 37131, 37132, 37134, 53037,
            { 3111100, 3111130, 10 }, { 3112100, 3112130, 10 }, { 3113100, 3113130, 10 } } },        -- these and 3116030: Mastery.lua
        { type = 404, name = "Divine Gear", goods = {
            { 1116001, 1116006 }, { 1216001, 1216006 }, { 1316001, 1316006 }, { 1416001, 1416006 },
            1516000, 1508000, 1506000, 1504000, 1502000, { 306, 310 }, { 246, 250 }, 61, { 51, 55 },
            { 52151, 52155 }, { 35114, 35116 }, { 35111, 35113 }, 37018, 37017 } },
        -- the parts that unlock vehicles; awaken stones; core for taking a hero back; cube for taking an awakening back
        { type = 405, name = "Special Items", goods = {
            716, 747, 762, 768, 820, 821, 334, 317, 328, 316, { 221, 223 }, 25, 53025, 53034, 53035, 53023, 53024, 37143, 37144, 37145 } },
        { type = 406, name = "Event Packs", goods = {
            37161, 37171, 735, 736, 737, 37136, 54031, 54032, { 54021, 54023 }, 54035, 54036, 53038, 52166, 52167, 52168,
            { 52169, 52172 }, 40001, 40105, 40113, 53011, 53012, { 53006, 53010 }, 53020, 53021, 53022, 57025, 37107, 37106 } },
        { type = 407, name = "Avatars", goods = looks },
        -- a whole class takes 111,760 badges, 180 books and 90 books I, so they come in bundles
        { type = 410, name = "Guild Tech", bundle = 10, bundles = { [82] = 10000 }, goods = { 82, { 241, 245 }, { 281, 285 } } },
    }

    -- Bought here only, so "how to get" leads to the tab.
    local SOURCE = 9000                   -- + tab: row of BaseItemSource
    local LED_HERE = { [82] = 410, [241] = 410, [242] = 410, [243] = 410, [244] = 410, [245] = 410,
        [281] = 410, [282] = 410, [283] = 410, [284] = 410, [285] = 410 }

    local shops, order = {}, {}
    api.eventShops = shops

    -- a row that looks like one of the table, without being counted by the game's own loops over the table
    local function add(tableName, id, values)
        local t = ConfigMgr.Get(ConfigData[tableName])
        local row = {}
        for column in pairs(t._baseData.tab2Index) do
            local kind = t._baseData.typeTab[column]
            row[column] = kind == "string" and "0" or kind == "i18n" and "" or 0
        end
        row.id = id
        for column, value in pairs(values) do row[column] = value end
        t._errorIdMap[id] = nil
        t._cacheByIdMap[id] = row
        return row
    end
    api.addRow = add

    local function fill(tab, place)
        local ids, rows = {}, {}
        for _, goods in ipairs(type(tab.goods) == "function" and tab.goods() or tab.goods) do
            if type(goods) == "table" then
                for id = goods[1], goods[2], goods[3] or 1 do ids[#ids + 1] = id end
            else
                ids[#ids + 1] = goods
            end
        end
        for _, id in ipairs(ids) do
            local item = cfg("BaseItem", id)
            if item and item.name ~= "" then      -- some were never finished and have no name
                local n = #rows + 1
                rows[n] = add("BaseShop", tab.type * 1000 + n, { shopType = tab.type, sort = n, itemID = id,
                    itemNum = tab.bundles and tab.bundles[id] or tab.bundle or 1,
                    cointype = DIAMOND, coinNum = PRICE[item.qualityLv] or 1000, weight = 1, restricType = 1, restricCount = STOCK })
            end
        end
        -- behind the black market, which is 20
        add("BaseShopRefresh", tab.type * 100, { shopType = tab.type, shopName = tab.name, rank = 20 + place / 100,
            showCoinId = tostring(DIAMOND), refreshItemId = DIAMOND, diamondRefreshUpper = -1 })
        shops[tab.type] = rows
    end

    -- at every login: a change of language loads the tables again
    function api.openEventShops()
        if api.signatureToys then api.signatureToys() end
        local systems = DataMgr.Get(ShopData).shopTabOpenMap
        for id, tab in pairs(LED_HERE) do
            add("BaseItemSource", SOURCE + tab, { systemId = 1700, name = "Shop", jump = "All#WndShopMain#" .. tab })
            rawset(cfg("BaseItem", id), "source", tostring(SOURCE + tab))        -- a row refuses to be written the usual way
            ItemResourceModel.resourceMap[id] = nil
        end
        for place, tab in ipairs(TABS) do
            fill(tab, place)
            systems[tab.type] = RoleSystemOpenModel.BaseSystemType.NormalShop
        end
        -- vehicle parts: sold for real money and only with a subscription
        local parts = ConfigMgr.Get(ConfigData.BaseCarrierParts)
        local column = parts._baseData.tab2Index
        for i = 1, parts:GetCount() do
            local row = parts._srcTab[i]
            if row and tostring(row[column.payType]):find("1") then
                row[column.payType], row[column.payId] = "0", "0"
                row[column.costId], row[column.costNum] = tostring(MONEY_TYPE.CarrierSkin), "200"
            end
        end
    end
    WelfareData.Chk_RolePrivilege_CarrierSkin_Activity = function() return true end

    for _, tab in ipairs(TABS) do order[#order + 1] = tab.type end
    local menu = ShopData.GetShopMenuListByStyle
    function ShopData:GetShopMenuListByStyle(style)
        local list = menu(self, style)
        if list and (style or SHOP_STYLE.City) == SHOP_STYLE.City then
            for _, shopType in ipairs(order) do list[#list + 1] = shopType end
        end
        return list
    end
end
