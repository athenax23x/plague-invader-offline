-- Pinnacle Arena and 3v3 Arena: opponents with three teams, from five steps below the player up to an equal, the result
-- windows, gifts, new days and new seasons. Argument "fights": whole fights with all three rounds on the screen instead.
dofile("crawl.lua")
dofile("world.lua")
arg = arg or {}
local real = arg[1] == "fights"
math.randomseed(tonumber(arg[2]) or 1)
local TEAMS = { [102] = 1, [103] = 2, [104] = 3 }
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    S.heroes, S.nextHeroId = {}, 200
    local BASE, t, camps = {}, ConfigMgr.Get(ConfigData.BaseHero), {}
    for i = 1, t:GetCount() do
        local row = t:GetByIndex(i)
        local n = camps[row.camp] or 0
        if row.id < 100000 and row.officialHero == 1 and row.star <= 9 and row.maxStar >= 9 and row.camp <= 5 and n < 3 then
            camps[row.camp], BASE[n * 5 + row.camp] = n + 1, row.id
        end
    end
    local places = { "", "", "" }
    for i, baseId in ipairs(BASE) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 9, lv = 200, lock = 0 }
        local team = math.floor((i - 1) / 5) + 1
        places[team] = places[team] .. (100 + i) .. "," .. ((i - 1) % 5 + 1) .. ";"
    end
    S.formations[100].heroListStr = places[1]
    for _, kinds in ipairs({ { FORMATION_LOG_TYPE.SkyArenaOne, FORMATION_LOG_TYPE.SkyArenaTwo, FORMATION_LOG_TYPE.SkyArenaThree },
        { FORMATION_LOG_TYPE.pinnacleArenaOne, FORMATION_LOG_TYPE.pinnacleArenaTwo, FORMATION_LOG_TYPE.PinnacleArenaThree } }) do
        for i, kind in ipairs(kinds) do
            S.formations[kind] = { type = kind, heroListStr = places[i], carrierListStr = "", supportHeroListStr = "", hideHeroStr = "" }
        end
    end
end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local bad = 0
local function check(name, good, value)
    if not good then bad = bad + 1 end
    print((good and "ok   " or "FAIL ") .. name .. " (" .. tostring(value) .. ")")
end
local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
local peak, sky = DataMgr.Get(CrossPinnacleArenaData), DataMgr.Get(Arena33Data)
local PEAK, SKY = BattleType.PinnacleArena, BattleType.ESkyArena
local field = Battlefield:Instance()

for id, name in pairs({ [80] = "3v3 Arena", [101] = "its shop", [172] = "Pinnacle Arena", [103] = "its shop (cross)" }) do
    check(name .. " is open", RoleSystemOpenModel.CheckSystemOpenByType(id, false, false), id)
end

