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
    -- Heroes in a slot borrow the level of the fifth strongest hero. Once five heroes are level 240 the shared
    -- level can be raised further by itself ("high"): those five take the five extra slots and share it too.
    local HIGH_FROM = 240

    local function slotOf(heroId)
        for id, slot in pairs(state().slots) do
            if slot.heroId == heroId then return id end
        end
    end

    local function strongest()
        local list = {}
        for _, h in pairs(api.save().heroes) do list[#list + 1] = h end
        table.sort(list, function(a, b)
            if a.lv ~= b.lv then return a.lv > b.lv end
            if a.star ~= b.star then return a.star > b.star end
            return a.id < b.id
        end)
        return list
    end

    local function sharedLevel()
        local list = strongest()
        local h = list[math.min(#list, ResonanceModel.GetMaxNum())]
        return h and h.lv or 1
    end

    local function highRow() return cfg("BaseHonorResonance", 100000 + state().high.lv * 10 + state().high.small) end

    -- level shown, own level when the shown one is borrowed, and the BaseAttr row of a high level
    function api.heroLevel(h)
        if slotOf(h.id) then
            if state().high then
                local row = highRow()
                return state().high.lv, h.lv, row and row.attrId
            end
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

    local function countSlots()
        local n = 0
        for _ in pairs(state().slots) do n = n + 1 end
        return n
    end
    api.openSlots = countSlots

    function H.ProtoID_ResonanceUnlockPos(p)
        local id = tonumber(p.baseId)
        if not cfg("BaseGradeCrystal", id) then return fail("ProtoID_ResonanceUnlockPos") end
        state().slots[id] = state().slots[id] or { heroId = 0 }
        api.save().resonanceSlots = math.max(api.save().resonanceSlots or 0, countSlots())
        api.markDirty()
        ok("ProtoID_ResonanceUnlockPos", { roleResonateCrystal = crystal(id) })
    end

    function H.ProtoID_ResonanceCd(p)
        ok("ProtoID_ResonanceCd", { roleResonateCrystal = crystal(tonumber(p.baseId)) })
    end

    local function refreshSlotted(before, skipHeroId)
        if before and (state().high or sharedLevel() == before) then return end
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
        api.save().resonanceSlots = math.max(api.save().resonanceSlots or 0, countSlots())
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
        if api.save().unfixGear then api.undress(heroId) end       -- the player's choice in the window
        api.markDirty()
        refreshSlotted(before, heroId)
        ok("ProtoID_ResonanceDown", { roleResonateCrystal = crystal(id), roleHero = heroUpdate(heroId),
            changeRuneList = {}, changeEquipList = {} })
    end

    ------------------------------------------------------------ shared level above 240
    local function highRecord()
        local high = state().high or { lv = 0, small = 0 }
        return { lv = high.lv, arrayIndex = 0, smallGrade = high.small }
    end

    local function startHigh()
        if state().high or sharedLevel() < HIGH_FROM then return end
        local list = strongest()
        if #list < ResonanceModel.GetMaxNum() then return end
        state().high = { lv = HIGH_FROM, small = 0 }
        local places = ConfigMgr.Get(ConfigData.BaseGradeCrystal):GetCount()
        for i = 1, 5 do
            local old = slotOf(list[i].id)
            if old then state().slots[old].heroId = 0 end
            state().slots[places - 5 + i] = { heroId = list[i].id }
        end
        api.markDirty()
        H.ProtoID_GetResonanceInfo()
        H.ProtoID_ResonanceHigh()
        refreshSlotted()
        api.pushOpen()
    end
    api.onRequest[#api.onRequest + 1] = function(name)
        if name == "ProtoID_HeroLvUp" then startHigh() end
    end

    function H.ProtoID_ResonanceHigh() ok("ProtoID_ResonanceHigh", { roleHonorResonace = highRecord() }) end

    -- how far the high level goes: a start, more for every hero of enough stars, never past the game's last
    local function highTop()
        local rule, stars = cfg("BaseGameConfig", GameConfigModel.HighResona), 0
        for _, h in pairs(api.save().heroes) do if h.star >= rule.param1 then stars = stars + 1 end end
        return math.min(rule.param3 + rule.param2 * stars, rule.param4)
    end

    -- the high level to its next fifth, free
    function api.steppers.resonance()
        local high = state().high
        local to = high and api.nextMark(high.lv, 5, highTop())
        return to and { to = "Lv." .. to, go = function()
            high.lv, high.small = to, 0
            api.markDirty()
            refreshSlotted()
            ok("ProtoID_ResonanceHighUpLv", { roleHonorResonance = highRecord() })
        end }
    end

    function H.ProtoID_ResonanceHighUpLv()
        local high = state().high
        if not high then return fail("ProtoID_ResonanceHighUpLv") end
        if high.lv >= highTop() then return fail("ProtoID_ResonanceHighUpLv", "sudah maksimal") end
        local row = highRow()
        if not api.pay(row.materialId, row.materialCount) then return fail("ProtoID_ResonanceHighUpLv", "bahan kurang") end
        high.small = high.small + 1
        if high.small > 9 then high.lv, high.small = high.lv + 1, 0 end
        api.markDirty()
        refreshSlotted()
        ok("ProtoID_ResonanceHighUpLv", { roleHonorResonance = highRecord() })
    end

    ------------------------------------------------------------ trophy and gem: stats for every hero
    local function trophyLevel() return state().trophy or 1 end
    local function gemLevel() return state().gem or 0 end

    function H.ProtoID_GetResonanceTrophy()
        ok("ProtoID_GetResonanceTrophy", { lv = trophyLevel(), roleHonorEnergyList = {} })
    end

    function H.ProtoID_UpResonanceTrophy()
        local row = cfg("BaseHonorTrophy", 10000 + trophyLevel())
        if not cfg("BaseHonorTrophy", 10001 + trophyLevel()) then return fail("ProtoID_UpResonanceTrophy", "sudah maksimal") end
        if not api.pay(row.materialId, row.materialCount) then return fail("ProtoID_UpResonanceTrophy", "bahan kurang") end
        state().trophy = trophyLevel() + 1
        api.markDirty()
        api.event("institute")
        api.refreshHeroes()
        ok("ProtoID_UpResonanceTrophy", { lv = trophyLevel() })
    end

    function H.ProtoID_GetResonanceGem() ok("ProtoID_GetResonanceGem", { lv = gemLevel() }) end

    function H.ProtoID_UpResonanceGem(p)
        local up = 0
        for _ = 1, math.max(tonumber(p.num) or 1, 1) do
            local row = cfg("BaseHonorGem", 10000 + gemLevel())
            if not cfg("BaseHonorGem", 10001 + gemLevel()) or not api.pay(row.materialId, row.materialCount) then break end
            state().gem = gemLevel() + 1
            up = up + 1
        end
        if up == 0 then return fail("ProtoID_UpResonanceGem", "sudah maksimal") end
        api.markDirty()
        api.refreshHeroes()
        ok("ProtoID_UpResonanceGem", { lv = gemLevel() })
    end

    function H.ProtoID_UseResonanceEnergyList()
        ok("ProtoID_UseResonanceEnergyList", { roleHonorEnergyList = {}, itemId = 36, count = 0 })
    end

    ---------------------------------------------------------------- energy core
    -- the page finds a node by its position ("comCoreItem" .. value), so positions are sent; the save keeps row ids
    local function coreRecord()
        local core = state().core
        local active = {}
        for i in ipairs(core.active) do active[i] = i end
        return { roleCore = { id = api.ROLE_ID, coreLv = core.lv, activeCoreList = active } }
    end

    local function coreRow(lv, position) return cfg("BaseCore", (1000 + lv) * 10 + position) end

    function H.ProtoID_GetListRoleCore() ok("ProtoID_GetListRoleCore", coreRecord()) end

    -- "Activate All": every node left on this level that can be paid; five of them make the next level
    function H.ProtoID_ActivateCore()
        local core = state().core
        local first, lit = #core.active + 1, 0
        if first > 5 or not coreRow(core.lv, first) then return fail("ProtoID_ActivateCore", "sudah maksimal") end
        for position = first, 5 do
            local row = coreRow(core.lv, position)
            if not row or not api.pay(row.materialId, row.materialCount) then break end
            core.active[position] = row.id
            lit = lit + 1
        end
        if lit == 0 then return fail("ProtoID_ActivateCore", "bahan kurang") end
        if #core.active == 5 and coreRow(core.lv + 1, 1) then core.lv, core.active = core.lv + 1, {} end
        api.markDirty()
        api.event("honorCore", lit)
        api.refreshHeroes()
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
        api.refreshHeroes(camp)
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
        api.refreshHeroes(camp)
        ok("ProtoID_UpLeagueSkill", { roleLeague = league(camp) })
    end

    ------------------------------------------------------------ jumps to the next milestone, without materials
    -- the last level of a long table: the highest n for which has(n) is true, counted once
    local tops = {}
    local function topOf(key, has)
        if not tops[key] then
            local n = 0
            while has(n + 1) do n = n + 1 end
            tops[key] = n
        end
        return tops[key]
    end

    function api.steppers.faction(camp)
        if not camp or camp <= 0 then return nil end
        local _, l = league(camp)
        local most = topOf("faction" .. camp, function(n) return cfg("BaseLeagueUp", camp * 10000 + n) end)
        local mark = api.nextMark(l.lv, 50, most)
        return mark and { to = "Lv." .. mark, go = function() H.ProtoID_UpLeagueLevel({ camp = camp, nextLv = mark }) end }
    end

    -- every tier of a faction skill is a milestone of its own
    function api.steppers.factionSkill(camp, sort)
        if not camp or camp <= 0 or not sort then return nil end
        local _, l = league(camp)
        local nextLv = (l.skill[sort] or 0) + 1
        if not cfg("BaseLeagueSkill", camp * 10000 + sort * 100 + nextLv) then return nil end
        return { to = "Tier " .. nextLv, go = function() H.ProtoID_UpLeagueSkill({ camp = camp, skillSort = sort }) end }
    end

    -- the last level of the core counts as reached once all five of its nodes are lit
    function api.steppers.honorCore()
        local core = state().core
        local most = topOf("core", function(n) return coreRow(n, 1) end)
        local mark = api.nextMark(core.lv, 50, most)
        if not mark and #core.active < 5 then mark = most end
        return mark and { to = "Lv." .. mark, go = function()
            core.lv, core.active = mark, {}
            if mark == most then
                for position = 1, 5 do core.active[position] = coreRow(mark, position).id end
            end
            api.markDirty()
            api.refreshHeroes()
            ok("ProtoID_ActivateCore", coreRecord())
        end }
    end

    function api.steppers.honorEnhance()
        local most = topOf("trophy", function(n) return cfg("BaseHonorTrophy", 10000 + n) end)
        local mark = api.nextMark(trophyLevel(), 50, most)
        return mark and { to = "Lv." .. mark, go = function()
            state().trophy = mark
            api.markDirty()
            api.refreshHeroes()
            ok("ProtoID_UpResonanceTrophy", { lv = mark })
        end }
    end

    function api.steppers.honorCauldron()
        local most = topOf("gem", function(n) return cfg("BaseHonorGem", 10000 + n) end)
        local mark = api.nextMark(gemLevel(), 50, most)
        return mark and { to = "Lv." .. mark, go = function()
            state().gem = mark
            api.markDirty()
            api.refreshHeroes()
            ok("ProtoID_UpResonanceGem", { lv = mark })
        end }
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

    -- the last level the game allows; the table of levels goes on past it, and the potential page of a hero taken
    -- further stops with an error
    local function lastLevel(row)
        local kind = cfg("BasePotentialType", row.group)
        return kind and kind.levelMax or row.level
    end

    -- the current config row of every potential a hero has
    local function potentialRows(h)
        local mine = state().potential[h.id] or {}
        local out = {}
        for _, start in ipairs(startRows(h.baseId)) do
            local own = mine[start.sort] or {}
            -- a save may hold a level past the last one, from a build that went there: it counts as the last
            local level = math.min(own.level or 0, lastLevel(start))
            out[#out + 1] = { row = cfg("BasePotential", start.id + level) or start, own = own }
        end
        table.sort(out, function(a, b) return a.row.sort < b.row.sort end)
        return out
    end

    -- the skill picked, in the strength of the level reached, and its place in the list; the last but one digit tells
    -- which of the two paths of an awakening a skill belongs to
    local function chosenSkill(row, own)
        local first, place, n = 0, 1, 0
        for text in tostring(row.skills):gmatch("%d+") do
            local id = tonumber(text)
            n = n + 1
            if id == own.skill then return id, n end
            if n == 1 or own.skill and row.sort == 6 and math.floor(id / 10) == math.floor(own.skill / 10) then first, place = id, n end
        end
        return row.sort ~= 6 and own.skill or first, place
    end

    local function potentialRecord(heroId, row, own)
        return { id = heroId * 100 + row.sort, roleHeroId = heroId, sort = row.sort, skillsId = (chosenSkill(row, own)),
            changeSkillTimes = own.changes or 0 }
    end

    -- how far a hero is awakened: how often, the path chosen (1 or 2), and 1 when there is something to take back.
    -- Heroes of the higher grades come awakened once, and keep that.
    local function firstAwake(h) return cfg("BaseHero", h.baseId).quality1 <= 4 and 0 or 6 end
    -- for a hero that is not the player's own: awakened so often on that path, or forgotten again without `times`
    function api.awaken(h, times, path)
        local all = state().potential
        all[h.id] = nil
        for _, p in ipairs(times and potentialRows(h) or {}) do
            if p.row.sort == 6 then
                local level, last, skills = 0, nil, nil
                while true do
                    local row = cfg("BasePotential", p.row.id - p.row.level + level)
                    if not row or row.heroid ~= p.row.heroid or row.sort ~= 6 or row.wakeTimes > times then break end
                    last, level = level, level + 1
                    skills = api.split(row.skills)
                end
                if last then all[h.id] = { [6] = { level = last, skill = skills[path] } } end
            end
        end
    end

    function api.awakening(h)
        for _, p in ipairs(potentialRows(h)) do
            if p.row.sort == 6 then
                local _, place = chosenSkill(p.row, p.own)
                return p.row.wakeTimes, p.row.wakeTimes > 0 and place or 0, p.row.level > firstAwake(h) and 1 or 0
            end
        end
        return 0, 0, 0
    end

    -- everything to its last level; the path of an awakening and the skills that were picked stay
    function api.maxPotentials(h)
        local all = state().potential
        for _, p in ipairs(potentialRows(h)) do
            local level = p.row.level
            while level < lastLevel(p.row) do
                local row = cfg("BasePotential", p.row.id - p.row.level + level + 1)
                if not row or row.heroid ~= p.row.heroid or row.sort ~= p.row.sort then break end
                level = level + 1
            end
            all[h.id] = all[h.id] or {}
            local own = all[h.id][p.row.sort] or {}
            all[h.id][p.row.sort] = own
            own.level = level
        end
    end

    -- whether the game lets this hero's potentials (sorts 1 to 5) and awakening (sort 6) grow
    local function potentialOpen(h)
        local base = cfg("BaseHero", h.baseId)
        local rule = cfg("BaseGameConfig", GameConfigModel.Potential)
        local wake = cfg("BaseGameConfig", GameConfigModel.Awakening)
        local grow = RoleSystemOpenModel.CheckSystemOpenByType(RoleSystemOpenModel.BaseSystemType.PotentialSystem, false, false)
            and base.quality1 >= rule.param2 and h.star >= rule.param1
        local awake = RoleSystemOpenModel.CheckSystemOpenByType(RoleSystemOpenModel.BaseSystemType.Awakening, false, false)
            and base.quality1 >= wake.param2 and DataMgr.Get(PotentialSystemData):CheckAwakenOpen(base)
        return grow, awake
    end

    -- the next stage of what is open: each potential to its next fifth level, the awakening once more; nil at the last
    function api.potentialStep(h)
        local grow, awake = potentialOpen(h)
        local raise = {}
        for _, p in ipairs(potentialRows(h)) do
            local level, top, to = p.row.level, lastLevel(p.row), p.row.level
            local function at(n)
                local row = cfg("BasePotential", p.row.id - level + n)
                return row and row.heroid == p.row.heroid and row.sort == p.row.sort and row or nil
            end
            if p.row.sort == 6 and awake then
                while to < top and at(to + 1) and at(to + 1).wakeTimes <= p.row.wakeTimes + 1 do to = to + 1 end
            elseif p.row.sort ~= 6 and grow then
                local mark = math.min(top, (math.floor(level / 5) + 1) * 5)
                while to < mark and at(to + 1) do to = to + 1 end
            end
            if to > level then raise[p.row.sort] = to end
        end
        if not next(raise) then return nil end
        return function()
            local all = state().potential
            all[h.id] = all[h.id] or {}
            for sort, level in pairs(raise) do
                all[h.id][sort] = all[h.id][sort] or {}
                all[h.id][sort].level = level
            end
        end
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
        if not nextRow or nextRow.sort ~= row.sort or nextRow.heroid ~= row.heroid or row.level >= lastLevel(row) then
            return fail("ProtoID_PotentialUpStar", "sudah maksimal")
        end
        own.level = row.level + 1
        local choice = tonumber(p.awakeningSkill)
        if choice and choice > 0 then own.skill = choice end
        api.markDirty()
        -- the hero goes first: the client compares old and new power when the reply arrives
        ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = { api.heroRecord(h) } })
        ok("ProtoID_PotentialUpStar", { rolePotential = potentialRecord(h.id, nextRow, own),
            nextPotential = { id = nextRow.id }, backMaterialList = {}, roleRuneList = {}, roleEquipList = {},
            roleToyList = {} })
    end

    -- Awakening Reset: the level goes, everything it took comes back
    function H.ProtoID_AwakenHeroReturn(p)
        local h, row, own = potentialOf(tonumber(p.potentialId) or 0)
        local first = h and firstAwake(h)
        if not h or row.sort ~= 6 or row.level <= first then return fail("ProtoID_AwakenHeroReturn", "belum di-awaken") end
        local rule = cfg("BaseGameConfig", GameConfigModel.AwakenRetrun)
        local prices = api.split(rule.paramStr)
        if not api.pay(tostring(rule.param2), tostring(prices[row.wakeTimes + 1] or prices[#prices])) then
            return fail("ProtoID_AwakenHeroReturn", "item kurang")
        end
        local back, order = {}, {}
        for level = first + 1, row.level do
            local step = cfg("BasePotential", row.id - row.level + level)
            local ids, counts = api.split(step.materialId), api.split(step.materialCount)
            for i, id in ipairs(ids) do
                if id > 0 then
                    if not back[id] then order[#order + 1] = id end
                    back[id] = (back[id] or 0) + (counts[i] or 0)
                end
            end
        end
        local rewards = {}
        for i, id in ipairs(order) do rewards[i] = { a = id, b = back[id] } end
        own.level, own.skill, own.changes = first, nil, nil
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = { api.heroRecord(h) } })
        H.ProtoID_GetPotentialInfo({ heroId = h.id })
        ok("ProtoID_AwakenHeroReturn", { rewardList = rewards })
    end

    function H.ProtoID_PotentialChangeSkills(p)
        local h, row, own = potentialOf(tonumber(p.rolePotentialId) or 0)
        if not h then return fail("ProtoID_PotentialChangeSkills") end
        -- the first change is free, later ones cost diamonds (WndAwakenSkillSelect:RefreshCost)
        local rule = cfg("BaseGameConfig", GameConfigModel.AwakeningCost)
        local cost = math.min((own.changes or 0) * tonumber(rule.param2), tonumber(rule.param3))
        if cost > 0 and not api.pay(tostring(MONEY_TYPE.Diamond), tostring(cost)) then
            return fail("ProtoID_PotentialChangeSkills", "diamond kurang")
        end
        own.skill, own.changes = tonumber(p.skillsId), (own.changes or 0) + 1
        api.markDirty()
        ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = { api.heroRecord(h) } })
        ok("ProtoID_PotentialChangeSkills", { rolePotential = potentialRecord(h.id, row, own) })
    end

    -- potentials count from a certain star on; the sixth one (awakening) has its own rule
    local function workingPotentials(h)
        local out = {}
        local canGrow, canWake = potentialOpen(h)
        if not canGrow and not canWake then return out end
        for _, p in ipairs(potentialRows(h)) do
            local kind = cfg("BasePotentialType", p.row.group)
            local skill = potentialRecord(h.id, p.row, p.own).skillsId
            if p.row.sort == 6 then
                if canWake then
                    out[#out + 1] = { attr = p.row.attr, skill = p.row.wakeTimes >= 1 and skill or nil, paths = api.split(p.row.skills) }
                end
            elseif canGrow and kind then
                out[#out + 1] = kind.type == 1 and { attr = p.row.attr } or { skill = kind.type == 2 and skill or nil }
            end
        end
        return out
    end

    local function leagueSkills(camp, last)
        local out = {}
        for sort, lv in pairs((state().league[camp] or { skill = {} }).skill) do
            local row = lv > 0 and sort <= last and cfg("BaseLeagueSkill", camp * 10000 + sort * 100 + lv)
            if row and cfg("BaseSkills", row.skillId) then out[#out + 1] = row.skillId end
        end
        return out
    end

    api.skillSources[#api.skillSources + 1] = function(h)
        local out = leagueSkills(cfg("BaseHero", h.baseId).camp, 4)
        for _, p in ipairs(workingPotentials(h)) do out[#out + 1] = p.skill end
        return out
    end

    -- the skill of the path of its awakening that a hero did not choose, as strong as the chosen one
    function api.otherPath(h)
        for _, p in ipairs(workingPotentials(h)) do
            for _, id in ipairs(p.skill and p.paths or {}) do
                if id ~= p.skill then return id end
            end
        end
    end

    ---------------------------------------------------------------- hero stats
    api.accountSources[#api.accountSources + 1] = function(total)
        local core = state().core
        for lv = 1, core.lv do
            for position = 1, (lv < core.lv and 5 or #core.active) do
                local row = coreRow(lv, position)
                if row then addAttr(total, row.attrId1) end
            end
        end
        local trophy, gem = cfg("BaseHonorTrophy", 10000 + trophyLevel()), cfg("BaseHonorGem", 10000 + gemLevel())
        if trophy then addAttr(total, trophy.attrId, 1, RoleBuffModel.BuffType.ResonanceAttrUpPercent) end
        if gem then
            addAttr(total, gem.attrId)
            addAttr(total, gem.extraAttrId)
        end
    end

    api.statSources[#api.statSources + 1] = function(h, total)
        local BUFF, base = RoleBuffModel.BuffType, cfg("BaseHero", h.baseId)
        local function strength(skillId)
            local skill = cfg("BaseSkills", skillId)
            if not skill then return end
            total.powerInit = (total.powerInit or 0) + skill.power
            return skill.powerPercent / 10000
        end
        for _, p in ipairs(workingPotentials(h)) do
            addAttr(total, p.attr)
            if p.skill then total.powerPercentEnd = (total.powerPercentEnd or 0) + (strength(p.skill) or 0) end
        end
        local l = state().league[base.camp]
        local row = cfg("BaseLeagueUp", base.camp * 10000 + (l and l.lv or 0))
        if row then addAttr(total, row.attrId, 1, BUFF.ElementAttrUpPercent) end
        for _, id in ipairs(leagueSkills(base.camp, 4)) do strength(id) end
        -- the game looks these up by profession, not by camp
        for _, id in ipairs(leagueSkills(base.profession, 3)) do
            total.powerPercentEnd = (total.powerPercentEnd or 0) + cfg("BaseSkills", id).powerPercent / 10000
        end
    end
end
