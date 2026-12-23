-- The weekly events: the page they share, race, collecting game, raffle, photos, badge shop, packs, rankings, targets, Monday.
dofile("crawl.lua")
local now, real, realDate = nil, os.time, os.date
os.time = function(t) if t then return real(t) end return now or real() end
os.date = function(f, t) return realDate(f, t or os.time()) end
local function clock(day, hour) now = real({ year = 2026, month = 5, day = day, hour = hour, min = 30, sec = 0 }) end
clock(4, 9)                          -- a Monday
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200 end)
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
local function has(id) return S.items[id] or 0 end
local BADGE = 835
check("badges are counted, not endless", not api.isCurrency(BADGE))
local activities = DataMgr.Get(ActivityData)
local function activity(id) return activities:GetActivityInfoByActivityId(id) end

-- photos
local TEAM = FORMATION_LOG_TYPE.HeroMemoryActive
local function photos() return hear("ProtoID_HeroPhotoInfo", function() HandlerHeroPhoto.SendHeroPhotoInfo(9401) end) end
local function choose(text)
    HandlerServer.SendClientCall(netEventIDs.ProtoID_SetFormationOnly, "type", TEAM, "heroList", "", "carrierList", "", "supportHeroList", text) frames(3)
end
local LENT = "510014,1;550001,2;620015,3;530014,4;560001,5;"
-- the page
check("one icon on the main page", activity(9400) ~= nil and activity(9400).entryClassifyMap[0] ~= nil)
ActivityModel.OnActivityClick(activity(9400)) frames(5)
check("the page opens", shown.WndGeneralActivity)
local page = hear("ProtoID_SceneThemeInfo", function() HandlerActivitySceneTheme.SendSceneThemeInfo(9400) end)
local ids = api.split(page.activitySceneTheme.subActivityGroup)
check("five events on it", #ids == 5, #ids)
for _, id in ipairs(ids) do
    local a = activities:GetActivityInfoByRelateIdAndEntryClassify(id, ActivityModel.EntryClassify.SceneTheme)
    check("event " .. id .. " is found", a and a.id == id)
    if a then
        ActivityModel.OnActivityClick(a) frames(5)
        ActivityModel.GetActivityRedPoint(a)
    end
end
for _, name in ipairs({ "WndHeroPhoto", "WndDragonBoatRace", "WndCollectGame", "WndAnniversaryDraw", "WndAnniversaryShop" }) do
    check(name .. " opened", shown[name])
    UIWindManage.HideWind(name)
end
check("the page is red", DataMgr.Get(ActivitySceneThemeData):GetSceneThemeRed(9400) == true)

-- race
local function boat() return hear("ProtoID_DragonBoatRaceInfo", function() HandlerDragonBoatRace.SendDragonBoatRaceInfo(9402) end) end
local function race(score) return hear("ProtoID_DragonBoatRaceReport", function() HandlerDragonBoatRace.SendDragonBoatRaceReport(9402, score) end) end
check("three free races", boat().leftFreeNum == 3)
local before = has(BADGE)
local r = race(400)
check("a race pays badges", has(BADGE) == before + 50, has(BADGE) - before)
check("it counts", r.oldLv == 0 and r.newLv == 1 and boat().score == 400 and r.leftFreeNum == 2, r.newLv)
check("a broken score is worth nothing", race(0 / 0) and boat().score == 400 and race(-5) and boat().score == 400, boat().score)
check("a score out of reach is cut", race(1e9) and boat().score == 1300, boat().score)
check("then races for diamonds", race(100) and boat().leftFreeNum == 0 and boat().score == 1400)
local function order(pay, text) HandlerServer.SendClientCall(netEventIDs.ProtoID_GetOrderId, "payId", pay, "channelId", 0, "extendParam", text) frames(3) end
order(9000401, "ActivityGameCollection##9403")
check("the perk of another event is refused", boat().buyPrivilege == 0)
order(9000401, "ActivityGameCollection##9402")
check("the race perk", boat().buyPrivilege == 1)
local vip = S.vipPoint
order(9000401, "ActivityGameCollection##9402")
check("not twice", S.vipPoint == vip)
r = race(100)
check("it adds distance", r.privilegeAddScore == 20 and boat().score == 1520, r.privilegeAddScore)

-- collecting game
local function collect() return hear("ProtoID_CollectGameInfo", function() HandlerCollectGame.SendGetCollectGameInfo(9403) end) end
local c = collect()
check("six things fall", #c.activityCollectDropPropList == 6 and c.leftFreeNum == 3)
r = hear("ProtoID_CollectGameReport", function() HandlerCollectGame.SendCollectGameReport(9403, 600) end)
check("a game pays", r.score == 600 and r.privilegeAddScore == 0 and S.events.collect.score == 600)
order(9000402, "ActivityCollectDropGame#9403")
check("the table perk", collect().buyPrivilege == 1)

-- targets
for _, id in ipairs({ 9422, 9423 }) do
    open("WndTargetSmall", { cfgActivity = activity(id), isFirstOpen = true, HideBanner = true })
    UIWindManage.HideWind("WndTargetSmall")
end
local function claim(id, goal) return hear("ProtoID_GetTargetActivityReward", function()
    HandlerServer.SendClientCall(netEventIDs.ProtoID_GetTargetActivityReward, "activityId", id, "id", goal, "choose", 0) end) end
before = has(BADGE)
local got = claim(9422, 942201)
check("a target pays once", got and got.roleActivityTarget.state == 2 and has(BADGE) == before + 50 and not claim(9422, 942201), has(BADGE) - before)
check("not before it is reached", not claim(9422, 942206))
check("the 1000 metres count", claim(9422, 942203) ~= nil)

-- raffle
local function raffle() return hear("ProtoID_GetLuckyRaffleInfo", function() HandlerLuckyRaffle.SendGetLuckyRaffleInfo(9404) end) end
local function draw(kind) return hear("ProtoID_LuckyRaffleDraw", function() HandlerLuckyRaffle.SendLuckyRaffleDraw(9404, kind) end) end
check("a free draw", raffle().roleRaffle.useFreeNum == 0 and #draw(1).rewardList == 1 and raffle().roleRaffle.useFreeNum == 1)
check("an unknown kind is refused", not draw(3))
local chances = 0
for part in raffle().activityLuckyRaffle.showReward:gmatch("[^|]+") do chances = chances + tonumber(part:match("^%d+#%d+#(%d+)")) end
check("the chances add up to 100%", chances == 10000, chances)
S.events.raffle.luck = 199
local ten = draw(2)
check("full luck gives a big prize and empties", #ten.rewardList == 10 and ten.bigRewardIndex[1] == 1 and S.events.raffle.luck <= 40, ten.bigRewardIndex[1])
check("the draws count for the ranking", S.events.raffle.draws == 11)
open("WndDrawBuff", { activityLuckyRaffle = raffle().activityLuckyRaffle, roleRaffle = raffle().roleRaffle, serverCount = raffle().serverCount })
UIWindManage.HideWind("WndDrawBuff")

-- rankings
for id, kind in pairs({ [9412] = RANK_TYPE.ActivityConsume, [9414] = RANK_TYPE.SRTurntable }) do
    local info = hear("ProtoID_RankActivityInfo", function() HandlerActivityRank.SendRankActivityInfo(id) end)
    check("ranking " .. id, info and info.activityRank.type == kind and #info.activityRankRewardList == 6)
    HandlerRank.SendGetRankInfo(kind, 5, 0, id) frames(3)
    local rank = DataMgr.Get(RankData):GetRankInfo(kind)
    check("ranking " .. id .. " has places", rank and rank.selfRank:Rank() > 0 and rank.mapRank:Find(1) ~= nil, rank and rank.selfRank:Rank())
end

-- packs
local function packs(id) return DataMgr.Get(DrechargeActivityData):GetRoleListByRelateId(id) end
check("three packs for race and raffle", #packs(9402) == 3 and #packs(9404) == 3, #packs(9402))
open("WndDirectPurchase", { cfgActivity = activity(9402) })
before = has(BADGE)
HandlerDrechargeActivity.SendGetDrechargeActivityGift(9511, 9402) frames(3)
HandlerDrechargeActivity.SendGetDrechargeActivityGift(9511, 9402) frames(3)
check("the free pack once a day", has(BADGE) == before + 30, has(BADGE) - before)
for _ = 1, 4 do HandlerDrechargeActivity.SendGetDrechargeActivityGift(9512, 9402) frames(3) end
check("a diamond pack three times a week", has(BADGE) == before + 930, has(BADGE) - before)
UIWindManage.HideWind("WndDirectPurchase")

-- badge shop
local function buy(i, n) return hear("ProtoID_GetExchangeActivityReward", function() HandlerActivityExChange.SendGetExchangeActivityReward(9405, i, n) end) end
S.items[BADGE] = 399
check("too few badges", not buy(8, 1) and has(BADGE) == 399)
S.items[BADGE] = 5000
local cards = has(50003)
check("an exchange", buy(8, 2) and has(BADGE) == 4200 and has(50003) == cards + 2, has(BADGE))
check("not over the limit", not buy(8, 4) and has(BADGE) == 4200)
check("no broken amounts", not buy(8, -1) and not buy(8, 0.5) and not buy(99, 1) and has(BADGE) == 4200)
open("WndAnniversaryShop", { cfgActivity = activity(9405) })
UIWindManage.HideWind("WndAnniversaryShop")

-- photos without fighting
local function shoot(i, win, text)
    choose(text or LENT)
    local started = hear("ProtoID_GoToBattle", function() HandlerHeroPhoto.SendHeroPhotoFight(9401, i) end)
    local result = hear("ProtoID_HeroPhotoFightResult", function()
        HandlerServer.SendClientCall(netEventIDs.ProtoID_BattleEnd, "isWin", win and 1 or 0, "fightType", BattleType.EHeroPhoto) end)
    return started, result
end
local info = photos()
check("seven photos to take", #info.activityDailyPhotoList == 7 and info.leftChallengeCount == 7)
for _, one in ipairs(info.activityDailyPhotoList) do for _, id in ipairs(api.split(one.optionalRoles)) do
    if not ConfigMgr.Get(ConfigData.BaseSupportHero):GetById(id) then check("lent hero " .. id, false) end end end
open("WndHeroPhoto", { cfgActivity = activity(9401) })
open("WndHeroPhotoReward", { roleInfo = info.roleActivityDailyPhotoList[1], acivityInfo = info.activityDailyPhotoList[1], activityControl = activity(9401) })
shown.WndBattleFormation = nil
function SceneManager:LoadingEnvironment(_, _, _, done) done() end
if not UIWindManage.GetWind("WndMainUI") then
    local find = UIWindManage.GetWind
    function UIWindManage.GetWind(name) return name == "WndMainUI" and { SetIsMoveOutScreen = function() end } or find(name) end
end
UIWindManage.GetWind("WndHeroPhotoReward"):OnSureBtnClick() frames(5)
check("the team window opens for a photo", shown.WndBattleFormation)
UIWindManage.HideWind("WndBattleFormation") UIWindManage.HideWind("WndHeroPhotoReward")
check("no fight without heroes", not shoot(1, true, ""))
check("no fight with heroes that are not lent", not shoot(1, true, "510019,1;999,2"))
local heroes = 0 for _ in pairs(S.heroes) do heroes = heroes + 1 end
local start, lost = shoot(1, false)
local sides = { 0, 0 }
for _, u in ipairs(start.battleHeros) do if u.attrInfo.hp then sides[u.side] = sides[u.side] + 1 check("a fighter with stats", u.attrInfo.hp > 1000 and u.attrInfo.atk > 100, u.attrInfo.hp) end end
check("five against five", sides[1] == 5 and sides[2] == 5, sides[1] .. "/" .. sides[2])
check("they are awakened", start.battleHeros[1].m_awakeningTimes == 2, start.battleHeros[1].m_awakeningTimes)
local after = 0 for _ in pairs(S.heroes) do after = after + 1 end
check("the lent heroes leave nothing in the save", after == heroes)
check("a lost fight takes no photo", lost and #lost.rewardList == 0 and photos().leftChallengeCount == 7)
for i = 1, 7 do shoot(i, true) end
info = photos()
check("all photos taken", info.leftChallengeCount == 0 and info.bigRewardState.state == 1, info.leftChallengeCount)
check("no photo twice", not shoot(3, true))
local cake = hear("ProtoID_HeroPhotoPickReward", function() HandlerHeroPhoto.SendHeroPhotoPickReward(9401, 0, 1) end)
check("the cake", cake and #cake.rewardList == 5 and photos().bigRewardState.state == 4)
check("only one cake", not hear("ProtoID_HeroPhotoPickReward", function() HandlerHeroPhoto.SendHeroPhotoPickReward(9401, 0, 1) end))

-- the next day, a clock set back, the next week
clock(5, 9)
check("a new day: free races, draw and pack again", boat().leftFreeNum == 3 and raffle().roleRaffle.useFreeNum == 0)
clock(3, 9)
check("a clock set back starts nothing", boat().score == 1520 and photos().leftChallengeCount == 0)
local mails, badges = #S.mail, has(BADGE)
clock(11, 9) boat()
check("Monday: everything new", S.events.boat.score == 0 and S.events.raffle.draws == 0 and photos().leftChallengeCount == 7 and boat().buyPrivilege == 0)
check("badges stay", has(BADGE) == badges)
check("places and targets by mail", #S.mail == mails + 3, #S.mail - mails)
check("the list has the new end", activity(9402).endTime > os.time() and activity(9402).endTime <= os.time() + 7 * 86400)
check("the other look for the collecting game", activity(9403).subType == 1 - (c.activityCollectDropPropList[1].collectRes:find("music") and 1 or 0), activity(9403).subType)
open("WndHeroPhoto", { cfgActivity = activity(9401) })
report("events")
