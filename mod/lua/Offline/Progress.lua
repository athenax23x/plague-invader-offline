-- Account and hero progression: resonance slots, energy core, element leagues, potential.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg

    local function state()
        local S = api.save()
        if not S.progress then
            S.progress = { slots = {}, core = { lv = 1, active = {} }, league = {}, potential = {} }
            for i = 1, 6 do S.progress.slots[i] = { heroId = 0 } end
        end
        return S.progress
    end

    local function fail(name, msg) send(name, 0, { msg = msg or "tidak bisa" }) end

    local function rows(name)
        local data = ConfigMgr.Get(ConfigData[name])
        local i, n = 0, data:GetCount()
        return function()
            i = i + 1
            if i <= n then return data:GetByIndex(i) end
        end
    end

    local addAttr = api.addAttr

    ---------------------------------------------------------------- resonance
    -- slotted heroes borrow the level of the sixth strongest hero outside the slots
    local function slotOf(heroId)
        for id, slot in pairs(state().slots) do
            if slot.heroId == heroId then return id end
        end
    end

    local function sharedLevel()
        local levels, inSlot = {}, {}
        for _, slot in pairs(state().slots) do inSlot[slot.heroId] = true end
        for id, h in pairs(api.save().heroes) do
            if not inSlot[id] then levels[#levels + 1] = h.lv end
        end
        table.sort(levels, function(a, b) return a > b end)
        return levels[math.min(#levels, 6)] or 1
    end

    function api.heroLevel(h)
        if slotOf(h.id) then
            local shared = sharedLevel()
            if shared > h.lv then return shared, h.lv end
        end
        return h.lv, 0
    end

    local function crystal(id)
        local slot = state().slots[id]
        return { id = id, heroId = slot and slot.heroId or 0, unlock = slot ~= nil, coldEndTime = 0 }
    end

    local function heroUpdate(heroId)
        local h = api.save().heroes[heroId]
        return h and api.heroRecord(h)
    end

    function H.ProtoID_GetResonanceInfo()
        local list = {}
        for row in rows("BaseGradeCrystal") do list[#list + 1] = crystal(row.id) end
        ok("ProtoID_GetResonanceInfo", { roleResonateCrystalList = list })
    end

    function H.ProtoID_ResonanceUnlockPos(p)
        local id = tonumber(p.baseId)
        if not cfg("BaseGradeCrystal", id) then return fail("ProtoID_ResonanceUnlockPos") end
        state().slots[id] = state().slots[id] or { heroId = 0 }
        api.markDirty()
        ok("ProtoID_ResonanceUnlockPos", { roleResonateCrystal = crystal(id) })
    end

    function H.ProtoID_ResonanceCd(p)
        ok("ProtoID_ResonanceCd", { roleResonateCrystal = crystal(tonumber(p.baseId)) })
    end

    local function refreshSlotted(before, skipHeroId)
        local after = sharedLevel()
        if after == before then return end
        local list, heroes = {}, api.save().heroes
        for _, slot in pairs(state().slots) do
            if slot.heroId ~= 0 and slot.heroId ~= skipHeroId and heroes[slot.heroId] then
                list[#list + 1] = api.heroRecord(heroes[slot.heroId])
            end
        end
        if #list > 0 then ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = list }) end
    end

    function H.ProtoID_ResonanceUp(p)
        local id, heroId = tonumber(p.baseId), tonumber(p.heroId)
        local slot = state().slots[id]
        if not slot or not api.save().heroes[heroId] then return fail("ProtoID_ResonanceUp") end
        local before = sharedLevel()
        local old = slotOf(heroId)
        if old then state().slots[old].heroId = 0 end
        slot.heroId = heroId
        api.save().resonanceSlots = math.max(api.save().resonanceSlots or 0, 1)
        api.markDirty()
        refreshSlotted(before, heroId)
        ok("ProtoID_ResonanceUp", { roleResonateCrystal = crystal(id), roleHero = heroUpdate(heroId) })
    end

    function H.ProtoID_ResonanceDown(p)
        local id = tonumber(p.baseId)
        local slot = state().slots[id]
        if not slot or slot.heroId == 0 then return fail("ProtoID_ResonanceDown") end
        local before = sharedLevel()
        local heroId = slot.heroId
        slot.heroId = 0
        api.markDirty()
        refreshSlotted(before, heroId)
        ok("ProtoID_ResonanceDown", { roleResonateCrystal = crystal(id), roleHero = heroUpdate(heroId),
            changeRuneList = {}, changeEquipList = {} })
    end

    local high = { lv = 0, arrayIndex = 0, smallGrade = 0 }
    function H.ProtoID_ResonanceHigh() ok("ProtoID_ResonanceHigh", { roleHonorResonace = high }) end
    function H.ProtoID_GetResonanceTrophy()
        ok("ProtoID_GetResonanceTrophy", { lv = 0, roleHonorEnergyList = {} })
    end
    function H.ProtoID_GetResonanceGem() ok("ProtoID_GetResonanceGem", { lv = 0 }) end
    function H.ProtoID_UseResonanceEnergyList()
        ok("ProtoID_UseResonanceEnergyList", { roleHonorEnergyList = {} })
    end

    ---------------------------------------------------------------- energy core
    local function coreRecord()
        local core = state().core
        local active = {}
        for i, id in ipairs(core.active) do active[i] = id end
        return { roleCore = { id = api.ROLE_ID, coreLv = core.lv, activeCoreList = active } }
    end

    local function coreRow(lv, position) return cfg("BaseCore", (1000 + lv) * 10 + position) end

    function H.ProtoID_GetListRoleCore() ok("ProtoID_GetListRoleCore", coreRecord()) end

    function H.ProtoID_ActivateCore()
        local core = state().core
        local position = #core.active + 1
        local row = position <= 5 and coreRow(core.lv, position)
        if not row then return fail("ProtoID_ActivateCore", "sudah maksimal") end
        core.active[position] = row.id
        if position == 5 and coreRow(core.lv + 1, 1) then core.lv, core.active = core.lv + 1, {} end
        api.markDirty()
        ok("ProtoID_ActivateCore", coreRecord())
    end

    ---------------------------------------------------------------- element leagues
    local camps
    local function campList()
        if not camps then
            camps = {}
            local seen = {}
            for row in rows("BaseLeagueUp") do
                if not seen[row.camp] then
                    seen[row.camp] = true
                    camps[#camps + 1] = row.camp
                end
            end
        end
        return camps
    end

    local function league(camp)
        local l = state().league[camp]
        if not l then
            l = { lv = 0, skill = {} }
            state().league[camp] = l
        end
        local r = { id = camp, camp = camp, campLv = l.lv }
        for i = 1, 6 do r["skill" .. i .. "Lv"] = l.skill[i] or 0 end
        return r, l
    end

    function H.ProtoID_RoleLeagueList()
        local list = {}
        for _, camp in ipairs(campList()) do list[#list + 1] = league(camp) end
        ok("ProtoID_RoleLeagueList", { roleLeagueList = list })
    end

    function H.ProtoID_UpLeagueLevel(p)
        local camp = tonumber(p.camp)
        if not camp or camp <= 0 then return fail("ProtoID_UpLeagueLevel") end
        local _, l = league(camp)
        local nextLv = tonumber(p.nextLv) or l.lv + 1
        if nextLv <= l.lv or not cfg("BaseLeagueUp", camp * 10000 + nextLv) then
            return fail("ProtoID_UpLeagueLevel", "sudah maksimal")
        end
        l.lv = nextLv
        api.markDirty()
        api.event("faction")
        ok("ProtoID_UpLeagueLevel", { roleLeague = league(camp) })
    end

    function H.ProtoID_UpLeagueSkill(p)
        local camp, sort = tonumber(p.camp), tonumber(p.skillSort)
        if not camp or camp <= 0 or not sort or sort < 1 or sort > 6 then
            return fail("ProtoID_UpLeagueSkill")
        end
        local _, l = league(camp)
        local nextLv = (l.skill[sort] or 0) + 1
        if not cfg("BaseLeagueSkill", camp * 10000 + sort * 100 + nextLv) then
            return fail("ProtoID_UpLeagueSkill", "sudah maksimal")
        end
        l.skill[sort] = nextLv
        api.markDirty()
        ok("ProtoID_UpLeagueSkill", { roleLeague = league(camp) })
    end

    ---------------------------------------------------------------- potential
    local byHero
    local function startRows(baseId)
        if not byHero then
            byHero = {}
            for row in rows("BasePotential") do
                if row.level == 0 then
                    byHero[row.heroid] = byHero[row.heroid] or {}
                    table.insert(byHero[row.heroid], row)
                end
            end
        end
        return byHero[baseId] or {}
    end

    -- the current config row of every potential a hero has
    local function potentialRows(h)
        local mine = state().potential[h.id] or {}
        local out = {}
        for _, start in ipairs(startRows(h.baseId)) do
            local own = mine[start.sort] or {}
            out[#out + 1] = { row = cfg("BasePotential", start.id + (own.level or 0)) or start, own = own }
        end
        table.sort(out, function(a, b) return a.row.sort < b.row.sort end)
        return out
    end

    local function potentialRecord(heroId, row, own)
        return { id = heroId * 100 + row.sort, roleHeroId = heroId, sort = row.sort,
            skillsId = own.skill or tonumber(tostring(row.skills):match("%d+")) or 0 }
    end

    local function potentialInfo(heroId)
        local h = api.save().heroes[heroId]
        local base, mine = {}, {}
        if h then
            for _, p in ipairs(potentialRows(h)) do
                base[#base + 1] = p.row.id
                mine[#mine + 1] = potentialRecord(heroId, p.row, p.own)
            end
        end
        return base, mine
    end

    function H.ProtoID_GetPotentialInfo(p)
        local heroId = tonumber(p.heroId)
        local base, mine = potentialInfo(heroId)
        ok("ProtoID_GetPotentialInfo", { heroId = heroId, basePotentialIdList = base, rolePotentialList = mine })
    end

    function H.ProtoID_GetPotentialListInfo(p)
        local allBase, allMine = {}, {}
        for text in tostring(p.heroIdStr or ""):gmatch("%d+") do
            local base, mine = potentialInfo(tonumber(text))
            if #mine > 0 then allBase[#allBase + 1], allMine[#allMine + 1] = base, mine end
        end
        ok("ProtoID_GetPotentialListInfo", { allBasePotentialId = allBase, allRolePotential = allMine })
    end

    local function potentialOf(id)
        local heroId, sort = math.floor(id / 100), id % 100
        local h = api.save().heroes[heroId]
        for _, p in ipairs(h and potentialRows(h) or {}) do
            if p.row.sort == sort then
                state().potential[heroId] = state().potential[heroId] or {}
                state().potential[heroId][sort] = state().potential[heroId][sort] or { level = 0 }
                return h, p.row, state().potential[heroId][sort]
            end
        end
    end

    function H.ProtoID_PotentialUpStar(p)
        local h, row, own = potentialOf(tonumber(p.potentialId) or 0)
        local nextRow = h and cfg("BasePotential", row.id + 1)
        if not nextRow or nextRow.sort ~= row.sort or nextRow.heroid ~= row.heroid then
            return fail("ProtoID_PotentialUpStar", "sudah maksimal")
        end
        own.level = (own.level or 0) + 1
        local choice = tonumber(p.awakeningSkill)
        if choice and choice > 0 then own.skill = choice end
        api.markDirty()
        -- the hero goes first: the client compares old and new power when the reply arrives
        ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = { api.heroRecord(h) } })
        ok("ProtoID_PotentialUpStar", { rolePotential = potentialRecord(h.id, nextRow, own),
            nextPotential = { id = nextRow.id }, backMaterialList = {}, roleRuneList = {}, roleEquipList = {},
            roleToyList = {} })
    end

    function H.ProtoID_PotentialChangeSkills(p)
        local h, row, own = potentialOf(tonumber(p.rolePotentialId) or 0)
        if not h then return fail("ProtoID_PotentialChangeSkills") end
        own.skill = tonumber(p.skillsId)
        api.markDirty()
        ok("ProtoID_PotentialChangeSkills", { rolePotential = potentialRecord(h.id, row, own) })
    end

    ---------------------------------------------------------------- hero stats
    api.statSources[#api.statSources + 1] = function(h, total)
        local core = state().core
        for lv = 1, core.lv do
            for position = 1, (lv < core.lv and 5 or #core.active) do
                local row = coreRow(lv, position)
                if row then
                    addAttr(total, row.attrId1)
                    addAttr(total, row.attrId2)
                end
            end
        end
        for _, p in ipairs(potentialRows(h)) do addAttr(total, p.row.attr) end
        local base = cfg("BaseHero", h.baseId)
        local l = base and state().league[base.camp]
        local row = l and cfg("BaseLeagueUp", base.camp * 10000 + l.lv)
        if row then addAttr(total, row.attrId) end
    end
end
