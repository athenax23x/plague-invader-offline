-- The heroes of the sixth faction (Happy S., Sweet S. and two more) are sold in the city shop. A bought one is in the
-- hero list, under its own faction. Strict user interface.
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

local BUY = { [160001] = 60001, [160002] = 60002 }         -- Happy S. and Sweet S.: the item and its hero
local shop = Api.eventShops[401]
local bought = 0
for _, row in ipairs(shop) do
    if BUY[row.itemID] then
        HandlerShop.SendShopBuy(row.id, 1)
        frames(20)
        bought = bought + 1
    end
end
check("both are on sale", bought == 2, bought)
HandlerHero.SendGetHeroList()
frames(20)
local owned = {}
for _, h in pairs(S.heroes) do owned[h.baseId] = true end
check("buying one gives the hero", owned[60001] and owned[60002], tostring(owned[60001]) .. "/" .. tostring(owned[60002]))

local main = UIWindManage.GetWind("WndMainUI")
main:SetMenuClick(MainIconModel.MenuType.Hero)
frames(30)
local page = main.curWind
local function listed()
    local out = {}
    for _, hero in ipairs(page.heroEntityList) do out[hero:GetCfg().id] = true end
    return out
end
local all = listed()
check("both are in the hero list", all[60001] and all[60002], tostring(all[60001]) .. "/" .. tostring(all[60002]))

local camps, six = page.ComCampSelect, nil
for i = 0, camps.listCamp.numItems - 1 do
    local child = camps.listCamp:GetChildAt(i)
    if child.iTag == 6 then six = child end
end
check("the faction row has the sixth faction", six ~= nil)
if six then
    camps:OnCampClick({ data = six })
    frames(10)
    local mine = listed()
    local others = 0
    for _, hero in ipairs(page.heroEntityList) do
        if hero:GetCfg().camp ~= 6 then others = others + 1 end
    end
    check("under it only its own heroes", mine[60001] and mine[60002] and others == 0, others)
end

local logged = ""
for line in io.lines("data/offline_log.txt") do
    if line:find("lua error") or line:find("ERROR in") or line:find("window .- failed") then logged = logged .. line:sub(1, 200) .. "; " end
end
check("no script error", logged == "", logged)
report("camp_six")
