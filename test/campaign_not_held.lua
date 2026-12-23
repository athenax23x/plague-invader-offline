-- PI-18: the quest bar is the button most players go on with. A quest that asks to try a feature may guide there once,
-- but must not stand in the way of the campaign; its reward stays available.
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 4, 9, 39 end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local QUESTS, CONDITIONS = ConfigMgr.Get(ConfigData.BaseMainTask), ConfigMgr.Get(ConfigData.BaseCondition)
local function quest() return DataMgr.Get(TaskData):GetTaskEntityMain() end
local function isStage(id) return CONDITIONS:GetById(QUESTS:GetById(id).condition).type == 2 end
local function refresh() HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask) frames(3) end
-- what a press on the bar does (ComWorldMain:OnMainTaskClick)
local function press()
    local row = QUESTS:GetById(quest():MainTaskId())
    if quest():State() == 2 then HandlerTask.SendGetMainTaskReward(row.id) else HandlerJumpTo:JumpFunction(row.jumpTo) end
    frames(10)
end

S.stats = S.stats or {}
-- "Level up Your Strength Institute"; with "titan 30" the quest of the bug report (needs PI-14)
local KEY, QUEST = arg and arg[1] or "institute", tonumber(arg and arg[2]) or 28
S.stats[KEY] = 0
S.tasks.mainId = QUEST
step("the quest", refresh)
check("the quest is shown first", quest():MainTaskId() == QUEST and quest():State() == 1, quest():MainTaskId())
step("one press", press)
check("after one visit the next quest is shown", quest():MainTaskId() ~= QUEST, quest():MainTaskId())
local presses = 1
while presses < 6 and not isStage(quest():MainTaskId()) do step("press", press) presses = presses + 1 end
check("the campaign is back on the bar", isStage(quest():MainTaskId()), quest():MainTaskId())
local stage = quest():MainTaskId()
step("press on a stage quest", press)
check("a stage quest stays", quest():MainTaskId() == stage, quest():MainTaskId())

-- the reward is not lost
step("done later", function() Api.event(KEY) refresh() end)
check("the finished quest comes back to be collected", quest():MainTaskId() == QUEST and quest():State() == 2, quest():MainTaskId() .. ":" .. quest():State())
step("collect", press)
check("then the campaign quest again", quest():MainTaskId() == stage, quest():MainTaskId())
step("again", refresh)
check("collected once only", quest():MainTaskId() == stage and quest():State() ~= 2, quest():MainTaskId())

-- the same through the quest window
S.tasks.mainId, S.tasks.waiting = QUEST, nil
S.stats[KEY] = 0
step("the quest again", refresh)
open("WndTaskMain", { type = TaskModel.Tab_Type.Main })
step("go", function() shown.WndTaskMain:RefreshMainTaskInfo() shown.WndTaskMain:OnGoClick() frames(5) end)
check("the quest window does the same", quest():MainTaskId() ~= QUEST, quest():MainTaskId())

-- the whole chain: never more than a few presses without a stage quest, nothing lost, an end
S.tasks.mainId, S.tasks.waiting = 1, nil
S.chapter.curChapter, S.chapter.curFloor = 1, 0
step("from the start", refresh)
local seen, longest, row, stuck = 0, 0, 0, nil
step("the whole chain", function()
    for _ = 1, 2500 do
        local id = quest():MainTaskId()
        if quest():State() == 3 or id == 0 then break end
        if quest():State() == 2 then
            HandlerTask.SendGetMainTaskReward(id) seen = seen + 1 frames(2)
        elseif isStage(id) then
            row = 0
            local target = CONDITIONS:GetById(QUESTS:GetById(id).condition).param1
            S.chapter.curChapter, S.chapter.curFloor = math.floor(target / 1000), target % 1000
            HandlerServer.SendClientCall(netEventIDs.ProtoID_UpdateMainTask) frames(2)
            if quest():State() ~= 2 then stuck = id break end
        else
            row = row + 1 longest = math.max(longest, row)
            Api.questVisited(QUESTS:GetById(id).jumpTo) frames(2)
            if quest():MainTaskId() == id and quest():State() ~= 2 then
                if not S.tasks.waiting or QUESTS:GetById(S.tasks.mainId) then stuck = id end
                break
            end
        end
    end
end)
check("no quest stops the chain", not stuck, stuck)
check("the end of the chain was reached", QUESTS:GetById(S.tasks.mainId) == nil, S.tasks.mainId)
check("few feature quests in a row", longest <= 4, longest)
check("waiting quests are kept", #(S.tasks.waiting or {}) > 0 and seen + #(S.tasks.waiting or {}) == 583, seen .. "+" .. #(S.tasks.waiting or {}))
report("campaign_not_held")
