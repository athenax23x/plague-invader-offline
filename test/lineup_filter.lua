-- The lineup screen before a fight has the same role filter under its faction filter as the hero list, and lists the
-- heroes of the chosen faction and role. Strict user interface.
PHONE = true
dofile("lib.lua")
ENDLESS_TIMERS = true
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.readSystems = { [1000] = true, [1600] = true }
end)
frames(60)
local Server = package.loaded["Offline/Server"]
local Api = Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function trouble()
    local list = {}
    for _, line in ipairs(LOGS) do
        if line:find("ERROR in") or line:find("lua error") or line:find("window .- failed") or line:find("role filter") then list[#list + 1] = line:sub(1, 200) end
    end
    return table.concat(list, "; ")
end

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
-- the formation screen is opened on its own scene, which the harness cannot load, and places 3D models in it
function SceneManager:LoadingEnvironment(_, _, _, done) if done then done() end end
BattleFormationModelMgr = setmetatable({}, { __index = function() return function() end end })

local screen
local function open()
    BattleFormationModel.OpenWnd({ formationType = FORMATION_LOG_TYPE.Attack, battleType = BattleType.EBoss })
    frames(30)
    screen = UIWindManage.GetWind("WndBattleFormation")
end
open()
check("the lineup screen is open", screen ~= nil)
local camps, roles = screen.ComCampSelect, screen.offlineRole
check("the lineup screen has the role filter", roles and roles ~= false and roles.visible == true, roles)
if not (roles and roles ~= false) then report("lineup_filter") return end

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
    for _, hero in ipairs(screen.showListData) do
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

check("role row: all and the five roles", types(roles) == "0,1,2,3,4,5", types(roles))
check("no switch to roles in the faction row", not item(camps, CAMP_TYPE.Pro), types(camps))
check("the same component as the faction filter", roles.listCamp.defaultItem == camps.listCamp.defaultItem, roles.listCamp.defaultItem)
check("both are smaller, by the same amount", camps.scaleX < 1 and camps.scaleX == camps.scaleY and roles.scaleX == camps.scaleX
    and roles.scaleY == camps.scaleY, camps.scaleX .. "/" .. roles.scaleX)
local function middle(select) return select.x + select.width * select.scaleX / 2 end
check("both in the middle", math.abs(middle(camps) - screen.width / 2) < 2 and math.abs(middle(roles) - screen.width / 2) < 2,
    middle(camps) .. "/" .. middle(roles))
local row = camps.height * camps.scaleY
check("the role row is under the faction row", roles.y >= camps.y + row - 6 and roles.y <= camps.y + row + 10, camps.y .. "/" .. roles.y)
check("the list ends above the filters", screen.ComListHero.y + screen.ComListHero.height <= camps.y
    and screen.ComListHero.y + screen.listHero.height <= camps.y + 30, screen.ComListHero.y + screen.ComListHero.height .. " / " .. camps.y)
check("the list is still high enough for a hero", screen.listHero.height >= 240, screen.listHero.height)
check("the role row ends above the buttons", roles.y + row <= screen.btnSave.y + 1, roles.y + row .. " / " .. screen.btnSave.y)

press(roles, 0)
local _, _, everyone = shown()
press(roles, 4)
local camp, role, n = shown()
check("role only: supports of every faction", only(role, 4) and n > 1 and n < everyone, n .. "/" .. everyone)
check("the game shows that list", screen.listHero.numItems == n, screen.listHero.numItems)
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

local y, height = camps.y, screen.listHero.height
step("close", function() UIWindManage.CloseWind("WndBattleFormation") end)
frames(10)
open()
camps, roles = screen.ComCampSelect, screen.offlineRole
camp, role, n = shown()
check("opened again: all chosen", item(roles, 0):GetController("Ctrl_Select").selectedIndex > 0 and (n == 0 or next(role, next(role)) ~= nil), n)
check("opened again: nothing moved further", camps.y == y and screen.listHero.height == height, camps.y .. " " .. screen.listHero.height)

check("no script error", trouble() == "", trouble())
report("lineup_filter")
