-- Opens game windows with the real scripts, renders list items and presses every
-- button, then reports Lua errors and requests the offline server did not answer.
dofile("lib.lua")

local SP = os.getenv("PI_WORK") or "../work"
local mockMT = MockMT

---------------------------------------------------------------- UI-like mocks
local NUM = { width = 1000, height = 640, x = 0, y = 0, selectedIndex = 0, value = 0, max = 100, min = 0,
    numChildren = 0, numControllers = 0, numTransitions = 0, scaleX = 1, scaleY = 1, alpha = 1, posX = 0,
    posY = 0, percX = 0, percY = 0, sortingOrder = 1, itemCount = 0, frame = 0, currentPage = 0,
    contentWidth = 1000, contentHeight = 640, viewWidth = 1000, viewHeight = 640, sourceWidth = 100,
    sourceHeight = 100, rotation = 0, fillAmount = 0, contentScaleFactor = 1, pageCount = 0 }
local STR = { text = "", title = "", icon = "", url = "", selectedPage = "", titleColor = "" }
local BOOL = { visible = true, touchable = true, enabled = true, grayed = false, isShowing = true,
    selected = false, isDisposed = false, playing = false, modal = false }

local CURRENT = "boot"
local events = {}
local errors, errorOrder = {}, {}
local function record(kind, msg)
    msg = tostring(msg)
    local first = msg:match("^[^\n]*") or msg
    if first:find("stack overflow") then first = "stack overflow" end
    if not errors[first] then
        errors[first] = { window = CURRENT, kind = kind, trace = msg }
        errorOrder[#errorOrder + 1] = first
    end
end

function isMockValue(v) return type(v) == "table" and getmetatable(v) == mockMT end

local ZERO = { GetSelectItemId = true, GetSelectedIndex = true, GetChildIndex = true, ChildIndexToItemIndex = true, ItemIndexToChildIndex = true,
    GetChildCount = true, GetCount = true }
local oldIndex, oldCall = mockMT.__index, mockMT.__call
mockMT.__index = function(t, k)
    if k == "numItems" then return rawget(t, "__numItems") or 0 end
    if NUM[k] then return NUM[k] end
    if STR[k] then return STR[k] end
    if BOOL[k] ~= nil then return BOOL[k] end
    local v = oldIndex(t, k)
    if isMockValue(v) and not rawget(v, "__parent") then rawset(v, "__parent", t) end
    return v
end
mockMT.__newindex = function(t, k, v)
    if k == "numItems" then
        rawset(t, "__numItems", v)
        local render = rawget(t, "itemRenderer")
        if render and type(v) == "number" then
            local items = {}
            rawset(t, "__items", items)
            for i = 0, math.min(v, 6) - 1 do
                items[i + 1] = Mock("item")
                local good, err = xpcall(function() render(i, items[i + 1]) end, debug.traceback)
                if not good then record("list item", err) break end
            end
        end
        return
    end
    rawset(t, k, v)
end
mockMT.__call = function(t, a, b, c)
    local name = rawget(t, "__name")
    local method = name:match("([%w_]+)$")
    if (method == "Set" or method == "Add") and type(b) == "function" then
        local ev = name:match("%.(on[%w]+)%.[%w]+$")
        if ev == "onClick" or ev == "onClickItem" or ev == "onChanged" then
            local target = rawget(t, "__parent")
            target = target and rawget(target, "__parent")
            events[#events + 1] = { window = CURRENT, fn = b, self = c, label = name, target = target, event = ev }
        end
    end
    if ZERO[method] then return 0 end
    if method == "IsPlaying" then return false end
    if method == "GetSelection" or method == "GetChildren" then return {} end
    return oldCall(t)
end

---------------------------------------------------------------- windows and components
WindowBase.GetDeviceScreenInfo = function() return false, 0 end
local instances = {}
local function isMock(v) return type(v) == "table" and getmetatable(v) == mockMT end

local function classLookup(cls, k)
    local c, guard = cls, 0
    while type(c) == "table" and not isMock(c) and guard < 10 do
        local v = rawget(c, k)
        if v ~= nil then return v end
        c = getmetatable(c)
        guard = guard + 1
    end
    return nil
end

local sources = {}
local function stateNamesOf(path, into)
    if not sources[path] then
        local names = {}
        local f = io.open(path, "rb")
        if f then
            local src = f:read("*a")
            for name in src:gmatch("self%.([%a_][%w_]*)%s*=[^=]") do names[name] = true end
            -- "self.x = self.x:GetChild(..)" rebinds a child component, it is not a state field
            for name, again in src:gmatch("self%.([%a_][%w_]*)%s*=%s*self%.([%a_][%w_]*)[:%.]") do
                if name == again then names[name] = nil end
            end
            f:close()
        end
        sources[path] = names
    end
    for k in pairs(sources[path]) do into[k] = true end
end

local scriptIndex = {}
for line in io.popen("find " .. SP .. "/lua/lua -name '*.txt'"):lines() do
    scriptIndex[line:sub(#SP + 10):lower():gsub("%.lua%.txt$", "")] = line
end
local function stateNames(script)
    local names = {}
    stateNamesOf(SP .. "/lua/lua/windowbase.lua.txt", names)
    local path = scriptIndex[tostring(script):lower():gsub("%.lua$", "")]
    if path then stateNamesOf(path, names) end
    return names
end

local function newInstance(cls, name, script)
    local state = stateNames(script)
    local inst = {}
    setmetatable(inst, { __index = function(t, k)
        local v = classLookup(cls, k)
        if v ~= nil then return v end
        if type(k) ~= "string" or state[k] then return nil end
        if k == "numItems" then return 0 end
        if NUM[k] then return NUM[k] end
        if STR[k] then return STR[k] end
        if BOOL[k] ~= nil then return BOOL[k] end
        local m = Mock(name .. "." .. k)
        rawset(t, k, m)
        return m
    end })
    rawset(inst, "EventDelegates", {})
    rawset(inst, "vars", {})
    return inst
end

local componentByItem = {}
local function findInfo(pkg, item)
    if not next(componentByItem) then
        for name, info in pairs(uiTable) do
            componentByItem[tostring(info.pkgName) .. "/" .. tostring(info.itemId)] = name
        end
    end
    return componentByItem[tostring(pkg) .. "/" .. tostring(item)]
end

local function scriptFor(name)
    local want = "/" .. name:lower()
    for key in pairs(scriptIndex) do
        if ("/" .. key):sub(-#want) == want then return key end
    end
    return name
end

local function classFor(name)
    local info = uiTable[name]
    if not info then
        local cls = rawget(_G, name)
        if type(cls) == "table" and not isMock(cls) then return cls, { script = scriptFor(name) } end
        return nil
    end
    local good, cls = xpcall(function() return require(info.script) end, debug.traceback)
    if not good then record("load " .. name, cls) return nil end
    if type(cls) ~= "table" then cls = rawget(_G, name) end
    if type(cls) ~= "table" or isMock(cls) then return nil end
    return cls, info
end

local function newComponent(cls, name, script)
    local inst = newInstance(cls, name, script)
    local ctor = classLookup(cls, "ctor")
    if ctor then
        local good, err = xpcall(function() ctor(inst, inst) end, debug.traceback)
        if not good then record("component ctor " .. name, err) end
    end
    return inst
end

local building = {}
local function componentFromPackage(pkg, item)
    local name = findInfo(pkg, item)
    if not name or (building[name] or 0) > 1 then return Mock("obj") end
    local cls, info = classFor(name)
    if not cls or not rawget(cls, "Extend") then return Mock("obj") end
    building[name] = (building[name] or 0) + 1
    local inst = newComponent(cls, name, info.script)
    building[name] = building[name] - 1
    return inst
end

local function patchExtension(cls)
    cls.New = function()
        for name, v in pairs(_G) do
            if v == cls then return newComponent(cls, name, uiTable[name] and uiTable[name].script or scriptFor(name)) end
        end
        return componentFromPackage(cls._packageName, cls._itemId)
    end
end
local realExtension = fgui.extension_class
fgui.extension_class = function(...)
    local cls = realExtension(...)
    patchExtension(cls)
    return cls
end
for _, v in pairs(_G) do
    if type(v) == "table" and not isMock(v) and rawget(v, "Extend") and rawget(v, "_packageName") then
        patchExtension(v)
    end
end
UIPackage.CreateObject = function(pkg, item) return componentFromPackage(pkg, item) end

local SKIP = { WndGM = true, WndLogin = true, WndTestUI = true, WndUpdate = true, WndReconnect = true,
    WndMaskMain = true, WndSetting = true, WndResLoading = true }

local queue, seen = {}, {}
local function enqueue(name, param, from)
    if type(name) ~= "string" or SKIP[name] or (OfflineBlockedWindows or {})[name] or (seen[name] or 0) >= 2 then return end
    if seen[name] and type(param) ~= "table" then return end
    seen[name] = (seen[name] or 0) + 1
    queue[#queue + 1] = { name = name, param = param, from = from }
end
for _, fn in ipairs({ "ShowWind", "PopupShowWind", "CreatWind" }) do
    UIWindManage[fn] = function(name, a, b)
        local param = fn == "PopupShowWind" and b or a
        if fn == "PopupShowWind" then param = b end
        enqueue(name, type(param) == "table" and param or nil, CURRENT)
        return nil
    end
end
UIWindManage.HideWind = function() end
UIWindManage.CreateRecursionTips = function(name) enqueue(name or "WndItemInfo", nil, CURRENT); return Mock("tips") end

local missing = {}
local rawLog = OfflineLog
OfflineLog = function(msg)
    msg = tostring(msg)
    local req = msg:match("^not implemented: ([%w_]+)")
    if req then
        missing[req] = missing[req] or CURRENT
    elseif msg:find("lua error:") or msg:find("failed") then
        record("server/event", msg)
    end
    rawLog(msg)
end
local Server = package.loaded["Offline/Server"]
local onRequest = Server.OnRequest
local requested = {}
local nameById = {}
for k, v in pairs(netEventIDs) do nameById[v] = k end
Server.OnRequest = function(id, ...)
    local name = nameById[id] or tostring(id)
    requested[name] = true
    if not (Server.Api and Server.Api.H[name]) then missing[name] = missing[name] or CURRENT end
    return onRequest(id, ...)
end

---------------------------------------------------------------- run
local DANGER = { "logout", "quit", "exit", "reboot", "language", "relogin", "switchaccount", "restart" }
local function dangerous(label)
    label = label:lower()
    for _, word in ipairs(DANGER) do
        if label:find(word) then return true end
    end
    return false
end

local function fire(ev)
    if dangerous(ev.label) then return end
    local ctx = Mock("ctx")
    local target = ev.target or Mock("sender")
    local items = rawget(target, "__items")
    rawset(ctx, "sender", target)
    rawset(ctx, "data", ev.event == "onClickItem" and items and items[1] or Mock("item"))
    local good, err = xpcall(function()
        if ev.self ~= nil then ev.fn(ev.self, ctx) else ev.fn(ctx) end
    end, debug.traceback)
    if not good then record("click " .. ev.label, err) end
    local ok2, err2 = xpcall(function() frames(6) end, debug.traceback)
    if not ok2 then record("after click " .. ev.label, err2) end
end

UIWindManage.GetWind = function(name)
    if instances[name] then return instances[name] end
    local m = Mock(tostring(name))
    rawset(m, "data", {})
    return m
end
local opened = 0
local function openWindow(entry)
    local name = entry.name
    local cls, info = classFor(name)
    if not cls then return end
    CURRENT = name
    opened = opened + 1
    local first = #events + 1
    local inst
    if rawget(cls, "Extend") then
        inst = newComponent(cls, name, info.script)
        inst.data = entry.param
    else
        inst = newInstance(cls, name, info.script)
        local ctor = classLookup(cls, "ctor")
        rawset(inst, "Init", function(self)
            if self.OnInit then self:OnInit() end
        end)
        instances[name] = inst
        local good, err = xpcall(function()
            if ctor then ctor(inst) end
            inst.data = entry.param or {}
            inst:InitWind(name, info.pkgName, info.pkgResName, info.itemId)
            local shown = classLookup(cls, "OnShown")
            if shown then shown(inst) end
        end, debug.traceback)
        if not good then record("open " .. name .. " (from " .. tostring(entry.from) .. ")", err) end
    end
    local good, err = xpcall(function() frames(8) end, debug.traceback)
    if not good then record("after open " .. name, err) end
    local presses, i = 0, first
    while i <= #events and presses < 40 do
        CURRENT = name
        fire(events[i])
        i = i + 1
        presses = presses + 1
    end
    for j = #events, first, -1 do events[j] = nil end
end

local function jumpToAll()
    local names = {}
    for name in pairs(HandlerJumpTo.SecondPanel or {}) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        CURRENT = "jump:" .. name
        local good, err = xpcall(function() HandlerJumpTo:JumpFunction("All#" .. name) end, debug.traceback)
        if not good then record("jump", err) end
        xpcall(function() frames(4) end, debug.traceback)
    end
    print("shortcut targets: " .. #names)
end

function crawlWith(entries, limit)
    for _, e in ipairs(entries) do
        seen[e[1]] = nil
        enqueue(e[1], e[2], "given")
    end
    local i = 1
    while i <= #queue and i <= (limit or 200) do
        openWindow(queue[i])
        i = i + 1
    end
end

function crawl(roots, limit, direct)
    for _, name in ipairs(roots) do enqueue(name, nil, "root") end
    jumpToAll()
    local i = 1
    while i <= #queue and i <= (limit or 2000) do
        openWindow(queue[i])
        i = i + 1
    end
    if direct then
        local names = {}
        for name in pairs(uiTable) do
            if name:find("^Wnd") and not seen[name] then names[#names + 1] = name end
        end
        table.sort(names)
        for _, name in ipairs(names) do enqueue(name, nil, "direct") end
        while i <= #queue do
            openWindow(queue[i])
            i = i + 1
        end
    end
end

function crawlReport(maxTrace)
    print("windows opened: " .. opened)
    local m = {}
    for name, from in pairs(missing) do m[#m + 1] = name:gsub("^ProtoID_", "") .. "@" .. from end
    table.sort(m)
    print("unanswered requests (" .. #m .. "):")
    for i = 1, #m, 6 do print("  " .. table.concat(m, ", ", i, math.min(i + 5, #m))) end
    print("errors: " .. #errorOrder)
    for i, first in ipairs(errorOrder) do
        local e = errors[first]
        print(string.format("[%d] %s | %s | %s", i, e.window, e.kind, first:sub(1, 220)))
        if i <= (maxTrace or 0) then print(e.trace:sub(1, 900)) end
    end
    local out = io.open("errors.txt", "w")
    for i, first in ipairs(errorOrder) do
        out:write("=== [", i, "] ", errors[first].window, " | ", errors[first].kind, "\n", errors[first].trace, "\n")
    end
    out:close()
    print("answered requests: " .. (function() local n = 0 for _ in pairs(requested) do n = n + 1 end return n end)())
end
