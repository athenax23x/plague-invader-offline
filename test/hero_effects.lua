-- What a hero has besides its own four skills has to work in a fight and not only add to its power: the skill picked for
-- the potential (all three choices, in the strength of its level), the bonuses of an armour set, the faction skills, the
-- collectibles, the bond and the toy. Checked on the units of the client's own battle engine.
dofile("crawl.lua")
local TEAM = { 30014, 30018, 10017, 40001, 30017 }
local BASE, SKILL, BUFF = ConfigMgr.Get(ConfigData.BaseHero), ConfigMgr.Get(ConfigData.BaseSkills), ConfigMgr.Get(ConfigData.BaseSkillBuff)
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 1, 90
    S.heroes, S.nextHeroId = {}, 300
end)
live()
local bench = dofile("bench.lua")
bench.install()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local H, cfg = api.H, api.cfg
api.gearReady()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function numbers(text) local out = {} for n in tostring(text):gmatch("%d+") do out[#out + 1] = tonumber(n) end return out end
local function near(a, b) return a and b and math.abs(a - b) < 0.002 end

local sent, started
Event.AddListener("ProtoID_GoToBattle", function(_, result) sent = result end)
local BuffMgr = require "Battle.Logic.Manager.BuffMgr"
local add = BuffMgr.AddBuff
BuffMgr.AddBuff = function(self, buff, ...)
    if started and buff then
        local key = self._camp .. ":" .. self._uid
        started[key] = started[key] or {}
        started[key][buff:Bid()] = true
    end
    return add(self, buff, ...)
end
api.save().pace = { rate = 1 }          -- look() reads the first 8 seconds of a fight, not 8 slowed-down ones
local rivals = api.botTeams(1, 0)
rivals[1].skin, rivals[1].titan = nil, nil

local NAMES = { "damageAddition", "damageReduction", "cureAddition", "critCorrect", "atkSpeedPercent", "restraintCorrect",
    "defRestraintCorrect" }
local FIELD = { damageAddition = "finalDamage", damageReduction = "finalImmuneDamage", cureAddition = "recoveryRate",
    critCorrect = "critOffset", atkSpeedPercent = "atkSpeedpct", restraintCorrect = "restraintCorrect",
    defRestraintCorrect = "defRestraintCorrect" }
-- a team of these heroes at the start of a fight in the arena: for each its stats, effects and skills
local function look(team)
    local places = {}
    for pos, id in ipairs(team) do places[pos] = id .. "," .. pos .. ";" end
    S.formations[100].heroListStr = table.concat(places)
    S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = table.concat(places) }
    math.randomseed(1)
    bench.reset()
    sent, started = nil, {}
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = rivals, share = 1 })
    frames(20)
    local out = {}
    -- read in the first frames, once the opening effects are there and before anyone falls
    bench.run(BattleType.ENArena, 1 / 30, 8, function(zone)
        local um = zone._battleMgr and zone._battleMgr:GetUnitMgr()
        for _, u in ipairs(um and sent.battleHeros or {}) do
            local unit = u.side == 1 and u.objType == 1 and not out[u.clientPos] and um:GetBattleUnits(1)[u.objId]
            if unit and unit:GetBuffMgr() then
                local info = { base = u.id, skills = {}, buffs = unit:GetBuffMgr(), unit = unit }
                -- what a hero brings along, before effects of the fight change it
                info.own = {}
                for name, field in pairs(FIELD) do info.own[name] = math.abs(u.attrInfo[field] or 0) / 10000 end
                for _, id in ipairs(u.skillIds) do info.skills[id] = true end
                out[u.clientPos] = info
            end
            local seen = u.side == 1 and u.objType == 1 and out[u.clientPos]
            if seen then
                seen.age = (seen.age or 0) + 1
                if not seen.unit:IsDead() then
                    for _, name in ipairs(NAMES) do seen[name] = tonumber(seen.unit:GetParam(name)) or 0 end
                end
            end
        end
    end)
    for _, info in pairs(out) do
        info.effects = started[info.buffs._camp .. ":" .. info.buffs._uid] or {}
    end
    started = nil
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
    return out
