-- Live crawl: the main screen, every shortcut, and every window, tab and button that can be reached from there.
-- arguments: early|late, how many windows, how often each, how many traces
dofile("crawl.lua")
if os.getenv("AUDIT") then dofile("audit.lua") end
TRACE = os.getenv("TRACE")
local late = arg[1] ~= "early"
login(function(S)
    math.randomseed(tonumber(arg[5]) or 1)
    if late then S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    else S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 12, 5, 40 end
end)
-- a collection: a few of every hero, gear, toys and one of every item
local A, S = package.loaded["Offline/Server"].Api, package.loaded["Offline/Server"].Data()
if late then
    step("collection", function()
        local heroes, items, gifts, had = ConfigMgr.Get(ConfigData.BaseHero), ConfigMgr.Get(ConfigData.BaseItem), {}, {}
        for i = 1, items:GetCount() do
            local row = items:GetByIndex(i)
            if row and not had[row.id] then had[row.id] = true gifts[#gifts + 1] = { a = row.id, b = 3 } end
        end
        A.grant(gifts)
    end)
end
crawlLive({ "WndMainUI" }, tonumber(arg[2]) or 400, tonumber(arg[3]) or 2, function(entry, wnd, press)
    if entry.name ~= "WndMainUI" or not wnd then return end
    for page = 1, 6 do
        CURRENT = "WndMainUI page " .. page
        local good, err = xpcall(function() wnd:SetMenuClick(page) end, debug.traceback)
        if not good then print("FAIL page " .. page .. "\n" .. err) end
        frames(6)
        press("listMenu")
    end
    -- the shortcuts the game's tables use
    local jumps, n = {}, 0
    local tables = (os.getenv("PI_WORK") or "../work") .. "/cfg/assets/code/luaframework/lua/configs/luatxt"
    local scripts = (os.getenv("PI_WORK") or "../work") .. "/lua/lua"
    for line in io.popen("grep -rhoE '\"(All|Main)#[A-Za-z_]+[A-Za-z0-9_#]*[A-Za-z0-9_]\"' " .. tables .. " " .. scripts .. " | sort -u"):lines() do
        n = n + 1
        CURRENT = "jump " .. line
        local good, err = xpcall(function() HandlerJumpTo:JumpFunction(line:sub(2, -2)) end, debug.traceback)
        if not good then print("FAIL jump " .. line .. "\n" .. err) end
        frames(4)
    end
    io.write("shortcuts: ", n, "\n")
    return true
end)
crawlReport(tonumber(arg[4]) or 0)
io.write("windows: ", table.concat(OPENED_NAMES, " "), "\n")
if auditReport then auditReport() end
