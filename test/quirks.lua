-- Bugs the live crawl found: awakening skills, gear of a hero leaving a resonance slot, collection pages, gold after dismantling
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    S.heroes, S.nextHeroId = {}, 200
    for i, baseId in ipairs({ 30014, 40002, 50004, 40003, 50006, 30014, 40002 }) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = i <= 5 and 240 or 1, lock = 0 }
    end
    S.formations[100].heroListStr = "101,1;102,2;103,3;104,4;105,5;"
end)
local shown = live()
local api, S = package.loaded["Offline/Server"].Api, package.loaded["Offline/Server"].Data()
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end

---------------------------------------------------------------- awakening skill
local potential = DataMgr.Get(PotentialSystemData)
local heroId
for id in pairs(S.heroes) do
    HandlerPotentialSystem.SendGetPotentialInfo(id) frames(3)
    local good, row = pcall(potential.GetPotentialCfg, potential, id, 6)
    if good and row and row.id and not heroId then heroId = id end
end
expect("a hero that can awaken", heroId ~= nil, heroId)
S.progress = S.progress or {}
step("awaken", function()
    for _ = 1, 60 do
        local row = potential:GetPotentialCfg(heroId, 6)
        if row.wakeTimes >= 2 then break end
        api.H.ProtoID_PotentialUpStar({ potentialId = heroId * 100 + 6 })
        frames(2)
    end
end)
local row = potential:GetPotentialCfg(heroId, 6)
expect("awakened twice", row.wakeTimes >= 2, row.wakeTimes)
step("skill page", function() open("WndAwakenSkillSelect", { heroId = heroId }) frames(5) end)
local wnd = shown.WndAwakenSkillSelect
expect("the first change is free", wnd.costNum == 0, wnd.costNum)
local first = wnd.curSkillId
for i = 1, 2 do
    step("change " .. i, function()
        wnd:OnSwitchClick()
        if shown.WndCommonTip then shown.WndCommonTip.data.sureFun(false) UIWindManage.HideWind("WndCommonTip") end
        frames(5)
    end)
    expect("skill after change " .. i, (wnd.curSkillId ~= first) == (i == 1) and wnd.curSkillId > 0, wnd.curSkillId)
end
expect("later changes cost diamonds", wnd.costNum > 0, wnd.costNum)

---------------------------------------------------------------- a hero leaves a resonance slot
local slots, extra = DataMgr.Get(ResonanceData), DataMgr.Get(RoleData):RoleExtendEntity()
local function gearOf(id) local n = 0 for _, g in pairs(S.gear.rune) do if g.heroId == id then n = n + 1 end end return n end
api.grant({ { a = 30030, b = 3 } })
frames(3)
local any
for _, g in pairs(S.gear.rune) do any = any or g end
for _, take in ipairs({ 0, 1 }) do
    any.heroId = 106
    step("hero in", function() HandlerResonance.SendResonanceUp(1, 106) frames(5) end)
    step("choice " .. take, function() HandlerRole.SendSetResonanceEquip(take) frames(3) end)
    expect("the choice is kept", extra:ResonateUnfixEquip() == take, extra:ResonateUnfixEquip())
    step("hero out", function() HandlerResonance.SendResonanceDown(1) frames(5) end)
    expect(take == 1 and "gear comes off" or "gear stays on", gearOf(106) == 1 - take, gearOf(106))
end

---------------------------------------------------------------- collection pages
local list = ConfigMgr.Get(ConfigData.BaseSecretTreasure)
for i = 1, list:GetCount() do
    local id = list:GetByIndex(i).id
    for _, star in ipairs({ 1, ConfigMgr.Get(ConfigData.BaseSecretTreasureStar):GetMaxById(id) }) do
        step("collection " .. id, function() open("WndSecretTreasureProperty", { id = id, star = star, isHave = true, curPos = 1, rollList = { 1 } }) frames(2) end)
        UIWindManage.HideWind("WndSecretTreasureProperty")
    end
end
print("ok   " .. list:GetCount() .. " collection pages")

---------------------------------------------------------------- gold after a hero is gone
HeroModel.saveRedKey["x"] = 107
step("dismantle", function() HandlerHero.SendHeroBreak("107") frames(5) end)
expect("the hero is gone", DataMgr.Get(HeroData):GetHeroEntityById(107) == nil, 107)
step("gold changes", function() api.ok("ProtoID_PushRoleAttr", { gold = 5, diamond = 7 }) frames(3) end)
expect("diamonds arrive too", BagModel.GetHaveNum(MONEY_TYPE.Diamond) == 7, BagModel.GetHaveNum(MONEY_TYPE.Diamond))
report("quirks")
