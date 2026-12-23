-- PI-14: the Game Machine as the phone opens it: nothing is asked for first, only the login and a tap.
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 4, 9, 60 end)
local shown = live()
frames(5)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local T = RoleSystemOpenModel.BaseSystemType
local town = DataMgr.Get(HappyTownData)
local function isOpen() return RoleSystemOpenModel.CheckSystemOpenByType(T.MiniGame, false, true) end

check("closed before stage 4-10", not isOpen())
step("stage 4-10", function() S.chapter.curFloor = 10 Api.pushOpen() frames(5) end)
check("open from stage 4-10", isOpen())
check("its data is asked for when it opens", town:GetRoleMiniGame() ~= nil, town:GetRoleMiniGame())

step("stage 12", function() S.chapter.curChapter, S.chapter.curFloor = 12, 1 Api.pushOpen() frames(5) end)
local GAMES = { Giant = MINI_GAME_TYPE.Giant, Gun = MINI_GAME_TYPE.Gun, Digital = MINI_GAME_TYPE.Digital }
for name, kind in pairs(GAMES) do
    step("task shortcut " .. name, function() HandlerJumpTo:JumpFunction("All#WndHappyTownMain#" .. kind) frames(10) end)
    local wnd = shown.WndHappyTownMain
    check(name .. ": the page opens with three games", wnd and wnd.listMenu.numItems == 3, wnd and wnd.listMenu.numItems)
    check(name .. ": the asked game is chosen", wnd and wnd.curSelectedGameType == kind, wnd and wnd.curSelectedGameType)
    check(name .. ": it is playable", wnd and town:GetHappyTownInfo()[kind]:GetOpenCondition() == HappyTownModel.OPEN_CONDITION.Opened
        and HappyTownModel.CheckMiniGameOpen(kind))
    UIWindManage.HideWind("WndHappyTownMain")
    frames(3)
end

