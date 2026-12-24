-- Titan Core / Carrier Nuclear (system 185): 60-cell board and bag grids, draw, merge, move, swap, decompose.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local BOARD, BAG = 0, 1
    local COLS, TOTAL = 6, 60
    local ROWS = TOTAL / COLS

    -- cells that are open from the start; the client counts the bought ones, and their price, from here
    local function openCells(pos)
        local rule = cfg("BaseGameConfig", GameConfigModel.CarrierNuclear)
        return pos == BAG and rule.param3 or rule.param2
    end

    local function newGrid(pos)
        local g = {}
        for i = 0, TOTAL - 1 do
            g[i + 1] = { id = i, state = i < openCells(pos) and 1 or 0, coreId = 0 }
        end
        return g
    end

    local opened         -- the record whose first cells are open already
    local function state()
        local S = api.save()
        if not S.nuclear then
            S.nuclear = { nextId = 1, cores = {}, [BOARD] = newGrid(BOARD), [BAG] = newGrid(BAG) }
        end
        if opened ~= S.nuclear then          -- older saves began with fewer cells
            opened = S.nuclear
            for _, pos in ipairs({ BOARD, BAG }) do
                for i = 1, openCells(pos) do
                    local cell = S.nuclear[pos][i]
                    if cell.state == 0 then cell.state = 1 api.markDirty() end
                end
            end
        end
        return S.nuclear
    end

    local lvCache
    local function coreLvRow(coreType, lv)
        if not lvCache then
            lvCache = {}
            local t = ConfigMgr.Get(ConfigData.BaseCoreLv)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r then
                    lvCache[r.coreType] = lvCache[r.coreType] or {}
                    lvCache[r.coreType][r.coreLv] = r
                end
            end
        end
        return lvCache[coreType] and lvCache[coreType][lv]
    end

    local function holdCells(cellType, cellId)
        if not cellId or cellId < 0 or cellId >= TOTAL then return nil end
        local row, col = math.floor(cellId / COLS), cellId % COLS
        if cellType == 1 then
            return { cellId }
        elseif cellType == 2 then
            if col >= COLS - 1 then return nil end
            return { cellId, cellId + 1 }
        elseif cellType == 3 then
            if row >= ROWS - 1 then return nil end
            return { cellId, cellId + COLS }
        elseif cellType == 4 then
            if col >= COLS - 1 or row >= ROWS - 1 then return nil end
            return { cellId, cellId + 1, cellId + COLS, cellId + COLS + 1 }
        end
        return nil
    end

    local function canPlace(grid, cellType, cellId, ignoreIds)
        local cells = holdCells(cellType, cellId)
        if not cells then return nil end
        for _, id in ipairs(cells) do
            local cell = grid[id + 1]
            if not cell or cell.state == 0 then return nil end
            if cell.state == 2 and not (ignoreIds and ignoreIds[cell.coreId]) then return nil end
        end
        return cells
    end

    local function findSpot(grid, cellType)
        for id = 0, TOTAL - 1 do
            local cells = canPlace(grid, cellType, id)
            if cells then return id, cells end
        end
        return nil
    end

    local function setCells(grid, cells, occupied, coreId)
        local changed = {}
        for _, id in ipairs(cells or {}) do
            local cell = grid[id + 1]
            if cell then
                cell.state = occupied and 2 or 1
                cell.coreId = occupied and coreId or 0
                changed[#changed + 1] = api.copy(cell)
            end
        end
        return changed
    end

    local function clearCoreCells(grid, c)
        local cells = holdCells(c.cellType, c.cellId)
        return setCells(grid, cells, false, 0)
    end

    local function mergeChanges(a, b)
        local seen, out = {}, {}
        for _, list in ipairs({ a, b }) do
            for _, cell in ipairs(list or {}) do
                if not seen[cell.id] then
                    seen[cell.id] = true
                    out[#out + 1] = cell
                end
            end
        end
        return out
    end

    local function corePower(c)
        local row = coreLvRow(c.type, c.lv)
        if not row then return 0 end
        local total = {}
        for _, field in ipairs({ row.heroAttr, row.vehicleAttr }) do
            for id in tostring(field or ""):gmatch("%d+") do api.addAttr(total, tonumber(id)) end
        end
        local power = api.statValues(total).power
        for id in tostring(row.SkillsId or ""):gmatch("%d+") do
            local skill = cfg("BaseSkills", tonumber(id))
            if skill and skill.power then power = power + skill.power end
        end
        return math.floor(power)
    end

    local function coreRecord(c)
        return {
            id = c.id,
            position = c.position,
            cellId = c.cellId,
            cellType = c.cellType,
            type = c.type,
            lv = c.lv,
            coreLvId = c.coreLvId,
            exp = c.exp or 0,
            power = corePower(c),
        }
    end

    local function coreList(n)
        local out = {}
        for _, c in pairs(n.cores) do out[#out + 1] = coreRecord(c) end
        table.sort(out, function(a, b) return a.id < b.id end)
        return out
    end

    local function effectiveList(n)
        local best = {}
        for _, c in pairs(n.cores) do
            if c.position == BOARD then
                if not best[c.type] or c.lv > best[c.type].lv then best[c.type] = c end
            end
        end
        local out = {}
        for _, c in pairs(best) do out[#out + 1] = coreRecord(c) end
        table.sort(out, function(a, b) return a.type < b.type end)
        return out
    end

    -- the heroes get their part of the strongest core of each kind, the vehicle's part is worked out by the game
    local function worn() return effectiveList(api.save().nuclear or { cores = {} }) end       -- opens no cells, so it changes nothing
    api.accountSources[#api.accountSources + 1] = function(total)
        local attr = {}
        for _, c in ipairs(worn()) do
            for id in tostring((coreLvRow(c.type, c.lv) or {}).heroAttr or ""):gmatch("%d+") do api.addAttr(attr, tonumber(id)) end
        end
        if not next(attr) then return end
        local more = AttrEntity.New()
        more.cfg = attr
        more = AttrModel.AttrUpPercentByBuffType(more, RoleBuffModel.BuffType.CarrierNuclearUpPercent)
        for key, value in pairs(more:GetCfg()) do
            if type(value) == "number" and key ~= "id" then total[key] = (total[key] or 0) + value end
        end
    end
    -- the strongest cores also bring skills for the vehicle in a fight
    function api.coreSkills()
        local list = {}
        for _, c in ipairs(worn()) do
            for id in tostring((coreLvRow(c.type, c.lv) or {}).SkillsId or ""):gmatch("%d+") do
                if cfg("BaseSkills", tonumber(id)) then list[#list + 1] = tonumber(id) end
            end
        end
        return list
    end

    local counted           -- the cores the heroes on the phone were worked out with
    local function kinds(list)
        local names = {}
        for i, c in ipairs(list) do names[i] = c.type .. ":" .. c.lv end
        return table.concat(names, " ")
    end
    api.onEnterGame[#api.onEnterGame + 1] = function() counted = kinds(worn()) end

    local function pushEffective(n)
        local list = effectiveList(n)
        ok("ProtoID_CoreEffectiveList", { list = list })
        if counted and counted ~= kinds(list) then
            counted = kinds(list)
            api.refreshHeroes()
        end
    end

    local function parseRewards(str)
        local out = {}
        for item, count in tostring(str or ""):gmatch("(%d+)#(%d+)") do
            out[#out + 1] = { a = tonumber(item), b = tonumber(count) }
        end
        return out
    end

    local function rollCoreType()
        local r = math.random(100)
        local targetQ = r <= 70 and 6 or (r <= 95 and 8 or 10)
        local pool = {}
        local t = ConfigMgr.Get(ConfigData.BaseCoreType)
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            if row and row.quality == targetQ then pool[#pool + 1] = row end
        end
        if #pool == 0 then
            for i = 1, t:GetCount() do
                local row = t:GetByIndex(i)
                if row then pool[#pool + 1] = row end
            end
        end
        return pool[math.random(#pool)]
    end

    -- a new core goes on the board, or into the bag when the board has no place of its shape
    local function spotFor(n, cellType)
        for _, pos in ipairs({ BOARD, BAG }) do
            local cellId, cells = findSpot(n[pos], cellType)
            if cellId then return pos, cellId, cells end
        end
    end

    -- The client fits a single new core into its grids, which it has only after ProtoID_GetTitanCoreInfo. That answer
    -- brings all cores, so one that comes earlier is left to it.
    local add = CarrierNuclearData.AddCarrierNuclear
    function CarrierNuclearData:AddCarrierNuclear(result)
        if next(self:GetNuclearGrid(result.core.position)) then add(self, result) end
    end

    -- quiet: during a login nothing is pushed, the client asks for the info right after it
    local function place(n, lvRow, pos, cellId, cells, quiet)
        local core = { id = n.nextId, position = pos, cellId = cellId, cellType = cfg("BaseCoreType", lvRow.coreType).cellType,
            type = lvRow.coreType, lv = lvRow.coreLv, coreLvId = lvRow.id, exp = 0 }
        n.nextId = n.nextId + 1
        n.cores[core.id] = core
        setCells(n[pos], cells, true, core.id)
        api.markDirty()
        if not quiet then ok("ProtoID_PushCoreUpdate", { core = coreRecord(core) }) end
    end

    -- whether all cores in a list of rewards find a place
    function api.coresFit(rewards)
        local n = state()
        local plan = { [BOARD] = {}, [BAG] = {} }
        for _, pos in ipairs({ BOARD, BAG }) do
            for i, cell in ipairs(n[pos]) do plan[pos][i] = api.copy(cell) end
        end
        for _, r in ipairs(rewards) do
            local base = cfg("BaseItem", r.a)
            local lvRow = base and base.type == ITEM_TYPE.CarrierNuclear and cfg("BaseCoreLv", base.effectValue1)
            for _ = 1, lvRow and math.min(r.b, TOTAL * 2 + 1) or 0 do
                local pos, _, cells = spotFor(plan, cfg("BaseCoreType", lvRow.coreType).cellType)
                if not pos then return false end
                setCells(plan[pos], cells, true, -1)
            end
        end
        return true
    end

    -- "Lv. 1 Guardian Core" and the like are cores, not things to keep in the bag. One without a place waits there.
    local function settle(base, count, quiet)
        local lvRow, n = cfg("BaseCoreLv", base.effectValue1), state()
        for placed = 0, count - 1 do
            local pos, cellId, cells = spotFor(n, cfg("BaseCoreType", lvRow.coreType).cellType)
            if not pos then return count - placed end
            place(n, lvRow, pos, cellId, cells, quiet)
        end
        return 0
    end
    api.grantByType[ITEM_TYPE.CarrierNuclear] = function(base, count)
        local left = settle(base, count)
        if left < count then pushEffective(state()) end
        if left > 0 then api.addItem(base.id, left) end
    end
    -- cores that waited, and those that older versions left in the bag
    api.onEnterGame[#api.onEnterGame + 1] = function()
        local waiting = {}
        for id, count in pairs(api.save().items) do
            local base = count > 0 and cfg("BaseItem", id)
            if base and base.type == ITEM_TYPE.CarrierNuclear then waiting[#waiting + 1] = base end
        end
        for _, base in ipairs(waiting) do
            local count = api.save().items[base.id]
            local left = settle(base, count, true)
            if left < count then api.addItem(base.id, left - count) end
        end
    end

    local function parseMovePairs(raw)
        local out = {}
        if type(raw) == "table" then
            for k, v in pairs(raw) do
                local cellId, coreId = tonumber(k), tonumber(v)
                if cellId and coreId then out[#out + 1] = { coreId = coreId, cellId = cellId } end
            end
        elseif raw ~= nil then
            for id, cell in tostring(raw):gmatch("(%d+)[,:](%d+)") do
                out[#out + 1] = { coreId = tonumber(id), cellId = tonumber(cell) }
            end
        end
        return out
    end

    function H.ProtoID_TitanCoreOpenTime()
        ok("ProtoID_TitanCoreOpenTime", { gdOpenUtc = os.time() - 86400 })
    end

    function H.ProtoID_GetTitanCoreInfo()
        local n = state()
        ok("ProtoID_GetTitanCoreInfo", {
            core = coreList(n),
            corePlates = api.copy(n[BOARD]),
            coreBags = api.copy(n[BAG]),
        })
    end

    function H.ProtoID_CoreEffectiveList()
        pushEffective(state())
    end

    function H.ProtoID_TitanCorePrizeDraw(p)
        local n = state()
        local recruitId = tonumber(p.baseId) or 30010101
        local recruit = cfg("BaseRecruit", recruitId)
        if not recruit or recruit.case ~= 3001 then
            return send("ProtoID_TitanCorePrizeDraw", 0, { msg = "tidak bisa" })
        end
        local typeRow = rollCoreType()
        local lvRow = typeRow and coreLvRow(typeRow.id, 1)
        if not typeRow or not lvRow then
            return send("ProtoID_TitanCorePrizeDraw", 0, { msg = "tidak bisa" })
        end
        local pos, cellId, cells = spotFor(n, typeRow.cellType)
        if not cellId then
            return send("ProtoID_TitanCorePrizeDraw", 1610, { msg = "ruang penuh" })
        end
        if not api.pay(recruit.coinType, recruit.coinNum) then
            return send("ProtoID_TitanCorePrizeDraw", 0, { msg = "bahan kurang" })
        end
        place(n, lvRow, pos, cellId, cells)
        pushEffective(n)
        ok("ProtoID_TitanCorePrizeDraw", {})
    end

    function H.ProtoID_TitanCoreLevelUp(p)
        local n = state()
        local c = n.cores[tonumber(p.coreId)]
        local u = n.cores[tonumber(p.useCoreId)]
        local pos = tonumber(p.position) or (c and c.position) or BOARD
        if not c or not u or c.id == u.id or c.position ~= pos or u.position ~= pos then
            return send("ProtoID_TitanCoreLevelUp", 0, { msg = "tidak bisa" })
        end
        local typeRow = cfg("BaseCoreType", c.type)
        local nextLv = coreLvRow(c.type, c.lv + 1)
        if not typeRow or c.type ~= u.type or c.lv ~= u.lv or c.lv >= (typeRow.maxLevel or 1) or not nextLv then
            return send("ProtoID_TitanCoreLevelUp", 0, { msg = "tidak cocok" })
        end
        local freed = clearCoreCells(n[pos], u)
        n.cores[u.id] = nil
        c.lv = c.lv + 1
        c.coreLvId = nextLv.id
        api.markDirty()
        local payload = {
            position = pos,
            roleTitanCore = coreRecord(c),
            delId = u.id,
        }
        if pos == BOARD then payload.plateList = freed else payload.bagList = freed end
        ok("ProtoID_TitanCoreLevelUp", payload)
        pushEffective(n)
    end

    function H.ProtoID_TitanCoreDestroy(p)
        local n = state()
        local c = n.cores[tonumber(p.id)]
        if not c then return send("ProtoID_TitanCoreDestroy", 0, { msg = "tidak ditemukan" }) end
        local lvRow = coreLvRow(c.type, c.lv)
        local rewards = lvRow and parseRewards(lvRow.decompose) or {}
        local pos = c.position
        local freed = clearCoreCells(n[pos], c)
        n.cores[c.id] = nil
        if #rewards > 0 then api.grant(rewards) end
        api.markDirty()
        ok("ProtoID_TitanCoreDestroy", {
            position = pos,
            coreId = c.id,
            plateList = freed,
            rewardList = rewards,
        })
        pushEffective(n)
    end

    ------------------------------------------------------------ throwing away the purple cores at once
    local PURPLE = 6                                    -- BaseCoreType.quality of the lowest cores

    -- the purple cores that give nothing: the strongest core of each kind on the board is in effect and stays
    local function sparePurple()
        local n, kept, out = state(), {}, {}
        for _, c in ipairs(effectiveList(n)) do kept[c.id] = true end
        for id, c in pairs(n.cores) do
            local kind = cfg("BaseCoreType", c.type)
            if kind and kind.quality == PURPLE and not kept[id] then out[#out + 1] = c end
        end
        table.sort(out, function(a, b) return a.id < b.id end)
        return out
    end

    local function dropSpare()
        local n, spare, total = state(), sparePurple(), {}
        for i, c in ipairs(spare) do
            local row = coreLvRow(c.type, c.lv)
            for _, r in ipairs(row and parseRewards(row.decompose) or {}) do total[r.a] = (total[r.a] or 0) + r.b end
            local freed = clearCoreCells(n[c.position], c)
            n.cores[c.id] = nil
            -- one answer for each core, so the game forgets it; what they gave is shown once, with the last one
            local rewards = {}
            if i == #spare then
                for item, count in pairs(total) do rewards[#rewards + 1] = { a = item, b = count } end
                if #rewards > 0 then api.grant(rewards) end
            end
            ok("ProtoID_TitanCoreDestroy", { position = c.position, coreId = c.id, plateList = freed, rewardList = rewards })
        end
        if #spare > 0 then
            api.markDirty()
            pushEffective(n)
        end
        return #spare
    end

    local function patchDrop()
        local window = require(uiTable.WndCarrierNuclear.script)
        local init = window.DoInit
        function window:DoInit(...)
            init(self, ...)
            self.offlineDrop = api.gameButton(self, "Buang Ungu", 672, 125, 0.48, function()
                local count = #sparePurple()
                if count == 0 then return GlobalFunc.ShowTipWin("Tidak ada core ungu yang bisa dibuang") end
                api.confirm("Buang " .. count .. " core ungu yang tidak Effective? Core Effective tetap dipakai.", function()
                    GlobalFunc.ShowTipWin(dropSpare() .. " core ungu dibuang")
                end)
            end) or false
        end
    end
    api.patchWindows({ coreDrop = patchDrop })

    function H.ProtoID_TitanCoreMove(p)
        local n = state()
        local pos = tonumber(p.position) or BOARD
        local grid = n[pos]
        if not grid then return send("ProtoID_TitanCoreMove", 0, { msg = "tidak bisa" }) end
        local moves = parseMovePairs(p.param)
        if #moves == 0 then return send("ProtoID_TitanCoreMove", 0, { msg = "tidak bisa" }) end
        local moving = {}
        for _, m in ipairs(moves) do
            local c = n.cores[m.coreId]
            if not c or c.position ~= pos then return send("ProtoID_TitanCoreMove", 0, { msg = "tidak bisa" }) end
            moving[c.id] = true
        end
        local targets = {}
        for _, m in ipairs(moves) do
            local c = n.cores[m.coreId]
            local cells = canPlace(grid, c.cellType, m.cellId, moving)
            if not cells then return send("ProtoID_TitanCoreMove", 0, { msg = "posisi tidak valid" }) end
            targets[#targets + 1] = { core = c, cellId = m.cellId, cells = cells }
        end
        local changed = {}
        for _, t in ipairs(targets) do
            changed = mergeChanges(changed, clearCoreCells(grid, t.core))
        end
        local updated = {}
        for _, t in ipairs(targets) do
            t.core.cellId = t.cellId
            changed = mergeChanges(changed, setCells(grid, t.cells, true, t.core.id))
            updated[#updated + 1] = coreRecord(t.core)
        end
        api.markDirty()
        ok("ProtoID_TitanCoreMove", { position = pos, list = changed, roleTitanCores = updated })
    end

    function H.ProtoID_TitanCorePutBag(p)
        local n = state()
        local c = n.cores[tonumber(p.id)]
        if not c or c.position ~= BOARD then return send("ProtoID_TitanCorePutBag", 0, { msg = "tidak ditemukan" }) end
        local cellId, cells = findSpot(n[BAG], c.cellType)
        if not cellId then return send("ProtoID_TitanCorePutBag", 1610, { msg = "tas penuh" }) end
        local boardChanged = clearCoreCells(n[BOARD], c)
        c.position, c.cellId = BAG, cellId
        local bagChanged = setCells(n[BAG], cells, true, c.id)
        api.markDirty()
        ok("ProtoID_TitanCorePutBag", {
            plateList = boardChanged,
            bag = bagChanged,
            core = coreRecord(c),
        })
        pushEffective(n)
    end

    function H.ProtoID_TitanCorePutPlate(p)
        local n = state()
        local c = n.cores[tonumber(p.id)]
        if not c or c.position ~= BAG then return send("ProtoID_TitanCorePutPlate", 0, { msg = "tidak ditemukan" }) end
        local cellId, cells = findSpot(n[BOARD], c.cellType)
        if not cellId then return send("ProtoID_TitanCorePutPlate", 1610, { msg = "papan penuh" }) end
        local bagChanged = clearCoreCells(n[BAG], c)
        c.position, c.cellId = BOARD, cellId
        local boardChanged = setCells(n[BOARD], cells, true, c.id)
        api.markDirty()
        ok("ProtoID_TitanCorePutPlate", {
            corePlates = boardChanged,
            coreBags = bagChanged,
            core = coreRecord(c),
        })
        pushEffective(n)
    end

    local function nextLocked(pos)
        for _, cell in ipairs(state()[pos]) do if cell.state == 0 then return cell end end
    end
    local function unlock(pos)
        local cell = nextLocked(pos)
        if cell then
            cell.state = 1
            api.markDirty()
        end
        ok("ProtoID_TitanCoreUnlock", { type = pos, list = { cell and api.copy(cell) } })
    end

    function H.ProtoID_TitanCoreUnlock(p)
        local pos = tonumber(p.type or p.position) or BOARD
        if pos ~= BOARD and pos ~= BAG then return send("ProtoID_TitanCoreUnlock", 0, { msg = "tidak bisa" }) end
        unlock(pos)
    end

    -- the shop's part of it (ProtoID_ShopBuy); returns what is wrong
    function api.buyCoreCell(bag, coin, price)
        local pos = bag and BAG or BOARD
        if not nextLocked(pos) then return "semua slot sudah terbuka" end
        if not api.pay(coin, price) then return "diamond kurang" end
        unlock(pos)
    end
end
