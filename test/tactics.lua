-- The panel of the Arena fight, by touch: choosing a hero, orders by tap and drag, team commands, what is known about the
-- chosen hero, and the camera. The camera here looks straight down; the real picture and fingers need the phone.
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
local pace, orders, command, lens, tactics = api.pace, api.orders, api.command, api.lens, api.tactics
check("the panel and the camera are there", lens ~= nil and tactics ~= nil, "")
if not tactics then return report("tactics") end
api.botShare = function() return 0.3 end
local MINE, THEIRS = orders.MINE, orders.THEIRS
local field = Battlefield:Instance()
local result, zone, wnd, mgr, camera
Event.AddListener("ProtoID_ArenaAttackResult", function(_, r) result = r end)
local CUnitCIC = require("Battle/Logic/Unit/CUnitCIC")
local fightInfo = CUnitCIC.UpdateFighInfo
function CUnitCIC:UpdateFighInfo(...)
    if SAFE then return self:RemoveAllFighgInfo() end
    return fightInfo(self, ...)
end

---------------------------------------------------------------- a finger and a camera
local W, H = 1080, 1920
rawset(UnityEngine.Screen, "width", W) rawset(UnityEngine.Screen, "height", H)
rawset(Stage, "inst", { height = H }) rawset(Stage, "isTouchOnUI", false)
local finger = { down = false, up = false, held = false }
local input = UnityEngine.Input
rawset(input, "GetMouseButtonDown", function() return finger.down end)
rawset(input, "GetMouseButtonUp", function() return finger.up end)
rawset(input, "GetMouseButton", function() return finger.held end)
local two = {}
rawset(input, "GetTouch", function(i) return { position = two[i + 1] } end)
local function at(x, y) rawset(input, "mousePosition", Vector3.New(x, y, 0)) end
local function frame() play(1 / 30) end
local function press(x, y) at(x, y) finger.down, finger.held = true, true frame() finger.down = false end
local function drag(x, y) at(x, y) frame() end
local function lift() finger.held, finger.up = false, true frame() finger.up = false end
local function tap(x, y) press(x, y) lift() end
local function start()
    HandlerArena.SendGetArenaAttack() play(1)
    local data = DataMgr.Get(ArenaData)
    result, zone = nil, nil
    HandlerArena.SendArenaAttack(data:GetTargetList()[1]:RoleId(), data:GetTargetList()[1]:Rank(), data:GetSelfData():Rank())
    play(20, function()
        zone = field:GetBFZone(field:GetBattlefiledID(BattleType.ENArena))
        return zone and zone._bfZoneState == 5 and zone._battleMgr ~= nil
    end)
    wnd, mgr = shown.WndBattleFighting, zone._cameraMgr
    local place = mgr._mainCameraTra
    camera = { orthographicSize = 8.8, DOKill = function() end, DOShakePosition = function(self) return { SetEase = function(e) return { SetUpdate = function() end } end } end }
    local function k() return camera.orthographicSize / (H / 2) end
    function camera:ScreenPointToRay(p)
        local c = place.position
        return { origin = { x = c.x + (p.x - W / 2) * k(), y = 50, z = c.z + (p.y - H / 2) * k() }, direction = { x = 0, y = -1, z = 0 } }
    end
    function camera:WorldToScreenPoint(p)
        local c = place.position
        return Vector3.New((p.x - c.x) / k() + W / 2, (p.z - c.z) / k() + H / 2, 10)
    end
    mgr._mainCamera, mgr._orthographic, mgr._battleCameras = camera, true, { Length = 1, [0] = camera }
    rawset(wnd, "GlobalToLocal", function(_, p) return p end)
    local box = orders.zoneOf({ GetBFID = function() return zone._battlefiledID end })
    mgr:StopCamera()
    place.position = Vector3.New((box.MinPosX + box.MaxPosX) / 2, 20, (box.MinPosZ + box.MaxPosZ) / 2)
    return box
