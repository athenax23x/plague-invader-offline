-- Walks through the game on the strict user interface (phone_ui.lua): logs in, then presses everything that is drawn
-- and can be touched on the main menu and on every window that opens from it, and reports each script error once.
-- usage: phone.lua [new|mid|max] [menu|jumps|WindowName] [limit]
-- mid is an account in the middle of the game, max one with every hero, item and toy
PHONE = true
dofile("lib.lua")
ENDLESS_TIMERS = true
local kind, part, limit = arg[1] or "new", arg[2] or "menu", tonumber(arg[3]) or 400
math.randomseed(1)
local Server = package.loaded["Offline/Server"]
local CS = PhoneState

---------------------------------------------------------------- errors, each once
local where, errors, order = "login", {}, {}
local function record(text)
    text = tostring(text)
    local head = text:match("^[^\n]*"):gsub("^ERROR in [^:]+: ", ""):gsub("^lua error: ", ""):sub(1, 260)
    if errors[head] then errors[head].n = errors[head].n + 1 return end
    errors[head] = { object = head:find("does not exist") and PHONE_MISSING, where = where, trace = text, n = 1 }
    order[#order + 1] = head
end
Util.LogError = function(text) LOGS[#LOGS + 1] = "E " .. tostring(text) end
local seenLogs = 0
local function settle(n)
    local good, err = xpcall(function() frames(n or 4) end, debug.traceback)
    if not good then record(err) end
    for i = seenLogs + 1, #LOGS do
        -- the mod writes its own lines through the same channel; only its errors count
        local mod, text = LOGS[i]:match("^E .-%[OFFLINE%] ()(.*)$")
        text = mod and LOGS[i]:sub(mod) or LOGS[i]:match("^E (.*)$")
        if text and (not mod or text:find("^ERROR in") or text:find("^lua error") or text:find("failed") or text:find("^cannot ")) then
            record(text)
        end
    end
    seenLogs = #LOGS
    for i = 1, #PHONE_LOG do record(PHONE_LOG[i]) PHONE_LOG[i] = nil end
end
local function try(what, fn, ...)
    local args, n = { ... }, select("#", ...)
    local good, err = xpcall(function() return fn(unpack(args, 1, n)) end, debug.traceback)
    if not good then record(err) end
    return good
end

---------------------------------------------------------------- windows that open
local queue, seen, opened = {}, {}, {}
local SKIP = { WndGM = true, WndLogin = true, WndLoginMain = true, WndTestUI = true, WndUpdate = true, WndReconnect = true,
    WndMaskMain = true, WndFloatTips = true, WndTouchEffectMain = true, WndResLoading = true, WndMainUI = true, WndLoading = true }
local function describe(data)
    if type(data) ~= "table" then return "" end
    local parts = {}
    for k, v in pairs(data) do if type(v) ~= "table" and type(v) ~= "function" then parts[#parts + 1] = tostring(k) .. "=" .. tostring(v):sub(1, 24) end end
    table.sort(parts)
    return table.concat(parts, ",")
end
local function note(name, data)
    name = (OfflineRedirect or {})[name] or name
    if SKIP[name] or (OfflineBlockedWindows or {})[name] or (seen[name] or 0) >= (name == "WndHeroMain" and part == "heroes" and 8 or 2) then return end
    local key = name .. "(" .. describe(data) .. ")"
    if seen[key] then return end
    seen[key], seen[name] = true, (seen[name] or 0) + 1
    queue[#queue + 1] = { name = name, data = data, from = where }
end
for name, at in pairs({ ShowWind = 1, PopupShowWind = 3 }) do
    local original = UIWindManage[name]
    UIWindManage[name] = function(...)
        note((...), (select(at + 1, ...)))
        return original(...)
    end
end

---------------------------------------------------------------- pressing
local DANGER = { "logout", "quit", "exit", "reboot", "language", "relogin", "switchaccount", "restart" }
local function dangerous(label)
    label = label:lower()
    for _, word in ipairs(DANGER) do if label:find(word) then return true end end
end
local function windowOf(name)
    local wnd = UIWindManage.GetWind(name) or UIWindManage.GetPopupWind(name)
    return wnd and CS[wnd].parent and wnd
end
local menuPage      -- the page of the main menu being walked
local function targets(wnd, pressed)
    local list = {}
    local function walk(o, path)
        local s = CS[o]
        if s.disposed or not PhoneDrawn(o) or o.touchable == false or o.enabled == false then return end
        local click = s.props.onClick
        if click and #CS[click].calls > 0 and not pressed[path] then list[#list + 1] = { path = path, o = o, event = "onClick" } end
        local items = s.props.onClickItem
        local listens = items and #CS[items].calls > 0
        for i, kid in ipairs(s.kids) do
            local name = kid.name
            local step = path .. "/" .. (name ~= "" and name or "#") .. (s.class.name == "GList" and "[" .. i .. "]" or "")
            if s.class.name ~= "GList" or i <= (menuPage and 40 or 5) then
                if listens and not pressed[step .. "*"] and PhoneDrawn(kid) then
                    list[#list + 1] = { path = step .. "*", o = o, event = "onClickItem", item = kid, at = i - 1 }
                end
                walk(kid, step)
            end
        end
    end
    walk(wnd, "")
    return list
end
local function closeOthers(keep)
    for i = GRoot.inst.numChildren - 1, 0, -1 do
        local top = math.min(i, GRoot.inst.numChildren - 1)
        local wnd = top >= 0 and GRoot.inst:GetChildAt(top)
        local name = wnd and wnd.name
        if name and name ~= keep and name ~= "WndMainUI" and name ~= "WndMaskMain" and name ~= "WndTouchEffectMain" then
            if UIWindManage.IsShowWind(name) then try("close", UIWindManage.HideWind, name) end
            if CS[wnd].parent then try("close", wnd.RemoveFromParent, wnd) end
        end
    end
end
local presses = 0
local function fire(target)
    try("press", function()
        if target.event == "onClickItem" then target.o.selectedIndex = target.at end
        PhoneFire(target.o, target.event, target.item)
    end)
end
local function pressAll(name, data, budget, before)
    local pressed, reopened, tabs = {}, 0, {}
    while budget > 0 do
        local wnd = windowOf(name)
        if not wnd then
            if name == "WndMainUI" or reopened >= 60 then break end
            reopened = reopened + 1
            UIWindManage.ShowWind(name, data)
            settle(6)
            wnd = windowOf(name)
            if not wnd then break end
        end
        if before then before(wnd) end
        local list = targets(wnd, pressed)
        local target = list[1]
        -- nothing left on what is shown: go back to a tab that had more, until none has
        while not target and tabs[1] do
            local tab = tabs[1]
            wnd = windowOf(name)
            if not wnd then break end
            for _, t in ipairs(targets(wnd, {})) do if t.path == tab then target = t break end end
            if target then
                fire(target)
                settle(5)
                wnd = windowOf(name)
                target = wnd and targets(wnd, pressed)[1]
            end
            if not target then table.remove(tabs, 1) end
        end
        if not target then
            if not windowOf(name) and #tabs > 0 and name ~= "WndMainUI" and reopened < 60 then target = "reopen" else break end
        end
        if target ~= "reopen" then
        pressed[target.path] = true
        budget, presses = budget - 1, presses + 1
        if not dangerous(target.path) then
            where = name .. target.path
            if TRACE then io.write("PRESS ", where, "\n") end
            local had = {}
            for _, t in ipairs(list) do had[t.path] = true end
            fire(target)
            settle(5)
            closeOthers(name)
            settle(1)
            wnd = windowOf(name)
            for _, t in ipairs(wnd and targets(wnd, pressed) or {}) do
                if not had[t.path] then tabs[#tabs + 1] = target.path break end
            end
        end
        end
    end
end

---------------------------------------------------------------- run
login(function(S)
    if kind == "new" then return end
    if kind == "max" then S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    else S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 14, 9, 80 end
    S.readSystems = { [1000] = true, [1600] = true }
    S.carrier = { level = 60, star = 20, evolveRank = 1, smallGrade = 0, transformRank = 3, gemLv = 0, skinId = 0,
        carPoint = 3, taskGroup = 1, claimed = { [10002] = true }, skins = {} }
end)
settle(20)
if kind ~= "new" then
    local items, gifts, had = ConfigMgr.Get(ConfigData.BaseItem), {}, {}
    for i = 1, items:GetCount() do
        local row = items:GetByIndex(i)
        if row and not had[row.id] then had[row.id] = true gifts[#gifts + 1] = { a = row.id, b = kind == "max" and row.type ~= ITEM_TYPE.Hero and 30 or 3 } end
    end
    where = "collection"
    try("collection", Server.Api.grant, gifts)
end
settle(60)
where = "WndMainUI"
TRACE = os.getenv("TRACE")
if part == "menu" then
    -- page by page: a press may lead to another page, so the page is chosen again before each one
    for page = 1, 5 do
        menuPage = page
        pressAll("WndMainUI", nil, 200, function(wnd)
            if wnd.curSelectIndex ~= page then try("page " .. page, wnd.SetMenuClick, wnd, page) settle(6) closeOthers() end
        end)
    end
    menuPage = nil
elseif part == "heroes" then
    -- the pages of grown heroes: two of every camp
    local list, camps = {}, {}
    for _, h in pairs(Server.Data().heroes) do
        -- the highest star this hero can have
        for star = kind == "max" and 13 or 6, h.star, -1 do
            local built = HeroEntity.New()
            if pcall(built.CreatMaxById, built, h.baseId, { star = star, lv = 60, onlyId = h.id, noAttr = true }) and built.raw and built.raw.baseId then
                h.star = star
                break
            end
        end
        h.lv = kind == "max" and 240 or 60
        list[#list + 1] = Server.Api.heroRecord(h)
    end
    Server.Api.ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = list })
    settle(5)
    local main = UIWindManage.GetWind("WndMainUI")
    main:SetMenuClick(4)
    settle(10)
    local all = main.curWind.heroEntityList
    local toys, given = {}, 0
    for id in pairs((Server.Data().gear or {}).toy or {}) do toys[#toys + 1] = id end
    table.sort(toys)
    local function nextToy() given = given + 1 return toys[given] end
    for i, entity in ipairs(all) do
        local camp = entity:GetCfg().camp
        if (camps[camp] or 0) < 2 then
            camps[camp] = (camps[camp] or 0) + 1
            local id = entity:Id()
            for _, name in ipairs({ "RuneDressOneKey", "EquipDressOneKey" }) do
                where = name
                try(name, Server.Api.H["ProtoID_" .. name], { heroId = id })
            end
            local toy = nextToy()
            if toy then try("ToyWear", Server.Api.H.ProtoID_ToyWear, { id = toy, heroId = id }) end
            settle(3)
            note("WndHeroMain", { heroEntity = entity, heroEntityList = all, showIndex = i, showType = COM_HERO_TYPE.Hero })
        end
    end
elseif part == "jumps" then
    -- the shortcuts the game's tables use
    local tables = (os.getenv("PI_WORK") or "../work") .. "/cfg/assets/code/luaframework/lua/configs/luatxt"
    local scripts = (os.getenv("PI_WORK") or "../work") .. "/lua/lua"
    for line in io.popen("grep -rhoE '\"(All|Main)#[A-Za-z_]+[A-Za-z0-9_#]*[A-Za-z0-9_]\"' " .. tables .. " " .. scripts .. " | sort -u"):lines() do
        where = "jump " .. line
        try("jump", function() HandlerJumpTo:JumpFunction(line:sub(2, -2)) end)
        settle(8)
        closeOthers()
        settle(2)
    end
else
    note(part)
end
local i, alone = 1, {}
while i <= #queue and i <= limit do
    local entry = queue[i]
    where = "open " .. entry.name .. "(" .. describe(entry.data) .. ") from " .. entry.from:sub(1, 120)
    -- it opened from its button before; one that needs that window underneath cannot be opened alone
    local before = #order
    try("open", UIWindManage.ShowWind, entry.name, entry.data)
    settle(8)
    if #order > before then
        while #order > before do errors[table.remove(order)] = nil end
        alone[#alone + 1] = entry.name
    else
        opened[#opened + 1] = entry.name
        pressAll(entry.name, entry.data, queue[2] and 160 or 600)
    end
    closeOthers()
    settle(2)
    i = i + 1
end
local known, fresh = {}, 0
for line in io.lines("phone_known.txt") do if line ~= "" and line:sub(1, 1) ~= "#" then known[#known + 1] = line end end
for n, head in ipairs(order) do
    local e, expected = errors[head], false
    local text = head .. (e.object and " (" .. e.object .. ")" or "")
    for _, part in ipairs(known) do expected = expected or text:find(part, 1, true) ~= nil end
    if not expected then fresh = fresh + 1 end
    print(string.format("%s[%d] x%d %s\n    at %s", expected and "known " or "FAIL ", n, e.n, text, e.where))
end
print("windows " .. #opened .. ", presses " .. presses .. ", errors " .. #order .. ", new " .. fresh .. ", not without their parent: " .. table.concat(alone, " "))
print((#opened >= 100 and presses >= 900 or part ~= "menu" and part ~= "jumps") and "ok   the walk got around" or "FAIL the walk ended early")
local out = io.open("errors.txt", "w")
for n, head in ipairs(order) do out:write("=== [", n, "] ", errors[head].where, "\n", errors[head].trace, "\n") end
out:close()
local f = io.open("opened.txt", "w")
for _, entry in ipairs(queue) do f:write(entry.name, "\n") end
f:close()
