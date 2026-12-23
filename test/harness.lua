-- Runs the real game scripts plus the offline mod outside Unity.
-- Engine/C# objects are replaced by permissive mocks.
-- run from this folder; PI_WORK holds the game's own files (see README)
local REPO = ".."
local SP = os.getenv("PI_WORK") or (REPO .. "/work")
local DATA = "data"
os.execute("mkdir -p " .. DATA)

---------------------------------------------------------------- mocks
local mockMT
local function mock(name)
    return setmetatable({ __name = name }, mockMT)
end
mockMT = {
    __index = function(t, k)
        if k == nil then return nil end
        local v = mock(rawget(t, "__name") .. "." .. tostring(k))
        rawset(t, k, v)
        return v
    end,
    __call = function(t) return mock(rawget(t, "__name") .. "()") end,
    __tostring = function(t) return "mock:" .. rawget(t, "__name") end,
    __concat = function(a, b) return tostring(a) .. tostring(b) end,
    __add = function() return 0 end,
    __sub = function() return 0 end,
    __mul = function() return 0 end,
    __div = function() return 0 end,
    __unm = function() return 0 end,
    __lt = function() return false end,
    __le = function() return false end,
}
Mock = mock
MockMT = mockMT
setmetatable(_G, { __index = function(_, k)
    local engine = { UnityEngine = 1, FairyGUI = 1, LuaHelper = 1, LuaFramework = 1, System = 1, VEngine = 1,
        DG = 1, Scx = 1, Mina = 1, Spine = 1, Cinemachine = 1, TMPro = 1 }
    if engine[k] then
        local v = mock(k)
        rawset(_G, k, v)
        return v
    end
    return nil
end })

Missing = {}
local function mockGlobal(name)
    if rawget(_G, name) == nil then rawset(_G, name, mock(name)) end
end

