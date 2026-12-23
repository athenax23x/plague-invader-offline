-- The player's page and the rankings, clicked through in the real windows.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 40, 1, 150
end)
local shown = live()
local api = package.loaded["Offline/Server"].Api
local role = DataMgr.Get(RoleData)
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local function open(name, data)
    UIWindManage.ShowWind(name, data or {})
    frames(5)
    return shown[name]
end
local tips = {}
local plainTip = GlobalFunc.ShowTipWin
GlobalFunc.ShowTipWin = function(text, ...) tips[#tips + 1] = text return plainTip(text, ...) end

------------------------------------------------ album
local _, mine = next(api.save().heroes)
expect("album knows the heroes owned", role:ChkHistoryHero(mine.baseId), mine.baseId)
expect("album does not know others", not role:ChkHistoryHero(40001), "")
api.addHero(40001)
frames(5)
expect("a new hero enters the album", role:ChkHistoryHero(40001), "")

------------------------------------------------ portraits
local heads = DataMgr.Get(HeadData)
local wnd = open("WndHeadMain")
expect("head window", wnd ~= nil, "")
wnd:OnListMenuClick(1)
frames(2)
expect("default portrait is owned and in use", HeadModel.SkinIsUse(1001, 1), role:RoleEntity():Icon())
local before = api.heroRecord(mine).power
local entry = 1400011
expect("portrait item came with the hero", HeadModel.canUpLevel(entry), "")
wnd:ClikBySinkId(140001)
frames(2)
wnd:OnUpgradeClick()
frames(3)
expect("portrait unlocked", heads:GetHaveSkinByTypeAndId(1, 140001) ~= nil, "")
expect("heroes became stronger", api.heroRecord(mine).power > before, api.heroRecord(mine).power - before)
wnd:ClikBySinkId(140001)
frames(2)
wnd:OnUseClick()
frames(3)
expect("portrait in use", role:RoleEntity():Icon() == entry, role:RoleEntity():Icon())
api.grant({ { a = 11400011, b = 10 } })
frames(3)
wnd:ClikBySinkId(140001)
frames(2)
wnd:OnUpgradeClick()
frames(3)
expect("portrait level 2", heads:GetHaveSkinByTypeAndId(1, 140001):SkinLv() == 2, "")
expect("still the same portrait after a restart", api.roleRecord().icon == 1400012, api.roleRecord().icon)

------------------------------------------------ V gifts, recommended teams
local vip = open("WndVipPrivileges")
expect("V window", vip ~= nil, "")
HandlerVip.SendGetVipGift(5)
frames(3)
expect("V5 gift taken", role:RoleExtendEntity():Raw().drawVipGiftList[1] == 5, "")
expect("V5 gift shows as taken", VipModel.GetLvRed(5) == false, "")
expect("shards from the V5 gift", BagModel.GetHaveNum(55031) == 50, BagModel.GetHaveNum(55031))
UIWindManage.HideWind("WndVipPrivileges")
frames(2)
shown.WndVipPrivileges = nil
expect("the top-up button leads to the V gifts", open("WndVipMain") == nil and shown.WndVipPrivileges ~= nil, "")
local team = ConfigMgr.Get(ConfigData.BaseHeroLineupShow):GetByIndex(1)
for id in team.lineup:gmatch("%d+") do api.addHero(tonumber(id)) end
frames(5)
HandlerHero.SendDrawHeroLineupGift(team.id)
frames(3)
expect("team gift taken", DataMgr.Get(HeroData):GetHeroLineupById(team.id) == true, team.id)

------------------------------------------------ rankings
local ranks = DataMgr.Get(RankData)
expect("ranking window", open("WndRankMain") ~= nil, "")
for _, kind in ipairs(RankModel.CommonRankType) do
    local list = open("WndRankListMain", { rankType = kind })
    local info = ranks:GetRankInfo(kind)
    local size = info and info.mapRank:Size()
    expect("list " .. kind, list and info and (size == 20 or kind == RANK_TYPE.GuildPower), size)
    if size == 20 then
        list:ReqRankList()
        frames(3)
        expect("list " .. kind .. " goes on", info.mapRank:Size() > 20, info.mapRank:Size())
        local last
        for i = 1, info.mapRank:Size() do
            local e = info.mapRank:Find(i)
            if not e or (last and e:Score() > last) then expect("order of " .. kind, false, i) break end
            last = e:Score()
        end
    end
    UIWindManage.HideWind("WndRankListMain")
    frames(2)
end
for _, camp in ipairs({ 99, 1, 2, 3, 4 }) do
    local kind = CampTowerModel.CampRankType[camp]
    expect("tower list " .. camp, open("WndRankListMain", { rankType = kind, camp = camp }) and ranks:GetRankInfo(kind), kind)
    UIWindManage.HideWind("WndRankListMain")
    frames(2)
end
api.save().tower["camp99"] = 500
HandlerRank.SendGetRankInfo(RANK_TYPE.CampTower, 3)
frames(3)
expect("the player leads the tower", ranks:GetRankInfo(RANK_TYPE.CampTower).selfRank:Rank() == 1, "")
HandlerRank.SendGetTopRankInfo()
frames(3)
local reward = open("WndRankReward", { rankType = RANK_TYPE.CampTower })
expect("reward window", reward ~= nil, "")
local first = ranks:GetRewardListByType(RANK_TYPE.CampTower)[1]
expect("first gift is open", first and first:GetRewardState() == 0, first and first:BaseId())
HandlerRank.SendGetReward(first:BaseId())
frames(3)
expect("gift marked as taken", role:RoleExtendEntity():GetDrawTopGiftStr():Find(first:BaseId()) ~= nil, "")
expect("open gifts come first", ranks:GetRewardListByType(RANK_TYPE.CampTower)[1]:BaseId() ~= first:BaseId(), "")

------------------------------------------------ invalid rankType handling (PI-04B)
local lastRankCode, lastRankResult, rankErrors = nil, nil, 0
local plainLog = OfflineLog
OfflineLog = function(msg)
    if tostring(msg):find("lua error:") then rankErrors = rankErrors + 1 end
    return plainLog(msg)
end
Event.AddListener("ProtoID_GetRankInfo", function(retcode, result)
    lastRankCode, lastRankResult = retcode, result
end)
for _, bad in ipairs({ { label = "missing", data = {} }, { label = "nonnumeric", data = { rankType = "bad" } } }) do
    lastRankCode, lastRankResult = nil, nil
    local errBefore = rankErrors
    local w = open("WndRankListMain", bad.data)
    expect("rank " .. bad.label .. " fails safely", lastRankCode == 0 and type(lastRankResult and lastRankResult.msg) == "string", tostring(lastRankCode) .. ":" .. type(lastRankResult and lastRankResult.msg))
    expect("rank " .. bad.label .. " no lua error", rankErrors == errBefore, rankErrors - errBefore)
    expect("rank " .. bad.label .. " stores no nil entry", ranks:GetRankInfo(bad.data.rankType) == nil, "")
    if w then w:OnCloseClick() else UIWindManage.HideWind("WndRankListMain") end
    frames(2)
end
lastRankCode, lastRankResult = nil, nil
local errBeforeNan = rankErrors
HandlerRank.SendGetRankInfo("nan", 20, 0)
frames(3)
expect("rank nan fails safely", lastRankCode == 0 and type(lastRankResult and lastRankResult.msg) == "string", tostring(lastRankCode) .. ":" .. type(lastRankResult and lastRankResult.msg))
expect("rank nan no lua error", rankErrors == errBeforeNan, rankErrors - errBeforeNan)
for _, kind in ipairs({ RANK_TYPE.CampTower, RANK_TYPE.Power, RANK_TYPE.CampTower }) do
    lastRankCode, lastRankResult = nil, nil
    ranks:ClearRankType(kind)
    local w = open("WndRankListMain", { rankType = kind })
    local info = ranks:GetRankInfo(kind)
    local size = info and info.mapRank:Size()
    expect("reopen rank " .. kind, w ~= nil and lastRankCode == 1 and size == 20, tostring(lastRankCode) .. ":" .. tostring(size))
    if w then w:OnCloseClick() else UIWindManage.HideWind("WndRankListMain") end
    frames(2)
end
OfflineLog = plainLog
print("tips", table.concat(tips, " | "))
os.exit(0)
