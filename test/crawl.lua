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

local ZERO = { EndTime = true, GetSelectItemId = true, GetSelectedIndex = true, GetChildIndex = true, ChildIndexToItemIndex = true, ItemIndexToChildIndex = true,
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
            for i = 0, math.min(v, LIVE and 12 or 6) - 1 do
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
            events[#events + 1] = { window = CURRENT, owner = OWNER, fn = b, self = c, label = name, target = target, event = ev }
        end
    end
    if ZERO[method] then return 0 end
    if method == "IsPlaying" or method == "Equals" then return false end
    if method == "GetSelection" or method == "GetChildren" then
        return setmetatable({}, { __index = { ToTable = function(list) return list end } })
    end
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
            for name, again in src:gmatch("self%.([%a_][%w_]*)%s*=%s*self%.([%a_][%w_]*)[:%.%s]") do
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

-- computed properties: "local _get = tolua.initget(Class)  _get.name = function(self) ... end"
tolua.initget = function(cls)
    if not rawget(cls, "__getters") then rawset(cls, "__getters", {}) end
    return rawget(cls, "__getters")
end
tolua.getpeer = function(obj) return obj end
StartCoroutine = function(fn)
    local good, err = xpcall(fn, debug.traceback)
    if not good then record("coroutine", err) end
    return 1
end
StopCoroutine = function() end
WaitForSeconds = function() end

local function newInstance(cls, name, script)
    local state = stateNames(script)
    local inst = {}
    setmetatable(inst, { __index = function(t, k)
        local v = classLookup(cls, k)
        if v ~= nil then return v end
        local getters = classLookup(cls, "__getters")
        if getters and getters[k] then return getters[k](t) end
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

local function fire(ev, item)
    if dangerous(ev.label) then return end
    local ctx = Mock("ctx")
    local target = ev.target or Mock("sender")
    local items = rawget(target, "__items")
    rawset(ctx, "sender", target)
    rawset(ctx, "data", item or ev.event == "onClickItem" and items and items[1] or Mock("item"))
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

---------------------------------------------------------------- live windows
-- live() keeps windows open like the phone does (see uiwindmanage.lua and windowbase.lua): ShowWind runs the window at
-- once, animations and tweens call back, and children whose name is a component class get that class.
-- Opening a window that is already open only changes its data; the three windows hidden last are kept, older ones are
-- thrown away and built again. Returns the table of shown windows.
function live()
    local shown = {}
    ENDLESS_TIMERS = true
    local function later(fn, ...)
        local args, n = { ... }, select("#", ...)
        fgui.add_timer(0, 1, function() fn(unpack(args, 1, n)) end, {})
    end
    LIVE = true
    -- the same child, controller or list item every time it is asked for
    local function kid(parent, key, make)
        local kids = rawget(parent, "__kids")
        if not kids then kids = {} rawset(parent, "__kids", kids) end
        if kids[key] == nil then kids[key] = make() end
        return kids[key]
    end
    local CACHED = { GetChild = true, GetController = true, GetTransition = true, GetChildAt = true, GetControllerAt = true }
    local POINTS = { LocalToGlobal = true, GlobalToLocal = true, LocalToRoot = true, RootToLocal = true, TransformPoint = true }
    -- the shared tab bar (ComTabSelectedMenu): a tab opens its page when it is chosen by the window or by the player
    local function chooseTab(bar, index)
        local tab = rawget(bar, "__tabs")[index]
        if not tab then return end
        if tab.systemType and not RoleSystemOpenModel.CheckSystemOpenByType(tab.systemType, true) then return end
        if tab.checkClick and not tab.checkClick(index) then return end
        if type(tab.clickChkFun) == "function" and not tab.clickChkFun(tab.iTag) then return end
        rawset(bar, "__tab", index)
        if tab.clickFun then tab.clickFun(tab.iTag or 0) end
    end
    local function tabOf(bar, tag)
        for i, tab in ipairs(rawget(bar, "__tabs") or {}) do if tab.iTag == tag then return i end end
    end
    local plainCall = mockMT.__call
    mockMT.__call = function(t, a, b, c, d)
        local name = rawget(t, "__name")
        local method = name:match("([%w_]+)$")
        if isMock(a) and method == "CreateMenu" then
            local open, closed = {}, {}
            for i, tab in ipairs(b or {}) do
                tab.sort = tab.sort or i
                local good = not tab.systemType or RoleSystemOpenModel.CheckSystemOpenByType(tab.systemType, false, nil, { tab.RedPointId })
                if good and tab.chkFun then good = tab.chkFun(tab.iTag) end
                local list = good and open or closed
                list[#list + 1] = tab
            end
            table.sort(open, function(x, y) return x.sort < y.sort end)
            table.sort(closed, function(x, y) return x.sort < y.sort end)
            for _, tab in ipairs(closed) do open[#open + 1] = tab end
            rawset(a, "__tabs", open)
            for i, tab in ipairs(open) do
                if i <= 14 then
                    events[#events + 1] = { window = CURRENT, owner = OWNER, label = name .. ".tab" .. i, event = "onClick",
                        fn = function() if rawget(a, "__tabs") == open then chooseTab(a, i) end end }
                end
            end
            if (tonumber(c) or 0) > 0 then chooseTab(a, c) end
            return
        end
        if isMock(a) and rawget(a, "__tabs") then
            if method == "SelectByTag" then local i = tabOf(a, b) if i then chooseTab(a, i) end return end
            if method == "SelectByIndex" then chooseTab(a, b) return end
            if method == "GetSelectItemId" then return rawget(a, "__tab") or 0 end
        end
        if CACHED[method] and type(a) == "table" and b ~= nil then
            local items = method == "GetChildAt" and rawget(a, "__items")
            if items and items[b + 1] then return items[b + 1] end
            if method == "GetChild" and type(b) == "string" and not isMock(a) then
                local own = a[b]
                if type(own) == "table" then return own end
            end
            return kid(a, method .. ":" .. tostring(b), function()
                local made = Mock(name .. "(" .. tostring(b) .. ")")
                rawset(made, "__parent", a)
                return made
            end)
        end
        if type(b) == "table" and not isMock(b) and type(rawget(b, "completeFunc")) == "function" then
            local done = b.completeFunc
            later(function() done(Mock("go")) end)
        end
        if method == "SetSelectedIndex" and isMock(a) then rawset(a, "selectedIndex", b) return end
        if POINTS[method] then return Vector2.New(0, 0) end
        if method == "Play" then
            local ani = rawget(t, "__parent")
            if ani then rawset(ani, "playing", true) end
            later(function() if ani then rawset(ani, "playing", false) end end)
            for _, fn in ipairs({ b or false, c or false, d or false }) do
                if type(fn) == "function" then later(fn) end
            end
        end
        return plainCall(t, a, b, c)
    end
    TweenUtils = setmetatable({
        OnComplete = function(_, fn, owner) if type(fn) == "function" then later(fn, owner) end end,
        TweenFloat = function(_, to, _, onUpdate)
            if type(onUpdate) == "function" then later(onUpdate, to) end
            return Mock("tween")
        end,
    }, { __index = function() return function() return Mock("tween") end end })
    DoTweenUtils.SeqInsertEvent = function(_, _, fn) later(fn) end

    local plainIndex = mockMT.__index
    mockMT.__index = function(t, k)
        if k == "playing" then return false end
        if k == "numChildren" and rawget(t, "__items") then return #rawget(t, "__items") end
        if type(k) == "string" and k:match("^iTag") then return 0 end
        if type(plainIndex) == "function" then return plainIndex(t, k) end
        return plainIndex[k]
    end
    typeof = function(kind) return kind or Mock("type") end
    -- the scene the maps hang from
    local plainFind = UnityEngine.GameObject.Find
    UnityEngine.GameObject.Find = function(name) return name == "EnvironmentRoot" and Mock("EnvironmentRoot") or plainFind(name) end
    -- models and maps finish loading
    rawset(ResManager.ResourceMgrEx.Instance, "InstantiateAsync", function(_, _, done)
        if type(done) == "function" then later(function() done(Mock("go")) end) end
        return Mock("handle")
    end)

    local RenderBase = require("Battle.Render.RenderBase")
    local plainEvent = RenderBase.RenderGOEvent
    RenderBase.RenderGOEvent = function(render, done, ...)
        if type(done) == "function" then later(function() done(Mock("go")) end) return end
        return plainEvent(render, done, ...)
    end

    UIWindManage.LoadComPackge = function(_, done) if type(done) == "function" then later(done) end end

    -- components placed inside a window by the art package
    local function childClass(name)
        local cls = type(name) == "string" and rawget(_G, name)
        if type(cls) == "table" and not isMock(cls) and rawget(cls, "Extend") then return cls end
    end
    local function newWindow(name, cls, info)
        local inst = newInstance(cls, name, info.script)
        local inherited = getmetatable(inst).__index
        getmetatable(inst).__index = function(t, k)
            local child = childClass(k)
            if child and classLookup(cls, k) == nil then
                local made = newComponent(child, k, uiTable[k] and uiTable[k].script or scriptFor(k))
                rawset(t, k, made)
                return made
            end
            return inherited(t, k)
        end
        rawset(inst, "Init", function(self) if self.OnInit then self:OnInit() end end)
        rawset(inst, "Popup", function() end)
        rawset(inst, "x", 0)
        rawset(inst, "y", 0)
        local ctor = classLookup(cls, "ctor")
        if ctor then ctor(inst) end
        return inst
    end

    local hidden, order = {}, {}
    local function call(inst, method, ...)
        local fn = inst[method]
        if type(fn) == "function" then fn(inst, ...) end
    end
    local function guarded(what, fn)
        local good, err = xpcall(fn, debug.traceback)
        if not good then print("FAIL " .. what .. "\n" .. tostring(err)) end
    end
    local function unhide(name)
        local inst = hidden[name]
        hidden[name] = nil
        for i = #order, 1, -1 do if order[i] == name then table.remove(order, i) end end
        return inst
    end
    local function drop(name, inst)
        guarded("close " .. name, function()
            for _, method in ipairs({ "CloseHandleFun", "unBindEvent", "unRegisterEvent" }) do call(inst, method) end
        end)
    end
    local function show(name, param, after)
        name = (OfflineRedirect or {})[name] or name
        if (OfflineBlockedWindows or {})[name] then print("FAIL " .. name .. " is blocked by the mod") return end
        if SKIP[name] then return end
        local cls, info = classFor(name)
        if not cls then print("FAIL no window " .. tostring(name)) return end
        local outer = OWNER
        OWNER = name
        guarded("open " .. name, function()
            local inst = shown[name]
            local again = inst ~= nil
            inst = inst or unhide(name)
            if not inst then
                inst = newWindow(name, cls, info)
                inst:InitWind(name, info.pkgName, info.pkgResName, info.itemId)
            end
            inst.data = param or {}
            shown[name] = inst
            if not again then
                for _, method in ipairs({ "OnShown", "OnShownRegisterEvent", "AddRedPoint", "AddSystemOpen" }) do
                    call(inst, method)
                end
            end
            if type(after) == "function" then after(inst) end
        end)
        OWNER = outer
    end
    local function hide(name)
        local inst = shown[name]
        if not inst then return end
        shown[name] = nil
        guarded("hide " .. name, function() call(inst, "OnHide2") call(inst, "OnHide") end)
        if UIWindManage.HideNeedBroadCast and UIWindManage.HideNeedBroadCast[name] then
            WindEvent.Broadcast(UIWindManage.EVENT_WINDOW_HIDE_COMPLETE, name)
        end
        if shown[name] then return end
        hidden[name] = inst
        order[#order + 1] = name
        while #order > 3 do local old = order[1] drop(old, unhide(old)) end
    end
    UIWindManage.ShowWind = function(name, param, _, after) show(name, param, after) end
    UIWindManage.CreatWind = function(name, _, param, _, after) show(name, param, after) end
    UIWindManage.PopupShowWind = function(name, _, _, param, after) show(name, param, after) end
    UIWindManage.HideWind = hide
    UIWindManage.CloseWind = function(name)
        local inst = shown[name] or hidden[name]
        hide(name)
        if inst then
            unhide(name)
            drop(name, inst)
        end
    end
    UIWindManage.IsShowWind = function(name) return shown[name] ~= nil end
    UIWindManage.GetWind = function(name) return shown[name] or hidden[name] end
    return shown
end

---------------------------------------------------------------- live crawl
-- Opens windows the way live() does and presses everything: buttons, and every item (tabs too) of every filled list.
-- What a press adds is pressed next, before the following item. Goes on with the windows that opened, each up to
-- `repeats` times, with the parameters the game gave.
function crawlLive(roots, limit, repeats, prepare)
    local shown = live()
    local liveShow = {}
    OPENED = {}
    local function note(name, param, from)
        name = (OfflineRedirect or {})[name] or name
        if type(name) ~= "string" or SKIP[name] or (OfflineBlockedWindows or {})[name] then return end
        if (seen[name] or 0) >= (repeats or 2) then return end
        seen[name] = (seen[name] or 0) + 1
        queue[#queue + 1] = { name = name, param = param, from = from or CURRENT }
    end
    for name, at in pairs({ ShowWind = 1, CreatWind = 2, PopupShowWind = 3 }) do
        liveShow[name] = UIWindManage[name]
        UIWindManage[name] = function(...)
            note((...), (select(at + 1, ...)))
            OPENED[(OfflineRedirect or {})[(...)] or (...)] = (select(at + 1, ...)) or false
            return liveShow[name](...)
        end
    end
    local plainPrint = print
    print = function(...)
        local text = tostring((...))
        if text:find("is blocked by the mod") then return
        elseif text:sub(1, 5) == "FAIL " then
            record("window", text:find("\n") and text:gsub("^FAIL [^\n]*\n", "") or text)
        else plainPrint(...) end
    end
    local function settle(what)
        local good, err = xpcall(function() frames(6) end, debug.traceback)
        if not good then record("after " .. what, err) end
    end
    local budget, entry
    local pressed = {}
    local pressFrom
    local function hiddenOnScreen(target)
        for _ = 1, 6 do
            if type(target) ~= "table" then return false end
            if rawget(target, "visible") == false or rawget(target, "enabled") == false or rawget(target, "touchable") == false then return true end
            target = rawget(target, "__parent")
        end
    end
    local function describe(param)
        if type(param) ~= "table" then return "" end
        local parts = {}
        for k, v in pairs(param) do
            parts[#parts + 1] = tostring(k) .. "=" .. (type(v) == "table" and "{}" or tostring(v):sub(1, 30))
        end
        table.sort(parts)
        return "(" .. table.concat(parts, ",") .. ")"
    end
    local function pressOne(ev, item)
        if budget <= 0 then return end
        budget = budget - 1
        local owner, stay = ev.owner or entry.name, {}
        if not shown[owner] then
            local param = owner == entry.name and entry.param or OPENED[owner] or nil
            liveShow.ShowWind(owner, param)
            settle("open")
        end
        for other in pairs(shown) do stay[other] = true end
        local before = #events + 1
        OWNER = owner
        fire(ev, item)
        pressFrom(before)
        for other in pairs(shown) do
            if not stay[other] and other ~= "WndMainUI" then UIWindManage.HideWind(other) end
        end
        OWNER = entry.name
    end
    function pressFrom(first)
        for i = first, #events do
            local ev = events[i]
            if ev.fn and not ev.done and not hiddenOnScreen(ev.target) then
                ev.done = true
                -- lists that render again register their buttons again
                pressed[ev.label] = (pressed[ev.label] or 0) + 1
                if pressed[ev.label] > 12 then ev.event = nil end
                if TRACE then
                    local it = ev.target and rawget(ev.target, "__items")
                    io.write("EV ", entry.name, " > ", ev.label, " ", tostring(ev.event), " items=", tostring(it and #it), "\n")
                end
                if ev.event == nil then
                    ev.fn = nil
                elseif ev.event == "onClickItem" then
                    local items = ev.target and rawget(ev.target, "__items")
                    for at = 1, items and math.min(#items, 12) or 0 do
                        if items[at] then pressOne(ev, items[at]) end
                    end
                else pressOne(ev) end
            end
        end
    end
    local function visit()
        CURRENT, budget = entry.name .. describe(entry.param) .. " from " .. entry.from:match("^[%w_]*"), entry.name == "WndMainUI" and 4000 or 300
        opened = opened + 1
        pressed = {}
        local first = #events + 1
        liveShow.ShowWind(entry.name, entry.param)
        settle("open")
        local function pressAll(except)
            pressed = {}
            for i = first, #events do
                if events[i].label:find("^" .. entry.name) then events[i].done = events[i].label:find(except) end
            end
            pressFrom(first)
        end
        if not prepare or not prepare(entry, shown[entry.name], pressAll) then pressFrom(first) end
        CURRENT = CURRENT .. " closing"
        for other in pairs(shown) do UIWindManage.HideWind(other) end
        for j = #events, first, -1 do events[j] = nil end
    end
    for _, root in ipairs(roots) do
        if type(root) == "table" then note(root[1], root[2], "root") else note(root, nil, "root") end
    end
    local i = 1
    while i <= #queue and i <= (limit or 400) do
        entry = queue[i]
        visit()
        i = i + 1
    end
    print = plainPrint
    local names = {}
    for name in pairs(OPENED) do names[#names + 1] = name end
    table.sort(names)
    OPENED_NAMES = names
end
