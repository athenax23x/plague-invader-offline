-- How heroes think in an ordinary Arena fight, both sides alike: whom to fight, where to stand, how to get there. The game
-- knows one behaviour for everybody (nearest enemy, straight at it); here a role decides, places are reserved so that
-- heroes do not stand in each other, and an order of the player replaces the choice of one hero while the rest go on.
-- Range, speed, casting, damage and control effects stay those of the game.
return function(Server, log)
    local DefineEnum = require("Battle.DefineEnum")
    local SkillsEnum = require("Battle.Data.SkillsEnum")
    local IFsm = require("Battle.Logic.AI.IFsm")
    local MoveFsm = require("Battle.Logic.AI.MoveFsm")
    local FindTargetFsm = require("Battle.Logic.AI.FindTargetFsm")
    local pace = Server.Api.pace
    local Fsm, Task, Act = DefineEnum.EFsmType, DefineEnum.EFsmTaskStatus, SkillsEnum.EActState
    local MINE, HERO = DefineEnum.ECamp.EAttacker, DefineEnum.EUnitType.Hero
    local sqrt, abs, max, min, sin, cos, pi = math.sqrt, math.abs, math.max, math.min, math.sin, math.cos, math.pi

    local THINK = 6             -- steps between two thoughts of a hero, 0.2 s of the fight
    local GAP = 0.35            -- the open floor heroes like to keep between them
    local KITE_REST = 2.5       -- seconds before a shooter gives up its place again to get away
    local HEAL = 4.5            -- how near a healer stays to the hurt
    local STUCK = 0.7           -- seconds without getting nearer after which another place is looked for
    local SHUT = 0.35           -- the same, after which it squeezes past whoever is in the way
    local LEASH = 1.3           -- how far a hero that was sent somewhere goes from there to reach an enemy

    -- mind: unit -> what it wants. clock: seconds of the fight. floor: where heroes may stand
    local brain = { MINE = MINE, mind = {}, clock = 0, floor = nil }
    Server.Api.brain = brain
    local steps, all = 0, {}

    ---------------------------------------------------------------- who is who
    -- the game's five professions; an Armed hero beside a sturdier one fights as a bruiser, a long reach makes a shooter
    local ROLE = { [1] = "tank", [2] = "marksman", [3] = "assassin", [4] = "support", [5] = "mage" }
    local SECOND = { tank = "fighter", assassin = "fighter", support = "mage" }       -- the second specialization of a role
    local BACK = { marksman = true, mage = true, support = true }
    brain.BACK = BACK
    local function reachOf(unit)
        local mgr = unit:GetSkillMgr()
        local ready = mgr:GetReadySkill()
        return ready and ready._radius or mgr:GetNormalRadius()
    end
    -- the range the hero stands by; an ultimate that goes everywhere does not make a fighter stay away
    local function rangeOf(unit) return unit:GetSkillMgr():GetNormalRadius() end
    local function newMind(unit)
        local role = ROLE[unit._monsterInfo._profession] or "fighter"
        if unit:SymbioticTag() then role = "twin"
        elseif rangeOf(unit) > 5 and role == "assassin" then role = "marksman"
        elseif rangeOf(unit) < 2.5 and BACK[role] then role = "fighter" end
        local entity = unit._monsterInfo._heroAttrEntity
        local spec = entity and entity.raw and entity.raw.spec               -- Mastery.lua
        if spec == 2 then role = SECOND[role] or role end
        return { role = role, guard = spec == 1, r = unit:GetParam("radius"), camp = unit:GetCamp(), home = { unit._basePos.x, unit._basePos.z },
            due = 0, moved = -9, melee = rangeOf(unit) < 2.5 }
    end
    local function able(unit) return not unit:IsDead() and unit:IsAction(Act.IsBeFind) and unit:IsAction(Act.IsBeSelect) and not unit:CheckBattleIn() end
    brain.canBeHit = able
    local function foes(mind, unit)
        return unit:GetCamp() ~= mind.camp and able(unit)
    end
    local function away(ax, az, bx, bz) local x, z = ax - bx, az - bz return sqrt(x * x + z * z) end
    local function apart(a, b) return away(a._basePos.x, a._basePos.z, b._basePos.x, b._basePos.z) end
    -- between the middles of two heroes when the first can just hit the second
    local function hitting(unit, target, range) return (range or rangeOf(unit)) + unit:GetParam("radius") + target:GetParam("radius") end

    -- the sturdiest Armed hero of each side is its tank, the others are bruisers
    local function roles()
        local best = {}
        for _, unit in ipairs(all) do
            local mind = brain.mind[unit]
            if mind.role == "tank" then
                local sturdy = unit:GetParam("maxHp") * (1 + unit:GetParam("def") / 1e6) * (mind.guard and 100 or 1)
                local now = best[mind.camp]
                if now then
                    local worse = now.sturdy < sturdy and now.unit or unit
                    brain.mind[worse].role = "fighter"
                end
                if not now or now.sturdy < sturdy then best[mind.camp] = { unit = unit, sturdy = sturdy } end
            end
        end
    end

    ---------------------------------------------------------------- whom to fight
    -- what choosing an enemy costs, in steps of the way; the lowest is chosen
    local function price(unit, mind, foe, side)
        local at, to = unit._basePos, foe._basePos
        local other, role = brain.mind[foe], mind.role
        local far = away(at.x, at.z, to.x, to.z)
        local walk = max(0, far - hitting(unit, foe))
        local life = foe:GetParam("hp") / max(foe:GetParam("maxHp"), 1)
        local soft = other and BACK[other.role]
        local cost = walk + life
        if unit:GetCurTarget(true) == foe then cost = cost - 1.5 end      -- does not dither between two that are alike
        if mind.melee then cost = cost + 0.6 * max(0, side.on[foe] - (mind.target == foe and 1 or 0)) end
        local tag = next(unit._preferenceTAG) and unit._preferenceTAG[foe:GetBPFlag()]
        if tag and tag > 0 then cost = cost - 2 end
        if role == "tank" then
            -- whoever is after the back row, but not a run across the arena
            local victim = foe:GetCurTarget(true)
            local ward = victim and victim:GetCamp() == mind.camp and brain.mind[victim]
            if ward and BACK[ward.role] and other and other.melee then cost = cost - 2.5 end
            if side.backX then cost = cost + 0.5 * away(to.x, to.z, side.backX, side.backZ) end
            cost = cost + 0.8 * max(0, away(to.x, to.z, mind.home[1], mind.home[2]) - 7)
        elseif role == "assassin" then
            -- the back row is worth a way round, unless it is well guarded or nearly the whole arena away
            local guards = 0
            for _, mate in ipairs(all) do
                local m = brain.mind[mate]
                if mate ~= foe and m.camp ~= mind.camp and m.melee and not mate:IsDead() and apart(mate, foe) < 2.2 then guards = guards + 1 end
            end
            cost = cost - 0.55 * walk + 1.3 * guards - (soft and 3.5 or 0) - 1.5 * (1 - life)
        elseif role == "marksman" then
            if foe:GetCurTarget(true) == unit and far < 3 then cost = cost - 1.5 end
            cost = cost + 0.5 * walk - 0.5 * min(2, side.on[foe])
        elseif role == "mage" then
            local group = 0
            for _, mate in ipairs(all) do
                if mate ~= foe and brain.mind[mate].camp ~= mind.camp and not mate:IsDead() and apart(mate, foe) < 2.4 then group = group + 1 end
            end
            cost = cost + 0.3 * walk - 0.7 * group
        elseif role == "support" then
            cost = cost + 0.5 * walk - 0.5 * min(2, side.on[foe])
        end
        return cost
    end
    -- what a side looks like right now, once per thought round
    local function sideOf(camp)
        local side = { on = {}, frontX = nil, backX = nil, hurt = nil, n = 0 }
        local bx, bz, bn, fx, fn, hx, hz, hw = 0, 0, 0, 0, 0, 0, 0, 0
        for _, unit in ipairs(all) do side.on[unit] = 0 end
        for _, unit in ipairs(all) do
            local mind = brain.mind[unit]
            if mind.camp == camp and not unit:IsDead() then
                local p = unit._basePos
                side.n = side.n + 1
                if BACK[mind.role] then bx, bz, bn = bx + p.x, bz + p.z, bn + 1 else fx, fn = fx + p.x, fn + 1 end
                local w = 0.05 + 1 - unit:GetParam("hp") / max(unit:GetParam("maxHp"), 1)
                hx, hz, hw = hx + p.x * w, hz + p.z * w, hw + w
                local target = unit:GetCurTarget()
                if target and side.on[target] then side.on[target] = side.on[target] + 1 end
            end
        end
        if bn > 0 then side.backX, side.backZ = bx / bn, bz / bn end
        if fn > 0 then side.frontX = fx / fn end
        if hw > 0 then side.hurtX, side.hurtZ = hx / hw, hz / hw end
        return side
    end
    local function choose(unit, mind, side)
        local forced = unit:GetForceUnit()
        if forced and able(forced) then return forced end
        local order = mind.order
        -- hidden or out of reach for a while: the order waits and the hero fights somebody else
        if order and order.kind == "attack" and able(order.target) then return order.target end
        local best, least
        for _, foe in ipairs(all) do
            if foes(mind, foe) and not (order and order.kind == "move" and away(foe._basePos.x, foe._basePos.z, order.x, order.z) > hitting(unit, foe) + LEASH) then
                local cost = price(unit, mind, foe, side)
                if not least or cost < least then best, least = foe, cost end
            end
        end
        return best
    end

    ---------------------------------------------------------------- where to stand
    local function inside(x, z)
        local f = brain.floor
        return x >= f[1] and x <= f[2] and z >= f[3] and z <= f[4]
    end
    -- what standing at a place costs. want: the distance to the target from which the hero can just hit
    local function rent(unit, mind, target, side, x, z, want)
        local at, role = unit._basePos, mind.role
        local cost = (mind.melee and 0.5 or 0.7) * away(x, z, at.x, at.z)
        local dir = mind.camp == MINE and 1 or -1
        for _, other in ipairs(all) do
            if other ~= unit and not other:IsDead() then
                local m, p = brain.mind[other], other._basePos
                local mate = m.camp == mind.camp
                -- a friend on the way is where it is going, an enemy where it is
                local ox, oz = p.x, p.z
                if mate and m.x then ox, oz = m.x, m.z end
                local partner = mind.role == "twin" and mind.source == other or m.role == "twin" and m.source == unit
                local open = away(x, z, ox, oz) - (mind.r + m.r) * (partner and 0.6 or 1)
                if other == target then
                    if open < 0 then cost = cost - 8 * open end
                elseif open < 0 then cost = cost + 4 - 8 * open
                elseif open < GAP then cost = cost + 3 * (GAP - open) end
                -- one behind the other hides a hero and its life bar: the picture is flatter than the floor
                if mate and not partner and abs(z - oz) < 0.7 and abs(x - ox) < 1.5 then cost = cost + 0.6 * (1 - abs(z - oz) / 0.7) end
                if not mate and m.melee and other ~= target then
                    local near = away(x, z, p.x, p.z) - mind.r - m.r
                    if BACK[role] then cost = cost + 1.6 * max(0, 2 - near) elseif role == "assassin" then cost = cost + 0.6 * max(0, 1.2 - near) end
                elseif not mate and m.melee and BACK[role] then cost = cost + 1.2 * max(0, 1.6 - (away(x, z, p.x, p.z) - mind.r - m.r)) end
            end
        end
        if BACK[role] then
            if side.frontX then cost = cost + 1.5 * max(0, (x - side.frontX) * dir + 1) end      -- behind the front
            cost = cost + 0.25 * abs(z - mind.home[2])
            if role == "support" and side.hurtX then cost = cost + 1.2 * max(0, away(x, z, side.hurtX, side.hurtZ) - HEAL) end
            if target and role ~= "support" then cost = cost + 0.4 * max(0, want * 0.55 - away(x, z, target._basePos.x, target._basePos.z)) end
        elseif role == "tank" and target and side.backX then
            cost = cost + 0.25 * away(x, z, side.backX, side.backZ)      -- between the enemy and the back row
        elseif role == "twin" and mind.source then
            local m = brain.mind[mind.source]
            local p = mind.source._basePos
            cost = cost + 2 * max(0, away(x, z, m and m.x or p.x, m and m.z or p.z) - 1.1)
        end
        return cost
    end
    -- the place a hero wants for hitting its target; the old one is kept until another is clearly better
    local function place(unit, mind, target, side)
        local at, to = unit._basePos, target._basePos
        local order, ready = mind.order, reachOf(unit)
        local range = ready > 0 and min(ready, rangeOf(unit)) or rangeOf(unit)      -- an ultimate may be shorter than the weapon
        local want = hitting(unit, target, range) - 0.12
        local bestX, bestZ, least
        local function try(x, z, bonus)
            if not inside(x, z) or away(x, z, to.x, to.z) > want + 0.05 then return end
            if order and order.kind == "move" and away(x, z, order.x, order.z) > LEASH then return end
            local cost = rent(unit, mind, target, side, x, z, want) - (bonus or 0)
            if not least or cost < least then bestX, bestZ, least = x, z, cost end
        end
        try(at.x, at.z, 0.6)
        if mind.x then try(mind.x, mind.z, 0.6) end
        local from = math.atan2(at.x - to.x, at.z - to.z)
        for i = 0, 15 do
            local a = from + (i % 2 == 0 and 1 or -1) * math.floor((i + 1) / 2) * pi / 8
            try(to.x + sin(a) * want, to.z + cos(a) * want)
            if not mind.melee then
                try(to.x + sin(a) * want * 0.75, to.z + cos(a) * want * 0.75)
                try(at.x + sin(a) * 1.3, at.z + cos(a) * 1.3)
                try(at.x + sin(a) * 2.6, at.z + cos(a) * 2.6)
            end
        end
        return bestX, bestZ, least
    end

    -- before the fight: who has which role, whom a hero would go for, and from how far it can hit
    function brain.scout(list)
        all, brain.mind = list, {}
        for _, unit in ipairs(list) do brain.mind[unit] = newMind(unit) end
        roles()
    end
    function brain.first(unit)
        local mind = brain.mind[unit]
        return mind and choose(unit, mind, sideOf(mind.camp))
    end
    function brain.reach(unit, foe) return hitting(unit, foe) end

    ---------------------------------------------------------------- one thought
    -- battle effects that start when a hero picks its enemy, as the game's own search does it
    local function aim(unit, target)
        if unit:GetCurTarget(true) == target then return end
        unit:SetCurTarget(target)
        unit._lockMoveAttack = false          -- the old one was in reach; this one has to be, too
        local mgr = unit:GetSkillMgr()
        if not next(mgr._battleInSkillInfos or {}) then return end
        local logic = BattleHelperUtility:GetBattleMgr(unit:GetBFID()):GetSkillsLogic()
        for _, skill in pairs(mgr._battleInSkillInfos) do
            for _, buffs in pairs(skill._buffGroup or {}) do logic:SkillLogic(unit, target, buffs) end
        end
    end
    local NOT_IN = { [Fsm.ENoneFsm] = true, [Fsm.EInitFsm] = true, [Fsm.EBattleInFsm] = true, [Fsm.EStandByFsm] = true,
        [Fsm.EKeepFormationFsm] = true, [Fsm.EBattleOutFsm] = true, [Fsm.ERetiredFsm] = true, [Fsm.ERegroupFsm] = true }
    local FREE = { [Fsm.EIdleFsm] = true, [Fsm.EFindTargetFsm] = true, [Fsm.EMoveFsm] = true }
    -- free: can start something. resting: the blow has landed and the hero only waits for the next one
    function brain.state(unit)
        local kind = unit:CurFsmType()
        if FREE[kind] then return "free" end
        if NOT_IN[kind] then return "out" end
        local fsm = kind == Fsm.EAttackFsm and unit:GetAI() and unit:GetAI():CurFsm()
        local status = fsm and fsm:GetTaskStatus()
        if status == Task.ENormal then return "free" end
        return status == Task.EWait and "resting" or "busy"
    end
    -- nobody decides for a hero that is out of its own control; the game's rules for those stay
    local function own(unit) return unit:TargetCamp() == DefineEnum.ECamp.ENone and not unit:IsLockFind() end

    local function stop(mind) mind.x, mind.z, mind.best = nil, nil, nil end
    local function go(unit, mind, x, z)
        if mind.x ~= x or mind.z ~= z then mind.x, mind.z, mind.best, mind.bestAt, mind.squeeze = x, z, nil, brain.clock, nil end
    end
    -- hold: stand still and look; used by the search for a target below
    local function think(unit, mind, side)
        mind.due = steps + THINK
        local order = mind.order
        local target = own(unit) and choose(unit, mind, side) or unit:GetCurTarget()
        mind.wait = not target
        mind.target = target
        if order and order.kind == "move" and not order.there then return go(unit, mind, order.x, order.z) end
        if not target then
            if order and order.kind == "move" then go(unit, mind, order.x, order.z) else stop(mind) end
            return
        end
        if own(unit) then aim(unit, target) end
        local x, z = place(unit, mind, target, side)
        if not x and order and order.kind == "move" then x, z = order.x, order.z end
        if not x then      -- every place is taken or outside: straight at the enemy, the steering goes round the rest
            x, z = target._basePos.x, target._basePos.z
        end
        go(unit, mind, x, z)
    end
    local function there(unit, mind) return not mind.x or away(unit._basePos.x, unit._basePos.z, mind.x, mind.z) < 0.15 end
    local function overlap(unit, mind)
        local worst = 0
        for _, other in ipairs(all) do
            local m = brain.mind[other]
            if other ~= unit and not other:IsDead() and mind.role ~= "twin" and m.role ~= "twin" then
                worst = max(worst, mind.r + m.r - apart(unit, other))
            end
        end
        return worst
    end
    -- a hero that already stands and hits moves only for a reason: an order, someone standing in it, or an enemy at a shooter
    local function leaves(unit, mind)
        local order = mind.order
        if order and order.kind == "move" and not order.there then return true end
        if there(unit, mind) then return false end
        local rest = brain.clock - mind.moved
        if rest > 0.6 and overlap(unit, mind) > 0.2 then return true end
        if rest < KITE_REST then return false end
        return BACK[mind.role] and away(unit._basePos.x, unit._basePos.z, mind.x, mind.z) > 0.9
    end

    ---------------------------------------------------------------- walking, in the game's own walk
    local function minded(fsm)
        local mind = fsm._unit and brain.mind[fsm._unit]
        return mind and brain.on() and not fsm._unit._preFlag and mind
    end
    local TURN = { 0, 0.3, -0.3, 0.6, -0.6, 0.95, -0.95, 1.35, -1.35, 1.8, -1.8 }
    -- the way round others: of a few directions the one that leads there and is free
    local function heading(unit, mind)
        local at = unit._basePos
        local dx, dz = mind.x - at.x, mind.z - at.z
        local left = sqrt(dx * dx + dz * dz)
        local straight = math.atan2(dx, dz)
        -- shut in for a moment: squeezes through for the next stretch instead of running to and fro
        if mind.best and brain.clock - mind.bestAt > SHUT then mind.squeeze = left - 1.5 end
        if mind.squeeze and left < mind.squeeze then mind.squeeze = nil end
        local thin = mind.squeeze and 0.35 or 1
        local best, least
        for _, turn in ipairs(TURN) do
            local a = straight + turn
            local sx, sz, cost = sin(a), cos(a), abs(turn)
            if mind.turn then cost = cost + 0.25 * abs(turn - mind.turn) end
            for _, other in ipairs(all) do
                local m = brain.mind[other]
                if other ~= unit and not other:IsDead() and not (mind.source == other or m.source == unit) then
                    local ox, oz = other._basePos.x - at.x, other._basePos.z - at.z
                    local body = (mind.r + m.r) * thin
                    local now = sqrt(ox * ox + oz * oz)
                    if now < body + 1.6 then
                        for _, ahead in ipairs({ 0.35, 0.8, 1.4 }) do
                            if ahead <= left + 0.2 then
                                local open = away(sx * ahead, sz * ahead, ox, oz) - body
                                -- getting out of a hero one already stands in is always right
                                if open < 0 and open < now - body then cost = cost + (1.6 - ahead) * (1 - 3 * open) end
                            end
                        end
                    end
                end
            end
            if not inside(at.x + sx * 0.4, at.z + sz * 0.4) and inside(at.x, at.z) then cost = cost + 2 end
            if not least or cost < least then best, least, mind.next = a, cost, turn end
        end
        mind.turn = mind.next
        return best, left
    end
    local steer = MoveFsm.SmartTick
    function MoveFsm:SmartTick(target, seconds, ...)
        local mind = minded(self)
        if not mind then return steer(self, target, seconds, ...) end
        local unit = self._unit
        self._TaskStatus = Task.ERunning
        if not mind.x then return end
        local way, left = heading(unit, mind)
        local pace_ = min(unit:GetParam("speed") * seconds, left)
        self._strategyDirection = math.deg(way) % 360
        unit:SetNextDegree(self._strategyDirection)
        unit:SetOffsetPosXYZ(sin(way) * pace_, 0, cos(way) * pace_)
        if not mind.best or left < mind.best - 0.05 then mind.best, mind.bestAt = left, brain.clock end
    end
    local nearest = MoveFsm.CheckNearstEnemy
    function MoveFsm:CheckNearstEnemy(...)
        if minded(self) then return end
        return nearest(self, ...)
    end
    local arrived = MoveFsm.CheckTaskCondition
    function MoveFsm:CheckTaskCondition(seconds, ...)
        local mind = minded(self)
        if not mind then return arrived(self, seconds, ...) end
        local unit = self._unit
        local target, order = unit:GetCurTarget(), mind.order
        local sent = order and order.kind == "move" and not order.there
        if not target or target:IsDead() or not target:IsAction(Act.IsBeFind) then
            -- the way to a place needs no enemy
            if not (order and mind.x and not there(unit, mind)) then self._TaskStatus = Task.EFailure end
            return
        end
        self:GetAtkDis()
        if not self._targetPosV2 then self._targetPosV2 = VectorUtility:GetOrCreateVector2() end
        self._targetPosV2:Set(target._basePos.x, target._basePos.z)
        if sent then return end
        local far = apart(unit, target)
        local hits = far < hitting(unit, target, self._maxAtkDis)
        local blocked = mind.best and brain.clock - mind.bestAt > STUCK
        if hits and (there(unit, mind) or blocked or mind.wait) then
            if self._moveCast == 2 then self._nextFsmType = Fsm.ELoopAttackFsm end
            if not unit:IsNearstEnemy() then unit:IsNearstEnemy(true) end
            unit._lockMoveAttack = true
            self._TaskStatus = Task.ESuccess
        elseif blocked or there(unit, mind) then mind.due = steps end      -- the enemy moved on, or the way is shut: think again
    end
    -- the engine's walk needs an enemy to start with; a walk to a place does not
    local enter = MoveFsm.OnEnter
    function MoveFsm:OnEnter(previous, ...)
        local mind = minded(self)
        local unit = self._unit
        if not mind or not mind.order or unit:GetCurTarget() or not unit:IsAction(Act.IsMove) then return enter(self, previous, ...) end
        IFsm.OnEnter(self, previous, ...)
        self._distance = Vector2.Distance
        self._strategyDirection = unit:GetDegree()
        local speed = unit:GetParam("speed") / unit:GetSpeedCfg()
        unit:SetRenderSpeed(speed)
        unit:SetRenderAniSpeed(speed)
        if unit:IsHaveBuffState(101) then unit:PlayAction(nil, DefineEnum.EAnimatorName.ERun0)
        else unit:PlayAction(DefineEnum.EAnimatorStatus.ERun, DefineEnum.EAnimatorName.ERun) end
        local event = unit:GetUnitEventStr(51)
        if event then Event.Broadcast(event, unit) end
    end
    local search = FindTargetFsm.FindNearestTarget
    function FindTargetFsm:FindNearestTarget(...)
        local mind = minded(self)
        if not mind then return search(self, ...) end
        local unit = self._unit
        if mind.due <= steps or not unit:GetCurTarget() then think(unit, mind, sideOf(mind.camp)) end
        if mind.order and mind.x and not there(unit, mind) then self._TaskStatus = Task.ESuccess return end
        if mind.wait and mind.order then return end       -- sent to a place where nobody is in reach: stay there
        return search(self, ...)
    end

    ---------------------------------------------------------------- orders of the player
    function brain.zone()
        local bfid = pace.run.zone._battlefiledID
        return BattleHelperUtility:GetBattleMapWarZone(bfid, BattleHelperUtility:GetBFZoneBattleIndex(bfid))
    end
    local Buff = SkillsEnum.EUnitBuffState
    -- true, or false and the reason
    function brain.check(unit, order)
        local mind = unit and brain.mind[unit]
        if not pace.run or not brain.on() or not mind or unit:IsDead() then return false, "Hero sudah gugur" end
        if mind.role == "twin" then return false, "Hero ini tidak bisa diarahkan" end
        if order.kind == "attack" then
            local target = order.target
            if not target or target:IsDead() then return false, "Target sudah tumbang" end
            if target:GetCamp() == unit:GetCamp() then return false, "Itu teman satu tim" end
            if not able(target) then return false, "Target tidak bisa dipilih" end
        elseif order.kind == "move" then
            local x, z = tonumber(order.x), tonumber(order.z)
            if not x or not z or x ~= x or z ~= z or not inside(x, z) then return false, "Di luar arena" end
        else return false, "Perintah tidak dikenal" end
        return true
    end
    -- an order may be given to a hero that is held by an effect or in the middle of a cast: it is carried out after that
    function brain.give(unit, order)
        local good, why = brain.check(unit, order)
        if not good then return false, why end
        local mind = brain.mind[unit]
        local before = mind.order
        if before and before.cast then brain.release(unit) before = nil end
        mind.order = { kind = order.kind, target = order.target, x = tonumber(order.x), z = tonumber(order.z), cast = order.cast,
            before = order.cast and before or nil }
        if order.cast then unit:GetSkillMgr():SetSkillTag(true) end
        mind.due, mind.moved = steps, -9
        stop(mind)
        return true
    end
    function brain.release(unit)
        local mind = unit and brain.mind[unit]
        if not mind or not mind.order then return end
        -- an aimed ultimate that has not started costs nothing
        if mind.order.cast and unit:GetSkillMgr()._isSkill then
            unit:GetSkillMgr():SetSkillTag(false)
            unit:GetSkillMgr():ResetReadySkill()
        end
        mind.order, mind.due = nil, steps
        stop(mind)
        if unit:CurFsmType() == Fsm.EMoveFsm or unit:CurFsmType() == Fsm.EFindTargetFsm then unit:EnterFsm(Fsm.EIdleFsm) end
    end
    local function held(unit)
        return unit:IsHaveBuffState(Buff.Dizzy) or unit:IsHaveBuffState(Buff.Petrification) or not unit:IsAction(Act.IsMove)
    end
    local function follow(unit, mind)
        local order = mind.order
        if order.cast and not unit:GetSkillMgr()._isSkill then      -- it has gone off: back to what the hero did before
            mind.order, mind.due = order.before, steps
        elseif order.kind == "attack" then
            if order.target:IsDead() then brain.release(unit) end
        elseif not order.there and (there(unit, { x = order.x, z = order.z }) or mind.x == order.x and mind.best and mind.best < LEASH
            and brain.clock - mind.bestAt > STUCK) then      -- or as near as whoever stands there lets it
            order.there, mind.due = true, steps
            mind.home = { order.x, order.z }
        end
    end

    ---------------------------------------------------------------- the clock of the fight
    function brain.on() return pace.run ~= nil and pace.settings().smart and pace.run.smart end
    local function gather(zone)
        local list = {}
        pace.eachUnit(zone, function(unit)
            if unit:GetUnitType() == HERO and not unit:GetIsMaster() then
                if not brain.mind[unit] then brain.mind[unit] = newMind(unit) list.fresh = true end
                list[#list + 1] = unit
            end
        end)
        table.sort(list, function(a, b) return a:GetUid() < b:GetUid() end)
        for _, unit in ipairs(list) do
            local mind = brain.mind[unit]
            if mind.role == "twin" then mind.source = unit:SymbioticSourceUnit() end
        end
        all = list
        if list.fresh then roles() end
    end
    pace.onStart[#pace.onStart + 1] = function(run)
        brain.mind, brain.clock, steps, all, run.smart = {}, 0, 0, {}, true
    end
    pace.onClear[#pace.onClear + 1] = function() all, brain.mind = {}, {} end
    local function step(run)
        local zone = brain.zone()
        -- as wide as the picture allows on every phone, and in front of both vehicles
        brain.floor = { zone.MinPosX - 1, zone.MaxPosX + 0.5, zone.MinPosZ - 0.4, zone.MaxPosZ + 0.4 }
        gather(run.zone)
        brain.clock, steps = brain.clock + pace.STEP, steps + 1
        local sides = {}
        for i, unit in ipairs(all) do
            local mind = brain.mind[unit]
            local state = brain.state(unit)
            if mind.order then follow(unit, mind) end
            local order = mind.order
            local walk = order and order.kind == "move" and not order.there
            local turn = order and order.kind == "attack" and unit:GetCurTarget() ~= order.target and able(order.target) and not unit:GetForceUnit()
            local kind = unit:CurFsmType()
            -- a hero locked on an enemy keeps it, but where it walks to has to follow that enemy
            if state == "free" and (own(unit) or kind == Fsm.EMoveFsm) or state == "resting" and (walk or turn) then
                local standing = kind == Fsm.EAttackFsm
                if mind.due <= steps or standing or walk or turn then
                    sides[mind.camp] = sides[mind.camp] or sideOf(mind.camp)
                    if mind.due <= steps or standing then think(unit, mind, sides[mind.camp]) end
                    if held(unit) then -- keeps the thought for later
                    elseif standing and leaves(unit, mind) then
                        mind.moved = brain.clock
                        unit._lockMoveAttack = false
                        unit:EnterFsm(Fsm.EIdleFsm)
                        unit:EnterFsm(Fsm.EMoveFsm)
                    end
                end
            end
        end
    end
    brain.faults = 0
    pace.onStep[#pace.onStep + 1] = function(run)
        if not brain.on() or Battlefield:Instance():IsPause() or not run.zone._battleMgr then return end
        local good, err = pcall(step, run)
        if good then return end
        -- something this fight has and the others had not: the game's own behaviour goes on
        run.smart, brain.faults = false, brain.faults + 1
        log("arena brain failed: " .. tostring(err))
    end
end
