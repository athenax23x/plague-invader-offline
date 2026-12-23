-- Core items left in the bag by Build 6 become Titan Cores at login, before the client has its grids. The client learns
-- of them with ProtoID_GetTitanCoreInfo; a single push that comes earlier found no cell and stopped its handler.
-- "early" plays a role whose Titan Cores are still locked, so that the client has no grids for the whole session.
local EARLY = arg and arg[1] == "early"
dofile("crawl.lua")
local CORE = 61001                                        -- "Lv. 1 Guardian Core"
if EARLY then package.loaded["Offline/Server"].LOCKED[18500] = true end
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = EARLY and 3 or 100, EARLY and 1 or 10, EARLY and 20 or 150
    S.items[CORE], S.nuclear = 2, nil
end)
live()
frames(40)
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local data = DataMgr.Get(CarrierNuclearData)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. " (" .. tostring(value) .. ")") end
local function size(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
local function clientCores() return size(data.coreInfoList[0]) + size(data.coreInfoList[1]) end
-- what went wrong inside the client's own handlers is only in the log
local function troubles()
    local f, n = io.open("data/offline_log.txt"), 0
    for line in f:lines() do if line:find("carriernucleardata", 1, true) then n = n + 1 end end
    f:close()
    return n
end
-- every core of the server is known to the client, on the same cells of the same grid
local function same()
    for id, c in pairs(S.nuclear.cores) do
        local seen = data.coreInfoList[c.position][id]
        if not seen or seen.lv ~= c.lv or seen.cellId ~= c.cellId then return false end
    end
    for pos = 0, 1 do
        for i, cell in ipairs(S.nuclear[pos]) do
            local seen = data:GetNuclearGrid(pos)[i]
            if not seen or seen.state ~= cell.state or seen.coreId ~= cell.coreId then return false end
        end
    end
    return clientCores() == size(S.nuclear.cores)
end
local grids = next(data.coreGrid) ~= nil

check("the waiting cores are on the board", size(S.nuclear.cores) == 2 and not S.items[CORE], size(S.nuclear.cores))
check("login leaves no error in the client", troubles() == 0, troubles())
check(EARLY and "the client has no grids yet" or "the client has its grids", grids == not EARLY, grids)
if not EARLY then check("the client shows the same cores", same(), clientCores()) end

-- one more while playing
step("a core is won", function() api.grant({ { a = CORE, b = 1 } }) end)
check("it is on the board", size(S.nuclear.cores) == 3, size(S.nuclear.cores))
check("no error in the client", troubles() == 0, troubles())
if EARLY then
    check("nothing half known", clientCores() == 0, clientCores())
    step("Titan Cores open", function()
        S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150
        api.pushOpen()
        HandlerCarrierNuclear.SendGetTitanCoreInfo()
    end)
end
check("the client shows the same cores", same(), clientCores())

-- the info is asked for and a core is won before it arrives: whatever comes first, none is lost or counted twice
step("info on its way", function()
    data:Clear()
    HandlerCarrierNuclear.SendGetTitanCoreInfo()
    api.grant({ { a = CORE, b = 1 } })
end)
check("a core won right after asking", same() and clientCores() == 4, clientCores())
step("the other way round", function()
    data:Clear()
    api.grant({ { a = CORE, b = 1 } })
    HandlerCarrierNuclear.SendGetTitanCoreInfo()
end)
check("a core won right before asking", same() and clientCores() == 5, clientCores())

-- login again while the client still holds its grids
S.items[CORE] = 2
step("login again", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_EnterGame) end)
step("info", function() HandlerCarrierNuclear.SendGetTitanCoreInfo() end)
check("settled once", size(S.nuclear.cores) == 7 and not S.items[CORE] and same(), size(S.nuclear.cores) .. "/" .. clientCores())
check("still no error in the client", troubles() == 0, troubles())
report("core_login")
