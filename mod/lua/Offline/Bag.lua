-- Items with a "use" button: random and choice boxes, shards, AFK tickets and boxes that pay once a day.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local ID = 10000000                              -- bag id = ID + item id
    local RANDOM, CHOICE, AFK, SHARD, GEAR, DAILY, BUFF, MODULE = 1, 2, 4, 5, 6, 7, 10, 12
    local CORE_MODULE = 40                           -- item type: a box of Titan Cores that opens several times
    -- what is inside a module, which only the server knew: any core of the first level, or one kind
    local ANY_CORE = 9001
    local MODULE_CORE = { [40201] = 61001, [40301] = 62001, [40401] = 63001, [40501] = 64001 }
    local TOO_MANY = 3000                            -- more boxes than this are rolled once and multiplied

    local function merge(list)
        local merged, at = {}, {}
        for _, r in ipairs(list) do
            if at[r.a] then at[r.a].b = at[r.a].b + r.b
            else
                at[r.a] = { a = r.a, b = r.b }
                merged[#merged + 1] = at[r.a]
            end
        end
        return merged
    end

    local function open(giftId, count)
        local rolls, list = math.min(count, TOO_MANY), {}
        for _ = 1, rolls do
            for _, r in ipairs(api.giftRewards(giftId)) do list[#list + 1] = r end
        end
        list = merge(list)
        if count > rolls then for _, r in ipairs(list) do r.b = math.floor(r.b * count / rolls) end end
        return list
    end

    -- the entry of a choice box the player picked
    local function chosen(giftId, itemId)
        local seen = {}
        while giftId > 0 and not seen[giftId] do
            seen[giftId] = true
            local g = cfg("BaseGift", giftId)
            if not g then return end
            for i = 1, 5 do
                if itemId and tonumber(g["item" .. i]) == itemId then return math.max(tonumber(g["minNum" .. i]) or 1, 1) end
            end
            giftId = tonumber(g.exId) or 0
        end
    end

    -- What `count` choice boxes give, nil when the choice makes no sense. Each box pays one entry. The window sends one pick
    -- with the number 1 and means all the boxes; otherwise the numbers say how many boxes go to each pick.
    local function choices(giftId, count, picks, numbers)
        if type(picks) ~= "table" or type(numbers or {}) ~= "table" then return end
        local list, boxes = {}, 0
        for i, id in ipairs(picks) do
            local itemId, n = api.whole(id), 1
            if numbers and numbers[i] ~= nil then n = api.whole(numbers[i]) end
            local each = itemId and chosen(giftId, itemId)
            if not each or not n then return end
            boxes = boxes + n
            list[i] = { a = itemId, b = each * n }
        end
        if #list == 1 and boxes == 1 then
            list[1].b = list[1].b * count
        elseif boxes ~= count then
            return
        end
        return merge(list)
    end

    -- what one hour of AFK gives of an item; before it is unlocked, what the first stage with it gives
    local function perHour(itemId)
        for _, r in ipairs(api.afkRewards(3600)) do if r.a == itemId then return r.b end end
        local stages = ConfigMgr.Get(ConfigData.BaseCheckPoint)
        for i = 1, stages:GetCount() do
            local row = stages:GetByIndex(i)
            local nums = row and api.split(row.hourGiftNum) or {}
            for k, id in ipairs(row and api.split(row.hourGiftId) or {}) do
                if id == itemId and (nums[k] or 0) > 0 then return nums[k] end
            end
        end
        return 1
    end

    ---------------------------------------------------------------- boxes that open more than once: once a day, or modules
    local function boxes()
        local S = api.save()
        S.boxes = S.boxes or {}
        return S.boxes
    end

    local function boxRecord(itemId)
        local key, drawn = "b" .. itemId, {}
        if not boxes()[key] then
            boxes()[key] = { created = os.time(), drawn = 0 }
            api.markDirty()
        end
        local box = boxes()[key]
        for i = 1, box.drawn do drawn[i] = i end
        return { id = ID + itemId, roleItemId = ID + itemId, roleId = api.ROLE_ID, baseId = cfg("BaseItem", itemId).effectValue1,
            createTime = box.created, drawParamListStr = table.concat(drawn, ","), drawDays = box.drawn, meetParamListStr = "",
            meetDayRecharge = 0, dayRecharge = 0 }
    end

    function api.pushBoxes()
        local list = {}
        for itemId, count in pairs(api.save().items) do
            local base = count > 0 and cfg("BaseItem", itemId)
            if base and (base.type == ITEM_TYPE.Item_Use and base.effectType1 == DAILY
                or base.type == CORE_MODULE and base.effectType1 == MODULE) then list[#list + 1] = boxRecord(itemId) end
        end
        if #list > 0 then ok("ProtoID_PushRepeatGift", { type = 3, roleRepeatPropsList = list }) end
    end
    api.onEnterGame[#api.onEnterGame + 1] = api.pushBoxes

    function H.ProtoID_GetRepeatGift() ok("ProtoID_GetRepeatGift", { roleRepeatPropsList = {} }) api.pushBoxes() end

    -- one core at a time; the client takes 1610 for a full board and bag
    local function openModule(box, gifts)
        local core = MODULE_CORE[gifts[box.drawn + 1]]
        local list = core and { { a = core, b = 1 } } or api.giftRewards(ANY_CORE)
        if not api.coresFit(list) then return end
        box.drawn = box.drawn + 1
        return list
    end

    -- every day that has come since the box was opened first
    function H.ProtoID_UseRepeatGift(p)
        local itemId = (api.whole(p.id) or 0) - ID
        local base = cfg("BaseItem", itemId)
        local row = base and (api.save().items[itemId] or 0) > 0 and cfg("BaseRepeatProps", base.effectValue1)
        if not row then return send("ProtoID_UseRepeatGift", 0, { msg = "item tidak ada" }) end
        boxRecord(itemId)
        local box, gifts, list = boxes()["b" .. itemId], api.split(row.giftId), {}
        local days = api.split(row.param)
        local today = api.daysSince(box.created) + 1          -- 0 or less with the clock set back
        if base.type == CORE_MODULE then list = openModule(box, gifts) or {} end
        while base.type ~= CORE_MODULE and gifts[box.drawn + 1] and today >= (days[box.drawn + 1] or 1) do
            box.drawn = box.drawn + 1
            for _, r in ipairs(api.giftRewards(gifts[box.drawn])) do list[#list + 1] = r end
        end
        if #list == 0 then return send("ProtoID_UseRepeatGift", 1610, { msg = "besok lagi" }) end
        api.grant(list)
        if box.drawn >= #gifts then
            boxes()["b" .. itemId] = nil
            api.addItem(itemId, -1)
        end
        api.markDirty()
        api.pushBoxes()
        ok("ProtoID_UseRepeatGift", { rewardList = merge(list) })
    end

    ---------------------------------------------------------------- everything else
    function H.ProtoID_UseItemGift(p)
        local itemId, count = (api.whole(p.id) or 0) - ID, api.whole(p.count)
        local base, have = cfg("BaseItem", itemId), api.save().items[itemId] or 0
        local function no(code) return send("ProtoID_UseItemGift", code or 0, { msg = "item tidak bisa dipakai" }) end
        if not base or not count or count > have then return no() end
        local kind, value, list = base.effectType1, tonumber(base.effectValue1) or 0, nil
        if kind == SHARD then
            local need = math.max(tonumber(base.synthesisCount) or 1, 1)
            local times = math.floor(count / need)
            if times < 1 then return no(1018) end
            count, list = times * need, open(value, times)
        elseif kind == CHOICE then
            list = choices(value, count, p.chooseItemIDList, p.chooseCountList)
            if not list then return no() end
        elseif kind == AFK then
            local id = tonumber(base.effectValueStr) or 0
            list = { { a = id, b = math.max(math.floor(perHour(id) * value * count), 1) } }
        else
            list = open(value, count)
        end
        if #list == 0 then return no() end
        if not api.coresFit(list) then return no(1610) end      -- board and bag of the cores are full
        local heroes = 0                                        -- those who do not fit stay in their boxes
        for _, r in ipairs(list) do if (cfg("BaseItem", r.a) or {}).type == ITEM_TYPE.Hero then heroes = heroes + r.b end end
        if heroes > 0 then
            for _ in pairs(api.save().heroes) do heroes = heroes + 1 end
            if heroes > HeroModel.MaxHaveNum() then
                GlobalFunc.ShowTipWin(L(213042))                -- "Your Hero Bag is full ..."
                return no()
            end
        end
        api.addItem(itemId, -count)
        -- some AFK tickets pay in fragments; too few for a whole item leave the list empty and wait in the bag
        if kind == AFK then list = api.assemble(list) else api.grant(list) end
        api.event("useItem", count)
        ok("ProtoID_UseItemGift", { rewardList = list })
    end

    -- new items of this kind: gear packages open by themselves, daily boxes start counting
    api.grantByType[ITEM_TYPE.Item_Use] = function(base, count)
        if base.autoUse == 1 and base.effectType1 == GEAR then return api.grant(open(base.effectValue1, count)) end
        if base.autoUse == 1 and base.effectType1 == BUFF then return end   -- bonuses of server events
        api.addItem(base.id, count)
        if base.effectType1 == DAILY then api.pushBoxes() end
    end
    -- the core window looks for the record as soon as it sees the module
    api.grantByType[CORE_MODULE] = function(base, count)
        ok("ProtoID_PushRepeatGift", { type = 3, roleRepeatPropsList = { boxRecord(base.id) } })
        api.addItem(base.id, count)
    end
end
