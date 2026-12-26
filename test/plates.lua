-- Buttons and labels the mod draws out of plain FairyGUI objects, for the tests of the fight controls. As on the phone,
-- anything FairyGUI does not have is an error. PLATES: press(text) and find(text) by what a visible button says.
local KNOWN = { GComponent = "SetSize SetXY AddChild opaque onClick visible touchable width height x y name",
    GGraph = "SetSize SetXY DrawRect DrawEllipse touchable width height x y visible",
    GTextField = "SetSize SetXY text textFormat touchable width height x y visible", TextFormat = "size color bold" }
local made = {}
local function strict(kind)
    local allowed = {}
    for k in KNOWN[kind]:gmatch("%S+") do allowed[k] = true end
    local o = { kind = kind, kids = {}, v = { x = 0, y = 0, width = 0, height = 0, visible = true, touchable = true } }
    if kind == "GTextField" then o.v.textFormat = strict("TextFormat") end
    local p
    local function method(k)
        if k == "SetSize" then return function(_, w, h) o.v.width, o.v.height = w, h end end
        if k == "SetXY" then return function(_, x, y) assert(x == x and y == y) o.v.x, o.v.y = x, y end end
        if k == "AddChild" then return function(_, c) o.kids[#o.kids + 1] = c if made[c] then made[c].up = p end end end
        if k == "DrawRect" then return function(_, w, h, line, lineColor, color)
            assert(w > 0 and h > 0 and line and lineColor and color, "DrawRect needs five values") o.color = color end end
        if k == "DrawEllipse" then return function(_, w, h, color) assert(w > 0 and h > 0 and color) o.color = color end end
        if k == "onClick" then return { Set = function(_, fn, me) o.click = function() fn(me, {}) end end } end
    end
    p = setmetatable({}, { __index = function(_, k)
        if not allowed[k] then error("field or property " .. tostring(k) .. " does not exist") end
        return method(k) or o.v[k]
    end, __newindex = function(_, k, v)
        if not allowed[k] then error("field or property " .. tostring(k) .. " does not exist") end
        o.v[k] = v
    end })
    made[p] = o
    return p
end
for _, kind in ipairs({ "GGraph", "GTextField", "GComponent" }) do _G[kind] = { New = function() return strict(kind) end } end
local function seen(o) while o do if not o.v.visible then return false end o = o.up and made[o.up] end return true end
local function label(o) for _, c in ipairs(o.kids) do if made[c].kind == "GTextField" then return made[c].v.text end end end
PLATES = {}
function PLATES.find(text, any)
    for _, o in pairs(made) do
        if o.kind == "GComponent" and (any or o.click) and seen(o) and label(o) == text then return o end
    end
end
function PLATES.press(text)
    local o = PLATES.find(text)
    if o and o.v.touchable then o.click() end
    return o ~= nil
end