------------------------------------------------------------ whole fights
if real then
    open("WndMainUI")
    LOGS = {}
    local function round(kind)
        local id = field:GetBattlefiledID(kind)
        local zone = field:GetBFZone(id)
        return zone and zone._bfZoneState == 5 and shown.WndBattleFighting and zone:GetIndex(), id
    end
    local function whole(name, kind, window, start, skipIn)
        step(name .. ": start", start, 0)
        local met, id = {}, nil
        local took = play(500, function()
            local index, now = round(kind)
            if index then met[index], id = true, now end
            if skipIn and index == skipIn then
                step(name .. ": skip", function() shown.WndBattleFighting:OnPassClick() end, 0)
                skipIn = nil
            end
            return shown[window]
        end)
        check(name .. ": result window", shown[window], string.format("%.0f s", took))
        if not shown[window] then
            print("     rounds met " .. count(met) .. ", queue " .. #HandlerMessage.MessageMgrData .. " " .. tostring((HandlerMessage.MessageMgrData[1] or {}).soloKey))
            for wnd in pairs(shown) do print("     open: " .. tostring(wnd)) end
            return worldErrors(5)
        end
        local rounds = {}
        for i = 1, 3 do rounds[i] = tostring(DataMgr.Get(BattleRecordData):GetClientReport(id, i).iResult) end
        print("     rounds " .. table.concat(rounds, " "))
        check(name .. ": the match window is gone", not shown.WndCrossArenaMatch and not shown.WndArena33LoadingEnd, "")
        play(8)
        check(name .. ": nothing starts behind the result", not round(kind), "")
        return met, rounds
    end
    local function won(rounds) local n = 0 for _, r in ipairs(rounds) do if r == "1" then n = n + 1 end end return n >= 2 end
    for n = 1, 2 do
        local before = S.arena3.peak.fights
        local met, rounds = whole("pinnacle " .. n, PEAK, "WndBattleSettlement", function()
            UIWindManage.ShowWind("ArenaMain", { type = ARENA_TAB.PinnacleArena })
            frames(20)
            local page = UIWindManage.GetWind("ArenaMain")
            if page.curTab ~= ARENA_TAB.PinnacleArena then page:OnListMenuClick(ARENA_TAB.PinnacleArena) frames(20) end
            page.curItem:OnBattleClick()
        end, n == 2 and 2)
        UIWindManage.HideWind("ArenaMain")
        if met then
            check("pinnacle " .. n .. ": rounds seen", count(met) == (n == 1 and 3 or 2), count(met))
            check("pinnacle " .. n .. ": counted once", S.arena3.peak.fights == before + 1, S.arena3.peak.fights)
            if n == 1 then check("better of three", peak:GetAttackResult().isWin == nil or S.arena3.peak.records[1].isWin == won(rounds), tostring(won(rounds))) end
            step("close", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
            play(4)
            check("pinnacle " .. n .. ": closed", not shown.WndBattleSettlement and not shown.WndBattleFighting and field:GetBattlefiledID(PEAK) < 0, "")
        end
    end
    for n = 1, 2 do
        local before = S.arena3.sky.fights
        local met, rounds = whole("3v3 " .. n, SKY, "WndArena33Finish", function()
            UIWindManage.ShowWind("WndArena33Loading")
            frames(2)
            shown.WndArena33Loading.NeedTime = 0        -- it searches for up to two seconds of the real clock
            HandlerArena33.SendMatchSkyArena()
        end, n == 2 and 2)
        if met then
            check("3v3 " .. n .. ": rounds seen", count(met) == (n == 1 and 3 or 2), count(met))
            check("3v3 " .. n .. ": counted once", S.arena3.sky.fights == before + 1, S.arena3.sky.fights)
            local finish = shown.WndArena33Finish
            check("3v3 " .. n .. ": three results", finish.WinCount + finish.LostCount == 3, finish.WinCount .. ":" .. finish.LostCount)
            check("3v3 " .. n .. ": better of three", (finish.WinCount > finish.LostCount) == sky:GetResult().isWin, sky:GetResult().isWin)
            step("report", function() finish:OnWarReportClick() end, 0)
            UIWindManage.HideWind("WndBattleStatistics")
            step("cards", function() finish:OnRewardClick() finish:CardItemClick({ data = { iTag = 0 } }) end, 0)
            step("close", function() finish:OnRewardClick() end, 0)
            play(5)
            check("3v3 " .. n .. ": closed", not shown.WndArena33Finish and not shown.WndBattleFighting and field:GetBattlefiledID(SKY) < 0, "")
        end
    end
    check("nothing is waiting", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
    worldErrors(5)
    local seen = {}
    for _, line in ipairs(LOGS) do
        local text = tostring(line):sub(1, 250)
        if text:sub(1, 1) == "E" and not seen[text] then seen[text] = true print("LOG " .. text) end
    end
    return report("arena3 fights")
end

------------------------------------------------------------ opponents
local match
WindEvent.AddListener(HandlerPinnacleArena.WND_EVENT_MATCH, function(r) match = r end)
local own = api.roleRecord().id
local function gapOf(id) return math.floor((id - 700000000) / 10000) end
local function offers(kind)
    local seen = {}
    for _ = 1, 40 do
        if kind == PEAK then HandlerPinnacleArena.SendMatch() frames(2) seen[gapOf(match.targetId)] = true
        else HandlerArena33.SendMatchSkyArena() frames(2) seen[gapOf(sky:Get_TargetRoleId())] = true end
    end
    local list = {}
    for gap = 0, 5 do if seen[gap] then list[#list + 1] = gap end end
    return table.concat(list, " ")
end
local wanted = { { 0, "4 5" }, { 10, "3 4" }, { 19, "2 3" }, { 31, "1 2" }, { 46, "0 1" }, { 61, "0" } }
for i, w in ipairs(wanted) do
    S.arena3.peak.score, S.arena3.sky.score = w[1], 1000 + (i - 1) * 100
    local a, b = offers(PEAK), offers(SKY)
    check("opponents with " .. w[1] .. " stars", a == w[2], a)
    check("opponents with " .. 1000 + (i - 1) * 100 .. " points", b == w[2], b)
end

-- three teams on a card, their strength is measured by the player's own three
local cards = {}
WindEvent.AddListener(HandlerChat.WND_EVENT_ROLE_FORMATION_INFO, function(r) cards[r.formation.type] = r end)
S.arena3.peak.score = 61
HandlerPinnacleArena.SendMatch() frames(2)
local target = match.randomList[1]
local mine = 0
for _, kind in ipairs(PinnacleArenaModel.FormationList) do mine = mine + (api.wholePower(kind)) end
local LOW, HIGH = 102 / 101 - 0.0001, 111 / 101 + 0.0001
check("an opponent is a little above all three teams", target.power / mine >= LOW and target.power / mine <= HIGH, target.power / mine)
local heroes, sum = {}, 0
for _, kind in ipairs(PinnacleArenaModel.FormationList) do
    HandlerChat.SendGetRoleFormation(match.targetId, kind) frames(2)
    for _, r in ipairs(cards[kind] and cards[kind].heroList or {}) do heroes[r.baseId] = r end
    sum = sum + (cards[kind] and cards[kind].power or 0)
end
check("fifteen different heroes", count(heroes) == 15, count(heroes))
check("the card adds up", math.abs(sum / target.power - 1) < 0.001, sum / target.power)
local developed = true
for _, r in pairs(heroes) do
    if r.heroLv < 240 or r.star ~= ConfigMgr.Get(ConfigData.BaseHero):GetById(r.baseId).maxStar then developed = false end
end
check("their heroes are fully developed", developed, "")
step("card window", function()
    local entity = ArenaRankEntity.New()
    entity:Parse(target)
    UIWindManage.ShowWind("WndArena33PlayerInfo", { data = entity, formationList = PinnacleArenaModel.FormationList,
        formationType = FORMATION_LOG_TYPE.pinnacleArenaOne })
end)
UIWindManage.CloseWind("WndArena33PlayerInfo")

------------------------------------------------------------ results without a screen
local rounds = {}
Event.AddListener("ProtoID_GoToBattle", function(_, r) rounds[r.index] = r end)
local function strength(r, side)
    local hp, atk = 0, 0
    for _, u in ipairs(r.battleHeros) do
        if u.side == side and u.objType == require("Battle/DefineEnum").EUnitType.Hero then hp, atk = hp + (u.attrInfo.hp or 0), atk + (u.attrInfo.atk or 0) end
    end
    return math.sqrt(hp) * math.sqrt(atk)
end
local function over(kind)
    local id = field:GetBattlefiledID(kind)
    if id >= 0 then field:DestroyBattleFileZone(id) end
    UIWindManage.CloseWind("WndBattleFighting")
    frames(5)
end
local wins, figures                    -- what the report window finds while the result is on the screen
local function peakFight(results)
    match = nil
    HandlerPinnacleArena.SendMatch() frames(5)
    peak:SetBattleEntity(ArenaRankEntity.New())
    HandlerPinnacleArena.SendAttack(match.targetId) frames(5)
    for i, r in ipairs(results) do DataMgr.Get(BattleRecordData):SetClientReportRuslt(rounds[1].bfId, i, 10, r) end
    HandlerBattle.SendBattleEndResult(1, PEAK, rounds[1].bfId) frames(5)
    local stats = DataMgr.Get(BattleStatisticsData)
    wins = tostring(stats:GetWinData(rounds[1].bfId, 1)) .. tostring(stats:GetWinData(rounds[1].bfId, 2)) .. tostring(stats:GetWinData(rounds[1].bfId, 3))
    figures = count(stats:GetTransformationData(rounds[1].bfId, 1).unit)
    over(PEAK)
end
S.arena3.peak.score = 61
step("lost 1:2, last round won", function() peakFight({ 0, 0, 1 }) end)
check("three rounds", count(rounds) == 3, count(rounds))
-- what the line-up of a side is worth on top of its value: faction bonus, and what a missing role costs
local Unit = require("Battle/DefineEnum").EUnitType
local function worth(r, side)
    local heroes = {}
    for _, u in ipairs(r.battleHeros) do
        if u.side == side and u.objType == Unit.Hero and u.isFighting ~= false then heroes[#heroes + 1] = u end
    end
    local lineup = package.loaded["Offline/Server"].Api.lineup(heroes)
    return (1 + lineup.faction) * (1 - 0.05 * #lineup.lack)
end
for i = 1, 3 do
    local share = strength(rounds[i], 2) / strength(rounds[i], 1)
    -- a team carries its line-up as a whole, the opponents' heroes stand for their team
    local value = share * worth(rounds[i], 1) / worth(rounds[i], 2)
    -- their watches add up to 28% life and 8% attack on top, as the player's do
    check("round " .. i .. ": a little above in the fight", value > 1 and value < 111 / 101 * math.sqrt(1.28 * 1.08) + 0.01,
        share .. " by value " .. value)
end
check("a lost fight costs a star", S.arena3.peak.score == 60 and S.arena3.peak.records[1].isWin == false, S.arena3.peak.score)
for n = 1, 4 do step("won 2:1", function() peakFight({ 1, 1, 0 }) end) end
check("a star each, two from the third win in a row", S.arena3.peak.score == 66, S.arena3.peak.score)
local pay = peak:GetAttackResult().rewardList[1]
check("fights pay the shop's coin", pay.a == 12 and pay.b == 60, pay.b)
step("result window", function() UIWindManage.ShowWind("WndBattleSettlement", { battleType = PEAK, winType = 10,
    result = peak:GetAttackResult(), bfid = rounds[1].bfId, tbRewardEntity = {}, titleType = BattleFormationModel.SettlementTitleType.None }) end)
UIWindManage.CloseWind("WndBattleSettlement")
check("each round has its result for the report", wins == "110", wins)
check("and the figures of every fighter", figures >= 10, figures)
S.arena3.peak.used = 10
match = nil
step("eleventh fight", function() HandlerPinnacleArena.SendMatch() end)
check("ten fights a day", match == nil, "")
S.arena3.peak.used = 5
step("wrong opponent", function() HandlerPinnacleArena.SendAttack(700010001) end)
check("only the offered opponent can be fought", S.arena3.peak.used == 5, S.arena3.peak.used)

local function skyFight(results)
    HandlerArena33.SendMatchSkyArena() frames(5)
    HandlerArena33.SendSkyArenaBattle(sky:Get_TargetRoleId()) frames(5)
    for i, r in ipairs(results or {}) do DataMgr.Get(BattleRecordData):SetClientReportRuslt(rounds[1].bfId, i, 10, r) end
    if results then HandlerBattle.SendBattleEndResult(1, SKY, rounds[1].bfId) frames(5) over(SKY) end
end
S.arena3.sky.score = 1000
step("3v3 won", function() skyFight({ 1, 0, 1 }) end)
local r = sky:GetResult()
check("3v3 points", r.isWin and S.arena3.sky.score >= 1025 and S.arena3.sky.score <= 1035 and #r.rewardList == 1, S.arena3.sky.score)
for team = 1, 3 do
    local info = sky:Get_TargetFormation(({ 102, 103, 104 })[team], sky:Get_TargetRoleId())
    check("3v3 opponent, team " .. team, info and count(info.heroMap) == 5 and info.power > 0, info and count(info.heroMap))
end
step("3v3 result window", function() UIWindManage.ShowWind("WndArena33Finish", { result = r }) end)
UIWindManage.CloseWind("WndArena33Finish")
step("3v3 lost", function() skyFight({ 0, 1, 0 }) end)
check("3v3 loss", sky:GetResult().isWin == false and S.arena3.sky.dayWins == 1, S.arena3.sky.score)
step("3v3 left over to skip", function() skyFight() api.finishSky() end)
check("a skipped fight has a result", sky:GetResult().isWin ~= nil and S.arena3.sky.fights == 3, sky:GetResult().isWin)
check("twenty free fights a day", sky:Get_FreeCount() == 17, sky:Get_FreeCount())

------------------------------------------------------------ gifts, pages, rankings
step("3v3 day gift", function() HandlerArena33.SendGetSkyArenaReward(120001) end)
check("three fights: gift taken", sky:Chk_DayChallengeReward(120001), "")
local gifts = #S.arena3.sky.dayGifts
step("again", function() HandlerArena33.SendGetSkyArenaReward(120001) HandlerArena33.SendGetSkyArenaReward(130002) HandlerArena33.SendGetSkyArenaReward(140001) end)
check("only once and only when earned", #S.arena3.sky.dayGifts == gifts and #S.arena3.sky.winGifts == 0, "")
step("star gift", function() HandlerPinnacleArena.SendGetReward(80006) end)
check("star gift taken", peak:RoleCrossArenaEntity():MapScoreGift():Find(80006), "")
for _, kind in ipairs({ RANK_TYPE.PinnacleArena, RANK_TYPE.PinnacleArenaCur, RANK_TYPE.SkyArena }) do
    step("ranking " .. kind, function() HandlerRank.SendGetRankInfo(kind, 100, 0) end)
    local info = DataMgr.Get(RankData):GetRankInfo(kind)
    local fine, before = info.mapRank:Size() == 100, nil
    for i = 1, 100 do
        local e = info.mapRank:Find(i)
        if not e or before and e:Score() > before then fine = false end
        before = e and e:Score()
    end
    check("ranking " .. kind .. ": 100 places, best first", fine, info.mapRank:Size())
    check("ranking " .. kind .. ": own place", info.selfRank:Rank() > 0, info.selfRank:Rank())
end
local places = {}
for i, score in ipairs({ 125, 110, 80, 46, 20, 0 }) do
    S.arena3.peak.score = score
    HandlerRank.SendGetRankInfo(RANK_TYPE.PinnacleArena, 100, 0) frames(2)
    local info = DataMgr.Get(RankData):GetRankInfo(RANK_TYPE.PinnacleArena)
    places[i] = info.selfRank:Rank()
    if places[i] <= 100 then check("on the list at " .. places[i], info.mapRank:Find(places[i]):RoleId() == own, "") end
end
local rising = places[1] == 1
for i = 2, #places do if places[i] < places[i - 1] then rising = false end end
check("more stars, better place", rising and places[6] == 4999, table.concat(places, " "))
S.arena3.peak.score = 66
for _, w in ipairs({ { "WndCrossRank", { rankType = RANK_TYPE.PinnacleArena, Menu = { RANK_TYPE.PinnacleArena, RANK_TYPE.PinnacleArenaCur } } },
    { "WndPinnacleArenaReward", { selfRankEntity = DataMgr.Get(RankData):GetRankInfo(RANK_TYPE.PinnacleArena).selfRank } },
    { "WndArena33DayRank" }, { "WndArena33DayReward" }, { "WndArena33Loading" } }) do
    step("window " .. w[1], function() UIWindManage.ShowWind(w[1], w[2]) end)
    UIWindManage.CloseWind(w[1])
end
step("records", function() HandlerPinnacleArena.SendRecord() HandlerArena33.SendSkyArenaRecord() end)
check("records", #sky:Get_RankList() == 3 and #peak:GetRecordList() == 5, #sky:Get_RankList() .. " " .. #peak:GetRecordList())
UIWindManage.CloseWind("WndBattleLog")
for index = 1, 3 do
    step("arena page " .. index, function()
        UIWindManage.ShowWind("ArenaMain", { type = index })
        local page = UIWindManage.GetWind("ArenaMain")
        if page.curTab ~= index then page:OnListMenuClick(index) end
        frames(20)
        check("arena page " .. index .. " is there", type(page.curItem) ~= "number", page.curTab)
    end)
    UIWindManage.HideWind("ArenaMain")
end

------------------------------------------------------------ a new day, a new season
local function mails() local n = 0 for _ in pairs(S.mail or {}) do n = n + 1 end return n end
local before = mails()
local P, K = S.arena3.peak, S.arena3.sky
P.day, K.day = "20200101", "20200101"
step("next day", function() HandlerPinnacleArena.SendGetInfo() HandlerArena33.SendSkyArenaInfo() end)
check("counters start again", P.used == 0 and K.used == 0 and #K.dayGifts == 0 and P.score == 66, P.used .. " " .. K.used)
local season, points = P.season, K.score
P.week, K.week = "20200106", "20200106"
step("next season", function() HandlerPinnacleArena.SendGetInfo() HandlerArena33.SendSkyArenaInfo() end)
check("the season counts up", P.season == season + 1 and peak:Season() == P.season, P.season)
check("stars fall to the game's own step", P.score == 31, P.score)
check("points fall halfway back", K.score == 1000 + math.floor((points - 1000) / 2), K.score)
check("rewards by mail", mails() > before, mails() - before)
step("last season's ranking", function() HandlerRank.SendGetRankInfo(RANK_TYPE.PinnacleArenaRecord, 10, 0, season) end)
check("last season is remembered", DataMgr.Get(RankData):GetRankInfo(RANK_TYPE.PinnacleArenaRecord).selfRank:Score() == 66, "")
check("the season runs until Sunday night", peak:EndTime() - os.time() <= 7 * 86400 and peak:EndTime() > os.time() - 1, peak:EndTime() - os.time())
report("arena3")
