-- Before an ordinary Arena fight: 30 seconds to put the heroes where they should start. Both teams stand on the floor as
-- they will fight; nothing thinks, moves, loads or strikes until "Siap" or the end of the time. The places are where the
-- heroes really start, so ranges and first targets follow from them.
return function(Server, log)
    local DefineEnum = require("Battle.DefineEnum")
    local api = Server.Api
    local pace, brain, field = api.pace, api.brain, api.field
    local MINE, HERO, READY = DefineEnum.ECamp.EAttacker, DefineEnum.EUnitType.Hero, DefineEnum.EZoneState.EMoveToNode
    local SECONDS = 30
    local ROWS, COLS, WIDE, DEEP = 3, 5, 1.55, 1.8       -- the places of a side and how far they are from each other;
                                                         -- columns wider than 1.55 upset the watch's leech (test/watch.lua)
    local FRONT = 3.1                                    -- from the middle of the arena to the front row; further out and
                                                         -- an awakening bonus fires twice (test/awaken_paths.lua)

    -- side: camp -> { unit -> place, 1 to 15: the back row first }. chosen: the hero whose plans are shown
    local prepare = { SECONDS = SECONDS, on = false, left = 0, side = {}, chosen = nil }
    api.prepare = prepare
    local run, window, middle, ready, carried, told

    ---------------------------------------------------------------- places
    local function sideOf(unit) return prepare.side[unit:GetCamp()] end
    function prepare.spot(camp, place)
        local row, col = math.floor((place - 1) / COLS) + 1, (place - 1) % COLS + 1
        local deep = col == 3 and 1.2 or DEEP            -- a team's vehicle stands behind its middle column
        local away = FRONT + (ROWS - row) * deep
        return middle.x + (camp == MINE and -away or away), middle.z + (col - (COLS + 1) / 2) * WIDE, deep
    end
    function prepare.who(camp, place)
        for unit, at in pairs(prepare.side[camp]) do if at == place then return unit end end
    end
    -- the place under a point of the floor, nil outside of the player's half
    local function placeAt(gx, gz)
        local best, least
        for place = 1, ROWS * COLS do
            local x, z = prepare.spot(MINE, place)
            local dx, dz = math.abs(gx - x) / (DEEP / 2), math.abs(gz - z) / (WIDE / 2)
            if dx <= 1.15 and dz <= 1.15 and (not least or dx + dz < least) then best, least = place, dx + dz end
        end
        return best
    end
    local function put(unit, x, z)
        local at = unit._basePos
        local twin = not unit:SymbioticTag() and unit:TryGetSymbioticUnit()
        if twin then put(twin, twin._basePos.x + x - at.x, twin._basePos.z + z - at.z) end
        local pos = Vector3.New(x, at.y, z)
        unit:SetPos(pos)
        unit:SetAgetPos(pos)
        unit:UpdateBasePos()
        local team = unit:GetCamp() == MINE and run.zone._attackerTeam or run.zone._curTargetTeam
        local leader = team._teamLeader:GetCurPos()
        unit:SetFormationPos(Vector3.New(x - leader.x, 0, z - leader.z))
    end
    local function settle(unit)
        put(unit, prepare.spot(unit:GetCamp(), sideOf(unit)[unit]))
    end
    -- true, or false when it may not be there
    function prepare.move(unit, place)
        if not prepare.on or not unit or unit:GetCamp() ~= MINE or not sideOf(unit)[unit] then return false end
        if type(place) ~= "number" or place ~= math.floor(place) or place < 1 or place > ROWS * COLS then return false end
        local side = sideOf(unit)
        local other, was = prepare.who(MINE, place), side[unit]
        side[unit] = place
        if other and other ~= unit then
            side[other] = was
            settle(other)
        end
        settle(unit)
        return true
    end

    ---------------------------------------------------------------- where everybody stands at first
    local function key(unit) return tostring(unit:GetCfgID()) end
    -- the round of a series that was cut off after its start keeps its places; otherwise the player's last ones
    local function snapshot()
        local series = api.series and api.series.state()
        local fight = series and series.fight
        return fight and fight[1]
    end
    local WANTS = { tank = 3, fighter = 3, assassin = 2, mage = 2, marksman = 1, support = 1 }
    local function line(camp, units, known)
        local side, taken = {}, {}
        prepare.side[camp] = side
        for _, unit in ipairs(units) do
            local place = known and tonumber(known[key(unit)])
            if place and place >= 1 and place <= ROWS * COLS and place == math.floor(place) and not taken[place] then
                side[unit], taken[place] = place, true
            end
        end
        for _, unit in ipairs(units) do
            if not side[unit] then
                -- the player's formation screen has a front and a back; the opponent stands by role
                local row = WANTS[brain.mind[unit].role] or 2
                if camp == MINE then row = unit:GetBPFlag() <= 2 and 3 or 1 end
                local best, least
                for place = 1, ROWS * COLS do
                    if not taken[place] then
                        local _, z = prepare.spot(camp, place)
                        local cost = 3 * math.abs(math.floor((place - 1) / COLS) + 1 - row) + math.abs(z - unit._basePos.z)
                        if not least or cost < least then best, least = place, cost end
                    end
                end
                side[unit], taken[best] = best, true
            end
        end
        for _, unit in ipairs(units) do settle(unit) end
    end

    ---------------------------------------------------------------- start and end
    local function clockText(text) window.titleTime:GetChild("timeTxt").text = text end
    local function begin()
        local mine, theirs, all = {}, {}, {}
        field.each(function(unit)
            if unit:GetUnitType() == HERO then
                all[#all + 1] = unit
                if not unit:SymbioticTag() then
                    local list = unit:GetCamp() == MINE and mine or theirs
                    list[#list + 1] = unit
                end
            end
        end)
        local function order(a, b) return a:GetUid() < b:GetUid() end
        table.sort(mine, order) table.sort(theirs, order) table.sort(all, order)
        local a, b = run.zone._attackerTeam._teamLeader:GetCurPos(), run.zone._curTargetTeam._teamLeader:GetCurPos()
        middle = { x = (a.x + b.x) / 2, z = (a.z + b.z) / 2 }
        brain.scout(all)
        local kept = snapshot()
        local fixed = kept and type(kept.places) == "table" and kept.places
        local spots = pace.settings().places
        line(MINE, mine, fixed or type(spots) == "table" and spots)
        line(DefineEnum.ECamp.EDefender, theirs)
        prepare.on, prepare.left, prepare.chosen, carried, told = true, SECONDS, nil, nil, nil
        if fixed then return prepare.finish() end
        -- the clocks of the window belong to the fight
        if window._battleTimeSeq then DoTweenUtils.KillSequence(window._battleTimeSeq) end
        window._battleTimeSeq = false
        fgui.remove_timer(window.com_BtnBehemoth.SetCallTime, window.com_BtnBehemoth)
        ready = UIPackage.CreateObject("公共ICON", "BtnCommon")
        ready:SetScale(0.75, 0.75)                     -- 400 x 140 at full size, around its middle
        ready:SetXY(462, window.btnSpeed.y - 2)
        ready.title = "Siap"
        ready.onClick:Set(function() prepare.finish() end, prepare)
        window:AddChild(ready)
        window:BattleShowTips("Susun posisi hero")
        field.hand = prepare.hand
    end
    -- once, however it comes about
    function prepare.finish()
        if not prepare.on then return end
        prepare.on = false
        field.forget()
        if ready then window:RemoveChild(ready, true) ready = nil end
        local places = {}
        for unit, place in pairs(prepare.side[MINE]) do
            settle(unit)
            places[key(unit)] = place
        end
        local s, kept = pace.settings(), snapshot()
        s.places = type(s.places) == "table" and s.places or {}
        for id, place in pairs(places) do s.places[id] = place end
        if kept then kept.places = places end
        api.markDirty()
        prepare.chosen, carried, run.hold = nil, nil, nil
        brain.scout({})
        if window._battleTimeSeq == false then
            window._battleTimeSeq = DoTweenUtils.GetSequence()
            window:InitTime()
        end
        if prepare.onFight then prepare.onFight() end
    end
    pace.onStart[#pace.onStart + 1] = function(started)
        run, window, ready, prepare.on = started, started.window, nil, false
        -- true while the fight has to wait: from the moment both teams stand there
        run.hold = function()
            if prepare.on then return true end
            local zone = started.zone
            if zone._bfZoneState ~= READY or not zone._curTargetTeam or not zone._attackerTeam then return false end
            local good, err = pcall(begin)
            if good then return prepare.on end
            log("arena preparation failed: " .. tostring(err))
            started.hold, prepare.on = nil, false
            if ready then window:RemoveChild(ready, true) ready = nil end
            return false
        end
    end
    -- Skip: the fight starts from where they stand. A window that closes takes the preparation with it
    pace.onClear[#pace.onClear + 1] = function(now)
        if not now.gone then return prepare.finish() end
        prepare.on, prepare.chosen, carried = false, nil, nil
        if ready then window:RemoveChild(ready, true) ready = nil end
    end
    pace.onFrame[#pace.onFrame + 1] = function(now, seconds)
        if not prepare.on then return end
        for _, team in ipairs({ now.zone._attackerTeam, now.zone._curTargetTeam }) do team:UpdateRender(0) end
        prepare.left = prepare.left - seconds
        if prepare.left <= 0 then return prepare.finish() end
        local text = TimeModel.GetTimeFormat7(math.ceil(prepare.left))
        if text ~= told then told = text clockText(text) end
    end

    ---------------------------------------------------------------- the player's hand
    local function byUid(uid)
        for unit in pairs(prepare.side[MINE]) do if unit:GetUid() == uid then return unit end end
    end
    local function everyone()
        local list = {}
        for _, side in pairs(prepare.side) do for unit in pairs(side) do list[#list + 1] = unit end end
        return list
    end
    prepare.hand = {}
    local hand = prepare.hand
    function hand.down(s)
        s.unit = s.card and byUid(s.uid) or not s.card and field.under(s.x, s.y, everyone()) or nil
    end
    function hand.drag(s, from)
        if from.unit and from.unit:GetCamp() == MINE then
            carried = { unit = from.unit, x = s.gx, z = s.gz, place = placeAt(s.gx, s.gz) }
            prepare.chosen = from.unit
            put(carried.unit, s.gx, s.gz)
        end
    end
    function hand.drop()
        local was = carried
        carried, prepare.chosen = nil, nil
        if was and not (was.place and prepare.move(was.unit, was.place)) then settle(was.unit) end
    end
    function hand.lost()
        if carried then settle(carried.unit) carried, prepare.chosen = nil, nil end
    end
    -- a hero, then a place; a portrait only chooses
    function hand.tap(s)
        local chosen = prepare.chosen
        local own = chosen and chosen:GetCamp() == MINE
        if s.card then
            prepare.chosen = s.unit ~= chosen and s.unit or nil
        elseif s.unit and (not own or s.unit == chosen or s.unit:GetCamp() ~= MINE) then
            prepare.chosen = s.unit ~= chosen and s.unit or nil
        elseif own then
            local place = s.unit and sideOf(s.unit)[s.unit] or placeAt(s.gx, s.gz)
            if place then prepare.move(chosen, place) end
            prepare.chosen = nil
        else prepare.chosen = nil end
    end
    function hand.draw()
        for camp in pairs(prepare.side) do
            for place = 1, ROWS * COLS do
                local x, z, deep = prepare.spot(camp, place)
                local over = carried and camp == MINE and carried.place == place
                field.tile(x, z, WIDE * 0.94, deep * 0.9, over and field.GOLD or camp == MINE and field.BLUE or field.RED, over and 1 or 0.6)
            end
        end
        local unit = prepare.chosen
        if not unit then return end
        local at = unit._basePos
        field.tile(at.x, at.z, WIDE, DEEP, field.GOLD, 1)
        local foe = brain.first(unit)
        if not foe then return end
        -- as far as it reaches from here: up to there it walks
        local reach = brain.reach(unit, foe)
        local dx, dz = foe._basePos.x - at.x, foe._basePos.z - at.z
        local far = math.sqrt(dx * dx + dz * dz)
        local part = math.min(1, reach / math.max(far, 0.01))
        field.circle(at.x, at.z, reach - foe:GetParam("radius"))
        field.arrow(at.x, at.z, foe._basePos.x, foe._basePos.z, field.GOLD, 1, 0.6)
        if part < 1 then field.tile(at.x + dx * (1 - part), at.z + dz * (1 - part), 0.8, 0.7, field.GOLD, 0.7) end
        for _, other in ipairs(everyone()) do
            if other:GetCamp() ~= unit:GetCamp() and other ~= foe and brain.first(other) == unit then
                field.arrow(other._basePos.x, other._basePos.z, at.x, at.z, field.RED, 0.9, 0.7)
            end
        end
    end
end
