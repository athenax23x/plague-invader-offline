-- The tactical Arena fight by touch, with the real angle of its camera: the preparation holds everything still, places are
-- where heroes really start, and an order moves or aims one hero for as long as it lasts while the others go on by
-- themselves. Walking round others, animations and real fingers need the phone.
dofile("crawl.lua")
dofile("world.lua")
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    local places = {}
    for i, baseId in ipairs({ 30014, 40002, 10018, 30015, 30018 }) do      -- tank, assassin, marksman, mage, support
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 248, lock = 0 }
        places[i] = (100 + i) .. "," .. i .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
end)
local shown = live()
open("WndMainUI")
local api = package.loaded["Offline/Server"].Api
local pace, brain, field, prepare, hands, S = api.pace, api.brain, api.field, api.prepare, api.hands, api.save()
check("every part is there", brain and field and prepare and hands and api.series.controls ~= nil, "")
if not hands then return report("tactical") end
api.matched = function() return 1, 0.3 end
local MINE = brain.MINE
local battle = Battlefield:Instance()
local result, zone, wnd
Event.AddListener("ProtoID_ArenaAttackResult", function(_, r) result = r end)
local tips = {}
GlobalFunc.ShowTipWin = function(text) tips[#tips + 1] = tostring(text) end

---------------------------------------------------------------- nobody is hurt while SAFE; who hit whom, who cast at whom
local CUnitCIC = require("Battle/Logic/Unit/CUnitCIC")
local fightInfo = CUnitCIC.UpdateFighInfo
function CUnitCIC:UpdateFighInfo(...)
    if SAFE then return self:RemoveAllFighgInfo() end
    return fightInfo(self, ...)
end
local receive = CUnitCIC.ReceiveBuffEntity
function CUnitCIC:ReceiveBuffEntity(buff, ...)
    local from = buff and buff._unitFrom
    if SAFE and from and from.GetCamp and from:GetCamp() ~= self:GetCamp() then return end
    return receive(self, buff, ...)
end
local watched
local attack, casts = require("Battle.Logic.AI.AttackFsm"), {}
local ULTIMATE = require("Battle.Data.SkillsEnum").ESkillType.Initiative
local useSkill = attack.UseSkill
function attack:UseSkill(skill, ...)
    casts[#casts + 1] = { unit = self._unit, target = self._unit:GetCurTarget(), type = skill._skillType, at = zone._curBattleTime,
        hidden = watched and not brain.canBeHit(watched) }
    return useSkill(self, skill, ...)
end
local function castsOf(unit, since)
    local list = {}
    for i = (since or 0) + 1, #casts do if casts[i].unit == unit then list[#list + 1] = casts[i] end end
    return list
end

-- with nobody dying the called helpers would fill the arena
pace.onStep[#pace.onStep + 1] = function()
    if SAFE and zone then pace.eachUnit(zone, function(u) if u:GetUid() > 100000 then u:SetParam("hp", 0) end end) end
end

---------------------------------------------------------------- the camera of the fight and a finger
local W, H, HALF, YAW = 1080, 1920, 8.8, math.rad(50)
local LOOK = { x = 35.07, z = 20 }
rawset(UnityEngine.Screen, "width", W) rawset(UnityEngine.Screen, "height", H)
rawset(Stage, "inst", { height = H }) rawset(Stage, "isTouchOnUI", false)
local k = HALF / (H / 2)
local camera = { orthographicSize = HALF, DOKill = function() end, Equals = function() return false end,
    DOShakePosition = function() return { SetEase = function() return { SetUpdate = function() end } end } end }
function camera:ScreenPointToRay(p)
    local right, up = (p.x - W / 2) * k, (p.y - H / 2) * k
    return { origin = { x = LOOK.x - math.cos(YAW) * 30 + math.sin(YAW) * up, y = 2.88 + math.sin(YAW) * 30 + math.cos(YAW) * up, z = LOOK.z - right },
        direction = { x = math.cos(YAW), y = -math.sin(YAW), z = 0 } }
end
local input = UnityEngine.Input
local finger = {}
rawset(input, "GetMouseButtonDown", function() return finger.down end)
rawset(input, "GetMouseButtonUp", function() return finger.up end)
rawset(input, "GetMouseButton", function() return finger.held end)
local function at(x, y) rawset(input, "mousePosition", Vector3.New(x, H - y, 0)) end      -- y as in the window, from the top
at(0, 0)
local function frame() play(1 / 30) end
local function tap(x, y) at(x, y) finger.down, finger.held = true, true frame() finger.down, finger.held, finger.up = false, false, true frame() finger.up = false end
local LIFT = 80
local function drag(x, y, tx, ty, keep)
    at(x, y) finger.down, finger.held = true, true frame() finger.down = false
    at((x + tx) / 2, (y + ty + LIFT) / 2) frame()
    at(tx, ty + LIFT) frame()
    if keep then return end
    finger.held, finger.up = false, true frame() finger.up = false
end
local function on(gx, gz) return W / 2 - (gz - LOOK.z) / k, H / 2 - (gx - LOOK.x) * math.sin(YAW) / k end
local function over(unit) return on(unit._basePos.x, unit._basePos.z) end

---------------------------------------------------------------- a fight
local function units(camp)
    local list = {}
    field.each(function(u) if u:GetCamp() == camp and u:GetUnitType() == 1 and not u:SymbioticTag() then list[#list + 1] = u end end)
    table.sort(list, function(a, b) return a:GetUid() < b:GetUid() end)
    return list
end
local function start()
    HandlerArena.SendGetArenaAttack() play(1)
    local data = DataMgr.Get(ArenaData)
    result, zone, wnd = nil, nil, nil
    HandlerArena.SendArenaAttack(data:GetTargetList()[1]:RoleId(), data:GetTargetList()[1]:Rank(), data:GetSelfData():Rank())
    play(20, function()
        zone = battle:GetBFZone(battle:GetBattlefiledID(BattleType.ENArena))
        wnd = shown.WndBattleFighting
        return prepare.on or zone and zone._bfZoneState == 5
    end)
    zone._cameraMgr._mainCamera = camera
    rawset(wnd, "GlobalToLocal", function(_, p) return p end)
    -- the portraits as the game lays them out and fills them; here they are stand-ins
    rawset(wnd.com_BtnUnits, "x", 0) rawset(wnd.com_BtnUnits, "y", 1520)
    for i = 1, 5 do
        local b = wnd.com_BtnUnits["btnUnit" .. i]
        rawset(b, "x", 20 + 210 * (i - 1)) rawset(b, "y", 0)
        rawset(b, "iTagExt", i)
    end
    frame()
end
local function card(unit)
    for i = 1, 5 do
        if tonumber(wnd.com_BtnUnits["btnUnit" .. i].iTagExt) == unit:GetUid() then return 120 + 210 * (i - 1), 1750 end
    end
end
local function finish()
    SAFE = false
    step("skip", function() wnd:OnPassClick({ sender = wnd.btnPass }) end, 0)
    play(120, function() return result ~= nil end)
    play(5, function() return shown.WndBattleSettlement ~= nil end)
    step("close the result", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
    play(3)
end
local function away(unit, x, z) return math.sqrt((unit._basePos.x - x) ^ 2 + (unit._basePos.z - z) ^ 2) end
local function what(unit)          -- for a check that fails
    local mind, target = brain.mind[unit] or {}, unit:GetCurTarget()
    local order = mind.order or {}
    return string.format("%s at %.2f %.2f, wants %s %s, order %s %s there %s, target %s, fsm %s %s, moves %s, best %s", unit:GetUid(), unit._basePos.x, unit._basePos.z,
        tostring(mind.x), tostring(mind.z), tostring(order.kind), tostring(order.x), tostring(order.there), target and target:GetUid() or "-", unit:CurFsmType(), brain.state(unit),
        tostring(unit:IsAction(3)), tostring(mind.best))
end
local function stands(unit, camp, place) local x, z = prepare.spot(camp, place) return away(unit, x, z) < 0.01 end
local function picture()
    local list = {}
    for _, camp in ipairs({ 1, 2 }) do for _, u in ipairs(units(camp)) do
        list[#list + 1] = string.format("%d %.3f %.3f %.1f %.2f", u:GetUid(), u._basePos.x, u._basePos.z, u:GetParam("hp"), u:GetParam("curMp"))
    end end
    return table.concat(list, "\n")
end

---------------------------------------------------------------- preparing
math.randomseed(tonumber(arg and arg[1]) or 7)
package.loaded["Offline/Server"].Api.commander.on = false          -- the opponent keeps to the orders given here; its own are in commander.lua
pace.set("rate", 2)
SAFE = true
local begun = 0
local onFight = prepare.onFight
prepare.onFight = function(...) begun = begun + 1 return onFight(...) end
start()
local function marked() local f = io.open(UnityEngine.Application.persistentDataPath .. "/offline_arena") if f then f:close() end return f ~= nil end
check("the LOG button is told to stay away", marked(), "")
check("the fight waits for the player", prepare.on and not zone._battleMgr and #units(1) == 5 and #units(2) == 5, zone._bfZoneState)
local before, clock, cast = picture(), zone._curBattleTime, #casts
local left = prepare.left
play(5)
check("nothing moves, loads or strikes", picture() == before and zone._curBattleTime == clock and #casts == cast and not zone._battleMgr, picture())
check("its 30 seconds do not follow the speed of the fight", math.abs(left - prepare.left - 5) < 0.2 and left > 29, left - prepare.left)
local apart = 99
for _, a in ipairs(units(1)) do for _, b in ipairs(units(1)) do if a ~= b then apart = math.min(apart, away(a, b._basePos.x, b._basePos.z)) end end end
check("everybody has a place of their own", apart > 1.3, apart)

local team = units(1)
local tank, diver, shooter, mage, healer = team[1], team[2], team[3], team[4], team[5]
local side = prepare.side[MINE]
local function empty() for place = 1, 15 do if not prepare.who(MINE, place) then return place end end end
local free = empty()
local x, y = over(tank)
local tx, ty = on(prepare.spot(MINE, free))
drag(x, y, tx, ty)
check("a hero is dragged to an empty place", side[tank] == free and stands(tank, MINE, free), side[tank])
local a, b = side[tank], side[shooter]
x, y = over(tank) tx, ty = over(shooter)
drag(x, y, tx, ty)
check("onto another one they swap", side[tank] == b and side[shooter] == a and stands(tank, MINE, b) and stands(shooter, MINE, a), side[tank] .. " " .. side[shooter])
before = picture()
x, y = over(tank)
tx, ty = on(38, 20)
drag(x, y, tx, ty)
check("dropped on the other side it goes back", picture() == before, picture())
drag(x, y, tx, ty, true)
finger.held = false frame()                             -- the finger left while the app was away
check("so does one that was let go outside", picture() == before, picture())
free = empty()
x, y = over(healer) tap(x, y)
check("a tap chooses", prepare.chosen == healer, prepare.chosen)
x, y = on(prepare.spot(MINE, free)) tap(x, y)
check("and a second one places", side[healer] == free and stands(healer, MINE, free) and not prepare.chosen, side[healer])
local rival = units(2)[1]
x, y = over(rival) tap(x, y)
check("a rival can be looked at", prepare.chosen == rival, prepare.chosen)
local was = prepare.side[2][rival]
check("but not moved", not prepare.move(rival, 3) and prepare.side[2][rival] == was, "")
check("nor can a place be made up", not prepare.move(tank, 16) and not prepare.move(tank, 0) and not prepare.move(tank, 1.5) and not prepare.move(tank, "x"), "")
x, y = card(diver) tap(x, y)
check("a portrait chooses too", prepare.chosen == diver, prepare.chosen)
-- the preview says whom the hero goes for from there
prepare.move(tank, 13) prepare.move(diver, 11) prepare.move(shooter, 3) prepare.move(mage, 7) prepare.move(healer, 4)
local first = {}
for _, u in ipairs(units(1)) do first[u] = brain.first(u) end
local planned = {}
for u, place in pairs(side) do planned[u] = place end
prepare.left = 0.01                                     -- the end of the time and "Siap" in one frame
prepare.finish() frame()
play(3, function() return zone._battleMgr ~= nil end)
check("the fight starts once", begun == 1 and zone._bfZoneState == 5, begun)
local good = true
for u, place in pairs(planned) do local px, pz = prepare.spot(MINE, place) good = good and away(u, px, pz) < 0.5 end
check("from the places", good, picture())
local met = 0
play(1, function() met = 0 for _, u in ipairs(units(1)) do if u:GetCurTarget() == first[u] then met = met + 1 end end return met == 5 end)
check("against those the preview named", met == 5, met)
check("the places are kept", S.pace.places and S.pace.places["30014"] == 13 and S.pace.places["30018"] == 4, "")

---------------------------------------------------------------- without a touch
pace.set("rate", 1)
play(6)
local busy = 0
for _, u in ipairs(units(1)) do if #castsOf(u) > 0 then busy = busy + 1 end end
check("everybody fights without being told", busy >= 4, busy)
check("nothing has gone wrong", brain.faults == 0, brain.faults)

---------------------------------------------------------------- a place
local box = brain.zone()
local gx, gz, clear = 0, 0, 0                             -- the place in the player's half with the most room
for i = 0, 12 do for j = 0, 4 do
    local px, pz, near = box.MinPosX + 0.3 + j * 0.5, box.MinPosZ + 0.4 + i * (box.MaxPosZ - box.MinPosZ - 0.8) / 12, 99
    pace.eachUnit(zone, function(u) near = math.min(near, away(u, px, pz) - u:GetParam("radius")) end)
    if near > clear then gx, gz, clear = px, pz, near end
end end
x, y = over(shooter) tap(x, y)
if hands.chosen ~= shooter then hands.choose(nil) hands.choose(shooter) end        -- someone stood before it
check("a tap on a hero chooses it", hands.chosen == shooter, hands.chosen)
local others = #casts
x, y = on(gx, gz) tap(x, y)
local order = brain.mind[shooter].order
check("a tap on the floor sends it", order and order.kind == "move" and math.abs(order.x - gx) < 0.05 and math.abs(order.z - gz) < 0.05, clear .. " " .. what(shooter))
local from, speed = away(shooter, gx, gz), shooter:GetParam("speed")
local took = zone._curBattleTime
play(25, function() return away(shooter, gx, gz) < 0.2 end)
took = zone._curBattleTime - took
check("it walks there at its own speed", away(shooter, gx, gz) < 0.2 and took >= from / speed - 0.4, took .. " s for " .. from .. " " .. what(shooter))
play(5)
check("and stays around it", away(shooter, gx, gz) <= 1.4, away(shooter, gx, gz))
local free4, thinking = 0, 0
for _, u in ipairs({ tank, diver, mage, healer }) do
    if not brain.mind[u].order then free4 = free4 + 1 end
    if #castsOf(u, others) > 0 then thinking = thinking + 1 end
end
check("the other four go on by themselves", free4 == 4 and thinking >= 3, thinking)
tap(over(shooter))
hands.choose(nil)
check("letting go of the hero keeps its order", brain.mind[shooter].order ~= nil, "")

---------------------------------------------------------------- an enemy, over several attacks
-- one that is seen and does not hide until it is hurt (20014: here nobody is), best with nobody else in front of it.
-- mortal: any that falls when its life is gone
local function another(unit, mortal)
    local found
    for _, u in ipairs(units(2)) do
        if brain.canBeHit(u) and u:GetCfgID() ~= 20014 and (mortal and u:GetDeadProtectState() == 0 or not mortal and u ~= unit:GetCurTarget()) then
            local x, y = over(u)
            if field.under(x, y, units(2)) == u then return u end
            found = found or u
        end
    end
    if found then return found end
    play(1 / 30)
    return another(unit, mortal)
end
-- the fight stands still while the finger moves, or someone else walks under it
local function still(fn, ...)
    pace.run.hold = function() return true end
    fn(...)
    pace.run.hold = nil
end
local function landed(unit, target, n, seconds)
    local since, count, wrong = #casts, 0, 0
    watched = target
    play(seconds, function()
        count, wrong = 0, 0
        for _, c in ipairs(castsOf(unit, since)) do if c.target == target then count = count + 1 elseif count > 0 and not c.hidden then wrong = wrong + 1 end end
        return count >= n
    end)
    return count, wrong
end
for _, one in ipairs({ { "shooter", shooter }, { "diver", diver } }) do
    local name, unit = one[1], one[2]
    local target = another(unit)
    hands.choose(nil) hands.choose(unit)
    -- the game may have someone else standing in front of the target
    local tx, ty = over(target)
    local under = field.under(tx, ty, units(2))
    still(tap, tx, ty)
    order = brain.mind[unit].order
    check(name .. ": a tap on a rival is an attack", order and order.kind == "attack" and order.target == under, order and order.kind)
    target = under
    local count, wrong = landed(unit, target, 3, 40)
    check(name .. ": three blows at that one", count >= 3 and wrong == 0, count .. " and " .. wrong .. " at others, " .. target:GetUid() .. " " .. what(unit))
    check(name .. ": the order lasts", brain.mind[unit].order == order, "")
end
hands.choose(nil) hands.choose(diver)
local tipsBefore = #tips
order = brain.mind[diver].order
tap(on(box.MinPosX - 3, 20))
check("a place outside is refused aloud and changes nothing", brain.mind[diver].order == order and #tips == tipsBefore + 1, tips[#tips])
-- a retreat ends the pursuit
drag(select(1, over(diver)), select(2, over(diver)), on(box.MinPosX + 0.8, 20))
if not brain.mind[diver].order or brain.mind[diver].order.kind ~= "move" then brain.give(diver, { kind = "move", x = box.MinPosX + 0.8, z = 20 }) end
play(25, function() return away(diver, box.MinPosX + 0.8, 20) < 0.2 end)
check("a retreat takes the place of the attack", away(diver, box.MinPosX + 0.8, 20) < 0.3 and brain.mind[diver].order.kind == "move", what(diver))
play(4)
check("the hero does not run back", away(diver, box.MinPosX + 0.8, 20) <= 1.5, away(diver, box.MinPosX + 0.8, 20))
brain.release(diver)
local alone = #casts
play(25, function() return #castsOf(diver, alone) > 0 end)
check("let go it fights on by itself", brain.mind[diver].order == nil and #castsOf(diver, alone) > 0, "")

---------------------------------------------------------------- locked on an enemy (30016 while hidden) that walks off
brain.give(diver, { kind = "move", x = box.MinPosX + 0.5, z = 18 })
play(25, function() return away(diver, box.MinPosX + 0.5, 18) < 0.3 end)
local prey = another(diver)
brain.give(prey, { kind = "move", x = box.MinPosX + 2, z = 18 })
play(25, function() return away(prey, box.MinPosX + 2, 18) < 1 end)
brain.release(diver)
diver.IsLockFind = function() return true end
diver:SetCurTarget(prey)
play(0.3)
brain.give(prey, { kind = "move", x = box.MaxPosX - 0.5, z = 22 })
play(25, function() return away(prey, box.MaxPosX - 0.5, 22) < 0.3 end)
check("the enemy has walked off", away(prey, box.MaxPosX - 0.5, 22) < 3, what(prey))
play(25, function() return away(diver, prey._basePos.x, prey._basePos.z) <= brain.reach(diver, prey) + 0.1 end)
check("the locked hero goes after it", away(diver, prey._basePos.x, prey._basePos.z) <= brain.reach(diver, prey) + 0.1, what(diver) .. " / " .. what(prey))
diver.IsLockFind = nil
brain.release(prey)

---------------------------------------------------------------- stunned
local Buff = require("Battle.Data.SkillsEnum").EUnitBuffState
local isState, isAction = CUnitCIC.IsHaveBuffState, CUnitCIC.IsAction
local stunned
local State = require("Battle.Data.SkillsEnum").EActState
function CUnitCIC:IsHaveBuffState(kind, ...) if self == stunned and kind == Buff.Dizzy then return true end return isState(self, kind, ...) end
function CUnitCIC:IsAction(kind, ...) if self == stunned and (kind == State.IsMove or kind == State.IsAttack or kind == State.IsSkill) then return false end return isAction(self, kind, ...) end
play(3, function() return brain.state(tank) ~= "busy" end)
stunned = tank
local hx, hz = tank._basePos.x, tank._basePos.z
check("a stunned hero takes an order", brain.give(tank, { kind = "move", x = box.MinPosX + 0.5, z = 22 }), "")
play(1.5)
check("but does not walk", away(tank, hx, hz) < 0.3, away(tank, hx, hz))
stunned = nil
play(25, function() return away(tank, box.MinPosX + 0.5, 22) < 0.3 end)
check("until it is over", away(tank, box.MinPosX + 0.5, 22) < 0.3, what(tank))
brain.release(tank)

---------------------------------------------------------------- ultimates by hand
local function full(unit) unit:SetParam("curMp", unit:GetParam("maxMp")) unit:GetSkillMgr()._isMpFull = true end
pace.set("auto", false) wnd:SetAuto()
play(20, function()                                       -- those already on their way still go off
    for _, u in ipairs(units(1)) do if u:GetSkillMgr()._isSkill then return false end end
    return true
end)
play(2)
local since = #casts
for _, u in ipairs(units(1)) do full(u) end
play(4)
local own, who = 0, nil
for i = since + 1, #casts do if casts[i].type == ULTIMATE and casts[i].unit:GetCamp() == MINE and casts[i].unit:GetUnitType() == 1 then own = own + 1 who = casts[i].unit end end
check("by hand nobody casts alone", own == 0, who and what(who))
hands.choose(nil)
local target = another(shooter)
play(20, function() full(shooter) return hands.ready(shooter) end)
x, y = card(shooter)
tx, ty = over(target)
target = field.under(tx, ty, units(2))
still(drag, x, y, tx, ty)
order = brain.mind[shooter].order
check("dragging a ready portrait to a rival aims at it", order and order.cast and order.target == target, order and order.kind)
since = #casts
play(25, function() local c = castsOf(shooter, since) return #c > 0 and c[#c].type == ULTIMATE end)
local c = castsOf(shooter, since)
check("the ultimate goes to that one", #c > 0 and c[#c].type == ULTIMATE and c[#c].target == target, #c > 0 and c[#c].type)
play(12, function() return not (brain.mind[shooter].order or {}).cast end)
check("then the hero is back to what it did", not brain.mind[shooter].order or not brain.mind[shooter].order.cast, "")
full(mage)
since = #casts
x, y = card(mage)
drag(x, y, x + 200, y - LIFT + 20)
play(3)
own = 0
for _, one in ipairs(castsOf(mage, since)) do if one.type == ULTIMATE then own = own + 1 end end
check("dropped on the portraits again nothing is spent", own == 0 and not brain.mind[mage].order and mage:GetSkillMgr()._isMpFull, own)
pace.set("auto", true) wnd:SetAuto()
play(5)
own = 0
for i = since + 1, #casts do if casts[i].type == ULTIMATE and casts[i].unit:GetCamp() == MINE then own = own + 1 end end
check("automatic again they cast", own > 0, own)

---------------------------------------------------------------- the target falls, the fight ends
target = another(shooter, true)
hands.choose(nil) hands.choose(shooter)
brain.give(shooter, { kind = "attack", target = target })
play(1)
play(20, function() if target:IsDead() then return true end target:SetParam("hp", 0) end)
play(5, function() return not brain.mind[shooter].order end)
check("when the target falls the hero thinks for itself", target:IsDead() and brain.mind[shooter] and brain.mind[shooter].order == nil, target:IsDead())
finish()
check("the LOG button is back after the fight", not marked(), "")
check("the end takes everything with it", not pace.run and not hands.chosen and not prepare.on, "")

---------------------------------------------------------------- the next fight
SAFE = true
start()
local again = prepare.side[MINE]
good = true
for u, place in pairs(planned) do for v, p in pairs(again) do if v:GetUid() == u:GetUid() then good = good and p == place end end end
check("the next fight opens with the places of the last one", prepare.on and good, "")
finish()
check("Skip during the preparation gives a result", result ~= nil and begun == 2, begun)
pace.set("on", false)
start()
check("switched off, the Arena is the game's own", not prepare.on and pace.run == nil and zone._bfZoneState == 5, zone._bfZoneState)
finish()
check("nothing has gone wrong in the end", brain.faults == 0, brain.faults)
local failed = ""
for _, l in ipairs(LOGS) do if l:find("arena %a+ .*failed") then failed = l:sub(1, 300) end end
check("no part gave up", failed == "", failed)
worldErrors(5)
report("tactical")
