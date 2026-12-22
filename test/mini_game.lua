-- Arcade MiniGame hub & Lucky Turn (system 153): open hub, challenge info, spin Lucky Turn, limit enforcement, UI smoke.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local Server = package.loaded["Offline/Server"]
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- 1. Offline/MiniGame handlers are loaded (system 153 stays PENDING until harness.lua respects timer interval)
check("MiniGame handlers registered", Server.Api.H.ProtoID_NotifyMiniGameOpen ~= nil and Server.Api.H.ProtoID_MiniGameLuckTurn ~= nil)

local hd = DataMgr.Get(HappyTownData)
step("mini game open", function() HandlerHappyTown.SendGetHappyTownInfo() end)
-- Clear the tomorrow-midnight refresh timer so harness.lua (which ignores interval) does not loop 1540 every frame
FguiTimeModel.RemoveTime(FguiTimeModel.Type.HappyTown)
local games = hd:GetHappyTownInfo()
check("all 3 mini-games marked Opened",
    games[MINI_GAME_TYPE.Giant] and games[MINI_GAME_TYPE.Giant]:GetOpenCondition() == HappyTownModel.OPEN_CONDITION.Opened
    and games[MINI_GAME_TYPE.Gun] and games[MINI_GAME_TYPE.Gun]:GetOpenCondition() == HappyTownModel.OPEN_CONDITION.Opened
    and games[MINI_GAME_TYPE.Digital] and games[MINI_GAME_TYPE.Digital]:GetOpenCondition() == HappyTownModel.OPEN_CONDITION.Opened)

local rm = hd:GetRoleMiniGame()
check("NotifyMiniGameOpen populated roleMiniGame with dayLotteryCnt 0", rm and rm:DayLotteryCnt() == 0, rm and rm:DayLotteryCnt())

-- 2. Lucky Turn 1x spin
local gotLottery, gotRewards
local onTurn = function(lotteryId, rewardList)
    gotLottery, gotRewards = lotteryId, rewardList
end
WindEvent.AddListener(HandlerHappyTown.REFRESH_HAPPY_TOWN_LUCKTURN, onTurn)
step("lucky turn 1x", function() HandlerHappyTown.SendMiniGameLuckTurn(1) end)
WindEvent.RemoveListener(HandlerHappyTown.REFRESH_HAPPY_TOWN_LUCKTURN, onTurn)

check("lucky turn incremented dayLotteryCnt and returned rewards",
    hd:GetRoleMiniGame():DayLotteryCnt() == 1 and gotLottery and gotLottery > 0 and gotRewards and #gotRewards >= 1,
    tostring(gotLottery) .. ":" .. tostring(hd:GetRoleMiniGame():DayLotteryCnt()))

-- 3. Lucky Turn stops at daily shop slot limit
local shopCount = #(ShopModel.GetItemListByType(SHOP_TYPE.LuckTurn) or {})
local S = Server.Data()
S.miniGame.dayLotteryCnt = shopCount
step("lucky turn over limit", function() HandlerHappyTown.SendMiniGameLuckTurn(1) end)
check("over-limit spin does not increment dayLotteryCnt", S.miniGame.dayLotteryCnt == shopCount, S.miniGame.dayLotteryCnt)

-- 4. Upgrade event query safely reports inactive
step("lucky lottery info", function() HandlerHappyTown.SendGetLuckyLotteryInfo(0) end)
check("upgrade lottery inactive", not hd:GetIsLuckUpgrade())

-- 5. Live UI check
S.miniGame.dayLotteryCnt = 0
step("refresh challenge info", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_MiniGameChallengeInfo) end)
local shown = live()
open("WndHappyTownMain", { type = 1 })
FguiTimeModel.RemoveTime(FguiTimeModel.Type.HappyTown)
check("WndHappyTownMain opened", shown.WndHappyTownMain ~= nil)
if shown.WndHappyTownMain then UIWindManage.HideWind("WndHappyTownMain") end

report("mini_game")
