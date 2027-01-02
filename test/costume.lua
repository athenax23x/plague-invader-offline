-- The game's Christmas and Lunar New Year costumes: the season of the day, the row in the settings, every page that wears
-- them, midnight, and an older save. How they look needs the phone. Strict user interface.
PHONE = true
local NOW
local clock, date = os.time, os.date
os.time = function(t) return t and clock(t) or NOW or clock() end
os.date = function(f, t) return date(f, t or os.time()) end
local function day(month, d) NOW = clock({ year = 2026, month = month, day = d, hour = 12 }) end
day(12, 27)
dofile("lib.lua")
ENDLESS_TIMERS = true
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel, S.costume = 100, 10, 248, nil end)
frames(60)
local api = package.loaded["Offline/Server"].Api
local S, skin = api.save(), DataMgr.Get(RoleSkinData)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local NAMES = { [0] = "none", "Christmas", "New Year" }
local cfg = ConfigMgr.Get(ConfigData.BaseRoleSkin)
local CITY = { { MainCityModelType.Welfare, "welfare" }, { MainCityModelType.Gift, "gift" }, { MainCityModelType.Activity, "activity" }, { MainCityModelType.Floor, "floor" } }
local plain = {}
for _, m in ipairs(CITY) do plain[m[1]] = skin.MainCityModelList[m[1]][RoleActivityType.Normal].path end
local function wears(what, costume)
    local row, wrong = cfg:GetById(costume), nil
    for _, m in ipairs(CITY) do
        local path = skin:GetMainCityModelParam(m[1]).path
        if path ~= (row and row[m[2]] or plain[m[1]]) then wrong = m[2] .. " " .. tostring(path) end
    end
    if skin:GetMapModel() ~= (row and row.map) then wrong = "map " .. tostring(skin:GetMapModel()) end
    if skin:GetBattleModel() ~= (row and row.battle) then wrong = "battle " .. tostring(skin:GetBattleModel()) end
    check(what .. ": " .. NAMES[costume] .. " everywhere", not wrong, wrong)
end

---------------------------------------------------------------- the season
for _, d in ipairs({ { 12, 14, 0 }, { 12, 15, 1 }, { 12, 27, 1 }, { 1, 6, 1 }, { 1, 7, 0 }, { 1, 19, 0 }, { 1, 20, 2 }, { 2, 6, 2 }, { 2, 20, 2 }, { 2, 21, 0 }, { 7, 1, 0 } }) do
    day(d[1], d[2])
    wears(d[2] .. "." .. d[1] .. ".", d[3])
end
check("other activities are asked as before", DataMgr.Get(ActivityData):CheckDayHaveActivity(-5) == false)

---------------------------------------------------------------- the row in the settings
day(12, 27)
local city = ComCityMain.New and ComCityMain.New()
local changed = {}
local change = ComRenderImage.ChangesModel
function ComRenderImage:ChangesModel(i, param) changed[i] = param.path return change(self, i, param) end
step("the city is dressed", function() city:CreateRoleRender() end, 5)
check("it knows it wears one", city.RoleShowType == MainCityModel.RoleShowType.Activity, city.RoleShowType)
UIWindManage.ShowWind("WndSettingUI") frames(10)
local w = UIWindManage.GetWind("WndSettingUI")
local list = w.ComCheckList
local function ticked()
    local out = {}
    for i = 1, 3 do local c = w.costume:GetChild("check" .. i) if c:GetController("Ctrl_Select").selectedIndex == 1 then out[#out + 1] = c.title end end
    return table.concat(out, " ")
end
local function tap(i) changed = {} PhoneFire(w.costume:GetChild("check" .. i), "onClick") frames(3) end
local seen, high = 0, -60
for i = 0, list.numItems - 1 do local row = list:GetChildAt(i) if row.visible then seen, high = seen + 1, high + row.height + 60 end end
check("four rows, which the window has room for", seen == 4 and high <= 704 and w.costume.visible, seen .. " " .. high)
check("the Arena's rows are not among them", not w.sight.behemoth.visible and not w.sight.mecha.visible and not w.sight.reset.visible)
check("the season is ticked", ticked() == "Natal", ticked())
tap(3)
check("New Year is chosen", S.costume == 2 and ticked() == "Imlek", ticked())
check("the city changes at once, all four models", #changed == 4 and changed[1] == cfg:GetById(2).welfare and changed[4] == cfg:GetById(2).floor, #changed)
day(7, 1) wears("chosen, in July", 2)
step("midnight", function() city:OnZero() end, 3)
check("midnight leaves a choice alone", city.RoleShowType == MainCityModel.RoleShowType.Activity)
day(12, 27)
tap(1)
check("the usual clothes are chosen", S.costume == 0 and ticked() == "Biasa" and changed[1] == plain[MainCityModelType.Welfare] and city.RoleShowType == MainCityModel.RoleShowType.Normal, ticked())
wears("chosen, at Christmas", 0)
tap(1)
check("a second tap follows the season again", S.costume == nil and ticked() == "Natal" and changed[1] == cfg:GetById(1).welfare, ticked())
tap(2)
check("choosing what is worn loads nothing", S.costume == 1 and next(changed) == nil)
tap(2)
step("closed and opened again", function() w:OnCloseClick() frames(5) UIWindManage.ShowWind("WndSettingUI") end, 10)
check("one row, one tick", w.ComCheckList.numItems == 6 and ticked() == "Natal", w.ComCheckList.numItems .. " " .. ticked())
day(1, 7) changed = {}
step("the season ends at midnight", function() city:OnZero() end, 3)
check("and the usual clothes are back", changed[1] == plain[MainCityModelType.Welfare] and city.RoleShowType == MainCityModel.RoleShowType.Normal, changed[1])
for _, bad in ipairs({ 7, "x", -1, true }) do S.costume = bad wears("a damaged choice " .. tostring(bad), 0) end
S.costume = nil
for _, line in ipairs(LOGS) do if line:find("ERROR in") or line:find("lua error") or line:find("failed") then check("no error", false, line:sub(1, 300)) end end
