-- PI-17: a "dismiss heroes" button on the hero tab, a tier filter on the dismiss page, and nothing lost on the way.
dofile("crawl.lua")
-- A drawn object on the phone knows only what FairyGUI has; anything else is an error there, so it is one here.
local KNOWN = { GComponent = "SetSize SetXY AddChild opaque onClick visible touchable width height x y name",
    GGraph = "SetSize SetXY DrawRect touchable width height x y visible",
    GTextField = "SetSize SetXY text textFormat touchable width height x y visible", TextFormat = "size color bold" }
local made = {}
local function strict(kind)
    local allowed = {}
    for k in KNOWN[kind]:gmatch("%S+") do allowed[k] = true end
    local o = { kind = kind, kids = {}, v = { x = 0, y = 0, width = 0, height = 0, visible = true } }
    if kind == "GTextField" then o.v.textFormat = strict("TextFormat") end
    local function method(k)
        if k == "SetSize" then return function(_, w, h) o.v.width, o.v.height = w, h end end
        if k == "SetXY" then return function(_, x, y) o.v.x, o.v.y = x, y end end
        if k == "AddChild" then return function(_, c) o.kids[#o.kids + 1] = c end end
        if k == "DrawRect" then return function(_, w, h, line, lineColor, color)
            assert(w > 0 and h > 0 and line and lineColor and color, "DrawRect needs five values") o.color = color end end
        if k == "onClick" then return { Set = function(_, fn, me) o.click = function() fn(me, {}) end end } end
    end
    local p = setmetatable({}, { __index = function(_, k)
        if not allowed[k] then error("field or property " .. tostring(k) .. " does not exist") end
        return method(k) or o.v[k]
    end, __newindex = function(_, k, v)
        if not allowed[k] then error("field or property " .. tostring(k) .. " does not exist") end
        o.v[k] = v
    end })
    made[p] = o
    return p
end
for _, kind in ipairs({ "GGraph", "GTextField" }) do _G[kind] = { New = function() return strict(kind) end } end
GComponent.New = function() return strict("GComponent") end
local function label(b) for _, c in ipairs(made[b].kids) do if made[c].kind == "GTextField" then return (made[c].v.text:gsub("\n", " ")) end end end
local function button(text) for b, o in pairs(made) do if o.click and label(b) == text then return o end end end
local function press(text) local b = button(text) if b then b.click() frames(5) end return b ~= nil end

login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 10, 200 end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end

-- released heroes, by camp
local byCamp = {}
local T = ConfigMgr.Get(ConfigData.BaseHero)
for i = 1, T:GetCount() do
    local r = T:GetByIndex(i)
    if r and r.officialHero == 1 and r.illustratedOrder > 0 and r.id < 100000 and r.star == 5 and r.maxStar >= 10 then
        byCamp[r.camp] = byCamp[r.camp] or {}
        table.insert(byCamp[r.camp], r.id)
    end
end
for id, h in pairs(S.heroes) do h.lock = 1 end          -- the starting heroes stay out of the picture
local function hero(baseId, star, lv) return Api.addHero(baseId, star, lv or 1).id end
local A, B = byCamp[1][1], byCamp[4][1]
local best, spare1, spare2 = hero(A, 6, 50), hero(A, 5), hero(A, 5)
local single = hero(B, 5)
local red2a, red2b = hero(B, 7, 20), hero(B, 7)
local crown = hero(byCamp[2][1], 10)
local locked = hero(A, 5)
S.heroes[locked].lock = 1
step("hero list", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_GetHeroList) frames(5) end)

-- the button on the hero tab
local tab
open("WndMainUI")
step("hero tab", function() tab = ComHeroMain.New() tab:OnShown() frames(5) end)
check("the hero tab has the button", button("Buang Hero") ~= nil)
-- the main screen draws the player's avatar and its frame over the left of this row; only the place beside the
-- line-up button is free, whatever the width of the screen
for _, x in ipairs({ 300, 560, 860 }) do
    rawset(tab.btnLineup, "x", x) rawset(tab.btnLineup, "y", 150)
    step("shown with the line-up button at " .. x, function() tab:OnShown() frames(5) end)
    local d, f = button("Buang Hero").v, (button("Top Ascend") or button("Ascend tertinggi")).v
    check("filter clear of the avatar, line-up at " .. x, f.x >= x - 195 and f.x + f.width <= x and f.y == d.y, f.x .. "," .. f.y)
    check("both buttons can be touched, line-up at " .. x, d.x >= x - 195 and (d.x + d.width <= f.x or f.x + f.width <= d.x), d.x .. "+" .. d.width)
