-- City events: every kind of event is started from its bubble and finished through its own window.
dofile("crawl.lua")
local began = os.time()
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 1, 60 end)
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local api = package.loaded["Offline/Server"].Api
local function entity() return DataMgr.Get(RoleData):RoleBranchEntity() end
local function events() return entity():BranchIdList() end
local windows = live()
local shown = {}
local realShow = UIWindManage.ShowWind
UIWindManage.ShowWind = function(name, d, ...)
    shown[name] = d or true
    return realShow(name, d, ...)
end
expect("feature is open", RoleSystemOpenModel.CheckSystemOpenByType(30, false, false), true)
expect("four first events", #events() == 4, #events())
expect("all four are in city 2", events()[1].chapter == 2 and events()[4].chapter == 2, events()[1].chapter)
local made = entity():RefreshTime() - 7200          -- during the login, which takes a while
expect("next event in two hours", made >= began and made <= os.time(), made - began)
open("WndCityEventMain")
open("WndCityBuildDetail", { chapterId = 2, branchEvent = ConfigMgr.Get(ConfigData.BaseChapter):GetById(2).branchEvent })
UIWindManage.HideWind("WndCityBuildDetail")
UIWindManage.HideWind("WndCityEventMain")

-- plays the dialogue; pick(row) chooses the option of a question
local function talk(pick)
    for _ = 1, 60 do
        frames(12)
        local w = UIWindManage.GetWind("WndTalkMain")
        if not w or not UIWindManage.IsShowWind("WndTalkMain") then return true end
        local panel = w.ComTalkPanel
        local row = panel.talkConfig
        if row.talkType == 1 then
            panel:DoTalkNext(row.nextType1, row.nextParam1)
        elseif row.talkType == 3 then
            panel:OnTalkType3Click({ data = { iTag = pick or 1 } })
        else
            local n = pick or 1
            if row.talkType == 5 then n = 2 end
            panel:DoTalkNext(row["nextType" .. n], row["nextParam" .. n])
        end
    end
    return false
end
-- closes the reward window and returns what it showed
local function prize()
    frames(10)
    local d = shown.WndEventShowReward
    shown.WndEventShowReward = nil
    if type(d) ~= "table" then return nil end
    local n = #d.tbRewardEntity
    UIWindManage.HideWind("WndEventShowReward")
    frames(5)
    return n, d
end
-- the plain reward window (shop, eye test, 777, boxes)
local function plainPrize()
    frames(10)
    local open = shown.WndShowReward ~= nil
    shown.WndShowReward = nil
    UIWindManage.HideWind("WndShowReward")
    frames(5)
    return open
end
local function start(eventId)
    local city = eventId > 9000000 and 2 or math.floor(eventId / 100) % 1000
    api.save().city.nodes = {}
    local node = api.addCityEvent(eventId, city)
    HandlerBranch.SendBranchInfo()
    frames(5)
    BranchEventModel.WorldMain_SpecifiedId = node.id
    BranchEventModel.EventBegin()
    return node
end
local function gone(node)
    for _, v in ipairs(events()) do if v.id == node.id then return false end end
    return true
end
local total = entity():totalFinishCnt()
local function finished(name, node)
    total = total + 1
    expect(name .. ": event is gone", gone(node), #events())
    expect(name .. ": counted", entity():totalFinishCnt() == total, entity():totalFinishCnt())
    expect(name .. ": nothing is waiting", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
end

local node
step("talk with a choice", function() node = start(100201) expect("talk ends", talk(), "") end)
expect("talk pays", prize() == 1, "")
finished("talk", node)
step("talk that costs gold", function() node = start(101301) expect("talk ends", talk(2), "") end)
expect("paid talk pays", (prize() or 0) > 0, "")
finished("paid talk", node)
step("quiz", function() node = start(100202) expect("quiz ends", talk(), "") end)
expect("quiz pays", (prize() or 0) > 0, "")
finished("quiz", node)
step("shop", function()
    node = start(100801)
    frames(20)
    local goods = DataMgr.Get(ShopData):GetShopItemListByType(SHOP_TYPE.EventShop)
    local left = 0
    for _, v in pairs(goods) do if v.shopId >= 112001 and v.shopId <= 112003 then left = left + v.leftCnt end end
    expect("three things for sale", left == 3, left)
    for _ = 1, 20 do
        local w = UIWindManage.GetWind("WndTalkMain")
        if w and w.ComTalkPanel.talkConfig.talkType == 5 then break end
        w.ComTalkPanel:DoTalkNext(w.ComTalkPanel.talkConfig.nextType1, w.ComTalkPanel.talkConfig.nextParam1)
        frames(12)
    end
    expect("shop page", UIWindManage.GetWind("WndTalkMain").ComTalkPanel.talkConfig.talkType == 5, "")
    HandlerShop.SendShopBuy("112001", "1")
    frames(10)
    for _, v in pairs(DataMgr.Get(ShopData):GetShopItemListByType(SHOP_TYPE.EventShop)) do
        if v.shopId == 112001 then expect("bought", v.leftCnt == 0, v.leftCnt) end
    end
    expect("bought thing is shown", plainPrize(), "")
    expect("shop closes", talk(), "")
end)
finished("shop", node)

local function game(name, eventId, window, play, wantPrize)
    step(name, function()
        node = start(eventId)
        talk()
        frames(20)
        expect(name .. ": window", UIWindManage.IsShowWind(window), window)
        play(UIWindManage.GetWind(window))
        frames(60)
    end)
    if wantPrize ~= false then expect(name .. ": pays", (prize() or 0) > 0, "") end
    finished(name, node)
    frames(20)
    expect(name .. ": window closes", not UIWindManage.IsShowWind(window), window)
end
game("dispatch", 100204, "WndDispatchMain", function(w)
    w:OnBtnOneKeyClick()
    w:OnBtnDispatchClick()
end)
game("cards", 101303, "WndTurnOverCard", function(w)
    HandlerBranch.SendFinish(w.m_parm.nodeId, w.m_parm.eventid, 1, "", w.m_parm.module)
end)
game("cards lost", 101303, "WndTurnOverCard", function(w)
    HandlerBranch.SendFinish(w.m_parm.nodeId, w.m_parm.eventid, 0, nil, w.m_parm.module)
end)
game("twenty-one", 100804, "WndTwentyOnePointMain", function(w)
    HandlerBranch.SendFinish(w.data.nodeId, w.data.nBaseEventId, 0, nil, w.data.nModule)
end)
game("sea robbery", 100803, "WndSeaRobbery", function(w) w:OnShipClick(2) end)
game("puzzle", 9000034, "WndPuzzleGame", function(w)
    HandlerBranch.SendUseSawPuzzle(w.data.nBaseEventId)
    HandlerBranch.SendFinish(w.data.nodeId, w.data.nBaseEventId, 1, nil, w.data.nModule)
end)
game("eye test", 100503, "WndEyeTestGame", function(w)
    w.ActionIndex = 1
    w:OnCupClick(w.RandomIndex)
    frames(20)
    expect("eye test: pays", plainPrize(), "")
end, false)
game("lucky ball", 9000025, "WndLuckyBall", function(w)
    w:OnBtnStartClick()
    frames(10)
    expect("lucky ball: a prize of the board", w.result >= 1 and w.result <= 4, w.result)
end)
shown.WndEventShowReward = nil
local kinds, jackpot = {}, false
for round = 1, 160 do
    node = start(100203)
    talk()
    frames(4)
    local w = UIWindManage.GetWind("WndLuck777")
    if round < 6 then
        w:OnBeginClick()
        frames(40)
        expect("777: pays", plainPrize(), "")
        expect("777: window closes", not UIWindManage.IsShowWind("WndLuck777"), "")
    else
        HandlerBranch.SendFinish(w.data.nodeId, w.data.nBaseEventId, 1, nil, w.data.nModule)
        frames(4)
    end
    total = total + 1
    kinds[w.RewardType] = (kinds[w.RewardType] or 0) + 1
    if round >= 6 and w.RewardType < 2 then
        for i = 1, 3 do
            local r, fits = w.RollReward[i], false
            for _, e in pairs(w.ShowEntityList) do
                if e:BaseId() == r.a and e:Num() * math.max(w.Multiples, 1) == r.b then fits = true end
            end
            if not fits then expect("reel shows a known prize", false, r.a .. "x" .. r.b) end
        end
    end
    UIWindManage.CloseWind("WndLuck777")
end
expect("777: normal, triple and jackpot", (kinds[0] or 0) > 100 and (kinds[1] or 0) > 0 and (kinds[2] or 0) > 0,
    (kinds[0] or 0) .. "/" .. (kinds[1] or 0) .. "/" .. (kinds[2] or 0))
total = total - 1
finished("777", node)

local function battle(eventId, win)
    node = start(eventId)
    talk()
    frames(40)
    expect("fight starts", GameMain:Instance():IsHaveBattle(BattleType.EBranchEvent), eventId)
    HandlerBattle.SendBattleEndResult(win, BattleType.EBranchEvent, fightId(BattleType.EBranchEvent))
    frames(20)
    talk()
    return prize()
end
step("lost fight", function() battle(200501, 0) end)
expect("lost fight keeps the event", not gone(node) and entity():totalFinishCnt() == total, entity():totalFinishCnt())
expect("nothing is waiting", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
step("won fight", function() expect("fight pays", (battle(200501, 1) or 0) > 0, "") end)
finished("fight", node)
expect("the city's own event is remembered", entity():drawLvReward() ~= nil and api.save().city.done.e200501 == 1, "")
step("talk, fight, talk", function() expect("story pays", (battle(300203, 1) or 0) > 0, "") end)
finished("story", node)

expect("level went up", entity():lv() > 1, entity():lv())
step("level box", function() HandlerBranch.SendDrawBranchEventLvReward(2) end)
expect("level box is shown", plainPrize(), "")
expect("level box is taken", entity():drawLvReward() == "2", entity():drawLvReward())
step("again", function() HandlerBranch.SendDrawBranchEventLvReward(2) end)
expect("only once", entity():drawLvReward() == "2", entity():drawLvReward())
expect("this week's box is ready", entity():NowFinishEvent() >= 50 and entity():DrawWeeklyFinishReward() == 0, entity():NowFinishEvent())
open("WndCityWeeklyMain", { type = 2 })
step("week box", function() UIWindManage.GetWind("WndCityWeeklyMain").curItem:OnBtnBoxClick() end)
expect("week box is shown", plainPrize(), "")
expect("week box is taken", entity():DrawWeeklyFinishReward() == 1, entity():DrawWeeklyFinishReward())
UIWindManage.HideWind("WndCityWeeklyMain")
api.save().city.week.begin = api.save().city.week.begin - 7 * 86400
step("a week later", function() HandlerBranch.SendBranchInfo() end)
expect("new week starts at 0", entity():NowFinishEvent() == 0 and entity():LastFinishEvent() > 100, entity():LastFinishEvent())
expect("badge of last week", entity():LastAchievementStr():find("^1001,") ~= nil, entity():LastAchievementStr())
open("WndCityWeeklyMain", { type = 1 })
step("last week's reward", function() UIWindManage.GetWind("WndCityWeeklyMain").curItem:OnBtnBoxClick() end)
expect("last week's reward is shown", plainPrize(), "")
expect("last week's reward is taken", entity():DrawWeeklyReward() == 1, entity():DrawWeeklyReward())
UIWindManage.HideWind("WndCityWeeklyMain")

api.save().city.nodes, api.save().city.next = {}, os.time() - 86400
step("a day away", function() HandlerBranch.SendBranchInfo() end)
expect("list fills up to the limit", #events() == entity():GetMaxHaveCount(), #events())
local reached = true
for _, v in ipairs(events()) do if v.chapter >= 30 then reached = false end end
expect("only cleared cities", reached, "")
api.save().city.total = 500
step("top level", function() HandlerBranch.SendBranchInfo() end)
open("WndCityEventMain")
expect("top level", entity():lv() == 100, entity():lv())
for l = 2, 100 do api.save().city.levels["l" .. l] = 1 end
step("box", function() HandlerBranch.SendDrawBranchBox() end)
expect("top box is paid", entity():BoxCnt() == 1, entity():BoxCnt())
expect("no request is left waiting", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
report("city")
