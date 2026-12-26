-- What a hero can be told to do in an ordinary Arena fight, by the player or by the computer, through the same checks:
-- attack someone, walk somewhere, guard an ally, keep the ultimate back. An order only chooses; walking, range, casting
-- and control effects stay those of the game. Without an order nothing here touches a hero.
return function(Server, log)
    local DefineEnum = require("Battle.DefineEnum")
    local SkillsEnum = require("Battle.Data.SkillsEnum")
    local IFsm = require("Battle.Logic.AI.IFsm")
    local MoveFsm = require("Battle.Logic.AI.MoveFsm")
    local AttackFsm = require("Battle.Logic.AI.AttackFsm")
    local SkillsMgr = require("Battle.Logic.SkillsMgr")
    local BehemothMgr = require("Battle.Logic.BehemothMgr")
    local pace = Server.Api.pace
    local Fsm, Task, Act, Buff = DefineEnum.EFsmType, DefineEnum.EFsmTaskStatus, SkillsEnum.EActState, SkillsEnum.EUnitBuffState
    local MINE, THEIRS = DefineEnum.ECamp.EAttacker, DefineEnum.ECamp.EDefender
    local ULTIMATE = SkillsEnum.ESkillType.Initiative
    local WAIT = 8              -- seconds of the fight an order may wait for a cast or a walk to the target
    local STUCK = 1             -- seconds without getting nearer that end a walk

    -- one: the latest order of a hero. guard: whom a hero protects. ult: how a hero keeps the ultimate. aim: whom a guard
    -- or a team command (Command.lua) points a hero at. All by unit, forgotten with the fight.
    local orders = { MINE = MINE, THEIRS = THEIRS, one = {}, guard = {}, ult = {}, aim = {}, clock = 0,
        onCast = {} }      -- onCast: called with the hero whose ultimate starts
    Server.Api.orders = orders
    local ofSkills = setmetatable({}, { __mode = "k" })     -- SkillsMgr -> its hero

    function orders.reset()
        orders.one, orders.guard, orders.ult, orders.aim = {}, {}, {}, {}
        orders.clock = 0
    end
    -- the player reads why something did not happen; the computer does not talk
    orders.tell = function(unit, text) end

    ---------------------------------------------------------------- what is allowed
    local OUT = { [Fsm.ENoneFsm] = true, [Fsm.EInitFsm] = true, [Fsm.EBattleInFsm] = true, [Fsm.EStandByFsm] = true,
        [Fsm.EKeepFormationFsm] = true, [Fsm.EBattleOutFsm] = true, [Fsm.ERetiredFsm] = true, [Fsm.ERegroupFsm] = true }
    local FREE = { [Fsm.EIdleFsm] = true, [Fsm.EFindTargetFsm] = true, [Fsm.EMoveFsm] = true }
    function orders.busy(unit)
        local kind = unit:CurFsmType()
        if FREE[kind] then return false end
        local fsm = unit:GetAI() and unit:GetAI():CurFsm()
        return not (kind == Fsm.EAttackFsm and fsm and fsm:GetTaskStatus() == Task.ENormal)
    end
    function orders.canBeHit(unit)
        return unit and not unit:IsDead() and unit:IsAction(Act.IsBeSelect) and unit:IsAction(Act.IsBeFind) and not unit:CheckBattleIn()
    end
    function orders.zoneOf(unit)
        local bfid = unit:GetBFID()
        return BattleHelperUtility:GetBattleMapWarZone(bfid, BattleHelperUtility:GetBFZoneBattleIndex(bfid))
    end
    function orders.able(unit)
        if not unit or unit:IsDead() then return false, "Hero sudah gugur" end
        if not pace.run or unit._preFlag or OUT[unit:CurFsmType()] then return false, "Hero belum masuk arena" end
        if unit:SymbioticTag() then return false, "Hero ini tidak bisa diarahkan" end
        if unit:IsHaveBuffState(Buff.Dizzy) or unit:IsHaveBuffState(Buff.Petrification) then return false, "Hero sedang stun" end
        if unit:CurFsmType() == Fsm.EFearFsm then return false, "Hero sedang ketakutan" end
        return true
    end
    -- true, or false and the reason; asked when the order is given and again when it is carried out
    function orders.check(unit, order)
        local good, why = orders.able(unit)
        if not good then return false, why end
        if order.kind == "attack" then
            local target = order.target
            if not target or target:IsDead() then return false, "Target sudah tumbang" end
            if target:GetCamp() == unit:GetCamp() then return false, "Itu teman satu tim" end
            if not orders.canBeHit(target) then return false, "Target tidak bisa dipilih" end
            if not unit:IsAction(Act.IsAttack) then return false, "Hero tidak bisa menyerang" end
            local forced = unit:GetForceUnit()
            if forced and forced ~= target then return false, "Hero kena provokasi" end
            return true
        elseif order.kind == "move" then
            local x, z, zone = tonumber(order.x), tonumber(order.z), orders.zoneOf(unit)
            if not x or not z or x ~= x or z ~= z or not zone or not zone.MinPosX then return false, "Lokasi tidak valid" end
            if x < zone.MinPosX or x > zone.MaxPosX or z < zone.MinPosZ or z > zone.MaxPosZ then return false, "Di luar arena" end
            if not unit:IsAction(Act.IsMove) then return false, "Hero tidak bisa bergerak" end
            if unit:GetForceUnit() then return false, "Hero kena provokasi" end
            return true
        elseif order.kind == "guard" then
            local ward = order.target
            if not ward or ward:IsDead() then return false, "Teman itu sudah gugur" end
            if ward == unit or ward:GetCamp() ~= unit:GetCamp() then return false, "Pilih teman satu tim" end
            return true
        end
        return false, "Perintah tidak dikenal"
    end

    ---------------------------------------------------------------- giving and dropping
    local function drop(unit, why)
        local order = orders.one[unit]
        if not order then return end
        orders.one[unit] = nil
        if why then orders.tell(unit, why) end
        if order.kind == "move" and order.started and unit:CurFsmType() == Fsm.EMoveFsm then unit:EnterFsm(Fsm.EIdleFsm) end
    end
    function orders.give(unit, order)
        local good, why = orders.check(unit, order)
        if not good then return false, why end
        if order.kind == "guard" then
            orders.guard[unit] = order.target
            return true
        end
        drop(unit)
        orders.one[unit] = { kind = order.kind, target = order.target, x = tonumber(order.x), z = tonumber(order.z), at = orders.clock }
        return true
    end
    -- everything off: the hero fights by itself again
    function orders.auto(unit)
        drop(unit)
        orders.guard[unit], orders.ult[unit], orders.aim[unit] = nil, nil, nil
    end
    function orders.cancel(unit) drop(unit) end

    ---------------------------------------------------------------- the ultimate
    -- hold: never by itself. shield: once the target has no shield. hurt: once an ally is below 40%. together: with
    -- everybody else who waits for the same
    orders.HOLDS = { "hold", "shield", "hurt", "together" }
    local KNOWN = {}
    for _, k in ipairs(orders.HOLDS) do KNOWN[k] = true end
    function orders.ready(unit)
        local mgr = unit:GetSkillMgr()
        return mgr and mgr._isMpFull and true or false
    end
    function orders.hold(unit, how)
        if how and not KNOWN[how] then return false, "Perintah tidak dikenal" end
        if not unit or unit:IsDead() then return false, "Hero sudah gugur" end
        orders.ult[unit] = how and { how = how } or nil
        local mgr = unit:GetSkillMgr()
        ofSkills[mgr] = unit
        if how and orders.busy(unit) == false then mgr:ResetReadySkill() end
        return true
    end
    -- one cast now; a plain hold is over with it, a condition stays
    function orders.release(unit)
        local good, why = orders.able(unit)
        if not good then return false, why end
        local kept = orders.ult[unit]
        if not kept then return false, "Ultimate tidak sedang ditahan" end
        if not orders.ready(unit) then return false, "Energi belum penuh" end
        if not unit:GetSkillMgr():CheckSkillAct() then return false, "Ultimate terkunci" end
        kept.open = true
        return true
    end
    local setReady, used = SkillsMgr.SetReadySkill, SkillsMgr.CostMp
    function SkillsMgr:SetReadySkill(skill, ...)
        local unit = skill and skill._skillType == ULTIMATE and ofSkills[self]
        local kept = unit and orders.ult[unit]
        if kept and not kept.open then return end
        if unit and orders.closed and orders.closed(unit) then return end       -- a team command waits for the others
        return setReady(self, skill, ...)
    end
    function SkillsMgr:CostMp(...)
        local unit = ofSkills[self]
        local kept = unit and orders.ult[unit]
        if kept and kept.open then
            kept.open = nil
            if kept.how == "hold" then orders.ult[unit] = nil end
        end
        if unit and pace.run then for _, fn in ipairs(orders.onCast) do pcall(fn, unit) end end
        return used(self, ...)
    end
    local function conditions()
        local waiting, late, hurt = {}, {}, {}
        pace.eachUnit(pace.run.zone, function(unit)
            local camp = unit:GetCamp()
            ofSkills[unit:GetSkillMgr()] = unit
            if unit:GetParam("hp") < unit:GetParam("maxHp") * 0.4 then hurt[camp] = true end
            local kept = orders.ult[unit]
            if kept and kept.how == "together" and not kept.open and orders.able(unit) then
                if orders.ready(unit) then waiting[camp] = true else late[camp] = true end
            end
        end)
        pace.eachUnit(pace.run.zone, function(unit)
            local kept, camp = orders.ult[unit], unit:GetCamp()
            if not kept or kept.open or not orders.ready(unit) then return end
            if kept.how == "shield" then
                local target = unit:GetCurTarget()
                kept.open = target and target:GetParam("shield") <= 0 and target:GetParam("shieldNum") <= 0 or nil
            elseif kept.how == "hurt" then kept.open = hurt[camp]
            elseif kept.how == "together" then kept.open = waiting[camp] and not late[camp] or nil end
        end)
    end

    ---------------------------------------------------------------- the player's Behemoth
    -- settings().behemoth: true when it waits for the player's call
    local autoCreate = BehemothMgr.CheckAutoCreate
    function BehemothMgr:CheckAutoCreate(...)
        if pace.settings().behemoth and pace.run and self._battlefiledID == pace.run.zone._battlefiledID then return end
        return autoCreate(self, ...)
    end
    local function behemoths() return pace.run and BattleHelperUtility:GetBehemothMgr(pace.run.zone._battlefiledID) end
    -- nil: there is none to call; otherwise "wait", "ready" or "called"
    function orders.behemoth()
        local mgr = behemoths()
        if not mgr then return nil end
        local bfid = mgr._battlefiledID
        local team = DataMgr.Get(BattleData):GetAttackerTeamEnetity(bfid, BattleHelperUtility:GetBFZoneIndex(bfid))
        if not team or not team:BehemothAttrEntity() then return nil end
        if mgr._stateTag == 2 then return "called" end
        return mgr:GetCallTime() <= 0 and "ready" or "wait"
    end
    function orders.callBehemoth()
        local state = orders.behemoth()
        if state ~= "ready" then return false, state == "called" and "Behemoth sudah turun" or "Behemoth belum siap" end
        if not behemoths():CreateBehemoth() then return false, "Behemoth tidak bisa turun" end
        return true
    end

    ---------------------------------------------------------------- carrying out
    -- a target that was chosen is not swapped for a nearer one on the way
    local function chosen(unit)
        local order = orders.one[unit]
        return order and order.kind == "attack" and order.started or orders.aim[unit] ~= nil
    end
    local nearest = MoveFsm.CheckNearstEnemy
    function MoveFsm:CheckNearstEnemy(...)
        if chosen(self._unit) then return end
        return nearest(self, ...)
    end
    -- point a free hero at a target; the game walks into range and attacks
    function orders.point(unit, target)
        if unit:GetCurTarget(true) == target and unit:CurFsmType() ~= Fsm.EIdleFsm then return end
        unit:SetCurTarget(target)
        unit._lockMoveAttack = false
        unit:EnterFsm(Fsm.EIdleFsm)
    end

    local function walking(fsm)
        local order = fsm._unit and orders.one[fsm._unit]
        return order and order.kind == "move" and order.started and order
    end
    -- walking to a place: the game's own walk (speed, steering round others, animation) with a place for a target
    local enter, update = MoveFsm.OnEnter, MoveFsm.OnUpdate
    function MoveFsm:OnEnter(previous, ...)
        local order = walking(self)
        if not order then return enter(self, previous, ...) end
        IFsm.OnEnter(self, previous, ...)
        local unit = self._unit
        self._distance = Vector2.Distance
        self._targetPosV2 = VectorUtility:GetOrCreateVector2()
        self._targetPosV2:Set(order.x, order.z)
        self._strategyDirection = unit:GetDegree()
        local speed = unit:GetParam("speed") / unit:GetSpeedCfg()
        unit:SetRenderSpeed(speed)
        unit:SetRenderAniSpeed(speed)
        if unit:IsHaveBuffState(101) then unit:PlayAction(nil, DefineEnum.EAnimatorName.ERun0)
        else unit:PlayAction(DefineEnum.EAnimatorStatus.ERun, DefineEnum.EAnimatorName.ERun) end
        local event = unit:GetUnitEventStr(51)
        if event then Event.Broadcast(event, unit) end
    end
    function MoveFsm:OnUpdate(seconds, ...)
        local order = walking(self)
        if not order then
            if not self._unit:GetCurTarget() then       -- the order ended and there is nobody to walk to
                self._TaskStatus = Task.EFailure
                return
            end
            return update(self, seconds, ...)
        end
        local unit = self._unit
        local left = self._distance(unit:GetCurPosV2(), self._targetPosV2)
        if left <= unit:GetParam("speed") * seconds then
            orders.one[unit] = nil
            self._TaskStatus = Task.ESuccess
            self._nextFsmType = Fsm.EIdleFsm
            return
        end
        if not order.best or left < order.best - 0.05 then order.best, order.bestAt = left, orders.clock end
        if orders.clock - order.bestAt > STUCK then return drop(unit, "Jalannya terhalang") end
        self:SmartTick(nil, seconds)
    end

    local cast = AttackFsm.UseSkill
    function AttackFsm:UseSkill(...)
        local unit = self._unit
        local order = orders.one[unit]
        -- done with the first cast at the target; the game keeps a hero on its target by itself
        if order and order.kind == "attack" and order.started and unit:GetCurTarget() == order.target then orders.one[unit] = nil end
        return cast(self, ...)
    end

    local function carryOut(unit, order)
        local good, why = orders.check(unit, order)
        if not good then return drop(unit, why) end
        if not order.started then
            if orders.clock - order.at > WAIT then return drop(unit, "Hero terlalu lama sibuk") end
            if orders.busy(unit) then return end
            order.started, order.at = true, orders.clock
            if order.kind == "move" then
                unit:EnterFsm(Fsm.EIdleFsm)
                unit:EnterFsm(Fsm.EMoveFsm)
            else orders.point(unit, order.target) end
        elseif order.kind == "move" then
            if unit:CurFsmType() ~= Fsm.EMoveFsm then drop(unit, "Gerakan terputus") end
        elseif orders.clock - order.at > WAIT then drop(unit, "Target tidak terjangkau")
        elseif not orders.busy(unit) and unit:GetCurTarget() ~= order.target then orders.point(unit, order.target) end
    end

    -- a guard takes on whoever attacks the ally, the nearest to the ally first; no taunt and no shield comes with it
    function orders.attackerOf(ward)
        local found, best
        local at = ward:GetCurPosV2()
        pace.eachUnit(pace.run.zone, function(unit)
            if unit:GetCamp() ~= ward:GetCamp() and unit:GetCurTarget() == ward and orders.canBeHit(unit) then
                local far = Vector2.Distance(unit:GetCurPosV2(), at)
                if not best or far < best then found, best = unit, far end
            end
        end)
        return found
    end
    function orders.protect(unit, ward)
        orders.aim[unit] = unit ~= ward and orders.attackerOf(ward) or nil
    end
    -- between two attacks there is a single step in which a hero is free, so this looks at every step
    local function follow(unit)
        local target = orders.aim[unit]
        if not target or orders.busy(unit) or unit:GetForceUnit() then return end
        if not orders.canBeHit(target) then orders.aim[unit] = nil return end
        if unit:GetCurTarget() ~= target and unit:IsAction(Act.IsAttack) and orders.able(unit) then orders.point(unit, target) end
    end

    local steps = 0
    pace.onStart[#pace.onStart + 1] = function() orders.reset() steps = 0 end
    pace.onClear[#pace.onClear + 1] = function() orders.reset() end
    pace.onStep[#pace.onStep + 1] = function(run)
        if Battlefield:Instance():IsPause() or not run.zone._battleMgr then return end      -- an ultimate holds the fight
        orders.clock = orders.clock + pace.STEP
        if steps % 5 == 0 then conditions() end
        pace.eachUnit(run.zone, function(unit)
            local order = orders.one[unit]
            if order then return carryOut(unit, order) end
            local ward = orders.guard[unit]
            if ward and ward:IsDead() then
                orders.guard[unit], orders.aim[unit] = nil, nil
                orders.tell(unit, "Teman yang dijaga sudah gugur")
            elseif ward and steps % 15 == 0 then orders.protect(unit, ward) end
            follow(unit)
        end)
        steps = steps + 1
    end
end
