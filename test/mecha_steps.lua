-- The mecha page has a jump to the next milestone on each of its three tabs, free and never past the last level of
-- the game: level (also above 240), modification (to the next step of the mecha's grade) and stars. Strict user
-- interface.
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
local H = Api.H
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end

H.ProtoID_PGRoleCarrierList({})
frames(10)
local main = UIWindManage.GetWind("WndMainUI")
step("open the mecha page", function() main:SetMenuClick(MainIconModel.MenuType.Carrier) end)
local page = main.curWind

local NAMES = { "carrierLevel", "carrierMod", "carrierStar" }
local function button(name)
    local made = Api.stepButtons and Api.stepButtons[name]
    local b = made and made.button
    return b and b.visible and b or nil
end
local function press(name)
    local b = button(name)
    if not b then return nil end
    local title, asked = b.title, nil
    local tip = UIModel.ShowCommonTip
    UIModel.ShowCommonTip = function(data) asked = data end
    PhoneFire(b, "onClick")
    UIModel.ShowCommonTip = tip
    if asked then asked.sureFun() end
    frames(60)
    return title, asked and asked.des
end

local function tab(tag, set)
    set()
    H.ProtoID_PGRoleCarrierList({})
    Api.pushOpen()                  -- level 240 opens the levels above it
    Api.markDirty()                 -- so that the power on top is that of the level just set
    frames(10)
    step("tab " .. tag, function()
        page:OnMenuClick2(tag)
        page:RefreshInfo()
    end)
end
local me = function() return DataMgr.Get(CarrierData):GetCarrierEntity() end
local function top() return DataMgr.Get(RoleData):RoleEntity():Power() end

-- walk one tab: two jumps from where it stands, then from the last level
local function walk(name, tag, shown, marks, last)
    tab(tag, marks.set)
    check(name .. ": the tab has its button", button(name) ~= nil)
    local b = button(name)
    if b then
        local x, p = 0, b
        while p do x, p = x + (p.x or 0), p.parent end
        local right = x + b.width * 0.6                -- the mod shrinks the game's button
        check(name .. ": it is on the screen", x >= 0 and right <= page.width, x .. " to " .. right .. " of " .. page.width)
    end
    for _, other in ipairs(NAMES) do
        if other ~= name then check(name .. ": no button of another tab (" .. other .. ")", button(other) == nil, button(other)) end
    end
    for _, mark in ipairs(marks) do
        local before = top()
        local title, asked = press(name)
        check(name .. ": the button names " .. mark, title and title:find(tostring(mark) .. "$") ~= nil, title)
        check(name .. ": it asks first", asked and asked:find(tostring(mark), 1, true) ~= nil, asked)
        check(name .. ": the page is at " .. mark, shown() == mark, shown())
        check(name .. ": the power on top goes up", top() > before, before .. " -> " .. top())
    end
    tab(tag, last.set)
    check(name .. ": no button at the last level", button(name) == nil, button(name) and button(name).title)
    check(name .. ": nothing is past it", shown() == last.value, shown())
end

local UP, MOD, STAR = 1, 2, 3
walk("carrierLevel", UP, function() return me():Level() end,
    { 60, 70, set = function() S.carrier.level, S.carrier.smallGrade = 57, 0 end },
    { value = 300, set = function() S.carrier.level, S.carrier.smallGrade = 300, 0 end })
-- above 240 the levels go on, in small grades; reaching 240 by the button opens them
walk("carrierLevel", UP, function() return me():Level() end,
    { 240, 250, set = function() S.carrier.level, S.carrier.smallGrade = 235, 0 end },
    { value = 300, set = function() S.carrier.level, S.carrier.smallGrade = 300, 0 end })
walk("carrierLevel", UP, function() return me():Level() end,
    { 250, 260, set = function() S.carrier.level, S.carrier.smallGrade = 240, 4 end },
    { value = 300, set = function() S.carrier.level, S.carrier.smallGrade = 300, 0 end })
walk("carrierMod", MOD, function() return me():TransformRank() end,
    { 7, 13, set = function() S.carrier.transformRank = 3 end },
    { value = 163, set = function() S.carrier.transformRank = 163 end })
walk("carrierStar", STAR, function() return me():Star() end,
    { 10, 15, set = function() S.carrier.star = 7 end },
    { value = 50, set = function() S.carrier.star = 50 end })

local logged = ""
for line in io.lines("data/offline_log.txt") do
    if line:find("lua error") or line:find("ERROR in") or line:find("window .- failed") or line:find("step button") then
        logged = logged .. line:sub(1, 200) .. "; "
    end
end
check("no script error", logged == "", logged)
report("mecha_steps")
