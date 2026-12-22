-- Builds the battle the game asks for: the player's team against the stage monsters.
return function(api)
    local ok, cfg = api.ok, api.cfg
    local DefineEnum = require("Battle/DefineEnum")

    local function builder() return DataMgr.Get(BattleData) end

    -- state(heroId) may give the hero's left life (0-10000) and energy; 0 leaves the hero out
    local function teamUnits(teamType, zoneType, list, state)
        local S = api.save()
        local f = S.formations[teamType]
        if not f or not tostring(f.heroListStr):find("%d") then f = S.formations[100] end
        for id, pos in string.gmatch(tostring(f and f.heroListStr or ""), "(%d+),(%d+)") do
            local h = S.heroes[tonumber(id)]
            local r = h and api.heroRecord(h)
            local life, energy = 10000, 0
            if state then life, energy = state(tonumber(id)) end
            if r and life > 0 then
                local u = builder():HeroCfgToHeroInfo(h.baseId, 1, tonumber(pos),
                    { hp = math.max(math.floor(r.hp * life / 10000), 1), maxHp = r.hp, atk = r.atk, def = r.def }, false,
                    { r.skill1, r.skill2, r.skill3, r.skill4 })
                u.objType, u.star, u.level = DefineEnum.EUnitType.Hero, h.star, r.level or h.lv
                u.m_soleId, u.angry = h.id, energy
                u.objId, u.waveNum, u.realWaveNum, u.isPos, u.iType = #list + 1, 1, 1, 0, zoneType
                list[#list + 1] = u
            end
        end
    end

    -- the commander's vehicle, or a placeholder before the vehicle is unlocked
    local function leaderUnit(zoneType, list)
        local unit
        if RoleSystemOpenModel.CheckSystemOpenByType(106, false, false) then
            local fine, heroId = pcall(CarrierModel.GetCarrierSkin_HeroId)
            if fine and heroId and cfg("BaseHero", heroId) then
                local me = api.carrierRecord and api.carrierRecord() or {}
                local stats = (me.atk or 0) > 0 and { hp = me.hp, maxHp = me.hp, atk = me.atk, def = me.def }
                unit = builder():HeroCfgToHeroInfo(heroId, 1, 6, stats or nil)
                unit.objType = DefineEnum.EUnitType.Carrier
            end
        end
        unit = unit or { id = 0, side = 1, clientPos = 6, objType = DefineEnum.EUnitType.NoCarrier,
            isFighting = false, speed = LEADER_SPEED * 0.01, attrInfo = {}, skillIds = {} }
        unit.objId, unit.waveNum, unit.realWaveNum, unit.isPos, unit.iType = #list + 1, 1, 1, 0, zoneType
        list[#list + 1] = unit
    end

    local function monsterUnit(heroId, quality, form, pos)
        local u = builder():HeroCfgToHeroInfo(heroId, 2, pos)
        local boss = quality == DefineEnum.EMonsterQuality.Boss
        local a = u.attrInfo
        local hp = math.floor((a.hp or 0) * (form.hpParam or 1) * (boss and form.bossparam or 1))
        a.hp, a.maxHp = math.max(hp, 1), math.max(hp, 1)
        a.atk = math.floor((a.atk or 0) * (form.atkParam or 1) * (boss and form.atkBossParam or 1))
        a.def = math.floor((a.def or 0) * (form.defParam or 1) * (boss and form.defBossParam or 1))
        a.crit, a.defCrit = form.crit or 0, form.critDefense or 0
        a.dodge, a.hit = form.doge or 0, form.hit or 0
        u.monsterType, u.objType = quality, DefineEnum.EUnitType.Hero
        return u
    end

    -- same layout as the game's own test battles: one group per refresh point
    local function monsters(zone, list, formation)
        for k, id in ipairs(formation and { formation } or StringUtils.SplitToNumber(zone.refreshLogic, "#")) do
            local spawn, formationId, count = nil, id, nil
            if zone.type == 2 or zone.type == 3 then
                spawn = cfg("BaseMonsterrefresh", id)
                formationId, count = spawn and spawn.monsterFormation or 0, spawn and spawn.monsterNum
            end
            local form = formationId > 0 and cfg("BaseMonsterFormation", formationId)
            if form then
                local slots = MonsterModel.GetMonsterInfo(formationId, true)
                for i = 1, (count or #slots) do
                    local slot = slots[(i - 1) % math.max(#slots, 1) + 1]
                    if not slot or not cfg("BaseHero", slot.id) then break end
                    local u = monsterUnit(slot.id, slot.quality, form, slot.clientPos)
                    u.objId, u.iType = #list + 1, zone.type
                    u.waveNum, u.realWaveNum = spawn and spawn.belongId or 1, spawn and k or 1
                    u.isPos = spawn and spawn.refreshType == 2 and 1 or 0
                    if spawn then
                        local scope = tonumber(tostring(spawn.refreshScopeParam):match("^[%d%.]+")) or 0
                        local function jitter()
                            if u.isPos ~= 1 then return 0 end
                            return (math.random() * 2 - 1) * scope
                        end
                        u.posX, u.posY = (tonumber(spawn.posX) or 0) + jitter(), (tonumber(spawn.posY) or 0) + jitter()
                    end
                    list[#list + 1] = u
                end
            end
        end
    end

    -- rough strength of one side, only used to decide a skipped fight
    local function strength(list, side)
        local hp, atk = 0, 0
        for _, u in ipairs(list) do
            if u.side == side and u.attrInfo and u.isFighting ~= false then
                hp, atk = hp + (u.attrInfo.hp or 0), atk + (u.attrInfo.atk or 0)
            end
        end
        return math.sqrt(hp) * math.sqrt(atk)
    end

    local lastFight

    function api.skipResult(fightType)
        local fight = lastFight
        lastFight = nil
        return fight ~= nil and fight.fightType == fightType and fight.stronger
    end

    -- the skip button: the stronger team wins at once
    function api.H.ProtoID_SkipBattle(p)
        local fight = lastFight
        if not fight or tonumber(p.bfId) ~= fight.fightType or not api.battles[fight.fightType] then
            api.send("ProtoID_SkipBattle", 0, { msg = "" })
            return
        end
        lastFight = nil
        api.battles[fight.fightType]({ fightType = fight.fightType, skipped = true }, fight.stronger)
    end

    -- one battle request per round; the game starts fighting when the last round arrives
    -- zoneId and teamType may be lists, one entry per round
    -- opts: buffs = battle-wide skill ids, state = left life of each hero, enemyFormation = other enemies on this map,
    -- enemyLife = life the enemies start with (0-10000)
    function api.startBattle(fightType, zoneId, teamType, opts)
        opts = opts or {}
        local zoneIds = type(zoneId) == "table" and zoneId or { zoneId }
        local teams = type(teamType) == "table" and teamType or { teamType or 100 }
        local zones = {}
        for i, id in ipairs(zoneIds) do
            zones[i] = cfg("BaseInstanceZone", id)
            if not zones[i] then
                api.olog("no battle zone " .. tostring(id))
                return false
            end
        end
        local mine, theirs = 0, 0
        for i, zone in ipairs(zones) do
            local list = {}
            teamUnits(teams[i] or teams[1], zone.type, list, opts.state)
            leaderUnit(zone.type, list)
            monsters(zone, list, opts.enemyFormation)
            for _, u in ipairs(list) do
                if opts.enemyLife and u.side == 2 and u.attrInfo.hp then
                    u.attrInfo.hp = math.max(math.floor(u.attrInfo.maxHp * opts.enemyLife / 10000), 1)
                end
            end
            mine, theirs = mine + strength(list, 1), theirs + strength(list, 2)
            ok("ProtoID_GoToBattle", { battleHeros = list, formationId = zoneIds[i], fightType = fightType,
                index = i, maxIndex = #zones, bfId = fightType, isBack = 0, battleVerify = 0, battleVerifyLog = 0,
                formationBuffList = opts.buffs or {} })
        end
        lastFight = { fightType = fightType, stronger = mine >= theirs }
        return true
    end
end
