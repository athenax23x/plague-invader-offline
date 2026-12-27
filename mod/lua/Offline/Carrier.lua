-- Mecha ("carrier"): one per player, with level, stars, core, modification, evolution and skins.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg

    local function carrier()
        local S = api.save()
        if not S.carrier then
            S.carrier = { level = 1, star = 1, evolveRank = 1, smallGrade = 0, transformRank = 1, gemLv = 0,
                skinId = 0, carPoint = 0, taskGroup = 1, claimed = {}, skins = {} }
            api.markDirty()
        end
        return S.carrier
    end

    local function formationReady()
        local rd = DataMgr and DataMgr.Get(RoleData)
        local hd = DataMgr and DataMgr.Get(HeroData)
        local form = rd and rd:GetFormationEntityByType(FORMATION_LOG_TYPE.Attack)
        if not form or not hd then return false end
        local list = form:GetHeroList()
        if list then
            for heroId in pairs(list) do
                if not hd:GetHeroEntityById(heroId) then return false end
            end
        end
        return true
    end

    -- The owner wants every form without clearing the campaign first: the points for the last one are there from the
    -- start. The page cannot show more than that, so the tasks still pay their rewards but add nothing on top.
    local function allPoints()
        local most, forms = 0, ConfigMgr.Get(ConfigData.BaseCarrierEvolve)
        for i = 1, forms:GetCount() do
            local form = forms:GetByIndex(i)
            if form then most = math.max(most, form.pointUnlock or 0) end
        end
        return most
    end

    local record
    function record()
        local c = carrier()
        local evolve = CarrierModel.GetCarrierCfgByEvolveRank(c.evolveRank)
        local carrierId = evolve and evolve.id or 0
        local r = { id = api.ROLE_ID, roleId = api.ROLE_ID, key = api.ROLE_ID, arrayIndex = 0, type = 1,
            carrierId = carrierId, level = c.level, star = c.star, evolveRank = c.evolveRank,
            smallGrade = c.smallGrade, transformRank = c.transformRank, gemLv = c.gemLv, skinId = c.skinId,
            carPoint = c.carPoint, taskGroup = c.taskGroup, masterStarId = 0,
            atk = 0, def = 0, hp = 0, power = 0, partId = 0 }
        local skinRow = c.skins and c.skins[c.skinId]
        if skinRow and skinRow.partStatus == 1 then r.partId = skinRow.partId end   -- its picture in a line-up
        if carrierId > 0 then
            local good, values = pcall(function()
                if formationReady() then
                    return CarrierModel.GetCarrierAttr_Value(carrierId, c.level, c.star, c.smallGrade,
                        c.evolveRank, c.transformRank)
                end
                local attr = CarrierModel.GetCarrierAttr(carrierId, c.level, c.star, c.smallGrade,
                    c.evolveRank, c.transformRank, true)
                return AttrModel.ConverToValue(attr)
            end)
            if good and values then
                r.atk = math.floor(values:Find(ATTR_TYPE.Atk) or 0)
                r.def = math.floor(values:Find(ATTR_TYPE.Def) or 0)
                r.hp = math.floor(values:Find(ATTR_TYPE.Hp) or 0)
                r.power = math.floor(values:Find(ATTR_TYPE.Power) or 0)
            else
                api.olog("mecha stats: " .. tostring(values))
            end
        end
        return r
    end

    ---- evolution tasks: progress comes from what the save really holds
    local function heroCountBy(pred)
        local n = 0
        for _, h in pairs(api.save().heroes) do
            if pred(h) then n = n + 1 end
        end
        return n
    end

    local function progress(conditionId)
        local c = cfg("BaseCondition", conditionId)
        if not c then return 0, 0 end
        local S, me, t = api.save(), carrier(), c.type
        local target = ConditionModel.GetTaskTarget(conditionId) or c.param1
        local value
        if t == 2 then value = S.chapter.curChapter * 1000 + S.chapter.curFloor
        elseif t == 29 then value = me.star
        elseif t == 42 then value = me.level
        elseif t == 254 then value = me.transformRank
        elseif t == 222 then value = heroCountBy(function(h)
                local base = cfg("BaseHero", h.baseId)
                return base and base.quality >= (c.param2 or 8)
            end)
        elseif t == 37 then value = heroCountBy(function(h) return h.star >= c.param2 end)
        else
            value = target -- the feature behind this task has no offline counter
        end
        if t == 2 then
            value = value >= c.param1 and target or 0
        end
        return math.min(value, target), target
    end

    local function taskList()
        local me, list = carrier(), {}
        local rows = ConfigMgr.Get(ConfigData.BaseCarrierEvolveTask)
        for i = 1, rows:GetCount() do
            local row = rows:GetByIndex(i)
            if row and row.group == me.taskGroup then
                local value, target = progress(row.condition)
                local state = me.claimed[row.id] and 3 or (value >= target and 2 or 1)
                list[#list + 1] = { id = row.id, state = state, progress = state == 3 and target or value }
            end
        end
        return list
    end

    local function skinList()
        local list = {}
        for _, skin in pairs(carrier().skins) do list[#list + 1] = api.copy(skin) end
        return list
    end

    local function reply(name, extra)
        api.markDirty()
        local result = extra or {}
        result.roleCarrierObj = record()
        ok(name, result)
        ok("ProtoID_AddCarrierTaskList", { taskList = taskList() })
        api.pushOpen()   -- the last form opens the Mecha Warehouse, level 240 the levels above it
    end

    function H.ProtoID_PGRoleCarrierList()
        ok("ProtoID_PGRoleCarrierList", { roleCarrierObj = record(), taskList = taskList(),
            roleCarrierSkinList = skinList() })
    end

    local function raise(field, wanted, max)
        local me = carrier()
        me[field] = math.max(me[field], math.min(tonumber(wanted) or (me[field] + 1), max))
    end

    api.carrierRecord = function() return record() end

    function H.ProtoID_CarrierLevelUp(p)
        raise("level", p.level, CarrierModel.GetCarrierMaxLevel())
        api.event("carrierUp")
        reply("ProtoID_CarrierLevelUp")
    end

    function H.ProtoID_CarrierUpSmallGrade(p)
        local me = carrier()
        local ex = ConfigMgr.Get(ConfigData.BaseCarrierUpgradeEx)
        local max = ex:GetMaxById(me.level) or 0
        if me.smallGrade >= max and me.level < CarrierModel.GetCarrierMaxLevel()
            and ex:GetById(1000000 + (me.level + 1) * 100) then
            me.level, me.smallGrade = me.level + 1, 0
        else
            raise("smallGrade", p.smallGrade, max)
        end
        api.event("carrierUp")
        reply("ProtoID_CarrierUpSmallGrade")
    end

    function H.ProtoID_CarrierUpStar(p)
        local rows = ConfigMgr.Get(ConfigData.BaseCarrierStar)
        raise("star", p.star, rows:GetCount())
        reply("ProtoID_CarrierUpStar")
    end

    function H.ProtoID_CarrierGemUpLv(p)
        local me = carrier()
        local rawMax = CarrierModel.GetCarrier_GemMaxLevel() or 0
        local max = rawMax % 10000
        if max == 0 then max = rawMax end
        raise("gemLv", me.gemLv + (tonumber(p.num) or 1), max)
        reply("ProtoID_CarrierGemUpLv")
    end

    -- the Vehicle Cauldron, to the next 50th level
    function api.steppers.cauldron()
        local me = carrier()
        local most = CarrierModel.GetCarrier_GemMaxLevel() or 0
        if most % 10000 > 0 then most = most % 10000 end
        local mark = api.nextMark(me.gemLv, 50, most)
        return mark and { to = "Lv." .. mark, go = function() H.ProtoID_CarrierGemUpLv({ num = mark - me.gemLv }) end }
    end

    function H.ProtoID_CarrierUpTransformRank(p)
        local rows = ConfigMgr.Get(ConfigData.BaseCarrierTransform)
        raise("transformRank", p.transformRank, rows:GetCount())
        reply("ProtoID_CarrierUpTransformRank")
    end

    -- The three tabs of the mecha page, each to its next milestone and no further than the last level of the game:
    -- levels in tens (above 240 they are the extended levels, which start with no small grade), modification to the
    -- next step of the mecha's grade, stars in fives.
    local function open(system)
        return RoleSystemOpenModel.CheckSystemOpenByType(RoleSystemOpenModel.BaseSystemType[system], false, false)
    end

    function api.steppers.carrierLevel()
        local me = carrier()
        local normal, last = CarrierModel.GetCarrierMaxLevel(), 0
        local ex = ConfigMgr.Get(ConfigData.BaseCarrierUpgradeEx)
        if open("CarrierUpLevelExtend") then last = ex:GetByIndex(ex:GetCount()).lv end
        local extended = me.level >= normal
        local mark = api.nextMark(me.level, 10, extended and math.max(last, normal) or normal)
        return mark and { to = "Lv." .. mark, go = function()
            if not extended then return H.ProtoID_CarrierLevelUp({ level = mark }) end
            me.level, me.smallGrade = mark, 0
            api.event("carrierUp")
            reply("ProtoID_CarrierUpSmallGrade")
        end }
    end

    function api.steppers.carrierMod()
        local me, ranks = carrier(), CarrierModel.GetCarrierTransformConfig()
        if not open("CarrierTransform") then return nil end
        local mark = me.transformRank + 1
        while ranks[mark] and ranks[mark].load ~= 0 do mark = mark + 1 end
        if not ranks[mark] then mark = #ranks end
        return mark > me.transformRank and { to = "Mod " .. mark, go = function()
            H.ProtoID_CarrierUpTransformRank({ transformRank = mark })
        end } or nil
    end

    function api.steppers.carrierStar()
        if not open("CarrierUpStar") then return nil end
        local mark = api.nextMark(carrier().star, 5, ConfigMgr.Get(ConfigData.BaseCarrierStar):GetCount())
        return mark and { to = "Bintang " .. mark, go = function() H.ProtoID_CarrierUpStar({ star = mark }) end }
    end

    function H.ProtoID_UpCarrierEvolveRank(p)
        local rank = tonumber(p.evolveRank) or 0
        local evolve = CarrierModel.GetCarrierCfgByEvolveRank(rank)
        if evolve and evolve.id then carrier().evolveRank = rank end
        reply("ProtoID_UpCarrierEvolveRank")
    end

    function H.ProtoID_AddCarrierTaskList()
        ok("ProtoID_AddCarrierTaskList", { taskList = taskList() })
    end
    function H.ProtoID_PushCarrierEvolveTaskInfo()
        ok("ProtoID_AddCarrierTaskList", { taskList = taskList() })
    end

    function H.ProtoID_DrawCarrierEvolveTaskReward(p)
        local me = carrier()
        local row = cfg("BaseCarrierEvolveTask", tonumber(p.baseId))
        local value, target = 0, 1
        if row then value, target = progress(row.condition) end
        if not row or me.claimed[row.id] or value < target then
            send("ProtoID_DrawCarrierEvolveTaskReward", 0, { msg = "tugas belum selesai" })
            return
        end
        me.claimed[row.id] = true
        local rewards = api.giftRewards(row.reward)
        api.grant(rewards)
        api.markDirty()
        -- no new list here: the open page keeps the one it has and would miss every later claim
        ok("ProtoID_DrawCarrierEvolveTaskReward", { roleCarrierObj = record(),
            task = { id = row.id, state = 3, progress = target }, rewardList = rewards })
        for _, t in ipairs(taskList()) do
            if t.state ~= 3 then return end
        end
        if me.taskGroup < 4 then
            me.taskGroup = me.taskGroup + 1
            reply("ProtoID_NotifyRoleCarrierList")
        end
    end

    ---- skins (mecha coins are unlimited)
    local function skin(skinId)
        local me = carrier()
        me.skins[skinId] = me.skins[skinId] or { id = skinId, lv = 1, partId = 0, partStatus = 0 }
        return me.skins[skinId]
    end

    function H.ProtoID_BuyCarrierSkin(p)
        local row = cfg("BaseCarrierSkin", tonumber(p.skinId))
        if not row then send("ProtoID_BuyCarrierSkin", 0, { msg = "skin tidak dikenal" }) return end
        local bought = skin(row.id)
        api.markDirty()
        ok("ProtoID_BuyCarrierSkin", { roleCarrierSkin = api.copy(bought) })
    end

    function H.ProtoID_CarrierSkinWear(p)
        local id = tonumber(p.skinId) or 0
        carrier().skinId = carrier().skins[id] and id or 0
        reply("ProtoID_CarrierSkinWear")
    end

    function H.ProtoID_BuyCarrierSkinPart(p)
        local row = cfg("BaseCarrierSkin", tonumber(p.skinId))
        if not row then send("ProtoID_BuyCarrierSkinPart", 0, { msg = "skin tidak dikenal" }) return end
        local owned = skin(row.id)
        owned.partId = row.partsId
        api.markDirty()
        ok("ProtoID_BuyCarrierSkinPart", { roleCarrierSkin = api.copy(owned) })
    end

    function H.ProtoID_CarrierSkinPartWear(p)
        local id = tonumber(p.skinId)
        local owned = id and carrier().skins[id]
        if not owned then
            send("ProtoID_CarrierSkinPartWear", 0, { msg = "skin belum dimiliki" })
            return
        end
        owned.partStatus = tonumber(p.partStatus) or 0
        reply("ProtoID_CarrierSkinPartWear", { roleCarrierSkin = api.copy(owned) })
    end

    function H.ProtoID_CarrierSkinTaskList() ok("ProtoID_CarrierSkinTaskList", { taskList = {} }) end
    function H.ProtoID_CarrierSkinPartActivityInfo()
        ok("ProtoID_CarrierSkinPartActivityInfo", { activityIds = {}, activityCarrierSkinShops = {},
            serverActivityCarrierSkinShopInfos = {} })
    end

    -- the evolution page asks for nothing: it shows the tasks the client last heard of
    local function patchPage()
        local page = require(uiTable.WndCarrierEvolutionMain.script)
        local init, tap = page.InitValue, page.CarClick
        function page:InitValue(...)
            DataMgr.Get(CarrierData):SetCarrierTask(taskList())
            return init(self, ...)
        end
        function page:CarClick(index, ...)
            -- a form that was only looked at would ignore the tap that takes it
            local form = self.CarInfo[index]
            if form and index == carrier().evolveRank + 1 and carrier().carPoint >= form.pointUnlock then
                self.EvolutionLevel = 0
            end
            return tap(self, index, ...)
        end
    end

    -- at login the team is not there yet, and the vehicle gets most of its numbers from the team: the phone is told
    -- again once the team is loaded, and whenever the power changes
    local complete          -- the phone has numbers that count the team
    local sentAs
    function api.pushVehicle()
        if not formationReady() then return end
        local r = record()
        local key = table.concat({ r.atk, r.def, r.hp, r.power }, " ")
        complete = true
        if key == sentAs then return end
        sentAs = key
        ok("ProtoID_NotifyRoleCarrierList", { roleCarrierObj = r })
    end
    function api.vehicleTick()
        if complete then return end
        api.pushVehicle()
        if complete then api.markDirty() end        -- the power on the top bar counts the vehicle
    end

    local patched
    api.onEnterGame[#api.onEnterGame + 1] = function()
        complete, sentAs = false, nil
        carrier().carPoint = allPoints()
        ok("ProtoID_NotifyRoleCarrierList", { roleCarrierObj = record() })
        ok("ProtoID_AddCarrierTaskList", { taskList = taskList() })
        if patched then return end
        patched = true
        local good, why = pcall(patchPage)
        if not good then api.olog("evolution page failed: " .. tostring(why)) end
    end
end
