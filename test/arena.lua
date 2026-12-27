dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150 end)
live()
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local api = package.loaded["Offline/Server"].Api
local data = DataMgr.Get(ArenaData)
local shown
local realShow = UIWindManage.ShowWind
UIWindManage.ShowWind = function(name, d, ...) if name == "WndBattleSettlement" then shown = d end return realShow(name, d, ...) end
expect("feature is open", RoleSystemOpenModel.CheckSystemOpenByType(26, false, false), true)
expect("arena info arrives at login", data:GetRoleArena().timesRemain == 20, data:GetRoleArena().timesRemain)
open("ArenaMain")
step("targets", function() HandlerArena.SendGetArenaAttack() end)
expect("opponents are offered", #data:GetTargetList() >= 4, #data:GetTargetList())
expect("not ranked yet", data:GetSelfData():Rank() == 5000, data:GetSelfData():Rank())
step("other opponents", function() HandlerArena.SendRefreshArenaAttack() end)
local function attack(i)
    -- closing the result window takes the fight before off the field; until then the game does not start another
    Battlefield:Instance():DestroyBattleFileZone(fightId(BattleType.ENArena))
    local t = data:GetTargetList()[i]
    HandlerArena.SendArenaAttack(t:RoleId(), t:Rank(), data:GetSelfData():Rank())
    frames(40)
    return t
end
local target
step("attack", function() target = attack(1) end)
local enemies = 0
for _ in pairs(DataMgr.Get(BattleData):GetDefenderTeamEnetity(fightId(BattleType.ENArena), 1):Formation(1)) do enemies = enemies + 1 end
expect("the robot team is in the fight", enemies > 0, enemies)
expect("map of player fights", DataMgr.Get(BattleData):GetZoneID(fightId(BattleType.ENArena)) == 10, DataMgr.Get(BattleData):GetZoneID(fightId(BattleType.ENArena)))
local over = false
WindEvent.AddListener(HandlerBattle.WND_EVENT_BATTLEPLAYBACK_OVER, function() over = true end)
step("win", function() HandlerBattle.SendBattleEndResult(1, BattleType.ENArena, fightId(BattleType.ENArena)) end)
expect("rank taken", data:GetSelfData():Rank() == target:Rank(), data:GetSelfData():Rank())
expect("old rank kept for the result window", data:GetOldSelfData():Rank() == 5000, data:GetOldSelfData():Rank())
local r = data:GetAttackResult()
expect("one reward card", r.isWin and #r.rewardList == 1 and r.rewardList[1].b > 0, #r.rewardList)
expect("climb reward", data:GetRankUpData().upRank == 5000 - target:Rank(), data:GetRankUpData().upRank)
expect("result window is asked for", over, over)
step("loss", function() data:ClearAttackResult() attack(1) HandlerBattle.SendBattleEndResult(0, BattleType.ENArena, fightId(BattleType.ENArena)) end)
expect("loss keeps rank", data:GetSelfData():Rank() == target:Rank() and data:GetAttackResult().isWin == false, data:GetSelfData():Rank())
step("skip", function() data:ClearAttackResult() attack(1) HandlerArena.SendArenaAttackResult(fightId(BattleType.ENArena)) end)
expect("skip gives a result", data:GetAttackResult().isWin ~= nil, data:GetAttackResult().isWin)
-- every quick fight counts for the tasks; daily 10007 asks for arena fights
local function counted() return api.save().stats.arena or 0, api.save().tasks.daily.arena or 0 end
local function daily10007()
    HandlerTask.SendRoleDailyTaskList() frames(3)
    for _, v in DataMgr.Get(TaskData):MapDailyTask():pairs() do if v:Id() == 10007 then return v end end
end
api.save().tasks.daily.arena = 0
local total, today = counted()
expect("daily 10007 starts open", daily10007():State() == 1 and daily10007():Progress() == 0, daily10007():Progress())
step("quick fights", function() HandlerArena.SendArenaAttackTimes(4999, 5) end)
local total5, today5 = counted()
expect("five quick fights count as five", total5 == total + 5 and today5 == today + 5, total5 - total .. "/" .. today5 - today)
expect("daily 10007 sees them", daily10007():State() == 2, daily10007():State() .. ":" .. daily10007():Progress())
expect("free fights are counted", data:GetRoleArena().timesRemain == 12, data:GetRoleArena().timesRemain)
expect("quick rewards", #data:GetRewardList() == 5, #data:GetRewardList())
-- refused requests count nothing; a count out of range counts the fights that were really run
local function quick(name, rank, count, fights)
    local before, day = counted()
    local used, points = api.save().arena.used, api.save().arena.points
    step(name, function() HandlerArena.SendArenaAttackTimes(rank, count) end)
    local after, later = counted()
    expect(name .. ": counted", after - before == fights and later - day == fights, after - before .. "/" .. later - day)
    expect(name .. ": paid", api.save().arena.used - used == fights and api.save().arena.points - points == 2 * fights,
        api.save().arena.used - used .. "/" .. api.save().arena.points - points)
end
local arena, tickets = api.save().arena, api.save().items[MONEY_TYPE.Arena_Battle]
local used, points = arena.used, arena.points
quick("stronger place", 1, 5, 0)
quick("own place", arena.rank, 5, 0)
arena.used, api.save().items[MONEY_TYPE.Arena_Battle] = 16, nil
quick("four free fights for five", 4999, 5, 0)
arena.used = 0
quick("too many", 4999, 50, 5)
quick("zero", 4999, 0, 1)
quick("two and a half", 4999, 2.5, 2)
arena.used, arena.points, api.save().items[MONEY_TYPE.Arena_Battle] = used, points, tickets
step("points gift", function() HandlerArena.SendGetArenaIntegralReward(1) end)
expect("gift taken once", #data:GetRoleArena().giftsGotList == 1, #data:GetRoleArena().giftsGotList)
open("ArenaReward")
open("WndPanelRank")
step("rank list", function() data:ClearAllRank() HandlerArena.SendArenaAllRank(0, 30) end)
expect("rank list filled", table.len(data:GetAllRank()) == 30, table.len(data:GetAllRank()))
step("log", function() HandlerArena.SendGetWarReport() end)
open("WndBattleLog", { skyArenaRecordEntityList = data:GetWarReport() })
expect("three fights in the log", #data:GetWarReport() == 3, #data:GetWarReport())
open("ChatPlayerInfo", { data = data:GetTargetList()[1], type = OTHER_ROLE_INFO_TYPE.Arena, formationType = 101 })
UIWindManage.HideWind("ChatPlayerInfo")
local replies, empty, attacks = 0, 0, 0
local function onTeam(result)
    if result and result.formation and result.formation.roleId == api.ROLE_ID then
        replies = replies + 1
    else
        empty = empty + 1
    end
end
local function onArena(result)
    if result and result.formation then attacks = attacks + 1 end
end
WindEvent.AddListener(HandlerChat.WND_EVENT_ROLE_FORMATION_INFO, onTeam)
WindEvent.AddListener(HandlerArena.WND_EVENT_ARENA_ATTACK_RESULT, onArena)
open("ChatPlayerInfo", { data = data:GetSelfData(), type = OTHER_ROLE_INFO_TYPE.Arena, formationType = 101 })
local card = UIWindManage.GetWind("ChatPlayerInfo")
expect("own card displays heroes", card and #card.tbHero > 0, card and #card.tbHero)
expect("one complete chat event on open", replies == 1 and empty == 0, replies .. "/" .. empty)
step("own card", function() HandlerArena.SendGetRoleFormation(api.ROLE_ID, 101) end)
expect("one complete chat event per request", replies == 2 and empty == 0, replies .. "/" .. empty)
expect("arena listeners still receive both replies", attacks == 2, attacks)
local failures = 0
local function onFailure() failures = failures + 1 end
WindEvent.AddListener(HandlerArena.WND_EVENT_ROLE_FORMATION_INFO_FAIL, onFailure)
step("unavailable team", function() HandlerArena.SendGetRoleFormation(-99999, 101) end)
WindEvent.RemoveListener(HandlerArena.WND_EVENT_ROLE_FORMATION_INFO_FAIL, onFailure)
expect("unavailable team reports failure only", failures == 1 and attacks == 2 and replies == 2 and empty == 0, failures)
WindEvent.RemoveListener(HandlerChat.WND_EVENT_ROLE_FORMATION_INFO, onTeam)
WindEvent.RemoveListener(HandlerArena.WND_EVENT_ARENA_ATTACK_RESULT, onArena)
expect("own team is shown", data:GetRoleFormationInfo(101, api.ROLE_ID) ~= nil, "")
-- climb to the top; no place may show the same robot twice
step("to the top", function()
    api.save().arena.used = -500
    for _ = 1, 200 do
        if data:GetSelfData():Rank() == 1 then break end
        attack(1) HandlerBattle.SendBattleEndResult(1, BattleType.ENArena, fightId(BattleType.ENArena)) frames(3)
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