step("the building", function() UIWindManage.ShowWind("WndHappyTownMain") frames(10) end)
local wnd = shown.WndHappyTownMain
check("the building opens it too", wnd and wnd.listMenu.numItems == 3 and wnd.curSelectedGameType ~= 0, wnd and wnd.curSelectedGameType)
step("the prize wheel", function() wnd:OnGame2Click() frames(10) end)
check("the wheel page is shown", wnd.curType == HappyTownModel.GameType.TurnTable, wnd.curType)
-- the wheel itself is an empty stand-in in the simulator, so what it reads is checked
local cost = HappyTownModel.GetLuckTurnCost()
check("the wheel has a price that can be paid", cost and BagModel.GetHaveNum(cost.cointype) >= cost.coinNum, cost and cost.cointype)
check("the wheel has prizes", #HappyTownModel.GetTurnRewards(math.max(HappyTownModel.GetThrougFloor(), 1)).rewardList >= 8)
local before = town:GetRoleMiniGame():DayLotteryCnt()
local got
local function onTurn(id, rewards) got = rewards end
WindEvent.AddListener(HandlerHappyTown.REFRESH_HAPPY_TOWN_LUCKTURN, onTurn)
step("draw", function() HandlerHappyTown.SendMiniGameLuckTurn(1) frames(10) end)
WindEvent.RemoveListener(HandlerHappyTown.REFRESH_HAPPY_TOWN_LUCKTURN, onTurn)
check("a draw gives a reward", got and #got > 0 and town:GetRoleMiniGame():DayLotteryCnt() == before + 1, town:GetRoleMiniGame():DayLotteryCnt())
step("back to the games", function() wnd:OnGame1Click() frames(5) end)

-- the big button starts each game
local request = Server.OnRequest
local names, asked = {}, {}
for name, id in pairs(netEventIDs) do names[id] = name end
Server.OnRequest = function(id, ...) asked[#asked + 1] = names[id] return request(id, ...) end
local entered = {}
HappyGiantMain.EnterGaint = function(_, p) entered.Giant = p.baseId end
HappyDigitalMain.EnterDigital = function(_, p) entered.Digital = p.baseId entered.saved = p.Save end
local function page(kind)
    if not UIWindManage.IsShowWind("WndHappyTownMain") then UIWindManage.ShowWind("WndHappyTownMain", { Index = kind }) end
    wnd = shown.WndHappyTownMain
    wnd.data, wnd.curSelectedGameType = { Index = kind }, kind
    wnd.curSelectedGameItem = wnd.ComGameMain
    wnd.curGameEntity = wnd.GameEntityList[kind]
    wnd.curLevel = 0
    wnd:RefreshCurItem()
    return wnd
end
local function unfinished(kind) return (wnd.GameEntityList[kind]:ChkSaveInfo()) end
local ASK = { Giant = "ProtoID_KyojinBattleBegin", Gun = "ProtoID_FightSuperShot", Digital = "ProtoID_PlayerDigitalStormBattleBegan" }
for name, kind in pairs(GAMES) do
    step("choose " .. name, function() page(kind) end)
    check(name .. ": nothing unfinished at first", not unfinished(kind))
    check(name .. ": starts at difficulty 1", wnd.curLevel == 1, wnd.curLevel)
    asked = {}
    step("start " .. name, function() wnd:OnBattleClick({ sender = {} }) frames(20) end)
    check(name .. ": the button starts it", table.concat(asked, " "):find(ASK[name], 1, true), table.concat(asked, " "))
end
check("Giant and Digital enter their first level", entered.Giant == 1001 and entered.Digital == 1001, entered.Giant)

-- Giant: stopped half way, goes on, ends
local giant, digital = DataMgr.Get(GiantRoleData), DataMgr.Get(DigitalRoleData)
step("giant half way", function() HandlerGiant.KyojinBattleStage(1001, 2, 3, 55, 0) frames(5) end)
check("Giant: the run is unfinished", unfinished(GAMES.Giant) and giant:GetRoleData().difficulty == 1, giant:GetRoleData().difficulty)
local count = S.stats.titan
step("giant goes on", function() page(GAMES.Giant):OnBattleClick({ sender = {} }) frames(10) end)
check("Giant: it goes on where it stopped", giant:GetRoleData().stage == 2 and giant:GetRoleData().bossHp == 55 and S.stats.titan == count, giant:GetRoleData().stage)
step("giant end", function() HandlerGiant.KyojinBattleEnd(1001, 2) frames(10) end)
check("Giant: nothing unfinished after the end", not unfinished(GAMES.Giant) and giant:GetRoleData().difficulty == 0, giant:GetRoleData().difficulty)
step("digital end", function() HandlerDigital.SendRoleBattleFinish(1001, 1300, 1) frames(10) end)
check("Digital: nothing unfinished after the end", not unfinished(GAMES.Digital) and digital:GetRoleBlock().difficulty == 0, digital:GetRoleBlock().difficulty)
step("gun end", function() HandlerGodGun.SendGetSuperShotReward(500, 1) frames(10) end)
check("Gun: nothing unfinished after the end", not unfinished(GAMES.Gun))
-- a save of an earlier build kept the difficulty of a finished run
S.digitalStorm.difficulty, S.digitalStorm.baseId = 3, 0
step("digital data", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_PlayerDigitalStormLevelData) frames(3) end)
check("Digital: an old finished run is not offered", digital:GetRoleBlock().difficulty == 0, digital:GetRoleBlock().difficulty)

-- a cleared level can be swept, as often as wanted
for name, kind in pairs(GAMES) do
    step("page " .. name, function() page(kind) wnd.curLevel = 1 end)
    check(name .. ": level 1 can be swept, level 2 is open", wnd.curGameEntity:ChkWasSweep(1) and wnd.curGameEntity:ChkWasOpen(2))
    local cleared = 0
    for i = 1, 5 do
        asked = {}
        step(name .. " sweep " .. i, function() wnd.curGameEntity.GameSweep(1) frames(10) end)
        if table.concat(asked, " "):find(ASK[name], 1, true) then cleared = cleared + 1 end
    end
    local n = name == "Giant" and giant:GetRoleGiantOpenById(1001).passNum or name == "Digital" and digital:GetRoleList()[1001].passNum
        or (GodGunModel.GetDiffPassCount(1))
    check(name .. ": five sweeps counted after the first clear", cleared == 5 and n == 6, n)
end
for name, kind in pairs(GAMES) do
    step(name .. " sweep button", function() page(kind) wnd.curLevel = 1 wnd:OnSweepClick() frames(5) end)
    check(name .. ": the sweep question is shown", shown.WndMiniGameSweepTip ~= nil)
    shown.WndMiniGameSweepTip = nil
    UIWindManage.HideWind("WndMiniGameSweepTip")
end
-- a better score gives the better reward of the table the page shows
local paid
local function gifts(fn)
    local real = Api.grant
    paid = nil
    Api.grant = function(list) paid = list return real(list) end
    step("run", function() fn() frames(10) end)
    Api.grant = real
    return paid
end
local function worth(kind, diff, score)   -- first item of the game's own table
    local row = MiniGameModel.GetSweepReward(kind, diff, score)[1]
    return row:BaseId() .. "x" .. row:Num()
end
local function firstOf(list) return list and list[1] and list[1].a .. "x" .. list[1].b end
local low = gifts(function() HandlerGodGun.SendFightSuperShot(1, 0) HandlerGodGun.SendGetSuperShotReward(2, 0) end)
check("Gun: a low score", firstOf(low) == worth(GAMES.Gun, 1, 2), firstOf(low))
local high = gifts(function() HandlerGodGun.SendFightSuperShot(1, 0) HandlerGodGun.SendGetSuperShotReward(20, 1) end)
check("Gun: a high score is worth more", firstOf(high) == worth(GAMES.Gun, 1, 20) and firstOf(high) ~= firstOf(low), firstOf(high))
local storm = gifts(function() HandlerDigital.SendRoleBattleBegan(1002, 0) HandlerDigital.SendRoleBattleFinish(1002, 1900, 0) end)
check("Digital: paid by score", firstOf(storm) == worth(GAMES.Digital, 2, 1900), firstOf(storm))
local titan = gifts(function() HandlerGiant.KyojinBattleBegin(1002, 0) HandlerGiant.KyojinBattleEnd(1002, 1) end)
check("Giant: paid by score", firstOf(titan) == worth(GAMES.Giant, 2, 100), firstOf(titan))
check("Giant: a won level is cleared", giant:GetRoleGiantOpenById(1002).passNum == 1, giant:GetRoleGiantOpenById(1002).passNum)
gifts(function() HandlerGiant.KyojinBattleBegin(1003, 0) HandlerGiant.KyojinBattleEnd(1003, 0) end)
check("Giant: a lost level is not cleared", giant:GetRoleGiantOpenById(1003).passNum == 0 and not unfinished(GAMES.Giant), giant:GetRoleGiantOpenById(1003).passNum)
print("waiting", next(ServerModel.CacheCountMap or {}))
report("game_machine")
