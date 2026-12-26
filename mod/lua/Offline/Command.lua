-- Commands for a whole team in an ordinary Arena fight, paid with Command Points, and the computer that gives them for
-- the opponent. Both sides use the same function, prices and checks. A hero with an order or a stance of its own keeps it.
return function(Server, log)
    local pace, orders = Server.Api.pace, Server.Api.orders
    local MINE, THEIRS = orders.MINE, orders.THEIRS
    local START, MOST, EVERY = 3, 5, 20         -- points at the start, at most, and seconds of the fight for one more
    local KINDS = {
        focus = { cost = 1, seconds = 4 },      -- everybody on one target
        protect = { cost = 1, seconds = 4 },    -- everybody on whoever attacks this ally
        strike = { cost = 2, seconds = 4, gather = 2 },     -- a focus that keeps the ultimates back until all are ready, 2 s at most
    }
    local command = { KINDS = KINDS, team = {} }
    Server.Api.command = command
    local function clock() return orders.clock end
    local function each(camp, fn)
        pace.eachUnit(pace.run.zone, function(unit) if unit:GetCamp() == camp then fn(unit) end end)
    end
    local function other(camp) return camp == MINE and THEIRS or MINE end

    function command.active(camp)
        local team = command.team[camp]
        return team and team.now
    end
    -- true, or false and the reason; only an accepted command is paid for
    function command.give(camp, kind, target)
        local team, rule = command.team[camp], KINDS[kind]
        if not pace.run or not team or not rule then return false, "Perintah tidak dikenal" end
        local side = kind == "protect" and camp or other(camp)
        if not target or target:IsDead() then return false, "Target sudah tumbang" end
        if target:GetCamp() ~= side then return false, kind == "protect" and "Pilih teman satu tim" or "Pilih lawan" end
        if kind ~= "protect" and not orders.canBeHit(target) then return false, "Target tidak bisa dipilih" end
        if team.now and team.now.kind == kind and team.now.target == target then return false, "Perintah ini masih aktif" end
        local hands = 0
        each(camp, function(unit) if unit ~= target and orders.able(unit) then hands = hands + 1 end end)
        if hands == 0 then return false, "Tidak ada hero yang bisa menjalankan" end
        if team.points < rule.cost then return false, "CP tidak cukup" end
        team.points = team.points - rule.cost
        command.stop(camp)
        team.now = { kind = kind, target = target, from = clock(), ends = clock() + rule.seconds }
        return true
    end
    function command.stop(camp)
        local team = command.team[camp]
        if not team or not team.now then return end
        team.now = nil
        each(camp, function(unit) if not orders.guard[unit] then orders.aim[unit] = nil end end)
    end
    -- a strike gathers: ultimates wait until every hero that can act has one, but not for long
    function orders.closed(unit)
        local now = command.active(unit:GetCamp())
        if not now or now.kind ~= "strike" or now.open then return false end
        if clock() - now.from >= KINDS.strike.gather then now.open = true return false end
        local all = true
        each(unit:GetCamp(), function(mate) if orders.able(mate) and not orders.ready(mate) then all = false end end)
        now.open = all
        return not all
    end
    local function carryOut(camp)
        local now = command.active(camp)
        if not now then return end
        if clock() >= now.ends or now.target:IsDead() then return command.stop(camp) end
        each(camp, function(unit)
            if orders.guard[unit] then return end
            if now.kind == "protect" then orders.protect(unit, now.target) else orders.aim[unit] = now.target end
        end)
    end

    ---------------------------------------------------------------- the opponent
    -- It sees what the screen shows (health, energy, who attacks whom), never an order that is still being planned.
    -- react: seconds of the fight between deciding and acting. miss: how often it picks somebody at random
    command.LEVELS = { easy = { react = 1.8, miss = 0.35 }, normal = { react = 1.1, miss = 0.15 }, hard = { react = 0.6, miss = 0.05 } }
    command.MINDS = { "aggressive", "protective", "patient" }
    local function level() return command.LEVELS[pace.settings().rival] end
    local function part(unit) return unit:GetParam("hp") / math.max(unit:GetParam("maxHp"), 1) end
    local function weakest(camp, fits)
        local found
        each(camp, function(unit)
            if (not fits or fits(unit)) and (not found or part(unit) < part(found)) then found = unit end
        end)
        return found
    end
    local function anybody(camp)
        local list = {}
        each(camp, function(unit) if orders.canBeHit(unit) then list[#list + 1] = unit end end)
        return #list > 0 and list[math.random(#list)] or nil
    end
    -- the heroes of a team decide its character, so an opponent stays recognisable
    local function character(camp)
        local sum = 0
        each(camp, function(unit) sum = sum + (tonumber(unit:GetCfgID()) or 0) end)
        return command.MINDS[sum % #command.MINDS + 1]
    end
    local function decide(camp, brain)
        local points = command.team[camp].points
        local foe = weakest(other(camp), orders.canBeHit)
        if not foe or command.active(camp) then return end
        if brain.mind == "aggressive" then
            if points >= 1 then return { kind = "focus", target = foe } end
            if part(foe) < 0.25 then
                local free
                each(camp, function(unit) if not free and not orders.one[unit] and unit:GetCurTarget() ~= foe then free = unit end end)
                if free then return { unit = free, kind = "attack", target = foe } end
            end
        elseif brain.mind == "protective" then
            local ward = weakest(camp, function(unit) return part(unit) < 0.6 and orders.attackerOf(unit) ~= nil end)
            if ward and points >= 1 then return { kind = "protect", target = ward } end
            if points >= MOST then return { kind = "focus", target = foe } end
        else
            local charged = 0
            each(camp, function(unit) if unit:GetParam("curMp") >= unit:GetParam("maxMp") * 0.8 then charged = charged + 1 end end)
            if points >= 2 and charged >= 2 or points >= MOST then return { kind = "strike", target = foe } end
        end
    end
    local function settle(camp, brain)
        -- stances are free, as they are for the player
        if brain.mind == "protective" then
            local tank, ward
            each(camp, function(unit)
                if not tank or unit:GetParam("maxHp") > tank:GetParam("maxHp") then tank = unit end
                if not ward or unit:GetParam("maxHp") < ward:GetParam("maxHp") then ward = unit end
            end)
            if tank then orders.give(tank, { kind = "guard", target = ward }) end
        elseif brain.mind == "patient" then
            each(camp, function(unit) orders.hold(unit, "shield") end)
        end
    end
    local function think(camp)
        local team, how = command.team[camp], level()
        if not how then return end
        local brain = team.brain
        if not brain then
            brain = { mind = character(camp) }
            team.brain = brain
            settle(camp, brain)
        end
        local plan = brain.plan
        if plan then
            if clock() < brain.at then return end
            brain.plan = nil
            if plan.unit then orders.give(plan.unit, plan) else command.give(camp, plan.kind, plan.target) end
            return
        end
        plan = decide(camp, brain)
        if not plan then return end
        if plan.kind ~= "protect" and math.random() < how.miss then plan.target = anybody(other(camp)) or plan.target end
        brain.plan, brain.at = plan, clock() + how.react
    end

    local steps = 0
    pace.onStart[#pace.onStart + 1] = function()
        steps = 0
        for _, camp in ipairs({ MINE, THEIRS }) do command.team[camp] = { points = START, since = 0 } end
    end
    -- Skip and the end of a fight take back what the player set; the opponent of a fight that plays on starts afresh
    pace.onClear[#pace.onClear + 1] = function()
        for _, team in pairs(command.team) do team.now, team.brain = nil, nil end
    end
    pace.onStep[#pace.onStep + 1] = function(run)
        if Battlefield:Instance():IsPause() or not run.zone._battleMgr then return end
        for _, camp in ipairs({ MINE, THEIRS }) do
            local team = command.team[camp]
            if team.points >= MOST then team.since = 0
            else
                team.since = team.since + pace.STEP
                if team.since >= EVERY - 1e-6 then team.points, team.since = team.points + 1, 0 end
            end
            if steps % 5 == 0 then carryOut(camp) end
        end
        if steps % 15 == 0 then think(THEIRS) end
        steps = steps + 1
    end
end
