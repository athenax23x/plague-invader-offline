dofile("lib.lua")
login()
local S = package.loaded["Offline/Server"].Data()
local function info(bt)
  local bd = DataMgr.Get(BattleData)
  local a = bd:GetAttackerTeamEnetity(fightId(bt), 1)
  local d = bd:GetDefenderTeamEnetity(fightId(bt), 1)
  local na, nd, hp, atk = 0, 0, 0, 0
  if a and a.Formation then for _, u in pairs(a:Formation(1)) do na = na + 1; hp = u:AttrInfo().hp; atk = u:AttrInfo().atk end end
  if d and d.Formation then for w = 1, 9 do for _, u in pairs(d:Formation(w) or {}) do nd = nd + 1 end end end
  print("battle", bt, "attackers", na, "hp", hp, "atk", atk, "defenders", nd)
end
for n = 1, 3 do
  step("boss", function() HandlerWorld.SendChallengeBoss() end)
  info(BattleType.EBoss)
  step("end", function() HandlerBattle.SendBattleEndResult(1, BattleType.EBoss, fightId(BattleType.EBoss)) end)
  print("stage", S.chapter.curChapter, S.chapter.curFloor, "level", S.roleLevel, "waiting", next(ServerModel.CacheCountMap or {}))
end
step("tower", function() HandlerCampTower.SendCampTowerChallenge(99, 1) end)
info(BattleType.EMainTower)
step("tower end", function() HandlerBattle.SendBattleEndResult(1, BattleType.EMainTower, fightId(BattleType.EMainTower)) end)
print("tower floor", S.tower.camp99, "waiting", next(ServerModel.CacheCountMap or {}))
report("battle")
