-- How fast an ordinary Arena fight runs: slow and fast rates, a full pause and slow motion. The engine moves a fight by
-- the length of each frame, so another speed or frame rate gave another fight. Here it always moves by the same step and
-- a rate only decides how many steps a frame takes, so the same start gives the same fight at every speed.
-- Other modes, and the Arena with "Tempo asli" chosen, run as the game made them.
return function(Server, log)
    local DefineEnum = require("Battle.DefineEnum")
    local BFZone = require("Battle.Logic.BFZone.BFZone")
    local fighting = require(uiTable.WndBattleFighting.script)
    local api = Server.Api
    local RATES = { 0.25, 0.5, 0.75, 1, 1.5, 2 }
    local DEFAULT, SLOW, RUSH = 0.75, 0.1, 4        -- RUSH: the speed of Skip in Boot.lua
    local STEP, MOST = 1 / 30, 6                    -- 6 steps are 0.2 s, the longest frame Boot.lua allows
    local OVER = DefineEnum.EZoneState.EOver

    -- run: the Arena fight on the screen. onStep: called before every step, inside the time of the fight.
    -- onClear: Skip, or the end of the fight. onFrame: once a frame, also in a pause.
    -- onPanel: the speed panel opens. onDraw: the buttons of the window are drawn again.
    local pace = { RATES = RATES, SLOW = SLOW, STEP = STEP, run = nil, onStep = {}, onClear = {}, onFrame = {}, onStart = {}, onPanel = {}, onDraw = {} }
    api.pace = pace

    local function field() return Battlefield:Instance() end
    local function safe(label, fn, ...)
        local good, err = pcall(fn, ...)
        if not good then log("arena pace " .. label .. " failed: " .. tostring(err)) end
        return good
    end
    local function each(list, ...) for _, fn in ipairs(list) do safe("hook", fn, ...) end end

    -- the player's choices; on: false brings back the speed of the game itself. pick: what choosing a hero does to time.
    -- rival: how well the opponent commands (Command.lua). behemoth: true when it waits for the player's call.
    -- cinema: the camera goes to an ultimate. film: a moment of slow motion at ultimates and deaths (both Lens.lua)
    function pace.settings()
        local S = api.save()
        if type(S.pace) ~= "table" then S.pace = {} end
        local s = S.pace
        if s.on == nil then s.on = true end
        local known
        for _, r in ipairs(RATES) do known = known or r == s.rate end
        if not known then s.rate = DEFAULT end
        if s.pick ~= "pause" and s.pick ~= "none" then s.pick = "slow" end
        if s.rival ~= "off" and s.rival ~= "easy" and s.rival ~= "hard" then s.rival = "normal" end
        s.behemoth, s.cinema, s.film = s.behemoth == true, s.cinema == true, s.film == true
        return s
    end
    function pace.set(key, value)
        pace.settings()[key] = value
        api.markDirty()
        pace.apply()
    end

    -- one rate at a time, never multiplied: Skip, then the player's slow motion, then a film moment, then the base
    function pace.rate()
        local run = pace.run
        if not run then return field():GetTimeScale() end
        return run.rush and RUSH or run.slow and SLOW or run.film or pace.settings().rate
    end
    function pace.apply()
        local run = pace.run
        if not run then return end
        field():SetTimeScale(pace.rate())
        -- animations and effects follow Unity's clock; during a highlighted ultimate the game holds it at 0 itself
        Timer:SetTimeScale((run.paused or field():IsPause()) and 0 or field():GetTimeScale())
    end
    function pace.pause(on)
        local run = pace.run
        if not run or run.rush then return end
        run.paused = on and true or false
        pace.apply()
    end
    function pace.slow(on)
        if not pace.run then return end
        pace.run.slow = on and true or false
        pace.apply()
    end

    ---------------------------------------------------------------- the clock
    local stepping = false
    local frameTime = Battlefield.BattleDeltaTime
    function Battlefield:BattleDeltaTime()
        if stepping then return STEP end
        return frameTime(self)
    end

    -- Between two steps a hero is drawn part of the way, or slow motion would stutter. The engine reads the true place
    -- again before the next step.
    local function put(unit, x, z)
        unit._zoneGOMgr:SetUnitPos(unit:GetUid(), unit:GetCamp(), x, unit._basePos.y, z)
    end
    local function eachUnit(zone, fn)
        local mgr = zone._battleMgr and zone._battleMgr:GetUnitMgr()
        if not mgr then return end
        for _, camp in ipairs({ DefineEnum.ECamp.EAttacker, DefineEnum.ECamp.EDefender }) do
            for _, unit in pairs(mgr:GetBattleUnits(camp) or {}) do
                if unit._zoneGOMgr and unit._basePos and not unit:IsDead() then fn(unit) end
            end
        end
    end
    pace.eachUnit = eachUnit
    local function settle(run)
        for unit in pairs(run.drawn) do
            run.drawn[unit] = nil
            if not unit:IsDestroy() and unit._zoneGOMgr then put(unit, unit._basePos.x, unit._basePos.z) end
        end
    end
    local function remember(run, zone)
        run.from = {}
        eachUnit(zone, function(unit) run.from[unit] = { unit._basePos.x, unit._basePos.z } end)
    end
    local function glide(run, zone)
        local part = run.left / STEP
        eachUnit(zone, function(unit)
            local from, to = run.from[unit], unit._basePos
            if not from then return end
            local dx, dz = to.x - from[1], to.z - from[2]
            local far = dx * dx + dz * dz
            if far > 1e-8 and far < 1 then           -- further than that is a leap, which is drawn as one
                run.drawn[unit] = true
                put(unit, from[1] + dx * part, from[2] + dz * part)
            end
        end)
    end

    local function halted(zone)
        return field():IsSystemPause() or zone._pauseMgr and zone._pauseMgr:CarrierShow() or zone._bfZoneState == OVER
    end
    local function oneStep(zone)
        zone:OnBattleUpdate()
        if field():IsPause() or halted(zone) or not zone._attackerTeam then return end
        if zone._battleMgr then zone._battleMgr:LateUpdate(STEP)
        else
            zone._attackerTeam:UpdateRender(STEP)
            if zone._curTargetTeam then zone._curTargetTeam:UpdateRender(STEP) end
        end
    end

    local update, late = BFZone.OnUpdate, BFZone.OnLateUpdate
    local touch = require("Battle.Logic.BFZone.BaseBFZone").OnUpdate
    function BFZone:OnUpdate()
        stepping = false                -- a step that failed leaves it on
        local run = pace.run
        if not run or run.zone ~= self then return update(self) end
        if halted(self) then return end
        touch(self)
        local seconds = math.min(Time.unscaledDeltaTime, 0.1)
        frameTime(field())              -- notes a low frame rate for the effects
        each(pace.onFrame, run, seconds)
        if run.paused then
            if UnityEngine.Time.timeScale ~= 0 then Timer:SetTimeScale(0) end      -- the game's own pause window closed
            return
        end
        settle(run)
        run.left = math.min(run.left + seconds * pace.rate(), MOST * STEP)      -- time that is lost is not made up
        while run.left >= STEP - 1e-6 do
            run.left = math.max(run.left - STEP, 0)
            if run.left < STEP then remember(run, self) end
            stepping = true
            each(pace.onStep, run)
            oneStep(self)
            stepping = false
            if pace.run ~= run or run.paused or halted(self) then break end
        end
        if pace.run == run and not run.rush then safe("glide", glide, run, self) end
    end
    function BFZone:OnLateUpdate()
        local run = pace.run
        if not run or run.zone ~= self then return late(self) end
        if not run.paused and not field():IsSystemPause() and self._attackerTeam and self._cameraMgr then
            self._cameraMgr:OnUpdate(Time.deltaTime)
        end
    end

    ---------------------------------------------------------------- the fight window
    local function clear(run)
        run.paused, run.slow, run.film = false, false, false
        each(pace.onClear, run)
    end
    local function leave()
        local run = pace.run
        if not run then return end
        clear(run)
        safe("settle", settle, run)
        pace.run, stepping = nil, false
    end
    local function enter(window)
        leave()
        if window.data.battleType ~= BattleType.ENArena or not pace.settings().on then return end
        local zone = field():GetBFZone(field():GetBattlefiledID(BattleType.ENArena))
        if not zone or getmetatable(zone) ~= BFZone then return end      -- a recorded fight has a zone of its own kind
        pace.run = { zone = zone, window = window, left = 0, from = {}, drawn = {}, paused = false, slow = false, film = false, rush = false }
        each(pace.onStart, pace.run)
    end

    -- in the order the window works through them: shown, speed, Skip, hidden
    local shown, hide, speed = fighting.OnShown, fighting.OnHide, fighting.SetSpeedScale
    local click, pass = fighting.OnBtnSpeedClick, fighting.OnPassClick
    function fighting:OnShown(...)
        safe("start", enter, self)
        local out = shown(self, ...)
        safe("controls", pace.draw, self)
        return out
    end
    function fighting:OnHide(...)
        leave()
        return hide(self, ...)          -- sets the clock back to 1
    end
    function fighting:SetSpeedScale(...)
        speed(self, ...)
        if pace.run and pace.run.window == self then pace.apply() end
    end
    function fighting:OnBtnSpeedClick(...)
        local run = pace.run
        if not run or run.window ~= self then return click(self, ...) end
        if run.rush then return end
        local at = 1
        for i, rate in ipairs(RATES) do if rate == pace.settings().rate then at = i end end
        pace.set("rate", RATES[at % #RATES + 1])
        safe("controls", pace.draw, self)
    end
    function fighting:OnPassClick(item, ...)
        local run = pace.run
        if run and item and (tonumber(item.sender.iTag) or 0) <= 0 then
            clear(run)
            pace.apply()
        end
        local out = pass(self, item, ...)
        if run and pace.run == run then
            -- a fight that has to be fought plays on at the speed Boot.lua gave it
            run.rush = math.max(field():GetTimeScale(), field()._nextTimeScale or 0) >= RUSH
            safe("controls", pace.draw, self)
        end
        return out
    end

    ---------------------------------------------------------------- what the player presses
    local GREY, ORANGE = { 0.16, 0.2, 0.27, 0.92 }, { 0.93, 0.55, 0.13, 1 }
    -- a flat button out of plain objects, as in HeroTrash.lua
    function pace.plate(parent, x, y, w, h, size, press)
        local b = { w = w, h = h, root = GComponent.New(), back = GGraph.New(), text = GTextField.New() }
        b.root:SetSize(w, h)
        b.root.opaque = press ~= nil
        b.root.touchable = press ~= nil
        b.back:SetSize(w, h)
        b.back.touchable, b.text.touchable = false, false
        b.root:AddChild(b.back)
        local format = b.text.textFormat
        format.size, format.color = size, Color.New(1, 1, 1, 1)
        b.text.textFormat = format
        b.root:AddChild(b.text)
        if press then b.root.onClick:Set(function() safe("press", press) end, {}) end
        b.root:SetXY(x, y)
        parent:AddChild(b.root)
        function b.set(text, on)
            local c = on and ORANGE or GREY
            local color = Color.New(c[1], c[2], c[3], c[4])
            b.back:DrawRect(b.w, b.h, 0, color, color)
            b.text.text = text
            if press then b.text:SetXY(math.floor((b.w - b.text.width) / 2), math.floor((b.h - b.text.height) / 2))
            else b.text:SetXY(12, 8) end
        end
        return b
    end
    function pace.name(rate) return (tostring(rate):gsub("%.", ",")) .. "x" end

    local PICK = { slow = "Pilih hero: pelan 0,1x", pause = "Pilih hero: jeda penuh", none = "Pilih hero: waktu tetap jalan" }
    local AFTER = { slow = "pause", pause = "none", none = "slow" }
    local RIVAL = { off = "mati", easy = "mudah", normal = "normal", hard = "sulit" }
    local HARDER = { off = "easy", easy = "normal", normal = "hard", hard = "off" }
    local function switch(key, name, yes, no)
        return { text = function(s) return name .. ": " .. (s[key] and yes or no), s[key] end,
            press = function(s) pace.set(key, not s[key]) end }
    end
    local MORE = {
        { text = function(s) return "AI lawan: " .. RIVAL[s.rival], s.rival ~= "off" end,
            press = function(s) pace.set("rival", HARDER[s.rival]) end },
        switch("behemoth", "Behemoth", "tunggu", "otomatis"),
        switch("cinema", "Sinematik", "aktif", "mati"),
        switch("film", "Slow otomatis", "aktif", "mati"),
    }
    local controls = setmetatable({}, { __mode = "k" })          -- window -> its buttons
    pace.controls = controls
    local function build(window)
        local c = { open = false }
        controls[window] = c
        local function redraw() pace.draw(window) end
        local y = window.btnSpeed.y + 18
        c.tempo = pace.plate(window, 396, y, 170, 100, 34, function()
            c.open = not c.open
            if c.open then each(pace.onPanel, window) end
            redraw()
        end)
        c.pause = pace.plate(window, 574, y, 150, 100, 34, function()
            pace.pause(not pace.run.paused)
            redraw()
        end)
        c.panel = GComponent.New()
        c.panel:SetSize(1064, 324)
        c.panel:SetXY(8, y - 344)
        window:AddChild(c.panel)
        c.rates = {}
        for i, rate in ipairs(RATES) do
            c.rates[i] = pace.plate(c.panel, (i - 1) * 178, 0, 170, 100, 36, function() pace.set("rate", rate) redraw() end)
        end
        c.pick = pace.plate(c.panel, 0, 108, 526, 100, 32, function() pace.set("pick", AFTER[pace.settings().pick]) redraw() end)
        c.on = pace.plate(c.panel, 534, 108, 526, 100, 32, function()
            local s = pace.settings()
            pace.set("on", not s.on)
            GlobalFunc.ShowTipWin(s.on and "Tempo Arena aktif mulai pertarungan berikutnya"
                or "Tempo asli game dipakai mulai pertarungan berikutnya")
            redraw()
        end)
        c.more = {}
        for i, one in ipairs(MORE) do
            c.more[i] = pace.plate(c.panel, (i - 1) * 267, 216, 259, 100, 28, function() one.press(pace.settings()) redraw() end)
        end
        return c
    end
    function pace.draw(window)
        local c = controls[window]
        local arena = window.data.battleType == BattleType.ENArena
        if not arena then
            if c then c.tempo.root.visible, c.pause.root.visible, c.panel.visible = false, false, false end
            each(pace.onDraw, window)
            return
        end
        c = c or build(window)
        local run, s = pace.run, pace.settings()
        local free = not (run and run.rush)
        c.tempo.root.visible = free
        c.tempo.set(run and pace.name(s.rate) or "Tempo", c.open)
        c.pause.root.visible = run ~= nil and free
        c.pause.set(run and run.paused and "Lanjut" or "Jeda", run and run.paused)
        c.panel.visible = c.open and free
        for i, rate in ipairs(RATES) do c.rates[i].set(pace.name(rate), s.on and rate == s.rate) end
        c.pick.set(PICK[s.pick], false)
        for i, one in ipairs(MORE) do c.more[i].set(one.text(s)) end
        c.on.set(s.on and "Tempo Arena: aktif" or "Tempo Arena: mati (asli)", s.on)
        each(pace.onDraw, window)
    end
end
