dofile("lib.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150 end)
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local api = package.loaded["Offline/Server"].Api
local data = DataMgr.Get(ArenaData)
local shown
local realShow = UIWindManage.ShowWind
UIWindManage.ShowWind = function(name, d, ...) if name == "WndBattleSettlement" then shown = d end return realShow(name, d, ...) end
expect("feature is open", RoleSystemOpenModel.CheckSystemOpenByType(26, false, false), true)
expect("arena info arrives at login", data:GetRoleArena().timesRemain == 20, data:GetRoleArena().timesRemain)
step("window", function() UIWindManage.ShowWind("ArenaMain", {}) end)
step("targets", function() HandlerArena.SendGetArenaAttack() end)
expect("opponents are offered", #data:GetTargetList() >= 4, #data:GetTargetList())
expect("not ranked yet", data:GetSelfData():Rank() == 5000, data:GetSelfData():Rank())
step("other opponents", function() HandlerArena.SendRefreshArenaAttack() end)
local function attack(i)
    local t = data:GetTargetList()[i]
    HandlerArena.SendArenaAttack(t:RoleId(), t:Rank(), data:GetSelfData():Rank())
    frames(40)
    return t
end
local target
step("attack", function() target = attack(1) end)
local enemies = 0
for _ in pairs(DataMgr.Get(BattleData):GetDefenderTeamEnetity(BattleType.ENArena, 1):Formation(1)) do enemies = enemies + 1 end
expect("the robot team is in the fight", enemies > 0, enemies)
expect("map of player fights", DataMgr.Get(BattleData):GetZoneID(BattleType.ENArena) == 10, DataMgr.Get(BattleData):GetZoneID(BattleType.ENArena))
local over = false
WindEvent.AddListener(HandlerBattle.WND_EVENT_BATTLEPLAYBACK_OVER, function() over = true end)
step("win", function() HandlerBattle.SendBattleEndResult(1, BattleType.ENArena, BattleType.ENArena) end)
expect("rank taken", data:GetSelfData():Rank() == target:Rank(), data:GetSelfData():Rank())
expect("old rank kept for the result window", data:GetOldSelfData():Rank() == 5000, data:GetOldSelfData():Rank())
local r = data:GetAttackResult()
expect("one reward card", r.isWin and #r.rewardList == 1 and r.rewardList[1].b > 0, #r.rewardList)
expect("climb reward", data:GetRankUpData().upRank == 5000 - target:Rank(), data:GetRankUpData().upRank)
expect("result window is asked for", over, over)
step("loss", function() data:ClearAttackResult() attack(1) HandlerBattle.SendBattleEndResult(0, BattleType.ENArena, BattleType.ENArena) end)
expect("loss keeps rank", data:GetSelfData():Rank() == target:Rank() and data:GetAttackResult().isWin == false, data:GetSelfData():Rank())
step("skip", function() data:ClearAttackResult() attack(1) HandlerArena.SendArenaAttackResult(BattleType.ENArena) end)
expect("skip gives a result", data:GetAttackResult().isWin ~= nil, data:GetAttackResult().isWin)
step("quick fights", function() HandlerArena.SendArenaAttackTimes(4999, 5) end)
expect("free fights are counted", data:GetRoleArena().timesRemain == 12, data:GetRoleArena().timesRemain)
expect("quick rewards", #data:GetRewardList() == 5, #data:GetRewardList())
step("points gift", function() HandlerArena.SendGetArenaIntegralReward(1) end)
expect("gift taken once", #data:GetRoleArena().giftsGotList == 1, #data:GetRoleArena().giftsGotList)
step("reward window", function() UIWindManage.ShowWind("ArenaReward") end)
step("rank list", function() data:ClearAllRank() UIWindManage.ShowWind("WndPanelRank", {}) HandlerArena.SendArenaAllRank(0, 30) end)
expect("rank list filled", table.len(data:GetAllRank()) == 30, table.len(data:GetAllRank()))
step("log", function() HandlerArena.SendGetWarReport() end)
step("log window", function() UIWindManage.ShowWind("WndBattleLog", { skyArenaRecordEntityList = data:GetWarReport() }) end)
expect("three fights in the log", #data:GetWarReport() == 3, #data:GetWarReport())
step("robot card", function() UIWindManage.ShowWind("ChatPlayerInfo", { data = data:GetTargetList()[1], type = OTHER_ROLE_INFO_TYPE.Arena, formationType = 101 }) end)
step("own card", function() HandlerArena.SendGetRoleFormation(api.ROLE_ID, 101) end)
expect("own team is shown", data:GetRoleFormationInfo(101, api.ROLE_ID) ~= nil, "")
-- climb to the top; no place may show the same robot twice
step("to the top", function()
    api.save().arena.used = -500
    for _ = 1, 200 do
        if data:GetSelfData():Rank() == 1 then break end
        attack(1) HandlerBattle.SendBattleEndResult(1, BattleType.ENArena, BattleType.ENArena) frames(3)
    end
end)
expect("first place reached", data:GetSelfData():Rank() == 1, data:GetSelfData():Rank())
step("rank list again", function() data:ClearAllRank() for i = 0, 49 do HandlerArena.SendArenaAllRank(i * 100 + 1, i * 100 + 100) end end)
local seen, twice = {}, 0
for _, e in pairs(data:GetAllRank()) do if seen[e:RoleId()] then twice = twice + 1 end seen[e:RoleId()] = true end
expect("nobody holds two places", twice == 0 and table.len(data:GetAllRank()) == 4999, twice .. "/" .. table.len(data:GetAllRank()))
step("next day", function()
    api.save().arena.paidDay = "yesterday"
    for _, fn in ipairs(api.onEnterGame) do fn() end
end)
expect("daily reward by mail", api.save().mail[1].title == "Hadiah arena" and #api.save().mail[1].gift > 0, api.save().mail[1].title)
expect("no request is left waiting", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
step("main screen", function() UIWindManage.ShowWind("WndFightMain") frames(30) end)
report("arena")
