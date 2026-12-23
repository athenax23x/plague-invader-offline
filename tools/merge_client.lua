-- Makes the client the offline mod runs on: Idle Survivors' scripts, tables and texts, with Plague Invader's campaign.
--
-- usage: luajit merge_client.lua PLAGUE_WORK IDLE_WORK OUT
--
-- Both games are one program: every script of Plague Invader is also in Idle Survivors, which has 295 more. What Idle
-- took away again made room for its street board, and this mod has no street board. So the stages, tasks, player levels
-- and prizes are Plague's here, and the features the board had closed get their old conditions back.
--
-- The work folders hold the owner's own files (see tools/extract.py) and nothing of them is kept in this repository.
local PLAGUE, IDLE, OUT = arg[1], arg[2], arg[3]
assert(OUT, "usage: luajit merge_client.lua PLAGUE_WORK IDLE_WORK OUT")
local TABLES = "/cfg/assets/code/luaframework/lua/configs/luatxt/"

-- Plague's rows and columns win; rows and columns only Idle has stay
local CAMPAIGN = { "basechapter", "basecheckpoint", "basemaintask", "baserolelevel", "basegift", "basecondition",
    "baseachievementtask", "basedailytask", "basevip", "basevipeffect", "baseminigamereward", "basecarrierevolvetask",
    "basecamptower", "basesystem", "basecarrierskin", "basecarrierparts" }
-- Idle's rows win; rows only Plague has come back
local ROWS = { "baseevent", "baseshop", "basegiftfilter", "basebuff", "basebuffpart" }
-- columns that only serve the street board
local BOARD = { needMonoplyLaps = true }
-- a condition no player can meet: the feature is closed
local CLOSED = "9990000"

-- script lines Idle switched off, or on, for the board: { file, old text, new text }
local EDITS = {
    -- the bubbles of city events on the map, and what a tap on a cleared city shows
    { "ui/mainui/commaplist", "    if true then return end\n", "" },
    { "ui/mainui/commaplist", "            -- UIWindManage.ShowWind(\"WndCityBuildDetail\"", "            UIWindManage.ShowWind(\"WndCityBuildDetail\"" },
    -- the Game Machine
    { "model/rolesystemopenmodel", "        isOpen = false\n", "" },
    { "model/rolesystemopenmodel", "        --大富翁版本屏蔽游戏机入口\n", "        if isOpen then return true, des end\n" },
}

local function run(...)
    local ok = os.execute(table.concat({ ... }, " "))
    assert(ok == 0 or ok == true, "failed: " .. table.concat({ ... }, " "))
end
-- the same order in every run, so the same input always gives the same files
local function ordered(t)
    local keys, i = {}, 0
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        if type(a) == type(b) and type(a) ~= "boolean" then return a < b end
        return type(a) < type(b)
    end)
    return function()
        i = i + 1
        return keys[i], t[keys[i]]
    end
