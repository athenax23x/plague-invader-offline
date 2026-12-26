-- The camera of an ordinary Arena fight, only when the player asks: zoom, a drag over the ground, following a hero, a
-- close look at an ultimate and a moment of slow motion. reset() gives the game its own camera back.
return function(Server, log)
    local BattleCameraMgr = require("Battle.Render.BattleCameraMgr")
    local pace, orders = Server.Api.pace, Server.Api.orders
    local NEAR, FAR = 2.2, 0.8          -- how far the zoom goes
    local EDGE = 1                      -- how far past the arena the middle of the picture may go
    local FILM, FILM_TIME, FILM_REST = 0.35, 1, 8       -- real seconds; rest: until the next one may come
    local CLOSE, CLOSE_TIME, CLOSE_REST = 1.35, 1.2, 6
    local lens = { follow = nil, busy = function() return false end }     -- busy: the player is aiming (Tactics.lua)
    Server.Api.lens = lens
    local base, zoom, scene            -- base: the camera as the game had it, nil while it is the game's
    local clock, filmed, looked, alive = 0, -99, -99, nil

    local function manager() return pace.run and pace.run.zone._cameraMgr end
    local function sizes(mgr, factor)
        for i = 0, mgr._battleCameras.Length - 1 do
            local camera = mgr._battleCameras[i]
            if mgr._orthographic then camera.orthographicSize = base.size / factor
            else camera.fieldOfView = base.size / factor end
        end
    end
    local function take(mgr)
        if base then return end
        local p, camera = mgr._mainCameraTra.position, mgr._mainCamera
        base = { mgr = mgr, x = p.x, y = p.y, z = p.z, size = mgr._orthographic and camera.orthographicSize or camera.fieldOfView }
        zoom = 1
    end
    function lens.moved() return base ~= nil and scene == nil end
    function lens.reset()
        local was = base
        lens.follow, scene = nil, nil
        if not was then return end
        if was.mgr._mainCameraTra and not IsNull(was.mgr._mainCameraTra) then
            sizes(was.mgr, 1)
            was.mgr._mainCameraTra.position = Vector3.New(was.x, was.y, was.z)
            was.mgr._oldPos = was.mgr._mainCameraTra.position
        end
        base = nil
    end

    -- the place on the ground under a point of the screen
    local function floor()
        local y
        pace.eachUnit(pace.run.zone, function(unit) y = y or unit._basePos.y end)
        return y
    end
    function lens.ground(sx, sy)
        local mgr, y = manager(), floor()
        if not mgr or not mgr._mainCamera or not y then return end
        local ray = mgr._mainCamera:ScreenPointToRay(Vector2(sx, sy))
        local from, way = ray.origin, ray.direction
        if math.abs(way.y) < 1e-4 then return end
        local far = (y - from.y) / way.y
        if far <= 0 then return end
        return from.x + way.x * far, from.z + way.z * far
    end
    local function middle() return lens.ground(UnityEngine.Screen.width / 2, UnityEngine.Screen.height / 2) end
    local function shift(mgr, dx, dz)
        local x, z = middle()
        if not x then return end
        local bfid = pace.run.zone._battlefiledID
        local box = BattleHelperUtility:GetBattleMapWarZone(bfid, BattleHelperUtility:GetBFZoneBattleIndex(bfid))
        if box and box.MinPosX then
            -- never further out than it already is
            dx = math.max(math.min(box.MinPosX - EDGE - x, 0), math.min(math.max(box.MaxPosX + EDGE - x, 0), dx))
            dz = math.max(math.min(box.MinPosZ - EDGE - z, 0), math.min(math.max(box.MaxPosZ + EDGE - z, 0), dz))
        end
        local p = mgr._mainCameraTra.position
        mgr._mainCameraTra.position = Vector3.New(p.x + dx, p.y, p.z + dz)
        mgr._oldPos = mgr._mainCameraTra.position       -- where a shake of the camera ends
    end
    local function own()
        local mgr = manager()
        if not mgr or not mgr._mainCamera then return end
        if scene then lens.reset() end
        take(mgr)
        return mgr
    end
    -- from and to: points of the screen; the ground stays under the finger
    function lens.pan(fromX, fromY, toX, toY)
        local mgr = own()
        if not mgr then return end
        lens.follow = nil
        local ax, az = lens.ground(fromX, fromY)
        local bx, bz = lens.ground(toX, toY)
        if ax and bx then shift(mgr, ax - bx, az - bz) end
    end
    function lens.zoom(factor)
        local mgr = own()
        if not mgr or not (factor > 0 and factor < 100) then return end
        zoom = math.max(FAR, math.min(NEAR, zoom * factor))
        sizes(mgr, zoom)
    end
    function lens.track(unit)
        if not unit or unit:IsDead() or not own() then return false end
        lens.follow = unit
        return true
    end

    local update = BattleCameraMgr.OnUpdate
    function BattleCameraMgr:OnUpdate(...)
        if base and base.mgr == self then return end
        return update(self, ...)
    end

    local function towards(mgr, unit, part)
        local x, z = middle()
        if x then shift(mgr, (unit._basePos.x - x) * part, (unit._basePos.z - z) * part) end
    end
    local function film()
        local run = pace.run
        if not pace.settings().film or run.rush or run.slow or run.paused or clock - filmed < FILM_REST then return end
        filmed, run.film = clock, FILM
        pace.apply()
    end
    orders.onCast[#orders.onCast + 1] = function(unit)
        local run = pace.run
        if run.rush then return end
        film()
        local mgr = manager()
        if pace.settings().cinema and mgr and mgr._mainCamera and not base and not lens.busy() and clock - looked >= CLOSE_REST then
            looked = clock
            take(mgr)
            scene = { unit = unit, left = CLOSE_TIME }
        end
    end
    pace.onFrame[#pace.onFrame + 1] = function(run, seconds)
        if base and lens.follow then
            if lens.follow:IsDead() then lens.follow = nil else towards(base.mgr, lens.follow, math.min(1, seconds * 6)) end
        end
        if run.paused then return end
        clock = clock + seconds
        if run.film and clock - filmed > FILM_TIME then
            run.film = false
            pace.apply()
        end
        local n = 0
        pace.eachUnit(run.zone, function() n = n + 1 end)
        if alive and n < alive then film() end
        alive = n
        if not scene then return end
        scene.left = scene.left - seconds
        if scene.left <= 0 or scene.unit:IsDead() or lens.busy() then return lens.reset() end
        zoom = zoom + (CLOSE - zoom) * math.min(1, seconds * 6)
        sizes(base.mgr, zoom)
        towards(base.mgr, scene.unit, math.min(1, seconds * 6))
    end
    pace.onStart[#pace.onStart + 1] = function() base, scene, alive, lens.follow = nil, nil, nil, nil filmed, looked = -99, -99 clock = 0 end
    pace.onClear[#pace.onClear + 1] = function() lens.reset() end
end
