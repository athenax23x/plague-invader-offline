-- The user interface as it is on the phone, for tests that must not be more forgiving than the phone (see harness.lua).
-- Windows and components are built from the game's own UI packages (ui.lua in the work folder, written by
-- tools/ui_table.py) and run through the game's own fairygui.lua, windowbase.lua and uiwindmanage.lua. An object knows
-- the names of its C# class, what the scripts stored on it and the children of its component; reading anything else,
-- or something that was set to nil, is an error, exactly as in the Lua library of the app.
local SP = os.getenv("PI_WORK") or "../work"
local PACKAGES = dofile(SP .. "/ui.lua")
local MEMBERS = dofile("fgui_members.lua")

---------------------------------------------------------------- plain mocks: numbers and flags the scripts calculate with
local NUM = { width = 1080, height = 2400, x = 0, y = 0, z = 0, selectedIndex = 0, value = 0, numChildren = 0,
    scaleX = 1, scaleY = 1, alpha = 1, percX = 0, percY = 0, posX = 0, posY = 0, frame = 0, frameCount = 60,
    deltaTime = 0.03, time = 100, timeScale = 1, contentWidth = 1080, contentHeight = 2400, viewWidth = 1080,
    viewHeight = 2400, currentPageX = 0, currentPageY = 0, fieldOfView = 60, orthographicSize = 5, Length = 0,
    fontSize = 20, size = 20, childCount = 0, sourceWidth = 100, sourceHeight = 100, touchCount = 0, touchId = 0,
    length = 1, normalizedTime = 0, aspect = 0.45 }
local FLAG = { isDone = true, activeSelf = true, playing = false, isDisposed = false, isLooping = false }
local plainIndex, plainCall = MockMT.__index, MockMT.__call
MockMT.__index = function(t, k)
    if NUM[k] then return NUM[k] end
    if FLAG[k] ~= nil then return FLAG[k] end
    if k == "position" or k == "localPosition" or k == "localScale" or k == "mousePosition" then return Vector3.New(0, 0, 0) end
    if k == "xy" then return Vector2.New(0, 0) end
    return plainIndex(t, k)
end
local EMPTY_LIST = { ToTable = function(list) return list end, Length = 0 }
MockMT.__call = function(t, a, b, ...)
    local method = rawget(t, "__name"):match("([%w_]+)$")
    if method == "IsPlaying" or method == "Equals" or method == "HasNotchInScreen" or method == "CheckChannel" then return false end
    if method == "GetNotchWidth" or method == "GetInstanceID" then return 0 end
    if method == "GetComponentsInChildren" then return setmetatable({}, { __index = EMPTY_LIST }) end
    return plainCall(t, a, b, ...)
end

---------------------------------------------------------------- objects
PHONE_LOG = {}
local GET, SET = {}, {}       -- keys of the property tables of a script class
local CS = setmetatable({}, { __mode = "k" })
local CLASSES = {}            -- name -> { name, base, mt, get, set }
local ObjectMT = {}
local GETTERS, SETTERS = {}, {}

local function words(text)
    local set = {}
    for word in text:gmatch("%S+") do set[word] = true end
    return set
end
for name, m in pairs(MEMBERS) do
    CLASSES[name] = { name = name, base = m[1], methods = words(m[2]), get = words(m[3]), set = words(m[4]), mt = {} }
end
for _, class in pairs(CLASSES) do class.base = CLASSES[class.base] end
local function isObject(o) return type(o) == "table" and CS[o] ~= nil end
PhoneState = CS

local function missing(k, o)
    local s = o and CS[o]
    PHONE_MISSING = s and (s.disposed and "disposed " or "") .. s.class.name .. " " .. (s.source or tostring(s.props.name)) or "a class"
    error("field or property " .. tostring(k) .. " does not exist", 3)
end

ObjectMT.__index = function(o, k)
    local s = CS[o]
    local peer = s.peer
    while type(peer) == "table" do
        local v = rawget(peer, k)
        if v ~= nil then return v end
        local getters = rawget(peer, GET)
        if getters and getters[k] then return getters[k](o) end
        peer = getmetatable(peer)
    end
    local class = s.class
    while class do
        local method = rawget(class.mt, k)
        if method ~= nil then return method end
        if class.get[k] then
            local v = s.props[k]
            if v ~= nil then return v end
            if GETTERS[k] then return GETTERS[k](o, s) end
            if type(k) == "string" and k:match("^on%u") then
                v = PhoneNew("EventListener")
                CS[v].owner, CS[v].event, CS[v].calls = o, k, {}
            elseif NUM[k] then return NUM[k]
            else v = Mock(s.class.name .. "." .. k) end
            s.props[k] = v
            return v
        end
        class = class.base
    end
    missing(k, o)
