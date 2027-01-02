-- Seeing the heroes of an ordinary Arena fight past the Behemoth and the Mecha: both are drawn smaller, turn see-through
-- while they stand in front of a hero, that hero gets a frame in the colour of its team, and the camera steps back a
-- little when somebody leaves the picture. Only the picture changes. Sizes are the player's own (game settings).
return function(Server, log)
    local DefineEnum = require("Battle.DefineEnum")
    local CUnitRender = require("Battle.Render.CUnitRender")
    local setting = require(uiTable.WndSettingUI.script)
    local api = Server.Api
    local pace, brain, field, hands = api.pace, api.brain, api.field, api.hands
    local HERO, MINE = DefineEnum.EUnitType.Hero, brain.MINE
    local KIND = { [DefineEnum.EUnitType.Behemoth] = "behemoth", [DefineEnum.EUnitType.Carrier] = "mecha" }
    local NAME = { behemoth = "Behemoth", mecha = "Mecha" }
    local SIZES, DEFAULT = { 75, 85, 100 }, { behemoth = 75, mecha = 85 }
    -- how high the models are and half as wide, measured in the game's files: the bodies without wings, tails and barrels
    local HIGH, WIDE = { behemoth = 3.4, mecha = 2.5 }, { behemoth = 1.6, mecha = 1.1 }
    local BODY, TALL = 0.4, 1.3                         -- the same for a hero
    local HIDDEN, SEEN = 0.5, 0.3                       -- the share of a hero that is covered when it counts, and when no more
    local ONE, MORE, CHOSEN = 0.6, 0.35, 0.2            -- how much of the model stays when it covers one, several, the chosen one
    local FADE, STAY = 4, 0.35                          -- opacity per second; seconds before it comes back
    local FAR, OUT, BACK, REST = 1.08, 0.06, 0.03, 2    -- the camera: at most, per second either way, seconds before it returns
    -- Their opacity is _Color.a. Two forms of the oldest vehicles have a shader that works it out differently: those stay solid.
    local CLEAR = { ["Custom/CharBaseToonMask"] = true, ["KYEffect/CharHoloToonMask"] = true, ["KYEffect/CharHoloToonMaskAlpha"] = true }
    local BEHIND = 3001                                 -- drawn after the faces of the heroes (3001, further away), or they are missing

    local sight = { SIZES = SIZES, DEFAULT = DEFAULT, HIDDEN = HIDDEN, big = {}, covered = {}, zoom = 1, faults = {} }
    api.sight = sight

    ---------------------------------------------------------------- the player's choice
    function sight.settings()
        local S = api.save()
        if type(S.sight) ~= "table" then S.sight = {} end
        for kind, size in pairs(DEFAULT) do
            local known
            for _, one in ipairs(SIZES) do known = known or one == S.sight[kind] end
            if not known then S.sight[kind] = size end
        end
        return S.sight
    end
    function sight.set(kind, size)
        sight.settings()[kind] = size
        api.markDirty()
    end

    ---------------------------------------------------------------- the size
    -- Shots start and end at the bones of a model, so a smaller one would hit sooner. It is only small from the last
    -- step of a frame to the first of the next one.
    local function resize(node, share)
        node.base = node.tr.localScale
        node.tr.localScale = Vector3.New(node.base.x * share, node.base.y * share, node.base.z * share)
        node.put = node.tr.localScale.x
    end
    local function natural(node)
        if not node or not node.base then return end
        -- another value than ours: the game is growing it for an ultimate, and that is already the full size
        if not IsNull(node.tr) and node.tr.localScale.x == node.put then node.tr.localScale = node.base end
        node.base = nil
    end
    local function shrink(render, one)
        natural(one.body) natural(one.bar)
        local share = sight.settings()[one.kind] / 100
        local tr = share < 1 and render:GetRenderTra()
        if IsNull(tr or nil) then return end
        if not one.body or one.body.tr ~= tr then one.body, one.bar = { tr = tr }, nil end
        resize(one.body, share)
        -- its life and energy stay as large as those of the heroes
        if not one.bar then
            local bar = render._zoneGOMgr and render._zoneGOMgr:GetBattleHpUI(render._uid)
            if not IsNull(bar) and bar:IsChildOf(tr) then one.bar = { tr = bar } end
        end
        if one.bar and not IsNull(one.bar.tr) then resize(one.bar, 1 / share) end
    end

    ---------------------------------------------------------------- the opacity
    -- on copies of the materials, which both teams and every other fight share
    local function solid(one)
        one.alpha, one.goal, one.calm = 1, 1, 0
        local copies = one.copies
        one.copies = nil
        for _, c in ipairs(copies or {}) do
            if not IsNull(c.skin) then c.skin.sharedMaterials = c.shared end
            for i = 0, c.mats.Length - 1 do GameObject.Destroy(c.mats[i]) end
        end
    end
    local function copy(render, one)
        one.copies, one.shown = {}, nil
        local skins = render:GetRenderTra():GetComponentsInChildren(typeof(UnityEngine.SkinnedMeshRenderer), true)
        for i = 0, skins.Length - 1 do
            local shared, known = skins[i].sharedMaterials, true
            for k = 0, shared.Length - 1 do known = known and not IsNull(shared[k]) and CLEAR[shared[k].shader.name] end
            if known and shared.Length > 0 then
                local c = { skin = skins[i], shared = shared, mats = skins[i].materials, tone = {} }
                one.copies[#one.copies + 1] = c
                for k = 0, c.mats.Length - 1 do
                    c.tone[k] = c.mats[k]:GetColor("_Color")
                    c.mats[k]:SetFloat("_DstBlend", 10)
                    c.mats[k].renderQueue = BEHIND
                end
            end
        end
        if #one.copies == 0 then
            one.stiff = true
            log("arena sight: " .. tostring(render._info._resName) .. " cannot be made see-through")
        end
    end
    local function fade(render, one, seconds)
        if render._bHighLayer then return solid(one) end          -- its own ultimate is on show
        local step = FADE * seconds
        one.alpha = one.goal < one.alpha and math.max(one.goal, one.alpha - step) or math.min(one.goal, one.alpha + step)
        if one.alpha >= 1 then
            if one.copies then solid(one) end
            return
        end
        if one.stiff or IsNull(render:GetRenderTra()) then return end
        if not one.copies then copy(render, one) end
        if one.shown == one.alpha then return end
        one.shown = one.alpha
        for _, c in ipairs(one.copies) do
            for k = 0, c.mats.Length - 1 do
                local tone = c.tone[k]
                c.mats[k]:SetColor("_Color", Color.New(tone.r, tone.g, tone.b, tone.a * one.alpha))
            end
        end
    end

    ---------------------------------------------------------------- who stands in front of whom
    local function frame(map, unit, wide, high)
        local x, y = map.at(unit._basePos.x, unit._basePos.z)
        return { x - wide * map.unit, y - high * map.tall, x + wide * map.unit, y }
    end
    local function share(hero, big)          -- of the hero that lies under the model; lower in the picture is nearer
        if big[4] <= hero[4] + 1 then return 0 end
        local wide = math.min(hero[3], big[3]) - math.max(hero[1], big[1])
        local high = math.min(hero[4], big[4]) - math.max(hero[2], big[2])
        if wide <= 0 or high <= 0 then return 0 end
        return wide * high / ((hero[3] - hero[1]) * (hero[4] - hero[2]))
    end
    local function meet(unit)
        local kind, render = unit and KIND[unit:GetUnitType()], unit and unit._unitRender
        if kind and render and not sight.big[render] then
            sight.big[render] = { kind = kind, unit = unit, alpha = 1, goal = 1, calm = 0, under = {} }
        end
    end
    local function look(run, map, seconds)
        local heroes, sizes = {}, sight.settings()
        -- the Mecha that leads a team and the Behemoth that was called stand beside the list of those who fight
        for _, team in ipairs({ run.zone._attackerTeam or false, run.zone._curTargetTeam or false }) do
            if team then meet(team._teamLeader) meet(team:GetBehemoth()) end
        end
        pace.eachUnit(run.zone, function(unit)
            meet(unit)
            -- a rival that cannot be found is not given away
            if unit:GetUnitType() == HERO and (unit:GetCamp() == MINE or brain.canBeHit(unit)) then
                heroes[unit] = frame(map, unit, BODY, TALL)
            end
        end)
        sight.covered = {}
        for _, one in pairs(sight.big) do
            local under, count, chosen = {}, 0, false
            if not one.unit:IsDead() then
                local size = sizes[one.kind] / 100
                local box = frame(map, one.unit, WIDE[one.kind] * size, HIGH[one.kind] * size)
                one.box = box
                for unit, hero in pairs(heroes) do
                    if share(hero, box) >= (one.under[unit] and SEEN or HIDDEN) then
                        under[unit], sight.covered[unit], count = true, true, count + 1
                        chosen = chosen or unit == hands.chosen
                    end
                end
            else one.box = nil end
            one.under = under
            local goal = chosen and CHOSEN or count > 1 and MORE or count == 1 and ONE or 1
            one.calm = goal > one.goal and one.calm + seconds or 0
            if goal < one.goal or one.calm >= STAY then one.goal, one.calm = goal, 0 end
        end
        return heroes
    end
    -- nothing of the game outlines a hero (none of its models has the part for it), so the covered ones get the game's frame
    local function mark()
        for unit in pairs(sight.covered) do
            if unit ~= hands.chosen then
                local wide = unit:GetParam("radius") * 2.4
                field.tile(unit._basePos.x, unit._basePos.z, wide, wide, unit:GetCamp() == MINE and field.BLUE or field.RED, 0.6)
            end
        end
    end

    ---------------------------------------------------------------- the camera
    local lens
    local function focus(zoom)
        sight.zoom = zoom
        for _, one in ipairs(lens or {}) do
            local now = one.camera.orthographicSize
            if now ~= one.put then one.base = now end          -- the game has set another one
            one.camera.orthographicSize = one.base * zoom
            one.put = one.camera.orthographicSize
        end
    end
    local function step(run, map, seconds, heroes)
        if not lens then
            lens = {}
            local mgr = run.zone._cameraMgr
            local all = mgr._orthographic and mgr._battleCameras or { Length = 0 }
            for i = 0, all.Length - 1 do lens[#lens + 1] = { camera = all[i] } end
        end
        if #lens == 0 or run.hold and run.hold() or field.touching() then return end          -- not while somebody aims
        local mx, my = (map.left + map.right) / 2, (map.top + map.bottom) / 2
        local side, up, down = (map.right - map.left) * 0.46, (map.bottom - map.top) * 0.38, run.window.com_BtnUnits.y + 60 - my
        local need = 1
        local function hold(box)
            need = math.max(need, (box[3] - mx) / side * sight.zoom, (mx - box[1]) / side * sight.zoom,
                (my - box[2]) / up * sight.zoom, (box[4] - my) / down * sight.zoom)
        end
        for _, box in pairs(heroes) do hold(box) end
        for _, one in pairs(sight.big) do if one.box and one.kind == "behemoth" then hold(one.box) end end      -- a Mecha stands at the edge
        need = math.min(need, FAR)
        lens.goal, lens.calm = lens.goal or 1, need < (lens.goal or 1) - 0.02 and (lens.calm or 0) + seconds or 0
        if need > lens.goal or lens.calm >= REST then lens.goal, lens.calm = need, 0 end
        if lens.goal == sight.zoom then return end
        focus(lens.goal > sight.zoom and math.min(lens.goal, sight.zoom + OUT * seconds) or math.max(lens.goal, sight.zoom - BACK * seconds))
    end

    ---------------------------------------------------------------- with the fight
    -- each part can fail on its own: it is put back and stays away until the next fight
    local undo = {
        size = function() for _, one in pairs(sight.big) do natural(one.body) natural(one.bar) end end,
        fade = function() for _, one in pairs(sight.big) do solid(one) end end,
        camera = function() if lens and sight.zoom ~= 1 then focus(1) end lens = nil end,
        look = function() sight.covered = {} end,
    }
    local function part(name, fn, ...)
        if sight.faults[name] then return end
        local good, out = pcall(fn, ...)
        if good then return out end
        sight.faults[name] = true
        log("arena sight " .. name .. " failed: " .. tostring(out))
        pcall(undo[name])
    end
    local active
    pace.onStart[#pace.onStart + 1] = function()
        sight.faults, active = {}, sight.settings().on ~= false          -- "on" has no button: it compares fights with and without
        field.over = active and function(run, seconds)
            if not active then return end
            local heroes = part("look", look, run, field.map, seconds)
            if not heroes then return end
            for render, one in pairs(sight.big) do part("fade", fade, render, one, seconds) end
            part("look", mark)
            part("camera", step, run, field.map, seconds, heroes)
        end or nil
    end
    pace.onFrame[#pace.onFrame + 1] = function()
        if active then part("size", undo.size) end
    end
    pace.onLate[#pace.onLate + 1] = function()
        if not active then return end
        for render, one in pairs(sight.big) do part("size", shrink, render, one) end
    end
    pace.onClear[#pace.onClear + 1] = function()
        active, field.over = false, nil
        for _, back in pairs(undo) do pcall(back) end
        sight.big, sight.zoom = {}, 1
    end
    -- the game keeps the models for the next fight
    local destroy = CUnitRender.Destroy
    function CUnitRender:Destroy(...)
        local one = sight.big[self]
        if one then
            sight.big[self] = nil
            pcall(solid, one) pcall(natural, one.body) pcall(natural, one.bar)
        end
        return destroy(self, ...)
    end

    ---------------------------------------------------------------- the game's settings window
    -- Two more rows of its own list, like the one for the quality, and one more of its buttons. The window has room for four
    -- rows and the game fills three: the gear of the Arena opens it with these two alone, everything else without them.
    local bind, show = setting.BindEvent, setting.OnShown
    local function rows(window)
        window.sight = {}
        for _, kind in ipairs({ "behemoth", "mecha" }) do
            local row = window.ComCheckList:AddItemFromPool("ui://角色/ComQuality")
            window.sight[kind] = row
            row:GetChild("txtTitle").text = "Ukuran " .. NAME[kind]
            for i, size in ipairs(SIZES) do
                local check = row:GetChild("check" .. i)
                check.title = size .. "%"
                check.onClick:Set(function()
                    if sight.settings()[kind] == size then return end
                    sight.set(kind, size)
                    sight.show(window)
                    GlobalFunc.ShowTipWin(NAME[kind] .. " di Arena taktis: " .. size .. "%", false)
                end, window)
            end
        end
        local reset = window.ComBtnList:AddItemFromPool()
        window.sight.reset = reset
        reset.title = "Reset ukuran Arena"
        reset:GetController("Ctrl_Color"):SetSelectedIndex(3)
        reset.onClick:Set(function()
            for kind, size in pairs(DEFAULT) do sight.set(kind, size) end
            sight.show(window)
            GlobalFunc.ShowTipWin("Arena taktis: Behemoth 75%, Mecha 85%", false)
        end, window)
    end
    function sight.show(window)
        local list, arena = window.ComCheckList, type(window.data) == "table" and window.data.arena == true
        list.foldInvisibleItems, window.ComBtnList.foldInvisibleItems = true, true
        for i = 0, list.numItems - 1 do list:GetChildAt(i).visible = not arena end
        window.sight.reset.visible = arena
        for kind in pairs(DEFAULT) do
            window.sight[kind].visible = arena
            for i, size in ipairs(SIZES) do
                window.sight[kind]:GetChild("check" .. i):GetController("Ctrl_Select"):SetSelectedIndex(sight.settings()[kind] == size and 1 or 0)
            end
        end
    end
    local function safe(fn, window)
        local good, err = pcall(fn, window)          -- the window works without them
        if not good then log("arena sight settings failed: " .. tostring(err)) end
    end
    function setting:BindEvent(...)
        bind(self, ...)
        safe(rows, self)
    end
    function setting:OnShown(...)
        safe(sight.show, self)
        return show(self, ...)
    end
end
