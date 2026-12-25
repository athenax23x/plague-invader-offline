-- The two paths of an awakening (Light and Dark). Choosing one is kept and reaches the fight. A hero of the player has
-- the skills of both paths in a fight, an opponent those of one; what both paths share works once, not twice.
-- Checked on the units of the client's own battle engine.
dofile("crawl.lua")
local LIGHT, DARK = 6, 7                                   -- where the engine keeps the skill of each path
local BASE = ConfigMgr.Get(ConfigData.BaseHero)
local SKILL, BUFF = ConfigMgr.Get(ConfigData.BaseSkills), ConfigMgr.Get(ConfigData.BaseSkillBuff)
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 1, 90
    S.heroes, S.nextHeroId = {}, 300
end)
live()
local bench = dofile("bench.lua")
bench.install()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local H = api.H
api.gearReady()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function numbers(text) local out = {} for n in tostring(text):gmatch("%d+") do out[#out + 1] = tonumber(n) end return out end

-- every hero with two paths, and the pair of skills for each time it is awakened
local HEROES, pairsOf = {}, {}
local table6 = ConfigMgr.Get(ConfigData.BasePotential)
for n = 1, table6:GetCount() do
    local row = table6:GetByIndex(n)
    if row and row.sort == 6 and BASE:GetById(row.heroid) then
        local skills = numbers(row.skills)
        if #skills == 2 then
            if not pairsOf[row.heroid] then
                pairsOf[row.heroid] = {}
                HEROES[#HEROES + 1] = row.heroid
            end
            pairsOf[row.heroid][row.wakeTimes] = skills
        end
    end
end
table.sort(HEROES)
check("heroes with two paths", #HEROES >= 30, #HEROES)
local function name(baseId) return tostring(baseId) end

for i, baseId in ipairs(HEROES) do
    S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = BASE:GetById(baseId).maxStar, lv = 150, lock = 0 }
end
local function lineup(first)
    local places = {}
    for pos = 1, 5 do
        local i = (first + pos - 2) % #HEROES + 1
        places[pos] = (100 + i) .. "," .. pos .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
    S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = table.concat(places) }
end

local sent
Event.AddListener("ProtoID_GoToBattle", function(_, result) sent = result end)
local rivals = api.botTeams(1, 0)
rivals[1].skin, rivals[1].titan = nil, nil

-- every effect that starts in a fight: side, unit, effect -> how often. An effect whose condition fails never gets here.
local BuffMgr = require "Battle.Logic.Manager.BuffMgr"
local started
local add = BuffMgr.AddBuff
BuffMgr.AddBuff = function(self, buff, ...)
    if started and buff then
        local key = tostring(self._camp) .. ":" .. tostring(self._uid)
        started[key] = started[key] or {}
        started[key][buff:Bid()] = (started[key][buff:Bid()] or 0) + 1
    end
    return add(self, buff, ...)
end

-- every skill used: side and skill -> how often
local used
local SkillsMgr = require "Battle.Logic.SkillsMgr"
local use = SkillsMgr.UseSkill
SkillsMgr.UseSkill = function(self, skill, ...)
    if used then used[self._camp .. ":" .. skill._sid] = (used[self._camp .. ":" .. skill._sid] or 0) + 1 end
    return use(self, skill, ...)
end

-- one fight in the arena: units[side][clientPos] = { base, slots = { [6] = skill id, [7] = ... }, effects }
local function fight(length, share)
    math.randomseed(1)
    bench.reset()
    sent, started = nil, {}
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = rivals, share = share or 1 })
    frames(20)
    local units = { {}, {} }
    local won = bench.run(BattleType.ENArena, 1 / 30, length or 91, function(zone, frame)
        local um = zone._battleMgr and zone._battleMgr:GetUnitMgr()
        if not um or frame % 10 ~= 0 then return end
        for _, u in ipairs(sent.battleHeros) do
            local unit = u.objType == 1 and um:GetBattleUnits(u.side)[u.objId]
            if unit and not units[u.side][u.clientPos] then
                local slots = {}
                for _, tag in ipairs({ LIGHT, DARK }) do
                    local skill = unit:GetSkillMgr():GetSkillDataByTag(tag)
                    slots[tag] = skill and skill._sid
                end
                units[u.side][u.clientPos] = { base = u.id, slots = slots, sent = u, buffs = unit:GetBuffMgr() }
            end
        end
    end)
    local effects = started
    started = nil
    for side = 1, 2 do
        for _, u in pairs(units[side]) do u.effects = effects[tostring(u.buffs._camp) .. ":" .. tostring(u.buffs._uid)] or {} end
    end
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
    return units, won
