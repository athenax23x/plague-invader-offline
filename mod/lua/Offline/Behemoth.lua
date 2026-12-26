-- Titan Behemoths: collecting them, raising stars, skills, their place in every team and the Behemoth Factory.
-- Also which vehicle stands in which team, for the modes that fight with three teams.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local ATTACK = FORMATION_LOG_TYPE.Attack
    local HIVE = BattleType.Camp97Tower                       -- its three teams have fields of their own
    local WEAR = CarrierModel.SkinPartStatus.wear

    -- S.behemoth = { own = { [2002] = { star, count = spare copies, skill = { ["6"] = choice from 0 } } },
    --   teams = { ["100"] = 2002 }, skins = { ["130"] = 100002 }, factory = { ["50101"] = { cost, free, day } } }
    local function data()
        local S = api.save()
        if not S.behemoth then
            -- the game gives the first one away when the feature opens
            local first = cfg("BaseItem", (cfg("BaseGameConfig", 218) or {}).param1)
            local id = first and first.effectValue1 or TiTanMonsterModel.DefaultFormationMonsterId
            S.behemoth = { own = { [id] = { star = 1, count = 0, skill = {} } }, teams = { [tostring(ATTACK)] = id },
                skins = {}, factory = {} }
            api.markDirty()
        end
        return S.behemoth
    end

    -- a whole number from 0 up, or nil
    local function number(value)
        local n = tonumber(value)
        return n and n >= 0 and n == math.floor(n) and n or nil
    end

    ------------------------------------------------------------ what a behemoth can do
    local function skillRows(id, wanted)
        local list, rows = {}, ConfigMgr.Get(ConfigData.BaseTitanMonsterSkills)
        for i = 1, rows:GetCount() do
            local row = rows:GetByIndex(i)
            if row and row.monsterId == id and (row.skillsType == 3) == (wanted == 3) then list[#list + 1] = row end
        end
        table.sort(list, function(a, b) return a.sort < b.sort end)
        return list
    end

    local function reached(id, star, wanted)
        local sort = 0
        for _, row in ipairs(skillRows(id, wanted)) do if row.needStar <= star then sort = math.max(sort, row.sort) end end
        return sort
    end

    local function record(id, power)
        local own, choices = data().own[id], {}
        for _, row in ipairs(skillRows(id, 1)) do
            if row.skillsType == 2 and row.needStar <= own.star then
                choices[#choices + 1] = row.sort .. ":" .. (own.skill[tostring(row.sort)] or 0) .. ",0"
            end
        end
        return { id = id, star = own.star, count = own.count, type2Skills = table.concat(choices, ";"),
            type12SkillsSort = reached(id, own.star, 1), type3SkillsSort = reached(id, own.star, 3), power = power or 0 }
    end

    -- the game's formula leaves out what a collectible gives to Behemoths
    local plainAttr = TiTanMonsterModel.GetMonsterAttr
    TiTanMonsterModel.GetMonsterAttr = function(...)
        local total = plainAttr(...)
        for _, r in ipairs(api.buffParts()) do
            local part = cfg("BaseBuffPart", r.id)
            local attr = part.type == BUFFPART_TYPE.carrier_monster_2 and cfg("BaseAttr", part.param1)
            if attr then total:AddCfgAttr(attr) end
        end
        return total
    end

    -- the game's own formula, on an entity of its own so that the page still sees what changed
    local function values(id)
        local twin = BigMonsterEntity.New()
        twin:InitEntity(id)
        local real, best = TiTanMonsterModel.GetBigMonsterEntity, TiTanMonsterModel.TopHeroAttr
        TiTanMonsterModel.GetBigMonsterEntity = function(asked) return asked == id and twin or real(asked) end
        TiTanMonsterModel.TopHeroAttr = {}
        local good, result = pcall(function()
            twin:RefreshEntity(record(id))
            return { hp = twin:Hp(), atk = twin:Atk(), def = twin:Def(), power = twin:Power() }
        end)
        TiTanMonsterModel.GetBigMonsterEntity, TiTanMonsterModel.TopHeroAttr = real, best
        if good then return result end
        api.olog("behemoth stats: " .. tostring(result))
        return { hp = 0, atk = 0, def = 0, power = 0 }
    end

    local function full(id) return record(id, values(id).power) end

    -- of skills of the same kind only the highest one works; with every, all that could be chosen in its place come too,
    -- and every passive (they have no kind)
    local function skills(id, every)
        local own, base, list = data().own[id], cfg("BaseHero", id), {}
        local best, order = {}, {}
        local function add(skillId)
            local skill = cfg("BaseSkills", tonumber(skillId))
            if not skill then return end
            local kind = every and skill.skillTag == 0 and skill.id or skill.skillTag
            if not best[kind] then order[#order + 1] = kind end
            if not best[kind] or skill.skillLevel > best[kind].skillLevel then best[kind] = skill end
        end
        add(base.attackSkillId)
        for _, row in ipairs(skillRows(id, 1)) do
            if row.needStar <= own.star then
                add(api.split(row.skills)[row.skillsType == 1 and 1 or (own.skill[tostring(row.sort)] or 0) + 1])
            end
        end
        local aura
        for _, row in ipairs(skillRows(id, 3)) do if row.needStar <= own.star then aura = row.skills end end
        add(aura)
        for _, kind in ipairs(order) do list[#list + 1] = best[kind].id end
        for _, row in ipairs(every and skillRows(id, 1) or {}) do
            local chosen = row.skillsType == 2 and row.needStar <= own.star and api.split(row.skills)[(own.skill[tostring(row.sort)] or 0) + 1]
            for _, skillId in ipairs(chosen and api.split(row.skills) or {}) do
                if skillId ~= chosen then list[#list + 1] = skillId end
            end
        end
        return list
    end

    ------------------------------------------------------------ collecting and raising
    local function give(base, count)
        local own, id = data().own, base.effectValue1
        if not cfg("BaseTitanMonsterAttr", 1) or not cfg("BaseHero", id) then return end
        local new = not own[id]
        if new then own[id], count = { star = 1, count = 0, skill = {} }, count - 1 end
        own[id].count = own[id].count + count
        api.markDirty()
        ok("ProtoID_MonsterInfoUpdate", { type = 2, roleTitanMonsterList = { full(id) } })
    end
    api.grantByType[ITEM_TYPE.CarrierMonster] = give

    function H.ProtoID_GetAllMonsterInfo()
        local list = {}
        for id in pairs(data().own) do list[#list + 1] = record(id) end
        ok("ProtoID_GetAllMonsterInfo", { roleTitanMonsterList = list })
    end

    function H.ProtoID_CarrierMonsterUpgradeStar(p)
        local id = tonumber(p.monsterId)
        local own = data().own[id]
        local most = (cfg("BaseGameConfig", 214) or {}).param1 or 1000
        local row = own and TiTanMonsterModel.GetMonsterBaseLevel(id, own.star)
        local cost = row and api.split(row.costNum)[1] or 1          -- always copies of itself
        if not own or own.star >= most or not row or own.count < cost then
            return api.refuse("ProtoID_CarrierMonsterUpgradeStar", "bahan belum cukup")
        end
        own.count, own.star = own.count - cost, own.star + 1
        api.markDirty()
        local opened = {}
        for _, wanted in ipairs({ 3, 1 }) do
            for _, skill in ipairs(skillRows(id, wanted)) do
                if skill.needStar == own.star then opened[#opened + 1] = skill.skillsType end
            end
        end
        ok("ProtoID_CarrierMonsterUpgradeStar", { roleTitanMonster = full(id), skillsTypeList = opened })
    end

    -- to the next star that unlocks a skill, or to the last star, without copies
    function api.steppers.behemoth(id)
        local own = data().own[id]
        if not own then return nil end
        local most = (cfg("BaseGameConfig", 214) or {}).param1 or 1000
        local mark
        for _, wanted in ipairs({ 3, 1 }) do
            for _, skill in ipairs(skillRows(id, wanted)) do
                if skill.needStar > own.star and skill.needStar <= most and (not mark or skill.needStar < mark) then
                    mark = skill.needStar
                end
            end
        end
        if not mark and own.star < most then mark = most end
        return mark and { to = "Lv." .. mark, go = function()
            local from, opened = own.star, {}
            own.star = mark
            api.markDirty()
            for _, wanted in ipairs({ 3, 1 }) do
                for _, skill in ipairs(skillRows(id, wanted)) do
                    if skill.needStar > from and skill.needStar <= mark then opened[#opened + 1] = skill.skillsType end
                end
            end
            ok("ProtoID_CarrierMonsterUpgradeStar", { roleTitanMonster = full(id), skillsTypeList = opened })
        end }
    end

    function H.ProtoID_CarrierMonsterSkillChange(p)
        local id, sort, index = tonumber(p.monsterId), tonumber(p.sort), number(p.index)
        local own, row = data().own[id], nil
        for _, r in ipairs(own and skillRows(id, 1) or {}) do if r.sort == sort then row = r end end
        if not row or row.skillsType ~= 2 or row.needStar > own.star or not index or not api.split(row.skills)[index + 1] then
            return api.refuse("ProtoID_CarrierMonsterSkillChange", "skill belum terbuka")
        end
        own.skill[tostring(sort)] = index
        api.markDirty()
        ok("ProtoID_CarrierMonsterSkillChange", { roleTitanMonster = full(id) })
    end

    ------------------------------------------------------------ their places in the teams
    -- every formation type of a mode with several teams -> { mode, number of the team }
    local placeOf = {}
    for mode, types in pairs(BattleTypeAssociationFormationType) do
        for team, kind in ipairs(types) do placeOf[kind] = { mode = mode, team = team } end
    end
    for kind = FORMATION_LOG_TYPE.CampTowerCamp1_1, FORMATION_LOG_TYPE.CampTowerCamp5_3 do
        placeOf[kind] = { mode = HIVE, team = (kind - FORMATION_LOG_TYPE.CampTowerCamp1_1) % 3 + 1 }
    end
    local function keyOf(kind)
        local place = placeOf[tonumber(kind)]
        return tostring(place and BattleTypeAssociationFormationType[place.mode][place.team] or ATTACK)
    end

    local function titanOf(kind)
        local d = data()
        local id = d.teams[keyOf(kind)] or 0
        return d.own[id] and id or 0
    end

    -- unless the player says otherwise the first team drives the vehicle that is in use, the others the plain one
    local function skinOf(kind)
        local place, skins = placeOf[tonumber(kind)], (api.save().carrier or {}).skins or {}
        if not place then return CarrierModel.GetCarrier_SkinId() end
        local id = data().skins[keyOf(kind)]
        if id and (skins[id] or id == CarrierFormationModel.DefaultSkinId) then return id end
        return place.team == 1 and CarrierModel.GetCarrier_SkinId() or CarrierFormationModel.DefaultSkinId
    end
    local function skinRecord(kind)
        local id = skinOf(kind)
        local own, row = ((api.save().carrier or {}).skins or {})[id], cfg("BaseCarrierSkin", id)
        local worn = own and row and row.partsId > 0 and own.partId == row.partsId and own.partStatus == WEAR
        return { skinId = id, partId = worn and own.partId or 0 }
    end

    local function hive(one) return one(FORMATION_LOG_TYPE.CampTowerCamp1_1), one(FORMATION_LOG_TYPE.CampTowerCamp1_2),
        one(FORMATION_LOG_TYPE.CampTowerCamp1_3) end
    local function teamList(one)
        local list = {}
        for mode, types in pairs(BattleTypeAssociationFormationType) do
            for _, kind in ipairs(mode ~= HIVE and types or {}) do list[#list + 1] = { a = kind, b = one(kind) } end
        end
        table.sort(list, function(a, b) return a.a < b.a end)
        return list
    end

    function H.ProtoID_CarrierMonsterFormationInfo()
        local list = teamList(titanOf)
        table.insert(list, 1, { a = ATTACK, b = titanOf(ATTACK) })
        local one, two, three = hive(titanOf)
        ok("ProtoID_CarrierMonsterFormationInfo", { type = 1, formationTitanList = list, insectTitan1 = one, insectTitan2 = two,
            insectTitan3 = three })
    end
    function H.ProtoID_MultipleTeamsCarrierSkin()
        local one, two, three = hive(skinRecord)
        ok("ProtoID_MultipleTeamsCarrierSkin", { type = 1, formationSkinList = teamList(skinRecord), insectSkin1 = one,
            insectSkin2 = two, insectSkin3 = three })
    end

    -- puts one thing into each named team; nobody stands in two teams of a mode
    local function place(p, wanted, hiveTeams, hiveWanted, target, allowed, free)
        local kinds, ids = p[wanted[1]] or {}, p[wanted[2]] or {}
        if tonumber(p.battleType) == HIVE then
            kinds, ids = {}, p[hiveWanted] or {}
            for i, team in ipairs(p[hiveTeams] or {}) do
                kinds[i] = (BattleTypeAssociationFormationType[HIVE] or {})[tonumber(team)]
            end
        end
        local changed = {}
        for i, kind in ipairs(kinds) do
            local id, spot = tonumber(ids[i]) or 0, placeOf[tonumber(kind)]
            if not (allowed(id) or id == free) or not spot and tonumber(kind) ~= ATTACK then return false end
            changed[keyOf(kind)] = id
        end
        if not next(changed) then return false end
        for key, id in pairs(changed) do
            local spot = placeOf[tonumber(key)]
            for team, kind in ipairs(spot and BattleTypeAssociationFormationType[spot.mode] or {}) do
                if id ~= free and team ~= spot.team and target[tostring(kind)] == id then target[tostring(kind)] = free end
            end
        end
        for key, id in pairs(changed) do target[key] = id end
        api.markDirty()
        return true
    end

    function H.ProtoID_SetCarrierMonsterFormation(p)
        local d = data()
        if not place(p, { "formationTypeList", "titanList" }, "insectTeamIdList", "insectTitanList", d.teams,
            function(id) return d.own[id] ~= nil end, 0) then
            return api.refuse("ProtoID_SetCarrierMonsterFormation", "titan belum dimiliki")
        end
        ok("ProtoID_SetCarrierMonsterFormation", {})
        H.ProtoID_CarrierMonsterFormationInfo()
    end

    function H.ProtoID_MultipleTeamsDressCarrierSkin(p)
        local skins = (api.save().carrier or {}).skins or {}
        if not place(p, { "formationTypeList", "skinIdList" }, "insectTeamIdList", "insectSkinIdList", data().skins,
            function(id) return skins[id] ~= nil end, CarrierFormationModel.DefaultSkinId) then
            return api.refuse("ProtoID_MultipleTeamsDressCarrierSkin", "kendaraan belum dimiliki")
        end
        ok("ProtoID_MultipleTeamsDressCarrierSkin", {})
        H.ProtoID_MultipleTeamsCarrierSkin()
    end

    ------------------------------------------------------------ in a fight
    -- the behemoth that stands behind a team, or nil: its number, stats, skills and when it can be called
    function api.behemothFor(fightType, teamType)
        if not RoleSystemOpenModel.CheckSystemOpenByType(RoleSystemOpenModel.BaseSystemType.CarrierMonster, false, false)
            or not BattleFormationModel.CheckBattleTypeMonster(fightType) then return nil end
        local id = titanOf(teamType)
        if id == 0 then return nil end
        local v = values(id)
        if v.hp <= 0 then return nil end
        -- the passives of star 100 (can be summoned at once) and star 1000 (25 % more damage, 25 % less taken) are only
        -- a text in the game's tables
        local star = data().own[id].star
        local most = star >= 1000 and 2500 or 0
        return { id = id, star = star, stats = { hp = math.floor(v.hp), maxHp = math.floor(v.hp),
            atk = math.floor(v.atk), def = math.floor(v.def), pDamageAdd = most, pDamageReduce = most }, skills = skills(id, true),
            wait = star >= 100 and 0 or (cfg("BaseGameConfig", 1004) or {}).param2 or 5000 }
    end
    local function open()
        return RoleSystemOpenModel.CheckSystemOpenByType(RoleSystemOpenModel.BaseSystemType.CarrierMonster, false, false)
    end

    -- what the behemoth of a team adds to the team's power
    function api.behemothPower(teamType)
        local id = titanOf(teamType)
        return open() and id ~= 0 and math.floor(values(id).power) or 0
    end

    -- A behemoth for a computer opponent: as many stars as the player's best, the same heroes behind it, its strength
    -- times share.
    function api.rivalBehemoth(fightType, id, share)
        if not open() or not BattleFormationModel.CheckBattleTypeMonster(fightType) then return nil end
        local own, star = data().own, 1
        local before = own[id]
        for _, one in pairs(own) do star = math.max(star, one.star) end
        own[id] = { star = star, count = 0, skill = {} }          -- only while its stats and skills are worked out
        local good, v, list = pcall(function() return values(id), skills(id) end)
        own[id] = before
        if not good or v.hp <= 0 then
            if not good then api.olog("opponent's behemoth: " .. tostring(v)) end
            return nil
        end
        local function part(n) return math.floor(n * (share or 1)) end
        return { id = id, star = star, stats = { hp = part(v.hp), maxHp = part(v.hp), atk = part(v.atk), def = part(v.def) },
            skills = list, wait = (cfg("BaseGameConfig", 1004) or {}).param2 or 5000 }
    end

    -- the vehicle of a team of a mode with several teams, or nil when the one in use drives
    function api.vehicleFor(teamType)
        if not placeOf[tonumber(teamType)] or not CarrierFormationModel.CheckCarrierSkinIsOpen() then return nil end
        return skinRecord(teamType)
    end

    ------------------------------------------------------------ Behemoth Factory
    local SHARDS = 10                                         -- shards in one prize
    local function machine(id)
        local row = cfg("BaseRecruit", tonumber(id))
        if not row or row.case ~= 501 then return nil end
        local all, key = data().factory, tostring(row.funcType)
        all[key] = all[key] or { cost = 0, free = 0 }
        local own, today = all[key], os.date("%Y%m%d")
        if api.newDay(own.day, today) then own.day, own.free = today, 0 end
        return row, own, DataMgr.Get(MonsterFactoryData):GetInjectionCfg()[row.funcType]
    end
    local function charge(row, own) return { id = row.funcType, costNum = own.cost, useFreeTimes = own.free } end

    function H.ProtoID_MonsterFactroyInfo(p)
        local row, own = machine(p.baseId)
        if not row then return api.refuse("ProtoID_MonsterFactroyInfo", "") end
        ok("ProtoID_MonsterFactroyInfo", { monsterCharge = charge(row, own) })
    end

    -- count 0 is the free one of the day
    function H.ProtoID_MonsterFactroyInjection(p)
        local row, own, rule = machine(p.baseId)
        local times = number(p.count) or -1
        local need = row and row.coinNum - own.cost or 0
        local free = row and times == 0 and own.free < rule.freeTime
        times = math.min(times, row and math.ceil(need / rule.costNum) or 0)
        if not row or need <= 0 or not free and (times < 1 or not api.pay(row.coinType, times * rule.costNum)) then
            return api.refuse("ProtoID_MonsterFactroyInjection", "bahan belum cukup")
        end
        if free then own.free, own.cost = own.free + 1, own.cost + rule.progress_add
        else own.cost = own.cost + times * rule.costNum end
        own.cost = math.min(own.cost, row.coinNum)
        api.markDirty()
        ok("ProtoID_MonsterFactroyInjection", { roleTitanMonsterCharge = charge(row, own) })
    end

    -- one prize by the chances the game shows to the player
    local function prize(row)
        local text, list, total = (cfg("BaseGameConfig", row.funcType == 50101 and 216 or 217) or {}).paramStr or "", {}, 0
        for item, chance in text:gmatch("(%d+)#(%d+)") do
            total = total + tonumber(chance)
            list[#list + 1] = { item = tonumber(item), chance = tonumber(chance) }
        end
        -- the second table names one behemoth's shards twice and leaves out the last one
        if #list == 6 and list[5].item == list[6].item then list[6].item = list[5].item + 1 end
        local roll = math.random(math.max(total, 1))
        for _, one in ipairs(list) do
            roll = roll - one.chance
            if roll <= 0 then return one.item end
        end
    end

    function H.ProtoID_MonsterFactroyDraw(p)
        local row, own = machine(p.baseId)
        if not row or own.cost < row.coinNum then return api.refuse("ProtoID_MonsterFactroyDraw", "belum penuh") end
        own.cost = own.cost - row.coinNum
        local rewards, big = api.giftRewards(row.fixGift), {}
        for _ = 1, row.time do
            local item = prize(row)
            local base = item and cfg("BaseItem", item)
            if base then
                local whole = base.type == ITEM_TYPE.CarrierMonster
                rewards[#rewards + 1] = { a = item, b = whole and 1 or SHARDS }
                if whole then big[#big + 1] = item end
            end
        end
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_MonsterFactroyDraw", { monsterCharge = charge(row, own), rewards = rewards, monsterList = big, itemId = 0 })
    end

    -- the stats need the heroes, so the list at login goes out without them and is completed once everything is there
    api.onEnterGame[#api.onEnterGame + 1] = function()
        H.ProtoID_GetAllMonsterInfo()
        H.ProtoID_CarrierMonsterFormationInfo()
        H.ProtoID_MultipleTeamsCarrierSkin()
    end
end
