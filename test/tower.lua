dofile("lib.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 40, 10, 120 end)
local data = DataMgr.Get(CampTowerData)
local function floor(c) return data:GetRoleCampTowerInfo()["camp" .. c .. "Floor"] end
print("start", floor(99), floor(1))
for _, c in ipairs({ 99, 1, 2 }) do
  step("challenge " .. c, function() HandlerCampTower.SendCampTowerChallenge(c, 1) end)
  step("win " .. c, function() HandlerBattle.SendBattleEndResult(1, c == 99 and BattleType.EMainTower or BattleType.ECampTower, fightId(c == 99 and BattleType.EMainTower or BattleType.ECampTower)) end)
  print("camp", c, "floor", floor(c))
end
step("quick", function() HandlerCampTower.SendCampTowerQuickChallenge(99, 2) end)
step("daily", function() HandlerCampTower.SendGetDailyReward() end)
print("after", floor(99), "all pass", CampTowerModel.CheckCampTowerIsPass(99))
report("tower")