end
local DefineEnum = require "Battle.DefineEnum"
check("a hero is unit type 1", DefineEnum.EUnitType.Hero == 1, DefineEnum.EUnitType.Hero)

---------------------------------------------------------------- the choice
local PLACE = 1
for i in ipairs(HEROES) do api.awaken(S.heroes[100 + i], 3, 1) end
lineup(1)
local hero = S.heroes[101]
local pair = pairsOf[hero.baseId][3]
local function choose(skillId)
    H.ProtoID_PotentialChangeSkills({ rolePotentialId = hero.id * 100 + 6, skillsId = skillId })
    frames(3)
    return DataMgr.Get(PotentialSystemData):GetRolePotentialInfo(hero.id, 6)
end
H.ProtoID_GetPotentialInfo({ heroId = hero.id })
frames(3)
for turn, path in ipairs({ 2, 1, 2 }) do
    local shown = choose(pair[path])
    local _, place = api.awakening(hero)
    check("change " .. turn .. ": the game shows the chosen skill", shown and shown.skillsId == pair[path], shown and shown.skillsId)
    check("change " .. turn .. ": and it is kept", place == path, place)
    local u = fight()[1][PLACE]
    local slots = u and u.slots or {}
    check("change " .. turn .. ": it is in the fight", slots[LIGHT] == pair[path] or slots[DARK] == pair[path],
        tostring(slots[LIGHT]) .. " " .. tostring(slots[DARK]))
end

