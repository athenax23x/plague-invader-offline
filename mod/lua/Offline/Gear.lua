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

    local function copyKeys(t)
        local out = {}
        for k, v in pairs(t) do out[k] = v end
        return out
    end

    local function row(kind, g) return cfg(KINDS[kind].table, g.equipId * 100 + g.quality) end

    -- every watch is of type 5 and fits both watch slots, so the piece remembers which one it is in
    local function slotOf(kind, g, c)
        if kind == "equip" then return g.place == 6 and 6 or 5 end
        return c.type
    end

    local function newId()
        local gear = G()
        gear.seq = gear.seq + 1
        return gear.seq
    end

    ---------------------------------------------------------------- stacks
    -- the game shows spare gear of one kind as a single piece with a count, and only merges from such a stack
    local function plain(g) return (g.setId or 0) == 0 and (g.star or 0) == 0 and (g.starExp or 0) == 0 end

    local function key(kind, g) return kind == "toy" and g.toyId or g.equipId * 100 + g.quality end

    local function stackOf(kind, wanted, except)
        for _, g in pairs(G()[kind]) do
            if g ~= except and g.heroId == 0 and key(kind, g) == wanted and plain(g) then return g end
        end
    end

    local function addRune(equipId, quality, setId)
        local g = { id = newId(), equipId = equipId, quality = quality, setId = setId, setStar = 0,
            star = 0, starExp = 0, heroId = 0, count = 1 }
        G().rune[g.id] = g
        return g
    end

    local function addToy(toyId)
        local g = { id = newId(), toyId = toyId, star = 0, heroId = 0, count = 1 }
        G().toy[g.id] = g
        return g
    end

    -- pieces that are no set by themselves become a random piece of their pool
    local pools
    local function randomSet(equipId, quality)
        if not pools then
            pools = {}
            local t = ConfigMgr.Get(ConfigData.BaseEquipmentSet)
            for i = 1, t:GetCount() do
                local c = t:GetByIndex(i)
                local key = c.equipPool * 100 + c.setType
                pools[key] = pools[key] or {}
                table.insert(pools[key], c.id)
            end
        end
        local pool = pools[equipId * 100 + quality]
        return pool and pool[math.random(#pool)]
    end

    ---------------------------------------------------------------- watch skills
    local groups
    local function skillGroups()
        if not groups then
            groups = {}
            local t = ConfigMgr.Get(ConfigData.BaseEquipSkillRandom)
            for i = 1, t:GetCount() do
                local c = t:GetByIndex(i)
                groups[c.group] = groups[c.group] or {}
                table.insert(groups[c.group], c)
            end
        end
        return groups
    end

    -- one random skill per slot; two slots never hold the same kind of skill
    local function rollSkills(g, keep, random)
        local c = row("equip", g)
        local out, taken = {}, {}
        for i, group in ipairs(api.split(tostring(c and c.skillRandom or ""))) do
            local pick
            local have = keep and keep[i] and cfg("BaseSkills", keep[i])
            if have and not taken[have.ringType] then
                pick = have.id
            else
                local list, sum = {}, 0
                for _, r in ipairs(skillGroups()[group] or {}) do
                    local skill = cfg("BaseSkills", r.skillId)
                    if skill and not taken[skill.ringType] then
                        list[#list + 1] = r
                        sum = sum + r.weight
                    end
                end
                local at = (random or math.random)() * sum
                for _, r in ipairs(list) do
                    at = at - r.weight
                    if at <= 0 then pick = r.skillId break end
                end
                pick = pick or (list[1] and list[1].skillId)
            end
            if pick then
                taken[cfg("BaseSkills", pick).ringType] = true
                out[#out + 1] = pick
            end
        end
        return out
    end

    function api.rollWatchSkills(g, random) return rollSkills(g, nil, random) end
    function api.gearReady() G() end

    -- saves from before stacks and watch skills existed
    local function tidy()
        local seen = {}
        local function stack(kind, id, g)
            if g.heroId ~= 0 or not plain(g) then return end
            local k = key(kind, g)
            if seen[k] then
                seen[k].count = seen[k].count + g.count
                G()[kind][id] = nil
            else
                seen[k] = g
            end
        end
        for id, g in pairs(copyKeys(G().toy)) do
            g.count = g.count or 1
            stack("toy", id, g)
        end
        seen = {}
        for id, g in pairs(copyKeys(G().rune)) do
            g.count, g.setId, g.setStar = g.count or 1, g.setId or 0, g.setStar or 0
            local before = (g.star or 0) > 0 and cfg("BaseEquipStar", g.equipId * 100 + g.star)
            if before then g.starExp = math.max(g.starExp or 0, tonumber(before.exp) or 0) end
            if g.setId == 0 then
                local c = row("rune", g)
                if c and c.attrId == 0 then g.setId = randomSet(g.equipId, g.quality) or 0 end
            end
            stack("rune", id, g)
        end
        for _, g in pairs(G().equip) do
            if not g.skills then g.skills = rollSkills(g) end
        end
        api.markDirty()
    end

    ---------------------------------------------------------------- attributes
    local addAttr = api.addAttr

    local function refineRow(g, star) return cfg("BaseEquipStar", g.equipId * 100 + star + 1) end
    local function setStarRow(g, star) return cfg("BaseEquipmentSetStar", g.setId * 100 + star) end

    local function toyFits(g)
        local h, toy = api.save().heroes[g.heroId], cfg("BaseToy", g.toyId)
        return h and toy and toy.exclusiveHeroId == h.baseId
    end

    local function skillPower(id)
        local skill = (id or 0) > 0 and cfg("BaseSkills", id)
        return skill and skill.power or 0
    end

    -- sums of BaseAttr columns, and extra strength in powerExtraEnd
    local function gearAttr(kind, g)
        local total = {}
        if kind == "toy" then
            local c = cfg("BaseToyStar", g.toyId * 100 + g.star)
            if c then
                addAttr(total, c.attr)
                if toyFits(g) then addAttr(total, c.extraAttr) end
                total.powerExtraEnd = c.power + skillPower(toyFits(g) and c.extraSkillId or c.skillId)
            end
            return total
        end
        local c, buff = row(kind, g), RoleBuffModel.BuffType[kind == "rune" and "RuneAttrUpPercent" or "WatchAttrUpPercent"]
        if kind == "equip" or (g.setId or 0) == 0 then
            if c then addAttr(total, c.attrId, 1, buff) end
            return total
        end
        -- as the game does it: the parts are added up first and the boost of armour goes on the sum, rounded once
        local set, star, sum = cfg("BaseEquipmentSet", g.setId), setStarRow(g, g.setStar or 0), {}
        local form = cfg("BaseEquipmentSet", g.reforge or 0) or set          -- see reforging
        if form then addAttr(sum, form.attrId) end
        if star then
            addAttr(sum, star.attr)
            total.powerExtraEnd = star.power
        end
        -- refining: a bit per step, and a bonus for the level reached
        for key, value in pairs(EquipModel.GetAttrByRefineStar(g.equipId, g.star or 0, g.starExp or 0):GetCfg()) do
            if type(value) == "number" and key ~= "id" then sum[key] = (sum[key] or 0) + value end
        end
        for key, value in pairs(sum) do
            total[key] = (total[key] or 0) + RoleBuffModel.Get_AttrUpPercent(buff, key, value)
        end
        return total
    end

    local function record(kind, g)
        local v = api.statValues(gearAttr(kind, g))
        local r = { id = g.id, heroId = g.heroId or 0, star = g.star or 0, count = g.count or 1,
            hp = v.hp, atk = v.atk, def = v.def, power = v.power }
        if kind == "toy" then
            r.toyId = g.toyId
            return r
        end
        local c = row(kind, g)
        r.equipId, r.quality, r.type = g.equipId, g.quality, c and c.type or KINDS[kind].first
        r.starExp, r.setId, r.setStar, r.starRefineTime, r.refreshCount = g.starExp or 0, g.setId or 0, g.setStar or 0, 0, 0
        r.reforge = g.reforge or 0
        r.refineAddHp, r.refineAddAtk, r.refineAddDef, r.refineAddPower = 0, 0, 0, 0
        r.skillListStr, r.lastSkillListStr = table.concat(g.skills or {}, ","), table.concat(g.newSkills or {}, ",")
        local parts, set = {}, g.ascended and cfg("BaseEquipmentSet", g.setId)
        for item, n in pairs(set and g.ascended or {}) do
            if n > 0 then parts[#parts + 1] = (item == "pieces" and set.EquipItem or item) .. "," .. n end
        end
        r.upStarItemStr = table.concat(parts, ";")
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
    local HERO_STATS = {}
    for _, key in ipairs({ "hp", "atk", "def" }) do
        for _, tail in ipairs({ "", "1", "2", "R", "R1" }) do HERO_STATS[key .. tail] = true end
    end
    HERO_STATS.powerExtraEnd = true

    api.statSources[#api.statSources + 1] = function(h, total, r)
        for pos = 1, 7 do r["equip" .. pos] = 0 end
        for kind in pairs({ rune = 1, equip = 1, toy = 1 }) do
            for _, g in pairs(G()[kind]) do
                if g.heroId == h.id then
                    local c = kind ~= "toy" and row(kind, g)
                    if kind == "toy" then r.equip7 = g.id elseif c then r["equip" .. slotOf(kind, g, c)] = g.id end
                    local a = gearAttr(kind, g)
                    if kind == "rune" then
                        local v = api.statValues(a)
                        for key, sum in pairs(total.pieces) do total.pieces[key] = sum + v[key] end
                    end
                    -- crit and the like of armour only matter in a fight: the piece's strength has them already
                    local sums = kind == "rune" and total.special or total
                    for key, value in pairs(a) do
                        if kind ~= "rune" or not HERO_STATS[key] then sums[key] = (sums[key] or 0) + value end
                    end
                end
            end
        end
        for _, id in ipairs(api.gearSkills(h.id, true)) do total.pieces.power = total.pieces.power + skillPower(id) end
    end

    ---------------------------------------------------------------- receiving
    local function giveRune(cfgId, count, setId)
        local equipId, quality = math.floor(cfgId / 100), cfgId % 100
        local c, sets = cfg("BaseRune", cfgId), {}
        local isSet = setId or (c and c.attrId == 0)
        local added = {}
        if isSet then
            for i = 1, count do
                sets[i] = setId or randomSet(equipId, quality) or 0
                added[i] = addRune(equipId, quality, sets[i])
            end
        else
            local g = stackOf("rune", cfgId)
            if g then g.count = g.count + count
            else
                g = addRune(equipId, quality, 0)
                g.count = count
            end
            added[1] = g
        end
        for i, g in ipairs(added) do added[i] = record("rune", g) end
        push("rune", 1, added)
        return sets
    end

    local function give(kind, cfgId, count)
        -- a few items only carry the text of a task and are no real gear
        if kind ~= "toy" and not cfg(KINDS[kind].table, cfgId) then return end
        api.markDirty()
        if kind == "rune" then return giveRune(cfgId, count) end
        local added = {}
        if kind == "toy" then
            local g = stackOf("toy", cfgId)
            if g then g.count = (g.count or 1) + count
            else
                g = addToy(cfgId)
                g.count = count
            end
            added[1] = record(kind, g)
        end
        for _ = 1, kind == "toy" and 0 or count do
            local g = { id = newId(), star = 0, heroId = 0, equipId = math.floor(cfgId / 100), quality = cfgId % 100 }
            g.skills = rollSkills(g)
            G()[kind][g.id] = g
            added[#added + 1] = record(kind, g)
        end
        push(kind, 1, added)
    end
    api.grantByType[ITEM_TYPE.Rune] = function(item, count) give("rune", item.effectValue1, count) end
    api.grantByType[ITEM_TYPE.Fake_Rune] = function(item, count)
        local set = cfg("BaseEquipmentSet", item.effectValue1)
        if not set then return end
        api.markDirty()
        giveRune(set.equipPool * 100 + set.setType, count, set.id)
    end
    api.grantByType[ITEM_TYPE.Equip] = function(item, count) give("equip", item.effectValue1, count) end
    api.grantByType[ITEM_TYPE.Toy] = function(item, count) give("toy", item.effectValue1, count) end

    ---------------------------------------------------------------- lists
    function H.ProtoID_GetAllRune()
        tidy()
        ok("ProtoID_GetAllRune", { roleRuneList = listOf("rune") })
    end
    function H.ProtoID_GetAllEquip()
        tidy()
        ok("ProtoID_GetAllEquip", { roleEquipList = listOf("equip") })
    end
    function H.ProtoID_GetRoleToyList()
        tidy()
        ok("ProtoID_GetRoleToyList", { roleToyList = listOf("toy") })
    end

    local function fail(name, msg) send(name, 0, { msg = msg or "tidak bisa" }) end

    -- What one request changed. New pieces go out before the heroes that wear them, heroes before the rest:
    -- the client looks the pieces up, and compares old and new power, when a hero arrives.
    local function change(kind) return { kind = kind, new = {}, ids = {}, gone = {}, heroes = {} } end

    local function commit(ch)
        api.markDirty()
        push(ch.kind, 1, listOf(ch.kind, ch.new))
        local list = {}
        for heroId in pairs(ch.heroes) do
            local h = api.save().heroes[heroId]
            if h then list[#list + 1] = api.heroRecord(h) end
        end
        if #list > 0 then ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = list }) end
        push(ch.kind, 3, listOf(ch.kind, ch.ids))
        push(ch.kind, 2, ch.gone)
    end

    local function remove(ch, g)
        if g.heroId ~= 0 then ch.heroes[g.heroId] = true end
        ch.gone[#ch.gone + 1] = record(ch.kind, g)
        G()[ch.kind][g.id] = nil
    end

    -- takes a piece off its hero; a plain one goes back on its stack
    local function loosen(ch, g)
        if g.heroId == 0 then return end
        ch.heroes[g.heroId] = true
        g.heroId, g.place = 0, nil
        local stack = ch.kind ~= "equip" and plain(g) and stackOf(ch.kind, key(ch.kind, g), g)
        if not stack then ch.ids[#ch.ids + 1] = g.id return end
        stack.count = (stack.count or 1) + (g.count or 1)
        ch.ids[#ch.ids + 1] = stack.id
        remove(ch, g)
    end

    -- gear of heroes that were dismissed or used up goes back to the bag; at login this also frees what older saves lost
    local function freeLost()
        for kind in pairs({ rune = 1, equip = 1, toy = 1 }) do
            local ch, found = change(kind), false
            for _, g in pairs(copyKeys(G()[kind])) do
                if (g.heroId or 0) ~= 0 and not api.save().heroes[g.heroId] then
                    loosen(ch, g)
                    found = true
                end
            end
            if found then commit(ch) end
        end
    end
    api.onGone[#api.onGone + 1] = freeLost
    api.onEnterGame[#api.onEnterGame + 1] = freeLost

    -- one piece of a stack leaves it for the hero
    local function putOn(ch, g, heroId)
        if g.heroId ~= 0 and g.heroId ~= heroId then ch.heroes[g.heroId] = true end
        if (g.count or 1) > 1 and g.heroId == 0 then
            g.count = g.count - 1
            ch.ids[#ch.ids + 1] = g.id
            g = ch.kind == "toy" and addToy(g.toyId) or addRune(g.equipId, g.quality, 0)
            ch.new[#ch.new + 1] = g.id
        else
            ch.ids[#ch.ids + 1] = g.id
        end
        g.heroId = heroId
        ch.heroes[heroId] = true
    end

    ---------------------------------------------------------------- wearing
    local function wear(ch, id, heroId, place)
        local kind = ch.kind
        local g = G()[kind][id]
        local c = g and row(kind, g)
        if not c or not api.save().heroes[heroId] then return false end
        local slot = kind == "equip" and (tonumber(place) == 6 and 6 or 5) or c.type
        for _, other in pairs(copyKeys(G()[kind])) do
            local o = other.heroId == heroId and other ~= g and row(kind, other)
            if o and slotOf(kind, other, o) == slot then loosen(ch, other) end
        end
        putOn(ch, g, heroId)
        if kind == "equip" then g.place = slot end
        return true
    end

    local function bestFree(kind, slot, heroId)
        local best, score
        for _, g in pairs(G()[kind]) do
            local c = row(kind, g)
            local fits = c and (kind == "equip" or c.type == slot)
            if fits and (g.heroId == 0 or g.heroId == heroId and slotOf(kind, g, c) == slot) then
                local value = g.quality * 1000 + (g.setStar or 0) * 100 + (g.star or 0)
                if g.heroId == heroId then value = value + 0.5 end
                if not score or value > score then best, score = g, value end
            end
        end
        return best
    end

    for kind, info in pairs(KINDS) do
        local prefix = "ProtoID_" .. info.name

        local function dress(name, p)
            local ch = change(kind)
            local heroId = tonumber(p.heroId)
            if not wear(ch, tonumber(p.id), heroId, p.equipPlace) then return fail(name) end
            commit(ch)
            ok(name, { heroId = heroId })
        end
        H[prefix .. "Dress"] = function(p) dress(prefix .. "Dress", p) end
        H[prefix .. "Replace"] = function(p) dress(prefix .. "Replace", p) end

        H[prefix .. "TakeOff"] = function(p)
            local ch = change(kind)
            local g = G()[kind][tonumber(p.id)]
            if g then loosen(ch, g) end
            commit(ch)
            ok(prefix .. "TakeOff", {})
        end

        H[prefix .. "DressOneKey"] = function(p)
            local heroId = tonumber(p.heroId)
            local ch = change(kind)
            ch.heroes[heroId] = true
            for slot = info.first, info.last do
                local g = bestFree(kind, slot, heroId)
                if g and g.heroId ~= heroId then wear(ch, g.id, heroId, slot) end
            end
            commit(ch)
            ok(prefix .. "DressOneKey", { heroId = heroId })
        end

        H[prefix .. "DressOneKeyNew"] = function(p)
            local heroId = tonumber(p.heroId)
            if not heroId or not api.save().heroes[heroId] then return fail(prefix .. "DressOneKeyNew") end
            local ch = change(kind)
            ch.heroes[heroId] = true
            for id in tostring(p.runeIds or p.equipIds or ""):gmatch("%d+") do wear(ch, tonumber(id), heroId) end
            commit(ch)
            ok(prefix .. "DressOneKeyNew", { heroId = heroId })
        end

        H[prefix .. "TakeOffOneKey"] = function(p)
            local ch = change(kind)
            local heroId = tonumber(p.heroId)
            for _, g in pairs(copyKeys(G()[kind])) do
                if g.heroId == heroId then loosen(ch, g) end
            end
            commit(ch)
            ok(prefix .. "TakeOffOneKey", { heroId = heroId })
        end

        ------------------------------------------------------------ refine and reset
        -- experience adds up over the levels: BaseEquipStar.exp is what the whole way up to the next level takes
        local function refine(name, p, whole)
            local g = G()[kind][tonumber(p.id)]
            local r = g and refineRow(g, g.star or 0)
            if not r or not refineRow(g, g.star + 1) then return fail(name, "sudah maksimal") end
            if (g.setId or 0) > 0 then
                local limit = setStarRow(g, g.setStar or 0)
                if limit and g.star >= limit.refineLvMax then return fail(name, "sudah maksimal") end
            end
            local step = math.max(r.singleExp, 1)
            local steps = whole and math.max(math.ceil((r.exp - (g.starExp or 0)) / step), 1) or 1
            if whole and not api.isCurrency(r.singleMaterialId) and r.singleMaterialCount > 0 then
                local have = api.save().items[r.singleMaterialId] or 0
                steps = math.min(steps, math.max(math.floor(have / r.singleMaterialCount), 1))
            end
            if not api.pay(r.singleMaterialId, r.singleMaterialCount * steps) then return fail(name, "bahan kurang") end
            g.starExp = (g.starExp or 0) + step * steps
            if g.starExp >= r.exp then g.star = g.star + 1 end
            local ch = change(kind)
            if g.heroId ~= 0 then ch.heroes[g.heroId] = true end
            commit(ch)
            ok(name, { [info.name == "Rune" and "roleRune" or "roleEquip"] = record(kind, g) })
            push(kind, 3, { record(kind, g) })
        end
        H[prefix .. "Refine"] = function(p) refine(prefix .. "Refine", p, false) end
        H[prefix .. "RefineNext"] = function(p) refine(prefix .. "RefineNext", p, true) end

        -- gives back the refining material and the pieces used for ascending
        H[prefix .. "Rebirth"] = function(p)
            local g = G()[kind][tonumber(p.id)]
            if not g then return fail(prefix .. "Rebirth") end
            local back, rewards, ch = {}, {}, change(kind)
            local spent, from = {}, 0
            for star = 0, g.star or 0 do
                local r = refineRow(g, star)
                if not r then break end
                local exp = star < g.star and r.exp or math.max(g.starExp or 0, from)
                local n = math.floor((exp - from) / math.max(r.singleExp, 1)) * r.singleMaterialCount
                if r.singleMaterialId > 0 and n > 0 then spent[r.singleMaterialId] = (spent[r.singleMaterialId] or 0) + n end
                from = r.exp
            end
            for id, n in pairs(spent) do rewards[#rewards + 1] = { a = id, b = n } end
            for key, n in pairs(g.ascended or {}) do
                if key ~= "pieces" then rewards[#rewards + 1] = { a = tonumber(key), b = n } end
            end
            for _ = 1, g.ascended and g.ascended.pieces or 0 do
                local piece = addRune(g.equipId, g.quality, g.setId)
                ch.new[#ch.new + 1] = piece.id
                back[#back + 1] = record(kind, piece)
            end
            g.star, g.starExp, g.setStar, g.ascended = 0, 0, 0, nil
            if g.heroId ~= 0 then ch.heroes[g.heroId] = true end
            ch.ids[1] = g.id
            commit(ch)
            if #rewards > 0 then api.grant(rewards) end
            ok(prefix .. "Rebirth", { backRuneList = back, backEquipList = {}, rewardList = rewards, backRewardList = rewards })
        end
    end

    ---------------------------------------------------------------- merging
    -- ids and how many of each to make; returns "id,count;..." and the set pieces that came out
    local function mergeRunes(idText, countText)
        local ids, counts, text, sets = {}, {}, {}, {}
        for id in tostring(idText or ""):gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
        for n in tostring(countText or ""):gmatch("%d+") do counts[#counts + 1] = tonumber(n) end
        local ch, total = change("rune"), 0
        for i, id in ipairs(ids) do
            local g = G().rune[id]
            local c = g and g.heroId == 0 and plain(g) and row("rune", g)
            local nextId = c and c.id + 1
            if c and cfg("BaseRune", nextId) then
                local n = math.min(counts[i] or 1, math.floor(g.count / (c.equipCount + 1)))
                if n > 0 and api.pay(c.materialId, c.materialCount * n) then
                    g.count = g.count - n * (c.equipCount + 1)
                    if g.count <= 0 then remove(ch, g) else ch.ids[#ch.ids + 1] = g.id end
                    local made = giveRune(nextId, n)
                    for _, setId in ipairs(made) do sets[#sets + 1] = setId end
                    table.insert(text, #made > 0 and 1 or #text + 1, nextId .. "," .. n)
                    total = total + n
                end
            end
        end
        if total > 0 then
            commit(ch)
            api.event("synthesize", total)
        end
        return total, table.concat(text, ";"), sets
    end

    function H.ProtoID_RuneUpLv(p)
        local n, text = mergeRunes(p.idListStr, p.countListStr)
        if n == 0 then return fail("ProtoID_RuneUpLv", "bahan kurang") end
        ok("ProtoID_RuneUpLv", { runeDict = text })
    end

    -- the merge screens send watches (the pieces being upgraded, the pieces used up) and other gear in one request
    function H.ProtoID_EquipUpLv(p)
        local upgraded, taken, ch = {}, {}, change("equip")
        for text in tostring(p.idListStr or ""):gmatch("%d+") do
            local id = tonumber(text)
            local g = G().equip[id]
            local c = g and row("equip", g)
            if c and not taken[id] and cfg("BaseEquip", c.id + 1) and api.pay(c.materialId, c.materialCount) then
                taken[id] = true
                upgraded[#upgraded + 1] = id
            end
        end
        if #upgraded > 0 then
            for text in tostring(p.useIdListStr or ""):gmatch("%d+") do
                local g = G().equip[tonumber(text)]
                if g and not taken[g.id] then remove(ch, g) end
            end
        end
        for _, id in ipairs(upgraded) do
            local g = G().equip[id]
            g.quality = g.quality + 1
            g.skills, g.newSkills = rollSkills(g, g.skills), nil
            ch.ids[#ch.ids + 1] = id
            if g.heroId ~= 0 then ch.heroes[g.heroId] = true end
        end
        local n, text, sets = mergeRunes(p.runeIdListStr, p.countListStr)
        if #upgraded + n == 0 then return fail("ProtoID_EquipUpLv", "bahan kurang") end
        if #upgraded > 0 then
            commit(ch)
            api.event("synthesize", #upgraded)
        end
        ok("ProtoID_EquipUpLv", { roleEquipList = listOf("equip", upgraded), useIdListStr = tostring(p.useIdListStr or ""),
            equipmentSetList = sets, runeDict = text })
    end

    ---------------------------------------------------------------- ascending set gear
    -- pays with spare pieces of the same set (ids) and ascension cards (bag ids)
    function H.ProtoID_RuneUpStar(p)
        local name = "ProtoID_RuneUpStar"
        local g = G().rune[tonumber(p.id)]
        local now = g and (g.setId or 0) > 0 and setStarRow(g, g.setStar or 0)
        if not now or not setStarRow(g, g.setStar + 1) then return fail(name, "sudah maksimal") end
        local set = cfg("BaseEquipmentSet", g.setId)
        local pieces, cards, items = {}, {}, api.save().items
        for text in tostring(p.useSetIdStr or ""):gmatch("%d+") do
            local piece = G().rune[tonumber(text)]
            if #pieces < now.setCount and piece and piece ~= g and piece.setId == g.setId and (piece.setStar or 0) == 0 and piece.heroId == 0 then
                pieces[#pieces + 1] = piece
            end
        end
        for text in tostring(p.useItemStr or ""):gmatch("%d+") do
            local id = tonumber(text) % 10000000
            local used = cards[id] or 0
            if #pieces + (cards.n or 0) < now.setCount and (id == set.replaceItemId or id == set.allReplaceItemId)
                and (items[id] or 0) > used then
                cards[id], cards.n = used + 1, (cards.n or 0) + 1
            end
        end
        if #pieces + (cards.n or 0) < now.setCount then return fail(name, "bahan kurang") end
        if not api.pay(now.materialId, now.materialCount) then return fail(name, "bahan kurang") end
        cards.n = nil
        -- remembered for the reset
        g.ascended = g.ascended or {}
        g.ascended.pieces = (g.ascended.pieces or 0) + #pieces
        for id, n in pairs(cards) do
            api.addItem(id, -n)
            g.ascended[tostring(id)] = (g.ascended[tostring(id)] or 0) + n
        end
        local ch, rewards = change("rune"), {}
        for _, piece in ipairs(pieces) do remove(ch, piece) end
        g.setStar = g.setStar + 1
        if g.heroId ~= 0 then ch.heroes[g.heroId] = true end
        commit(ch)
        ok(name, { roleRune = record("rune", g), backRewardList = rewards })
        push("rune", 3, { record("rune", g) })
    end

    ---------------------------------------------------------------- recasting watch skills
    local function pushRing(name, g)
        local ch = change("equip")
        if g.heroId ~= 0 then ch.heroes[g.heroId] = true end
        commit(ch)
        ok(name, { roleEquip = record("equip", g) })
    end

    -- rolls a new pair of skills to choose from, and gives a crystal towards picking one freely
    function H.ProtoID_RingRefineSkill(p)
        local g = G().equip[tonumber(p.id)]
        local c = g and row("equip", g)
        if not c then return fail("ProtoID_RingRefineSkill") end
        if not api.pay(c.recastItemId, c.recastItemCount) then return fail("ProtoID_RingRefineSkill", "bahan kurang") end
        g.newSkills = rollSkills(g)
        if c.progressItem > 0 then api.addItem(c.progressItem, 1) end
        api.event("recast")
        pushRing("ProtoID_RingRefineSkill", g)
    end

    function H.ProtoID_RingRefineSkillReplace(p)
        local g = G().equip[tonumber(p.id)]
        if not g or not g.newSkills then return fail("ProtoID_RingRefineSkillReplace") end
        g.skills, g.newSkills = g.newSkills, nil
        pushRing("ProtoID_RingRefineSkillReplace", g)
    end

    function H.ProtoID_RingRefineSkillChange(p)
        local g = G().equip[tonumber(p.id)]
        local c, skillId, pos = g and row("equip", g), tonumber(p.skillId), (tonumber(p.pos) or 0) + 1
        local skill = skillId and cfg("BaseSkills", skillId)
        if not c or not skill or not g.skills[pos] then return fail("ProtoID_RingRefineSkillChange") end
        -- the rules of the game's own picker: a skill of this watch's list, none twice, no two of one kind
        local allowed = false
        for _, r in ipairs(skillGroups()[c.optionalSkillGroup] or {}) do allowed = allowed or r.skillId == skillId end
        for i, held in ipairs(g.skills) do
            if held == skillId or (i ~= pos and (cfg("BaseSkills", held) or {}).ringType == skill.ringType) then allowed = false end
        end
        if not allowed then return fail("ProtoID_RingRefineSkillChange") end
        g.skills[pos] = skillId                         -- picking is free, no crystals are needed
        pushRing("ProtoID_RingRefineSkillChange", g)
    end

    ---------------------------------------------------------------- picking watch skills on the game's own screens
    local function after(class, method, extra)
        local own = class[method]
        class[method] = function(self, ...)
            local out = own(self, ...)
            extra(self, ...)
            return out
        end
    end

    local pickButtons = setmetatable({}, { __mode = "k" })
    api.patchWindows({
        watchPick = function()
            -- a button under Recast opens the game's own picker, for the watches that have a list of their own
            after(require(uiTable.WndRingRush.script), "UpdateView", function(self)
                local recast = self.btnRush
                local button = pickButtons[self]
                if button == nil then
                    button = api.gameButton(recast.parent, "Pilih Skill", 0, 0, 0.6, function() self:OnBtnSelectClick() end) or false
                    pickButtons[self] = button
                end
                if not button then return end
                button.visible = recast.data.progressCount > 0
                button:SetXY((recast.parent.width - 240) / 2, recast.y + recast.height + 12)
            end)
            -- the picker's three windows: no price, and nothing to have before picking
            after(require(uiTable.WndRingSelecteMain.script), "OnItemRefresh", function(_, _, item)
                item:GetChild("btnCost").visible = false
            end)
            after(require(uiTable.WndRingSelecteSkill.script), "RefreshCostInfo", function(self)
                self.nNeedNum = 0
                self.btnCost.visible = false
            end)
            local tip = require(uiTable.WndRingSelecteSkillTip.script)
            after(tip, "RefreshCostInfo", function(self) self.btnCost.visible = false end)
            function tip:OnSureClick()
                HandlerEquip.SendRingRefineSkillChange(self.equipEntity:Id(), self.nTargetId, self.nSkillPos)
            end
        end,
    })

    ---------------------------------------------------------------- reforging set armour
    -- The game has the same piece in five forms, one for each role: its main stat, and a second one that goes with it
    -- (a little more attack with crit, a little less with damage reduction). Reforging gives a piece the form of another
    -- role, with the game's own numbers; it stays a piece of its set, and keeps its stars and refining.
    local FORMS = 5                          -- sets 1-5 and 11-15; the sixth of the better ones repeats the first
    function api.reforms(setId)
        local own, out = cfg("BaseEquipmentSet", setId or 0), {}
        if not own then return out end
        for i = 1, FORMS do
            local form = cfg("BaseEquipmentSet", own.equipPool * 100 + (own.setId > 10 and 10 or 0) + i)
            if form and form.setType == own.setType then out[#out + 1] = form end
        end
        return out
    end

    -- formId 0 brings back its own
    function api.reforge(id, formId)
        local g = G().rune[id]
        if not g or (g.setId or 0) == 0 then return false end
        local good = formId == 0
        for _, form in ipairs(api.reforms(g.setId)) do good = good or form.id == formId end
        if not good then return false end
        g.reforge = formId ~= 0 and formId ~= g.setId and formId or nil
        local ch = change("rune")
        if g.heroId ~= 0 then ch.heroes[g.heroId] = true end
        ch.ids[1] = g.id
        commit(ch)
        return true
    end

    -- the game reads the stats of a piece from its set for everything it shows
    local ownAttr, ownPower = RuneEntity.GetSetAttr, RuneEntity.GetClinePower
    function RuneEntity:GetSetAttr()
        local form = self.raw.reforge or 0
        if form == 0 then return ownAttr(self) end
        return EquipModel.GetEquipSetAttr(form)
    end
    -- lists keep the strength of pieces that are alike, and do not know that these differ
    function RuneEntity:GetClinePower(kind, batch, setStar)
        return ownPower(self, kind, batch and (self.raw.reforge or 0) == 0, setStar)
    end

    api.patchWindows({ reforge = function()
        -- what the piece would show in each form, as its own page lists it
        local function values(entity, formId)
            local look, out = RuneEntity.New(), {}
            for key, value in pairs(entity:Raw()) do look.raw[key] = value end
            look.raw.reforge = formId
            local map = look:GetClinePower("Value")
            for _, kind in pairs(ATTR_TYPE_LIST) do
                local value = map:Find(kind) or 0
                if value > 0 then
                    local shown = AttrModel.ConverToNum(kind, value)
                    out[#out + 1] = AttrModel.GetAttrName(kind) .. " +" .. (type(shown) == "number" and StringUtils.ConvertNum(shown) or shown)
                end
            end
            return table.concat(out, "  ")
        end
        local Grow = require(uiTable.WndEquipGrowUp.script)
        local menu = Grow.InitMenu
        function Grow:InitMenu()
            menu(self)
            -- a third entry beside refining and stars. It opens a list instead of a page, so it is never the chosen one.
            local list = self.List_Menu
            table.insert(list.MenuInfo, { iTag = "reforge", name = "Reforge", menuIcon = MENU_ICON_TYPE.Attr, sort = 3, checkClick = function()
                local piece = self.equipEntity
                local forms, options, now = api.reforms(piece:SetId()), {}, 1
                if #forms == 0 then GlobalFunc.ShowTipWin("Cuma armor set yang bisa di-reforge") return false end
                for i, form in ipairs(forms) do
                    options[i] = { name = "Tipe " .. HeroModel.GetHeroProfessionName(form.profession), text = values(piece, form.id),
                        icon = HeroModel.GetHeroProfessionImage(form.profession) }
                    if form.id == (piece:Raw().reforge or 0) or (piece:Raw().reforge or 0) == 0 and form.profession == math.max(cfg("BaseEquipmentSet", piece:SetId()).profession, 1) then now = i end
                end
                api.choose(options, now, "Efek set, bintang, dan refine tetap", function(place)
                    if not api.reforge(piece:Id(), forms[place].id) then return false end
                    if self.curItem ~= 0 then self.curItem:RefreshInfo() end
                    return true
                end)
                return false
            end })
            list.List_MenuList.numItems = #list.MenuInfo
        end
    end })

    ---------------------------------------------------------------- skills from gear in a fight
    -- watches: the better one when both carry the same kind; sets: every step the hero has enough pieces for
    function api.gearSkills(heroId, noToys)
        local best, sets, out = {}, {}, {}
        for _, g in pairs(G().equip) do
            for _, id in ipairs(g.heroId == heroId and g.skills or {}) do
                local skill = cfg("BaseSkills", id)
                if skill and (not best[skill.ringType] or skill.quality > best[skill.ringType].quality) then best[skill.ringType] = skill end
            end
        end
        for _, skill in pairs(best) do out[#out + 1] = skill.id end
        local hero = api.save().heroes[heroId]
        for _, g in pairs(noToys and {} or G().toy) do
            local c = g.heroId == heroId and cfg("BaseToyStar", g.toyId * 100 + g.star)
            local toy = c and cfg("BaseToy", g.toyId)
            local special = c and c.extraSkillId > 0 and toy.exclusiveHeroId == hero.baseId
            if c and c.skillId > 0 and not special then out[#out + 1] = c.skillId end
            if special then out[#out + 1] = c.extraSkillId end
        end
        for _, g in pairs(G().rune) do
            local set = g.heroId == heroId and (g.setId or 0) > 0 and cfg("BaseEquipmentSet", g.setId)
            if set then sets[set.setId] = (sets[set.setId] or 0) + 1 end
        end
        if next(sets) then
            local t = ConfigMgr.Get(ConfigData.BaseEquipmentSetSkill)
            for i = 1, t:GetCount() do
                local c = t:GetByIndex(i)
                if (sets[c.setId] or 0) >= c.num then out[#out + 1] = c.skillId end
            end
        end
        table.sort(out)
        return out
    end

    ---------------------------------------------------------------- everything a hero wears, raised as far as it goes
    local function maxPiece(kind, g)
        local info, c = KINDS[kind], row(kind, g)
        while c and (g.setId or 0) == 0 and cfg(info.table, c.id + 1) do
            c = cfg(info.table, c.id + 1)
            g.quality = c.id % 100
            if kind == "rune" and c.attrId == 0 then g.setId = randomSet(g.equipId, g.quality) or 0 break end
        end
        if kind == "equip" then g.skills, g.newSkills = rollSkills(g, g.skills), nil end
        local limit
        if (g.setId or 0) > 0 then
            while setStarRow(g, (g.setStar or 0) + 1) do g.setStar = (g.setStar or 0) + 1 end
            limit = setStarRow(g, g.setStar or 0)
        end
        while refineRow(g, (g.star or 0) + 1) and not (limit and (g.star or 0) >= limit.refineLvMax) do
            g.starExp = math.max(g.starExp or 0, refineRow(g, g.star or 0).exp)
            g.star = (g.star or 0) + 1
        end
    end

    api.maxPiece = maxPiece                    -- computer opponents wear their gear raised as far as the player can

    local function toyScore(heroId, g)
        local toy, h = cfg("BaseToy", g.toyId), api.save().heroes[heroId]
        return (toy and toy.exclusiveHeroId == h.baseId and 1e6 or 0) + (g.star or 0) * 1000 + (toy and toy.quality or 0)
    end

    ---------------------------------------------------------------- one milestone at a time, free
    -- the refine level of the next fifth step, within what the set stars and the table allow
    local function refineMark(g)
        local set = (g.setId or 0) > 0 and setStarRow(g, g.setStar or 0)
        local star = g.star or 0
        local to, mark = star, (math.floor(star / 5) + 1) * 5
        while to < mark and refineRow(g, to + 1) and not (set and to >= set.refineLvMax) do to = to + 1 end
        return to > star and to or nil
    end

    local function refineTo(g, to)
        while (g.star or 0) < to do
            g.starExp = math.max(g.starExp or 0, refineRow(g, g.star or 0).exp)
            g.star = (g.star or 0) + 1
        end
    end

    -- what raises a piece to its next milestone: the next colour, then refine levels, then a set star; nil at the top
    local function pieceStep(kind, g)
        local info, c = KINDS[kind], row(kind, g)
        if not c then return nil end
        if (g.setId or 0) == 0 and cfg(info.table, c.id + 1) then
            return function()
                local shown = c.showQuality
                repeat
                    c = cfg(info.table, c.id + 1)
                    g.quality = c.id % 100
                    if kind == "rune" and c.attrId == 0 then g.setId = randomSet(g.equipId, g.quality) or 0 break end
                until c.showQuality > shown or not cfg(info.table, c.id + 1)
                if kind == "equip" then g.skills, g.newSkills = rollSkills(g, g.skills), nil end
            end
        end
        local to = refineMark(g)
        if to then return function() refineTo(g, to) end end
        if (g.setId or 0) > 0 and setStarRow(g, (g.setStar or 0) + 1) then
            return function()
                g.setStar = (g.setStar or 0) + 1
                local mark = refineMark(g)
                if mark then refineTo(g, mark) end
            end
        end
    end

    local function toyMark(g)
        local top = g.star
        while cfg("BaseToyStar", g.toyId * 100 + top + 1) do top = top + 1 end
        return api.nextMark(g.star, 5, top)
    end

    -- the toy a hero wears, and else the best free one
    local function toyOf(heroId)
        local worn, best
        for _, g in pairs(G().toy) do
            if g.heroId == heroId then worn = g end
            if g.heroId == 0 and (not best or toyScore(heroId, g) > toyScore(heroId, best)) then best = g end
        end
        return worn, best
    end

    ---------------------------------------------------------------- the armour of the hero's role
    -- The game gives every armour set a role: DMG reduction for tanks, attack speed for shooters, crit for assault,
    -- healing and shields for support, DMG for firepower. A hero takes the rainbow one of its own.
    local ARMOUR, RAINBOW = 4, 18

    local function roleSet(heroId, slot)
        local h = api.save().heroes[heroId]
        local base = h and cfg("BaseHero", h.baseId)
        if not base or (base.profession or 0) <= 0 then return nil end
        local sets = ConfigMgr.Get(ConfigData.BaseEquipmentSet)
        for i = 1, sets:GetCount() do
            local c = sets:GetByIndex(i)
            if c.setType == RAINBOW and c.profession == base.profession and math.floor(c.equipPool / 100) == slot then
                return c
            end
        end
    end

    local function wornAt(heroId, slot)
        for _, g in pairs(G().rune) do
            local c = g.heroId == heroId and row("rune", g)
            if c and c.type == slot then return g end
        end
    end

    local function isOf(g, set) return g.setId == set.id and g.quality == set.setType end

    -- puts the role's piece on one armour place: a free one from the bag, else a new one. It is given the set stars and
    -- refine level of the piece it replaces, which goes back to the bag as it is.
    local function dressRole(ch, heroId, slot)
        local set, old = roleSet(heroId, slot), wornAt(heroId, slot)
        if not set or old and isOf(old, set) then return end
        local piece
        for _, g in pairs(G().rune) do
            if g.heroId == 0 and isOf(g, set) and (not piece
                or (g.setStar or 0) * 100 + (g.star or 0) > (piece.setStar or 0) * 100 + (piece.star or 0)) then piece = g end
        end
        if not piece then
            piece = addRune(set.equipPool, set.setType, set.id)
            ch.new[#ch.new + 1] = piece.id
        end
        if old then
            while (piece.setStar or 0) < (old.setStar or 0) and setStarRow(piece, (piece.setStar or 0) + 1) do
                piece.setStar = (piece.setStar or 0) + 1
            end
            local limit = setStarRow(piece, piece.setStar or 0)
            while (piece.star or 0) < (old.star or 0) and refineRow(piece, (piece.star or 0) + 1)
                and not (limit and (piece.star or 0) >= limit.refineLvMax) do
                refineTo(piece, (piece.star or 0) + 1)
            end
        end
        wear(ch, piece.id, heroId)
    end

    -- the empty places of one kind: armour goes by role, watches by what is best in the bag
    local function fill(ch, heroId, info)
        for slot = info.first, info.last do
            if ch.kind == "rune" and roleSet(heroId, slot) then
                dressRole(ch, heroId, slot)
            else
                local g = bestFree(ch.kind, slot, heroId)
                if g and g.heroId ~= heroId then wear(ch, g.id, heroId, slot) end
            end
        end
    end

    local function wantsGear(kind, heroId, slot)
        local set = kind == "rune" and roleSet(heroId, slot)
        if set then
            local g = wornAt(heroId, slot)
            return not (g and isOf(g, set))
        end
        local g = bestFree(kind, slot, heroId)
        return g ~= nil and g.heroId ~= heroId
    end

    -- puts on the armour of the role and the best free watches and toy, then raises everything worn to its next
    -- milestone; returns what does it, or nil when there is nothing left
    function api.gearStep(heroId)
        local left = false
        for kind, info in pairs(KINDS) do
            for slot = info.first, info.last do
                if wantsGear(kind, heroId, slot) then left = true end
            end
            for _, g in pairs(G()[kind]) do
                if g.heroId == heroId and pieceStep(kind, g) then left = true end
            end
        end
        local worn, best = toyOf(heroId)
        if worn and toyMark(worn) or not worn and best then left = true end
        if not left then return nil end
        return function()
            for kind, info in pairs(KINDS) do
                local ch = change(kind)
                fill(ch, heroId, info)
                for _, g in pairs(copyKeys(G()[kind])) do
                    if g.heroId == heroId then
                        local step = pieceStep(kind, g)
                        if step then step() end
                        ch.ids[#ch.ids + 1] = g.id
                    end
                end
                ch.heroes[heroId] = true
                commit(ch)
            end
            local ch = change("toy")
            local toy, free = toyOf(heroId)
            if not toy and free then
                putOn(ch, free, heroId)
                toy = toyOf(heroId)
            end
            if not toy then return end
            toy.star = toyMark(toy) or toy.star
            ch.heroes[heroId] = true
            ch.ids[#ch.ids + 1] = toy.id
            commit(ch)
        end
    end

    -- the pages of one piece: a single piece only, never a whole stack at once
    local function onePiece(id)
        local g = id and G().rune[id]
        return g and (g.count or 1) <= 1 and g or nil
    end

    local function raised(g, name, extra)
        local ch = change("rune")
        if g.heroId ~= 0 then ch.heroes[g.heroId] = true end
        commit(ch)
        extra.roleRune = record("rune", g)
        ok(name, extra)
        push("rune", 3, { record("rune", g) })
    end

    function api.steppers.refine(id)
        local g = onePiece(id)
        local to = g and refineMark(g)
        return to and { to = "Lv." .. to, go = function()
            refineTo(g, to)
            raised(g, "ProtoID_RuneRefine", {})
        end }
    end

    function api.steppers.setStar(id)
        local g = onePiece(id)
        if not g or (g.setId or 0) == 0 or not setStarRow(g, (g.setStar or 0) + 1) then return nil end
        local to = (g.setStar or 0) + 1
        return { to = "★" .. to, go = function()
            g.setStar = to
            raised(g, "ProtoID_RuneUpStar", { backRewardList = {} })
        end }
    end

    ---------------------------------------------------------------- toys
    local function wearToy(name, p)
        local g, heroId = G().toy[tonumber(p.id)], tonumber(p.heroId)
        if not g or not api.save().heroes[heroId] then return fail(name) end
        local ch = change("toy")
        for _, other in pairs(copyKeys(G().toy)) do
            if other ~= g and other.heroId == heroId then loosen(ch, other) end
        end
        putOn(ch, g, heroId)
        commit(ch)
        ok(name, { heroId = heroId })
    end
    function H.ProtoID_ToyWear(p) wearToy("ProtoID_ToyWear", p) end
    function H.ProtoID_ToyChange(p) wearToy("ProtoID_ToyChange", p) end

    function H.ProtoID_ToyTakeOff(p)
        local ch, g = change("toy"), G().toy[tonumber(p.id)]
        if g then loosen(ch, g) end
        commit(ch)
        ok("ProtoID_ToyTakeOff", {})
    end

    -- a toy from a stack leaves it when it gets its first star
    local function single(ch, g)
        if (g.count or 1) <= 1 then return g end
        g.count = g.count - 1
        ch.ids[#ch.ids + 1] = g.id
        return addToy(g.toyId)
    end

    -- one taken off a stack has a new number: known(number) is called once the game has it, before its popup
    function api.steppers.toy(id)
        local g = id and G().toy[id]
        local to = g and toyMark(g)
        return to and { to = "★" .. to, go = function(known)
            local ch = change("toy")
            local one = single(ch, g)
            one.star = to
            if one.heroId ~= 0 then ch.heroes[one.heroId] = true end
            ch.new[1] = one.id
            commit(ch)
            if known then api.later(function() known(one.id) end) end
            ok("ProtoID_ToyUpStar", { roleToy = record("toy", one) })
        end }
    end

    function H.ProtoID_ToyUpStar(p)
        local name = "ProtoID_ToyUpStar"
        local g, fodder = G().toy[tonumber(p.id)], G().toy[tonumber(p.useId)]
        local now = g and cfg("BaseToyStar", g.toyId * 100 + g.star)
        if not now or not cfg("BaseToyStar", now.id + 1) then return fail(name, "sudah maksimal") end
        local need = now.upLvItemCnt
        local ch = change("toy")
        if need > 0 then
            local spare = fodder and fodder.toyId == g.toyId and fodder.heroId == 0 and fodder.star == 0 and (fodder.count or 1) or 0
            if fodder == g then spare = spare - 1 end
            if spare < need then return fail(name, "bahan kurang") end
        end
        if not api.pay(now.materialId, now.materialCount) then return fail(name, "bahan kurang") end
        if need > 0 then
            fodder.count = (fodder.count or 1) - need
            if fodder.count <= 0 then remove(ch, fodder) else ch.ids[#ch.ids + 1] = fodder.id end
        end
        g = single(ch, g)
        g.star = g.star + 1
        if g.heroId ~= 0 then ch.heroes[g.heroId] = true end
        ch.new[1] = g.id
        commit(ch)
        ok(name, { roleToy = record("toy", g) })
    end

    -- gives back the copies and the material that went into the stars
    function H.ProtoID_RebirthToy(p)
        local g = G().toy[tonumber(p.id)]
        if not g then return fail("ProtoID_RebirthToy") end
        local copies, spent, rewards = 0, {}, {}
        for star = 0, g.star - 1 do
            local c = cfg("BaseToyStar", g.toyId * 100 + star)
            copies = copies + (c and c.upLvItemCnt or 0)
            local ids, counts = api.split(c and c.materialId), api.split(c and c.materialCount)
            for i, id in ipairs(ids) do
                if id > 0 then spent[id] = (spent[id] or 0) + (counts[i] or 0) end
            end
        end
        for id, n in pairs(spent) do rewards[#rewards + 1] = { a = id, b = n } end
        local ch = change("toy")
        g.star = 0
        if g.heroId ~= 0 then ch.heroes[g.heroId] = true end
        if copies > 0 then
            local stack = stackOf("toy", g.toyId, g)
            if not stack then
                stack = addToy(g.toyId)
                stack.count = 0
            end
            stack.count = stack.count + copies
            ch.new[1] = stack.id
            if g.heroId == 0 then
                stack.count = stack.count + 1
                remove(ch, g)
            else
                ch.ids[1] = g.id
            end
        else
            ch.ids[1] = g.id
        end
        commit(ch)
        if #rewards > 0 then api.grant(rewards) end
        ok("ProtoID_RebirthToy", { toyId = g.toyId, backToyCnt = copies, rewardList = rewards })
    end

    -- "id#count,id#count"
    function H.ProtoID_BreakToy(p)
        local ids, sum, rewards = {}, {}, {}
        for id in tostring(p.toyIdList or ""):gmatch("(%d+)#%d+") do
            if G().toy[tonumber(id)] then ids[#ids + 1] = tonumber(id) end
        end
        local fine, list = pcall(ToyModel.GetBreakReward, ids)
        for _, r in pairs(fine and list or {}) do sum[r:BaseId()] = (sum[r:BaseId()] or 0) + r:Num() end
        for id, n in pairs(sum) do rewards[#rewards + 1] = { a = id, b = n } end
        for _, id in ipairs(ids) do G().toy[id] = nil end
        api.markDirty()
        api.grant(rewards)
        ok("ProtoID_BreakToy", { toyIdListStr = tostring(p.toyIdList or ""), resolveRewardList = rewards })
    end
    function H.ProtoID_AutoBreakToy() ok("ProtoID_AutoBreakToy", {}) end

    ---------------------------------------------------------------- dismissed heroes give gear back
    function api.undress(heroId)
        for _, kind in ipairs({ "rune", "equip", "toy" }) do
            local ch, any = change(kind), false
            for _, g in pairs(copyKeys(G()[kind])) do
                if g.heroId == heroId then
                    any = true
                    loosen(ch, g)
                end
            end
            if any then commit(ch) end
        end
    end

    api.onRequest[#api.onRequest + 1] = function(name)
        if name ~= "ProtoID_HeroBreak" and name ~= "ProtoID_HeroStarUp" then return end
        local heroes = api.save().heroes
        for _, kind in ipairs({ "rune", "equip", "toy" }) do
            local ch, any = change(kind), false
            for _, g in pairs(copyKeys(G()[kind])) do
                if g.heroId ~= 0 and not heroes[g.heroId] then
                    any = true
                    loosen(ch, g)
                end
            end
            if any then commit(ch) end
        end
    end
end
