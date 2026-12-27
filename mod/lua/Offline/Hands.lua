-- Telling one hero of an ordinary Arena fight what to do, on the floor itself, while all others think for themselves:
-- tap a hero or its portrait, then an enemy or a place; or drag the hero there. An order stays until it is replaced, let
-- go or impossible. With manual ultimates a ready portrait casts on a tap and aims on a drag. Nothing here costs anything.
return function(Server, log)
    local BFZone = require("Battle.Logic.BFZone.BFZone")
    local api = Server.Api
    local pace, brain, field = api.pace, api.brain, api.field
    local MINE, INITIATIVE = brain.MINE, require("Battle.Data.SkillsEnum").ESkillType.Initiative

    -- chosen: the hero whose target and threats are shown. aim: what a drag points at: { unit, cast, foe, x, z, off }
    local hands = { chosen = nil, aim = nil }
    api.hands = hands
    local window, free, lit

    local function units(camp)
        local list = {}
        pace.eachUnit(pace.run.zone, function(unit) if not camp or unit:GetCamp() == camp then list[#list + 1] = unit end end)
        return list
    end
    local function enemies()
        local list = {}
        for _, unit in ipairs(units()) do if unit:GetCamp() ~= MINE then list[#list + 1] = unit end end
        return list
    end
    local function send(unit, order)
        local good, why = brain.give(unit, order)
        if not good then return GlobalFunc.ShowTipWin(why) end
        if unit:GetForceUnit() then GlobalFunc.ShowTipWin("Hero kena taunt, perintah jalan setelah lepas") end
    end

    ---------------------------------------------------------------- choosing
    -- the outline the game gives to a marked enemy, in gold for the hero that is listened to
    local function glow(unit)
        local was = lit
        lit = unit
        if was and was ~= unit and was._unitRender and not was:IsDestroy() then was:ReCurTargetRender(true) end
        local render = unit and unit._unitRender
        if not render or unit == was then return end
        if #render._tbCurTargetOutline == 0 then render:GetRenderOutline() end
        for _, line in pairs(render._tbCurTargetOutline) do
            line.OutlineColor = Color.New(1, 0.85, 0.2, 1)
            line.enabled = true
        end
    end
    function hands.choose(unit)
        hands.chosen = unit ~= hands.chosen and unit or nil
        glow(hands.chosen)
    end
    -- can be cast right now, as the game's own portrait button asks it
    function hands.ready(unit)
        if pace.settings().auto then return false end
        local skills = unit:GetSkillMgr()
        local first = skills:GetReadySkill()
        if first and first._priority == 1 and first._skillType ~= INITIATIVE or unit:CheckBattleIn() then return false end
        return skills._isMpFull and not skills._isSkill and (skills:CheckSkillAct() or skills:CheckInitiativeSkillNoLimit()) and true or false
    end

    ---------------------------------------------------------------- the player's hand
    hands.hand = {}
    local hand = hands.hand
    function hand.down(s)
        if s.card then
            for _, unit in ipairs(units(MINE)) do if unit:GetUid() == s.uid then s.unit = unit end end
            s.ready = s.unit and hands.ready(s.unit)
        else s.unit = field.under(s.x, s.y, units()) end
    end
    function hand.tap(s)
        local unit = s.unit
        if unit and unit:IsDead() then return end
        if s.ready then return end          -- the game's own button casts
        if unit and unit:GetCamp() == MINE then
            if brain.mind[unit] then hands.choose(unit) end
        elseif hands.chosen and unit then send(hands.chosen, { kind = "attack", target = unit })
        elseif hands.chosen and not s.card then send(hands.chosen, { kind = "move", x = s.gx, z = s.gz }) end
    end
    local function point(s, from)
        local unit = from.unit
        if not unit or unit:IsDead() or unit:GetCamp() ~= MINE or not brain.mind[unit] then return end
        return { unit = unit, cast = from.ready, foe = field.under(s.x, s.y, enemies()), x = s.gx, z = s.gz,
            off = s.y > window.com_BtnUnits.y }          -- back on the portraits: nothing is meant
    end
    function hand.drag(s, from)
        hands.aim = point(s, from)
        if hands.aim and hands.chosen ~= hands.aim.unit then hands.choose(hands.aim.unit) end
    end
    function hand.drop(s, from)
        local aim = point(s, from)
        hands.aim = nil
        if not aim or aim.off then return end
        if aim.foe then send(aim.unit, { kind = "attack", target = aim.foe, cast = aim.cast })
        elseif not aim.cast then send(aim.unit, { kind = "move", x = aim.x, z = aim.z }) end
    end
    function hand.lost() hands.aim = nil end

    ---------------------------------------------------------------- what is shown
    local function mark(unit, tone, alpha)
        local wide = unit:GetParam("radius") * 2.4
        field.tile(unit._basePos.x, unit._basePos.z, wide, wide, tone, alpha)
    end
    local function arrow(from, to, tone, alpha)
        field.arrow(from._basePos.x, from._basePos.z, to._basePos.x, to._basePos.z, tone, alpha, to:GetParam("radius") + 0.2)
    end
    function hand.draw()
        local unit, aim = hands.chosen, hands.aim
        if unit and unit:IsDead() then hands.choose(nil) unit = nil end
        local order = unit and brain.mind[unit] and brain.mind[unit].order
        free.visible = order and true or false
        if not unit then return end
        local at = unit._basePos
        mark(unit, field.GOLD, 1)
        for _, foe in ipairs(enemies()) do
            if foe:GetCurTarget() == unit then arrow(foe, unit, field.RED, 0.85) end
        end
        if aim and aim.unit == unit then
            if aim.off then return end
            if aim.foe then mark(aim.foe, field.RED, 1) arrow(unit, aim.foe, field.GOLD, 1)
            elseif not aim.cast then
                field.tile(aim.x, aim.z, 1.5, 1.3, brain.check(unit, { kind = "move", x = aim.x, z = aim.z }) and field.GOLD or field.RED, 1)
                field.arrow(at.x, at.z, aim.x, aim.z, field.GOLD, 1, 0.4)
            end
            return
        end
        local target = unit:GetCurTarget()
        if order and order.kind == "move" then
            field.tile(order.x, order.z, 1.5, 1.3, field.BLUE, 0.9)
            if not order.there then return field.arrow(at.x, at.z, order.x, order.z, field.GOLD, 1, 0.4) end
        elseif order then
            if not order.target:IsDead() then mark(order.target, field.RED, 1) end
            target = unit:GetForceUnit() or brain.canBeHit(order.target) and order.target or target      -- a taunt goes first
        end
        if target and not target:IsDead() then
            arrow(unit, target, field.GOLD, order and order.kind == "attack" and 1 or 0.7)
        end
    end

    ---------------------------------------------------------------- with the fight
    api.prepare.onFight = function()
        if pace.run and brain.on() then field.hand = hand end
    end
    local buttons = setmetatable({}, { __mode = "k" })
    pace.onStart[#pace.onStart + 1] = function(run)
        window, hands.chosen, hands.aim, lit = run.window, nil, nil, nil
        free = buttons[window]
        if not free then
            -- lets a hero go back to its own mind: the game's "Auto" button, beside the row of the game
            free = UIPackage.CreateObject("战斗界面", "BtnIcon")
            free:SetXY(374, window.btnSpeed.y)
            free:GetController("Ctrl_Type"):SetSelectedIndex(11)
            free:GetController("Ctrl_Selected"):SetSelectedIndex(1)
            free.onClick:Set(function() brain.release(hands.chosen) end, hands)
            window:AddChild(free)
            buttons[window] = free
        end
        free.visible = false
    end
    pace.onClear[#pace.onClear + 1] = function(run)
        hands.chosen, hands.aim = nil, nil
        if not run.gone then glow(nil) end
        lit, free.visible = nil, false
    end
    local touch = BFZone.OnTouchDown
    function BFZone:OnTouchDown(...)
        -- a tap while a hero listens is an order, not a new target for the vehicle
        if pace.run and pace.run.zone == self and (hands.chosen or api.prepare.on) then return end
        return touch(self, ...)
    end
end
