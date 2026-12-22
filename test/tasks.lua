dofile("lib.lua")
login()
local td = function() return DataMgr.Get(TaskData) end
step("open tasks", function() HandlerTask.SendRoleDailyTaskList() HandlerTask.SendRoleDailyTaskActivity() HandlerTask.SendAchievementTaskList() end)
local m = td():GetTaskEntityMain()
print("main", m:MainTaskId(), m:State(), m:Progress())
step("boss", function() HandlerWorld.SendChallengeBoss() end)
step("boss win", function() HandlerWorld.SendChallengeBossResult(true) end)
print("main after boss", m:MainTaskId(), m:State(), m:Progress())
step("claim main", function() HandlerTask.SendGetMainTaskReward(m:MainTaskId()) end)
print("main next", m:MainTaskId(), m:State(), m:Progress())
local n, ready = 0, {}
for _, v in td():MapDailyTask():pairs() do n = n + 1; if v:State() == 2 then ready[#ready+1] = v:Id() end end
print("daily", n, "claimable", table.concat(ready, " "))
for _, id in ipairs(ready) do step("claim daily " .. id, function() HandlerTask.SendGetRoleDailyTaskReward(id) end) end
local a = td():TaskDailyActiveEntity()
print("week", a:WeekValue(), "total", a:AccumulateValue(), "achievements", #TaskModel.GetAchievementTaskList())
report("tasks")
