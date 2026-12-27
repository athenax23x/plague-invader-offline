-- Computer opponents as the owner wants them: from 1 M of 101 M above the player's whole team (Behemoth included) on
-- easy up to 10 M above, with heroes that really are developed (awakened, fully ascended, highest level, the best
-- gear fully raised), a team that counters the player's factions, a Behemoth (Godzilla or the Rampaging Ape) and one
-- of the newest mecha. What the screens show is what fights.
dofile("crawl.lua")
dofile("world.lua")
local WHOLE = { 30014, 30015, 30016, 30017, 30018 }     -- faction 1 only: faction 3 beats it, it beats faction 2
local MIXED = { 10019, 20019, 30019, 40006, 50006 }     -- one of each of five factions
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    for i, baseId in ipairs(WHOLE) do S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 240, lock = 0 } end
    for i, baseId in ipairs(MIXED) do S.heroes[110 + i] = { id = 110 + i, baseId = baseId, star = 13, lv = 240, lock = 0 } end
end)
local shown = live()
open("WndMainUI")
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end

local function field_team(first)
    local places = {}
    for pos = 1, 5 do places[pos] = (first + pos) .. "," .. pos .. ";" end
    S.formations[100].heroListStr = table.concat(places)
    S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = table.concat(places) }
    api.roleRecord()      -- the power the list is made from
end
field_team(100)

local sent, result, card
Event.AddListener("ProtoID_GoToBattle", function(_, r) sent = r end)
Event.AddListener("ProtoID_ArenaAttackResult", function(_, r) result = r end)
Event.AddListener("ProtoID_GetRoleFormation", function(_, r) card = r end)
open("ArenaMain")
step("arena tab", function() UIWindManage.GetWind("ArenaMain"):OnListMenuClick(ARENA_TAB.Arena) end)
local data = DataMgr.Get(ArenaData)
local DefineEnum = require("Battle.DefineEnum")
local BASE = ConfigMgr.Get(ConfigData.BaseHero)

