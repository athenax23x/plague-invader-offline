-- Shared hero level: slots, the step to "high" at level 240, raising it further, trophy and gem; through the real windows.
dofile("crawl.lua")
login(function(S)
  S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
  S.heroes, S.nextHeroId = {}, 200
  for i, baseId in ipairs({ 30014, 40002, 50004, 40003, 50006, 10014, 20014 }) do
    S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = i <= 4 and 240 or i == 5 and 239 or 10, lock = 0 }
  end
  S.formations[100].heroListStr = "101,1;102,2;103,3;104,4;106,5;"
end)
local shown = live()
local S = package.loaded["Offline/Server"].Data()
local rd, hd = DataMgr.Get(ResonanceData), DataMgr.Get(HeroData)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function hero(id) return hd:GetHeroEntityById(id) end
local T = ResonanceModel.Tab_Type
open("WndResonanceMain", { type = T.Trophy })
local wnd = shown.WndResonanceMain
step("trophy tab", function() wnd:OnListMenuClick(T.Trophy) end)
check("the trophy tab opens", wnd and wnd.nCurType == T.Trophy, wnd and wnd.nCurType)
local atk = hero(101).raw.atk
step("raise the trophy", function() wnd.curItem:OnUpLvClick() end)
check("trophy level 2, heroes stronger", rd:GetLv() == 2 and hero(101).raw.atk > atk, rd:GetLv())
step("open the gem", function() wnd.curItem:OnGemClick() end)
step("raise the gem", function() shown.WndResonanceGem:OnUpLvClick() end)
check("gem level 1", rd:GetGemLv() == 1, rd:GetGemLv())
step("gem details", function() shown.WndResonanceGem:OnDetailBtnClick() end)
UIWindManage.HideWind("WndResonanceGem")
step("tab core", function() wnd:OnListMenuClick(T.Core) end)
for _ = 1, 6 do step("activate a core", function() wnd.curItem:onClick_btnActivate() end) end
check("core level 2, one active", DataMgr.Get(CoreData):GetRoleCore().coreLv == 2 and #S.progress.core.active == 1, S.progress.core.lv)
for _, tab in ipairs({ T.Element, T.Center }) do step("tab " .. tab, function() wnd:OnListMenuClick(tab) end) end
check("the slots tab opens", wnd.nCurType == T.Center, wnd.nCurType)
step("hero into a slot", function() HandlerResonance.SendResonanceUp(1, 107) end)
check("it borrows the fifth strongest level", hero(107):Level() == 239 and hero(107):ResonateLv() == 10, hero(107):Level())
check("not high yet", not rd:IsHighResona(), rd:GetHighLv())
step("fifth hero to 240", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_HeroLvUp, "heroId", 105, "level", 240) end)
check("high begins at 240", rd:IsHighResona() and rd:GetHighLv() == 240, rd:GetHighLv())
check("its feature is open", RoleSystemOpenModel.CheckSystemOpenByType(RoleSystemOpenModel.BaseSystemType.SacrificeHigh, false, false))
check("the five have places of their own", ResonanceModel.GetTopHeroList()[1] ~= nil and rd:CheckHeroIsInResonance(105))
step("tab again", function() wnd:OnListMenuClick(T.Core) wnd:OnListMenuClick(T.Center) end)
local before = hero(107).raw.atk
for i = 1, 9 do step("raise " .. i, function() wnd.curItem:OnUpLvClick() end) end
check("nine small steps", rd:GetHighSmallLv() == 9 and rd:GetHighLv() == 240, rd:GetHighSmallLv())
step("the tenth asks first", function() wnd.curItem.tweenMove = 0 wnd.curItem:OnUpLvClick() end)
check("the question is shown", shown.WndResonanceUpLvTip, "")
step("yes", function() shown.WndResonanceUpLvTip:OnSureClick() end)
check("level 241 for every slot", rd:GetHighLv() == 241 and hero(107):Level() == 241 and hero(105):Level() == 241, hero(107):Level())
check("stronger than before", hero(107).raw.atk > before, hero(107).raw.atk)
for id = 101, 107 do
  local map = AttrModel.GetAttrByHeroEntity(hero(id))
  check("stats of " .. id .. " as the game counts them", math.abs(map:Find(ATTR_TYPE.Power) - hero(id).raw.power) <= 3, hero(id).raw.power .. " / " .. map:Find(ATTR_TYPE.Power))
end
step("hero out of a slot", function() HandlerResonance.SendResonanceDown(1) end)
check("own level again", hero(107):Level() == 10 and hero(107):ResonateLv() == 0, hero(107):Level())
UIWindManage.HideWind("WndResonanceMain")
local car = DataMgr.Get(CarrierData) and package.loaded["Offline/Server"].Api.carrierRecord
report("resonance")
