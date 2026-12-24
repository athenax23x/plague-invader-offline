-- A role filter under the faction filter of the hero list: the same component with the same look, both smaller, and the
-- list shows the heroes of the chosen faction and role. Strict user interface.
PHONE = true
dofile("lib.lua")
ENDLESS_TIMERS = true
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.readSystems = { [1000] = true, [1600] = true }
end)
frames(60)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function trouble()
    local list = {}
    for _, line in ipairs(LOGS) do
        if line:find("ERROR in") or line:find("lua error") or line:find("window .- failed") then list[#list + 1] = line:sub(1, 200) end
    end
    return table.concat(list, "; ")
end

-- heroes of every faction and role
local seen = {}
local T = ConfigMgr.Get(ConfigData.BaseHero)
for i = 1, T:GetCount() do
    local r = T:GetByIndex(i)
    local key = r and r.camp .. "/" .. r.profession
    if r and r.officialHero == 1 and r.illustratedOrder > 0 and r.id < 100000 and not seen[key] then
        seen[key] = true
        Api.addHero(r.id)
    end
end
HandlerHero.SendGetHeroList()
frames(20)

local main = UIWindManage.GetWind("WndMainUI")
main:SetMenuClick(MainIconModel.MenuType.Hero)
frames(30)
local page = main.curWind
local camps, roles = page.ComCampSelect, page.offlineRole
check("the hero list has the role filter", roles and roles ~= false and roles.visible == true, roles)
if not (roles and roles ~= false) then report("role_filter") return end

local function types(select)
    local out = {}
    for i = 0, select.listCamp.numItems - 1 do out[#out + 1] = select.listCamp:GetChildAt(i).iTag end
    return table.concat(out, ",")
end
local function item(select, value)
    for i = 0, select.listCamp.numItems - 1 do
        local child = select.listCamp:GetChildAt(i)
        if child.iTag == value then return child end
    end
end
local function press(select, value)
    select:OnCampClick({ data = item(select, value) })
    frames(10)
end
local function shown()
    local camp, role, n = {}, {}, 0
    for _, hero in ipairs(page.heroEntityList) do
        local c = hero:GetCfg()
        camp[c.camp], role[c.profession] = true, true
        n = n + 1
    end
    return camp, role, n
end
local function only(set, value)
    for k in pairs(set) do
        if k ~= value then return false end
    end
    return set[value] == true
end

check("the same component as the faction filter", roles.listCamp.defaultItem == camps.listCamp.defaultItem, roles.listCamp.defaultItem)
local want = { 0 }                   -- the factions this version of the game shows, without its switch to roles
for camp = 1, 6 do
    if HeroModel.GetShowCampMap()[camp] then want[#want + 1] = camp end
end
check("faction row: all and the camps of the game", #want >= 6 and types(camps) == table.concat(want, ","), types(camps))
check("role row: all and the five roles", types(roles) == "0,1,2,3,4,5", types(roles))
check("both are smaller, by the same amount", camps.scaleX < 1 and camps.scaleX == camps.scaleY and roles.scaleX == camps.scaleX
    and roles.scaleY == camps.scaleY, camps.scaleX .. "/" .. roles.scaleX)
local function middle(select) return select.x + select.width * select.scaleX / 2 end
check("both in the middle", math.abs(middle(camps) - page.width / 2) < 2 and math.abs(middle(roles) - page.width / 2) < 2,
    middle(camps) .. "/" .. middle(roles))
local row = camps.height * camps.scaleY
check("the role row is under the faction row", roles.y >= camps.y + row - 6 and roles.y <= camps.y + row + 10, camps.y .. "/" .. roles.y)
check("the list ends above the filters", page.listHero.y + page.listHero.height <= camps.y, page.listHero.y + page.listHero.height)
check("the rows end where the one row ended or above", roles.y + roles.height * roles.scaleY <= 1567 + 140 + (page.height - 1920) + 1,
    roles.y + roles.height * roles.scaleY)
local allRole, allCamp = item(roles, 0), item(camps, 0)
check("the all button looks like the faction one", allRole.title == allCamp.title and tostring(allRole.icon) == tostring(allCamp.icon),
    tostring(allRole.title) .. " " .. tostring(allRole.icon))
check("same frame as a faction button", item(roles, 1):GetController("Ctrl_Bg").selectedIndex == item(camps, 1):GetController("Ctrl_Bg").selectedIndex,
    item(roles, 1):GetController("Ctrl_Bg").selectedIndex)
check("all is chosen at first", item(roles, 0):GetController("Ctrl_Select").selectedIndex == item(camps, 0):GetController("Ctrl_Select").selectedIndex
    and item(roles, 0):GetController("Ctrl_Select").selectedIndex > 0, item(roles, 0):GetController("Ctrl_Select").selectedIndex)

local _, _, everyone = shown()
press(roles, 4)
local camp, role, n = shown()
check("role only: supports of every faction", only(role, 4) and n > 1 and n < everyone, n .. "/" .. everyone)
check("the choice is marked", item(roles, 4):GetController("Ctrl_Select").selectedIndex > 0
    and item(roles, 0):GetController("Ctrl_Select").selectedIndex == 0, item(roles, 4):GetController("Ctrl_Select").selectedIndex)
press(camps, 2)
camp, role, n = shown()
check("faction and role together", only(camp, 2) and only(role, 4), n)
press(roles, 0)
camp, role, n = shown()
check("role back to all keeps the faction", only(camp, 2) and next(role, next(role)) ~= nil, n)
press(roles, 2)
press(camps, 0)
camp, role, n = shown()
check("faction back to all keeps the role", only(role, 2) and next(camp, next(camp)) ~= nil, n)

main:SetMenuClick(MainIconModel.MenuType.World)
frames(20)
main:SetMenuClick(MainIconModel.MenuType.Hero)
frames(30)
page = main.curWind
camps, roles = page.ComCampSelect, page.offlineRole
camp, role, n = shown()
check("opened again: everyone, all chosen", n == everyone and item(roles, 0):GetController("Ctrl_Select").selectedIndex > 0, n)

check("no script error", trouble() == "", trouble())
report("role_filter")
