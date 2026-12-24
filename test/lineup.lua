-- The owner's rule for fights between heroes: the line-up counts as much as the value. A team needs someone in front, a
-- healer and two who do the damage, and heroes of one faction get the bonus the formation screen shows.
dofile("crawl.lua")
-- camp 1: tank 30014, healer 30018, others 10012 30016 30015; one of each camp without tank and healer otherwise
local GOOD, BAD = { 30014, 30018, 10012, 30016, 30015 }, { 10007, 20007, 50001, 10012, 10010 }
local FIFTH = { 50002, 50004, 50001, 50003, 50005 }
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 1, 90
    S.heroes, S.nextHeroId = {}, 130
    for i, baseId in ipairs({ 30014, 30018, 10012, 30016, 30015, 10007, 20007, 50001, 10010, 50002, 50004,
        50003, 50005 }) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 9, lv = 150, lock = 0 }
    end
end)
live()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local BASE = ConfigMgr.Get(ConfigData.BaseHero)
local function field(baseIds)
    local places = {}
    for pos, baseId in ipairs(baseIds) do
        for id, h in pairs(S.heroes) do if h.baseId == baseId then places[pos] = id .. "," .. pos .. ";" end end
    end
    S.formations[100].heroListStr = table.concat(places)
    S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = S.formations[100].heroListStr }
end
local function of(baseIds)
    local list = {}
    for i, id in ipairs(baseIds) do local r = BASE:GetById(id) list[i] = { profession = r.profession, camp = r.camp } end
    return api.lineup(list)
end

---------------------------------------------------------------- what a line-up is worth
local good, bad, fifth = of(GOOD), of(BAD), of(FIFTH)
check("a whole team lacks nothing", #good.lack == 0, table.concat(good.lack, " "))
check("five of one faction", math.abs(good.faction - 0.2) < 0.0001, good.faction)
check("no tank and no healer", table.concat(bad.lack, " ") == "Tank Healer", table.concat(bad.lack, " "))
check("one pair of a faction is worth little", math.abs(bad.faction - 0.03) < 0.0001, bad.faction)
check("two of one faction", math.abs(of({ 30014, 30018, 20007, 10008, 50001 }).faction - 0.03) < 0.0001, of({ 30014, 30018, 20007, 10008, 50001 }).faction)
check("three and two", math.abs(of({ 30014, 30018, 10012, 20007, 20008 }).faction - 0.11) < 0.0001, of({ 30014, 30018, 10012, 20007, 20008 }).faction)
check("a tank and a healer alone lack damage", table.concat(of({ 30014, 30018 }).lack, " ") == "Penyerang", "")
check("the fifth faction brings its own skills", #fifth.skills >= 3, #fifth.skills)

---------------------------------------------------------------- in fights
local fighters, extra
Event.AddListener("ProtoID_GoToBattle", function(_, result) fighters, extra = result.battleHeros, result.formationBuffList end)
local tips = {}
local show = GlobalFunc.ShowTipWin
GlobalFunc.ShowTipWin = function(text, ...) tips[#tips + 1] = tostring(text) return show(text, ...) end
local DefineEnum = require("Battle/DefineEnum")
local function unit(side, baseId)
    for _, u in ipairs(fighters) do
        if u.side == side and u.objType == DefineEnum.EUnitType.Hero and (not baseId or u.cfgId == baseId or u.id == baseId) then return u end
    end
end
-- the opponent: heroes of the save's own kind with a part of the player's strength
local function team(baseIds)
    local list = {}
    for pos, baseId in ipairs(baseIds) do
        list[pos] = { hero = { id = 8800000 + pos, baseId = baseId, star = 9, lv = 150, lock = 0 }, pos = pos }
    end
    api.gearReady()
    local side = api.fighters(list)
    side.skin = 100008      -- a team with a vehicle of its own, as the opponents of the lists have
    return side
end
local function duel(share, foes)
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = { foes }, share = share })
    frames(10)
    return api.skipResult(BattleType.ENArena)
end
field(GOOD)
check("a whole team of one faction beats a messy one with more value", duel(1.03, team(BAD)) == true, "")
check("both sides are told", tips[#tips] and tips[#tips]:find("Tim kamu", 1, true) and tips[#tips]:find("Lawan", 1, true), tips[#tips])
check("between equals the value still decides", duel(1.05, team(GOOD)) == false and duel(0.95, team(GOOD)) == true, "")
field(BAD)
check("a team put together as it comes loses to a good one with less value", duel(0.97, team(GOOD)) == false, "")
check("the missing roles are named", tips[#tips]:find("tanpa Tank & Healer", 1, true), tips[#tips])
check("much more value still wins", duel(0.6, team(GOOD)) == true, "")

-- against monsters the player gets the faction bonus and no rule about roles
local function boss()
    local told = #tips
    api.startBattle(BattleType.EBoss, 10, 100)
    frames(10)
    api.skipResult(BattleType.EBoss)
    check("no line-up note against monsters", #tips == told, tips[#tips])
    local out = {}
    for _, u in ipairs(fighters) do
        if u.side == 1 and u.objType == DefineEnum.EUnitType.Hero then out[#out + 1] = u.attrInfo.maxHp end
    end
    table.sort(out)
    return out
end
field(GOOD)
local with = boss()
local records = {}
for id, h in pairs(S.heroes) do
    for _, baseId in ipairs(GOOD) do if h.baseId == baseId then records[#records + 1] = api.heroRecord(h).hp end end
end
table.sort(records)
check("five of one faction fight monsters with a fifth more life", #with == 5 and with[1] >= math.floor(records[1] * 1.2) - 1,
    tostring(with[1]) .. " " .. records[1])
field(FIFTH)
boss()
check("the fifth faction's skills are in the fight", extra and #extra >= 3, extra and #extra)

---------------------------------------------------------------- a fight that is played out
field(FIFTH)
api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = api.botTeams(3, 0), share = 1 })
step("fight", function() frames(1500) end)
local seen = DataMgr.Get(BattleRecordData):GetClientReport(api.fightId(BattleType.ENArena), 1)
local acted = 0
for k in pairs(seen or {}) do if type(k) == "number" then acted = acted + 1 end end
print("info fighters with records " .. acted .. " result " .. tostring(seen and seen.iResult))
report("lineup")
