-- The owner picks the two skills of a watch from the game's own list, for free, from the recast page.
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
local ed = DataMgr.Get(EquipData)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function trouble()
    local list = {}
    for _, line in ipairs(LOGS) do
        if line:find("ERROR in") or line:find("lua error") or line:find("window .- failed") then list[#list + 1] = line:sub(1, 200) end
    end
    return table.concat(list, "; ")
end
local function ringType(id) return ConfigMgr.Get(ConfigData.BaseSkills):GetById(id).ringType end
local heroId = next(S.heroes)

-- the owner's kind of watch: the best one, and not one crystal towards a free pick
Api.grant({ { a = 1502000, b = 1 } })
frames(5)
local ring
for id in pairs(S.gear.equip) do ring = id end
local function makeWatch(quality)
    S.gear.equip[ring].quality, S.gear.equip[ring].skills = quality, nil
    HandlerEquip.SendGetAllEquip() frames(5)
end
local function skills() return ed:GetRingEntityById(ring):GetSkillList() end
local function crystals() return BagModel.GetHaveNum(61) end

local function named(parent, title)
    for i = 0, parent.numChildren - 1 do
        local child = parent:GetChildAt(i)
        local good, text = pcall(function() return child.title end)
        if good and text == title then return child end
    end
end
local function openRecast()
    UIWindManage.ShowWind("WndRingRush", { equipEntity = ed:GetRingEntityById(ring), heroEntity = DataMgr.Get(HeroData):GetHeroEntityById(heroId) })
    frames(30)
    return UIWindManage.GetWind("WndRingRush")
end
local function shown(name) return UIWindManage.IsShowWind(name) and UIWindManage.GetWind(name) or nil end

makeWatch(8)
check("the watch has two skills", #skills() == 2, #skills())
local page = openRecast()
local button = page and named(page.contentPane or page, "Pilih Skill")
check("the recast page offers to pick the skills", button and button.visible == true, button and button.visible)

-- picks a skill the watch does not wear for slot 1 or 2, through the game's three windows
local function pick(slot)
    local before = { skills()[1], skills()[2] }
    PhoneFire(button, "onClick") frames(30)
    local main = shown("WndRingSelecteMain")
    check("slot " .. slot .. ": the game's picker opens", main ~= nil)
    if not main then return end
    local row = main.listSkill:GetChildAt(slot - 1)
    check("slot " .. slot .. ": it shows no price", row:GetChild("btnCost").visible == false, row:GetChild("btnCost").visible)
    PhoneFire(row:GetChild("btnGo"), "onClick") frames(30)
    local list = shown("WndRingSelecteSkill")
    check("slot " .. slot .. ": the list of skills opens", list ~= nil)
    if not list then return end
    check("slot " .. slot .. ": the list shows no price", list.btnCost.visible == false, list.btnCost.visible)
    local want, at
    for i, id in ipairs(list.tbSkillId) do
        if id ~= before[1] and id ~= before[2] and ringType(id) ~= ringType(before[3 - slot]) and i <= list.listSkill.numChildren then want, at = id, i break end
    end
    PhoneFire(list.listSkill:GetChildAt(at - 1):GetChild("btnSkill"), "onClick") frames(5)
    PhoneFire(list.ComBg:GetChild("btnSure"), "onClick") frames(30)
    local tip = shown("WndRingSelecteSkillTip")
    check("slot " .. slot .. ": it asks first", tip ~= nil)
    if not tip then return end
    PhoneFire(tip.ComBg:GetChild("btnSure"), "onClick") frames(40)
    check("slot " .. slot .. ": the chosen skill is on the watch", skills()[slot] == want, skills()[slot])
    check("slot " .. slot .. ": the other skill stays", skills()[3 - slot] == before[3 - slot], skills()[3 - slot])
    check("slot " .. slot .. ": the windows close", not shown("WndRingSelecteSkill") and not shown("WndRingSelecteSkillTip"))
end
if button then
    check("no crystals to start with", crystals() == 0, crystals())
    pick(1)
    pick(2)
    check("picking costs nothing", crystals() == 0, crystals())
end
UIWindManage.HideWind("WndRingRush") frames(10)

-- the two plain watches have no list of their own in the game, so no button
makeWatch(1)
page = openRecast()
button = page and named(page.contentPane or page, "Pilih Skill")
check("no button on a plain watch", not button or button.visible == false, button and button.visible)
UIWindManage.HideWind("WndRingRush") frames(10)

check("no script error", trouble() == "", trouble())
report("watch_pick")
