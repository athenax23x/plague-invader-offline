-- The opponent's side of a tactical Arena fight: somebody with a plan who watches and gives orders, by the same way and
-- under the same rules as the player (Brain.lua): one hero at a time, no cost, only to heroes that can take one. A decision
-- is carried out a moment after it was made, now and then it is a bad one, and a plan that does not work is given up for
-- another. It sees what stands on the floor, whom heroes go for and how much life they have, never the player's orders.
return function(Server, log)
    local DefineEnum = require("Battle.DefineEnum")
    local api = Server.Api
    local pace, brain = api.pace, api.brain
    local HERO = DefineEnum.EUnitType.Hero
    local FOCUS, DIVE, GUARD, KITE = 1, 2, 3, 4          -- the plans of Rivals.lua, in its order
    local LOOK = 0.5                -- seconds between two looks at the floor
    local HOLD = 3                  -- how long an order lasts, and how long the hero is left alone after it
    local REVIEW = 5                -- seconds after which a plan is judged
    local WORTH = 1                 -- what an order has to be worth
    local max, min, sqrt = math.max, math.min, math.sqrt

    local commander = {}
    api.commander = commander
    local now, last                 -- the fight going on; what the one before showed

    local function life(unit) return max(unit:GetParam("hp"), 0) / max(unit:GetParam("maxHp"), 1) end
    local function away(a, b)
        local x, z = a._basePos.x - b._basePos.x, a._basePos.z - b._basePos.z
        return sqrt(x * x + z * z)
    end
    -- both teams as they stand
    local function look()
        local mine, foes = {}, {}
        pace.eachUnit(pace.run.zone, function(unit)
            local mind = unit:GetUnitType() == HERO and not unit:GetIsMaster() and brain.mind[unit]
            if mind then table.insert(mind.camp == brain.MINE and foes or mine, unit) end
        end)
        local function order(a, b) return a:GetUid() < b:GetUid() end
        table.sort(mine, order) table.sort(foes, order)
        return mine, foes
    end
    local function back(unit) return brain.BACK[brain.mind[unit].role] end
    -- the life of a side, by those who began: twins and summoned ones come and go and say nothing about how it is doing
    local function whole(list)
        local sum = 0
        for _, unit in ipairs(list) do if now.began[unit] then sum = sum + life(unit) end end
        return sum
    end

    ---------------------------------------------------------------- what could be done now
    local function ideas(mine, foes)
        local out = {}
        local function add(plan, worth, unit, order)
            if now.given[unit] and brain.clock - now.given[unit] < HOLD then return end
            if order.target and unit:GetCurTarget() == order.target then return end          -- does it already
            out[#out + 1] = { plan = plan, worth = worth * (plan == now.plan and 1.5 or 1), unit = unit, order = order }
        end
        for _, unit in ipairs(mine) do
            local mind = brain.mind[unit]
            if mind.role ~= "twin" then
                if back(unit) then
                    -- gets a hurt one of the back row out of the way
                    for _, foe in ipairs(foes) do
                        local far = away(unit, foe)
                        if brain.mind[foe].melee and foe:GetCurTarget() == unit and far < 2 and life(unit) < 0.5 then
                            local part = 2.6 / max(far, 0.1)
                            local f = brain.floor
                            local x = unit._basePos.x + (unit._basePos.x - foe._basePos.x) * part
                            local z = unit._basePos.z + (unit._basePos.z - foe._basePos.z) * part
                            add(KITE, 0.8 + (0.5 - life(unit)), unit, { kind = "move", x = max(f[1], min(f[2], x)), z = max(f[3], min(f[4], z)) })
                        end
                    end
                elseif mind.role ~= "tank" then
                    for _, foe in ipairs(foes) do
                        if back(foe) then
                            local guards = 0
                            for _, other in ipairs(foes) do if other ~= foe and brain.mind[other].melee and away(other, foe) < 2.2 then guards = guards + 1 end end
                            add(DIVE, 0.7 + 0.8 * (1 - life(foe)) - 0.1 * away(unit, foe) - 0.4 * guards, unit, { kind = "attack", target = foe })
                        end
                    end
                end
                -- goes for whoever is at the back row
                for _, foe in ipairs(foes) do
                    local victim = foe:GetCurTarget()
                    if mind.melee and brain.mind[foe].melee and victim and victim ~= unit and brain.mind[victim] and victim:GetCamp() == unit:GetCamp()
                        and back(victim) and away(victim, foe) < 2.4 then
                        add(GUARD, 0.8 + 0.6 * (1 - life(victim)) - 0.1 * away(unit, foe), unit, { kind = "attack", target = foe })
                    end
                    -- finishes one that is hurt, if it can be reached from here
                    local walk = max(0, away(unit, foe) - brain.reach(unit, foe))
                    if walk < 1.5 and life(foe) < 0.6 then
                        add(FOCUS, 0.55 + 0.9 * (1 - life(foe)) - 0.2 * walk, unit, { kind = "attack", target = foe })
                    end
                end
            end
        end
        table.sort(out, function(a, b)
            if a.worth ~= b.worth then return a.worth > b.worth end
            if a.unit ~= b.unit then return a.unit:GetUid() < b.unit:GetUid() end
            return a.plan < b.plan
        end)
        return out
    end

    ---------------------------------------------------------------- is it working
    local function review(mine, foes)
        local own, theirs = whole(mine), whole(foes)
        local lost, dealt = now.own - own, now.theirs - theirs
        now.own, now.theirs, now.review = own, theirs, brain.clock + REVIEW
        if dealt - lost > -0.2 then now.bad = 0 return end
        now.bad = now.bad + 1
        if now.bad < now.patience then return end
        -- this one failed: another, by what was seen in this fight
        now.failed[now.plan] = (now.failed[now.plan] or 0) + 1
        if now.looks > 0 and now.dives / now.looks > 0.35 then now.failed[GUARD] = (now.failed[GUARD] or 0) - 0.4 end
        now.plan, now.bad, now.changes = api.rivals.plan(now.id, now.roll, now.failed), 0, now.changes + 1
    end

    local function step()
        local clock = brain.clock
        if clock >= now.look then
            now.look = clock + LOOK
            local mine, foes = look()
            if #mine == 0 or #foes == 0 then return end
            if not now.own then
                for _, list in ipairs({ mine, foes }) do for _, unit in ipairs(list) do now.began[unit] = true end end
                now.own, now.theirs, now.review = whole(mine), whole(foes), clock + REVIEW
            end
            for _, foe in ipairs(foes) do
                local target = foe:GetCurTarget()
                if brain.mind[foe].melee and target and brain.mind[target] then
                    now.looks, now.dives = now.looks + 1, now.dives + (back(target) and 1 or 0)
                end
            end
            if clock >= now.review then review(mine, foes) end
            for unit, since in pairs(now.given) do
                if clock - since > HOLD and brain.mind[unit] and brain.mind[unit].order and not unit:IsDead() then brain.release(unit) end
            end
            if not now.next and clock >= now.free then
                local list = ideas(mine, foes)
                local pick = list[1]
                if #list > 1 and now.roll() < now.temper.slip then pick = list[now.roll(#list)] pick.worth = WORTH end          -- a mistake
                if pick and pick.worth >= WORTH then
                    now.next, now.at = pick, clock + now.temper.react * (0.8 + 0.4 * now.roll())
                end
            end
        end
        if now.next and clock >= now.at then
            local idea = now.next
            now.next, now.free = nil, clock + now.temper.react
            if brain.give(idea.unit, idea.order) then          -- it may not be possible any more
                now.given[idea.unit] = clock
                now.orders = now.orders + 1
            end
        end
    end

    -- for Rivals.lua, once a fight: the plan at its end, and how much of the time the player's fighters were at the back row
    function commander.seen()
        local seen = last
        last = nil
        return seen
    end
    function commander.state() return now end
    commander.on = true          -- false for comparing the two

    pace.onStart[#pace.onStart + 1] = function()
        now, last = nil, nil
        local id, shy = api.ladder.opponent()
        if not id or not commander.on then return end
        local roll = api.dice(id * 13 + (api.fightId(BattleType.ENArena) or 0))
        roll()
        now = { id = id, temper = api.rivals.nature(id).temper, roll = roll, plan = api.rivals.plan(id, roll, shy), failed = api.copy(shy or {}),
            given = {}, began = {}, look = 0, free = 0, looks = 0, dives = 0, bad = 0, changes = 0, orders = 0, patience = roll(2) }
        now.first = now.plan
    end
    pace.onStep[#pace.onStep + 1] = function()
        if not now or not brain.on() or Battlefield:Instance():IsPause() or brain.clock == 0 then return end
        local good, err = pcall(step)
        if good then last = now.looks > 0 and { plan = now.plan, dive = math.floor(now.dives / now.looks * 100) } or nil return end
        log("arena commander failed: " .. tostring(err))
        now = nil
    end
    pace.onClear[#pace.onClear + 1] = function(run)
        if run.gone then now = nil else last = nil end          -- Skip: the strengths decide, there is nothing to learn
    end
end
