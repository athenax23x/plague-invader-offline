-- Offline save: a plain Lua table written to the app's external files dir.
local Save = {}

local path = UnityEngine.Application.persistentDataPath .. "/offline_save.lua"
Save.path = path
local tmp, backup, unreadable = path .. ".tmp", path .. ".bak", path .. ".bad"
local current      -- the file that holds the newest usable record, false if none; nil before the first look

local function ser(v, out)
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
        out[#out + 1] = "{"
        for k, x in pairs(v) do
            local kt, xt = type(k), type(x)
            if (kt == "number" or kt == "string") and (xt == "number" or xt == "string" or xt == "boolean" or xt == "table") then
                out[#out + 1] = "["
                ser(k, out)
                out[#out + 1] = "]="
                ser(x, out)
                out[#out + 1] = ",\n"
            end
        end
        out[#out + 1] = "}"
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

-- The file named by `current` is never removed or overwritten before another file holds a complete record.
function Save.Write(data)
    if not usable(data) then return false end
    if current == nil then Save.Load() end
    if current == tmp then
        if not os.rename(tmp, path) then return false end
        current = path
    end
    local out = {}
    ser(data, out)
    local f = io.open(tmp, "wb")
    if not f then return false end
    local wrote = f:write(table.concat(out))
    local closed = f:close()
    if not wrote or not closed then
        os.remove(tmp)
        return false
    end
    if current == path then
        os.remove(backup)
        if os.rename(path, backup) then current = backup end
    else
        os.rename(path, unreadable)       -- keeps the backup, and the broken file for a look
    end
    if not os.rename(tmp, path) then
        current = current or tmp
        return false
    end
    current = path
    return true
end

return Save
