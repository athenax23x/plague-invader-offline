-- Gear: runes (slots 1-4), rings (slots 5-6) and toys.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg

    local function G()
        local S = api.save()
        if not S.gear then S.gear = { seq = 1000000, rune = {}, equip = {}, toy = {} } end
        return S.gear
    end

    local KINDS = {
        rune = { table = "BaseRune", list = "roleRuneList", push = "ProtoID_PushRuneRefresh",
            first = 1, last = 4, name = "Rune" },
        equip = { table = "BaseEquip", list = "roleEquipList", push = "ProtoID_PushEquipRefresh",
            first = 5, last = 6, name = "Equip" },
    }

    local function row(kind, g) return cfg(KINDS[kind].table, g.equipId * 100 + g.quality) end

    local function newId()
        local gear = G()
        gear.seq = gear.seq + 1
        return gear.seq
    end

    ---------------------------------------------------------------- attributes
    local addAttr = api.addAttr

    local function refineRow(g, star) return cfg("BaseEquipStar", g.equipId * 100 + star + 1) end

    local function gearAttr(kind, g)
        local total = {}
        if kind == "toy" then
            local c = cfg("BaseToyStar", g.toyId * 100 + g.star)
            if c then
                addAttr(total, c.attr)
                addAttr(total, c.extraAttr)
            end
            return total
        end
        local c = row(kind, g)
        if c then addAttr(total, c.attrId) end
        local r = (g.star or 0) > 0 and refineRow(g, g.star)
        if r then addAttr(total, r.exAttr) end
        return total
    end

    local function record(kind, g)
        local a = gearAttr(kind, g)
        local hp, atk, def = a.hp or 0, a.atk or 0, a.def or 0
        local r = { id = g.id, heroId = g.heroId or 0, star = g.star or 0, count = 1,
            hp = hp, atk = atk, def = def, power = math.floor(atk * 3 + def * 2 + hp / 5) }
        if kind == "toy" then
            r.toyId = g.toyId
            return r
        end
        local c = row(kind, g)
        r.equipId, r.quality, r.type = g.equipId, g.quality, c and c.type or KINDS[kind].first
        r.starExp, r.setId, r.setStar, r.starRefineTime, r.refreshCount = g.starExp or 0, 0, 0, 0, 0
        r.refineAddHp, r.refineAddAtk, r.refineAddDef, r.refineAddPower = 0, 0, 0, 0
        r.skillListStr, r.lastSkillListStr, r.upStarItemStr = "", "", ""
        return r
    end

    local function listOf(kind, only)
        local out = {}
        if only then
            for _, id in ipairs(only) do
                local g = G()[kind][id]
                if g then out[#out + 1] = record(kind, g) end
            end
        else
            for _, g in pairs(G()[kind]) do out[#out + 1] = record(kind, g) end
        end
        return out
    end

    -- type: 1 added, 2 removed, 3 changed
    local function push(kind, kindOfChange, list)
        if #list == 0 then return end
        if kind == "toy" then
            ok("ProtoID_UpDateRoleToy", { type = kindOfChange, roleToyList = list })
        else
            ok(KINDS[kind].push, { type = kindOfChange, [KINDS[kind].list] = list })
        end
    end

    ---------------------------------------------------------------- hero stats
    api.statSources[#api.statSources + 1] = function(h, total, r)
        local function add(a) for k, v in pairs(a) do total[k] = (total[k] or 0) + v end end
        for pos = 1, 6 do r["equip" .. pos] = 0 end
        for kind in pairs(KINDS) do
            for _, g in pairs(G()[kind]) do
                if g.heroId == h.id then
                    local c = row(kind, g)
                    if c then r["equip" .. c.type] = g.id end
                    add(gearAttr(kind, g))
                end
            end
        end
        for _, g in pairs(G().toy) do
            if g.heroId == h.id then add(gearAttr("toy", g)) end
        end
    end

    ---------------------------------------------------------------- receiving
    local function give(kind, cfgId, count)
        local added = {}
        for _ = 1, math.min(count, 100) do
            local g = { id = newId(), star = 0, heroId = 0 }
            if kind == "toy" then
                g.toyId = cfgId
            else
                g.equipId, g.quality = math.floor(cfgId / 100), cfgId % 100
            end
            G()[kind][g.id] = g
            added[#added + 1] = record(kind, g)
        end
        api.markDirty()
        push(kind, 1, added)
    end
    api.grantByType[ITEM_TYPE.Rune] = function(item, count) give("rune", item.effectValue1, count) end
    api.grantByType[ITEM_TYPE.Equip] = function(item, count) give("equip", item.effectValue1, count) end
    api.grantByType[ITEM_TYPE.Toy] = function(item, count) give("toy", item.effectValue1, count) end

    ---------------------------------------------------------------- lists
    function H.ProtoID_GetAllRune() ok("ProtoID_GetAllRune", { roleRuneList = listOf("rune") }) end
    function H.ProtoID_GetAllEquip() ok("ProtoID_GetAllEquip", { roleEquipList = listOf("equip") }) end
    function H.ProtoID_GetRoleToyList() ok("ProtoID_GetRoleToyList", { roleToyList = listOf("toy") }) end

    local function fail(name, msg) send(name, 0, { msg = msg or "tidak bisa" }) end

    -- heroes are sent before the reply: the client compares old and new power when it arrives
    local function pushHeroes(heroes)
        local list = {}
        for heroId in pairs(heroes) do
            local h = api.save().heroes[heroId]
            if h then list[#list + 1] = api.heroRecord(h) end
        end
        if #list > 0 then ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = list }) end
    end

    local function changed(kind, ids, heroes)
        api.markDirty()
        pushHeroes(heroes)
        push(kind, 3, listOf(kind, ids))
    end

    ---------------------------------------------------------------- wearing
    local function wear(kind, id, heroId, ids, heroes)
        local g = G()[kind][id]
        local c = g and row(kind, g)
        if not c or not api.save().heroes[heroId] then return false end
        for _, other in pairs(G()[kind]) do
            local o = other.heroId == heroId and other ~= g and row(kind, other)
            if o and o.type == c.type then
                other.heroId = 0
                ids[#ids + 1] = other.id
            end
        end
        if g.heroId ~= 0 and g.heroId ~= heroId then heroes[g.heroId] = true end
        g.heroId = heroId
        ids[#ids + 1] = id
        heroes[heroId] = true
        return true
    end

    local function takeOff(kind, id, ids, heroes)
        local g = G()[kind][id]
        if not g or g.heroId == 0 then return end
        heroes[g.heroId] = true
        g.heroId = 0
        ids[#ids + 1] = id
    end

    local function bestFree(kind, slot, heroId)
        local best, score
        for _, g in pairs(G()[kind]) do
            local c = row(kind, g)
            if c and c.type == slot and (g.heroId == 0 or g.heroId == heroId) then
                local value = g.quality * 1000 + (g.star or 0)
                if g.heroId == heroId then value = value + 0.5 end
                if not score or value > score then best, score = g, value end
            end
        end
        return best
    end

    for kind, info in pairs(KINDS) do
        local prefix = "ProtoID_" .. info.name

        local function dress(name, p)
            local ids, heroes = {}, {}
            local heroId = tonumber(p.heroId)
            if not wear(kind, tonumber(p.id), heroId, ids, heroes) then return fail(name) end
            changed(kind, ids, heroes)
            ok(name, { heroId = heroId })
        end
        H[prefix .. "Dress"] = function(p) dress(prefix .. "Dress", p) end
        H[prefix .. "Replace"] = function(p) dress(prefix .. "Replace", p) end

        H[prefix .. "TakeOff"] = function(p)
            local ids, heroes = {}, {}
            takeOff(kind, tonumber(p.id), ids, heroes)
            changed(kind, ids, heroes)
            ok(prefix .. "TakeOff", {})
        end

        H[prefix .. "DressOneKey"] = function(p)
            local heroId = tonumber(p.heroId)
            local ids, heroes = {}, { [heroId] = true }
            for slot = info.first, info.last do
                local g = bestFree(kind, slot, heroId)
                if g and g.heroId ~= heroId then wear(kind, g.id, heroId, ids, heroes) end
            end
            changed(kind, ids, heroes)
            ok(prefix .. "DressOneKey", { heroId = heroId })
        end

        H[prefix .. "DressOneKeyNew"] = function(p)
            local heroId = tonumber(p.heroId)
            if not heroId or not api.save().heroes[heroId] then return fail(prefix .. "DressOneKeyNew") end
            local ids, heroes = {}, { [heroId] = true }
            for id in tostring(p.runeIds or p.equipIds or ""):gmatch("%d+") do wear(kind, tonumber(id), heroId, ids, heroes) end
            changed(kind, ids, heroes)
            ok(prefix .. "DressOneKeyNew", { heroId = heroId })
        end

        H[prefix .. "TakeOffOneKey"] = function(p)
            local ids, heroes = {}, {}
            local heroId = tonumber(p.heroId)
            for id, g in pairs(G()[kind]) do
                if g.heroId == heroId then takeOff(kind, id, ids, heroes) end
            end
            changed(kind, ids, heroes)
            ok(prefix .. "TakeOffOneKey", { heroId = heroId })
        end

        ------------------------------------------------------------ refine and reset
        local function refine(name, p, whole)
            local g = G()[kind][tonumber(p.id)]
            if not g then return fail(name) end
            local nextStar = (g.star or 0) + 1
            if not refineRow(g, nextStar) then return fail(name, "sudah maksimal") end
            local now = refineRow(g, g.star or 0)
            local need = now and tonumber(now.exp) or 0
            g.starExp = (g.starExp or 0) + (now and tonumber(now.singleExp) or need)
            if whole or g.starExp >= need then g.star, g.starExp = nextStar, 0 end
            local heroes = {}
            if g.heroId ~= 0 then heroes[g.heroId] = true end
            api.markDirty()
            pushHeroes(heroes)
            ok(name, { [info.name == "Rune" and "roleRune" or "roleEquip"] = record(kind, g) })
            push(kind, 3, { record(kind, g) })
        end
        H[prefix .. "Refine"] = function(p) refine(prefix .. "Refine", p, false) end
        H[prefix .. "RefineNext"] = function(p) refine(prefix .. "RefineNext", p, true) end

        H[prefix .. "Rebirth"] = function(p)
            local g = G()[kind][tonumber(p.id)]
            if not g then return fail(prefix .. "Rebirth") end
            g.star, g.starExp = 0, 0
            local heroes = {}
            if g.heroId ~= 0 then heroes[g.heroId] = true end
            changed(kind, { g.id }, heroes)
            ok(prefix .. "Rebirth", { backRuneList = {}, backEquipList = {}, backRewardList = {} })
        end
    end

    ---------------------------------------------------------------- merging
    local function sameFree(kind, like, used)
        for id, g in pairs(G()[kind]) do
            if not used[id] and g.heroId == 0 and g.equipId == like.equipId and g.quality == like.quality then
                return g
            end
        end
    end

    local function drop(kind, ids)
        local list = {}
        for _, id in ipairs(ids) do
            local g = G()[kind][id]
            if g then
                list[#list + 1] = record(kind, g)
                G()[kind][id] = nil
            end
        end
        push(kind, 2, list)
    end

    -- rune: one id of the material kind and how many results are wanted
    function H.ProtoID_RuneUpLv(p)
        local first = G().rune[tonumber(tostring(p.idListStr):match("%d+"))]
        local wanted = tonumber(tostring(p.countListStr):match("%d+")) or 1
        local c = first and row("rune", first)
        local nextId = first and first.equipId * 100 + first.quality + 1
        if not c or not cfg("BaseRune", nextId) then return fail("ProtoID_RuneUpLv") end
        local used, consumed, made = {}, {}, 0
        for _ = 1, wanted do
            local group = {}
            for _ = 1, c.equipCount + 1 do
                local g = sameFree("rune", first, used)
                if not g then break end
                used[g.id] = true
                group[#group + 1] = g.id
            end
            if #group < c.equipCount + 1 then break end
            for _, id in ipairs(group) do consumed[#consumed + 1] = id end
            made = made + 1
        end
        if made == 0 then return fail("ProtoID_RuneUpLv", "bahan kurang") end
        drop("rune", consumed)
        give("rune", nextId, made)
        api.event("synthesize", made)
        ok("ProtoID_RuneUpLv", { runeDict = nextId .. "," .. made })
    end

    -- ring: the pieces being upgraded, then the pieces used up
    function H.ProtoID_EquipUpLv(p)
        local upgraded, upgradedSet, used, usedSet, heroes = {}, {}, {}, {}, {}
        for text in tostring(p.idListStr or ""):gmatch("%d+") do
            local id = tonumber(text)
            local g = id and G().equip[id]
            if g and not upgradedSet[id] and cfg("BaseEquip", g.equipId * 100 + g.quality + 1) then
                upgradedSet[id] = true
                upgraded[#upgraded + 1] = g.id
            end
        end
        for text in tostring(p.useIdListStr or ""):gmatch("%d+") do
            local id = tonumber(text)
            local g = id and G().equip[id]
            if g and not upgradedSet[id] and not usedSet[id] then
                usedSet[id] = true
                used[#used + 1] = id
                if g.heroId ~= 0 then heroes[g.heroId] = true end
            end
        end
        if #upgraded == 0 then return fail("ProtoID_EquipUpLv", "bahan kurang") end
        for _, id in ipairs(upgraded) do
            local g = G().equip[id]
            g.quality = g.quality + 1
            if g.heroId ~= 0 then heroes[g.heroId] = true end
        end
        drop("equip", used)
        changed("equip", upgraded, heroes)
        api.event("synthesize", #upgraded)
        ok("ProtoID_EquipUpLv", { roleEquipList = listOf("equip", upgraded), useIdListStr = tostring(p.useIdListStr or ""),
            equipmentSetList = {}, runeDict = "" })
    end

    ---------------------------------------------------------------- toys
    local function wearToy(name, p)
        local g, heroId = G().toy[tonumber(p.id)], tonumber(p.heroId)
        if not g or not api.save().heroes[heroId] then return fail(name) end
        local ids, heroes = { g.id }, { [heroId] = true }
        for _, other in pairs(G().toy) do
            if other ~= g and other.heroId == heroId then
                other.heroId = 0
                ids[#ids + 1] = other.id
            end
        end
        if g.heroId ~= 0 then heroes[g.heroId] = true end
        g.heroId = heroId
        changed("toy", ids, heroes)
        ok(name, { heroId = heroId })
    end
    function H.ProtoID_ToyWear(p) wearToy("ProtoID_ToyWear", p) end
    function H.ProtoID_ToyChange(p) wearToy("ProtoID_ToyChange", p) end

    function H.ProtoID_ToyTakeOff(p)
        local ids, heroes = {}, {}
        takeOff("toy", tonumber(p.id), ids, heroes)
        changed("toy", ids, heroes)
        ok("ProtoID_ToyTakeOff", {})
    end

    function H.ProtoID_ToyUpStar(p)
        local g, use = G().toy[tonumber(p.id)], tonumber(p.useId)
        if not g or not cfg("BaseToyStar", g.toyId * 100 + g.star + 1) then
            return fail("ProtoID_ToyUpStar", "sudah maksimal")
        end
        local heroes = {}
        if use and use ~= g.id then
            local fodder = G().toy[use]
            if not fodder then return fail("ProtoID_ToyUpStar", "bahan kurang") end
            if fodder.heroId ~= 0 then heroes[fodder.heroId] = true end
            drop("toy", { use })
        end
        g.star = g.star + 1
        if g.heroId ~= 0 then heroes[g.heroId] = true end
        changed("toy", { g.id }, heroes)
        ok("ProtoID_ToyUpStar", { roleToy = record("toy", g) })
    end

    function H.ProtoID_RebirthToy(p)
        local g = G().toy[tonumber(p.id)]
        if not g then return fail("ProtoID_RebirthToy") end
        g.star = 0
        local heroes = {}
        if g.heroId ~= 0 then heroes[g.heroId] = true end
        changed("toy", { g.id }, heroes)
        ok("ProtoID_RebirthToy", { roleToy = record("toy", g), backRewardList = {} })
    end

    function H.ProtoID_BreakToy(p)
        local ids, seen, heroes = {}, {}, {}
        for text in tostring(p.toyIdList or ""):gmatch("%d+") do
            local id = tonumber(text)
            local g = id and G().toy[id]
            if g and not seen[id] then
                seen[id] = true
                ids[#ids + 1] = id
                if g.heroId ~= 0 then heroes[g.heroId] = true end
            end
        end
        drop("toy", ids)
        pushHeroes(heroes)
        if #ids > 0 then api.markDirty() end
        ok("ProtoID_BreakToy", { toyIdListStr = tostring(p.toyIdList or ""), resolveRewardList = {} })
    end
    function H.ProtoID_AutoBreakToy() ok("ProtoID_AutoBreakToy", {}) end

    ---------------------------------------------------------------- dismissed heroes give gear back
    api.onRequest[#api.onRequest + 1] = function(name)
        if name ~= "ProtoID_HeroBreak" and name ~= "ProtoID_HeroStarUp" then return end
        local heroes = api.save().heroes
        for _, kind in ipairs({ "rune", "equip", "toy" }) do
            local ids = {}
            for id, g in pairs(G()[kind]) do
                if g.heroId ~= 0 and not heroes[g.heroId] then
                    g.heroId = 0
                    ids[#ids + 1] = id
                end
            end
            if #ids > 0 then changed(kind, ids, {}) end
        end
    end
end
