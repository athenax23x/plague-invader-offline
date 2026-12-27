-- Runs the client's own battle engine in the simulator, to see what a fight really does. The Unity objects it moves
-- are stand-ins: units, projectiles and summons go in straight lines, nothing is drawn or animated.
-- Use after crawl.lua and live(): call install() before api.startBattle, then run(battleType).
local V3, Quat = Vector3, Quaternion
require("Battle/Utility/BattleHelperUtility")
local BFU = BattleHelperUtility

local tweens, agents = {}, {}
local function copyv(p) return V3.New(p.x, p.y, p.z) end
local function quatOf(v)
    if getmetatable(v) == Quat then return v end
    return Quat.Euler(v.x, v.y, v.z)
end

local newTransform
local goNew
local function newAgent(tr)
    local a = { tr = tr, speed = 3, radius = 0.3, isStopped = false }
    a.SetDestination = function(self, p) self.dest = copyv(p) return true end
    a.Move = function(self, d) local p = self.tr.position self.tr.position = V3.New(p.x + d.x, p.y + d.y, p.z + d.z) end
    a.ResetPath = function(self) self.dest = nil end
    a.Warp = function(self, p) self.tr.position = copyv(p) return true end
    a.Stop = function(self) self.isStopped = true end
    a.Resume = function(self) self.isStopped = false end
    agents[#agents + 1] = a
    return setmetatable(a, { __index = function() return nil end })
end

local function newGO(tr, name)
    local go = { transform = tr, layer = 0, name = name or "go", activeSelf = true, components = {} }
    go.GetComponent = function(self, kind) return self.components[tostring(kind)] end
    go.AddComponent = function(self, kind)
        local c
        if tostring(kind):find("NavMeshAgent") or kind == UnityEngine.AI.NavMeshAgent then
            c = newAgent(tr)
            self.components["NavMeshAgent"] = c
        else
            c = setmetatable({}, { __index = function() return function() end end })
        end
        self.components[tostring(kind)] = c
        return c
    end
    go.SetActive = function(self, on) self.activeSelf = on end
    go.Equals = function() return false end
    local base = goNew and goNew(name or "go")
    go.gameObject = go
    go.mockTr = base and base.transform
    return setmetatable(go, { __index = function(_, k) return base and base[k] end })
end

newTransform = function(pos, name)
    local data = { position = pos and copyv(pos) or V3.New(0, 0, 0), rotation = Quat.Euler(0, 0, 0),
        localPosition = V3.New(0, 0, 0), localScale = V3.New(1, 1, 1) }
    local tr = {}
    data.gameObject = newGO(tr, name)
    data.transform = tr
    data.Equals = function() return false end
    data.SetParent = function() end
    data.Find = function() return nil end
    data.DOKill = function() end
    data.SetActive = function() end
    data.LookAt = function(self, p)
        local x = self.position
        local d = V3.New(p.x - x.x, 0, p.z - x.z)
        if d.x ~= 0 or d.z ~= 0 then data.rotation = Quat.Euler(0, math.deg(math.atan2(d.x, d.z)), 0) end
    end
    local function tweenTo(self, target, seconds)
        tweens[#tweens + 1] = { tr = tr, from = copyv(data.position), to = copyv(target), left = seconds or 0, total = seconds or 0 }
        return setmetatable({}, { __index = function(t) return function() return t end end })
    end
    data.DOMove = tweenTo
    data.DOMoveX = function(self, x, s) return tweenTo(self, V3.New(x, data.position.y, data.position.z), s) end
    data.DOMoveY = function(self, y, s) return tweenTo(self, V3.New(data.position.x, y, data.position.z), s) end
    data.DOMoveZ = function(self, z, s) return tweenTo(self, V3.New(data.position.x, data.position.y, z), s) end
    data.DOLookAt = function(self, p) data.LookAt(self, p) return setmetatable({}, { __index = function(t) return function() return t end end }) end
    data.RotateAround = function() end
    data.Rotate = function() end
    data.Translate = function(self, d) local p = data.position data.position = V3.New(p.x + d.x, p.y + d.y, p.z + d.z) end
    setmetatable(tr, {
        __index = function(_, k)
            -- Unity hands out copies: a script that changes what it read must not move the object
            if k == "position" or k == "localPosition" then return copyv(data[k]) end
            if k == "localRotation" or k == "rotation" then return Quat.New(data.rotation.x, data.rotation.y, data.rotation.z, data.rotation.w) end
            if k == "eulerAngles" or k == "localEulerAngles" then return data.rotation.eulerAngles end
            if k == "forward" then return data.rotation * V3.New(0, 0, 1) end
            if k == "right" then return data.rotation * V3.New(1, 0, 0) end
            if data[k] ~= nil then return data[k] end
            local base = rawget(data.gameObject, "mockTr")
            return base and base[k]
        end,
        __newindex = function(_, k, v)
            if k == "localRotation" or k == "rotation" then data.rotation = quatOf(v)
            elseif k == "eulerAngles" or k == "localEulerAngles" then data.rotation = Quat.Euler(v.x, v.y, v.z)
            elseif k == "position" then data.position = copyv(v)
            else data[k] = v end
        end })
    return tr
end

-- the C# object manager of a battlefield
local function newObjMgr()
    local units, summons = {}, {}
    local M = {}
    local function unit(uid, camp) return units[tostring(camp) .. ":" .. tostring(uid)] or units["1:" .. tostring(uid)] or units["2:" .. tostring(uid)] end
    local function at(uid, camp) local u = unit(uid, camp) return u and u.position or V3.New(0, 0, 0) end
    local function summon(uid, from, to, time, follow)
        local tr = newTransform(from, "summon" .. tostring(uid))
        summons[uid] = tr
        if to and time and time > 0 then
            tweens[#tweens + 1] = { tr = tr, from = copyv(from), to = copyv(to), left = time, total = time, follow = follow }
        elseif to then tr.position = to end
        return tr
    end
    function M:CreateAndGetUnitGO(uid, camp, x, y, z, deg)
        local tr = newTransform(V3.New(x, y, z), "unit" .. tostring(uid))
        tr.rotation = Quat.Euler(0, deg or 0, 0)
        units[tostring(camp) .. ":" .. tostring(uid)] = tr
        return tr
    end
    function M:SetUnitPos(uid, camp, x, y, z) local u = unit(uid, camp) if u then u.position = V3.New(x, y, z) end end
    function M:SetUnitPosAndDeg(uid, camp, x, y, z, deg) local u = unit(uid, camp) if u then u.position = V3.New(x, y, z) u.rotation = Quat.Euler(0, deg, 0) end end
    function M:SetUnitDeg(uid, camp, deg) local u = unit(uid, camp) if u then u.rotation = Quat.Euler(0, deg, 0) end end
    function M:CreateSummonMoveTo(uid, camp, sUid, sCamp, sb, sx, sy, sz, eUid, eCamp, tb, ex, ey, ez, time)
        return summon(uid, at(sUid, sCamp), at(eUid, eCamp), time, function() return at(eUid, eCamp) end)
    end
    function M:CreateSummonToPos(uid, sUid, camp, sx, sy, sz, ex, ey, ez, time) return summon(uid, V3.New(sx, sy, sz), V3.New(ex, ey, ez), time) end
    function M:CreateSummonU2P(uid, camp, sUid, sb, x, y, z, time) return summon(uid, at(sUid, camp), V3.New(x, y, z), time) end
    function M:CreateSummonMoveBy(uid, sUid, sCamp, sb, deg, speed, time, ox, oy, oz)
        local from = at(sUid, sCamp)
        local rad = math.rad(deg or 0)
        local to = V3.New(from.x + math.sin(rad) * (speed or 0) * (time or 0), from.y, from.z + math.cos(rad) * (speed or 0) * (time or 0))
        local tr = summon(uid, from, to, time)
        tr.rotation = Quat.Euler(0, deg or 0, 0)
        return tr
    end
    function M:CreateSummonRadianTo(uid, camp, sUid, sCamp, sb, eUid, eCamp, tb, radian, time)
        return summon(uid, at(sUid, sCamp), at(eUid, eCamp), tonumber(time) or 0.3, function() return at(eUid, eCamp) end)
    end
    function M:CreateSummonRadianToPos(uid, camp, sUid, sb, x, y, z, radian, time) return summon(uid, at(sUid, camp), V3.New(x, y, z), tonumber(time) or 0.3) end
    function M:CreateSummonMissile(uid, sUid, sb, eUid, tb, radian, scale, xOffset, time)
        return summon(uid, at(sUid, 1), at(eUid, 2), tonumber(time) or 0.3)
    end
    function M:CreateSummonOnPos(uid, camp, x, y, z) return summon(uid, V3.New(x, y, z)) end
    function M:GetUnitRenderTra(uid, camp) return unit(uid, camp) end
    function M:GetUnitRenderBind(uid, camp) return unit(uid, camp) end
    function M:DestroyUnit(uid, camp) end
    -- the steering of the real object manager also goes round others; a straight line to the target here
    function M:GetMoveDegree(prev, cx, cz, tx, tz) return math.deg(math.atan2(tx - cx, tz - cz)) % 360 end
    function M:DestroySummon(uid) summons[uid] = nil end
    return setmetatable(M, { __index = function() return function() end end })
end

local function advance(dt)
    for i = #tweens, 1, -1 do
        local t = tweens[i]
        t.left = t.left - dt
        local to = t.follow and t.follow() or t.to
        local k = t.total > 0 and math.min(1, 1 - t.left / t.total) or 1
        t.tr.position = V3.New(t.from.x + (to.x - t.from.x) * k, t.from.y + (to.y - t.from.y) * k, t.from.z + (to.z - t.from.z) * k)
        if t.left <= 0 then table.remove(tweens, i) end
    end
    for _, a in ipairs(agents) do
        if a.dest and not a.isStopped then
            local p = a.tr.position
            local dx, dz = a.dest.x - p.x, a.dest.z - p.z
            local d = math.sqrt(dx * dx + dz * dz)
            local s = (tonumber(a.speed) or 0) * dt
            if d <= s or d == 0 then a.tr.position = V3.New(a.dest.x, p.y, a.dest.z) a.dest = nil
            else a.tr.position = V3.New(p.x + dx / d * s, p.y, p.z + dz / d * s) end
        end
    end
end

local Bench = {}
local mgr
function Bench.install()
    mgr = newObjMgr()
    BFU.GetZoneGOMgr = function() return mgr end
    goNew = GameObject.New
    GameObject.New = function(name) local tr = newTransform(nil, name) return tr.gameObject end
    local CM = rawget(_G, "CUnitMonster") or require("Battle/Logic/Unit/CUnitMonster")
    CM.GetBind = function(self) return self._tr end
end

function Bench.reset()
    for i = #tweens, 1, -1 do tweens[i] = nil end
    for i = #agents, 1, -1 do agents[i] = nil end
    mgr = newObjMgr()
end

-- Runs the battle of this type to its end. Returns won (true/false/nil), seconds, zone.
function Bench.run(battleType, dt, limit, onFrame)
    local zone = Battlefield:Instance():GetBFZoneByType(battleType)
    if not zone then return nil, 0 end
    local EZone = require("Battle/DefineEnum").EZoneState
    local won
    local function onOver(_, bfid, kind, result) end
    local broadcast = Event.Broadcast
    Event.Broadcast = function(name, a, b, c, ...)
        if name == GameMain.EVENT_BATTLE_OVER then won = c == 1 return end
        return broadcast(name, a, b, c, ...)
    end
    zone._bfzoneObjeMgr = mgr
    zone:OnStart()
    local frame, elapsed = 0, 0
    dt = dt or 1 / 30
    while frame < (limit or 9000) and won == nil do
        frame = frame + 1
        Time:SetDeltaTime(dt, dt)
        Time:SetFrameCount()
        advance(dt)
        zone:OnUpdate()
        zone:OnLateUpdate()
        local prepare = package.loaded["Offline/Server"].Api.prepare
        if prepare and prepare.on then prepare.finish() end      -- the time to place heroes is tested in tactical.lua
        elapsed = elapsed + dt
        if onFrame then onFrame(zone, frame, elapsed) end
        if zone._bfZoneState == EZone.EOver then break end
    end
    Event.Broadcast = broadcast
    return won, elapsed, zone
end

return Bench
