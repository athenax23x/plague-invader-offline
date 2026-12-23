-- Weekly Missions and the 14-day sign-in, with the clock in the test's hands.
dofile("crawl.lua")
local now, real, realDate = nil, os.time, os.date
os.time = function(t) if t then return real(t) end return now or real() end
os.date = function(f, t) return realDate(f, t or os.time()) end
local function clock(day, hour) now = real({ year = 2026, month = 5, day = day, hour = hour or 9, min = 30, sec = 0 }) end
clock(4)                                                    -- a Monday
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    S.stats = { arena = 500, draw = 900 }                   -- what was done before does not count
end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
TimeModel.WorldTime = function() return os.time() end
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function hear(name, fn)
    local got
    local function listen(code, result) if code == 1 then got = result end end
    Event.AddListener(name, listen) fn() frames(3) Event.RemoveListener(name, listen)
    return got
end
local activities = DataMgr.Get(ActivityData)
local function activity(id) return activities:GetActivityInfoByActivityId(id) end
local function red(id) return ActivityModel.GetActivityRedById(id) end

-- missions
local function info() return hear("ProtoID_GetCombinationTaskInfo", function() HandlerActivity.SendGetCombinationTaskInfo(9431) end) end
local function mission(id) for _, m in ipairs(info().roleTaskGroup) do if m.id == id then return m end end end
local function take(id) return hear("ProtoID_GetSingleTaskReward", function() HandlerActivity.SendGetSingleTaskReward(id) end) end
local function chest(g) return hear("ProtoID_GetCombinationTaskReward", function() HandlerActivity.SendGetCombinationTaskReward(9431, g) end) end
local first = info()
check("three groups, ten missions", #first.baseTaskGroup == 10 and first.roleTask.rewardStr == "0#0#0", #first.baseTaskGroup)
for _, m in ipairs(first.baseTaskGroup) do
    check(m.text .. "has a target and a gift", (ConditionModel.GetTaskTarget(tonumber(m.condition))) >= 5 and #api.giftRewards(m.reward) == 1)
end
check("old deeds do not count", mission(943111).progress1 == 0 and mission(943111).state == 1, mission(943111).progress1)
ActivityModel.OnActivityClick(activity(9431)) frames(5)
check("the missions open", shown.WndCombinationTaskActivity)
check("no reward before it is done", not take(943111) and not chest(0) and not red(9431))
api.event("arena", 9) frames(3)
check("nine of ten", mission(943111).progress1 == 9 and mission(943111).state == 1)
api.event("arena", 5) HandlerActivity.SendActivityOnClick(1) frames(3)
check("ten are enough", mission(943111).progress1 == 10 and mission(943111).state == 0 and red(9431), mission(943111).state)
check("the reward", #take(943111).rewardList == 1 and mission(943111).state == 2 and not take(943111))
check("the chest waits for the whole group", not chest(0))
api.event("expedition", 20) api.event("worldBoss", 5)
take(943112) take(943113)
check("the chest is red", red(9431))
local gifts = chest(0)
check("the chest pays once", gifts and #gifts.rewardList == 3 and gifts.roleTask.rewardStr == "1#0#0" and not chest(0))
check("nonsense is refused", not chest(7) and not chest(-1) and not chest("x") and not take(1) and not take("x"))
local window = shown.WndCombinationTaskActivity
for i = 0, 2 do step("group " .. i, function() window.listIndex.selectedIndex = i window:OnItemClick({}) frames(3) end) end
UIWindManage.HideWind("WndCombinationTaskActivity")

-- sign-in
local function days() return hear("ProtoID_ContinuousLoginInfo", function() HandlerSevenDayLogin.SendContinuousLoginInfo(9432) end) end
local function sign(i)
    local got = hear("ProtoID_GetContinuousLoginGift", function() HandlerSevenDayLogin.SendProtoID_GetContinuousLoginGift(i) end)
    frames(10)
    if shown.WndShowReward then shown.WndShowReward:OnCloseClick() frames(10) end      -- the player closes what was won
    return got
end
local start = activity(9432).beginTime
check("two weeks from a Monday", activity(9432).endTime - start == 14 * 86400 and realDate("%w%H", start) == "100", realDate("%c", start))
clock(tonumber(realDate("%d", start)) + (realDate("%m", start) == "04" and -30 or 0))
HandlerActivity.SendActivityOnClick(1) frames(3)
S.twoWeeks = nil
ActivityModel.OnActivityClick(activity(9432)) frames(10)
check("the sign-in opens", shown.WndMultiSign)
UIWindManage.HideWind("WndMultiSign") frames(10)
check("closing it lets the next pop-up through", not HandlerMessage:GetMessageBySoloKey("ComWorldMain.SevenDay"))
ActivityModel.OnActivityClick(activity(9432)) frames(10)
check("it opens again", shown.WndMultiSign)
check("day 1 waits", days().roleActivityList[1].status == 1 and days().roleActivityList[2].status == 2 and red(9432))
check("tomorrow cannot be taken", not sign(2) and not sign(0) and not sign(1.5) and not sign(99))
check("day 1", #sign(1).rewardList == 1 and days().roleActivityList[1].status == 3 and not sign(1) and not red(9432))
now = now + 3 * 86400
HandlerActivity.SendActivityOnClick(1) frames(3)
local list = days().roleActivityList
check("day 4 now", list[4].status == 1 and list[3].status == 2 and red(9432), list[4].status)
check("a missed day is bought", sign(2) and S.twoWeeks.late == 1 and days().roleActivityList[2].status == 3, S.twoWeeks.late)
check("today is free", sign(4) and S.twoWeeks.late == 1)
if shown.WndMultiSign then
    for _, i in ipairs({ 2, 3, 5 }) do step("tap day " .. i, function()
        local item = shown.WndMultiSign.listReward:GetChildAt(i - 1)
        shown.WndMultiSign:onClickRewardItem(item, i, i == 3 and 5 or 0) frames(2) end) end
end
UIWindManage.HideWind("WndMultiSign")
local kept = S.twoWeeks
now = now - 20 * 86400
days()
check("a clock set back starts nothing", S.twoWeeks == kept and S.missions.got.g1)
now = start + 13 * 86400 + 3600
HandlerActivity.SendActivityOnClick(1) frames(3)
ActivityModel.OnActivityClick(activity(9432)) frames(10)
check("the last day", days().roleActivityList[14].status == 1 and shown.WndMultiSign, days().roleActivityList[14].status)
check("its reward", sign(14) and not red(9432))
UIWindManage.HideWind("WndMultiSign")
now = start + 14 * 86400 + 3600
HandlerActivity.SendActivityOnClick(1) frames(3)
check("the next two weeks", days().roleActivityList[1].status == 1 and S.twoWeeks ~= kept and activity(9432).beginTime == start + 14 * 86400)
check("the next week of missions", mission(943111).state == 1 and mission(943111).progress1 == 0 and info().roleTask.rewardStr == "0#0#0")
local broken = 0
for _, line in ipairs(LOGS or {}) do if tostring(line):find("Invalid child index") then broken = broken + 1 end end
check("no row outside the list", broken == 0, broken)
report("weekly")