-- the player's whole team as the formation screen counts it: heroes, mecha and Behemoth
local titan = api.behemothFor(BattleType.ENArena, 100)
local titanPower = titan and DataMgr.Get(TiTanMonsterData):GetBigMonsterEntity(titan.id):Power() or 0
local whole = S.power + titanPower
check("the player has a Behemoth to measure by", titanPower > 0, titanPower)
local targets = data:GetTargetList()
check("six opponents", targets and #targets == 6, targets and #targets)
-- 1 to 7 million over the owner's 150
local LOW, HIGH = 151 / 150, 157 / 150
local listed, inside = {}, true
for i, t in ipairs(targets or {}) do
    local part = t:Power() / whole
    listed[i] = string.format("%.4f", part)
    inside = inside and part >= LOW - 0.0001 and part <= HIGH + 0.0001
end
check("every opponent between 151 and 157 of 150", inside, table.concat(listed, " "))
check("the hardest is 5 million over 150 or more", targets[1]:Power() >= whole * 155 / 150 - 1, table.concat(listed, " "))
check("the easiest is near the bottom", targets[6]:Power() <= whole * 152 / 150, table.concat(listed, " "))

-- what is on a fighter while the game works out their record: gear raised as far as it goes
local raised, checked = true, 0
local heroRecord = api.heroRecord
local function atEnd(table_, id) return ConfigMgr.Get(ConfigData[table_]):GetById(id) == nil end
function api.heroRecord(h)
    if h.id >= 900000000 then
        local worn = 0
        for _, g in pairs(S.gear.rune) do
            if g.heroId == h.id then
                worn = worn + 1
                local row = ConfigMgr.Get(ConfigData.BaseEquipmentSetStar):GetById(g.setId * 100 + g.setStar)
                raised = raised and atEnd("BaseEquipmentSetStar", g.setId * 100 + g.setStar + 1)
                    and (g.star >= row.refineLvMax or atEnd("BaseEquipStar", g.equipId * 100 + g.star + 1))
            end
        end
        for _, g in pairs(S.gear.equip) do
            if g.heroId == h.id then
                worn = worn + 1
                raised = raised and atEnd("BaseEquipStar", g.equipId * 100 + g.star + 1) and #(g.skills or {}) > 0
            end
        end
        for _, g in pairs(S.gear.toy) do
            if g.heroId == h.id then raised = raised and atEnd("BaseToyStar", g.toyId * 100 + g.star + 1) end
        end
        raised = raised and worn == 6
        checked = checked + 1
    end
    return heroRecord(h)
end

-- the awakening skills of a hero, any path
local function awakened(baseId, skillIds)
    local rows = ConfigMgr.Get(ConfigData.BasePotential)
    local have = {}
    for _, id in ipairs(skillIds or {}) do have[id] = true end
    for i = 1, rows:GetCount() do
        local row = rows:GetByIndex(i)
        if row and row.heroid == baseId and row.sort == 6 then
            for id in tostring(row.skills):gmatch("%d+") do if have[tonumber(id)] then return true end end
        end
    end
    return false
end

local function sorted(ids) table.sort(ids) return table.concat(ids, " ") end
local function cardOf(target)
    card = nil
    step("card", function() HandlerChat.SendGetRoleFormation(target:RoleId(), FORMATION_LOG_TYPE.Defense) end)
    return card
end
local NEWEST = { [100006] = true, [100007] = true, [100008] = true }
for i, target in ipairs(targets or {}) do
    local c = cardOf(target)
    local heroes, camps, tank, healer, awake, level, ascended, geared = 0, {}, false, false, true, true, true, true
    for _, r in ipairs(c and c.heroList or {}) do
        local base = BASE:GetById(r.baseId)
        heroes = heroes + 1
        camps[base.camp] = (camps[base.camp] or 0) + 1
        tank, healer = tank or base.profession == 1, healer or base.profession == 4
        awake = awake and (r.awakeningTimes or 0) >= 3
        level = level and r.heroLv >= 240
        ascended = ascended and r.star == base.maxStar
        for slot = 1, 6 do geared = geared and (r["equip" .. slot] or 0) > 0 end
    end
    local at = i .. ": "
    check(at .. "five heroes with a tank and a healer", heroes == 5 and tank and healer, heroes)
    check(at .. "every hero awakened", heroes == 5 and awake, "")
    check(at .. "every hero at the highest level", heroes == 5 and level, "")
    check(at .. "every hero ascended to the end", heroes == 5 and ascended, "")
    check(at .. "every hero in armour and two watches", heroes == 5 and geared, "")
    check(at .. "no hero of the faction the player beats", not camps[2], camps[2])
    check(at .. "the faction that beats the player leads", (camps[3] or 0) >= 3, camps[3])
    local b = c and c.titan
    check(at .. "Godzilla or the Rampaging Ape", b and (b.a == 2001 or b.a == 2002), b and b.a)
    local m = c and c.carrierList and c.carrierList[1]
    check(at .. "one of the newest mecha", m and NEWEST[m.skinId], m and m.skinId)
    check(at .. "the card says the power of the list", c and math.abs(c.power - target:Power()) <= 5, c and c.power)
end

-- shown is what fights, also when the player changes the team after looking
local first = targets[1]
local seen = {}
for _, r in ipairs(cardOf(first).heroList) do seen[#seen + 1] = r.baseId end
field_team(110)
local me = data:GetSelfData()
sent, result = nil, nil
math.randomseed(1)
step("attack", function() HandlerArena.SendArenaAttack(first:RoleId(), first:Rank(), me:Rank()) end, 20)
local foes, mecha, behemoth, real, without = {}, nil, nil, true, ""
for _, u in ipairs(sent and sent.battleHeros or {}) do
    if u.side == 2 and u.objType == DefineEnum.EUnitType.Hero then
        foes[#foes + 1] = u.id
        if (u.m_awakeningTimes or 0) < 3 or not awakened(u.id, u.skillIds) then real, without = false, without .. " " .. u.id end
    end
    if u.side == 2 and u.objType == DefineEnum.EUnitType.Carrier then mecha = u end
    if u.side == 2 and u.objType == DefineEnum.EUnitType.Behemoth then behemoth = u end
end
check("the team that was shown is the team that fights", sorted(foes) == sorted(seen), sorted(foes) .. " / " .. sorted(seen))
check("in the fight every opposing hero is awakened and has the awakening skill", #foes == 5 and real, without)
check("their gear is raised as far as it goes", checked >= 5 and raised, checked)
check("the opponent's mecha is in the fight", mecha and (mecha.attrInfo.hp or 0) > 0, mecha and mecha.attrInfo.hp)
check("the opponent's Behemoth is in the fight", behemoth and (behemoth.attrInfo.hp or 0) > 0, behemoth and behemoth.attrInfo.hp)
local zone = Battlefield:Instance():GetBFZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
local came
play(30, function()
    if api.prepare.on then api.prepare.finish() end
    local team = zone and zone._curTargetTeam
    came = came or team and team:GetBehemoth() ~= nil
    return came or result ~= nil
end)
check("the opponent's Behemoth comes into the fight", came, result and result.isWin)
-- vehicles have little life: the side whose heroes are still standing must not lose to a hit on its vehicle
local standing
local mgr = require"Battle.Logic.BattleMgr"
local judge = mgr.GetBattleResult
function mgr:GetBattleResult(...)
    local out = judge(self, ...)
    if out ~= DefineEnum.EBattleResult.ENone and not standing then
        standing = {}
        for side = 1, 2 do
            standing[side] = 0
            for _ in pairs(self._UnitMgr:GetBattleUnits(side) or {}) do standing[side] = standing[side] + 1 end
        end
    end
    return out
end
play(240, function() return result ~= nil end)
check("the fight is played to its end", result ~= nil, "")
check("it ends when the heroes of one side are down", result and standing and (result.isWin and standing[2] == 0
    or not result.isWin and standing[1] == 0), standing and standing[1] .. " " .. standing[2])

-- summons and the Behemoth do not fight on for a team whose heroes are gone
local function unit(kind, owner) return { GetUnitType = function() return kind end, GetBelongUID = function() return owner end } end
local function judged(attackers, defenders)
    local keep = api.heroesDecide
    api.heroesDecide = function() return true end
    local out = mgr.GetBattleResult({ _UnitMgr = { GetPrepareUnits = function() return {} end,
        GetBattleUnits = function(_, camp) return camp == DefineEnum.ECamp.EAttacker and attackers or defenders end } })
    api.heroesDecide = keep
    return out
end
local Unit = DefineEnum.EUnitType
local left = judged({ unit(Unit.Hero, -1) }, { unit(Unit.SUnit, 3), unit(Unit.Behemoth, -1), unit(Unit.Hero, 7) })
check("a team with only summons and its Behemoth left is beaten", left == DefineEnum.EBattleResult.EVictory, left)

-- a skill that calls a creature to where the enemies are must not stop the battle when none are left
local buff = require"Battle.BuffSystem.BuffEntity_4000"
local at = Vector3.New(3, 0, 4)
local owner = { GetBFID = function() return BattleType.ENArena end, GetCamp = function() return 1 end,
    GetMonsterQuality = function() return 0 end, GetBaseCfgID = function() return 0 end,
    GetCurLocalPos = function() return at end, GetRadius = function() return 0.3 end, GetDegree = function() return 0 end }
local data, logic = DataMgr.Get(BattleData), BattleHelperUtility.GetSkillLogic
rawset(data, "MonsterEntityByInfo", function()
    return { PosX = function(e, v) e.x = v end, PosY = function(e, v) e.y = v end, IsPos = function() end }
end)
BattleHelperUtility.GetSkillLogic = function() return { GetUnitsCenter = function() end } end
local fine, made = pcall(buff.CreateHeroAttrEntity, setmetatable({ _unitTo = owner,
    GetNormalX = function(_, x) return x end, GetNormalZ = function(_, z) return z end }, { __index = buff }),
    80002, {}, 400, {}, nil)
rawset(data, "MonsterEntityByInfo", nil)
BattleHelperUtility.GetSkillLogic = logic
check("a creature called with nothing left to aim at appears at its owner", fine and made.x == 3 and made.y == 4, made)

-- three teams bring a mecha and a Behemoth each
local teams = api.botTeams(77, 0, 3, { 102, 103, 104 })
local met, count, extras = {}, 0, true
for _, team in ipairs(teams) do
    extras = extras and NEWEST[team.skin] and (team.titan == 2001 or team.titan == 2002) or false
    for _, m in ipairs(team) do
        if not met[m.hero.baseId] then met[m.hero.baseId], count = true, count + 1 end
    end
end
check("three teams of fifteen different heroes", count == 15, count)
check("each with a mecha and a Behemoth", extras, "")

worldErrors(5)
report("tough")
