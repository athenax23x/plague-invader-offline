dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150 end)
live()
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local data = DataMgr.Get(HeroBattleData)
local function at() local c, p = data:GetCurChapterAndCheck() return c .. "-" .. p end
local function play(id)
    DataMgr.Get(HeroBattleData):SetChapterBattleId(math.floor(id / 100), id % 100)
    HandlerHeroBattle.SendAttack(id)
    frames(40)
    HandlerBattle.SendBattleEndResult(1, BattleType.EHeroBattle, fightId(BattleType.EHeroBattle))
    frames(10)
end

expect("feature is open", RoleSystemOpenModel.CheckSystemOpenByType(90, false, false), true)
step("window", function() UIWindManage.ShowWind("WndHeroBattleChapter") end)
local ids = {}
for id in pairs(package.loaded["Offline/Server"].Api.save().heroes) do ids[#ids + 1] = id end
table.sort(ids)
local fired
local listen = function(r) fired = r end
WindEvent.AddListener(HandlerFormation.WND_EVENT_FORMATION_BATTLE, listen)
HandlerFormation.SendSetMultipleFormation({ 111, 112 }, { ids[1] .. ",1;", ids[2] .. ",2;" }, { "", "" }, { "", "" }, 1)
frames(10)
WindEvent.RemoveListener(HandlerFormation.WND_EVENT_FORMATION_BATTLE, listen)
local second = DataMgr.Get(RoleData):GetFormationEntityByType(112)
expect("two teams are saved and the fight button answers", fired and second and next(second:GetHeroList()) == ids[2],
    second and next(second:GetHeroList()))
step("win 1-1", function() play(101) end)
expect("first stage recorded", at() == "1-1", at())
local rounds = DataMgr.Get(BattleData):GetZoneIndex(fightId(BattleType.EHeroBattle))
expect("the fight has two rounds", rounds == 2, rounds)
step("skip ahead", function()
    DataMgr.Get(HeroBattleData):SetChapterBattleId(1, 5)
    HandlerHeroBattle.SendAttack(105)
    frames(10)
end)
expect("cannot skip stages", at() == "1-1", at())
step("win 1-2 and 1-3", function() play(102) play(103) end)
expect("crux stage gives 3 stars", data:GetEntity(1):GetHaveStar() == 3, data:GetEntity(1):GetHaveStar())
step("quick 1-1", function() HandlerHeroBattle.SendAttackQuick(101) frames(10) end)
step("rest of chapter", function() for o = 4, 18 do play(100 + o) end end)
expect("chapter done with 18 stars", data:GetEntity(1):GetHaveStar() == 18, data:GetEntity(1):GetHaveStar())
expect("next chapter arrives", data:GetEntity(2) ~= nil, data:GetEntity(2))
step("star box", function() HandlerHeroBattle.SendGetStarReward(1, 1) frames(10) end)
expect("box marked taken", HeroBattleModel.GetRewardState(1)[1] == 2, HeroBattleModel.GetRewardState(1)[1])
step("chapter 2", function() play(201) end)
expect("second chapter playable", at() == "2-1", at())
-- far stronger than the last stage: the rest of the chapter at once
local checkOpen, plainItem = RoleSystemOpenModel.CheckSystemOpenByType, CombatTranscendModel.CheckQuickItem
RoleSystemOpenModel.CheckSystemOpenByType = function(kind, ...) if kind == 136 then return true end return checkOpen(kind, ...) end
CombatTranscendModel.CheckQuickItem = function() return true end
step("instant wins", function() HandlerRoleCombatTranscend.SendRoleCombatTranscendInfo() frames(5) end)
local many, last = CombatTranscendModel.CheckQuick(90)
expect("17 stages at once", many == 17 and last and last.id == 218, many)
step("instant win", function() HandlerHeroBattle.SendAttackQuick(last and last.id or 218) frames(10) end)
expect("chapter 2 done with 18 stars", data:GetEntity(2):GetHaveStar() == 18, data:GetEntity(2):GetHaveStar())
expect("chapter 3 arrives", data:GetEntity(3) ~= nil, data:GetEntity(3))
RoleSystemOpenModel.CheckSystemOpenByType, CombatTranscendModel.CheckQuickItem = checkOpen, plainItem
expect("no request is left waiting", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
step("main screen", function() UIWindManage.ShowWind("WndFightMain") frames(30) end)
report("campaign")