---------------------------------------------------------------- module loader
local index = {}
local function addTree(root, strip)
    local p = io.popen("find " .. root .. " -type f")
    for line in p:lines() do
        local rel = line:sub(#root + 2)
        local key = rel:lower():gsub("%.lua%.txt$", ""):gsub("%.lua$", "")
        if not index[key] then index[key] = line end
    end
    p:close()
end
addTree(REPO .. "/mod/lua")
addTree(SP .. "/lua/lua")
addTree(SP .. "/lua/tolua/lua")
addTree(SP .. "/cfg/assets/code/luaframework/lua")

local function loader(name)
    local key = name:lower():gsub("%.lua$", ""):gsub("%.", "/")
    local path = index[key]
    -- the texts are split over several files: BaseI18n_en, BaseI18n_1_en and so on
    local part = key:match("basei18n/basei18n_?(%d*)")
    -- Idle Survivors keeps one folder of texts for each language
    if key:match("language/en/") then path, part = index[key:match("language/en/.*")], nil end
    if part then path = index["configs/luatxt/basei18n" .. (part ~= "" and "_" .. part or "")] end
    if not path then return "\n\tharness: no file for " .. name end
    local f = io.open(path, "rb")
    local src = f:read("*a")
    f:close()
    if src:sub(1, 3) == "\239\187\191" then src = src:sub(4) end
    -- Only the key, Chinese and English are kept, like the game's own file for one language: a few of the other
    -- languages have quotes that do not load.
    if part then
        src = src:gsub('(\n%s*{)("[^\n]*)', function(head, row)
            local at = 0
            for _ = 1, 3 do
                at = row:find('"', at + 1, true) + 1
                while row:sub(at, at) ~= '"' do
                    at = row:find('["\\]', row:sub(at, at) == "\\" and at + 2 or at + 1)
                end
            end
            return head .. row:sub(1, at) .. "},"
        end)
    end
    local chunk, err = loadstring(src, "@" .. (path:sub(1, #SP) == SP and path:sub(#SP + 2) or path:sub(#REPO + 2)))
    if not chunk then error(err) end
    return chunk
end
table.insert(package.loaders, 2, loader)
function reimport(name)
    package.loaded[name] = nil
    return require(name)
end

---------------------------------------------------------------- engine stubs
tolua = setmetatable({ traceback = debug.traceback, isnull = function(o) return o == nil end, tolstring = tostring,
    setpeer = function() end, getpeer = function() return {} end }, { __index = function(t, k)
    local v = mock("tolua." .. k)
    rawset(t, k, v)
    return v
end })
int64 = { new = function(v) return tonumber(v) or 0 end }
uint64 = int64
toint64 = int64.new

local prefs = {}
local PlayerPrefs = {
    GetInt = function(k, d) local v = prefs[k]; if v == nil then return d or 0 end return v end,
    GetString = function(k, d) local v = prefs[k]; if v == nil then return d or "" end return v end,
    GetFloat = function(k, d) local v = prefs[k]; if v == nil then return d or 0 end return v end,
    SetInt = function(k, v) prefs[k] = v end,
    SetString = function(k, v) prefs[k] = v end,
    SetFloat = function(k, v) prefs[k] = v end,
    HasKey = function(k) return prefs[k] ~= nil end,
    DeleteKey = function(k) prefs[k] = nil end,
    Save = function() end,
}
UnityEngine.PlayerPrefs = PlayerPrefs
UnityEngine.Application.persistentDataPath = DATA
UnityEngine.Application.dataPath = DATA
UnityEngine.Application.streamingAssetsPath = DATA
UnityEngine.Application.version = "1.0.38"
UnityEngine.GameObject.Find = function() return nil end

LOGS = {}
Util = setmetatable({
    Log = function() end,
    LogWarning = function(s) LOGS[#LOGS + 1] = "W " .. tostring(s) end,
    LogError = function(s) LOGS[#LOGS + 1] = "E " .. tostring(s) end,
    DataPath = DATA,
}, { __index = function(t, k) local v = mock("Util." .. k); rawset(t, k, v); return v end })
for _, n in ipairs({ "AppConst", "soundMgr", "gameMgr", "panelMgr", "resMgr", "networkMgr", "videoMgr",
    "luaMgr", "timeMgr", "smSdkMgr", "objectPoolMgr", "threadMgr", "shaderMgr", "Shader", "Camera", "Input",
    "Screen", "Object", "Resources", "PlayerPrefsWxEx", "UnityWebRequest", "Animator", "Light",
    "Debugger", "LuaProfiler" }) do
    mockGlobal(n)
end
for line in io.lines("globals.lst") do mockGlobal(line) end
AppConst.DebugMode = false
mockGlobal("DeviceUtil")
DeviceUtil.DeviceType = "Android"

Mathf = {}
package.preload["cjson"] = function()
    -- enough for the plain lists the mod writes itself
    local function decode(text)
        local fn = loadstring("return " .. tostring(text):gsub('"([%w_]+)"%s*:', '["%1"]='):gsub("%[{", "{{"):gsub("}%]", "}}"):gsub("^%[%]$", "{}"))
        local good, value = pcall(fn or error)
        return good and type(value) == "table" and value or {}
    end
    return { decode = decode, encode = function() return "{}" end, encode_sparse_array = function() end,
        encode_empty_table_as_object = function() end, new = function() return require("cjson") end }
end
package.preload["cjson.safe"] = package.preload["cjson"]
for _, n in ipairs({ "lpeg", "pb", "protobuf.c", "socket.core", "mime.core" }) do
    package.preload[n] = function() return mock(n) end
end
local rawLoadfile = loadfile
loadfile = function(path, ...) return rawLoadfile((path:gsub("#A$", "")), ...) end
---------------------------------------------------------------- boot the game
package.preload["Assets/ResSource/Language/en/BaseTips/BaseTips_en"] = function()
    return { GetById = function() return {} end, GetCount = function() return 0 end }
end
if PHONE then dofile("phone_ui.lua") end     -- the strict user interface of the phone instead of mocks
require("tolua")
if PHONE then typeof = function(kind) return kind or Mock("type") end end
require("main")
if PHONE then PhoneTweens() end

-- timers: collected here and fired by frames()
TIMERS = TIMERS or {}
fgui.add_timer = function(interval, rep, func, obj)
    fgui.remove_timer(func, obj)    -- the same callback runs only once at a time, as in FairyGUI
    TIMERS[#TIMERS + 1] = { rep = tonumber(rep) or 0, interval = interval, func = func, obj = obj }
end
fgui.remove_timer = function(func, obj)
    for i = #TIMERS, 1, -1 do
        if TIMERS[i].func == func and TIMERS[i].obj == obj then
            TIMERS[i].removed = true
            table.remove(TIMERS, i)
        end
    end
end

mockGlobal("PrefabLoader")
PrefabLoader.GetMillisecond = function() return 0 end
mockGlobal("Account")
Account.Locale = function() return "en_US" end
local ok, err = xpcall(Main, debug.traceback)
if not ok then print("Main() failed: " .. tostring(err)) end

local url = {
    GetGameKey = function() return "120_110_1_510" end,
    GetSource = function() return "120510" end,
    GetAccountUrl = function() return "http://offline" end,
    GetRightVersion = function() return "kayou" end,
    GetServerDataValue = function() return "" end,
}
url = setmetatable(url, { __index = function(t, k) return function() return "" end end })
CSharpMgr.GetUrlManager = function() return url end

SceneManager.LoadSceneWithCallBack = function(self, scene, cb) SCENE_CALLBACK = cb end

WINDOWS = {}
if not PHONE then UIWindManage.ShowWind = function(name) WINDOWS[#WINDOWS + 1] = name; return mock("wnd." .. name) end end

-- The clock the scripts see: the real one plus the time that passed in frames.
local realTime, realDate, ahead = os.time, os.date, 0
os.time = function(t) if t then return realTime(t) end return realTime() + ahead end
os.date = function(format, t) return realDate(format or "%c", t or os.time()) end

-- Lets n frames pass, each one second long or as long as given: frames(1, 86400) is a day. Clock and timers move together;
-- a timer waits for its interval, so a delay up to a second is due in the next frame.
function frames(n, seconds)
    seconds = seconds or 1
    local Server = package.loaded["Offline/Server"]
    for _ = 1, n or 1 do
        ahead = ahead + seconds
        Server.Pump()
        local due = {}
        for i, t in ipairs(TIMERS) do due[i] = t end
        for _, t in ipairs(due) do
            -- endless timers (rep 0) only run when a test asks for them
            if t.rep > 0 or ENDLESS_TIMERS then
                t.waited = (t.waited or 0) + seconds
                if not t.removed and t.waited >= (tonumber(t.interval) or 0) then
                    t.waited = 0
                    if t.rep == 1 then fgui.remove_timer(t.func, t.obj) end
                    if t.rep > 1 then t.rep = t.rep - 1 end
                    local good, err = xpcall(function() t.func(t.obj) end, debug.traceback)
                    if not good then LOGS[#LOGS + 1] = "E timer: " .. tostring(err) end
                end
            end
        end
    end
end

function flushLog(tag)
    local f = io.open(DATA .. "/offline_log.txt", "r")
    print("---- offline log (" .. (tag or "") .. ")")
    if f then
        local s = f:read("*a")
        f:close()
        print(s:sub(1, 6000))
    end
    local shown = 0
    for _, l in ipairs(LOGS) do
        if l:sub(1, 1) == "E" and not l:find("[OFFLINE]", 1, true) and shown < 15 then
            shown = shown + 1
            print(l:sub(1, 400))
        end
    end
    LOGS = {}
end
