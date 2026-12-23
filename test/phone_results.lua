-- Everything the vehicle and a hero can be raised to, on the strict user interface, with the page open that shows it: the
-- result windows only come up at the end of a real upgrade.
PHONE = true
dofile("lib.lua")
ENDLESS_TIMERS = true
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    S.readSystems = { [1000] = true, [1600] = true }
    S.carrier = { level = 1, star = 1, evolveRank = 1, smallGrade = 0, transformRank = 1, gemLv = 0, skinId = 0,
        carPoint = 3, taskGroup = 1, claimed = {}, skins = {} }
end)
frames(60)
local Server = package.loaded["Offline/Server"]
local Api, H, S = Server.Api, Server.Api.H, Server.Data()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local seen = 0
local function trouble()
    local list, had = {}, {}
    for i = seen + 1, #LOGS do
        local line = LOGS[i]
        if (line:find("ERROR in") or line:find("lua error") or line:find("^pop%-up")) and not line:find("offTime") and not had[line:sub(1, 160)] then
            had[line:sub(1, 160)] = true
            list[#list + 1] = line:sub(1, 400)
        end
    end
    seen = #LOGS
    return table.concat(list, "; ")
end
local windows = {}
local show = UIWindManage.ShowWind
UIWindManage.ShowWind = function(name, ...) windows[name] = (windows[name] or 0) + 1 return show(name, ...) end
local function part(name, fn)
    local good, why = xpcall(fn, debug.traceback)
    frames(20)
    local errors = trouble()
    check(name, good and errors == "", good and errors or why)
end
local function close(...) for _, name in ipairs({ ... }) do if UIWindManage.IsShowWind(name) then UIWindManage.HideWind(name) frames(5) end end end
trouble()

---------------------------------------------------------------- the vehicle
local main = UIWindManage.GetWind("WndMainUI")
main:SetMenuClick(MainIconModel.MenuType.Carrier)
frames(20)
local page = main.curWind
local M = page.MenuType
local results = { "WndCarrierUpLevel", "WndCarrierUpStar", "WndCarrierTransform", "WndCarrierEvolutionShow" }
part("vehicle: the level tab", function() page:OnMenuClick2(M.UpLevel) end)
part("vehicle: every level", function()
    for level = 2, CarrierModel.GetCarrierMaxLevel() do H.ProtoID_CarrierLevelUp({ level = level }) frames(2) close(unpack(results)) end
end)
check("the level window came", windows.WndCarrierUpLevel, "never")
part("vehicle: the extra levels", function()
    for _ = 1, 60 do H.ProtoID_CarrierUpSmallGrade({ smallGrade = S.carrier.smallGrade + 1 }) frames(2) close(unpack(results)) end
end)
part("vehicle: the star tab", function() page:OnMenuClick2(M.UpStar) end)
part("vehicle: every star", function()
    for star = 2, ConfigMgr.Get(ConfigData.BaseCarrierStar):GetCount() do H.ProtoID_CarrierUpStar({ star = star }) frames(22) close(unpack(results)) end
end)
check("the star window came", windows.WndCarrierUpStar, "never")
part("vehicle: the remodel tab", function() page:OnMenuClick2(M.Transform) end)
part("vehicle: every remodel", function()
    for rank = 2, ConfigMgr.Get(ConfigData.BaseCarrierTransform):GetCount() do H.ProtoID_CarrierUpTransformRank({ transformRank = rank }) frames(4) close(unpack(results)) end
end)
check("the remodel window came", windows.WndCarrierTransform, "never")
part("vehicle: every evolution", function()
    for rank = 2, ConfigMgr.Get(ConfigData.BaseCarrierEvolve):GetCount() do H.ProtoID_UpCarrierEvolveRank({ evolveRank = rank }) frames(4) close(unpack(results)) end
end)
for name, tab in pairs(M) do part("vehicle: tab " .. name .. " of the best vehicle", function() page:OnMenuClick2(tab) end) end

---------------------------------------------------------------- the account
part("the account rises a level", function()
    main:SetMenuClick(MainIconModel.MenuType.World)
    frames(20)
    Api.ok("ProtoID_PushRoleUpLevel", { level = S.roleLevel + 1, rewardList = { { a = 1, b = 100 } } })
    frames(20)
end)
check("the level window of the account came", windows.WndRoleLevelUp, "never")
close("WndRoleLevelUp")

---------------------------------------------------------------- a hero: potentials and awakening
main:SetMenuClick(MainIconModel.MenuType.Hero)
frames(20)
local best, top
for id, h in pairs(S.heroes) do
    local row = ConfigMgr.Get(ConfigData.BaseHero):GetById(h.baseId)
    if row and (not top or row.quality > top) then best, top = h, row.quality end
end
best = Api.addHero(10014) or best
best.star, best.lv = 13, 240
Api.ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = { Api.heroRecord(best) } })
Api.grant({ { a = 10014, b = 1 } })
frames(10)
trouble()
local entity = DataMgr.Get(HeroData):GetHeroEntityById(best.id)
part("hero page", function()
    UIWindManage.ShowWind("WndHeroMain", { heroEntity = entity, heroEntityList = { entity }, showIndex = 1, showType = COM_HERO_TYPE.Hero })
end)
local wnd = UIWindManage.GetWind("WndHeroMain")
local PD = DataMgr.Get(PotentialSystemData)
for _, tab in ipairs({ "Potential", "Awakening" }) do
    part("hero tab " .. tab, function() wnd.List_Menu:SelectByTag(HREO_TAB[tab]) end)
end
part("every potential", function()
    HandlerPotentialSystem.SendGetPotentialInfo(best.id)
    frames(5)
    for sort = 1, 5 do
        for _ = 1, 8 do
            PD:SetPotentialLvUpInfo(best.id, sort)
            H.ProtoID_PotentialUpStar({ potentialId = best.id * 100 + sort })
            frames(20)
            close("WndPotentialLvUp")
        end
    end
end)
check("the potential window came", windows.WndPotentialLvUp, "never")
part("awakening", function()
    for _ = 1, 8 do
        PD:SetPotentialLvUpInfo(best.id, 6)
        H.ProtoID_PotentialUpStar({ potentialId = best.id * 100 + 6, awakeningSkill = -1 })
        frames(20)
        close("WndAwakenLvUp")
    end
end)
check("the awakening window came", windows.WndAwakenLvUp, "never")
close("WndHeroMain")

---------------------------------------------------------------- windows a page opens with a plain press
for _, one in ipairs({
    { "WndResonanceHero" }, { "WndPowerUp", { nowPower = 2000, oldPower = 1000 } },
    { "WndAwakenSkillPreview", { baseHeroId = best.baseId } }, { "WndNewChapterTips", {} }, { "WndLimitTimeGift", { openType = 1 } },
    { "WndRecruitTips" }, { "WndChipRate", { type = 1 } }, { "WndRoleChangeName" }, { "WndHeadMain" }, { "WndSettingUI" } }) do
    part("window " .. one[1], function() UIWindManage.ShowWind(one[1], one[2]) frames(20) end)
    part("window " .. one[1] .. " closes", function() close(one[1]) end)
end
