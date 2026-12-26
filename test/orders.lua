-- Orders in an Arena fight: attack, walk, guard, keep the ultimate back, team commands and their points, and the computer
-- under the same rules. The simulator walks in a straight line; steering round others is Unity's and needs the phone.
dofile("crawl.lua")
dofile("world.lua")
dofile("plates.lua")
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    local places = {}
    for i, baseId in ipairs({ 30014, 30015, 30016, 30017, 30018 }) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 248, lock = 0 }
        places[i] = (100 + i) .. "," .. i .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
end)
local shown = live()
open("WndMainUI")
local api = package.loaded["Offline/Server"].Api
local pace, orders, command = api.pace, api.orders, api.command
check("orders and commands are there", orders ~= nil and command ~= nil, "")
if not command then return report("orders") end
api.botShare = function() return 0.3 end
local DefineEnum = require("Battle.DefineEnum")
local Buff = require("Battle.Data.SkillsEnum").EUnitBuffState
local field = Battlefield:Instance()
local result, zone
Event.AddListener("ProtoID_ArenaAttackResult", function(_, r) result = r end)
local function start()
    HandlerArena.SendGetArenaAttack() play(1)
    local data = DataMgr.Get(ArenaData)
    result, zone = nil, nil
    HandlerArena.SendArenaAttack(data:GetTargetList()[1]:RoleId(), data:GetTargetList()[1]:Rank(), data:GetSelfData():Rank())
    play(20, function()
        zone = field:GetBFZone(field:GetBattlefiledID(BattleType.ENArena))
        return zone and zone._bfZoneState == 5 and zone._battleMgr ~= nil
    end)
