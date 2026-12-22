-- PI-02: a usable save must survive every interruption of a write. Needs no game files: luajit test/save.lua [Save.lua]
local source = arg[1] or (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../mod/lua/Offline/Save.lua"
local dir = os.tmpname()
os.remove(dir)
assert(os.execute("mkdir '" .. dir .. "'") == 0)
UnityEngine = { Application = { persistentDataPath = dir } }
local P = dir .. "/offline_save.lua"
local FILES = { P, P .. ".tmp", P .. ".bak", P .. ".bad" }

local real = { open = io.open, rename = os.rename, remove = os.remove }
local function put(path, text)
    real.remove(path)
    if text then local f = assert(real.open(path, "wb")) f:write(text) f:close() end
end
local function record(v) return "{[\"heroes\"]={},[\"v\"]=" .. v .. ",\n}" end

-- the n-th change to the disk either kills the game (state stays as it is) or fails with an error value
local function interrupt(n, how)
    local count = 0
    local function hit()
        count = count + 1
        if count ~= n then return false end
        if how == "killed" then error("killed", 0) end
        return true
    end
    os.rename = function(a, b) if hit() then return nil, "failed" end return real.rename(a, b) end
    os.remove = function(a) if hit() then return nil, "failed" end return real.remove(a) end
    io.open = function(path, mode)
        if not (mode or "r"):find("w") then return real.open(path, mode) end
        if hit() then return nil, "failed" end
        local f = real.open(path, mode)
        return { write = function(_, text)
            local good, stop = pcall(hit)
            if good and not stop then return f:write(text) end
            f:write(text:sub(1, #text / 2))
            if not good then f:close() error("killed", 0) end
            return nil, "no space"
        end, close = function()
            f:close()
            if hit() then return nil, "no space" end
            return true
        end }
    end
    return function() io.open, os.rename, os.remove = real.open, real.rename, real.remove return count >= n end
end
local function start() return dofile(source) end          -- a fresh start of the game
local function value(t) return type(t) == "table" and t.heroes and t.v or nil end

local bad, checks, shown = 0, 0, {}
local function expect(group, good, detail)
    checks = checks + 1
    if good then return end
    bad = bad + 1
    shown[group] = (shown[group] or 0) + 1
    if shown[group] <= 3 then print("FAIL " .. group .. ": " .. detail) end
end

local KINDS = { { "missing" }, { "broken", "{[\"heroes\"]={" }, { "empty", "" }, { "blank", "{}" }, { "usable" } }
local function each(fn)
    for _, p in ipairs(KINDS) do for _, t in ipairs(KINDS) do for _, b in ipairs(KINDS) do
        local function set()
            put(P, p[1] == "usable" and record(3) or p[2])
            put(P .. ".tmp", t[1] == "usable" and record(2) or t[2])
            put(P .. ".bak", b[1] == "usable" and record(1) or b[2])
            put(P .. ".bad", nil)
        end
        local best = p[1] == "usable" and 3 or t[1] == "usable" and 2 or b[1] == "usable" and 1 or nil
        fn(set, best, "primary " .. p[1] .. ", tmp " .. t[1] .. ", backup " .. b[1])
    end end end
end

each(function(set, best, name)
    set()
    expect("load", value(start().Load()) == best, name .. " -> " .. tostring(value(start().Load())) .. ", wanted " .. tostring(best))
    set()
    local save = start()
    save.Load()
    for v = 11, 13 do
        expect("write", save.Write({ heroes = {}, v = v }) and value(start().Load()) == v, name)
    end
end)

for _, how in ipairs({ "killed", "failed" }) do
    each(function(set, best, name)
        for step = 1, 12 do
            set()
            local save = start()
            local had = value(save.Load())
            local restore = interrupt(step, how)
            local good, wrote = pcall(save.Write, { heroes = {}, v = 11 })
            local reached = restore()
            local where = name .. ", " .. how .. " at step " .. step
            local now = value(start().Load())
            -- the old record or the newer one, never less
            expect("survives", not best or now == 11 or (now or 0) >= best, where .. " -> " .. tostring(now) .. ", had " .. tostring(best))
            if good and wrote then expect("reported", now == 11, where .. " -> success reported, loaded " .. tostring(now)) end
            if not reached then break end
            -- the same thing again right after: by a new start, or by the running game
            for again = 1, 12 do
                set()
                save = start()
                save.Load()
                restore = interrupt(step, how)
                pcall(save.Write, { heroes = {}, v = 11 })
                restore()
                if how == "killed" then save = start() save.Load() end
                restore = interrupt(again, how)
                pcall(save.Write, { heroes = {}, v = 12 })
                local more = restore()
                now = value(start().Load())
                expect("survives twice", not best or (now or 0) >= best, where .. " and " .. again .. " -> " .. tostring(now) .. ", had " .. tostring(best))
                if how == "killed" then save = start() save.Load() end
                expect("later write", save.Write({ heroes = {}, v = 13 }) and value(start().Load()) == 13, where .. " and " .. again)
                if not more then break end
            end
        end
    end)
end

-- data that could not be loaded again is refused and changes nothing
for _, wrong in ipairs({ false, "text", {}, { v = 71 }, { heroes = false, v = 71 }, { heroes = "", v = 71 } }) do
    put(P, record(3)) put(P .. ".tmp", nil) put(P .. ".bak", record(2)) put(P .. ".bad", nil)
    local save = start()
    save.Load()
    for try = 1, 3 do
        local good, wrote = pcall(save.Write, wrong)
        local f = real.open(P .. ".bak", "rb")
        local kept = f and f:read("*a") == record(2)
        if f then f:close() end
        expect("refused", good and wrote == false and value(start().Load()) == 3 and kept, type(wrong) .. " heroes " .. type(type(wrong) == "table" and wrong.heroes) .. ", try " .. try)
    end
    expect("write after a refusal", save.Write({ heroes = {}, v = 4 }) and value(start().Load()) == 4, type(wrong))
end

-- what is written comes back
local save = start()
local odd = { heroes = { [101] = { id = 101, name = "a\"b\\c\nd\0e" } }, v = 1.5, on = true, deep = { { { 7 } } } }
save.Write(odd)
local back = start().Load()
expect("content", back.heroes[101].name == odd.heroes[101].name and back.v == 1.5 and back.on == true and back.deep[1][1][1] == 7, "differs")

for _, path in ipairs(FILES) do real.remove(path) end
real.remove(dir)
print(checks .. " checks, " .. bad .. " failed")
os.exit(bad == 0 and 0 or 1)