end
local function roster(base)
    local ids = {}
    for _, e in ipairs(tab.heroEntityList) do
        if e:BaseId() == base then ids[#ids + 1] = e:Id() end
    end
    return ids
end
local original = #tab.heroEntityList
check("ascend toggle available", press("Top Ascend"))
check("one best copy per hero, including level ties", #roster(A) == 1 and roster(A)[1] == best
    and #roster(B) == 1 and roster(B)[1] == red2a)
local sorted = true
for i = 2, #tab.heroEntityList do
    if tab.heroEntityList[i]:Star() > tab.heroEntityList[i-1]:Star() then sorted = false end
end
check("highest ascend first", sorted and tab.heroEntityList[1]:Id() == crown)
tab:OnCampClick(1, PROFESSION.All)
check("camp survives highest filter", #roster(A) == 1 and #roster(B) == 0)
tab:OnCampClick(CAMP_TYPE.All, PROFESSION.All)
press("Top Ascend")
check("restore full roster", #tab.heroEntityList == original and #roster(A) > 1)
local asked
local show = UIWindManage.ShowWind
UIWindManage.ShowWind = function(name, param, ...) asked = { name = name, param = param } return show(name, param, ...) end
step("press it", function() press("Buang Hero") end)
check("it opens the dismiss page", asked and asked.name == "WndRebirthMain" and asked.param.type == HREO_TAB.Break, asked and asked.name)

-- the simulator's lists forget where they were put
require "UI/Equip/ComHeroBreak"
local bind = ComHeroBreak.BindEvent
ComHeroBreak.BindEvent = function(page, ...)
    local l = page.listHero
    for k, v in pairs({ x = 40, y = 300, width = 1000, height = 1200 }) do rawset(l, k, v) end
    rawset(l, "SetXY", function(o, x, y) rawset(o, "x", x) rawset(o, "y", y) end)
    rawset(l, "SetSize", function(o, w, h) rawset(o, "width", w) rawset(o, "height", h) end)
    return bind(page, ...)
end
open("WndRebirthMain", { type = HREO_TAB.Break })
local page
step("dismiss page", function()
    local w = shown.WndRebirthMain
    if w.curHeroTab ~= HREO_TAB.Break then w:OnListMenuClick(HREO_TAB.Break) end
    frames(60)
    page = w.curItem
end)
local function has(id) for _, e in ipairs(page.tbHeroEntity) do if e:Id() == id then return true end end return false end
local function picked() local n = 0 for _ in pairs(page.tbSelectId) do n = n + 1 end return n end
check("every star is listed", has(best) and has(single) and has(crown), #page.tbHeroEntity)
check("locked heroes are not listed", not has(locked))
check("nine tiers", button("Semua") and button("Basic 3") and button("Basic 4") and button("Basic 5") and button("Merah 1")
    and button("Merah 2") and button("Merah 3") and button("Merah 4") and button("Mahkota"))
check("the list makes room for the tiers", page.listHero.y > 360 and page.listHero.y + page.listHero.height == 1500, page.listHero.y)
local y = page.listHero.y
step("shown again", function() page:OnHide() page:OnShown() frames(60) end)
check("room is made only once", page.listHero.y == y, page.listHero.y)
check("duplicate toggle available", press("Duplikat saja"))
check("duplicates exclude winners and locked copies", has(spare1) and has(spare2) and has(red2b)
    and not has(best) and not has(locked) and not has(red2a) and not has(crown))
S.formations[999] = { type = 999, heroListStr = spare1 .. ",1;" }
local slots = S.progress.slots
local oldSlot = slots[1].heroId
slots[1].heroId = spare2
press("Pilih hingga 100")
check("skip formation and resonance", not has(spare1) and not has(spare2) and picked() == 2, picked())
step("reject mixed batch", function() HandlerHero.SendHeroBreak(single .. "," .. spare1) end)
check("mixed batch rejected in full", S.heroes[single] and S.heroes[spare1])
step("reject resonance", function() HandlerHero.SendHeroBreak(tostring(spare2)) end)
check("resonance hero stays", S.heroes[spare2] ~= nil)
slots[1].heroId = oldSlot
S.formations[999] = nil
press("Duplikat saja")
check("leaving duplicate mode clears selection", picked() == 0 and has(best))

press("Basic 5")
check("tier Basic 5", has(spare1) and has(single) and not has(best) and not has(crown) and not has(red2a))
step("quick select", function() page:OnOnekeyClick() end)
check("quick select takes doubles only", page.tbSelectId[spare1] and page.tbSelectId[spare2] and page.tbSelectId[single], picked())
press("Merah 2")
check("another tier starts with nothing selected", picked() == 0, picked())
check("tier Merah 2", has(red2a) and has(red2b) and #page.tbHeroEntity == 2, #page.tbHeroEntity)
step("quick select", function() page:OnOnekeyClick() end)
check("the strongest copy stays", not page.tbSelectId[red2a] and page.tbSelectId[red2b], picked())
press("Mahkota")
step("quick select", function() page:OnOnekeyClick() end)
check("a hero without a double is not selected", picked() == 0, picked())

-- red heroes ask first
press("Merah 2")
step("quick select", function() page:OnOnekeyClick() end)
asked = nil
step("dismiss", function() page:OnBreakClick() frames(5) end)
check("a red hero needs a confirmation", asked and asked.name == "WndCommonTip" and S.heroes[red2b] ~= nil, asked and asked.name)

-- what comes back, for a hero of a camp the table has no reward for; its gear returns to the bag
local paid
local grant = HandlerHero and BagModel.OnShowReward
BagModel.OnShowReward = function(tag, list, ...) if tostring(tag):find("HeroBreak") then paid = list end return grant(tag, list, ...) end
local worn = { id = 987654, toyId = ConfigMgr.Get(ConfigData.BaseToy):GetByIndex(1).id, star = 1, heroId = red2b, count = 1 }
Api.save().gear.toy[worn.id] = worn
step("yes", function() if asked and asked.param and asked.param.sureFun then asked.param.sureFun() end frames(10) end)
check("dismissed", S.heroes[red2b] == nil and S.heroes[red2a] ~= nil)
check("camp 4 pays like the others", paid and #paid >= 3, paid and #paid)
check("its gear is free again", worn.heroId == 0, worn.heroId)

step("server refuses a locked hero", function() HandlerHero.SendHeroBreak(tostring(locked)) frames(5) end)
check("a locked hero stays", S.heroes[locked] ~= nil)

-- many at once
local many = {}
local basic
local owned = {}
for _, h in pairs(S.heroes) do owned[h.baseId] = true end
for i = 1, T:GetCount() do
    local r = T:GetByIndex(i)
    if r and not owned[r.id] and r.officialHero == 1 and r.illustratedOrder > 0 and r.id < 100000 and r.star == 3 then basic = r.id break end
end
for i = 1, 130 do many[i] = hero(basic or byCamp[3][1], 3) end
print("basic hero", basic)
step("hero list", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_GetHeroList) frames(5) end)
press("Basic 3")
step("quick select", function() page:OnOnekeyClick() end)
check("100 at once", picked() == 100, picked() .. " of " .. #page.tbHeroEntity)
asked = nil
step("dismiss", function() page:OnBreakClick() frames(10) end)
local left = 0
for _, id in ipairs(many) do if S.heroes[id] then left = left + 1 end end
check("basic heroes go without a question", left == 30 and not (asked and asked.name == "WndCommonTip"), left)
press("Pilih hingga 100")
check("next batch keeps the oldest tied copy", picked() == 29 and not has(many[1]), picked())
asked = nil
page:OnBreakClick()
local confirm = asked and asked.name == "WndCommonTip" and asked.param.sureFun
check("duplicate mode asks before deleting basic copies", confirm and S.heroes[many[130]])
press("Semua")
if confirm then confirm() frames(5) end
check("stale confirmation cannot dismiss a different selection", S.heroes[many[130]] and picked() == 0)
press("Basic 3")
press("Pilih hingga 100")
page:OnBreakClick()
if asked and asked.param and asked.param.sureFun then asked.param.sureFun() frames(10) end
left = 0
for _, id in ipairs(many) do if S.heroes[id] then left = left + 1 end end
check("final batch retains exactly one copy", left == 1 and S.heroes[many[1]] and not has(many[1]), left)
report("hero_trash")
