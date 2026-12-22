-- Writes down what the game does with its windows, so a black screen on a phone can be explained.
local log = OfflineLog

local function try(label, fn, ...)
    local args, n = { ... }, select("#", ...)
    local function done(good, ...)
        if not good then log("ERROR in " .. label .. ": " .. tostring((...))) return end
        return ...
    end
    return done(xpcall(function() return fn(unpack(args, 1, n)) end, function(e)
        return tostring(e) .. "\n" .. debug.traceback()
    end))
end

local function read(fn)
    local good, value = pcall(fn)
    return good and tostring(value) or "error: " .. tostring(value):sub(1, 120)
end

---------------------------------------------------------------- game errors
local rawError = logError
local seen = {}
function logError(msg)
    local key = tostring(msg):sub(1, 200)
    seen[key] = (seen[key] or 0) + 1
    if seen[key] <= 3 and not key:find("^%[OFFLINE%]") then log("logError: " .. tostring(msg):sub(1, 1500)) end
    return rawError(msg)
end

-- errors and exceptions of the C# side (missing bundles, null references)
local busy, kept = false, 0
local listening, why = pcall(function()
    local App = UnityEngine.Application
    App.logMessageReceived = App.logMessageReceived + App.LogCallback(function(text, stack, kind)
        if busy or kept >= 200 then return end
        busy = true
        pcall(function()
            kind, text = tostring(kind), tostring(text)
            if (kind:find("Error") or kind:find("Exception") or kind:find("Assert"))
                and not text:find("[OFFLINE]", 1, true) then
                local key = "unity" .. text:sub(1, 200)
                seen[key] = (seen[key] or 0) + 1
                if seen[key] <= 2 then
                    kept = kept + 1
                    log("unity " .. kind .. ": " .. text:sub(1, 1500) .. "\n" .. tostring(stack):sub(1, 1200))
                end
            end
        end)
        busy = false
    end)
end)
log("unity errors " .. (listening and "are recorded" or "not recorded: " .. tostring(why)))

---------------------------------------------------------------- windows
local loadPackage = UIWindManage.LoadPackage
UIWindManage.LoadPackage = function(pkg, callback, tag)
    log("package " .. tostring(pkg) .. " asked by " .. tostring(tag))
    return loadPackage(pkg, callback and function(...)
        log("package " .. tostring(pkg) .. " loaded, result " .. tostring((...)))
        return try("window of " .. tostring(pkg), callback, ...)
    end, tag)
end

for _, name in ipairs({ "InitWind", "OnInit", "OnInit2", "CallOnShown" }) do
    local original = WindowBase[name]
    WindowBase[name] = function(self, ...)
        local first = ...
        local label = name .. " " .. (name == "InitWind" and tostring(first) or read(function() return self._windName end))
        if name == "InitWind" or name == "CallOnShown" then log("> " .. label) end
        return try(label, original, self, ...)
    end
end

local goToLogin = GlobalFunc.GoToLoginUI
GlobalFunc.GoToLoginUI = function(...)
    log("GoToLoginUI")
    return try("GoToLoginUI", goToLogin, ...)
end

---------------------------------------------------------------- what is on the screen
local function describe(o)
    return read(function()
        return string.format("%s visible=%s pos=%d,%d size=%dx%d alpha=%.2f order=%s children=%s", tostring(o.name),
            tostring(o.visible), o.x, o.y, o.width, o.height, o.alpha, tostring(o.sortingOrder),
            select(2, pcall(function() return tostring(o.numChildren) end)):match("^%d+$") or "-")
    end)
end

local function snapshot(root)
    log("language " .. read(function() return SettingModel.GetLanguageType() end)
        .. ", text 10005 = " .. read(function() return L(10005) end)
        .. ", scene " .. read(function() return SceneManager:getCurSceneValue() end)
        .. ", screen " .. read(function() return UnityEngine.Screen.width .. "x" .. UnityEngine.Screen.height end))
    log("on screen: " .. describe(root))
    local count = tonumber(read(function() return root.numChildren end)) or 0
    for i = 0, math.min(count, 25) - 1 do log("  " .. describe(root:GetChildAt(i))) end
    local login = UIWindManage.GetWind("WndLoginMain")
    if login then
        log("login pane: " .. describe(login.contentPane))
        for _, part in ipairs({ "bgImg", "Image_Icon1", "comLoginText", "btnLogin", "txtVersion" }) do
            local tex = ""
            if part == "bgImg" or part == "Image_Icon1" then
                tex = " texture=" .. read(function() return login[part].texture end)
            end
            log("  " .. part .. ": " .. describe(login[part]) .. tex)
        end
    end
end

-- the main menu: its tabs, the current page, the battle behind it and the cameras
local function menu()
    local wnd = UIWindManage.GetWind("WndMainUI")
    if not wnd then return end
    for _, name in ipairs({ "Ctrl_Guide", "Ctrl_ItemBg" }) do
        log("  menu " .. name .. " = " .. read(function() return wnd[name].selectedIndex end))
    end
    log("  menu tab " .. read(function() return wnd.curSelectIndex end) .. ", light "
        .. read(function() return LightManage.LightOpen end))
    local function children(label, o, depth)
        local n = tonumber(select(2, pcall(function() return o.numChildren end))) or 0
        for i = 0, math.min(n, 40) - 1 do
            local good, child = pcall(function() return o:GetChildAt(i) end)
            if good and child then
                log(label .. describe(child))
                if depth > 0 then children(label .. "  ", child, depth - 1) end
            end
        end
    end
    children("    ", wnd.contentPane, 0)
    children("    page ", wnd.Com_parentFull, 1)
    log("  battle root " .. read(function() return find("BattleFieldRoot/battleFiledZone1/viewRoot") ~= nil end))
    log("  cameras " .. read(function()
        local all, out = UnityEngine.Camera.allCameras, {}
        for i = 0, all.Length - 1 do
            local c = all[i]
            out[#out + 1] = string.format("%s depth=%s mask=%s", c.name, tostring(c.depth), tostring(c.cullingMask))
        end
        return table.concat(out, "; ")
    end))
end

-- which windows are up, so a snapshot is only written when that changes
local function windows(root)
    return read(function()
        local names = {}
        for i = 0, root.numChildren - 1 do
            local child = root:GetChildAt(i)
            names[#names + 1] = tostring(child.name) .. (child.visible and "+" or "-")
        end
        return table.concat(names, " ")
    end)
end

-- the first screens are written out in full (a start that stays black), later ones only as the windows on them
local FULL, SHORT = 6, 300
local start, nextLook, last, taken = os.time(), 0, nil, 0
UpdateBeat:Add(function()
    local now = os.time()
    if now < nextLook or taken >= FULL + SHORT then return end
    nextLook = now + 3
    local good, root = pcall(function() return FairyGUI.GRoot.inst end)
    if not good then return end
    local current = windows(root)
    if current == last then return end
    last, taken = current, taken + 1
    log("---- screen after " .. (now - start) .. " s" .. (taken > FULL and ": " .. current:sub(1, 400) or ""))
    if taken > FULL then return end
    try("snapshot", snapshot, root)
    try("menu", menu)
end)
