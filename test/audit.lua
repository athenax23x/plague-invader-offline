-- Finds what never raises an error: fields the game reads but the offline server never sends, and refusals shown to the player.
-- Load it after crawl.lua and before login(); auditReport() prints both lists.
local missing, tips, ids = {}, {}, nil
local function where()
    for level = 3, 9 do
        local i = debug.getinfo(level, "Sl")
        if not i then break end
        local src = i.short_src:match("lua/lua/(.+)%.lua") or i.short_src
        if i.what ~= "C" and not src:find("audit") and not src:find("eventlib") then return src .. ":" .. i.currentline end
    end
    return "?"
end
local function watch(t, path, depth)
    if type(t) ~= "table" or getmetatable(t) or depth > 6 then return end
    for k, v in pairs(t) do
        if type(v) == "table" then watch(v, type(k) == "string" and path .. "." .. k or path .. "[]", depth + 1) end
    end
    setmetatable(t, { __index = function(_, k)
        if type(k) ~= "string" then return nil end
        local key = path .. "." .. k
        missing[key] = missing[key] or {}
        missing[key][where()] = true
    end })
end
local deliver = MinaClientLua.OnNetPacket
MinaClientLua.OnNetPacket = function(index, id, retcode, result)
    if not ids then ids = {} for name, n in pairs(netEventIDs) do ids[n] = name end end
    if retcode == 1 then watch(result, (tostring(ids[id]):gsub("^ProtoI[Dd]_", "")), 1)
    elseif CURRENT then
        local key = "refused " .. tostring(ids[id]) .. ": " .. tostring(result and result.msg)
        tips[key] = tips[key] or CURRENT
    end
    return deliver(index, id, retcode, result)
end
local show = GlobalFunc.ShowTipWin
GlobalFunc.ShowTipWin = function(text, ...)
    local key = "tip " .. where()
    tips[key] = tips[key] or (tostring(CURRENT) .. " " .. tostring(text))
    return show(text, ...)
end
function auditReport()
    local list = {}
    for key, places in pairs(missing) do
        local at = {}
        for p in pairs(places) do at[#at + 1] = p end
        table.sort(at)
        list[#list + 1] = "MISS " .. key .. "  <- " .. table.concat(at, " ", 1, math.min(#at, 3))
    end
    for key, from in pairs(tips) do list[#list + 1] = "TIP " .. key .. "  @ " .. from end
    table.sort(list)
    for _, line in ipairs(list) do io.write(line, "\n") end
end
