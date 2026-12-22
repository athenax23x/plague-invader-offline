-- Titan Core / Carrier Nuclear (system 185): grid info, draw, putBag/putPlate, move, merge, destroy, UI smoke.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local Server = package.loaded["Offline/Server"]
local S = Server.Data()
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- 1. System 185 unlocked
check("system 185 not in PENDING", not Server.PENDING[18500], Server.PENDING[18500])

local nd = DataMgr.Get(CarrierNuclearData)
step("open time", function() HandlerCarrierNuclear.SendTitanCoreOpenTime() end)
step("core info", function() HandlerCarrierNuclear.SendGetTitanCoreInfo() end)
step("effective", function() HandlerCarrierNuclear.SendCoreEffectiveList() end)
check("board and bag have 60 cells", #nd:GetNuclearGrid(0) == 60 and #nd:GetNuclearGrid(1) == 60,
    #nd:GetNuclearGrid(0) .. "/" .. #nd:GetNuclearGrid(1))

-- 2. Draw a Titan Core
step("draw core", function() HandlerCarrierNuclear.SendTitanCorePrizeDraw(30010101) end)
local boardCores = nd:GetNuclearItemData(0)
local first
for _, c in pairs(boardCores) do first = c break end
check("draw placed a core on board", first ~= nil, first)
local eff = first and nd:GetCurActivityList()[first.type]
check("effective core has numeric power", eff and eff[1] and type(eff[1].power) == "number", eff and eff[1] and eff[1].power)

-- 3. Move core to bag and back to board
if first then
    step("put bag", function() HandlerCarrierNuclear.SendTitanCorePutBag(first.id) end)
    check("core moved to bag", nd:GetNuclearItemData(1)[first.id] ~= nil)
    step("put plate", function() HandlerCarrierNuclear.SendTitanCorePutPlate(first.id) end)
    check("core moved back to board", nd:GetNuclearItemData(0)[first.id] ~= nil)
end

-- 4. Unlock next cell
step("unlock board cell", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_TitanCoreUnlock, "type", 0) end)
check("cell 12 unlocked", nd:CheckIsUnlock(0, 12) == true, nd:GetNuclearGrid(0)[13].state)

-- 5. Merge two identical level-1 type-1 cores into level 2
S.nuclear = nil
step("reset core info", function() HandlerCarrierNuclear.SendGetTitanCoreInfo() end)
local lv1 = ConfigMgr.Get(ConfigData.BaseCoreLv):GetById(6010101)
local c1 = { id = 1, position = 0, cellId = 0, cellType = 1, type = 1, lv = 1, coreLvId = lv1.id, exp = 0 }
local c2 = { id = 2, position = 0, cellId = 1, cellType = 1, type = 1, lv = 1, coreLvId = lv1.id, exp = 0 }
S.nuclear.nextId = 3
S.nuclear.cores[1], S.nuclear.cores[2] = c1, c2
S.nuclear[0][1].state, S.nuclear[0][1].coreId = 2, 1
S.nuclear[0][2].state, S.nuclear[0][2].coreId = 2, 2
step("sync cores", function() HandlerCarrierNuclear.SendGetTitanCoreInfo() end)
step("merge cores", function() HandlerCarrierNuclear.SendTitanCoreLevelUp(1, 2, 0) end)
check("merged core is lv 2 and consumed core deleted",
    S.nuclear.cores[1] and S.nuclear.cores[1].lv == 2 and S.nuclear.cores[2] == nil,
    S.nuclear.cores[1] and S.nuclear.cores[1].lv)

-- 6. Move core 1 from cell 0 to cell 2
step("move core", function() HandlerCarrierNuclear.SendTitanCoreMove(0, { [2] = 1 }) end)
check("core moved to cell 2", S.nuclear.cores[1].cellId == 2 and S.nuclear[0][3].coreId == 1, S.nuclear.cores[1].cellId)

-- 7. Destroy core 1 grants decompose rewards
step("destroy core", function() HandlerCarrierNuclear.SendTitanCoreDestroy(1) end)
check("core destroyed and cell freed", S.nuclear.cores[1] == nil and S.nuclear[0][3].state == 1, S.nuclear[0][3].state)

-- 8. Live UI smoke test
local shown = live()
open("WndCarrierNuclear")
check("WndCarrierNuclear opened", shown.WndCarrierNuclear ~= nil)
if shown.WndCarrierNuclear then UIWindManage.HideWind("WndCarrierNuclear") end

report("carrier_nuclear")