end
local function side(camp)
    local list = {}
    pace.eachUnit(zone, function(u) if u:GetCamp() == camp then list[#list + 1] = u end end)
    table.sort(list, function(a, b) return a:GetUid() < b:GetUid() end)
    return list
end
local function on(unit) local s = camera:WorldToScreenPoint(unit._basePos) return s.x, s.y end
local function apart(list)      -- a hero whose body is not the nearest to a tap cannot be chosen by it
    for _, u in ipairs(list) do
        local alone = true
        pace.eachUnit(zone, function(o)
            if o ~= u and math.abs(o._basePos.x - u._basePos.x) + math.abs(o._basePos.z - u._basePos.z) < 0.4 then alone = false end
        end)
        if alone and orders.able(u) then return u end
    end
end
local function finish()
    step("skip", function() wnd:OnPassClick({ sender = wnd.btnPass }) end, 0)
    play(120, function() return result ~= nil end)
    play(5, function() return shown.WndBattleSettlement ~= nil end)
    step("close the result", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
    play(3)
end

---------------------------------------------------------------- choosing
math.randomseed(7)
pace.set("rate", 1) pace.set("rival", "off")
SAFE = true
local box = start()
local hero
play(8, function() hero = apart(side(MINE)) return hero ~= nil end)
check("nothing is open at first", not tactics.open and not PLATES.find("Tutup") and PLATES.find("CP 3/5"), "")
tap(on(hero))
check("a tap on a hero chooses it", tactics.chosen == hero and PLATES.find("Tutup") ~= nil, tactics.chosen)
check("and slows the fight down", pace.run.slow and pace.rate() == 0.1, pace.rate())
PLATES.press("Tutup")
check("closing brings the speed back", tactics.chosen == nil and pace.rate() == 1 and not PLATES.find("Tutup"), pace.rate())
pace.set("pick", "none")
tap(on(hero))
check("the slowing can be off", tactics.chosen == hero and pace.rate() == 1, pace.rate())
tactics.close()
pace.set("pick", "pause")
ComBtnUnit.OnBtnUnitSkillClick(wnd.com_BtnUnits, { sender = { iTagExt = hero:GetUid() } })
check("a tap on the portrait chooses too", tactics.chosen == hero and pace.run.paused, tactics.chosen)

---------------------------------------------------------------- orders, all planned in the pause
local foe = apart(side(THEIRS)) or side(THEIRS)[1]
tap(on(foe))
check("a tap on a rival is an attack", orders.one[hero] and orders.one[hero].target == foe, orders.one[hero])
check("the pause shows the plan", PLATES.find("PERINTAH", true) ~= nil and not orders.one[hero].started, "")
PLATES.press("Pindah")
local gx, gz = (box.MinPosX + box.MaxPosX) / 2, box.MinPosZ + 0.5
local s = camera:WorldToScreenPoint({ x = gx, y = 0, z = gz })
tap(s.x, s.y)
local order = orders.one[hero]
check("the button and a tap make a walk", order and order.kind == "move" and math.abs(order.x - gx) < 0.05 and math.abs(order.z - gz) < 0.05, order and order.kind)
check("the place is shown", PLATES.find("TUJUAN", true) ~= nil, "")
press(on(hero)) drag(s.x + 200, s.y + 100) drag(s.x + 220, s.y + 100) lift()
check("a drag from the hero makes one too", orders.one[hero].kind == "move" and orders.one[hero].x > gx + 1, orders.one[hero].x)
check("and leaves the camera alone", not lens.moved(), "")
orders.cancel(hero)
-- a second finger takes the walk back and zooms
press(on(hero)) drag(s.x, s.y)
two = { Vector2.New(400, 900), Vector2.New(600, 900) } rawset(input, "touchCount", 2) frame()
two = { Vector2.New(350, 900), Vector2.New(650, 900) } frame()
rawset(input, "touchCount", 0) lift()
check("two fingers zoom", lens.moved() and math.abs(camera.orthographicSize - 8.8 / 1.5) < 0.01, camera.orthographicSize)
check("and cancel the walk", orders.one[hero] == nil, "")
tap(on(foe))
check("a tap still meets its hero", orders.one[hero] and orders.one[hero].target == foe, "")
PLATES.press("Jaga")
local friend
for _, u in ipairs(side(MINE)) do if u ~= hero then friend = u end end
ComBtnUnit.OnBtnUnitSkillClick(wnd.com_BtnUnits, { sender = { iTagExt = friend:GetUid() } })
check("the portrait names whom to guard", orders.guard[hero] == friend and tactics.chosen == hero, "")
PLATES.press("Ultimate:\notomatis")
check("the ultimate can be held", orders.ult[hero] and orders.ult[hero].how == "hold", "")
PLATES.press("Lepas\nultimate")
check("and is not released empty", not orders.ult[hero].open, "")
PLATES.press("Auto")
check("everything can go back to automatic", not orders.ult[hero] and not orders.guard[hero] and not orders.one[hero], "")
PLATES.press("Fokus\n1 CP")
tap(on(foe))
check("a focus is tapped", command.active(MINE) and command.active(MINE).target == foe and command.team[MINE].points == 2, command.team[MINE].points)
play(0.3)
check("the points are shown", PLATES.find("CP 2/5"), "")

---------------------------------------------------------------- what is known
local rival = side(THEIRS)[1]
rival:SetCurTarget(hero)
local about = tactics.about(hero)
local aims = false
for _, u in ipairs(about.aims) do aims = aims or u == rival end
check("who aims at the hero", aims, #about.aims)
check("aiming is not hitting", #about.hits == 0, #about.hits)
hero:ApplyDamage({ _uid = rival:GetUid(), _hpOffset = 0 }, 0, {})
check("who hit it", tactics.about(hero).hits[1] == rival, #tactics.about(hero).hits)
hero:ApplyDamage({ _uid = friend:GetUid(), _hpOffset = 0 }, require("Battle.DefineEnum").EHurtTextType.Cure, {})
check("who healed it", tactics.about(hero).heals[1] == friend, #tactics.about(hero).heals)
play(0.3)
check("signs on the heroes", PLATES.find("MENGINCAR", true) and PLATES.find("HEAL", true), "")

---------------------------------------------------------------- the camera
lens.reset()
local home = mgr._mainCameraTra.position
local hx, hz = home.x, home.z
check("reset gives the size back", camera.orthographicSize == 8.8 and not lens.moved(), camera.orthographicSize)
local free = { x = 540, y = 100 }
press(free.x, free.y) drag(free.x + 100, free.y) drag(free.x + 150, free.y) lift()
check("a drag over the ground moves the picture", lens.moved() and mgr._mainCameraTra.position.x < hx - 0.5, mgr._mainCameraTra.position.x - hx)
press(free.x, free.y) for i = 1, 40 do drag(free.x + i * 200, free.y) end lift()
local mx = lens.ground(W / 2, H / 2)
check("not past the arena", mx >= box.MinPosX - 1.01, mx)
PLATES.press("Reset\nkamera")
check("the button resets it", not lens.moved() and math.abs(mgr._mainCameraTra.position.x - hx) < 1e-6, "")
PLATES.press("Ikuti\nhero")
play(2)
mx = lens.ground(W / 2, H / 2)
check("it follows the hero", lens.follow == hero and math.abs(mx - hero._basePos.x) < 0.1, mx - hero._basePos.x)
press(free.x, free.y) drag(free.x + 100, free.y) drag(free.x + 150, free.y) lift()
check("a drag ends the following", lens.follow == nil and lens.moved(), "")
rawset(Stage, "isTouchOnUI", true)
local before = tactics.chosen
tap(on(foe))
rawset(Stage, "isTouchOnUI", false)
check("a touch on a button is no tap on the arena", tactics.chosen == before and orders.one[hero] == nil, "")
tactics.close()
check("closing ends its pause", not pace.run.paused, "")
lens.reset()
-- moments
pace.set("film", true) pace.set("cinema", true)
play(1)
orders.onCast[1](hero)
check("an ultimate slows down for a moment", pace.rate() < 0.5 and pace.run.film, pace.rate())
play(0.5)
check("and the camera goes there", camera.orthographicSize < 8.8, camera.orthographicSize)
play(1.6)
check("then both are over", pace.rate() == 1 and camera.orthographicSize == 8.8 and mgr._mainCameraTra.position.x == hx, pace.rate())
orders.onCast[1](hero)
check("not again at once", not pace.run.film, "")
play(8)
tactics.choose(hero)
pace.pause(true)
orders.onCast[1](hero)
check("no film in a pause or while choosing", not pace.run.film and pace.run.paused and camera.orthographicSize == 8.8, "")

---------------------------------------------------------------- Skip and the next fight
lens.zoom(1.5)
SAFE = false
finish()
check("the camera went back", camera.orthographicSize == 8.8, camera.orthographicSize)
check("nothing stays chosen", tactics.chosen == nil and not tactics.open and pace.run == nil, "")
start()
check("the next fight starts clean", pace.rate() == 1 and not pace.run.paused and not lens.moved() and PLATES.find("CP 3/5"), pace.rate())
finish()
local logs = io.open("data/offline_log.txt"):read("*a")
check("no trouble in the log", not logs:find("arena p%w+ .-failed"), logs:match("arena p[^\n]*"))
worldErrors(5)
report("tactics")