end
ObjectMT.__newindex = function(o, k, v)
    local s = CS[o]
    local peer = s.peer
    while type(peer) == "table" do
        local setters = rawget(peer, SET)
        if setters and setters[k] then setters[k](o, v) return end
        peer = getmetatable(peer)
    end
    local class = s.class
    while class do
        if class.set[k] then
            if SETTERS[k] then SETTERS[k](o, v, s) else s.props[k] = v end
            return
        end
        class = class.base
    end
    if type(s.peer) ~= "table" then missing(k, o) end
    s.peer[k] = v
end
ObjectMT.__tostring = function(o) return "object:" .. tostring(CS[o].class.name) .. ":" .. tostring(CS[o].props.name) end

local NUMBERS = words("x y z sortingOrder iTag iTagExt iTagSystem rotation rotationX rotationY pivotX pivotY selectedIndex " ..
    "previsousIndex fillAmount frame minWidth maxWidth minHeight maxHeight")
local ONES = words("scaleX scaleY alpha timeScale")
local TEXTS = words("name text title icon url selectedIcon selectedTitle")
local YES = words("visible touchable enabled")
local NO = words("grayed isDisposed selected playing modal isTop draggable dragging focused isVirtual pivotAsAnchor " ..
    "singleLine UBBEnabled opaque hasAnyPopup hasModalWindow modalWaiting")
local NOTHING = words("data parent group root mask treeNode tooltips selectionController linkedPopup relatedController " ..
    "itemRenderer itemProvider")
for k in pairs(NUMBERS) do GETTERS[k] = function() return 0 end end
for k in pairs(ONES) do GETTERS[k] = function() return 1 end end
for k in pairs(TEXTS) do GETTERS[k] = function() return "" end end
for k in pairs(YES) do GETTERS[k] = function() return true end end
for k in pairs(NO) do GETTERS[k] = function() return false end end
for k in pairs(NOTHING) do GETTERS[k] = function() return nil end end

function PhoneNew(className, name)
    local class = assert(CLASSES[className], className)
    local o = {}
    CS[o] = { class = class, props = { name = name or "" }, kids = {}, controllers = {}, transitions = {}, w = 100, h = 100 }
    return setmetatable(o, ObjectMT)
end
local function classOf(o, want)
    local class = CS[o].class
    while class do if class.name == want then return true end class = class.base end
    return false
end

-- positions and sizes
GETTERS.width = function(_, s) return s.w end
GETTERS.height = function(_, s) return s.h end
SETTERS.width = function(_, v, s) s.w = v end
SETTERS.height = function(_, v, s) s.h = v end
for _, k in ipairs({ "actualWidth", "sourceWidth", "initWidth", "viewWidth", "textWidth" }) do GETTERS[k] = GETTERS.width end
for _, k in ipairs({ "actualHeight", "sourceHeight", "initHeight", "viewHeight", "textHeight" }) do GETTERS[k] = GETTERS.height end
GETTERS.xy = function(o) return Vector2.New(o.x, o.y) end
GETTERS.position = function(o) return Vector3.New(o.x, o.y, 0) end
GETTERS.size = function(_, s) return Vector2.New(s.w, s.h) end
GETTERS.scale = function(o) return Vector2.New(o.scaleX, o.scaleY) end
GETTERS.pivot = function() return Vector2.New(0, 0) end
SETTERS.xy = function(_, v, s) s.props.x, s.props.y = v.x, v.y end
SETTERS.position = SETTERS.xy
SETTERS.size = function(_, v, s) s.w, s.h = v.x, v.y end
SETTERS.scale = function(_, v, s) s.props.scaleX, s.props.scaleY = v.x, v.y end

-- the tree
GETTERS.parent = function(_, s) return s.parent end
GETTERS.root = function() return GRoot.inst end
GETTERS.isShowing = function(_, s) return s.parent ~= nil end
GETTERS.numChildren = function(_, s) return #s.kids end
GETTERS.numControllers = function(_, s) return #s.controllers end
GETTERS.numTransitions = function(_, s) return #s.transitions end
GETTERS.isDisposed = function(_, s) return s.disposed == true end
GETTERS.onStage = function(o, s)
    while s.parent do o = s.parent s = CS[o] end
    return o == GRoot.inst
end
GETTERS.itemPool = function() return Mock("itemPool") end
for key, class in pairs({ asCom = "GComponent", asButton = "GButton", asLabel = "GLabel", asProgress = "GProgressBar",
    asSlider = "GSlider", asComboBox = "GComboBox", asTextField = "GTextField", asRichTextField = "GRichTextField",
    asTextInput = "GTextInput", asLoader = "GLoader", asList = "GList", asGraph = "GGraph", asGroup = "GGroup",
    asImage = "GImage", asMovieClip = "GMovieClip" }) do
    GETTERS[key] = function(o) return classOf(o, class) and o or nil end
