-- A small stand-in for the parts of Unity a fight needs, so that fights really run: objects with a position, straight-line
-- walking, tweens and timers that take time. Load it after crawl.lua and before login(); then live(), and play(seconds) lets time pass.
local realInsert, realAppend = DoTweenUtils.SeqInsertEvent, DoTweenUtils.SeqAppendEvent
WORLD = { errors = {}, order = {}, time = 0 }

local function fail(what, err)
    err = tostring(err)
    local first = err:match("[^\n]+") or err
    if not WORLD.errors[first] then
        WORLD.errors[first] = { what = what, trace = err, count = 0 }
        WORLD.order[#WORLD.order + 1] = first
    end
    WORLD.errors[first].count = WORLD.errors[first].count + 1
end
local function guard(what, fn, ...)
    local args, n = { ... }, select("#", ...)
    local good, res = xpcall(function() return fn(unpack(args, 1, n)) end, debug.traceback)
    if not good then fail(what, res) end
    return good and res
end

---------------------------------------------------------------- tweens
local tweens = {}
local tweenMT = {}
local function newTween(duration, onUpdate)
    local t = setmetatable({ t = 0, delay = 0, len = duration or 0, onUpdate = onUpdate, steps = {}, kids = {},
        timeScale = 1, loops = 1, alive = true, playing = true }, tweenMT)
    tweens[#tweens + 1] = t
    return t
end
local tw = {}
tweenMT.__index = function(t, k) return tw[k] or function() return t end end
function tw:SetDelay(s) self.delay = s return self end
function tw:SetLoops(n) self.loops = n return self end
function tw:SetUpdate(a, b) self.unscaled = a == true or b == true return self end
function tw:OnComplete(fn) self.done = fn return self end
function tw:OnUpdate(fn) self.each = fn return self end
function tw:OnKill(fn) self.killed = fn return self end
function tw:Pause() self.playing = false return self end
function tw:Play() self.playing = true return self end
function tw:Restart() self.t, self.complete, self.alive, self.playing = 0, false, true, true
    for _, s in ipairs(self.steps) do s.ran = false end
    return self
end
function tw:Kill(finish)
    if self.alive and finish == true then self:Complete() end
    local fn = self.killed
    self.alive, self.killed = false, nil
    if fn then fn() end
end
function tw:Complete() self:step(math.max(self.delay + self.len - self.t, 0) + 0.0001) end
function tw:IsComplete() return self.complete == true end
function tw:IsActive() return self.alive end
function tw:IsPlaying() return self.alive and self.playing and not self.complete end
function tw:Duration() return self.len end
function tw:InsertCallback(at, fn)
    self.steps[#self.steps + 1] = { at = at, fn = fn }
    self.len = math.max(self.len, at)
    return self
end
function tw:AppendCallback(fn) return self:InsertCallback(self.len, fn) end
function tw:AppendInterval(s) self.len = self.len + s return self end
function tw:Insert(at, kid)
    if type(kid) == "table" and getmetatable(kid) == tweenMT then
        kid.owned = true
        self.kids[#self.kids + 1] = { at = at, tween = kid }
        self.len = math.max(self.len, at + kid.delay + kid.len)
    end
    return self
end
function tw:Append(kid) return self:Insert(self.len, kid) end
function tw:Join(kid) return self:Insert(self.len, kid) end
function tw:step(dt)
    if not self.alive or not self.playing or self.complete then return end
    self.t = self.t + dt * self.timeScale
    local at = self.t - self.delay
    if at < 0 then return end
    if self.onUpdate then self.onUpdate(self.len > 0 and math.min(at / self.len, 1) or 1) end
    for _, s in ipairs(self.steps) do
        if not s.ran and s.at <= at and self.alive then s.ran = true s.fn() end
    end
    for _, k in ipairs(self.kids) do
        if at >= k.at and not k.tween.complete then k.tween:step(math.min(dt * self.timeScale, at - k.at)) end
    end
    if self.each then self.each() end
    if at >= self.len and self.alive then
        if self.loops == -1 or self.loops > 1 then
            if self.loops > 1 then self.loops = self.loops - 1 end
            self.t = self.delay
            for _, s in ipairs(self.steps) do s.ran = false end
        else
            self.complete, self.alive = true, false
            if self.done then self.done() end
        end
    end
end

---------------------------------------------------------------- objects
local goMT, trMT, compMT = {}, {}, {}
local agents, named = {}, {}
local function v3(v) return Vector3.New(v.x or 0, v.y or 0, v.z or 0) end
local function kindName(kind)
    if type(kind) == "string" then return kind end
    local name = type(kind) == "table" and rawget(kind, "__name") or tostring(kind)
    return name:match("([%w_]+)$") or name
end
-- objects from the art package answer for any child or component; objects made by scripts only for what was added
local function newObject(name, art)
    local go = { gone = false, art = art, name = name or "New Game Object", comps = {}, layer = 0, activeSelf = true }
    local tr = { go = go, kids = {}, pos = Vector3.New(0, 0, 0), rot = Quaternion.identity:Clone(), size = Vector3.New(1, 1, 1) }
    go.tr = tr
    setmetatable(go, goMT)
    setmetatable(tr, trMT)
    return go
end
local function component(go, kind)
    local name = kindName(kind)
    if go.comps[name] then return go.comps[name] end
    local c = { go = go, kind = name, values = {} }
    if name == "NavMeshAgent" then
        c.values = { isStopped = true, speed = 3.5, radius = 0.5, velocity = Vector3.New(0, 0, 0), enabled = true,
            isOnNavMesh = true }
        agents[c] = true
    elseif name == "Camera" then
        c.values = { enabled = true, fieldOfView = 60, orthographicSize = 5, orthographic = false }
    elseif name == "BattleObjMgr" then
        c.units, c.summons = {}, {}
    end
    go.comps[name] = setmetatable(c, compMT)
    return c
end
local function find(tr, path)
    local at = tr
    for part in path:gmatch("[^/]+") do
        local hit
        for _, kid in ipairs(at.kids) do if kid.go.name == part then hit = kid break end end
        if not hit then
            if not at.go.art then return nil end
            hit = newObject(part, true).tr
            hit:SetParent(at)
        end
        at = hit
    end
    return at
end
local function destroy(go)
    if type(go) ~= "table" or getmetatable(go) ~= goMT then return end
    go.gone = true
    if go.tr.up then go.tr:SetParent(nil) end
    for _, kid in ipairs({ unpack(go.tr.kids) }) do destroy(kid.go) end
    for _, c in pairs(go.comps) do agents[c] = nil end
    if named[go.name] == go then named[go.name] = nil end
end

local goGet = {}
goMT.__index = function(t, k)
    if k == "transform" then return rawget(t, "tr") end
    if k == "gameObject" then return t end
    if k == "activeInHierarchy" then return t.activeSelf end
    if goGet[k] then return goGet[k] end
    return nil
end
function goGet:Equals(o) if o == nil then return self.gone end return self == o end
function goGet:SetActive(on) self.activeSelf = on and true or false end
function goGet:GetComponent(kind)
    if self.comps[kindName(kind)] or self.art then return component(self, kind) end
end
function goGet:AddComponent(kind) return component(self, kind) end
function goGet:GetComponentInChildren(kind) return self.tr:GetComponentInChildren(kind) end
function goGet:GetComponentsInChildren(kind) return self.tr:GetComponentsInChildren(kind) end

local trGet = {}
trMT.__index = function(t, k)
    if k == "gameObject" then return rawget(t, "go") end
    if k == "transform" then return t end
    if k == "parent" then return rawget(t, "up") end
    if k == "name" then return t.go.name end
    if k == "childCount" then return #t.kids end
    if k == "localPosition" then return v3(t.pos) end
    if k == "localRotation" then return t.rot:Clone() end
    if k == "localScale" then return v3(t.size) end
    if k == "localEulerAngles" then return t.rot:ToEulerAngles() end
    if k == "position" then
        local up = rawget(t, "up")
        return up and up:TransformPoint(t.pos) or v3(t.pos)
    end
    if k == "rotation" then
        local up = rawget(t, "up")
        return up and up.rotation * t.rot or t.rot:Clone()
    end
    if k == "eulerAngles" then return t.rotation:ToEulerAngles() end
    if k == "forward" then return t.rotation * Vector3.New(0, 0, 1) end
    if k == "right" then return t.rotation * Vector3.New(1, 0, 0) end
    if k == "up" then return nil end
    if trGet[k] then return trGet[k] end
    if type(k) == "string" and k:match("^DO") then
        if k == "DOKill" then return function(self) self.move = nil return 0 end end
        return function(self, to, duration)
            local along = k:match("^DO(%u%l+)([XYZ]?)$")
            local axis = k:match("([XYZ])$")
            local from = k:find("Local") and self.localPosition or self.position
            if k:find("Move") or k:find("Jump") then
                return newTween(tonumber(duration) or 0, function(part)
                    if self.go.gone then return end
                    local goal = v3(from)
                    if axis then
                        local a = axis:lower()
                        goal = k:find("Local") and self.localPosition or self.position
                        goal[a] = from[a] + (to - from[a]) * part
                    else
                        goal = Vector3.Lerp(from, to, part)
                    end
                    if k:find("Local") then self.localPosition = goal else self.position = goal end
                end), along
            end
            return newTween(tonumber(duration) or 0)
        end
    end
    return nil
end
local function rotationOf(v)
    if v.w == nil then return Quaternion.Euler(v.x, v.y, v.z) end
    return Quaternion.New(v.x, v.y, v.z, v.w)
end
trMT.__newindex = function(t, k, v)
    if k == "localPosition" then rawset(t, "pos", v3(v))
    elseif k == "position" then
        local up = rawget(t, "up")
        rawset(t, "pos", up and up:InverseTransformPoint(v) or v3(v))
    elseif k == "localRotation" then rawset(t, "rot", rotationOf(v))
    elseif k == "rotation" then
        local up = rawget(t, "up")
        local q = rotationOf(v)
        rawset(t, "rot", up and Quaternion.Inverse(up.rotation) * q or q)
    elseif k == "localScale" then rawset(t, "size", v3(v))
    elseif k == "localEulerAngles" or k == "eulerAngles" then rawset(t, "rot", Quaternion.Euler(v.x, v.y, v.z))
    elseif k == "forward" then t.rotation = Quaternion.LookRotation(v)
    elseif k == "name" then t.go.name = v
    elseif k == "parent" then t:SetParent(v)
    else rawset(t, k, v) end
end
function trGet:Equals(o) if o == nil then return self.go.gone end return self == o end
function trGet:TransformPoint(p)
    local here = self.position
    local scaled = Vector3.New(p.x * self.size.x, p.y * self.size.y, p.z * self.size.z)
    local turned = self.rotation * scaled
    return Vector3.New(here.x + turned.x, here.y + turned.y, here.z + turned.z)
end
function trGet:InverseTransformPoint(p)
    local here = self.position
    local back = Quaternion.Inverse(self.rotation) * Vector3.New(p.x - here.x, p.y - here.y, p.z - here.z)
    return Vector3.New(back.x / self.size.x, back.y / self.size.y, back.z / self.size.z)
end
function trGet:TransformDirection(p) return self.rotation * p end
function trGet:SetParent(up, stay)
    if type(up) == "table" and getmetatable(up) == goMT then up = up.tr end
    if type(up) == "table" and getmetatable(up) ~= trMT then up = nil end
    local at = stay ~= false and self.position
    local old = rawget(self, "up")
    if old then for i, kid in ipairs(old.kids) do if kid == self then table.remove(old.kids, i) break end end end
    rawset(self, "up", up)
    if up then up.kids[#up.kids + 1] = self end
    if at then self.position = at end
end
function trGet:Find(path) return find(self, path) end
function trGet:IsChildOf(up)
    local at = self
    while at do if at == up then return true end at = rawget(at, "up") end
    return false
end
function trGet:GetChild(i) return self.kids[i + 1] end
function trGet:GetComponent(kind) return self.go:GetComponent(kind) end
function trGet:AddComponent(kind) return self.go:AddComponent(kind) end
function trGet:GetComponentInChildren(kind) return component(self.go, kind) end
function trGet:GetComponentsInChildren(kind)
    local found = { Length = 0 }
    local function look(tr)
        local c = tr.go.comps[kindName(kind)]
        if c then found[found.Length] = c found.Length = found.Length + 1 end
        for _, kid in ipairs(tr.kids) do look(kid) end
    end
    look(self)
    return found
end
function trGet:LookAt(to)
    if to.position then to = to.position end
    local at = self.position
    local dir = Vector3.New(to.x - at.x, to.y - at.y, to.z - at.z)
    if dir:SqrMagnitude() > 0.000001 then self.rotation = Quaternion.LookRotation(dir) end
end
function trGet:Rotate() end
function trGet:RotateAround() end
function trGet:SetSiblingIndex() end
function trGet:SetAsLastSibling() end

---------------------------------------------------------------- components
local agentGet, mgrGet = {}, {}
function agentGet:SetDestination(to) self.goal = v3(to) return true end
function agentGet:Warp(to) self.go.tr.position = v3(to) self.goal = nil return true end
function agentGet:Move(by)
    local at = self.go.tr.position
    self.go.tr.position = Vector3.New(at.x + by.x, at.y + by.y, at.z + by.z)
end
function agentGet:ResetPath() self.goal = nil end
compMT.__index = function(t, k)
    if k == "gameObject" then return rawget(t, "go") end
    if k == "transform" then return t.go.tr end
    if k == "Equals" then return function(_, o) if o == nil then return t.go.gone end return t == o end end
    local v = t.values[k]
    if v ~= nil then return v end
    local own = t.kind == "NavMeshAgent" and agentGet or t.kind == "BattleObjMgr" and mgrGet
    if own and own[k] then return own[k] end
    if t.kind == "BattleObjMgr" then return function() WORLD.calls[k] = (WORLD.calls[k] or 0) + 1 end end
    if t.kind == "NavMeshAgent" then return nil end
    v = Mock(t.kind .. "." .. tostring(k))
    t.values[k] = v
    return v
end
compMT.__newindex = function(t, k, v)
    if k == "goal" then rawset(t, k, v) else t.values[k] = v end
end
WORLD.calls = {}

function mgrGet:SetRoot(units, effects) rawset(self, "unitRoot", units) rawset(self, "effectRoot", effects) end
local function unitKey(uid, camp) return uid .. "_" .. tostring(camp) end
function mgrGet:CreateAndGetUnitGO(uid, camp, x, y, z, deg, scale, layer)
    local go = newObject(tostring(uid))
    go.layer = layer or 0
    go.tr:SetParent(self.unitRoot)
    go.tr.position = Vector3.New(x, y, z)
    self.units[unitKey(uid, camp)] = go
    self.units[uid] = go
    return go.tr
end
function mgrGet:CreateUnitRenderNormalize(uid, camp)
    local go = self.units[unitKey(uid, camp)] or self.units[uid]
    if go then
        local body = newObject("render", true)
        body.tr:SetParent(go.tr, false)
        rawset(go, "render", body)
    end
end
function mgrGet:GetUnitRenderTra(uid) local go = self.units[uid] return go and rawget(go, "render") and go.render.tr or nil end
function mgrGet:GetUnitRenderBind(uid, bind)
    local tr = self:GetUnitRenderTra(uid)
    return tr and tr:Find(tostring(bind)) or nil
end
function mgrGet:GetBattleHpUI(uid)
    local go = self.units[uid]
    return go and find(go.tr, "hp") or nil
end
function mgrGet:CreateUnitSubAnimator() return true end
function mgrGet:SetUnitPos(uid, camp, x, y, z)
    local go = self.units[unitKey(uid, camp)]
    if go and tonumber(z) then go.tr.position = Vector3.New(x, y, z) end
end
function mgrGet:SetUnitPosAndDeg(...) mgrGet.SetUnitPos(self, ...) end
function mgrGet:DestroyUnit(uid, camp)
    local key = unitKey(uid, camp)
    local go = self.units[key]
    if go then destroy(go) end
    self.units[key] = nil
    if self.units[uid] == go then self.units[uid] = nil end
end
function mgrGet:GetMoveDegree(_, x, y, tx, ty) return math.deg(math.atan2(tx - x, ty - y)) end
for _, name in ipairs({ "MoveTo", "ToPos", "U2P", "MoveBy", "RadianTo", "RadianToPos", "Missile", "OnPos" }) do
    mgrGet["CreateSummon" .. name] = function(self, uid)
        local go = newObject("summon" .. tostring(uid))
        go.tr:SetParent(self.effectRoot)
        self.summons[uid] = go
        return go.tr
    end
end
function mgrGet:DestroySummon(uid)
    if self.summons[uid] then destroy(self.summons[uid]) end
    self.summons[uid] = nil
end

---------------------------------------------------------------- switching it on
local function put(t, k, v) rawset(t, k, v) end
function world()
    local GO = UnityEngine.GameObject
    put(GO, "New", function(name) local go = newObject(name) named[go.name] = go return go end)
    put(GO, "Find", function(name) return named[name] end)
    for _, k in ipairs({ "Destroy", "DestroyImmediate" }) do put(GO, k, function(go) destroy(go) end) end
    GameObject = GO
    typeof = function(kind) return kind or Mock("type") end
    BattleObjMgr = BattleObjMgr or Mock("BattleObjMgr")
    put(UnityEngine.Physics, "Raycast", function() return false, nil end)
    put(UnityEngine.Input, "GetMouseButtonDown", function() return false end)
    put(UnityEngine.Input, "GetMouseButtonUp", function() return false end)
    put(UnityEngine.Input, "GetMouseButton", function() return false end)
    put(UnityEngine.Input, "touchCount", 0)
    put(UnityEngine.Input, "mousePosition", Vector3.New(0, 0, 0))
    for _, k in ipairs({ "time", "timeSinceLevelLoad", "unscaledTime", "realtimeSinceStartup" }) do
        put(UnityEngine.Time, k, 0)
    end
    put(UnityEngine.Time, "frameCount", 1)
    put(UnityEngine.Time, "timeScale", 1)

    local res = ResManager.ResourceMgrEx.Instance
    put(res, "InstantiateAsync", function(_, path, done)
        local handle = { result = nil }
        function handle:Equals(o) return o == nil and false end
        TIMERS[#TIMERS + 1] = { rep = 1, interval = 0, obj = {}, func = function()
            local go = newObject(tostring(path):match("([^/]+)%.prefab$") or "prefab", true)
            if go.name == "BaseBattleFiled" then go.tr:Find("Camera/CameraGO"):GetComponent("Camera") end
            handle.result = go
            if type(done) == "function" then done(go) end
        end }
        return handle
    end)
    put(res, "Destroy", function(_, handle) if handle and handle.result then destroy(handle.result) end end)
    CSharpMgr.GetObjectPoolManager = function()
        return {
            Equals = function() return false end,
            GetObjectAsync = function(_, done, name)
                TIMERS[#TIMERS + 1] = { rep = 1, interval = 0, obj = {}, func = function() done(newObject(name, true)) end }
            end,
            Release = function(_, _, go) destroy(go) end,
            DestroyObject = function() end,
            Preload = function(_, done) if type(done) == "function" then done() end end,
        }
    end

    -- clips: start, then finish after their length; stopping one also finishes it
    local clip
    local function stopClip()
        local old = clip
        clip = nil
        if old then
            old.timer.removed = true
            if old.finish then old.finish() end
        end
    end
    local function playClip(_, name, start, finish, duration)
        stopClip()
        WORLD.clips = (WORLD.clips or 0) + 1
        local mine = { finish = finish }
        mine.timer = { rep = 1, interval = tonumber(duration) or 3, obj = {}, func = function()
            if clip == mine then stopClip() end
        end }
        clip = mine
        TIMERS[#TIMERS + 1] = mine.timer
        if start then start() end
    end
    put(videoMgr, "PlayVideo", playClip)
    put(videoMgr, "Play", playClip)
    put(videoMgr, "Stop", stopClip)
    put(videoMgr, "LoadVideoClip", function(_, path) return path end)
    put(videoMgr, "PrepareVideoMaterialOverride", function() end)

    local tweening = DG.Tweening
    put(tweening.Core, "DOSetter_float", function(fn) return fn end)
    put(tweening.DOTween, "Sequence", function() return newTween(0) end)
    put(tweening.DOTween, "To", function(set, from, to, duration)
        return newTween(duration, function(part) set(from + (to - from) * part) end)
    end)
    DoTweenUtils.SeqInsertEvent, DoTweenUtils.SeqAppendEvent = realInsert, realAppend
    TweenUtils = setmetatable({
        TweenFloat = function(from, to, duration, onUpdate, onDone)
            local t = newTween(duration, function(part) if onUpdate then onUpdate(from + (to - from) * part) end end)
            if type(onDone) == "function" then t:OnComplete(onDone) end
            return t
        end,
        OnComplete = function(t, fn, owner) if t and t.OnComplete then t:OnComplete(function() fn(owner) end) end return t end,
        SetDelay = function(t, s) return t:SetDelay(s) end,
    }, { __index = function() return function(t) return t end end })
end

-- one picture on the phone
local function tick(dt)
    local scale = tonumber(rawget(UnityEngine.Time, "timeScale")) or 1
    WORLD.time = WORLD.time + dt
    package.loaded["Offline/Server"].Pump()
    guard("update", Update, dt * scale, dt)
    for agent in pairs(agents) do
        local at, goal = agent.go.tr.position, rawget(agent, "goal")
        if goal and not agent.values.isStopped then
            local dx, dz = goal.x - at.x, goal.z - at.z
            local far, move = math.sqrt(dx * dx + dz * dz), agent.values.speed * dt * scale
            if far <= move or far < 0.0001 then
                agent.go.tr.position = Vector3.New(goal.x, at.y, goal.z)
                agent.goal = nil
            else
                agent.go.tr.position = Vector3.New(at.x + dx / far * move, at.y, at.z + dz / far * move)
            end
        end
    end
    guard("late update", LateUpdate)
    guard("fixed update", FixedUpdate, dt * scale)
    local list = tweens
    tweens = {}
    for _, t in ipairs(list) do
        if not t.owned then guard("tween", t.step, t, t.unscaled and dt or dt * scale) end
        if t.alive and not t.owned then tweens[#tweens + 1] = t end
    end
    local due = {}
    for i, t in ipairs(TIMERS) do due[i] = t end
    for _, t in ipairs(due) do
        t.waited = (t.waited or 0) + dt
        if not t.removed and t.waited >= (tonumber(t.interval) or 0) then
            t.waited = 0
            if t.rep == 1 then
                for i, o in ipairs(TIMERS) do if o == t then table.remove(TIMERS, i) break end end
            elseif t.rep > 1 then t.rep = t.rep - 1 end
            guard("timer", t.func, t.obj)
        end
    end
end

-- lets time pass; stops early when the check returns true. Returns the time that passed.
function play(seconds, check, dt)
    dt = dt or 1 / 30
    local start = WORLD.time
    while WORLD.time - start < seconds do
        tick(dt)
        if check and check() then break end
    end
    return WORLD.time - start
end
function worldErrors(max)
    for i, first in ipairs(WORLD.order) do
        local e = WORLD.errors[first]
        if i <= (max or 10) then print("FAIL " .. e.what .. " x" .. e.count .. "\n" .. e.trace:sub(1, 1500)) end
    end
    WORLD.errors, WORLD.order = {}, {}
end
world()
local plainLive = live
live = function()
    local shown = plainLive()
    world()
    return shown
end
