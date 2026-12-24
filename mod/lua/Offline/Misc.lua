-- Smaller features: hero lock and reset, names, gold exchange, hero bonds, hero book, collection.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg

    local function fail(name, msg) send(name, 0, { msg = msg or "tidak bisa" }) end

    local function state()
        local S = api.save()
        if not S.misc then S.misc = { exchange = {}, best = {}, fetter = {}, book = {}, treasure = {} } end
        return S.misc
    end

    local function each(name, fn)
        local data = ConfigMgr.Get(ConfigData[name])
        for i = 1, data:GetCount() do fn(data:GetByIndex(i)) end
    end

    ---------------------------------------------------------------- heroes
    function H.ProtoID_HeroLock(p)
        local h = api.save().heroes[tonumber(p.heroId)]
        if not h then return fail("ProtoID_HeroLock") end
        h.lock = (h.lock or 0) == 1 and 0 or 1
        api.markDirty()
        ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = { api.heroRecord(h) } })
        ok("ProtoID_HeroLock", { lockState = h.lock })
    end

    local function asRewards(entities)
        local out = {}
        for _, r in pairs(entities or {}) do out[#out + 1] = { a = r:BaseId(), b = r:Num() } end
        return out
    end

    local NO_GEAR = { "changeRuneList", "unfixEquipList", "changeToyList" }   -- api.undress sends the gear itself
    local function resetReply(h, rewards)
        local reply = { roleHero = api.heroRecord(h), rewardList = rewards }
        for _, name in ipairs(NO_GEAR) do reply[name] = {} end
        return reply
    end

    -- back to level 1: the level material and the gear come back
    function H.ProtoID_HeroRebirth(p)
        local h = api.save().heroes[tonumber(p.heroId)]
        if not h then return fail("ProtoID_HeroRebirth") end
        local rewards = asRewards(HeroModel.GetCostToLevel(h.lv - 1))
        api.undress(h.id)
        h.lv = 1
        api.markDirty()
        api.grant(rewards)
        ok("ProtoID_HeroRebirth", resetReply(h, rewards))
    end

    -- back to the star the hero was drawn with: also gives back what went into the stars
    function H.ProtoID_HeroRollBack(p)
        local h = api.save().heroes[tonumber(p.roleHeroId)]
        local base = h and cfg("BaseHero", h.baseId)
        if not base or h.star <= base.star then return fail("ProtoID_HeroRollBack") end
        local rewards = asRewards(HeroModel.GetCostToLevel(h.lv - 1))
        for id, n in tostring(h.upStarExpend or ""):gmatch("(%d+),(%d+)") do
            local itemId, count = tonumber(id), tonumber(n)
            if itemId and count and count > 0 and cfg("BaseItem", itemId) then
                rewards[#rewards + 1] = { a = itemId, b = count }
            end
        end
        api.undress(h.id)
        h.lv, h.star, h.upStarExpend = 1, base.star, nil
        api.markDirty()
        api.grant(rewards)
        ok("ProtoID_HeroRollBack", resetReply(h, rewards))
    end

    function H.ProtoID_HeroComboList() ok("ProtoID_HeroComboList", { heroComboList = {} }) end
    function H.ProtoID_AutoHeroBreak() ok("ProtoID_AutoHeroBreak", {}) end

    ---------------------------------------------------------------- commander
    local FIRST = { "Iron", "Silent", "Crimson", "Lucky", "Frost", "Shadow", "Brave", "Storm", "Rusty", "Golden" }
    local LAST = { "Wolf", "Ranger", "Falcon", "Hunter", "Captain", "Tiger", "Raven", "Titan", "Fox", "Scout" }
    function H.ProtoID_RandomName()
        ok("ProtoID_RandomName", { name = FIRST[math.random(#FIRST)] .. LAST[math.random(#LAST)] .. math.random(10, 99) })
    end

    function H.ProtoID_ChangeName(p)
        local name = tostring(p.name or "")
        if name == "" then return fail("ProtoID_ChangeName") end
        api.save().roleName = name
        api.markDirty()
        api.event("rename")
        local re = DataMgr.Get(RoleData):RoleEntity()
        if re and re.raw then re.raw.name = name end
        ok("ProtoID_ChangeName", {})
    end

    ---------------------------------------------------------------- gold exchange
    local function exchangeRecord()
        local e = state().exchange
        local today = os.date("%Y%m%d")
        if (e.day or "") < today then        -- a clock set back starts no new day
            e.day, e.used = today, { 0, 0, 0 }
            api.markDirty()
        end
        return { id = api.ROLE_ID, exchange1Num = e.used[1], exchange2Num = e.used[2], exchange3Num = e.used[3] }
    end

    function H.ProtoID_MoneyExchangeInfo() ok("ProtoID_MoneyExchangeInfo", { roleMoneyExchange = exchangeRecord() }) end

    function H.ProtoID_MoneyExchange(p)
        local kind = tonumber(p.exchangeType)
        exchangeRecord()
        local row, used = cfg("BaseMoneyExchange", api.save().roleLevel), state().exchange.used
        if not row or not used[kind] or used[kind] >= row["frequency" .. kind] then
            return fail("ProtoID_MoneyExchange", "sudah habis hari ini")
        end
        used[kind] = used[kind] + 1
        api.markDirty()
        api.event("exchange")
        ok("ProtoID_MoneyExchange", { roleMoneyExchange = exchangeRecord(), money = math.floor(row["money" .. kind] * (1 + api.buffValue(6))), isHit = false })
    end

    ---------------------------------------------------------------- hero bonds
    -- every bond is complete: the points of its last step and its skill at the last level, whether or not its heroes
    -- are owned. The stars shown on a bond are still the best each owned hero has reached.
    local function noteStars()
        local best, grown = state().best, false
        for _, h in pairs(api.save().heroes) do
            if h.star > (best[h.baseId] or -1) then best[h.baseId], grown = h.star, true end
        end
        if grown then api.markDirty() end
        return grown
    end

    -- the last level of a bond's skill, and the points that hold every step of the bond
    local function bondTop(row)
        local points, level = 0, 0
        for text in tostring(row.integral):gmatch("%d+") do points = math.max(points, tonumber(text)) end
        while true do
            local skill = cfg("BaseFetterSkill", row.id * 100 + level + 1)
            if not skill then return points, level end
            level, points = level + 1, math.max(points, skill.unlockIntegral)
        end
    end

    local function fetterRecord(row)
        local own, info = state().fetter[row.id] or {}, {}
        for text in tostring(row.heroId):gmatch("%d+") do
            local star = state().best[tonumber(text)]
            if star then info[#info + 1] = text .. ":" .. star end
        end
        local points, level = bondTop(row)
        return { id = row.id, roleId = api.ROLE_ID, heroInfo = table.concat(info, ","), integer = points,
            skillLv = level, unlockGift = own.gift or 0 }
    end

    local function fetterList()
        local list = {}
        noteStars()
        each("BaseFetter", function(row) list[#list + 1] = fetterRecord(row) end)
        return list
    end

    function H.ProtoID_RoleFetterInfo() ok("ProtoID_RoleFetterInfo", { fetterList = fetterList() }) end

    local function ownFetter(id)
        state().fetter[id] = state().fetter[id] or {}
        return state().fetter[id]
    end

    function H.ProtoID_GetFetterUnlockGift(p)
        local row = cfg("BaseFetter", tonumber(p.id))
        if not row or (ownFetter(row.id).gift or 0) > 0 then return fail("ProtoID_GetFetterUnlockGift") end
        ownFetter(row.id).gift = 1
        local rewards = api.giftRewards(row.giftid)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetFetterUnlockGift", { rewardList = rewards, roleFetter = fetterRecord(row) })
    end

    function H.ProtoID_UpFetterSkillLv() fail("ProtoID_UpFetterSkillLv", "sudah maksimal") end

    api.onRequest[#api.onRequest + 1] = function(name)
        if name ~= "ProtoID_RoleFetterInfo" and noteStars() then
            H.ProtoID_RoleFetterInfo()
            api.refreshHeroes()
        end
    end

    ---------------------------------------------------------------- hero book
    function H.ProtoID_HadHeroBookGift()
        local list = {}
        for key in pairs(state().book) do
            local kind, id = key:match("(%d+)_(%d+)")
            list[#list + 1] = { type = tonumber(kind), baseId = tonumber(id) }
        end
        ok("ProtoID_HadHeroBookGift", { list = list })
    end

    function H.ProtoID_GetHeroRollbackGift(p)
        local kind, id = api.whole(p.type), api.whole(p.baseId)
        -- the hero book is the only one with a gift button
        if kind ~= ATLAS_TYPE.Hero or not id or not cfg("BaseHero", id) then return fail("ProtoID_GetHeroRollbackGift") end
        local key = kind .. "_" .. id
        if state().book[key] then return fail("ProtoID_GetHeroRollbackGift") end
        state().book[key] = true
        api.save().bookStar = (api.save().bookStar or 0) + 1
        api.markDirty()
        ok("ProtoID_GetHeroRollbackGift", { roleIllustratedDiamond = { type = kind, baseId = id },
            rewards = { { a = MONEY_TYPE.Diamond, b = 50 } } })
    end

    ---------------------------------------------------------------- collection
    local function treasureRecord(id) return { id = id, star = state().treasure[id] or 0, roleId = api.ROLE_ID } end

    local function treasureList()
        local list = {}
        for id in pairs(state().treasure) do list[#list + 1] = treasureRecord(id) end
        return list
    end

    function H.ProtoID_SecretTreasureList()
        ok("ProtoID_SecretTreasureList", { roleSecretTreasureList = treasureList() })
    end

    -- The game adds the collectible of an activation or upgrade reply to the list it already holds, and then counts
    -- it twice on a hero's detail screen. The list sent after the reply puts that right.
    local function tell(name, id)
        ok(name, { roleSecretTreasure = treasureRecord(id) })
        H.ProtoID_SecretTreasureList()
    end

    -- what a collectible gives beside its stats: more from armour, watches, faction boost, bonds, trophy and Titan
    -- Cores, and more from idle play
    api.buffSources[#api.buffSources + 1] = function()
        local out = {}
        for id, star in pairs(state().treasure) do
            local row = cfg("BaseSecretTreasureStar", id * 100 + star)
            for _, buffId in ipairs(row and { row.buffId1, row.buffId2 } or {}) do
                if buffId > 0 then out[#out + 1] = buffId end
            end
        end
        return out
    end

    local byItem
    local function treasureOf(itemId)
        if not byItem then
            byItem = {}
            each("BaseSecretTreasure", function(row) byItem[row.treasureItem] = { id = row.id, chip = row.universalItemId } end)
        end
        return byItem[itemId]
    end

    api.grantByType[ITEM_TYPE.SecretTreasure] = function(item, count)
        local id = treasureOf(item.id) and treasureOf(item.id).id
        if id and not state().treasure[id] then
            state().treasure[id] = 1
            count = count - 1
            H.ProtoID_SecretTreasureList()
            api.refreshBuffs()
            tell("ProtoID_ActiveSecretTreasure", id)
        end
        api.addItem(item.id, count)
        api.markDirty()
    end

    function H.ProtoID_UpgradeSecretTreasure(p)
        local id = tonumber(p.id)
        local star = state().treasure[id]
        local row = star and cfg("BaseSecretTreasureStar", id * 100 + star)
        if not row or not cfg("BaseSecretTreasureStar", id * 100 + star + 1) then
            return fail("ProtoID_UpgradeSecretTreasure", "sudah maksimal")
        end
        if not api.pay(row.upLvItemId, row.upLvItemCnt) then
            return fail("ProtoID_UpgradeSecretTreasure", "bahan kurang")
        end
        state().treasure[id] = star + 1
        api.markDirty()
        H.ProtoID_SecretTreasureList()
        api.refreshBuffs()
        tell("ProtoID_UpgradeSecretTreasure", id)
    end

    -- a collectible to its next fifth star: yellow to 5, red to 10, rainbow above
    function api.steppers.treasure(id)
        local star = id and state().treasure[id]
        if not star then return nil end
        local most = star
        while cfg("BaseSecretTreasureStar", id * 100 + most + 1) do most = most + 1 end
        local mark = api.nextMark(star, 5, most)
        return mark and { to = "Bintang " .. mark, go = function()
            state().treasure[id] = mark
            api.markDirty()
            H.ProtoID_SecretTreasureList()
            api.refreshBuffs()
            tell("ProtoID_UpgradeSecretTreasure", id)
        end }
    end

    function H.ProtoID_SecretTreasureRedDot(p)
        local id = tonumber(p.id)
        ok("ProtoID_SecretTreasureRedDot", { roleSecretTreasure = id and treasureRecord(id) or nil,
            roleSecretTreasureList = treasureList() })
    end

    -- The exchange window: general collectibles of one quality (universalItemId) become the collectible that was open
    -- (treasureItem), one for one. BaseSecretTreasure says which kind each collectible takes.
    function H.ProtoID_TransformSecretTreasure(p)
        local count, wanted, chip = api.whole(p.count), api.whole(p.treasureItem), api.whole(p.universalItemId)
        local row = wanted and treasureOf(wanted)
        if not count or not row or not chip or row.chip ~= chip or api.isCurrency(chip) then
            return fail("ProtoID_TransformSecretTreasure", "bahan tidak valid")
        end
        if not api.pay(chip, count) then
            return fail("ProtoID_TransformSecretTreasure", "bahan kurang")
        end
        api.grant({ { a = wanted, b = count } })
        ok("ProtoID_TransformSecretTreasure", {})
    end

    local fetterRows
    local function getFetterRows()
        if not fetterRows then
            fetterRows = {}
            each("BaseFetter", function(row) if row then fetterRows[#fetterRows + 1] = row end end)
        end
        return fetterRows
    end

    api.accountSources[#api.accountSources + 1] = function(total)
        local sum = {}                  -- the game boosts the bonds together and rounds once
        for _, row in ipairs(getFetterRows()) do
            local points, best = bondTop(row), nil
            local needs, attrs = api.split(row.integral), api.split(row.attrId)
            for i, need in ipairs(needs) do if points >= need then best = attrs[i] end end
            api.addAttr(sum, best)
        end
        for key, value in pairs(sum) do
            if value > 0 then value = RoleBuffModel.Get_AttrUpPercent(RoleBuffModel.BuffType.FetterAttrUpPercent, key, value) end
            total[key] = (total[key] or 0) + value
        end
    end

    local bondOf
    local function bondSkill(baseId)
        if not bondOf then
            bondOf = {}
            for _, row in ipairs(getFetterRows()) do
                for text in tostring(row.heroId):gmatch("%d+") do bondOf[tonumber(text)] = bondOf[tonumber(text)] or row.id end
            end
        end
        local top = 0
        if bondOf[baseId] then top = select(2, bondTop(cfg("BaseFetter", bondOf[baseId]))) end
        local row = top > 0 and cfg("BaseFetterSkill", bondOf[baseId] * 100 + top)
        -- only the highest level works in a fight, but each level counts as strength
        local power = 0
        for lv = 1, row and top or 0 do
            local step = cfg("BaseFetterSkill", bondOf[baseId] * 100 + lv)
            local skill = step and cfg("BaseSkills", step.skillId)
            power = power + (skill and skill.power or 0)
        end
        return row and cfg("BaseSkills", row.skillId) or nil, power
    end

    -- skills that treasures give to every hero of a camp
    local function treasureSkills(camp)
        local out = {}
        for id, star in pairs(state().treasure) do
            local row = cfg("BaseSecretTreasureStar", id * 100 + star)
            local buff = row and cfg("BaseBuff", row.buffId1)
            for part in tostring(buff and buff.itemList or ""):gmatch("%d+") do
                local p = cfg("BaseBuffPart", tonumber(part))
                local skill = p and p.type == BUFFPART_TYPE.skill and (p.camp == camp or p.camp == 0)
                    and cfg("BaseSkills", p.param1)
                if skill then out[#out + 1] = skill end
            end
        end
        return out
    end

    api.skillSources[#api.skillSources + 1] = function(h)
        local bond, out = bondSkill(h.baseId), {}
        for _, skill in ipairs(treasureSkills(cfg("BaseHero", h.baseId).camp)) do out[#out + 1] = skill.id end
        if bond then out[#out + 1] = bond.id end
        return out
    end

    api.statSources[#api.statSources + 1] = function(h, total)
        local base, bond, power = cfg("BaseHero", h.baseId), bondSkill(h.baseId)
        if bond then total.powerInit = (total.powerInit or 0) + power end
        for id, star in pairs(state().treasure) do
            local row = cfg("BaseSecretTreasureStar", id * 100 + star)
            if row then
                api.addAttr(total, row.attr)
                for _, camp in ipairs(api.split(row.camp)) do
                    if camp == base.camp then api.addAttr(total, row.campAttr) end
                end
            end
        end
        for _, skill in ipairs(treasureSkills(base.camp)) do
            total.powerInit = (total.powerInit or 0) + skill.power
            total.powerPercentEnd = (total.powerPercentEnd or 0) + skill.powerPercent / 10000
        end
    end

    ---------------------------------------------------------------- answers that are simply empty
    function H.ProtoID_GetRoleTimesLimit() ok("ProtoID_GetRoleTimesLimit",
        { roleTimesLimit = { heroRollBackTimes = 0, heroHighRollBackTimes = 0, wakeRollBackCount = 0, drawRedPacketTimes = 999 } }) end
end
