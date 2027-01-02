-- Ordinary and Senior Turntable (systems 86 and 87): 12-slot prize wheel with refresh and luck bar.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local SLOTS = 12
    local MAX_LUCK = 200
    local REFRESH_SECONDS = 7200
    local OPEN_DAY = 9999            -- the last day of the rows meant for old accounts; this server is older than any row allows

    local function state(kind)
        local S = api.save()
        S.turnable = S.turnable or {}
        if not S.turnable[kind] then
            S.turnable[kind] = { pool = {}, rareHit = {}, normalHit = {}, luck = 0, resetAt = 0, rareReset = 0,
                giftIds = 0, spins = 0 }
        end
        return S.turnable[kind]
    end

    local poolTable
    local function slotsFor(kind)
        if not poolTable then
            poolTable = {}
            local t = ConfigMgr.Get(ConfigData.BaseTurntableReward)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                local from, to = tostring(r and r.openDay):match("(%d+)#(%d+)")
                local now = not from or OPEN_DAY >= tonumber(from) and OPEN_DAY <= tonumber(to)
                if r and now and r.itemId and r.itemId > 0 and cfg("BaseItem", r.itemId) then
                    local slot = math.floor((r.id % 10000) / 100)
                    if slot >= 1 and slot <= SLOTS then
                        poolTable[r.type] = poolTable[r.type] or {}
                        poolTable[r.type][slot] = poolTable[r.type][slot] or {}
                        table.insert(poolTable[r.type][slot], r)
                    end
                end
            end
        end
        return poolTable[kind] or {}
    end

    local function rollPool(kind)
        local bySlot, out = slotsFor(kind), {}
        for slot = 1, SLOTS do
            local candidates = bySlot[slot]
            if candidates and #candidates > 0 then
                local pick = candidates[math.random(#candidates)]
                out[slot] = pick.id
            end
        end
        return out
    end

    local function ensurePool(kind, w)
        if not w.pool or #w.pool < SLOTS then
            w.pool = rollPool(kind)
            w.rareHit, w.normalHit, w.rareReset, w.giftIds = {}, {}, 0, 0
            api.markDirty()
        end
    end

    local function costRow(kind)
        return cfg("BaseTurntableCost", kind)
    end

    local function record(kind)
        local w = state(kind)
        ensurePool(kind, w)
        return {
            id = kind,
            turntablePools = table.concat(w.pool, ","),
            rareIds = table.concat(w.rareHit or {}, ","),
            normalIds = table.concat(w.normalHit or {}, ","),
            luckNum = w.luck or 0,
            turntableResetTime = (w.resetAt or 0) * 1000,
            rareReset = w.rareReset or 0,
            giftIds = w.giftIds or 0,
        }
    end

    local function contains(list, id)
        for _, v in ipairs(list) do if v == id then return true end end
        return false
    end

    local function pickPrize(w)
        local candidates, total = {}, 0
        for _, id in ipairs(w.pool) do
            local r = cfg("BaseTurntableReward", id)
            if r and not (r.rare == 1 and contains(w.rareHit, id)) then
                local weight = math.max(tonumber(r.weightdes) or tonumber(r.weight) or 100, 1)
                candidates[#candidates + 1] = { row = r, weight = weight }
                total = total + weight
            end
        end
        if total <= 0 then return nil end
        local roll = math.random(total)
        for _, c in ipairs(candidates) do
            roll = roll - c.weight
            if roll <= 0 then return c.row end
        end
        return candidates[#candidates].row
    end

    function H.ProtoID_TurntableInfo(p)
        local kind = tonumber(p.type)
        if kind ~= 1 and kind ~= 2 then
            return send("ProtoID_TurntableInfo", 0, { msg = "tidak bisa" })
        end
        ok("ProtoID_TurntableInfo", { roleTurntable = record(kind) })
    end

    function H.ProtoID_RefreshTurntable(p)
        local kind = tonumber(p.type)
        local cost = costRow(kind)
        if (kind ~= 1 and kind ~= 2) or not cost then
            return send("ProtoID_RefreshTurntable", 0, { msg = "tidak bisa" })
        end
        local w = state(kind)
        local now = os.time()
        if (w.resetAt or 0) > now then
            api.pay(MONEY_TYPE.Diamond, cost.resetCost or 50)
        end
        w.pool = rollPool(kind)
        w.rareHit, w.normalHit, w.rareReset, w.giftIds = {}, {}, 0, 0
        w.resetAt = now + REFRESH_SECONDS
        api.markDirty()
        ok("ProtoID_RefreshTurntable", { roleTurntable = record(kind) })
    end

    function H.ProtoID_Turntable(p)
        local kind = tonumber(p.type)
        local countType = tonumber(p.countType) or 1
        local cost = costRow(kind)
        if (kind ~= 1 and kind ~= 2) or not cost then
            return send("ProtoID_Turntable", 0, { msg = "tidak bisa" })
        end
        local spins = countType == 2 and 10 or 1
        local item = countType == 2 and cost.tenCostItem or cost.signCostItem
        local need = countType == 2 and cost.tenCostCount or cost.signCostCount
        if not api.pay(item, need) then
            return send("ProtoID_Turntable", 0, { msg = "tiket kurang" })
        end
        local w = state(kind)
        ensurePool(kind, w)
        w.normalHit, w.rareReset = {}, 0
        local rewards = {}
        for _ = 1, spins do
            local r = pickPrize(w)
            if not r then break end
            rewards[#rewards + 1] = { a = r.itemId, b = r.itemCount }
            w.normalHit[#w.normalHit + 1] = r.id
            if r.rare == 1 then
                if not contains(w.rareHit, r.id) then w.rareHit[#w.rareHit + 1] = r.id end
            end
            w.spins = (w.spins or 0) + 1
            w.luck = (w.luck or 0) + 1
            if w.luck >= MAX_LUCK then
                w.luck, w.giftIds = 0, 1
                for _, r in ipairs(api.giftRewards(cost.prize)) do rewards[#rewards + 1] = r end   -- the one in the middle of the wheel
            end
        end
        -- every big prize won: a new wheel, which the game says in the reward window
        local left = 0
        for _, id in ipairs(w.pool) do
            if cfg("BaseTurntableReward", id).rare == 1 and not contains(w.rareHit, id) then left = left + 1 end
        end
        if left == 0 then w.pool, w.rareHit, w.rareReset = rollPool(kind), {}, 1 end
        api.grant(rewards)
        api.event("draw", spins)
        api.markDirty()
        ok("ProtoID_Turntable", { roleTurntable = record(kind), rewards = rewards })
    end

    function H.ProtoID_TurntableCountReward()
        ok("ProtoID_TurntableCountReward", { rewards = {} })
    end

    ---------------------------------------------------------------- the way there: the city's Airship building
    local SYSTEM, KIND = RoleSystemOpenModel.BaseSystemType, TurnableModel.TurnableType
    local chances = TurnableModel.GetTbProbabilityByType
    function TurnableModel.GetTbProbabilityByType(...)
        local real = ServerData.GetOpenDay
        ServerData.GetOpenDay = function() return OPEN_DAY end
        local good, list = pcall(chances, ...)
        ServerData.GetOpenDay = real
        return good and list or {}
    end
    api.onEnterGame[#api.onEnterGame + 1] = function()   -- the key of the second wheel never got a name; a row refuses to be written the usual way
        rawset(cfg("BaseItem", MONEY_TYPE.TurnableSenior), "name", "Senior Fortune Key")
        rawset(cfg("BaseItem", MONEY_TYPE.TurnableSenior), "desc", "Can be used for Senior Spin; 10 keys can be used to perform a Draw x10.")
    end
    local ORDINARY, SENIOR = 1, 4                        -- tabs of the window; 2 and 3 are the game's own other ones
    api.building(BUILD_TYPE.Airship, { system = SYSTEM.OrdinaryTurnable * 100, window = "WndTurntableMain", name = "Spin" })

    api.patchWindows({
        -- the game took both wheels out of the tabs of their window, and moved the choice between them off the screen
        spinTabs = function()
            local window = require(uiTable.WndTurntableMain.script)
            local create, show = window.CreateItem, ComTurntable.OnShown
            function window:InitMenu()
                self.tMenu = {}
                local function tab(tag, name, system, icon)
                    if not RoleSystemOpenModel.CheckSystemOpenByType(system, false, false) then return end
                    self.tMenu[#self.tMenu + 1] = { iTag = tag, name = name, sort = #self.tMenu + 1, systemType = system, menuIcon = icon,
                        clickFun = function(pressed) self:OnListMenuClick(pressed) end }
                end
                tab(ORDINARY, L(500422), SYSTEM.OrdinaryTurnable, MENU_ICON_TYPE.TreasureSeek)
                tab(SENIOR, "Senior " .. L(500422), SYSTEM.SeniorTurnable, MENU_ICON_TYPE.TreasureSeek)
                tab(2, L(800040), SYSTEM.CatchEggShow, MENU_ICON_TYPE.TreasureSeek)
                tab(3, L(422100), SYSTEM.MonsterFactory, MENU_ICON_TYPE.MonsterFactory)
                self.List_Menu:CreateMenu(self.tMenu, -1)
            end
            -- one page draws both wheels
            function window:CreateItem(done)
                local tag = self.nCurType
                if tag ~= ORDINARY and tag ~= SENIOR then return create(self, done) end
                self.nCurType = ORDINARY
                create(self, function(page)
                    self.nCurType = tag
                    page.spinKind = tag == SENIOR and KIND.Senior or KIND.Ordinary
                    done(page)
                end)
            end
            function ComTurntable:OnShown()
                show(self)
                local senior = self.spinKind == KIND.Senior
                self.ComMoneyMain:InitInfo({ senior and MONEY_TYPE.TurnableSenior or MONEY_TYPE.TurnableOrdinary, MONEY_TYPE.Diamond })
                self.Text_Title.text = (senior and "Senior " or "") .. L(500422)
                if senior then RedPointSys:RemoveChildItem(self.btnExtractTen, RedPointIds.ComTurnableType) end   -- counts the other keys
                self:OnMenuClick(self.spinKind)
            end
        end,
    })
end
