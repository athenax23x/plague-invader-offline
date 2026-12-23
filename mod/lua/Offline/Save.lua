-- Offline save: a plain Lua table written to the app's external files dir.
local Save = {}

local path = UnityEngine.Application.persistentDataPath .. "/offline_save.lua"
Save.path = path
local tmp, backup, unreadable = path .. ".tmp", path .. ".bak", path .. ".bad"
local current      -- the file that holds the newest usable record, false if none; nil before the first look

local DEPTH = 200       -- Lua reads no deeper tables back

-- false when the value cannot be written: a table inside itself or nested too deep. `open`: the tables around this one.
local function ser(v, out, open, depth)
    local t = type(v)
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then
            out[#out + 1] = "0"
        else
            out[#out + 1] = string.format("%.17g", v)
        end
    elseif t == "boolean" then
        out[#out + 1] = tostring(v)
    elseif t == "string" then
        out[#out + 1] = string.format("%q", v)
    elseif t == "table" then
        if open[v] or depth >= DEPTH then return false end
        open[v] = true
        out[#out + 1] = "{"
        for k, x in pairs(v) do
            local kt, xt = type(k), type(x)
            local endless = kt == "number" and (k ~= k or k == math.huge or k == -math.huge)     -- would become key 0
            if (kt == "number" or kt == "string") and not endless and (xt == "number" or xt == "string" or xt == "boolean" or xt == "table") then
                out[#out + 1] = "["
                ser(k, out)
                out[#out + 1] = "]="
                if ser(x, out, open, depth + 1) == false then return false end
                out[#out + 1] = ",\n"
            end
        end
        out[#out + 1] = "}"
        open[v] = nil
    else
        out[#out + 1] = "nil"
    end
end

local function readFile(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

-- what counts as a save; anything less starts a new game
local function usable(t) return type(t) == "table" and type(t.heroes) == "table" end

local function parse(s)
    if not s or s == "" then return nil end
    local chunk = loadstring("return " .. s)
    if not chunk then return nil end
    setfenv(chunk, {})
    local ok, t = pcall(chunk)
    if ok and usable(t) then return t end
    return nil
end

function Save.Load()
    for _, p in ipairs({ path, tmp, backup }) do
        local data = parse(readFile(p))
        if data then
            current = p
            return data
        end
    end
    current = false
end

-- Only while `path` holds no usable record: takes the broken file out of the way, for a look later. A rename replaces its
-- target on Android but fails on Windows, so the place is made free first.
local function setAside()
    os.remove(unreadable)
    os.rename(path, unreadable)
end

-- The file named by `current` is never removed or overwritten before another file holds a complete record.
function Save.Write(data)
    if not usable(data) then return false end
    local out = {}
    if ser(data, out, {}, 0) == false then return false end
    local text = table.concat(out)
    if not parse(text) then return false end          -- could not be loaded again: every file stays as it is
    if current == nil then Save.Load() end
    if current == tmp then
        setAside()
        if not os.rename(tmp, path) then return false end
        current = path
    end
    local f = io.open(tmp, "wb")
    if not f then return false end
    local wrote = f:write(text)
    local closed = f:close()
    if not wrote or not closed then
        os.remove(tmp)
        return false
    end
    if current == path then
        os.remove(backup)
        if os.rename(path, backup) then current = backup end
    else
        setAside()                        -- keeps the backup
    end
    if not os.rename(tmp, path) then
        current = current or tmp
        return false
    end
    current = path
    return true
end

return Save
