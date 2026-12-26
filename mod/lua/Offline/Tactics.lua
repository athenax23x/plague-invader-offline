-- Choosing a hero in an ordinary Arena fight and telling it what to do: taps, drags and pinches, the panel, and what is
-- known about the chosen one (who attacks it, who heals it, what holds it). Orders.lua and Command.lua decide what is
-- allowed; nothing here moves a hero by itself.
return function(Server, log)
    local SkillsEnum = require("Battle.Data.SkillsEnum")
    local DefineEnum = require("Battle.DefineEnum")
    local BFZone = require("Battle.Logic.BFZone.BFZone")
    local CUnitCIC = require("Battle/Logic/Unit/CUnitCIC")      -- the spelling the game loads it by
    local fighting = require(uiTable.WndBattleFighting.script)
    local pace, orders, command, lens = Server.Api.pace, Server.Api.orders, Server.Api.command, Server.Api.lens
    local Buff = SkillsEnum.EUnitBuffState
    local MINE = orders.MINE
    local DRAG, NEAR = 0.02, 0.06       -- parts of the screen's width: when a touch becomes a drag, how close a tap has to be
    local RECENT = 2                    -- seconds of the fight a hit or a heal stays on the panel

    -- chosen: the hero the panel is about. mode: what the next tap is for ("move", "guard", "focus", "protect", "strike")
    local t = { chosen = nil, mode = nil, open = false }
    Server.Api.tactics = t
    local window, touchFrom, note, noteLeft, slowed, paused, waited = nil, nil, nil, 0, false, false, 0
    local met = setmetatable({}, { __mode = "k" })      -- unit -> { hit = { uid = when }, heal = { uid = when } }
    lens.busy = function() return t.chosen ~= nil or t.mode ~= nil end

    local PROMPT = { move = "Tap lokasi tujuan", guard = "Tap teman yang mau dijaga", focus = "Tap lawan yang mau difokus",
        protect = "Tap teman yang mau dilindungi", strike = "Tap lawan yang mau diserbu" }
    local function name(unit)
        local row = ConfigMgr.Get(ConfigData.BaseHero):GetById(unit:GetCfgID())
        local text = row and tostring(row.name or "") or ""
        return text ~= "" and text or "Hero " .. tostring(unit:GetBPFlag())
    end
    local function say(text)
        note, noteLeft = text, 2.5
        t.draw()
    end
    t.say = say
    orders.tell = function(unit, text) if unit:GetCamp() == MINE then say(name(unit) .. ": " .. text) end end

    ---------------------------------------------------------------- choosing
    -- what choosing does to time is the player's setting; closing undoes only what choosing did
    local function calm(on)
        local run, how = pace.run, pace.settings().pick
        if not run then return end
        if on then
            if how == "slow" and not run.slow then slowed = true pace.slow(true)
            elseif how == "pause" and not run.paused then paused = true pace.pause(true) end
        else
            if slowed then pace.slow(false) end
            if paused then pace.pause(false) end
            slowed, paused = false, false
        end
        if window then pace.draw(window) end
    end
    function t.close()
        t.chosen, t.mode, t.open = nil, nil, false
        calm(false)
        t.draw()
    end
    function t.choose(unit)
        if not pace.run or pace.run.rush or not unit or unit:IsDead() then return end
        if t.chosen == unit then return t.close() end
        t.chosen, t.mode, t.open = unit, nil, true
        local c = window and pace.controls[window]
        if c then c.open = false end
        calm(true)
        t.draw()
    end
    -- the button or the tap that finishes a mode, or an order without one
    function t.tapUnit(unit)
        local mode, chosen = t.mode, t.chosen
        if not mode then
            if chosen and chosen:GetCamp() == MINE and unit:GetCamp() ~= MINE then
                local good, why = orders.give(chosen, { kind = "attack", target = unit })
                return say(good and "Serang " .. name(unit) or why)
            end
            return t.choose(unit)
        end
        if mode == "move" then return end
        t.mode = nil
        if mode == "guard" then
            local good, why = orders.give(chosen, { kind = "guard", target = unit })
            return say(good and "Jaga " .. name(unit) or why)
        end
        local good, why = command.give(MINE, mode, unit)
        say(good and "Perintah tim jalan: " .. name(unit) or why)
    end
    function t.tapGround(x, z)
        if t.mode ~= "move" or not t.chosen then return end
        t.mode = nil
        local good, why = orders.give(t.chosen, { kind = "move", x = x, z = z })
        say(good and "Menuju lokasi" or why)
    end

    ---------------------------------------------------------------- touches on the arena
    local function screen(unit)
        local mgr, p = pace.run.zone._cameraMgr, unit._basePos
        if not mgr or not mgr._mainCamera then return end
        return mgr._mainCamera:WorldToScreenPoint(Vector3.New(p.x, p.y + 0.8, p.z))
    end
    -- the hero whose body is nearest to a tap; the picture decides, so it works at every zoom
    local function under(x, y)
        local found, best
        pace.eachUnit(pace.run.zone, function(unit)
            local s = screen(unit)
            local far = s and math.sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2)
            if far and far < UnityEngine.Screen.width * NEAR and (not best or far < best) then found, best = unit, far end
        end)
        return found
    end
    local function spread()
        local input = UnityEngine.Input
        if (tonumber(input.touchCount) or 0) < 2 then return end
        local a, b = input.GetTouch(0).position, input.GetTouch(1).position
        return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
    end
    local function touches()
        local input = UnityEngine.Input
        local wide = spread()
        if wide then                                            -- two fingers zoom, and take back a walk being drawn
            if touchFrom and touchFrom.ui then return end
            touchFrom = touchFrom or {}
            if touchFrom.wide and touchFrom.wide > 1 then lens.zoom(wide / touchFrom.wide) end
            touchFrom.wide, touchFrom.kind = wide, "zoom"
            return
        end
        local p = input.mousePosition
        if input.GetMouseButtonDown(0) then
            touchFrom = { x = p.x, y = p.y, lastX = p.x, lastY = p.y, ui = Stage.isTouchOnUI }
            if not touchFrom.ui then touchFrom.unit = under(p.x, p.y) end
        elseif input.GetMouseButtonUp(0) then
            local from = touchFrom
            touchFrom = nil
            if not from or from.ui or from.kind == "zoom" or from.kind == "pan" then return end
            local x, z = lens.ground(p.x, p.y)
            if from.kind == "walk" then
                if x and t.chosen then t.mode = "move" t.tapGround(x, z) end
            elseif from.unit and not from.unit:IsDead() and t.mode ~= "move" then t.tapUnit(from.unit)
            elseif x then t.tapGround(x, z) end
        elseif input.GetMouseButton(0) and touchFrom and not touchFrom.ui and touchFrom.kind ~= "zoom" then
            local from = touchFrom
            if not from.kind and math.abs(p.x - from.x) + math.abs(p.y - from.y) > UnityEngine.Screen.width * DRAG then
                local own = from.unit and from.unit == t.chosen and from.unit:GetCamp() == MINE
                from.kind = own and "walk" or "pan"
            end
            if from.kind == "pan" then lens.pan(from.lastX, from.lastY, p.x, p.y) end
            from.lastX, from.lastY = p.x, p.y
        elseif touchFrom and not input.GetMouseButton(0) then touchFrom = nil end      -- the app was away for the release
    end
    local touch = BFZone.OnTouchDown
    function BFZone:OnTouchDown(...)
        -- a tap while a hero is chosen is an order, not a new target for the mecha
        if pace.run and pace.run.zone == self and (t.chosen or t.mode) then return end
        return touch(self, ...)
    end

    ---------------------------------------------------------------- what happened to whom
    local apply = CUnitCIC.ApplyDamage
    function CUnitCIC:ApplyDamage(info, kind, ...)
        if pace.run and info and info._uid then
            local known = met[self] or { hit = {}, heal = {} }
            met[self] = known
            known[kind == DefineEnum.EHurtTextType.Cure and "heal" or "hit"][info._uid] = orders.clock
        end
        return apply(self, info, kind, ...)
    end
    local STATES = { { Buff.Dizzy, "Stun" }, { Buff.Petrification, "Membatu" }, { Buff.Entangle, "Terikat" }, { Buff.Silence, "Bisu" },
        { Buff.Disarm, "Dilucuti" }, { Buff.NoCure, "Tidak bisa diheal" }, { Buff.Invincible, "Kebal" }, { Buff.Stealth, "Menghilang" } }
    -- who does what to a hero right now. aims: chose it as target; hits: has really hit it lately
    function t.about(unit)
        local out = { aims = {}, hits = {}, heals = {}, guards = {}, states = {}, target = unit:GetCurTarget() }
        local known = met[unit] or { hit = {}, heal = {} }
        pace.eachUnit(pace.run.zone, function(other)
            local uid = other:GetUid()
            if other:GetCamp() ~= unit:GetCamp() then
                if other:GetCurTarget() == unit then out.aims[#out.aims + 1] = other end
                if known.hit[uid] and orders.clock - known.hit[uid] <= RECENT then out.hits[#out.hits + 1] = other end
            elseif other ~= unit then
                if known.heal[uid] and orders.clock - known.heal[uid] <= RECENT then out.heals[#out.heals + 1] = other end
                if orders.guard[other] == unit and unit:GetCamp() == MINE then out.guards[#out.guards + 1] = other end
            end
        end)
        for _, s in ipairs(STATES) do if unit:IsHaveBuffState(s[1]) then out.states[#out.states + 1] = s[2] end end
        if unit:GetForceUnit() then out.states[#out.states + 1] = "Provokasi" end
        return out
    end

    ---------------------------------------------------------------- the panel
    local HOLD = { hold = "tahan", shield = "tunggu shield habis", hurt = "tunggu tim sekarat", together = "bareng tim" }
    local function nextHold(now)
        if not now then return orders.HOLDS[1] end
        for i, how in ipairs(orders.HOLDS) do if how == now then return orders.HOLDS[i + 1] end end
    end
    local parts = setmetatable({}, { __mode = "k" })        -- window -> its plates
    t.controls = parts
    local function mode(what)
        return function()
            t.mode = t.mode ~= what and what or nil
            t.draw()
        end
    end
    local function build()
        local c = {}
        parts[window] = c
        local y, plate = window.btnSpeed.y + 18, pace.plate
        c.team = plate(window, 732, y, 196, 100, 32, function()
            if t.open then return t.close() end
            t.open = true
            local speed = pace.controls[window]
            if speed then speed.open = false pace.draw(window) end
            t.draw()
        end)
        c.info = plate(window, 5, y - 350, 890, 134, 26)
        c.shut = plate(window, 901, y - 350, 174, 134, 30, t.close)
        local function row(i, top, size, press) return plate(window, 5 + (i - 1) * 214, top, 208, 100, size or 26, press) end
        c.hero = {
            row(1, y - 210, 28, mode("move")), row(2, y - 210, 28, mode("guard")),
            row(3, y - 210, 22, function()
                local kept = orders.ult[t.chosen]
                local how = nextHold(kept and kept.how)
                local good, why = orders.hold(t.chosen, how)
                say(good and "Ultimate: " .. (HOLD[how] or "otomatis") or why)
            end),
            row(4, y - 210, 26, function()
                local good, why = orders.release(t.chosen)
                say(good and "Ultimate dilepas" or why)
            end),
            row(5, y - 210, 28, function()
                orders.auto(t.chosen)
                t.mode = nil
                say("Kembali otomatis")
            end),
        }
        c.all = {
            row(1, y - 104, 26, mode("focus")), row(2, y - 104, 26, mode("protect")), row(3, y - 104, 26, mode("strike")),
            row(4, y - 104, 24, function()
                local good, why = orders.callBehemoth()
                say(good and "Behemoth turun" or why)
            end),
            row(5, y - 104, 26, function()
                if lens.moved() then lens.reset() elseif not lens.track(t.chosen) then return say("Pilih hero dulu") end
                t.draw()
            end),
        }
        c.marks = {}
        for i = 1, 14 do
            c.marks[i] = plate(window, 0, 0, 130, 38, 22)
            c.marks[i].root.visible = false
        end
        return c
    end
    local function names(list)
        local out = {}
        for i, unit in ipairs(list) do out[i] = name(unit) end
        return table.concat(out, ", ")
    end
    local function percent(unit, now, most) return math.floor(100 * unit:GetParam(now) / math.max(unit:GetParam(most), 1) + 0.5) .. "%" end
    local function describe()
        if t.mode then return PROMPT[t.mode] .. "\nTap tombolnya lagi untuk batal" end
        local lines = {}
        if t.chosen then
            local about = t.about(t.chosen)
            lines[1] = name(t.chosen) .. "  HP " .. percent(t.chosen, "hp", "maxHp") .. "  Energi " .. percent(t.chosen, "curMp", "maxMp")
                .. (#about.states > 0 and "  [" .. table.concat(about.states, ", ") .. "]" or "")
            lines[2] = (about.target and "Target: " .. name(about.target) or "Belum ada target")
                .. (#about.heals > 0 and "  Diheal: " .. names(about.heals) or "") .. (#about.guards > 0 and "  Dijaga: " .. names(about.guards) or "")
            lines[3] = #about.aims == 0 and #about.hits == 0 and "Tidak sedang diserang"
                or "Diincar: " .. (#about.aims > 0 and names(about.aims) or "-") .. (#about.hits > 0 and "  Kena serang: " .. names(about.hits) or "")
        else lines[1] = "Tap hero untuk memilih, atau pakai perintah tim" end
        if noteLeft > 0 and note then lines[#lines > 2 and 3 or #lines + 1] = note end
        return table.concat(lines, "\n")
    end
    local function drawNow()
        if not window then return end
        local run, c = pace.run, parts[window]
        if not run then
            if c then
                for _, b in ipairs({ c.team, c.info, c.shut }) do b.root.visible = false end
                for _, list in ipairs({ c.hero, c.all, c.marks }) do for _, b in ipairs(list) do b.root.visible = false end end
            end
            return
        end
        c = c or build()
        local free = not run.rush
        local open, own = free and t.open, t.chosen and t.chosen:GetCamp() == MINE
        c.team.root.visible = free
        c.team.set("CP " .. command.team[MINE].points .. "/5", t.open)
        c.info.root.visible, c.shut.root.visible = open, open
        for _, b in ipairs(c.hero) do b.root.visible = open and own or false end
        for _, b in ipairs(c.all) do b.root.visible = open end
        if not open then return end
        c.info.set(describe())
        c.shut.set("Tutup")
        if own then
            local kept = orders.ult[t.chosen]
            c.hero[1].set("Pindah", t.mode == "move")
            c.hero[2].set("Jaga", t.mode == "guard" or orders.guard[t.chosen] ~= nil)
            c.hero[3].set("Ultimate:\n" .. (kept and HOLD[kept.how] or "otomatis"), kept ~= nil)
            c.hero[4].set("Lepas\nultimate")
            c.hero[5].set("Auto")
        end
        local now = command.active(MINE)
        for i, one in ipairs({ { "focus", "Fokus" }, { "protect", "Lindungi" }, { "strike", "Serbu" } }) do
            c.all[i].set(one[2] .. "\n" .. command.KINDS[one[1]].cost .. " CP", t.mode == one[1] or now and now.kind == one[1])
        end
        local behemoth = pace.settings().behemoth and orders.behemoth()
        c.all[4].root.visible = behemoth and true or false
        c.all[4].set(behemoth == "ready" and "Panggil\nBehemoth" or behemoth == "called" and "Behemoth\nturun" or "Behemoth\nbelum siap", behemoth == "ready")
        c.all[5].set(lens.moved() and "Reset\nkamera" or "Ikuti\nhero", lens.moved())
    end
    function t.draw()
        local good, err = pcall(drawNow)
        if not good then log("arena panel failed: " .. tostring(err)) end
    end

    -- small signs over the heroes that have to do with the chosen one; a word on each, not only a colour
    local function marks()
        local c = window and parts[window]
        if not c then return end
        local used, camera = 0, pace.run.zone._cameraMgr and pace.run.zone._cameraMgr._mainCamera
        local function at(x, y, z, text, on, row)
            used = used + 1
            local b = c.marks[used]
            if not b then return end
            local s = camera:WorldToScreenPoint(Vector3.New(x, y, z))
            local p = window:GlobalToLocal(Vector2(s.x, Stage.inst.height - s.y))
            b.root:SetXY(p.x - 65, p.y - 40 * (row or 1))
            b.root.visible = true
            if b.said ~= text then b.said = text b.set(text, on) end
        end
        local function over(unit, text, on, row) at(unit._basePos.x, unit._basePos.y + 2, unit._basePos.z, text, on, row) end
        if camera and t.open and t.chosen and not pace.run.rush then
            local about, order = t.about(t.chosen), orders.one[t.chosen]
            over(t.chosen, "DIPILIH", true)
            for _, unit in ipairs(about.aims) do over(unit, "MENGINCAR", true) end
            for _, unit in ipairs(about.heals) do over(unit, "HEAL", false) end
            for _, unit in ipairs(about.guards) do over(unit, "JAGA", false, 2) end
            if about.target then over(about.target, about.target:GetCamp() == t.chosen:GetCamp() and "BANTU" or "TARGET", false, 2) end
            if order and t.chosen:GetCamp() == MINE then
                if order.kind == "move" then at(order.x, t.chosen._basePos.y, order.z, "TUJUAN", true)
                elseif order.target then over(order.target, "PERINTAH", true, 3) end
            end
        end
        for i = used + 1, #c.marks do c.marks[i].root.visible = false end
    end

    ---------------------------------------------------------------- the fight window
    local faults = 0
    pace.onFrame[#pace.onFrame + 1] = function(run, seconds)
        if faults > 3 then return end       -- something the phone does not have: leave the fight alone
        local good, err = pcall(function()
            if not run.rush then touches() end
            if t.chosen and t.chosen:IsDead() then
                local who = name(t.chosen)
                t.close()
                say(who .. " gugur")
            end
            noteLeft, waited = noteLeft - seconds, waited + seconds
            if waited >= 0.2 then waited = 0 t.draw() end
            marks()
        end)
        if not good then
            faults = faults + 1
            log("arena panel failed: " .. tostring(err))
        end
    end
    local function forget()
        t.chosen, t.mode, t.open, touchFrom, slowed, paused, noteLeft = nil, nil, false, nil, false, false, 0
        if window then
            t.draw()
            local c = parts[window]
            for _, b in ipairs(c and c.marks or {}) do b.root.visible = false end
        end
    end
    pace.onStart[#pace.onStart + 1] = function(run) window = run.window forget() end
    pace.onClear[#pace.onClear + 1] = forget
    pace.onPanel[#pace.onPanel + 1] = function() if t.open then t.close() end end
    pace.onDraw[#pace.onDraw + 1] = function(shown) window = shown t.draw() end

    -- the portraits: a tap chooses the hero. The game makes them deaf until an ultimate is ready
    local portrait, refresh = ComBtnUnit.OnBtnUnitSkillClick, ComBtnUnit.OnRefreshUnitUI
    function ComBtnUnit:OnBtnUnitSkillClick(item, ...)
        local run = pace.run
        if not run then return portrait(self, item, ...) end
        local uid = tonumber(item.sender.iTagExt) or 0
        pace.eachUnit(run.zone, function(unit)
            if uid ~= 0 and unit:GetCamp() == MINE and unit:GetUid() == uid then uid = 0 t.tapUnit(unit) end
        end)
    end
    function ComBtnUnit:OnRefreshUnitUI(objId, maxHp, hp, ...)
        refresh(self, objId, maxHp, hp, ...)
        local mine = pace.run and self._btnUnitsMap[objId]
        if mine and (tonumber(hp) or 0) > 0 then mine.btnGo.touchable = true end
    end
end