end
local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local function read(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return (s:gsub("^\239\187\191", ""):gsub("\r\n", "\n"))
end
local function write(path, s)
    local f = assert(io.open(path, "wb"))
    f:write(s)
    f:close()
end

---------------------------------------------------------------- reading
-- { name, columns = {name -> position}, kinds = {name -> type}, rows = {{column -> value}}, at = {id -> row number}, max, size, parts }
local pending
LuaStaticUtil = {}
function LuaStaticUtil:Ex(_, rows, _, columns, kinds, count, split, max, strings)
    pending = { rows = rows, columns = columns, kinds = kinds, count = count, split = split, max = max, strings = strings }
end
local function load(root, name)
    local result
    for part = 0, 99 do
        local file = name .. (part > 0 and "_" .. part or "") .. ".lua.txt"
        local source = read(root .. TABLES .. file)
        if not source then break end
        pending = nil
        assert(loadstring(source, "=" .. file))()
        assert(pending, "no table in " .. file)
        local t = pending
        if part == 0 then
            result = { name = t.split.name, columns = t.columns, kinds = t.kinds, strings = t.strings, max = t.max or {},
                size = t.split.count, rows = {}, at = {} }
        end
        result.parts = part + 1
        for _, raw in ipairs(t.rows) do
            local row = {}
            for column, position in pairs(result.columns) do
                local value = raw[position]
                if value ~= nil and result.kinds[column] == "string" and result.strings then value = result.strings[value] end
                row[column] = value
            end
            result.rows[#result.rows + 1] = row
            if row.id ~= nil then result.at[row.id] = #result.rows end
        end
    end
    return result
end

-- Plague names its texts by key, Idle by number: Plague's rows carry the English text itself. Only the key, Chinese and
-- English are read, because a few of the other languages have quotes that do not load.
local english = {}
for part = 0, 99 do
    local source = read(PLAGUE .. TABLES .. "basei18n" .. (part > 0 and "_" .. part or "") .. ".lua.txt")
    if not source then assert(part > 0, "Plague's texts are missing") break end
    for row in source:gmatch('\n%s*{("[^\n]*)') do
        local at, words = 0, {}
        for i = 1, 3 do
            local from = row:find('"', at + 1, true)
            at = from + 1
            while row:sub(at, at) ~= '"' do at = row:find('["\\]', row:sub(at, at) == "\\" and at + 2 or at + 1) end
            words[i] = row:sub(from, at)
        end
        english[loadstring("return " .. words[1])()] = loadstring("return " .. words[3])()
    end
end
local function speak(t)
    for _, row in ipairs(t.rows) do
        for column, kind in pairs(t.kinds) do
            if kind == "i18n" and type(row[column]) == "string" then row[column] = english[row[column]] or "" end
        end
    end
end

---------------------------------------------------------------- writing
local function value(v)
    if type(v) == "string" then return (string.format("%q", v):gsub("\\\n", "\\n"):gsub("\r", "\\r")) end
    if type(v) == "table" then
        local out = {}
        for k, x in ordered(v) do out[#out + 1] = "[" .. value(k) .. "]=" .. value(x) end
        return "{" .. table.concat(out, ",") .. "}"
    end
    if type(v) == "number" then return v == math.floor(v) and string.format("%.0f", v) or string.format("%.14g", v) end
    return tostring(v)
end
local function save(t, name)
    local order = {}
    for column, position in pairs(t.columns) do order[position] = column end
    local count, per = #t.rows, t.size
    local split = t.parts > 1
    assert(not split or count <= per * t.parts, name .. " needs one more part")
    for part = 0, t.parts - 1 do
        local class = t.name .. (part > 0 and "_" .. part or "")
        local out = { class .. "={}\nLuaStaticUtil:Ex(\n" .. class .. ",\n{\n" }
        for i = split and part * per + 1 or 1, split and math.min(count, (part + 1) * per) or count do
            local cells = {}
            for position = 1, #order do
                local v = t.rows[i][order[position]]
                cells[position] = v == nil and "nil" or value(v)
            end
            out[#out + 1] = "{" .. table.concat(cells, ",") .. "},\n"
        end
        out[#out + 1] = "},\n"
        if part == 0 then
            local ids = {}
            for i, row in ipairs(t.rows) do if row.id ~= nil then ids[#ids + 1] = "[" .. value(row.id) .. "]=" .. i end end
            out[#out + 1] = "{" .. table.concat(ids, ",") .. "},\n" .. value(t.columns) .. ",\n" .. value(t.kinds) .. ",\n"
        else
            out[#out + 1] = "{},\n{},\n{},\n"
        end
        out[#out + 1] = count .. ",\n{name=" .. value(t.name) .. ",index=" .. part .. ",count=" .. per .. "},\n" .. value(t.max) .. "\n)\nreturn " .. class .. "\n"
        write(OUT .. TABLES .. name .. (part > 0 and "_" .. part or "") .. ".lua.txt", table.concat(out))
    end
end

---------------------------------------------------------------- merging
local function largest(a, b)
    local out = {}
    for _, t in ipairs({ a, b }) do
        for k, v in pairs(t) do if type(v) == "number" and v > (out[k] or -math.huge) then out[k] = v end end
    end
    return out
end
local function sorted(rows)
    for i = 2, #rows do if not (type(rows[i].id) == "number" and rows[i - 1].id < rows[i].id) then return false end end
    return true
end
local function empty(kind) return kind == "string" and "" or 0 end

local function merge(name, plagueWins)
    local plague, idle = load(PLAGUE, name), load(IDLE, name)
    assert(plague and idle, "missing table " .. name)
    speak(plague)
    local inOrder = sorted(plague.rows) and sorted(idle.rows)
    local back, changed = 0, 0
    for _, row in ipairs(plague.rows) do
        local at = idle.at[row.id]
        local target = idle.rows[at or 0]
        if not target then
            target = {}
            for column, kind in pairs(idle.kinds) do target[column] = row[column] == nil and empty(kind) or row[column] end
            idle.rows[#idle.rows + 1] = target
            back = back + 1
        elseif plagueWins and not (name == "basesystem" and tostring(row.condition) == CLOSED) then
            for column in ordered(plague.columns) do
                if idle.columns[column] then target[column] = row[column] end
            end
            changed = changed + 1
        end
    end
    -- a column only Plague has goes to the end
    local last = 0
    for _, position in pairs(idle.columns) do last = math.max(last, position) end
    for column in ordered(plague.columns) do
        if not idle.columns[column] then
            last = last + 1
            idle.columns[column], idle.kinds[column] = last, plague.kinds[column]
            for _, row in ipairs(idle.rows) do
                local own = plague.rows[plague.at[row.id] or 0]
                row[column] = own and own[column] or empty(plague.kinds[column])
            end
        end
    end
    for column in pairs(BOARD) do
        if idle.columns[column] then for _, row in ipairs(idle.rows) do row[column] = empty(idle.kinds[column]) end end
    end
    if inOrder then table.sort(idle.rows, function(a, b) return a.id < b.id end) end
    idle.max = largest(plague.max, idle.max)
    save(idle, name)
    print(string.format("%-22s %5d rows, %d of Plague back, %d with Plague's numbers", name, #idle.rows, back, changed))
end

run("rm -rf", quote(OUT))
run("mkdir -p", quote(OUT))
run("cp -r", quote(IDLE .. "/lua"), quote(IDLE .. "/cfg"), quote(OUT .. "/"))
for _, name in ipairs(CAMPAIGN) do merge(name, true) end
for _, name in ipairs(ROWS) do merge(name, false) end
for _, edit in ipairs(EDITS) do
    local path = OUT .. "/lua/lua/" .. edit[1] .. ".lua.txt"
    local source = assert(read(path), "missing script " .. edit[1])
    local from, to = source:find(edit[2], 1, true)
    assert(from and not source:find(edit[2], to + 1, true), "the line to change is not there once: " .. edit[1])
    write(path, source:sub(1, from - 1) .. edit[3] .. source:sub(to + 1))
end
print("scripts changed: " .. #EDITS)
