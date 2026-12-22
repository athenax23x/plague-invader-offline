-- Offline save: a plain Lua table written to the app's external files dir.
local Save = {}

local path = UnityEngine.Application.persistentDataPath .. "/offline_save.lua"
Save.path = path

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

local function parse(s)
    if not s or s == "" then return nil end
    local chunk = loadstring("return " .. s)
    if not chunk then return nil end
    setfenv(chunk, {})
    local ok, t = pcall(chunk)
    if ok and type(t) == "table" then return t end
    return nil
end

function Save.Load()
    return parse(readFile(path)) or parse(readFile(path .. ".bak"))
end

function Save.Write(data)
    local out = {}
    ser(data, out)
    local f = io.open(path .. ".tmp", "wb")
    if not f then return false end
    local wrote = f:write(table.concat(out))
    local closed = f:close()
    if not wrote or not closed then
        os.remove(path .. ".tmp")
        return false
    end
    os.remove(path .. ".bak")
    os.rename(path, path .. ".bak")
    if not os.rename(path .. ".tmp", path) then return false end
    return true
end

return Save
