-- How fast an ordinary Arena fight runs, and who casts its ultimates. The engine moves a fight by
-- the length of each frame, so another speed or frame rate gave another fight. Here it always moves by the same step and
-- a rate only decides how many steps a frame takes, so the same start gives the same fight at every speed.
-- Other modes, and the Arena with "Mode: asli" chosen on its page, run as the game made them.
return function(Server, log)
    local DefineEnum = require("Battle.DefineEnum")
    local BFZone = require("Battle.Logic.BFZone.BFZone")
    local fighting = require(uiTable.WndBattleFighting.script)
    local api = Server.Api
    local RATES = { 0.5, 0.75, 1, 1.5, 2 }
    local DEFAULT, RUSH = 0.75, 4        -- RUSH: the speed of Skip in Boot.lua
    local STEP, MOST = 1 / 30, 6                    -- 6 steps are 0.2 s, the longest frame Boot.lua allows
    local OVER = DefineEnum.EZoneState.EOver

    -- run: the Arena fight on the screen. run.hold: tells before a step whether the fight still waits (Prepare.lua).
    -- onStep: called before every step, inside the time of the fight. onClear: Skip, or the end of the fight, which sets
    -- run.gone. onFrame: once a frame, before its steps. onLate: once a frame, when nothing moves any more before it is drawn.
    local pace = { RATES = RATES, STEP = STEP, run = nil, onStep = {}, onClear = {}, onFrame = {}, onLate = {}, onStart = {} }
    api.pace = pace

    local function field() return Battlefield:Instance() end
    local function safe(label, fn, ...)
        local good, err = pcall(fn, ...)
        if not good then log("arena pace " .. label .. " failed: " .. tostring(err)) end
        return good
    end
    local function each(list, ...) for _, fn in ipairs(list) do safe("hook", fn, ...) end end

    -- the player's choices. on: false brings back the Arena of the game itself, untouched. auto: heroes use their ultimates
    -- themselves. smart: false keeps the clock but not the thinking of Brain.lua, for comparing the two
    function pace.settings()
        local S = api.save()
        if type(S.pace) ~= "table" then S.pace = {} end
        local s = S.pace
        if s.on == nil then s.on = true end
        if s.smart == nil then s.smart = true end
        local known
        for _, r in ipairs(RATES) do known = known or r == s.rate end
        if not known then s.rate = DEFAULT end
        if s.auto == nil then s.auto = true end
        return s
    end
    function pace.set(key, value)
        pace.settings()[key] = value
        api.markDirty()
        pace.apply()
    end

    -- one rate at a time, never multiplied: Skip, then the player's choice
    function pace.rate()
        local run = pace.run
        if not run then return field():GetTimeScale() end
        return run.rush and RUSH or pace.settings().rate
    end
    function pace.apply()
        local run = pace.run
        if not run then return end
        field():SetTimeScale(pace.rate())
        -- animations and effects follow Unity's clock; during a highlighted ultimate the game holds it at 0 itself
        Timer:SetTimeScale(field():IsPause() and 0 or field():GetTimeScale())
    end

    ---------------------------------------------------------------- the clock
    local stepping = false
    local frameTime = Battlefield.BattleDeltaTime
    function Battlefield:BattleDeltaTime()
        if stepping then return STEP end
        return frameTime(self)
    end

    -- Between two steps a hero is drawn part of the way, or a slow fight would stutter. The engine reads the true place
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
        settle(run)
        run.left = math.min(run.left + seconds * pace.rate(), MOST * STEP)      -- time that is lost is not made up
        while run.left >= STEP - 1e-6 do
            if run.hold and run.hold() then run.left = 0 break end
            run.left = math.max(run.left - STEP, 0)
            if run.left < STEP then remember(run, self) end
            stepping = true
            each(pace.onStep, run)
            oneStep(self)
            stepping = false
            if pace.run ~= run or halted(self) then break end
        end
        if pace.run == run and not run.rush then safe("glide", glide, run, self) end
    end
    function BFZone:OnLateUpdate()
        local run = pace.run
        if not run or run.zone ~= self then return late(self) end
        if not field():IsSystemPause() and self._attackerTeam and self._cameraMgr then
            self._cameraMgr:OnUpdate(Time.deltaTime)
        end
        each(pace.onLate, run)
    end

    ---------------------------------------------------------------- the fight window
    -- LogButton.java stays away as long as this file is there
    local ARENA = UnityEngine.Application.persistentDataPath .. "/offline_arena"
    local function leave()
        local run = pace.run
        if not run then return end
        run.gone = true
        os.remove(ARENA)
        each(pace.onClear, run)
        safe("settle", settle, run)
        pace.run, stepping = nil, false
    end
    local function enter(window)
        leave()
        if window.data.battleType ~= BattleType.ENArena or not pace.settings().on then return end
        local zone = field():GetBFZone(field():GetBattlefiledID(BattleType.ENArena))
        if not zone or getmetatable(zone) ~= BFZone then return end      -- a recorded fight has a zone of its own kind
        pace.run = { zone = zone, window = window, left = 0, from = {}, drawn = {}, rush = false }
        local mark = io.open(ARENA, "w")
        if mark then mark:close() end
        each(pace.onStart, pace.run)
    end

    -- in the order the window works through them: shown, speed, Skip, hidden
    local shown, hide, speed = fighting.OnShown, fighting.OnHide, fighting.SetSpeedScale
    local click, pass = fighting.OnBtnSpeedClick, fighting.OnPassClick
    local auto, autoClick = fighting.SetAuto, fighting.OnBtnAutoClick
    -- the game's own speed button: its pictures for 1x and 2x, its words for the others
    local FACE = { [1] = 9, [2] = 4 }
    local function face(window)
        if not pace.run or pace.run.window ~= window then return end
        local rate = pace.settings().rate
        window.btnSpeed:GetController("Ctrl_Type"):SetSelectedIndex(FACE[rate] or 8)
        if not FACE[rate] then window.btnSpeed:GetChild("text").text = (tostring(rate):gsub("%.", ",")) .. "x" end
    end
    function fighting:OnShown(...)
        safe("start", enter, self)
        local out = shown(self, ...)
        safe("speed", face, self)
        return out
    end
    function fighting:OnHide(...)
        leave()
        return hide(self, ...)          -- sets the clock back to 1
    end
    function fighting:SetSpeedScale(...)
        speed(self, ...)
        if pace.run and pace.run.window == self then pace.apply() face(self) end
    end
    function fighting:OnBtnSpeedClick(...)
        local run = pace.run
        if not run or run.window ~= self then return click(self, ...) end
        if run.rush then return end
        local at = 1
        for i, rate in ipairs(RATES) do if rate == pace.settings().rate then at = i end end
        pace.set("rate", RATES[at % #RATES + 1])
        face(self)
    end
    -- The game's own switch between automatic and manual ultimates, which it keeps shut in the Arena. The vehicle, which
    -- has no portrait to press, stays automatic.
    function fighting:SetAuto(value, ...)
        local run = pace.run
        if run and run.window == self then value = pace.settings().auto and 2 or 0 end
        return auto(self, value, ...)
    end
    function fighting:OnBtnAutoClick(...)
        local run = pace.run
        if not run or run.window ~= self then return autoClick(self, ...) end
        pace.set("auto", not pace.settings().auto)
        self:SetAuto()
    end
    pace.onStep[#pace.onStep + 1] = function(run)
        local team = not pace.settings().auto and run.zone._attackerTeam
        local leader = team and team._teamLeader
        local skills = leader and not leader:IsDead() and leader:GetSkillMgr()
        if skills and skills._isMpFull and not skills._isSkill then skills:SetSkillTag(true) end
    end
    function fighting:OnPassClick(item, ...)
        local run = pace.run
        if run and item and (tonumber(item.sender.iTag) or 0) <= 0 then
            each(pace.onClear, run)
            pace.apply()
        end
        local out = pass(self, item, ...)
        if run and pace.run == run then
            -- a fight that has to be fought plays on at the speed Boot.lua gave it
            run.rush = math.max(field():GetTimeScale(), field()._nextTimeScale or 0) >= RUSH
            if run.rush then auto(self, 2) end          -- too fast for anyone to cast by hand
        end
        return out
    end
end
