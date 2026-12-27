-- The picture of a tactical Arena fight: the Behemoth and the Mecha are drawn smaller, turn see-through in front of heroes
-- and the camera steps back a little, and none of it reaches the fight: the same start gives the same fight with and without.
-- Shots start at the bones of the drawn model here as on the phone. How it looks needs the phone.
-- sight.lua child SEED LOOK OUT fights once and writes what happened; without arguments: the whole test.
arg = arg or {}
local child = arg[1] == "child"
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
if not child then
    local looks, jobs = { "none", "default", "original", "small" }, {}
    os.execute("ln -sfn ../mod mod")
    for _, seed in ipairs({ 1, 2, 3, 18 }) do          -- 18: somebody leaves the picture, which is rare
        for _, look in ipairs(looks) do
            local dir = "run" .. seed .. look
            os.execute("mkdir " .. dir .. " && cp *.* " .. dir)
            jobs[#jobs + 1] = { seed = seed, look = look, dir = dir, pipe = io.popen(string.format(
                "cd %s && luajit sight.lua child %d %s trace.txt 2>&1", dir, seed, look)) }
        end
    end
    local first
    local together = {}
    for _, job in ipairs(jobs) do
        local name = "fight " .. job.seed .. ", " .. job.look
        local out = job.pipe:read("*a")
        job.pipe:close()
        local f = io.open(job.dir .. "/trace.txt")
        local trace = f and f:read("*a") or ""
        if f then f:close() end
        check(name .. ": fought to its end", #trace > 200 and trace:find("win true") or trace:find("win false"), out:sub(-600))
        for line in out:gmatch("[^\n]+") do if line:find("^FAIL") or line:find("^ok") then print((line:gsub("^(%S+%s+)", "%1" .. name .. ": "))) end end
        if job.look == "none" then first = trace else check(name .. ": is the same fight", trace == first, "another course") end
        for key, n in out:gmatch("SEEN (%S+) (%d+)") do together[key] = (together[key] or 0) + n end
    end
    -- otherwise the comparison says nothing
    for _, key in ipairs({ "behemoth", "mecha", "covered", "zoomed" }) do check("the fights had it: " .. key, (together[key] or 0) > 0, together[key]) end
end

local clock = os.time
os.time = function(t) if t then return clock(t) end return 1790000000 + math.floor(WORLD and WORLD.time or 0) end
dofile("crawl.lua")
dofile("world.lua")
local seed, look = tonumber(arg[2]) or 1, arg[3] or "default"
math.randomseed(seed)
local heroes = { 10019, 20019, 30019, 40006, 50006, 30014, 30015, 30016, 30017, 30018, 40002, 50004, 40003 }
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    local places = {}
    for i = 1, 5 do
        S.heroes[100 + i] = { id = 100 + i, baseId = table.remove(heroes, math.random(#heroes)), star = 13, lv = 248, lock = 0 }
        places[i] = (100 + i) .. "," .. i .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
    if look ~= "default" then S.sight = { on = look ~= "none", behemoth = look == "original" and 100 or 75, mecha = look == "original" and 100 or 75 } end
end)
local shown = live()
open("WndMainUI")
LateUpdate = function() LateUpdateBeat() end          -- main.lua hides it here; on the phone the engine keeps the first one
local api = package.loaded["Offline/Server"].Api
local pace, brain, field, prepare, hands, sight = api.pace, api.brain, api.field, api.prepare, api.hands, api.sight
check("it is there", sight ~= nil, "no Sight module")
if not sight then return report("sight") end
api.matched = function() return 1, 0.5 end          -- even sides: long enough for both Behemoths
PlayerPrefsModel.FirstBattleSpeed(1)
PlayerPrefsModel.SetBattleAutoBehemoth(1)          -- the player's Behemoth comes by itself too
local battle = Battlefield:Instance()
local result, zone, wnd
Event.AddListener("ProtoID_ArenaAttackResult", function(_, r) result = r end)

---------------------------------------------------------------- the camera and the models of the phone
local W, H, HALF, YAW = 1080, 1920, 8.8, math.rad(50)
rawset(UnityEngine.Screen, "width", W) rawset(UnityEngine.Screen, "height", H)
rawset(Stage, "inst", { height = H }) rawset(Stage, "isTouchOnUI", false)
local LOOK = { x = 35.07, z = 20 }
local camera = { orthographicSize = HALF, DOKill = function() end, Equals = function() return false end,
    DOShakePosition = function() return { SetEase = function() return { SetUpdate = function() end } end } end }
function camera:ScreenPointToRay(p)
    local k = self.orthographicSize / (H / 2)
    local right, up = (p.x - W / 2) * k, (p.y - H / 2) * k
    return { origin = { x = LOOK.x - math.cos(YAW) * 30 + math.sin(YAW) * up, y = 2.88 + math.sin(YAW) * 30 + math.cos(YAW) * up, z = LOOK.z - right },
        direction = { x = math.cos(YAW), y = -math.sin(YAW), z = 0 } }
end
rawset(typeof(UnityEngine), "SkinnedMeshRenderer", { __name = "SkinnedMeshRenderer" })
local alive, made = {}, 0
local function material(shader, blend)
    local m = { shader = { name = shader }, renderQueue = 3000, values = { _DstBlend = blend, _Color = Color.New(1, 1, 1, 1) } }
    function m:Equals(o) return o == nil and self.gone or self == o end
    function m:GetColor(k) return self.values[k] end
    function m:SetColor(k, v) self.values[k] = v end
    function m:SetFloat(k, v) self.values[k] = v end
    function m:HasInt() return false end
    function m:HasFloat() return false end
    function m:HasTexture() return false end
    function m:copy()
        local c = material(shader, blend)
        for k, v in pairs(self.values) do c.values[k] = v end
        made = made + 1
        alive[c] = true
        return c
    end
    return m
end
local function list(...) local l = { Length = select("#", ...) } for i = 1, l.Length do l[i - 1] = (select(i, ...)) end return l end
-- one kind of material for all of a kind, as in the game's files
local SKIN = { behemoth = list(material("KYEffect/CharHoloToonMask", 10)), mecha = list(material("Custom/CharBaseToonMask", 0)) }
local function skin(kind)
    local now = SKIN[kind]
    return setmetatable({ Equals = function(_, o) return false end, gameObject = { Equals = function() return false end }, name = "Mesh_Body",
        SetPropertyBlock = function() end }, {
        __index = function(_, k)
            if k == "sharedMaterials" then return now end
            if k == "materials" then local l = { Length = now.Length } for i = 0, now.Length - 1 do l[i] = now[i]:copy() end now = l return l end
        end,
        __newindex = function(_, k, v) if k ~= "sharedMaterials" then error("no " .. k) end now = v end })
end
local destroy = GameObject.Destroy
rawset(GameObject, "Destroy", function(o) if alive[o] then alive[o], o.gone = nil, true else return destroy(o) end end)
local KIND = { [2] = "mecha", [6] = "behemoth" }
local skins = setmetatable({}, { __mode = "k" })
local function dress(unit)
    local kind, tr = KIND[unit:GetUnitType()], unit._unitRender and unit._unitRender:GetRenderTra()
    if not kind or not tr or skins[tr] then return end
    skins[tr] = skin(kind)
    rawset(tr, "GetComponentsInChildren", function(_, what) return what == UnityEngine.SkinnedMeshRenderer and list(skins[tr]) or list() end)
end

local function each(fn)          -- the Mecha that leads a team and the Behemoth that was called are not in the game's list
    pace.eachUnit(zone, fn)
    for _, team in ipairs({ zone._attackerTeam or false, zone._curTargetTeam or false }) do
        for _, u in ipairs({ team and team._teamLeader or false, team and team:GetBehemoth() or false }) do if u and not u:IsDead() then fn(u) end end
    end
end

---------------------------------------------------------------- a fight
local function start()
    HandlerArena.SendGetArenaAttack() play(1)
    local data = DataMgr.Get(ArenaData)
    math.randomseed(seed)
    result, zone, wnd = nil, nil, nil
    HandlerArena.SendArenaAttack(data:GetTargetList()[1]:RoleId(), data:GetTargetList()[1]:Rank(), data:GetSelfData():Rank())
    play(20, function()
        zone = battle:GetBFZone(battle:GetBattlefiledID(BattleType.ENArena))
        wnd = shown.WndBattleFighting
        if prepare.on then
            zone._cameraMgr._mainCamera, zone._cameraMgr._battleCameras, zone._cameraMgr._orthographic = camera, list(camera), true
            rawset(wnd, "GlobalToLocal", function(_, p) return p end)
            rawset(wnd.com_BtnUnits, "x", 0) rawset(wnd.com_BtnUnits, "y", 1520)
            math.randomseed(seed)
            prepare.finish()
        end
        return zone and zone._bfZoneState == 5
    end)
end
local SHARE = { none = { 1, 1 }, default = { 0.75, 0.85 }, original = { 1, 1 }, small = { 0.75, 0.75 } }
local want = { behemoth = SHARE[look][1], mecha = SHARE[look][2] }
local seen = { behemoth = 0, mecha = 0, covered = 0, zoomed = 0 }
local wrong = { fight = 0, drawn = 0, camera = 0 }
local function size(unit) local tr = unit._unitRender and unit._unitRender:GetRenderTra() return tr and tr.localScale.x end
local quiet
pace.onStep[#pace.onStep + 1] = function(run)
    if quiet or not zone then return end
    each(function(u) dress(u) local now = size(u) if now and now ~= 1 then wrong.fight = wrong.fight + 1 end end)
end
pace.onLate[#pace.onLate + 1] = function(run)
    if quiet or run.rush or not zone or not zone._battleMgr then return end
    each(function(u)
        local kind, now = KIND[u:GetUnitType()], size(u)
        if now and sight.big[u._unitRender] or now and not kind then
            if math.abs(now - (kind and want[kind] or 1)) > 1e-6 then wrong.drawn = wrong.drawn + 1 end
            if kind then seen[kind] = seen[kind] + 1 end
        end
    end)
    if next(sight.covered) then seen.covered = seen.covered + 1 end
    if camera.orthographicSize > HALF then seen.zoomed = seen.zoomed + 1 end
    if camera.orthographicSize > HALF * 1.0801 or camera.orthographicSize < HALF - 1e-9 then wrong.camera = wrong.camera + 1 end
end
local function left() local n = 0 for _ in pairs(alive) do n = n + 1 end return n end
local function faults() local l = {} for k in pairs(sight.faults) do l[#l + 1] = k end return table.concat(l, " ") end

if child then
    local trace, steps = {}, 0
    local attack = require("Battle.Logic.AI.AttackFsm")
    local useSkill = attack.UseSkill
    function attack:UseSkill(skill, ...)
        trace[#trace + 1] = "cast " .. self._unit:GetUid() .. " " .. tostring(skill._sid) .. " > " .. tostring(self._unit:GetCurTargetUID()) .. " " .. zone._curBattleTime
        return useSkill(self, skill, ...)
    end
    local function state()
        local l = {}
        pace.eachUnit(zone, function(u) l[#l + 1] = string.format("%s %.6f %.6f %.6f %.6f", u:GetUid(), u:GetParam("hp"), u:GetParam("curMp"), u._basePos.x, u._basePos.z) end)
        table.sort(l)
        return table.concat(l, "\n")
    end
    local last = ""
    pace.onStep[#pace.onStep + 1] = function()
        if not zone or not zone._battleMgr then return end
        steps, last = steps + 1, state()
        if steps % 10 == 0 then trace[#trace + 1] = last end
    end
    pace.set("rate", 1)
    start()
    play(2000, function() return result ~= nil end, 1 / 30)
    local late = zone._curBattleTime
    check("the fight never meets a changed size", wrong.fight == 0, wrong.fight)
    check("and every picture has the chosen one", wrong.drawn == 0, wrong.drawn)
    check("the camera stays within its bound", wrong.camera == 0, wrong.camera)
    check("nothing failed", faults() == "", faults())
    play(5, function() return shown.WndBattleSettlement ~= nil end)
    step("close the result", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
    play(3)
    check("no copy of a material is left", left() == 0 and next(sight.big) == nil, left())
    check("the camera is back", math.abs(camera.orthographicSize - HALF) < 1e-9, camera.orthographicSize)
    for key, n in pairs(seen) do print("SEEN " .. key .. " " .. n) end
    worldErrors(3)
    local f = io.open(arg[4], "w")
    f:write(table.concat(trace, "\n"), "\n", last, "\ntime ", tostring(late), "\nwin ", tostring(result and result.isWin), "\n")
    f:close()
    return
end

---------------------------------------------------------------- one behind another, by hand
-- the fight stands still while the pieces are set; everybody else is far away
start()
local run = pace.run
local mine, theirs, big
play(60, function()
    big, mine, theirs = {}, {}, {}
    each(function(u)
        dress(u)
        u:SetParam("hp", u:GetParam("maxHp"))          -- nobody falls before all are there
        if KIND[u:GetUnitType()] then big[KIND[u:GetUnitType()] .. u:GetCamp()] = u
        elseif u:GetUnitType() == 1 and not u:SymbioticTag() then local l = u:GetCamp() == 1 and mine or theirs l[#l + 1] = u end
    end)
    return big.behemoth1 and big.mecha1 and big.behemoth2 and big.mecha2
end)
check("both teams have both large models", big.behemoth1 and big.mecha1 and big.behemoth2 and big.mecha2, "")
if not (big.behemoth1 and big.mecha1 and big.behemoth2 and big.mecha2) or #mine < 3 or #theirs < 2 then check("enough heroes", false, #mine .. " " .. #theirs) return report("sight") end
quiet = true
run.hold = function() return true end
local places = {}
each(function(u) places[u] = u._basePos end)
local function put(u, x, z) u._basePos = Vector3.New(x, places[u].y, z) end
local function clear()
    local i = 0
    each(function(u) i = i + 1 put(u, 300 + i * 20, 20) end)
end
local function wait(s) play(s, nil, 1 / 30) end
clear() wait(0.1)
local one = { b1 = sight.big[big.behemoth1._unitRender], m1 = sight.big[big.mecha1._unitRender], b2 = sight.big[big.behemoth2._unitRender], m2 = sight.big[big.mecha2._unitRender] }
local function shine(u) local s = skins[u._unitRender:GetRenderTra()].sharedMaterials[0] return s.values._Color.a, s.renderQueue, s.values._DstBlend end
local function near(a, b) return math.abs(a - b) < 1e-6 end
check("all four are known", one.b1 and one.m1 and one.b2 and one.m2, "")
-- up the picture is a higher x: whoever has the lower x is nearer to the camera
wait(1.5)
check("alone they are solid", near(shine(big.behemoth1), 1) and left() == 0, shine(big.behemoth1))
put(big.behemoth1, 34, 20) put(mine[1], 35, 20) wait(0.05)
local soft = shine(big.behemoth1)
check("it fades and does not jump", soft < 1 and soft > 0.6, soft)
wait(0.5)
local a, queue, blend = shine(big.behemoth1)
check("one hero behind the Behemoth: 60 percent", near(a, 0.6), a)
check("drawn over the hero's face, blended", queue == 3001 and blend == 10, queue .. " " .. tostring(blend))
check("nobody else fades", near(shine(big.mecha1), 1) and near(shine(big.behemoth2), 1) and near(shine(big.mecha2), 1), "")
check("the material both teams share is untouched", SKIN.behemoth[0].values._Color.a == 1 and SKIN.behemoth[0].renderQueue == 3000, "")
local before = made
wait(3)
check("no new copies while it lasts", made == before and left() == 1, made - before)
put(theirs[1], 35, 20.3) wait(0.5)
check("two heroes, of either team: 35 percent", near(shine(big.behemoth1), 0.35), shine(big.behemoth1))
hands.choose(mine[1]) wait(0.5)
check("the chosen one: 20 percent", near(shine(big.behemoth1), 0.2), shine(big.behemoth1))
hands.choose(nil) wait(1)
check("chosen no more: 35 percent", near(shine(big.behemoth1), 0.35), shine(big.behemoth1))
put(mine[1], 300, 20) wait(1)
check("a rival alone: 60 percent", near(shine(big.behemoth1), 0.6) and sight.covered[theirs[1]], shine(big.behemoth1))
local isAction = theirs[1].IsAction
theirs[1].IsAction = function() return false end
wait(1)
check("one that hides is not given away", near(shine(big.behemoth1), 1) and not sight.covered[theirs[1]], shine(big.behemoth1))
theirs[1].IsAction = nil
check("the check still asks the game", theirs[1].IsAction == isAction, "")
clear() wait(1)
check("free again it is solid and the copies are gone", near(shine(big.behemoth1), 1) and left() == 0, left())
put(big.behemoth1, 35, 20) put(mine[1], 33.6, 20) wait(0.5)
check("a hero in front does not count", near(shine(big.behemoth1), 1) and not sight.covered[mine[1]], shine(big.behemoth1))
put(mine[1], 36, 23) wait(0.5)
check("nor one beside it", near(shine(big.behemoth1), 1), shine(big.behemoth1))
-- one that goes to and fro at the edge does not make it flicker
clear() put(big.behemoth1, 34, 20)
local turns, was = 0, 1
for i = 1, 40 do
    put(mine[1], 35, 20 + (i % 2 == 0 and 1.1 or 1.25)) wait(0.1)
    local goal = one.b1.goal
    if goal ~= was then turns, was = turns + 1, goal end
end
check("no flicker at the edge", turns <= 1, turns)
clear() put(big.mecha2, 34, 20) put(mine[2], 34.6, 20) put(big.behemoth1, 30, 16) put(mine[3], 31, 16) wait(0.6)
check("each model for itself, the rival's Mecha too", near(shine(big.mecha2), 0.6) and near(shine(big.behemoth1), 0.6) and near(shine(big.mecha1), 1), shine(big.mecha2))
check("its opaque blending is changed on the copy only", select(3, shine(big.mecha2)) == 10 and SKIN.mecha[0].values._DstBlend == 0, "")
big.mecha2._unitRender._bHighLayer = true wait(0.05)
check("solid at once for its own ultimate", near(shine(big.mecha2), 1), shine(big.mecha2))
big.mecha2._unitRender._bHighLayer = false

-- sizes
local function drawn(u) return u._unitRender:GetRenderTra().localScale.x end
local feet = big.behemoth1._unitRender:GetRenderTra().position
check("smaller in the picture", near(drawn(big.behemoth1), 0.75) and near(drawn(big.mecha1), 0.85) and near(drawn(mine[1]), 1), drawn(big.behemoth1))
sight.set("behemoth", 100) wait(0.05)
local now = big.behemoth1._unitRender:GetRenderTra().position
check("the original size is chosen in the fight", near(drawn(big.behemoth1), 1) and near(drawn(big.mecha1), 0.85), drawn(big.behemoth1))
check("the feet stay", near(feet.x, now.x) and near(feet.y, now.y) and near(feet.z, now.z), "")
sight.set("behemoth", 75) wait(1)
check("and back, once", near(drawn(big.behemoth1), 0.75), drawn(big.behemoth1))
-- the game grows a model for its ultimate and writes the size itself, between two pictures
local tr = big.behemoth1._unitRender:GetRenderTra()
tr.localScale = Vector3.New(1.5, 1.5, 1.5) wait(0.05)
check("its own growing is kept", near(drawn(big.behemoth1), 1.5 * 0.75), drawn(big.behemoth1))
tr.localScale = Vector3.New(1, 1, 1) wait(0.05)
check("and ends", near(drawn(big.behemoth1), 0.75), drawn(big.behemoth1))
do
    local mgr, bar = big.mecha1._unitRender._zoneGOMgr, GameObject.New("BattleHpUI").transform
    bar:SetParent(big.mecha1._unitRender:GetRenderTra(), false)
    mgr.GetBattleHpUI = function(_, uid) return uid == big.mecha1:GetUid() and bar or nil end
    one.m1.bar = nil wait(0.05)
    check("life and energy stay as large as they were", near(bar.localScale.x * drawn(big.mecha1), 1), bar.localScale.x)
    mgr.GetBattleHpUI = nil
end

-- the camera
clear() wait(6)
local bound = camera.orthographicSize
check("nobody in the picture, nothing to step back for", bound <= HALF * 1.0801, bound)
each(function(u) put(u, 35, 20) end)
wait(6)
check("everybody in the middle: the game's own framing", near(camera.orthographicSize, HALF), camera.orthographicSize)
run.hold = nil pace.run.zone.OnBattleUpdate = function() end
put(mine[1], 35, 24.9) wait(0.2)
local little = camera.orthographicSize
check("somebody at the edge: slowly back", little > HALF and little < HALF * 1.02, little)
wait(4)
check("never far", camera.orthographicSize > HALF * 1.02 and camera.orthographicSize <= HALF * 1.0801, camera.orthographicSize)
local touching = field.touching
local far = camera.orthographicSize
field.touching = function() return true end
put(mine[1], 35, 20) wait(4)
check("not while somebody aims", camera.orthographicSize == far, camera.orthographicSize)
field.touching = touching
wait(1)
check("nor at once", camera.orthographicSize == far, camera.orthographicSize)
wait(8)
check("then gently home", near(camera.orthographicSize, HALF), camera.orthographicSize)
put(mine[1], 35, 24.9) wait(3)
clear() put(big.behemoth1, 34, 20) put(mine[1], 35, 20) wait(0.5)
check("see-through and stepped back before Skip", left() > 0 and camera.orthographicSize > HALF, left())

---------------------------------------------------------------- it ends
for u, at in pairs(places) do u._basePos = at end
pace.run.zone.OnBattleUpdate = nil
local models = {}
for name, u in pairs(big) do models[name] = u._unitRender:GetRenderTra() end
step("skip", function() wnd:OnPassClick({ sender = wnd.btnPass }) end, 0)
local whole = true
for _, t in pairs(models) do whole = whole and near(t.localScale.x, 1) end
check("Skip puts everything back", whole and left() == 0 and near(camera.orthographicSize, HALF) and next(sight.big) == nil, left())
play(120, function() return result ~= nil end)
play(5, function() return shown.WndBattleSettlement ~= nil end)
step("close the result", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
play(3)
check("nothing is left of it", left() == 0 and next(sight.big) == nil and not field.over, left())

-- the next one starts afresh; a part that fails takes only itself away
quiet = false
wrong.drawn = 0
start()
play(3)
check("the next fight has it again", next(sight.big) ~= nil and wrong.drawn == 0 and wrong.fight == 0, wrong.drawn)
local index = pace.run and next(sight.big)
quiet = true
if index then
    index.GetRenderTra = function() error("no model", 0) end
    play(0.5)
    index.GetRenderTra = nil
    check("a part that fails is off, the fight goes on", sight.faults.size and pace.run and pace.run.zone == zone, faults())
end
-- a model that goes back to the game is as the game gave it
local render, info = next(sight.big)
if render then
    local model = render:GetRenderTra()
    render:Destroy()
    check("a model given back is whole", near(model.localScale.x, 1) and not sight.big[render], model.localScale.x)
end
step("skip", function() wnd:OnPassClick({ sender = wnd.btnPass }) end, 0)
play(120, function() return result ~= nil end)
play(5, function() return shown.WndBattleSettlement ~= nil end)
step("close the result", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
play(3)

-- the Arena of the game itself and every other mode
pace.set("on", false)
quiet = false
wrong.drawn = 0
HandlerArena.SendGetArenaAttack() play(1)
result = nil
do
    local data = DataMgr.Get(ArenaData)
    HandlerArena.SendArenaAttack(data:GetTargetList()[1]:RoleId(), data:GetTargetList()[1]:Rank(), data:GetSelfData():Rank())
    play(10)
    zone = battle:GetBFZone(battle:GetBattlefiledID(BattleType.ENArena))
    local all = true
    if zone then each(function(u) local s = size(u) all = all and (not s or near(s, 1)) end) end
    check("Mode asli: untouched", zone and all and next(sight.big) == nil and not field.over, "")
end
report("sight")
