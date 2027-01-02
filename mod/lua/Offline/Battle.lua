-- Builds the battle the game asks for: the player's team against the stage monsters.
return function(api)
    local ok, cfg = api.ok, api.cfg
    local DefineEnum = require("Battle/DefineEnum")

    local function builder() return DataMgr.Get(BattleData) end

    -- crit, dodge, damage bonuses ... from gear and progress: BaseAttr column -> name in a fight
    local SPECIAL = { crit = "crit", defCrit = "defCrit", critDamage = "critDamageOffset", hit = "hit", dodge = "dodge",
        pDamageAdd = "pDamageAdd", pDamageReduce = "pDamageReduce", sDamageAdd = "sDamageAdd", sDamageReduce = "sDamageReduce",
        recoveryRate = "recoveryRate", recoveryCutRate = "recoveryCutRate", penetra = "penetra", penetrability = "penetrability",
        atkSpeedpct = "atkSpeedpct", ignDefpct = "baseIgnoreDef", atkErpct = "atkErpct", pveDamageAdd = "pvDamageAdd",
        pveDamageReduce = "pvDamageReduce", pvpDamageAdd = "pvDamageAdd", pvpDamageReduce = "pvDamageReduce", parry = "parryProValue", rout = "routProValue", exDamageAdd = "exDamageAdd",
        exDamageReduce = "exDamageReduce", exrecoveryRate = "exrecoveryRate" }
    -- pvp: against heroes; of the PvP and the PvE bonus only the one for this kind of fight counts
    local function addSpecials(u, total, pvp)
        for column, name in pairs(SPECIAL) do
            local value = (total[column] or 0) + (total.special[column] or 0)
            if value ~= 0 and column:sub(1, 3) ~= (pvp and "pve" or "pvp") then u.attrInfo[name] = (u.attrInfo[name] or 0) + value end
        end
        for name, value in pairs(total.special.fight or {}) do u.attrInfo[name] = (u.attrInfo[name] or 0) + value end
        u.spec = total.special.spec                                  -- Mastery.lua; Brain.lua: how it moves
        u.atkSpeed = (u.atkSpeed or 0) + (total.AtkSpeed or 0) + (total.special.AtkSpeed or 0)
    end

    -- state(heroId) may give the hero's left life (0-10000) and energy; 0 leaves the hero out
    -- reserve: heroes who wait outside, there may be none
    local function heroUnit(h, pos, zoneType, list, pvp, life, energy)
        local r = api.heroRecord(h)
        if not r then return end
        local skills = { r.skill1, r.skill2, r.skill3, r.skill4 }
        for _, skillId in ipairs(api.extraSkills(h)) do skills[#skills + 1] = skillId end
        skills[#skills + 1] = api.otherPath(h)       -- the player's heroes fight with both, Light and Dark
        local u = builder():HeroCfgToHeroInfo(h.baseId, 1, pos,
            { hp = math.max(math.floor(r.hp * life / 10000), 1), maxHp = r.hp, atk = r.atk, def = r.def }, false, skills)
        addSpecials(u, api.heroTotal(h), pvp)
        u.objType, u.star, u.level = DefineEnum.EUnitType.Hero, h.star, r.level or h.lv
        u.m_soleId, u.angry = h.id, energy
        u.m_awakeningTimes, u.m_awakeningSkill = r.awakeningTimes, r.awakeningSkill
        u.objId, u.waveNum, u.realWaveNum, u.isPos, u.iType = #list + 1, 1, 1, 0, zoneType
        list[#list + 1] = u
    end

    local function teamUnits(teamType, zoneType, list, pvp, state, reserve)
        local S = api.save()
        local f = S.formations[teamType]
        if reserve and not f then return end
        if not reserve and not f or not reserve and not tostring(f.heroListStr):find("%d") then f = S.formations[100] end
        for id, pos in string.gmatch(tostring(f and f.heroListStr or ""), "(%d+),(%d+)") do
            local h = S.heroes[tonumber(id)]
            local life, energy = 10000, 0
            if state then life, energy = state(tonumber(id)) end
            if h and life > 0 then heroUnit(h, tonumber(pos), zoneType, list, pvp, life, energy) end
        end
    end

    -- the commander's vehicle, or a placeholder before the vehicle is unlocked
    local function leaderUnit(zoneType, list, teamType)
        local unit
        if teamType and RoleSystemOpenModel.CheckSystemOpenByType(106, false, false) then
            local own = api.vehicleFor(teamType)         -- modes with several teams have a vehicle in each
            local fine, heroId = pcall(CarrierModel.GetCarrierSkin_HeroId, own and own.skinId, own and own.partId)
            if fine and heroId and cfg("BaseHero", heroId) then
                local me = api.carrierRecord and api.carrierRecord() or {}
                local stats = (me.atk or 0) > 0 and { hp = me.hp, maxHp = me.hp, atk = me.atk, def = me.def }
                unit = builder():HeroCfgToHeroInfo(heroId, 1, 6, stats or nil, nil, api.coreSkills())
                unit.objType = DefineEnum.EUnitType.Carrier
            end
        end
        unit = unit or { id = 0, side = 1, clientPos = 6, objType = DefineEnum.EUnitType.NoCarrier,
            isFighting = false, speed = LEADER_SPEED * 0.01, attrInfo = {}, skillIds = {} }
        unit.objId, unit.waveNum, unit.realWaveNum, unit.isPos, unit.iType = #list + 1, 1, 1, 0, zoneType
        list[#list + 1] = unit
    end

    -- the Titan Behemoth behind the team; it joins when the player calls it, or by itself on auto
    local function behemothUnit(own, side, zoneType, list)
        if not own then return end
        local u = builder():HeroCfgToHeroInfo(own.id, side, 7, own.stats, false, own.skills)
        table.remove(u.skillIds, 1)                      -- the plain attack is among the skills already
        u.objType, u.star, u.level, u.titanBehemothTime = DefineEnum.EUnitType.Behemoth, own.star, own.star, own.wait
        u.objId, u.waveNum, u.realWaveNum, u.isPos, u.iType = #list + 1, 1, 1, 0, zoneType
        list[#list + 1] = u
    end

    -- a team from Bots.lua, one fighter each; share is its part of the strength of the player's own team
    local function rivalUnits(team, zoneType, list, pvp, side)
        for _, m in ipairs(team) do
            local r = m.record
            local skills = { r.skill1, r.skill2, r.skill3, r.skill4 }
            for _, skillId in ipairs(m.skills) do skills[#skills + 1] = skillId end
            local u = builder():HeroCfgToHeroInfo(m.hero.baseId, side or 2, m.pos, { hp = r.hp, maxHp = r.hp, atk = r.atk, def = r.def },
                false, skills)
            addSpecials(u, m.total, pvp)
            u.objType, u.star, u.level = DefineEnum.EUnitType.Hero, m.hero.star, r.heroLv or m.hero.lv
            u.m_awakeningTimes, u.m_awakeningSkill = r.awakeningTimes, r.awakeningSkill
            u.objId, u.waveNum, u.realWaveNum, u.isPos, u.iType = #list + 1, 1, 1, 0, zoneType
            list[#list + 1] = u
        end
    end

    -- the opponent's vehicle and Behemoth: they come with their strength already and are not fitted with the heroes
    local function rivalExtras(team, fightType, zoneType, list, share)
        local extras = api.rivalExtras and api.rivalExtras(team, fightType, share) or {}
        local own = extras.vehicle
        if own then
            local r = own.record
            local u = builder():HeroCfgToHeroInfo(own.heroId, 2, 6, { hp = r.hp, maxHp = r.hp, atk = r.atk, def = r.def }, nil,
                api.coreSkills())
            u.objType = DefineEnum.EUnitType.Carrier
            u.objId, u.waveNum, u.realWaveNum, u.isPos, u.iType = #list + 1, 1, 1, 0, zoneType
            list[#list + 1] = u
        end
        behemothUnit(extras.behemoth, 2, zoneType, list)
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
    local function strength(list, side, heroesOnly)
        local hp, atk = 0, 0
        for _, u in ipairs(list) do
            if u.side == side and u.attrInfo and u.isFighting ~= false and u.objType ~= DefineEnum.EUnitType.Behemoth
                and (not heroesOnly or u.objType == DefineEnum.EUnitType.Hero) then
                hp, atk = hp + (u.attrInfo.hp or 0), atk + (u.attrInfo.atk or 0)
            end
        end
        return math.sqrt(hp) * math.sqrt(atk)
    end

    -- where the battle engine reads a stat bonus (1/10000); attack, defence and life are multiplied instead
    local STAT = { [1005] = "atkSpeedpct", [2001] = "critOffset", [2004] = "critDamageOffset", [2005] = "finalDamage",
        [2006] = "finalImmuneDamage", [2008] = "recoveryRate", [2011] = "recoveryCutRate", [2012] = "suckBloodValue" }
    local TIMES = { [1001] = { "atk" }, [1002] = { "def" }, [1003] = { "hp", "maxHp" } }
    local ULTIMATE = 105

    local function strengthen(info, row, times)
        local percent, stat = (row.percent or 0) * times, tonumber(row.tParam2)
        if (row.percentMax or 0) > 0 then percent = math.min(percent, row.percentMax) end
        -- a bonus for ultimates only is worth about half as much on all damage
        if row.buffType == ULTIMATE then percent = math.floor(percent / 2) end
        for _, name in ipairs(TIMES[stat] or {}) do
            info[name] = math.floor((info[name] or 0) * (1 + percent / 10000))
        end
        if STAT[stat] then info[STAT[stat]] = (info[STAT[stat]] or 0) + percent end
    end

    -- What picked buffs do in a fight. owned: { id = BaseBuff id, wins = fights won since, later = buffs taken after it }.
    -- Returns the battle-wide skills, and a function that adds the stat bonuses to the player's heroes.
    function api.fightBuffs(owned)
        local skills, bonuses, shards, double = {}, {}, {}, nil
        for _, have in ipairs(owned) do
            local buff = cfg("BaseBuff", have.id)
            for partId in string.gmatch(tostring(buff and buff.itemList or ""), "%d+") do
                local part = cfg("BaseBuffPart", tonumber(partId))
                local skill = part and cfg("BaseSkills", part.param1)
                if not skill then api.olog("buff without a skill: " .. tostring(have.id))
                elseif part.type == 1003 then double = skill.id
                elseif part.type == 1100 and part.param2 == 3 then shards[#shards + 1] = skill.id
                elseif skill.skillType == 101 or skill.skillType == 102 then skills[#skills + 1] = skill.id
                else
                    local times = part.param2 == 1 and (have.wins or 0) or part.param2 == 2 and (have.later or 0) or 1
                    bonuses[#bonuses + 1] = { part = part, skill = skill, times = times }
                end
            end
        end
        -- gene fragments work by how many there are; the doubling buff has its own scale and counts as one more
        for i = 1, #shards + (double and 1 or 0) do skills[#skills + 1] = double or shards[i] end

        return skills, function(list)
            local heroes = {}
            for _, u in ipairs(list) do
                if u.side == 1 and u.objType == DefineEnum.EUnitType.Hero then heroes[#heroes + 1] = u end
            end
            for _, bonus in ipairs(bonuses) do
                local part, times, everyone = bonus.part, bonus.times, bonus.part.type == 1002
                if everyone then
                    times = 0
                    for _, u in ipairs(heroes) do if u.camp == part.camp then times = times + 1 end end
                end
                for buffId in string.gmatch(times > 0 and tostring(bonus.skill.buffs) or "", "%d+") do
                    local row = cfg("BaseSkillBuff", tonumber(buffId))
                    for _, u in ipairs(row and heroes or {}) do
                        if everyone or ((part.camp == 0 or part.camp == u.camp)
                            and (part.profession == 0 or part.profession == u.profession)) then
                            strengthen(u.attrInfo, row, times)
                        end
                    end
                end
            end
        end
    end

    -- account bonuses for one kind of fight only (Subscribe Perks); their second kind is the number of the fight
    local STATS = { atk = { "atk" }, def = { "def" }, hp = { "hp", "maxHp" } }
    local function modeBonuses(fightType, list)
        for _, owned in ipairs(api.buffParts()) do
            local part = cfg("BaseBuffPart", owned.id)
            local who = part.type == RoleBuffModel.BuffType.Attr and DefineEnum.EUnitType.Hero
                or part.type == RoleBuffModel.BuffType.LeaderAttr and DefineEnum.EUnitType.Carrier
            local bonus = who and part.subType > 0 and part.subType == fightType and cfg("BaseAttr", part.param1)
            for _, u in ipairs(bonus and list or {}) do
                for column, names in pairs(u.side == 1 and u.objType == who and STATS or {}) do
                    for _, name in ipairs(names) do
                        local value = u.attrInfo[name]
                        if value then u.attrInfo[name] = math.floor(value * (1 + bonus[column .. "R1"] / 10000)) end
                    end
                end
            end
        end
    end

    -- A line-up counts as much as its value. In a fight between heroes a part that is missing costs life and attack:
    -- someone in front (Armed), a healer (Support), two others who do the damage. Heroes of one faction get the bonus
    -- the formation screen shows, which the game's own server gave to the fight. Teams the player cannot choose stay.
    local TANK, HEALER, MISSING = 1, 4, 0.05          -- professions, and what each missing part costs
    local function heroesOf(list, side)
        local out = {}
        for _, u in ipairs(list) do
            if u.side == side and u.objType == DefineEnum.EUnitType.Hero then out[#out + 1] = u end
        end
        return out
    end

    -- heroes: anything with profession and camp
    function api.lineup(heroes)
        local tank, healer, others, camps = false, false, 0, {}
        for i, u in ipairs(heroes) do
            if u.profession == TANK then tank = true elseif u.profession == HEALER then healer = true else others = others + 1 end
            camps[i] = { camp = u.camp }
        end
        local lack = {}
        if not tank then lack[#lack + 1] = "Tank" end
        if not healer then lack[#lack + 1] = "Healer" end
        if others < 2 then lack[#lack + 1] = "Penyerang" end
        -- life and attack as numbers, what the faction does besides them as the game's own skills
        local active, values = BattleFormationModel.GetActiveFormationBuffInfo(camps)
        local skills = {}
        if active.baseCfg then
            local shown = {}
            for id in tostring(active.baseCfg.attrShow):gmatch("%d+") do shown[id] = true end
            for id in tostring(active.baseCfg.skillId):gmatch("%d+") do
                if not shown[id] then skills[#skills + 1] = tonumber(id) end
            end
        end
        return { lack = lack, faction = (values[1] and values[1].value or 0) / 10000, skills = skills }
    end

    -- in a fight between heroes the whole team is meant: the opponent's heroes are as strong as the player's team with
    -- its vehicle, so the player's vehicle gets the same
    local function teamOf(list, side)
        local out = {}
        for _, u in ipairs(list) do
            if u.side == side and u.objType ~= DefineEnum.EUnitType.Behemoth then out[#out + 1] = u end
        end
        return out
    end

    local function scale(heroes, factor)
        for _, u in ipairs(heroes) do
            for _, name in ipairs({ "hp", "maxHp", "atk" }) do
                if u.attrInfo[name] then u.attrInfo[name] = math.max(math.floor(u.attrInfo[name] * factor), 1) end
            end
        end
    end

    local function described(made)
        local text = #made.lack == 0 and "role lengkap"
            or "tanpa " .. table.concat(made.lack, " & ") .. " (-" .. math.floor(MISSING * #made.lack * 100 + 0.5) .. "%)"
        return text .. ", fraksi +" .. math.floor(made.faction * 100 + 0.5) .. "%"
    end

    -- Puts the line-ups of one round into effect. Returns the skills the game gives the player's side, and in a fight
    -- between heroes a line that says what both teams brought.
    local function lineups(list, reserve, versus)
        local mine = api.lineup(heroesOf(list, 1))
        if not versus then
            scale(heroesOf(list, 1), 1 + mine.faction)
            scale(heroesOf(reserve, 1), 1 + mine.faction)
            return mine.skills
        end
        local factor = (1 + mine.faction) * (1 - MISSING * #mine.lack)
        scale(teamOf(list, 1), factor)
        scale(teamOf(reserve, 1), factor)
        local theirs = api.lineup(heroesOf(list, 2))
        local theirsFactor = (1 + theirs.faction) * (1 - MISSING * #theirs.lack)
        scale(heroesOf(list, 2), theirsFactor)
        -- Build 21.4: the rival's sixth hero gets the same team factor its five get, as the player's does
        scale(heroesOf(reserve, 2), theirsFactor)
        local rivalTeam = heroesOf(list, 2)
        for _, u in ipairs(heroesOf(reserve, 2)) do rivalTeam[#rivalTeam + 1] = u end
        -- the game plays the faction's skills for the player only: what they add to damage is put on the opponents
        for _, skillId in ipairs(theirs.skills) do
            for buffId in tostring((cfg("BaseSkills", skillId) or {}).buffs or ""):gmatch("%d+") do
                local row = cfg("BaseSkillBuff", tonumber(buffId))
                for _, u in ipairs(row and STAT[tonumber(row.tParam2)] and rivalTeam or {}) do
                    strengthen(u.attrInfo, row, 1)
                end
            end
        end
        return mine.skills, "Tim kamu: " .. described(mine) .. "\nLawan: " .. described(theirs)
    end

    local lastFight

    -- Every fight gets its own number: closing the result screen throws away all data of the old number,
    -- and by then the next fight has already been sent. Small numbers are taken by the game itself.
    local lastId = 100000

    function api.fightId(fightType)
        return lastFight and lastFight.fightType == fightType and lastFight.id or nil
    end

    -- What the game needs to show the rounds of a fight against another player: who won each one, what every fighter did and
    -- how much life is left. Rounds that were not fought: isWin says who won, nil gives them to the stronger team.
    local report
    function api.fightReport(fightType, target, isWin)
        if not report or report.fightType ~= fightType then return {} end
        local records, stats, list = DataMgr.Get(BattleRecordData), DataMgr.Get(BattleStatisticsData), {}
        for i, round in ipairs(report.rounds) do
            local seen = records:GetClientReport(report.id, i)
            local result = tonumber(seen.iResult)
            local fought = result ~= nil
            if not fought then
                local won = isWin
                if won == nil then won = round.stronger end
                result = won and 1 or 0
            end
            local lines, life = {}, {}
            for _, u in ipairs(round.units) do
                if u.objId and u.attrInfo.hp then
                    local r = seen[u.objId]
                    local function value(name) return r and math.abs(tonumber(r[name](r)) or 0) or 0 end
                    local taken, left = value("GetTakeDamage"), 1
                    if r and r:GetIsDead() == true or not fought and (u.side == 1) ~= (result == 1) then left = 0
                    else left = math.max(math.min(1 - (taken - value("GetCure")) / math.max(u.attrInfo.maxHp or 1, 1), 1), 0.05) end
                    lines[#lines + 1] = string.format('{"objId":%d,"hurtValue":%.0f,"mustKillHurtValue":%.0f,"beHurtValue":%.0f,"cureValue":%.0f,"hp":%.0f}',
                        u.objId, value("GetDamage"), value("SkillDamage"), taken, value("GetCure"), left * (u.attrInfo.maxHp or 1))
                    life[#life + 1] = string.format("%d:%.4f", u.objId, left)
                end
            end
            local text = "[" .. table.concat(lines, ",") .. "]"
            stats:SaveHeroData(report.id, round.units, i, result)
            stats:SaveDatabyIndex(report.id, i, text, target)
            list[i] = { bfId = report.id, index = i, result = result, battleHeros = round.units, statistics = text,
                hpInfo = table.concat(life, ","), targetRoleObj = target, fightType = fightType }
        end
        return list
    end

    function api.skipResult(fightType)
        local fight = lastFight
        lastFight = nil
        return fight ~= nil and fight.fightType == fightType and fight.stronger
    end

    -- true while the running fight is one between heroes: both sides have a vehicle, and neither decides it by falling
    function api.heroesDecide(bfid)
        return report ~= nil and report.id == bfid
    end

    -- true while the running fight is one the strengths do not give to the player in every round
    function api.skipUnsure(bfid)
        return lastFight ~= nil and lastFight.id == bfid and not lastFight.sure
    end

    -- the skip button: the stronger team wins at once
    function api.H.ProtoID_SkipBattle(p)
        local fight = lastFight
        if not fight or tonumber(p.bfId) ~= fight.id or not api.battles[fight.fightType] then
            api.send("ProtoID_SkipBattle", 0, { msg = "" })
            return
        end
        lastFight = nil
        api.battles[fight.fightType]({ fightType = fight.fightType, skipped = true }, fight.stronger)
    end

    -- Effects that only add to a stat (skill type 100: from watches, armour sets, the potential skill, faction skills,
    -- collectibles) were counted into the hero by the original server: the engine has no such skill type and never runs
    -- them. Nor can they run as battle buffs, because of the engine's bonuses of this kind only the highest one is kept,
    -- whatever it adds to.
    -- Super Vampirism and Super Bloodthirst also carry a triggered part that their text does not mention: 10% more leech for
    -- five seconds the first time life runs low, and twice the leech on the first crit. A skill of its own, of the type the
    -- engine runs for a hero from the start of a fight, brings that part alone.
    local TRIGGERED = { [4883] = "488302", [4913] = "491302" }        -- skill -> its triggered buff
    local TRIGGER_ID = 9000000                                      -- + skill
    api.onEnterGame[#api.onEnterGame + 1] = function()              -- a change of language loads the tables again
        for skillId, buff in pairs(TRIGGERED) do
            local row = cfg("BaseSkills", skillId)
            api.addRow("BaseSkills", TRIGGER_ID + skillId, { name = row.name, skillDes = row.skillDes, skillIcon = row.skillIcon,
                skillTarget = row.skillTarget, skillType = 3, buffs = buff })
        end
    end
    local MORE_STAT = { [2009] = "pDamageReduce", [2021] = "restraintCorrect", [2022] = "defRestraintCorrect", [2023] = "suckCritBloodValue",
        [2015] = "baseIgnoreDef", [2024] = "shieldCorrect", [2032] = "toShieldCorrect" }                                          -- not among the picked buffs' stats
    local skillStats = {}                     -- skill id -> the bonuses it adds
    local function statsOf(skillId)
        local rows = skillStats[skillId]
        if not rows then
            rows = {}
            local skill = cfg("BaseSkills", skillId)
            for buffId in tostring(skill and skill.skillType == 100 and skill.buffs or ""):gmatch("%d+") do
                local row = cfg("BaseSkillBuff", tonumber(buffId))
                if row and (row.buffType == 100 or row.buffType == ULTIMATE) then rows[#rows + 1] = row end
            end
            skillStats[skillId] = rows
        end
        return rows
    end
    local function addSkillStats(list, behemoth)
        local function add(u, skillIds)
            for _, skillId in ipairs(skillIds) do
                for _, row in ipairs(statsOf(skillId)) do
                    local name = MORE_STAT[tonumber(row.tParam2)]
                    if name then u.attrInfo[name] = (u.attrInfo[name] or 0) + row.percent
                    else strengthen(u.attrInfo, row, 1) end
                end
            end
        end
        for _, u in ipairs(list) do
            if u.objType == DefineEnum.EUnitType.Hero then
                add(u, u.skillIds or {})
                local skills = {}                -- a new list: the fighters keep theirs for the next round
                for _, id in ipairs(u.skillIds or {}) do skills[#skills + 1] = id end
                for id in pairs(TRIGGERED) do
                    for _, own in ipairs(u.skillIds or {}) do
                        if own == id then skills[#skills + 1] = TRIGGER_ID + id break end
                    end
                end
                u.skillIds = skills
                -- King Kong's aura is of this kind: for the Armed heroes of the player
                if behemoth and u.side == 1 and u.profession == TANK then add(u, behemoth.skills) end
            end
        end
    end

    -- faction skills for the whole team (skill type 101): the engine runs them for the battle, not for the hero they
    -- came with, and only for the player's side; each once, however many heroes bring it. The auras of Godzilla and of the
    -- Flower are of this kind too.
    local function addTeamSkills(skills, list)
        local have = {}
        for _, id in ipairs(skills) do have[id] = true end
        for _, u in ipairs(list) do
            for _, id in ipairs(u.side == 1 and u.objType ~= DefineEnum.EUnitType.Carrier and u.skillIds or {}) do
                local skill = not have[id] and cfg("BaseSkills", id)
                if skill and (skill.skillType == 101 or api.isTechTeamSkill(id)) then
                    have[id] = true
                    skills[#skills + 1] = id
                end
            end
        end
    end

    -- one battle request per round; the game starts fighting when the last round arrives
    -- zoneId and teamType may be lists, one entry per round
    -- opts: buffs = picked buffs as api.fightBuffs takes them, state = left life of each hero, enemyFormation = other enemies on this map,
    -- enemyLife = life the enemies start with (0-10000), rivals = one team per round from api.botTeams, share = their part
    -- of the strength of the player's own team, reserve = team of the heroes who can be sent in during the fight,
    -- enemyHp, enemyMax = exact life of the only enemy, team = fighters from api.fighters who take the place of the
    -- player's own heroes, without vehicle and Behemoth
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
        lastId = lastId + 1
        local mine, theirs, rounds, notes = 0, 0, {}, {}
        local function go(i, list, reserve, skills)
            mine, theirs = mine + strength(list, 1), theirs + strength(list, 2)
            rounds[i] = { units = list, stronger = strength(list, 1) >= strength(list, 2) }
            ok("ProtoID_GoToBattle", { battleHeros = list, battleReinforceHeros = reserve, formationId = zoneIds[i], fightType = fightType,
                index = i, maxIndex = #zones, bfId = lastId, isBack = 0, battleVerify = 0, battleVerifyLog = 0,
                formationBuffList = skills })
        end
        -- opts.locked: an empty table gets the finished fight, a filled one is fought again exactly as it was
        local again = opts.locked and opts.locked[1] ~= nil
        for i, one in ipairs(again and opts.locked or {}) do go(i, api.copy(one.list), api.copy(one.reserve), api.copy(one.skills)) end
        for i, zone in ipairs(again and {} or zones) do
            local list, behemoth, pvp = {}, nil, opts.rivals ~= nil
            if opts.team then
                rivalUnits(opts.team, zone.type, list, pvp, 1)
                leaderUnit(zone.type, list)
            else
                teamUnits(teams[i] or teams[1], zone.type, list, pvp, opts.state)
                leaderUnit(zone.type, list, teams[i] or teams[1])
                behemoth = api.behemothFor(fightType, teams[i] or teams[1])
                behemothUnit(behemoth, 1, zone.type, list)
            end
            if opts.rivals then
                local team = opts.rivals[i] or opts.rivals[1]
                rivalUnits(team, zone.type, list, pvp)
                rivalExtras(team, fightType, zone.type, list, opts.share or 1)
            else monsters(zone, list, opts.enemyFormation) end
            local skills, addBonuses = api.fightBuffs(opts.buffs or {})
            addBonuses(list)
            modeBonuses(fightType, list)
            local reserve = {}
            if opts.reserve then teamUnits(opts.reserve, zone.type, reserve, pvp, nil, true) end
            -- BvB.lua: the player's sixth hero, beside the formation, and the opponent's own
            if opts.reserveHero then
                local h = api.save().heroes[opts.reserveHero]
                if h then heroUnit(h, opts.reservePos or 5, zone.type, reserve, pvp, 10000, 0) end
            end
            if opts.rivalReserve then rivalUnits(opts.rivalReserve, zone.type, reserve, pvp) end
            if #reserve > 0 then
                for n, u in ipairs(reserve) do u.objId = #list + n end
                addBonuses(reserve)
                modeBonuses(fightType, reserve)
            end
            local ratio = opts.rivals and strength(list, 2, true) > 0
                and strength(list, 1, true) * (opts.share or 1) / strength(list, 2, true)
            -- not hidden: more than its own heroes and gear, fully raised, give an opponent is in the log
            if ratio and ratio > 1.0005 then api.olog(string.format("opponent team raised by %.1f%% to match the player", (ratio - 1) * 100)) end
            for _, group in ipairs(ratio and { list, reserve } or {}) do
                for _, u in ipairs(group) do
                    local fitted = u.side == 2 and u.objType == DefineEnum.EUnitType.Hero
                    for _, name in ipairs(fitted and { "hp", "maxHp", "atk", "def" } or {}) do
                        u.attrInfo[name] = math.max(math.floor((u.attrInfo[name] or 0) * ratio), 1)
                    end
                end
            end
            if not opts.team then
                local special, note = lineups(list, reserve, pvp)
                for _, skillId in ipairs(special) do skills[#skills + 1] = skillId end
                if note then notes[#notes + 1] = (#zones > 1 and "Ronde " .. i .. "\n" or "") .. note end
            end
            -- after the opponents have been fitted to the player, so that they do not follow the player's effects
            addSkillStats(list, behemoth)
            addSkillStats(reserve, behemoth)
            addTeamSkills(skills, list)
            addTeamSkills(skills, reserve)
            for _, u in ipairs(list) do
                if opts.enemyLife and u.side == 2 and u.attrInfo.hp then
                    u.attrInfo.hp = math.max(math.floor(u.attrInfo.maxHp * opts.enemyLife / 10000), 1)
                end
                if opts.enemyHp and u.side == 2 and u.attrInfo.hp then u.attrInfo.hp, u.attrInfo.maxHp = opts.enemyHp, opts.enemyMax end
            end
            if opts.locked then opts.locked[i] = { list = api.copy(list), reserve = api.copy(reserve), skills = api.copy(skills) } end
            go(i, list, reserve, skills)
        end
        local sure = mine >= theirs
        for _, round in ipairs(rounds) do sure = sure and round.stronger end
        lastFight = { id = lastId, fightType = fightType, stronger = mine >= theirs, sure = sure }
        report = opts.rivals and { id = lastId, fightType = fightType, rounds = rounds } or nil
        -- one tip for each round: the bigger arenas have three
        if #notes > 0 then api.later(function() for _, note in ipairs(notes) do GlobalFunc.ShowTipWin(note) end end) end
        return true
    end
end
