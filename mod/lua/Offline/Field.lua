-- What the player sees and touches on the floor of an ordinary Arena fight: where a finger is on the ground, which hero is
-- under it, and the tiles and arrows drawn there. The pictures are the game's own. Prepare.lua uses it before the fight,
-- Hands.lua during it.
return function(Server, log)
    local pace = Server.Api.pace
    local PACK, TILE, ARROW = "资源_公共资源2", "pz_xuanzhong_01", "img_battle_arrow_01"
    local TALL = 1.3            -- how much of a hero stands above its place, for a finger
    local REACH = 0.75          -- how far from a hero a finger still means it
    local DRAG = 24             -- how far a finger moves before a tap is a drag
    local LIFT = 80             -- a drag points above the finger, or the thumb hides the place

    -- hand: who gets the touches, { down, drag, drop, tap, lost }; each with a spot { x, y, gx, gz, unit, card }
    -- over: what else is looked at and drawn each frame while there is a map (Sight.lua)
    local field = { hand = nil, map = nil, over = nil }
    Server.Api.field = field
    local window, layer, touch

    ---------------------------------------------------------------- the floor and the picture
    -- The camera of a fight looks straight ahead without perspective, so three points of the screen say where every other
    -- one is on the floor, and the other way round.
    local function look()
        local run = pace.run
        local mgr = run and run.zone._cameraMgr
        local camera, team = mgr and mgr._mainCamera, run and run.zone._attackerTeam
        local leader = team and team._teamLeader
        if not camera or not leader or not leader._basePos then return end
        local W, H, floor = UnityEngine.Screen.width, UnityEngine.Screen.height, leader._basePos.y
        local function corner(sx, sy)
            local ray = camera:ScreenPointToRay(Vector2(sx, sy))
            local from, way = ray.origin, ray.direction
            if math.abs(way.y) < 1e-4 then return end
            local far = (floor - from.y) / way.y
            local p = window:GlobalToLocal(Vector2(sx, Stage.inst.height - sy))
            return { x = p.x, y = p.y, gx = from.x + way.x * far, gz = from.z + way.z * far }
        end
        local o, a, b = corner(0, 0), corner(W, 0), corner(0, H)
        if not o or not a or not b then return end
        local ax, az, bx, bz = a.gx - o.gx, a.gz - o.gz, b.gx - o.gx, b.gz - o.gz
        local area = ax * bz - az * bx
        local width, height = a.x - o.x, b.y - o.y
        if math.abs(area) < 1e-6 or math.abs(width) < 1 or math.abs(height) < 1 then return end
        local map = {}
        -- the floor under a point of the window
        function map.ground(x, y)
            local u, v = (x - o.x) / width, (y - o.y) / height
            return o.gx + u * ax + v * bx, o.gz + u * az + v * bz
        end
        -- the point of the window over a place of the floor
        function map.at(gx, gz)
            local dx, dz = gx - o.gx, gz - o.gz
            return o.x + width * (dx * bz - dz * bx) / area, o.y + height * (ax * dz - az * dx) / area
        end
        map.unit = math.abs(width) / math.sqrt(ax * ax + az * az)          -- a step of the floor across the picture
        map.flat = math.abs(height) / math.sqrt(bx * bx + bz * bz) / map.unit      -- how much shorter one up the picture is
        map.tall = math.sqrt(math.max(0, 1 - map.flat * map.flat)) * map.unit      -- a step straight up from the floor
        map.left, map.right, map.top, map.bottom = o.x, a.x, b.y, o.y
        return map
    end

    -- the hero under a point of the window: the nearest body, not the nearest feet
    function field.under(x, y, units)
        local map, found, best = field.map, nil, nil
        if not map then return end
        local tall = TALL * map.tall
        for _, unit in ipairs(units) do
            local fx, fy = map.at(unit._basePos.x, unit._basePos.z)
            local dy = math.max(0, y - fy, fy - tall - y)
            local far = math.sqrt((x - fx) ^ 2 + dy * dy)
            local wide = math.max(REACH, unit:GetParam("radius") * 1.1) * map.unit
            if far < wide and (not best or far < best) then found, best = unit, far end
        end
        return found
    end

    ---------------------------------------------------------------- tiles and arrows
    -- drawn anew each frame out of the same few pictures; what is not asked for again disappears
    local function picture(kind)
        local pool = layer[kind]
        pool.used = pool.used + 1
        local one = pool[pool.used]
        if not one then
            one = { root = UIPackage.CreateObject(PACK, kind) }
            one.root.touchable = false
            one.root:SetPivot(kind == ARROW and 0.9 or 0.5, 0.5, true)
            layer.root:AddChild(one.root)
            pool[pool.used] = one
        end
        if not one.shown then one.root.visible, one.shown = true, true end
        return one
    end
    local function paint(one, tone, alpha)
        if one.tone ~= tone then
            one.tone = tone
            one.root.color = Color.New(tone[1], tone[2], tone[3], 1)
        end
        one.root.alpha = alpha
    end
    field.GOLD, field.RED, field.BLUE = { 1, 1, 1 }, { 1, 0.3, 0.25 }, { 0.45, 0.8, 1 }
    -- a frame on the floor, wide across the picture and deep into it
    function field.tile(gx, gz, wide, deep, tone, alpha)
        local map = field.map
        local x, y = map.at(gx, gz)
        local one = picture(TILE)
        one.root:SetXY(x, y)
        one.root:SetScale(wide * map.unit / 220, deep * map.unit * map.flat / 220)
        paint(one, tone, alpha)
    end
    -- an arrow whose point is short of the second place
    function field.arrow(ax, az, bx, bz, tone, alpha, short)
        local map = field.map
        local x1, y1 = map.at(ax, az)
        local x2, y2 = map.at(bx, bz)
        local dx, dy = x2 - x1, y2 - y1
        local far = math.sqrt(dx * dx + dy * dy)
        if far < 40 then return end
        short = math.min((short or 0.5) * map.unit, far * 0.3)
        local size = math.min(0.55, (far - short) / 260)
        local one = picture(ARROW)
        one.root:SetXY(x2 - dx / far * short, y2 - dy / far * short)
        one.root:SetScale(size, size)
        one.root.rotation = math.deg(math.atan2(dy, dx))
        paint(one, tone, alpha or 1)
    end
    -- how far a hero reaches, once in a picture
    function field.circle(gx, gz, radius)
        local map, disc = field.map, layer.disc
        if not disc then
            disc = { root = GGraph.New() }
            disc.root.touchable = false
            layer.root:AddChildAt(disc.root, 0)
            layer.disc = disc
        end
        local wide = math.floor(radius * 2 * map.unit)
        if disc.wide ~= wide then
            disc.wide = wide
            disc.root:SetSize(wide, wide * map.flat)
            disc.root:DrawEllipse(wide, wide * map.flat, Color.New(0.45, 0.8, 1, 0.16))
        end
        local x, y = map.at(gx, gz)
        disc.root:SetXY(x - wide / 2, y - wide * map.flat / 2)
        disc.root.visible, disc.used = true, true
    end
    local function clean()
        if layer.disc then
            if not layer.disc.used then layer.disc.root.visible = false end
            layer.disc.used = false
        end
        for _, kind in ipairs({ TILE, ARROW }) do
            local pool = layer[kind]
            for i = pool.used + 1, #pool do
                if pool[i].shown then pool[i].root.visible, pool[i].shown = false, false end
            end
            pool.used = 0
        end
    end

    ---------------------------------------------------------------- the finger
    function field.each(fn)
        local zone = pace.run.zone
        for _, team in ipairs({ zone._attackerTeam or false, zone._curTargetTeam or false }) do
            for _, unit in pairs(team and team._tbUnits or {}) do
                if unit._basePos and not unit:IsDead() then fn(unit) end
            end
        end
    end
    -- the portrait under a point: its number and the hero's
    local function card(x, y)
        local row = window.com_BtnUnits
        for i = 1, 5 do
            local button = row["btnUnit" .. i]
            local left, top = row.x + button.x, row.y + button.y
            if x >= left and x <= left + 200 and y >= top + 90 then return i, tonumber(button.iTagExt) or 0 end
        end
    end
    local function spot(sx, sy, lift)
        local p = window:GlobalToLocal(Vector2(sx, Stage.inst.height - sy))
        local s = { x = p.x, y = p.y - (lift or 0) }
        s.gx, s.gz = field.map.ground(s.x, s.y)
        return s
    end
    local function call(what, ...)
        local hand = field.hand
        if hand and hand[what] then return hand[what](...) end
    end
    function field.touching() return touch ~= nil end
    function field.forget()
        if touch then touch = nil call("lost") end
    end
    local function touches()
        local input = UnityEngine.Input
        local p = input.mousePosition
        if input.GetMouseButtonDown(0) then
            local s = spot(p.x, p.y)
            local number, uid = card(s.x, s.y)
            if number then s.card, s.uid = number, uid elseif Stage.isTouchOnUI then return end
            touch = { x = s.x, y = s.y, from = s }
            call("down", s)
        elseif touch and input.GetMouseButtonUp(0) then
            local was = touch
            touch = nil
            if was.far then call("drop", spot(p.x, p.y, LIFT), was.from) else call("tap", was.from) end
        elseif touch and input.GetMouseButton(0) then
            local s = spot(p.x, p.y)
            touch.far = touch.far or math.abs(s.x - touch.x) + math.abs(s.y - touch.y) > DRAG
            if touch.far then call("drag", spot(p.x, p.y, LIFT), touch.from) end
        elseif touch then field.forget() end          -- the app was away when the finger left
    end

    ---------------------------------------------------------------- with the fight
    local faults = 0
    local function guard(fn, ...)
        if faults > 3 then return end         -- something the phone does not have: the fight goes on without it
        local good, err = pcall(fn, ...)
        if good then return end
        faults = faults + 1
        touch = nil
        log("arena field failed: " .. tostring(err))
    end
    local layers = setmetatable({}, { __mode = "k" })
    pace.onStart[#pace.onStart + 1] = function(run)
        window, touch, field.map, field.hand = run.window, nil, nil, nil
        layer = layers[window]
        if not layer then
            layer = { root = GComponent.New(), [TILE] = { used = 0 }, [ARROW] = { used = 0 } }
            layer.root.touchable = false
            window:AddChildAt(layer.root, 0)          -- under the buttons of the game
            layers[window] = layer
        end
    end
    pace.onFrame[#pace.onFrame + 1] = function(run, seconds)
        guard(function()
            if run.rush then return clean() end
            field.map = look()
            if field.map and field.hand then
                touches()
                call("draw", seconds)
            end
            if field.map and field.over then field.over(run, seconds) end
            clean()
        end)
    end
    pace.onClear[#pace.onClear + 1] = function()
        if not layer then return end
        touch, field.hand = nil, nil
        guard(clean)
    end
end