---------------------------------------------------------------- both for the player, one for the opponent
-- what a skill starts with, without what every awakening gives (the first skill of the hero, of one awakening)
local function own(skillId)
    local common, out = {}, {}
    local first = SKILL:GetById(math.floor(skillId / 100) * 100 + 11)
    for _, id in ipairs(numbers(first and first.buffs)) do common[BUFF:GetById(id).buffType] = true end
    for _, id in ipairs(numbers(SKILL:GetById(skillId).buffs)) do
        if id > 100000 and not common[BUFF:GetById(id).buffType] then out[#out + 1] = id end
    end
    return out, common
end

-- the same effect under another number in the skill of the other path: one of the two is enough
local function twin(buff, skills)
    local a = BUFF:GetById(buff)
    for _, id in ipairs(skills) do
        for _, other in ipairs(numbers(SKILL:GetById(id).buffs)) do
            local b = BUFF:GetById(other)
            if other ~= buff and a.buffType == b.buffType and a.tParam == b.tParam and a.tParam2 == b.tParam2 then return other end
        end
    end
end
-- how often the bonus of the first awakening started
local function shared(u, times)
    local count, listed = 0, {}
    for _, id in ipairs(pairsOf[u.base][times]) do
        local _, common = own(id)
        local row = SKILL:GetById(id)
        local opening = numbers(row.randomBuffs)[1]
        for _, buff in ipairs(numbers(opening and opening > 0 and row.randomBuffs or row.buffs)) do
            local kind = BUFF:GetById(buff).buffType
            if not listed[buff] and buff > 100000 and kind ~= 100 and common[kind] then
                listed[buff] = true
                count = count + (u.effects[buff] or 0)
            end
        end
    end
    return count
end
local otherPath = api.otherPath or function() end
local function onePath(times)
    local alone = {}
    api.otherPath = function() end
    for path = 1, 2 do
        for i in ipairs(HEROES) do api.awaken(S.heroes[100 + i], times, path) end
        for first = 1, #HEROES, 5 do
            lineup(first)
            for _, u in pairs(fight()[1]) do alone[u.base] = math.max(alone[u.base] or 0, shared(u, times)) end
        end
    end
    api.otherPath = otherPath
    return alone
end

for _, times in ipairs({ 1, 2, 3 }) do
    local alone = times > 1 and onePath(times)
    for i in ipairs(HEROES) do api.awaken(S.heroes[100 + i], times, 1) end
    local missing, notRunning, twice, seen, rival, one = {}, {}, {}, 0, {}, 0
    for first = 1, #HEROES, 5 do
        lineup(first)
        local units = fight()
        for _, u in pairs(units[1]) do
            seen = seen + 1
            if times == 1 then
                if (u.slots[LIGHT] and 1 or 0) + (u.slots[DARK] and 1 or 0) ~= 1 then missing[#missing + 1] = name(u.base) end
            else
                local want = {}
                for _, id in ipairs(pairsOf[u.base][times]) do want[SKILL:GetById(id).skillTag] = id end
                if u.slots[LIGHT] ~= want[LIGHT] or u.slots[DARK] ~= want[DARK] then
                    missing[#missing + 1] = name(u.base) .. " " .. tostring(u.slots[LIGHT]) .. "/" .. tostring(u.slots[DARK])
                end
                -- what every awakening gives comes as often as with one path (some heroes take it again when they revive)
                local count = shared(u, times)
                if count > alone[u.base] then twice[#twice + 1] = name(u.base) .. " " .. count .. " for " .. alone[u.base] end
                -- the effects of each path start; those that wait for something later in the fight do not count
                for _, id in ipairs(pairsOf[u.base][times]) do
                    -- type 3 works from the start, type 4 has a countdown and is looked at in a whole fight below
                    for _, buff in ipairs(SKILL:GetById(id).skillType == 3 and own(id) or {}) do
                        local row = BUFF:GetById(buff)
                        local kin = twin(buff, pairsOf[u.base][times])
                        if row.addTid == 999 and row.addcid == 1000 and not u.effects[buff] and not u.effects[kin] then
                            notRunning[#notRunning + 1] = name(u.base) .. " " .. buff
                        end
                    end
                end
            end
        end
        for _, u in pairs(units[2]) do
            local n = (u.slots[LIGHT] and 1 or 0) + (u.slots[DARK] and 1 or 0)
            if n == 1 then one = one + 1 else rival[#rival + 1] = name(u.base) .. " " .. n end
        end
    end
    local tag = "awakened " .. times .. "x: "
    check(tag .. "all heroes fought", seen >= #HEROES, seen)
    if times == 1 then
        check(tag .. "the one skill there is", #missing == 0, table.concat(missing, ", "))
    else
        check(tag .. "Light and Dark are both in the fight", #missing == 0, #missing .. ": " .. table.concat(missing, ", "))
        check(tag .. "the effects of both paths start", #notRunning == 0, #notRunning .. ": " .. table.concat(notRunning, ", "))
        check(tag .. "the bonus both paths share comes once", #twice == 0, #twice .. ": " .. table.concat(twice, ", "))
    end
    check(tag .. "an opponent has one path", #rival == 0 and one > 0, table.concat(rival, ", "))
end

---------------------------------------------------------------- whole fights
-- the skills with a countdown come as well, and no fight stops with an error
local errors = #LOGS
local waiting, ended, fights = {}, 0, 0
for i in ipairs(HEROES) do api.awaken(S.heroes[100 + i], 3, 1) end
for first = 1, #HEROES, 5 do
    lineup(first)
    used = {}
    local units, won = fight(5400, 0.4)          -- the player's team lasts long enough to do everything
    fights = fights + 1
    if won ~= nil then ended = ended + 1 end
    for _, u in pairs(units[1]) do
        for _, id in ipairs(pairsOf[u.base][3]) do
            local row = SKILL:GetById(id)
            if row.skillType == 4 and row.initcd == row.cd then     -- the others wait for something, such as a kill
                if not used["1:" .. id] then waiting[#waiting + 1] = name(u.base) .. " " .. id end
            end
        end
    end
end
used = nil
check("every fight comes to an end", ended == fights, ended .. " of " .. fights)
check("the skills with a countdown are used", #waiting == 0, table.concat(waiting, ", "))
local bad = {}
for i = errors + 1, #LOGS do if tostring(LOGS[i]):find("error") then bad[#bad + 1] = tostring(LOGS[i]):sub(1, 300) end end
check("no error in the fights", #bad == 0, #bad .. ": " .. table.concat(bad, " | "))
report("awaken_paths")