end
local function reset()
    S.heroes = {}
    for pos, baseId in ipairs(TEAM) do
        S.heroes[100 + pos] = { id = 100 + pos, baseId = baseId, star = BASE:GetById(baseId).maxStar, lv = 150, lock = 0 }
    end
    S.progress.potential, S.progress.league = {}, {}
    if S.treasure then S.treasure = {} end
    if S.progress.treasure then S.progress.treasure = {} end
    S.gear.rune, S.gear.equip, S.gear.toy = {}, {}, {}
end
local ALL = { 101, 102, 103, 104, 105 }

-- whether everything a skill starts a fight with is there: plain stats as numbers, the rest as effects on the hero
local PARAM = { [1005] = "atkSpeedPercent", [2001] = "critCorrect", [2005] = "damageAddition", [2006] = "damageReduction",
    [2008] = "cureAddition", [2021] = "restraintCorrect", [2022] = "defRestraintCorrect" }
local function works(skillId, with, without)
    local skill, lack = SKILL:GetById(skillId), {}
    for _, id in ipairs(numbers(skill.buffs)) do
        local row = BUFF:GetById(id)
        if skill.skillType == 100 then
            local name = PARAM[tonumber(row.tParam2)]
            local want = math.abs(row.percent) / 10000
            -- sent with the hero exactly, and there in the engine (effects of the fight may add to it)
            if not near(with.own[name] - without.own[name], want) or with[name] < with.own[name] - 0.002 then
                lack[#lack + 1] = name .. " +" .. (with.own[name] - without.own[name]) .. " for " .. want
            end
        elseif skill.skillType == 3 and row.addTid == 999 and row.addcid == 1000 and not with.effects[id] then
            lack[#lack + 1] = "effect " .. id
        end
    end
    if skill.skillType ~= 101 and not with.skills[skillId] then lack[#lack + 1] = "not in the fight" end
    return #lack == 0, skillId .. ": " .. table.concat(lack, ", ")
end

---------------------------------------------------------------- the potential skill: Change Skill beside Awaken
reset()
-- the page of each hero is opened first, as the game does
for _, id in ipairs(ALL) do H.ProtoID_GetPotentialInfo({ heroId = id }) end
frames(2)
-- none of the three picked yet, the potential not raised
local plain = look(ALL)
local table6 = ConfigMgr.Get(ConfigData.BasePotential)
local rowOf = {}
for n = 1, table6:GetCount() do
    local row = table6:GetByIndex(n)
    if row and #numbers(row.skills) == 3 then
        rowOf[row.heroid] = rowOf[row.heroid] or {}
        rowOf[row.heroid][row.level] = row
    end
end
for choice = 1, 3 do
    reset()
    -- picked while the potential is low, then taken to the top by MAX
    for _, id in ipairs(ALL) do
        local first = rowOf[S.heroes[id].baseId][1]
        S.progress.potential[id] = { [first.sort] = { level = 1 } }
        H.ProtoID_PotentialChangeSkills({ rolePotentialId = id * 100 + first.sort, skillsId = numbers(first.skills)[choice] })
    end
    frames(2)
    local low = look(ALL)
    local bad, top = {}, {}
    for pos, id in ipairs(ALL) do
        local first = rowOf[S.heroes[id].baseId][1]
        local good, why = works(numbers(first.skills)[choice], low[pos], plain[pos])
        if not good then bad[#bad + 1] = TEAM[pos] .. " " .. why end
    end
    check("potential skill " .. choice .. " works in the fight", #bad == 0, table.concat(bad, " | "))
    for _, id in ipairs(ALL) do api.maxPotentials(S.heroes[id]) end
    -- the awakening that MAX brings along has stats of its own: taken away again
    for _, id in ipairs(ALL) do S.progress.potential[id][6] = nil end
    local high, shown = look(ALL), {}
    bad = {}
    for pos, id in ipairs(ALL) do
        local sort = rowOf[S.heroes[id].baseId][1].sort
        local level = S.progress.potential[id][sort].level
        local want = numbers(rowOf[S.heroes[id].baseId][level].skills)[choice]
        local good, why = works(want, high[pos], plain[pos])
        if level < 2 then good, why = false, "still level " .. level end
        if not good then bad[#bad + 1] = TEAM[pos] .. " " .. why end
        H.ProtoID_GetPotentialInfo({ heroId = id })
        frames(1)
        local told = DataMgr.Get(PotentialSystemData):GetRolePotentialInfo(id, sort)
        if not told or told.skillsId ~= want then shown[#shown + 1] = TEAM[pos] .. " " .. tostring(told and told.skillsId) .. " for " .. want end
    end
    check("potential skill " .. choice .. " grows with its potential", #bad == 0, table.concat(bad, " | "))
    check("potential skill " .. choice .. " is the one the game shows", #shown == 0, table.concat(shown, " | "))
end

---------------------------------------------------------------- armour sets
local sets, SETS = {}, ConfigMgr.Get(ConfigData.BaseEquipmentSetSkill)
for i = 1, SETS:GetCount() do
    local row = SETS:GetByIndex(i)
    sets[row.setId] = sets[row.setId] or {}
    sets[row.setId][#sets[row.setId] + 1] = row
end
reset()
plain = look(ALL)
local setRow = {}
local list = ConfigMgr.Get(ConfigData.BaseEquipmentSet)
for i = 1, list:GetCount() do
    local row = list:GetByIndex(i)
    if row then
        setRow[row.setId] = setRow[row.setId] or {}
        setRow[row.setId][math.floor(tonumber(row.equipPool) / 100)] = row
    end
end
local bad, tried = {}, 0
for setId, effects in pairs(sets) do
    for _, effect in ipairs(setRow[setId] and effects or {}) do
        reset()
        local pieces = 0
        for slot, row in pairs(setRow[setId]) do
            if pieces < effect.num then
                pieces = pieces + 1
                S.gear.rune[1000 + slot] = { id = 1000 + slot, equipId = tonumber(row.equipPool), quality = row.setType, setId = row.id,
                    setStar = 0, star = 0, starExp = 0, heroId = 101, count = 1 }
            end
        end
        tried = tried + 1
        -- the pieces have stats of their own: compared with the same pieces without the effects of their set
        local with, gearSkills = look(ALL)[1], api.gearSkills
        api.gearSkills = function() return {} end
        local bare = look(ALL)[1]
        api.gearSkills = gearSkills
        local good, why = works(effect.skillId, with, bare)
        if not good then bad[#bad + 1] = "set " .. setId .. " x" .. effect.num .. " " .. why end
    end
end
check("the effects of every armour set work (" .. tried .. ")", tried >= 10 and #bad == 0, table.concat(bad, " | "))

---------------------------------------------------------------- faction skills
local LEAGUE = ConfigMgr.Get(ConfigData.BaseLeagueSkill)
for sort, what in ipairs({ "advantage", "defence", "will" }) do
    reset()
    plain = look(ALL)
    for camp = 1, 6 do S.progress.league[camp] = { lv = 0, skill = { [sort] = 5 } } end
    local with = look(ALL)
    bad = {}
    for pos, baseId in ipairs(TEAM) do
        local row = LEAGUE:GetById(BASE:GetById(baseId).camp * 10000 + sort * 100 + 5)
        local skill = SKILL:GetById(row.skillId)
        if skill.skillType == 100 then
            local good, why = works(row.skillId, with[pos], plain[pos])
            if not good then bad[#bad + 1] = baseId .. " " .. why end
        else
            for _, name in ipairs({ "damageAddition", "damageReduction" }) do
                if not near(with[pos][name] - plain[pos][name], 0.12) then
                    bad[#bad + 1] = baseId .. " " .. name .. " +" .. (with[pos][name] - plain[pos][name]) end
            end
        end
    end
    check("faction skill " .. sort .. " (" .. what .. ") works", #bad == 0, table.concat(bad, " | "))
end

---------------------------------------------------------------- collectibles
reset()
plain = look(ALL)
local holder = S.treasure and S or S.progress.treasure and S.progress
local before = api.extraSkills(S.heroes[101])
local TREASURE = 12009                                       -- damage and protection for heroes of every faction
local place
for key, value in pairs(S) do
    if type(value) == "table" and type(rawget(value, "treasure")) == "table" then place = value end
end
place = holder or place
check("where the collectibles are kept", place ~= nil, "not found")
if place then
    place.treasure[TREASURE] = 20
    local with, lack = look(ALL), {}
    for pos in ipairs(TEAM) do
        for _, id in ipairs({ 5545, 5565 }) do
            local good, why = works(id, with[pos], plain[pos])
            if not good then lack[#lack + 1] = TEAM[pos] .. " " .. why end
        end
    end
    check("a collectible adds its damage and protection", #lack == 0, table.concat(lack, " | "))
end

---------------------------------------------------------------- PvP bonuses: titles and potentials
-- a fight has one field for "PvP / PvE damage"; it takes the bonus that fits the opponents
reset()
for id = 3001, 3031 do S.profile.skins["s" .. id] = 0 end
api.refreshBuffs()
frames(5)
local total = api.heroTotal(S.heroes[101])
local function sum(column) return (total[column] or 0) + (total.special[column] or 0) end
check("titles give a bonus for each kind of fight", sum("pvpDamageAdd") > 0 and sum("pvpDamageAdd") ~= sum("pveDamageAdd"),
    sum("pvpDamageAdd") .. " / " .. sum("pveDamageAdd"))
local function sentTo(side)
    for _, u in ipairs(sent.battleHeros) do if u.side == side and u.objType == 1 then return u.attrInfo.pvDamageAdd or 0, u.attrInfo.pvDamageReduce or 0 end end
end
look(ALL)
local more, less = sentTo(1)
check("against heroes the PvP bonus counts", more == sum("pvpDamageAdd") and less == sum("pvpDamageReduce"), more .. " " .. less)
check("for the opponents too", sentTo(2) > 0, sentTo(2))
sent = nil
api.startBattle(BattleType.EForever, 10, FORMATION_LOG_TYPE.Attack)
frames(5)
more, less = sentTo(1)
check("against monsters the PvE bonus counts", more == sum("pveDamageAdd") and less == sum("pveDamageReduce"), more .. " " .. less)

---------------------------------------------------------------- Hero Bonds: each level adds to the ones before it
-- what the skills of a bond add to one stat, from the game's table
local function bondSum(bond, stat)
    local total = 0
    for lv = 1, 3 do
        for _, id in ipairs(numbers(SKILL:GetById(cfg("BaseFetterSkill", bond * 100 + lv).skillId).buffs)) do
            local row = BUFF:GetById(id)
            if tonumber(row.tParam2) == stat then total = total + row.percent end
        end
    end
    return total
end
-- bond, a hero of it, stat, where a fight has it
local function bonds(list)
    reset()
    place.treasure[TREASURE] = nil
    local bad = {}
    for pos, b in ipairs(list) do S.heroes[100 + pos].baseId, S.heroes[100 + pos].star = b[2], BASE:GetById(b[2]).maxStar end
    look(ALL)
    for pos, b in ipairs(list) do
        for _, u in ipairs(sent.battleHeros) do
            if u.side == 1 and u.id == b[2] then
                local total, column = api.heroTotal(S.heroes[100 + pos]), b[5] or b[4]
                local got = (u.attrInfo[b[4]] or 0) - (total[column] or 0) - (total.special[column] or 0)
                local want = bondSum(b[1], b[3]) / (b[6] or 1)
                if want == 0 or got ~= want then bad[#bad + 1] = b[2] .. " " .. b[4] .. " " .. got .. " for " .. want end
            end
        end
    end
    return bad
end
local bad = bonds({ { 1001, 20014, 2005, "finalDamage" }, { 1002, 20015, 2006, "finalImmuneDamage" }, { 1003, 40001, 2005, "finalDamage" },
    { 2005, 20013, 1005, "atkSpeedpct" }, { 2004, 20012, 2008, "recoveryRate" } })
check("every level of a Hero Bond counts in a fight", #bad == 0, table.concat(bad, " | "))
-- a bonus for ultimates only is worth half as much on all damage, as everywhere in the mod
bad = bonds({ { 1005, 40002, 2015, "baseIgnoreDef", "ignDefpct" }, { 2003, 30013, 2005, "finalDamage", nil, 2 },
    { 2004, 20012, 2024, "shieldCorrect" }, { 2001, 10010, 2015, "baseIgnoreDef", "ignDefpct" },
    { 3002, 60004, 2015, "baseIgnoreDef", "ignDefpct" } })
check("bonds that ignore defence or strengthen ultimates and shields work", #bad == 0, table.concat(bad, " | "))
report("hero_effects")
