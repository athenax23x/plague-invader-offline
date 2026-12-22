-- World map scene events (system 151): spawn initial events, add event, finish and grant reward.
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local Server = package.loaded["Offline/Server"]
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- 1. System 151 unlocked
check("system 151 not in PENDING", not Server.PENDING[15100], Server.PENDING[15100])

local md = DataMgr.Get(MapEventData)
step("map event info", function() HandlerMapEvent.SendRoleSceneEventInfo() end)
check("spawns 3 initial scene events", #md:GetData() == 3, #md:GetData())

step("map event add", function() HandlerMapEvent.SendAddRoleSceneEvent() end)
check("adds 1 event up to 4", #md:GetData() == 4, #md:GetData())

local first = md:GetData()[1]
local finished
local onFinish = function(res) finished = res end
WindEvent.AddListener(HandlerMapEvent.WND_EVENT_UPDATE_FINISH, onFinish)
step("map event finish", function() HandlerMapEvent.SendFinishRoleSceneEvent(first.id) end)
WindEvent.RemoveListener(HandlerMapEvent.WND_EVENT_UPDATE_FINISH, onFinish)

check("finish removes event and returns rewardList",
    #md:GetData() == 3 and finished and finished.id == first.id and #finished.rewardList >= 1,
    finished and finished.id)

step("map event finish invalid", function() HandlerMapEvent.SendFinishRoleSceneEvent(999999) end)
check("invalid finish leaves remaining events intact", #md:GetData() == 3, #md:GetData())

report("map_event")