end
local function side(camp)
    local list = {}
    pace.eachUnit(zone, function(u) if u:GetCamp() == camp then list[#list + 1] = u end end)
    table.sort(list, function(a, b) return a:GetUid() < b:GetUid() end)
    return list
end
local function finish()
    shown.WndBattleFighting:OnPassClick({ sender = shown.WndBattleFighting.btnPass })
    play(120, function() return result ~= nil end)
    play(5, function() return shown.WndBattleSettlement ~= nil end)
    step("close the result", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
    play(3)
end
local told = {}
orders.tell = function(_, text) told[#told + 1] = text end
local MINE, THEIRS = orders.MINE, orders.THEIRS

math.randomseed(tonumber(arg and arg[1]) or 7)
pace.set("rate", 1) pace.set("rival", "off")
start()
local hero = side(MINE)[1]
-- nobody dies while the rules are looked at
local CUnitCIC = require("Battle/Logic/Unit/CUnitCIC")     -- the spelling the game loads it by
local fightInfo = CUnitCIC.UpdateFighInfo
function CUnitCIC:UpdateFighInfo(...)
    if not KILL then return self:RemoveAllFighgInfo() end
    return fightInfo(self, ...)
end
-- and the time limit stays away
pace.onStep[#pace.onStep + 1] = function() if zone and not KILL then zone._battleTime = 80 end end
-- and the rivals only use normal attacks, so that no control effect of theirs gets in the way
local NORMAL = require("Battle.Data.SkillsEnum").ESkillType.Normal
local SkillsMgr = require("Battle.Logic.SkillsMgr")
local setReady = SkillsMgr.SetReadySkill
function SkillsMgr:SetReadySkill(skill, ...)
    if not KILL and self._camp == THEIRS and skill and skill._skillType ~= NORMAL then return end
    return setReady(self, skill, ...)
end
local BuffMgr = require("Battle.Logic.Manager.BuffMgr")
local state = BuffMgr.IsHaveBuffState
local STUNS = { [Buff.Dizzy] = true, [Buff.Petrification] = true, [Buff.Entangle] = true, [Buff.Silence] = true, [Buff.Disarm] = true }
function BuffMgr:IsHaveBuffState(kind, ...)
    if not KILL and STUNS[kind] then return self == STUNNED and kind == Buff.Dizzy end
    return state(self, kind, ...)
end
-- effects of one side on the other do not land either
local receive = CUnitCIC.ReceiveBuffEntity
function CUnitCIC:ReceiveBuffEntity(buff, ...)
    local from = buff and buff._unitFrom
    if not KILL and from and from.GetCamp and from:GetCamp() ~= self:GetCamp() then return end
    return receive(self, buff, ...)
end
play(6, function() return orders.able(hero) end)
check("a hero in the arena takes orders", orders.able(hero), select(2, orders.able(hero)))

---------------------------------------------------------------- attack
local before = hero:GetCurTarget()
local target
for _, u in ipairs(side(THEIRS)) do if u ~= before and orders.canBeHit(u) then target = u end end
check("an attack is accepted", orders.give(hero, { kind = "attack", target = target }), "")
check("a team mate is no target", not orders.give(hero, { kind = "attack", target = side(MINE)[2] }), "")
check("a refused order leaves the last one", orders.one[hero] and orders.one[hero].target == target, "")
local hit, free
local use = require("Battle.Logic.AI.AttackFsm").UseSkill
require("Battle.Logic.AI.AttackFsm").UseSkill = function(self, ...)
    if self._unit == hero then
        local order = orders.one[hero]
        if order and order.kind == "attack" and order.started then hit = hero:GetCurTarget()
        elseif not order and not free then free = hero:GetCurTarget() end
        if DEBUG then print("cast", hero:GetCurTarget():GetUid(), order and order.kind, hero:GetForceUnit()) end
    end
    return use(self, ...)
end
play(12, function() return orders.one[hero] == nil end)
play(6, function() return hit ~= nil end)
check("the hero attacks who was chosen", hit == target, table.concat(told, ", ") .. " " .. tostring(hit and hit:GetUid()) .. " for " .. target:GetUid())
check("after one attack the hero is on its own", orders.one[hero] == nil and #told == 0, table.concat(told, ", "))

---------------------------------------------------------------- walk
local box = orders.zoneOf(hero)
check("outside the arena is refused", not orders.give(hero, { kind = "move", x = box.MaxPosX + 1, z = 0 }), "")
check("a broken place is refused", not orders.give(hero, { kind = "move", x = 0 / 0, z = 1 }), "")
local x, z = box.MinPosX + 1, (box.MinPosZ + box.MaxPosZ) / 2 + 2
local far, jump, last, arrived = 0, 0, nil, false
pace.onStep[#pace.onStep + 1] = function()
    local p = hero._basePos
    if not p then return end
    if last and orders.one[hero] and orders.one[hero].started then
        jump = math.max(jump, math.sqrt((p.x - last[1]) ^ 2 + (p.z - last[2]) ^ 2))
    end
    last = { p.x, p.z }
    if math.abs(p.x - x) < 0.3 and math.abs(p.z - z) < 0.3 then arrived = true end
end
check("a place in the arena is accepted", orders.give(hero, { kind = "move", x = x, z = z }), "")
play(15, function() return orders.one[hero] == nil end)
check("the hero walks there", arrived, table.concat(told, ", ") .. string.format(" at %.1f %.1f for %.1f %.1f", hero._basePos.x, hero._basePos.z, x, z))
check("at walking speed, no leap", jump > 0 and jump <= hero:GetParam("speed") * pace.STEP * 1.01, jump)
free = nil
play(15, function() return free ~= nil end)
check("and fights on by itself", free ~= nil, hero:CurFsmType())

-- a stun ends a walk with a reason
told = {}
orders.give(hero, { kind = "move", x = box.MaxPosX - 1, z = z })
play(6, function() return orders.one[hero] and orders.one[hero].started end)
STUNNED = hero:GetBuffMgr()
play(0.3)
check("a stun ends the order and says why", orders.one[hero] == nil and told[1] == "Hero sedang stun", table.concat(told, ", "))
check("a stunned hero takes none", not orders.give(hero, { kind = "attack", target = target }), "")
STUNNED = nil
play(1)

-- the latest order counts, and a pause carries nothing out
pace.pause(true)
orders.give(hero, { kind = "attack", target = target })
orders.give(hero, { kind = "move", x = x, z = z })
play(3)
check("one order at a time, the latest", orders.one[hero] and orders.one[hero].kind == "move" and not orders.one[hero].started, "")
orders.auto(hero)
pace.pause(false)
check("back to automatic", orders.one[hero] == nil, "")

---------------------------------------------------------------- the ultimate
local mgr = hero:GetSkillMgr()
local cast = 0
local cost = mgr.CostMp
mgr.CostMp = function(...) cast = cast + 1 return cost(...) end
orders.hold(hero, "hold")
check("an empty ultimate is not released", hero:GetParam("curMp") >= hero:GetParam("maxMp") or not orders.release(hero), "")
hero:UpdateCurMp(hero:GetParam("maxMp"), false)
cast = 0
play(8)
check("a held ultimate stays", cast == 0 and orders.ready(hero), cast)
check("it can be released", orders.release(hero), select(2, orders.release(hero)))
play(10, function() return cast > 0 end)
check("then it is cast once and the hold is over", cast == 1 and orders.ult[hero] == nil, cast)
orders.hold(hero, "shield")
local param = CUnitCIC.GetParam
function CUnitCIC:GetParam(name, ...)
    if SHIELD and name == "shield" and self:GetCamp() == THEIRS then return SHIELD end
    return param(self, name, ...)
end
SHIELD, cast = 1e9, 0
hero:UpdateCurMp(hero:GetParam("maxMp"), false)
play(5)
check("it waits for the shield of the target", cast == 0, cast)
SHIELD = 0
play(10, function() return cast > 0 end)
SHIELD = nil
check("and comes once the shield is gone", cast == 1 and orders.ult[hero] ~= nil, cast)
orders.auto(hero)

---------------------------------------------------------------- guard
local ward = side(MINE)[4]
check("a hero guards an ally", orders.give(hero, { kind = "guard", target = ward }) and orders.guard[hero] == ward, "")
check("not itself, not a rival", not orders.give(hero, { kind = "guard", target = hero }) and not orders.give(hero, { kind = "guard", target = target }), "")
local threat = side(THEIRS)[2]
table.insert(pace.onStep, 1, function() if threat and not orders.one[threat] then orders.give(threat, { kind = "attack", target = ward }) end end)
play(20, function() return orders.attackerOf(ward) == threat and hero:GetCurTarget() == threat end)
check("it takes on who attacks the ally", hero:GetCurTarget() == threat, threat and threat:GetUid() or "nobody attacks the ally")
threat = nil
orders.auto(hero)

---------------------------------------------------------------- points and focus
local team = command.team[MINE]
team.points, team.since = 1, 0
check("a focus is accepted", command.give(MINE, "focus", target), "")
check("and paid once", team.points == 0 and not command.give(MINE, "focus", target) and team.points == 0, team.points)
team.points = 1
check("a second tap costs nothing", not command.give(MINE, "focus", target) and team.points == 1, team.points)
check("a wrong target costs nothing", not command.give(MINE, "focus", ward) and not command.give(MINE, "protect", target) and team.points == 1, team.points)
local someone
for _, u in ipairs(side(THEIRS)) do if u ~= target and orders.canBeHit(u) then someone = u end end
hit = nil
orders.give(hero, { kind = "attack", target = someone })
play(3, function() return not field:IsPause() and orders.clock > team.now.from + 3 end)
local together, aimed = 0, 0
for _, u in ipairs(side(MINE)) do
    if orders.aim[u] == target then aimed = aimed + 1 end
    if u:GetCurTarget() == target then together = together + 1 end
end
check("the team turns to the target", aimed >= 3 and together >= 3, aimed .. " told, " .. together .. " on it")
play(10, function() return hit ~= nil end)
check("an order of its own goes first", hit == someone, table.concat(told, ", "))
play(15, function() return command.active(MINE) == nil end)
check("after four seconds it is over", command.active(MINE) == nil and next(orders.aim) == nil, "")
team.points, team.since = 0, 0
local from = orders.clock
play(60, function() return team.points == 1 end)
check("a point comes every 20 seconds of the fight", team.points == 1 and math.abs(orders.clock - from - 20) < 0.1, orders.clock - from)
team.points, team.since = 5, 19.99
play(1)
check("five at most", team.points == 5, team.points)
pace.pause(true)
team.points, team.since, from = 0, 19.9, orders.clock
play(5)
check("none in a pause", team.points == 0 and orders.clock == from, team.points)
pace.pause(false)
team.points = 2
check("a strike is accepted", command.give(MINE, "strike", target) and team.points == 0, team.points)
hero:UpdateCurMp(hero:GetParam("maxMp"), false)
side(MINE)[2]:UpdateCurMp(-side(MINE)[2]:GetParam("maxMp"), false)
check("its ultimates wait for each other", orders.closed(hero), "")
play(20, function() return command.active(MINE) == nil end)
check("but not for long", not orders.closed(hero), "")

---------------------------------------------------------------- Skip forgets everything
orders.hold(hero, "hold")
orders.give(hero, { kind = "attack", target = target })
KILL = true
finish()
check("Skip forgets orders and stances", next(orders.one) == nil and next(orders.ult) == nil, "")

---------------------------------------------------------------- the computer
for _, mind in ipairs(command.MINDS) do
    pace.set("rival", "hard")
    math.randomseed(5)
    start()
    KILL = false
    local gave, paid, bad = {}, 0, nil
    local give = command.give
    command.give = function(camp, kind, who)
        local own = command.team[camp].points
        local good, why = give(camp, kind, who)
        if camp == THEIRS then
            if good then gave[kind] = (gave[kind] or 0) + 1 paid = paid + own - command.team[camp].points end
            if command.team[camp].points < 0 then bad = "below zero" end
        else bad = "commands the player's side" end
        return good, why
    end
    command.team[THEIRS].brain = nil
    play(0.6)
    local brain = command.team[THEIRS].brain
    if brain then brain.mind, brain.plan = mind, nil end
    local seen = orders.clock
    play(45, function() return zone._bfZoneState ~= 5 or orders.clock > seen + 25 end)
    local kinds = {}
    for k, n in pairs(gave) do kinds[#kinds + 1] = k .. " " .. n end
    check("a " .. mind .. " opponent plays by the same rules", not bad and paid <= 3 + 25 / 20 + 1, bad or paid)
    print("     " .. mind .. ": " .. table.concat(kinds, ", "))
    if mind == "aggressive" then check("it uses focus", gave.focus, "") end
    if mind == "patient" then check("it saves for a strike", not gave.protect, "") end
    command.give = give
    KILL = true
    finish()
end
worldErrors(5)
report("orders")