end

local M = {}
for name, class in pairs(CLASSES) do
    M[name] = class.mt
    for method in pairs(class.methods) do
        class.mt[method] = function(o)
            if not isObject(o) then error("invalid arguments to method " .. name .. "." .. method .. " (called with a dot?)", 2) end
            return Mock(name .. ":" .. method)
        end
    end
end
local function throw(text) error(text, 0) end
local function later(fn, ...)
    local args, n = { ... }, select("#", ...)
    TIMERS[#TIMERS + 1] = { rep = 1, interval = 0, func = function() fn(unpack(args, 1, n)) end, obj = {} }
end

for _, class in pairs(CLASSES) do      -- every C# object has these
    if not class.base then
        class.mt.Equals = function(a, b) return a == b or b == nil and CS[a].disposed == true end
        class.mt.GetHashCode = function() return 0 end
        class.mt.GetType = function(o) return CS[o].class.name end
        class.mt.ToString = tostring
    end
end
M.EventDispatcher.AddEventListener = function(o, event, fn)
    local s = CS[o]
    s.listeners = s.listeners or {}
    s.listeners[event] = s.listeners[event] or {}
    table.insert(s.listeners[event], fn)
end
M.EventDispatcher.RemoveEventListener = function(o, event, fn)
    local list = CS[o].listeners and CS[o].listeners[event] or {}
    for i = #list, 1, -1 do if list[i] == fn then table.remove(list, i) end end
end
M.EventListener.Add = function(l, fn)
    local calls = CS[l].calls
    for _, have in ipairs(calls) do if have == fn then return end end
    calls[#calls + 1] = fn
end
M.EventListener.Remove = function(l, fn)
    local calls = CS[l].calls
    for i = #calls, 1, -1 do if calls[i] == fn then table.remove(calls, i) end end
end
M.EventListener.Set = function(l, fn) CS[l].calls = { fn } end
M.EventListener.Clear = function(l) CS[l].calls = {} end
M.EventListener.AddCapture, M.EventListener.RemoveCapture = function() end, function() end

-- runs what is bound to an event of an object; the context carries what FairyGUI puts there
function PhoneFire(o, event, data)
    local listener = CS[o].props[event]
    if not listener then return 0 end
    local calls = { unpack(CS[listener].calls) }
    for _, fn in ipairs(calls) do
        local ctx = Mock("context")
        rawset(ctx, "sender", o)
        rawset(ctx, "data", data)
        fn(ctx)
    end
    return #calls
end

local G = M.GObject
G.SetXY = function(o, x, y) o.x, o.y = x, y end
G.SetPosition = G.SetXY
G.SetSize = function(o, w, h) CS[o].w, CS[o].h = w, h end
G.SetScale = function(o, x, y) o.scaleX, o.scaleY = x, y end
G.SetPivot, G.InvalidateBatchingState, G.Center, G.MakeFullScreen = function() end, function() end, function() end, function() end
G.RemoveFromParent = function(o) if CS[o].parent then CS[o].parent:RemoveChild(o) end end
for _, name in ipairs({ "LocalToGlobal", "GlobalToLocal", "LocalToRoot", "RootToLocal", "WorldToLocal", "TransformPoint" }) do
    G[name] = function(_, p) return p and Vector2.New(p.x, p.y) or Vector2.New(0, 0) end
end
G.Dispose = function(o)
    local s = CS[o]
    if s.disposed then return end
    s.disposed = true
    G.RemoveFromParent(o)
    for i = #s.kids, 1, -1 do s.kids[i]:Dispose() end
    s.kids = {}
    local clear = s.clear
    if clear then s.clear = nil clear(o) end
end

local C = M.GComponent
C.Dispose = G.Dispose
C.GetChildAt = function(o, i)
    local kid = CS[o].kids[(tonumber(i) or throw("invalid arguments to method: GComponent.GetChildAt")) + 1]
    return kid or throw("Invalid child index: " .. tostring(i) .. ">" .. #CS[o].kids)
end
C.GetChild = function(o, name)
    for _, kid in ipairs(CS[o].kids) do if CS[kid].props.name == name then return kid end end
end
C.GetChildByPath = function(o, path)
    for part in path:gmatch("[^%.]+") do o = o and C.GetChild(o, part) end
    return o
end
C.GetChildren = function(o)
    local list = { unpack(CS[o].kids) }
    return setmetatable({}, { __index = function(_, k)
        if k == "Length" then return #list end
        if k == "ToTable" then return function() return list end end
        return type(k) == "number" and (list[k + 1] or throw("array index out of bounds: " .. k)) or nil
    end })
end
C.GetChildIndex = function(o, kid)
    for i, have in ipairs(CS[o].kids) do if have == kid then return i - 1 end end
    return -1
end
C.IsAncestorOf = function(o, kid)
    while kid do if kid == o then return true end kid = CS[kid].parent end
    return false
end
C.AddChildAt = function(o, kid, at)
    if not isObject(kid) then
        if kid == nil then throw("child is null") end
        return kid
    end
    G.RemoveFromParent(kid)
    table.insert(CS[o].kids, math.max(1, math.min(at + 1, #CS[o].kids + 1)), kid)
    CS[kid].parent = o
    if o == GRoot.inst and CS[kid].added then CS[kid].added(kid) end
    return kid
end
C.AddChild = function(o, kid) return C.AddChildAt(o, kid, #CS[o].kids) end
C.RemoveChild = function(o, kid, dispose)
    if not isObject(kid) then return kid end
    local at = C.GetChildIndex(o, kid)
    if at < 0 then return kid end
    table.remove(CS[o].kids, at + 1)
    CS[kid].parent = nil
    if CS[kid].removed then CS[kid].removed(kid) end
    if dispose then kid:Dispose() end
    return kid
end
C.RemoveChildAt = function(o, i, dispose) return C.RemoveChild(o, C.GetChildAt(o, i), dispose) end
C.RemoveChildren = function(o, from, to, dispose)
    from = from or 0
    to = (not to or to < 0) and #CS[o].kids - 1 or to
    for i = math.min(to, #CS[o].kids - 1), from, -1 do C.RemoveChildAt(o, i, dispose) end
end
C.SetChildIndex = function(o, kid, i)
    local at = C.GetChildIndex(o, kid)
    if at < 0 then throw("Not a child of this container") end
    table.remove(CS[o].kids, at + 1)
    table.insert(CS[o].kids, math.max(1, math.min(i + 1, #CS[o].kids + 1)), kid)
end
C.SetChildIndexBefore = function(o, kid, i) C.SetChildIndex(o, kid, i) return i end
C.SwapChildren, C.EnsureBoundsCorrect, C.SetBoundsChangedFlag = function() end, function() end, function() end
C.IsChildInView = function() return true end
C.GetFirstChildInView = function() return 0 end
C.GetControllerAt = function(o, i) return CS[o].controllers[i + 1] or throw("Index was out of range (controller " .. i .. ")") end
C.GetController = function(o, name)
    for _, c in ipairs(CS[o].controllers) do if CS[c].props.name == name then return c end end
end
C.GetTransitionAt = function(o, i) return CS[o].transitions[i + 1] or throw("Index was out of range (transition " .. i .. ")") end
C.GetTransition = function(o, name)
    for _, t in ipairs(CS[o].transitions) do if CS[t].props.name == name then return t end end
end

-- controllers and transitions
GETTERS.selectedIndex = function(_, s) return s.props.selectedIndex or (s.class.name == "Controller" and 0 or -1) end
GETTERS.pageCount = function(_, s) return #s.pages end
GETTERS.selectedPage = function(o, s) return s.pages and s.pages[o.selectedIndex + 1] or "" end
SETTERS.selectedIndex = function(o, v, s)
    if s.class.name ~= "Controller" then s.props.selectedIndex = v return end
    if type(v) ~= "number" then throw("bad argument #3 to 'selectedIndex' (number expected, got " .. type(v) .. ")") end
    if (s.props.selectedIndex or 0) == v then return end
    if v > #s.pages - 1 then throw("IndexOutOfRangeException: " .. v .. " (controller " .. s.props.name .. " has " .. #s.pages .. " pages)") end
    s.props.previsousIndex, s.props.selectedIndex = s.props.selectedIndex or 0, v
    if not s.changing then
        s.changing = true
        local good, err = pcall(PhoneFire, o, "onChanged")
        s.changing = nil
        if not good then throw(err) end
    end
end
M.Controller.SetSelectedIndex = function(o, v)
    local s = CS[o]
    if type(v) ~= "number" then throw("invalid arguments to method Controller.SetSelectedIndex (" .. type(v) .. ")") end
    if v > #s.pages - 1 then throw("IndexOutOfRangeException: " .. v .. " (controller " .. s.props.name .. " has " .. #s.pages .. " pages)") end
    s.props.previsousIndex, s.props.selectedIndex = s.props.selectedIndex or 0, v
end
SETTERS.selectedPage = function(o, v, s)
    for i, page in ipairs(s.pages or {}) do if page == v then o.selectedIndex = i - 1 return end end
    o.selectedIndex = 0
end
M.Controller.SetSelectedPage = function(o, v) SETTERS.selectedPage(o, v, CS[o]) end
M.Controller.HasPage = function(o, v) for _, p in ipairs(CS[o].pages) do if p == v then return true end end return false end
M.Controller.GetPageName = function(o, i) return CS[o].pages[i + 1] or "" end
-- one end call at a time: a stopped transition, or one that starts again, does not make the old call
local function play(o, ...)
    local s, done = CS[o], nil
    for i = 1, select("#", ...) do
        local fn = select(i, ...)
        if type(fn) == "function" then done = fn end
    end
    local run = {}
    s.props.playing, s.run = true, run
    later(function()
        if s.run ~= run then return end
        s.props.playing, s.run = false, nil
        if done then done() end
    end)
end
M.Transition.Play, M.Transition.PlayReverse = play, play
M.Transition.Stop = function(o) CS[o].props.playing, CS[o].run = false, nil end

-- buttons, bars, lists
M.GButton.FireClick = function(o) PhoneFire(o, "onClick") end
for _, bar in ipairs({ "GProgressBar", "GSlider" }) do M[bar].TweenValue = function(o, v) o.value = v return Mock("tween") end end
GETTERS.max = function() return 100 end
GETTERS.min = function() return 0 end
GETTERS.value = function() return 0 end
GETTERS.scrollPane = function(o, s)
    s.pane = s.pane or Mock("scrollPane")
    return s.pane
end

local L = M.GList
GETTERS.numItems = function(_, s) return s.items or #s.kids end
GETTERS.defaultItem = function(_, s) return s.item or "" end
SETTERS.defaultItem = function(_, v, s) s.item = v end
L.SetVirtual = function(o)
    if not CS[o].item then throw("FairyGUI: Virtual list must have a default list item resource. " .. tostring(o)) end
    CS[o].virtual = true
end
L.SetVirtualAndLoop = L.SetVirtual
local SHOWN = 12      -- rows of a virtual list that are drawn
local function fill(o)
    local s = CS[o]
    local count = math.min(s.items or #s.kids, s.virtual and SHOWN or 400)
    for i = #s.kids, count + 1, -1 do C.RemoveChild(o, s.kids[i]) end
    for i = 1, count do
        local provider = s.props.itemProvider
        local address = provider and provider(i - 1) or s.item
        if s.kids[i] and provider and CS[s.kids[i]].address ~= address then C.RemoveChild(o, s.kids[i]) end
        if s.kids[i] == nil or CS[s.kids[i]].address ~= address and provider then
            local item = PhoneFromURL(address)
            if not item then
                if s.virtual then throw("cannot create a list item for " .. tostring(o)) end
                return
            end
            CS[item].address = address
            C.AddChildAt(o, item, i - 1)
        end
        if s.props.itemRenderer then s.props.itemRenderer(i - 1, s.kids[i]) end
    end
end
SETTERS.numItems = function(o, v, s)
    if type(v) ~= "number" then throw("bad argument #3 to 'numItems' (number expected, got " .. type(v) .. ")") end
    if s.virtual and not s.props.itemRenderer then throw("FairyGUI: Set itemRenderer first!") end
    s.items = v
    fill(o)
    if not s.virtual then s.items = nil end
end
L.RefreshVirtualList = function(o)
    if not CS[o].virtual then throw("FairyGUI: not virtual list") end
    fill(o)
end
L.GetFromPool = function(o, url) return PhoneFromURL(url or CS[o].item) end
L.AddItemFromPool = function(o, url)
    local item = PhoneFromURL(url or CS[o].item)
    if item then C.AddChild(o, item) end
    return item
end
L.AddChildAt, L.RemoveChildAt = C.AddChildAt, C.RemoveChildAt
L.RemoveChildToPool = function(o, kid) C.RemoveChild(o, kid) end
L.RemoveChildToPoolAt = function(o, i) C.RemoveChildAt(o, i) end
L.RemoveChildrenToPool = function(o, from, to) C.RemoveChildren(o, from, to) CS[o].items = nil end
L.ItemIndexToChildIndex, L.ChildIndexToItemIndex = function(_, i) return i end, function(_, i) return i end
L.GetSelection = function(o)
    local at = o.selectedIndex
    return setmetatable({}, { __index = function(_, k)
        if k == "ToTable" then return function() return at >= 0 and { at } or {} end end
        if k == "Count" or k == "Length" then return at >= 0 and 1 or 0 end
    end })
end
L.AddSelection = function(o, i) o.selectedIndex = i end
L.ClearSelection = function(o) o.selectedIndex = -1 end
L.SelectNone = L.ClearSelection
L.ResizeToFit, L.EnableArrowKeyNavigation = function() end, function() end
L.ScrollToView = function(o, i)
    local n = CS[o].items or #CS[o].kids
    if type(i) ~= "number" then throw("invalid arguments to method: GList.ScrollToView (" .. type(i) .. ")") end
    if n == 0 and CS[o].virtual then return end
    if i < 0 or i >= n then throw("Invalid child index: " .. i .. ">" .. n) end
end

---------------------------------------------------------------- windows
local W = M.Window
GETTERS.contentPane = function(_, s) return s.pane end
GETTERS.frame = function(_, s) return s.pane and C.GetChild(s.pane, "frame") end
GETTERS.modal = function(_, s) return s.props.modal or false end
SETTERS.contentPane = function(o, v, s)
    if s.pane and s.pane ~= v then C.RemoveChild(o, s.pane) end
    s.pane = v
    if v then
        C.AddChild(o, v)
        s.w, s.h = CS[v].w, CS[v].h
    end
end
local function lua(o, name)
    local fn = CS[o].lua and CS[o].lua[name]
    if fn then fn(o) return true end
end
W.Init = function(o)
    local s = CS[o]
    if s.inited then return end
    s.inited = true
    lua(o, "OnInit")
    if s.parent then if not lua(o, "DoShowAnimation") then lua(o, "OnShown") end end
end
W.Show = function() end      -- set below, it needs the root
W.HideImmediately = function(o) G.RemoveFromParent(o) end
W.Hide = function(o) if CS[o].parent then if not lua(o, "DoHideAnimation") then W.HideImmediately(o) end end end
W.Close = function(o) W.HideImmediately(o) o:Dispose() end
W.CenterOn, W.AddUISource, W.ShowModalWait = function() end, function() end, function() end
W.BringToFront = function(o) if CS[o].parent then C.SetChildIndex(CS[o].parent, o, #CS[CS[o].parent].kids) end end
W.Dispose = G.Dispose
M.LuaWindow.Dispose = G.Dispose
M.LuaWindow.ConnectLua = function(o, peer)
    local s = CS[o]
    s.lua = {}
    for _, name in ipairs({ "OnInit", "DoHideAnimation", "DoShowAnimation", "OnShown", "OnHide", "OnClearPeer" }) do
        s.lua[name] = peer[name]     -- looked up once, as the C# class does
    end
    s.clear = s.lua.OnClearPeer
    s.added = function(win)
        if not s.inited then W.Init(win) elseif not lua(win, "DoShowAnimation") then lua(win, "OnShown") end
    end
    s.removed = function(win) lua(win, "OnHide") end
end

---------------------------------------------------------------- building from the packages
local TYPES = { [0] = "GImage", "GMovieClip", "GObject", "GGraph", "ExLoader", "GGroup", "GTextField", "GRichTextField", "GTextInput",
    "GComponent", "GList", "GLabel", "GButton", "GComboBox", "GProgressBar", "GSlider", "GScrollBar", "GList", "GLoader" }
local byName, extensions, registered = {}, {}, {}
for id, pkg in pairs(PACKAGES) do byName[pkg.name] = id end
PHONE_LOADED = {}       -- packages the game asked for
local function url(pkg, item) return "ui://" .. tostring(pkg) .. "/" .. tostring(item) end

-- the table holds components only: pictures the mod draws by itself, with their size in the package of the client
PHONE_IMAGES = { ["资源_公共资源2/pz_xuanzhong_01"] = { 220, 220 }, ["资源_公共资源2/img_battle_arrow_01"] = { 280, 180 } }

local depth = 0
local function build(pid, iid)
    local pkg = PACKAGES[pid]
    local item = pkg and pkg.items[iid]
    if not item then return nil end
    depth = depth + 1
    if depth > 40 then error("components nested too deep: " .. item.name) end
    local ext = extensions[url(pkg.name, item.name)]
    local o = PhoneNew(ext and "GLua" .. (TYPES[ext.kind] or "GComponent"):sub(2) or item.ext > 0 and TYPES[item.ext] or "GComponent")
    local s = CS[o]
    s.source, s.w, s.h = pkg.name .. "/" .. item.name, item.w, item.h
    for _, c in ipairs(item.ctl) do
        local ctl = PhoneNew("Controller", c[1])
        CS[ctl].pages = { unpack(c, 2) }
        s.controllers[#s.controllers + 1] = ctl
    end
    for _, k in ipairs(item.kids) do
        local name, kind, src, from, x, y, w, h, visible, touchable, gears, listItem, rows = unpack(k, 1, 13)
        local kid = kind == 9 and src and build(from and from ~= "" and from or pid, src) or PhoneNew(TYPES[kind] or "GObject")
        local ks = CS[kid]
        ks.props.name, ks.props.x, ks.props.y = name or "", x, y
        if w > 0 then ks.w, ks.h = w, h end
        if not visible then ks.props.visible = false end
        if not touchable then ks.props.touchable = false end
        if listItem and listItem ~= "" then ks.item = listItem end
        for _, row in ipairs(rows) do
            local made = PhoneFromURL(row)
            if made then table.insert(ks.kids, made) CS[made].parent = kid end
        end
        ks.gears, ks.parent = gears, o
        s.kids[#s.kids + 1] = kid
    end
    for _, name in ipairs(item.tr) do s.transitions[#s.transitions + 1] = PhoneNew("Transition", name) end
    if ext then
        s.peer = ext.extend(o)
        s.clear = function(me) local fn = rawget(ext.class, "OnClearPeer") if fn then fn(me) end end
    end
    depth = depth - 1
    return o
end
local function create(pkgName, itemName)
    depth = 0
    local found, last                      -- of two with the same name the later one in the package counts
    for iid, item in pairs((PACKAGES[byName[pkgName] or ""] or { items = {} }).items) do
        if item.name == itemName and item.n > (last or -1) then found, last = iid, item.n end
    end
    if found then
        local o = build(byName[pkgName], found)
        CS[o].props.name = itemName
        return o
    end
    local size = PHONE_IMAGES[tostring(pkgName) .. "/" .. tostring(itemName)]
    if size then
        local o = PhoneNew("GImage", itemName)
        CS[o].w, CS[o].h = size[1], size[2]
        return o
    end
    PHONE_LOG[#PHONE_LOG + 1] = "no component " .. tostring(itemName) .. " in " .. tostring(pkgName)
end
function PhoneFromURL(address)
    address = tostring(address or "")
    local pkg, item = address:match("^ui://([^/]+)/(.+)$")
    if pkg then return create(pkg, item) end
    -- ui:// + eight letters of the package + the item
    pkg, item = address:match("^ui://(........)(.+)$")
    if pkg and PACKAGES[pkg] then return build(pkg, item) end
end

---------------------------------------------------------------- what the scripts see
local EXPORT = { "EventListener", "EventDispatcher", "GObject", "GComponent", "GList", "GRoot", "GLabel", "GButton", "GComboBox", "GGraph",
    "GGroup", "GImage", "GLoader", "ExLoader", "GMovieClip", "GTextField", "GRichTextField", "GTextInput", "GProgressBar", "GSlider", "Window",
    "Transition", "GLuaComponent", "GLuaLabel", "GLuaButton", "GLuaSlider", "GLuaProgressBar", "GLuaComboBox", "LuaWindow" }
local KIND = { GLuaComponent = 9, GLuaLabel = 11, GLuaButton = 12, GLuaComboBox = 13, GLuaProgressBar = 14, GLuaSlider = 15 }
local statics = {}
for _, class in pairs(CLASSES) do      -- static properties, such as GRoot.contentScaleFactor
    class.mt.__index = function(_, k)
        local at = class
        while at do
            if at.get[k] and GETTERS[k] then return GETTERS[k]() end
            if rawget(at.mt, k) then return rawget(at.mt, k) end
            at = at.base
        end
        missing(k)
    end
end
for _, name in ipairs(EXPORT) do
    statics[name] = setmetatable({ New = function() return PhoneNew(name) end, __static = name }, CLASSES[name].mt)
    rawset(FairyGUI, name, statics[name])
end
rawset(FairyGUI, "Controller", setmetatable({ __static = "Controller" }, CLASSES.Controller.mt))
local root = PhoneNew("GRoot", "GRoot")
CS[root].w, CS[root].h = 1080, 2400
statics.GRoot.inst = root
GRoot = statics.GRoot
GETTERS.contentScaleFactor = function() return 1 end
M.GRoot.ShowWindow = function(o, win)
    local s = CS[win]
    if s.parent == o then W.BringToFront(win) else C.AddChild(o, win) end
end
M.GRoot.HideWindow = function(_, win) win:Hide() end
M.GRoot.HideWindowImmediately = function(_, win) W.HideImmediately(win) end
M.GRoot.ShowPopup = function(o, popup) if isObject(popup) then M.GRoot.ShowWindow(o, popup) end end
M.GRoot.HidePopup = function(_, popup) if isObject(popup) then G.RemoveFromParent(popup) end end
W.Show = function(o) root:ShowWindow(o) end
local function StageInst()
    local inst = Mock("Stage.inst")
    inst.size = { x = 1080, y = 1920 }
    return inst
end
rawset(FairyGUI, "Stage", setmetatable({ inst = StageInst(), isTouchOnUI = false }, { __index = function(_, k) return Mock("Stage." .. k) end }))
for _, name in ipairs({ "EventCallback0", "EventCallback1", "TimerCallback", "PlayCompleteCallback" }) do
    rawset(FairyGUI, name, function(fn) return function(ctx) return fn(ctx) end end)
end
rawset(FairyGUI, "UIPackage", setmetatable({
    CreateObject = create,
    CreateObjectAsync = function(pkg, item, done) later(function() done(create(pkg, item)) end) end,
    CreateObjectCallback = function(fn) return fn end,
    CreateObjectFromURL = PhoneFromURL,
    GetItemURL = url,
}, { __index = function(_, k) return Mock("UIPackage." .. k) end }))
rawset(FairyGUI, "LuaUIHelper", { SetExtension = function(address, base, extend)
    local class
    for i = 1, 10 do
        local name, value = debug.getupvalue(extend, i)
        if name == "o" then class = value end
    end
    extensions[address] = { kind = assert(KIND[rawget(base, "__static")], address), extend = extend, class = class or {} }
end })
ExUIPackage = setmetatable({
    CreateExtensionUrl = url,
    LoadPackageAsync = function(pkg, done, tag)
        if not byName[pkg] then PHONE_LOG[#PHONE_LOG + 1] = "no package " .. tostring(pkg) .. " for " .. tostring(tag) end
        PHONE_LOADED[pkg] = true
        if done then later(done, byName[pkg] and 1 or 0) end
    end,
    UnloadPackage = function() end,
}, { __index = function(_, k) return Mock("ExUIPackage." .. k) end })

rawset(tolua, "setpeer", function(o, peer) if isObject(o) then CS[o].peer = peer end end)
rawset(tolua, "getpeer", function(o) if isObject(o) then return CS[o].peer end return {} end)
rawset(tolua, "isnull", function(o) return o == nil or isObject(o) and CS[o].disposed == true end)
rawset(tolua, "initget", function(cls) if not rawget(cls, GET) then rawset(cls, GET, {}) end return rawget(cls, GET) end)
rawset(tolua, "initset", function(cls) if not rawget(cls, SET) then rawset(cls, SET, {}) end return rawget(cls, SET) end)

TIMERS = {}      -- some start while the scripts load

-- tweens end at once, their callbacks run in the next frame; run after the game scripts are loaded
function PhoneTweens()
    local function delegate(fn, owner) if type(fn) == "function" then later(fn, owner) end end
    TweenUtils = setmetatable({
        OnComplete = function(_, fn, owner) delegate(fn, owner) end,
        TweenFloat = function(_, to, _, step, done)
            if type(step) == "function" then later(step, to) end
            delegate(done)
            return Mock("tween")
        end,
    }, { __index = function() return function() return Mock("tween") end end })
    DoTweenUtils = setmetatable({
        SeqInsertEvent = function(_, _, fn) delegate(fn) end,
        SeqAppendEvent = function(_, fn) delegate(fn) end,
    }, { __index = function() return function() return Mock("tween") end end })
    -- models, effects and maps finish loading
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
    for _, name in ipairs({ "UniClipboard", "RenderImage", "LocalNavMeshBuilder" }) do rawset(_G, name, Mock(name)) end
    StartCoroutine = function(fn)
        local good, err = xpcall(fn, debug.traceback)
        if not good then LOGS[#LOGS + 1] = "E coroutine: " .. err end
        return 1
    end
    StopCoroutine, WaitForSeconds = function() end, function() end
    -- the scene the maps hang from is there once the scripts made it
    local find, scene = UnityEngine.GameObject.Find, {}
    UnityEngine.GameObject.Find = function(name) return scene[name] or find(name) end
    rawset(UnityEngine.GameObject, "New", function(name)
        local made = Mock(tostring(name))
        scene[name or made] = made
        return made
    end)
end

---------------------------------------------------------------- looking at the screen
local function gearShows(s)
    for _, gear in ipairs(s.gears or {}) do
        local ctl = CS[s.parent].controllers[gear.c]
        if ctl and next(gear.p) and not gear.p[ctl.selectedIndex] then return false end
    end
    return true
end
-- drawn: visible itself, on the page its controllers show, and so are all its parents up to the root
function PhoneDrawn(o)
    while o and o ~= root do
        local s = CS[o]
        if s.disposed or o.visible == false or s.parent and not gearShows(s) then return false end
        if s.props.group and s.props.group.visible == false then return false end
        o = s.parent
        if not o then return false end
    end
    return o == root
end
-- everything below an object, itself first
function PhoneWalk(o, fn)
    fn(o)
    for _, kid in ipairs({ unpack(CS[o].kids) }) do PhoneWalk(kid, fn) end
end
