-- Championship: eight rounds for points and the knockout against bots from five steps below the player up to an equal, bets,
-- records, rankings, rewards by mail and the next championship on a new day. Argument "fights": whole fights on the screen.
dofile("crawl.lua")
dofile("world.lua")
arg = arg or {}
local real = arg[1] == "fights"
math.randomseed(tonumber(arg[2]) or 1)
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
local FIGHT, OWN = BattleType.EChampione, api.roleRecord().id
local field, cup = Battlefield:Instance(), DataMgr.Get(ChampionBattleData)
local function gapOf(id) return math.floor((id - 700000000) / 10000) end
local function page(n)
    local w = UIWindManage.GetWind("WndChampionBattleMain")
    if not w or not shown.WndChampionBattleMain then UIWindManage.ShowWind("WndChampionBattleMain") frames(20) w = UIWindManage.GetWind("WndChampionBattleMain") end
    if w.nCurType ~= n then w:OnListMenuClick(n) end
    frames(40)
    return w.curItem, w
end
local function logs(name)
    local seen = {}
    for _, line in ipairs(LOGS) do
        local text = tostring(line):sub(1, 250)
        if text:sub(1, 1) == "E" and not seen[text] then seen[text], bad = true, bad + 1 print("LOG " .. text) end
    end
    LOGS = {}
end

check("Championship is open", RoleSystemOpenModel.CheckSystemOpenByType(98, false, false), 98)
check("its shop is open", RoleSystemOpenModel.CheckSystemOpenByType(109, false, false), 109)
LOGS = {}

if real then
    open("WndMainUI")
    for n = 1, 3 do
        local before = S.champion.fights
        local battle = page(CHAMPION_TAB_TYPE.MyBattle)
        -- nobody has picked a team for the Championship yet, and the game says so
        if shown.WndShowReward then step("the coins of the day", function() shown.WndShowReward:OnCloseClick() end, 0) play(1) end
        if shown.WndCommonTip then step("no team yet", function() shown.WndCommonTip:OnCloseClick() end, 0) play(1) end
        step("fight " .. n .. ": tap", function() battle:OnPlayBackClick() end, 0)
        local skip = n == 2
        local took = play(400, function()
            local id = field:GetBattlefiledID(FIGHT)
            local zone = field:GetBFZone(id)
            if skip and zone and zone._bfZoneState == 5 and shown.WndBattleFighting then
                skip = false
                step("fight 2: skip", function() shown.WndBattleFighting:OnPassClick() end, 0)
            end
            return shown.WndBattleSettlement
        end)
        local result = shown.WndBattleSettlement
        check("fight " .. n .. ": result window", result, string.format("%.0f s", took))
        if result then
            local r = S.champion.records[1]
            check("fight " .. n .. ": counted once", S.champion.fights == before + 1, S.champion.fights)
            check("fight " .. n .. ": window tells the result", (result.type == 1) == r.win, tostring(result.type) .. " " .. tostring(r.win))
            step("statistics", function() result:OnBtnStatisticsClick() end, 20)
            check("fight " .. n .. ": statistics", shown.WndBattleStatistics, "")
            UIWindManage.HideWind("WndBattleStatistics")
            play(4)
            step("close", function() result:OnCloseClick() end, 0)
            play(5)
            check("fight " .. n .. ": closed", not shown.WndBattleSettlement and not shown.WndBattleFighting and field:GetBattlefiledID(FIGHT) < 0, "")
        end
    end
    check("nothing is waiting", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
    worldErrors(5)
    logs()
    return report("champion fights")
end

------------------------------------------------------------ one round without the fight itself
local fought
local start = api.startBattle
api.startBattle = function(kind, zone, team, opts) fought = { kind = kind, team = team, opts = opts } return true end
local function round(win)
    fought = nil
    api.startCup()
    if not fought then return end
    api.battles[FIGHT]({}, win)
    frames(5)
    return fought
end

open("WndMainUI")
local battle, main = page(CHAMPION_TAB_TYPE.MyBattle)
check("the button waits for the round", battle.Com_BattleStart:GetController("Ctrl_State").selectedIndex == 1 and battle.Ctrl_Type.selectedIndex == 1, battle.Com_BattleStart:GetChild("Btn_PlayBack").title)
check("both teams are shown", battle.m_AtkRankEntity:RoleId() == OWN and battle.m_DefRankEntity:RoleId() > 700000000, battle.m_DefRankEntity:RoleId())
step("team can be saved", function() battle:UpdateBattleFormation() end)
step("team window", function() main:OnFormationClick() end, 20)
check("team window is open", shown.WndBattleFormation, "")
UIWindManage.HideWind("WndBattleFormation")
step("opponent's card", function() UIWindManage.ShowWind("ChatPlayerInfo", { data = battle.m_DefRankEntity, type = OTHER_ROLE_INFO_TYPE.ChampionBattle, formationType = FORMATION_LOG_TYPE.ChampionBattle, bNotRank = true }) end, 20)
UIWindManage.HideWind("ChatPlayerInfo")

------------------------------------------------------------ bets
local coin = BagModel.GetHaveNum(68)
local guess = page(CHAMPION_TAB_TYPE.Guess)
check("coins for the bet", S.champion.coinTaken, coin .. " -> " .. BagModel.GetHaveNum(68))
local pair = ChampionBattleModel.Get_WagerPlayInfoList()
check("two others to bet on", #pair == 2 and pair[1]:RoleId() ~= pair[2]:RoleId() and pair[1]:RoleId() ~= OWN and pair[2]:RoleId() ~= OWN, #pair)
step("bet", function() guess:OnSurport2Click() end, 20)
step("place it", function() shown.WndGuessChampionView:OnBuyClick() end, 20)
check("bet is kept", S.champion.wager and S.champion.wager.coin > 0 and tonumber(cup:GetRoleChampion().wagerStr) == pair[2]:RoleId(), S.champion.wager and S.champion.wager.coin)
check("only one bet", guess:CheckCanGuess() == false, "")

------------------------------------------------------------ the whole championship, always winning
local gaps, foes = {}, {}
for n = 1, 8 do
    local info = cup:GetServerChampionInfo()
    if not (info.state == 1 and info.round == n and info.maxRound == 8) then check("round " .. n, false, info.state .. "/" .. info.round) end
    local foe = cup:GetRoleChampion().rdmPlayerObj:RoleId()
    gaps[n] = gapOf(foe)
    if foes[foe] then check("new opponent " .. n, false, foe) end
    foes[foe] = true
    local f = round(true)
    check("round " .. n .. " asks for one team", f.kind == FIGHT and f.team == FORMATION_LOG_TYPE.ChampionBattle and #f.opts.rivals == 1 and #f.opts.rivals[1] == 5, f.opts.share)
end
check("opponents get stronger", table.concat(gaps, "") == "55443322", table.concat(gaps, ""))
check("80 points for eight wins", S.champion.own == 80, S.champion.own)
local sum = S.champion.own
for _, v in ipairs(S.champion.points) do sum = sum + v end
check("every pair had one winner", sum == 48 * 8 * 10, sum)
check("the bet was settled", #cup:GetGuessRecordList() == 1, #S.champion.guesses)
local info = cup:GetServerChampionInfo()
check("knockout", info.state == 2 and info.round == 1 and info.maxRound == 3 and #cup:Get_Champion_Top_8() == 8, info.state)
battle = page(CHAMPION_TAB_TYPE.MyBattle)
check("the knockout waits for the tap", battle.Ctrl_Type.selectedIndex == 1 and battle.Com_BattleStart:GetController("Ctrl_State").selectedIndex == 1, "")
for n = 1, 3 do
    battle = page(CHAMPION_TAB_TYPE.MyBattle)
    battle:GetTargetPlayInfo()
    local foe = battle.m_TargetRankEntity:RoleId()
    page(CHAMPION_TAB_TYPE.TopEight)
    page(CHAMPION_TAB_TYPE.Guess)
    local expected = S.champion.rival
    round(true)
    check("knockout " .. n .. ": the opponent of the page", S.champion.records[1].foe == expected and foe > 700000000, foe)
end
check("the owner won it", S.champion.phase == 0 and S.champion.top1[1] == 0 and S.champion.lastRank == 1, S.champion.lastRank)
check("prize by mail", tostring(S.mail[1].title):find("Championship") and #S.mail[1].gift > 0, #S.mail[1].gift)
page(CHAMPION_TAB_TYPE.TopEight)
local best = cup:Get_Champion_Top_2()
step("fight of the final", function()
    UIWindManage.ShowWind("WndBattleInfoView", { round = 3, roleEntity1 = best[1], roleEntity2 = best[2], isGetBattleRecord = true, battleState = 3 })
end, 20)
check("its window", shown.WndBattleInfoView, "")
check("both teams of the final", cup:GetBattleRecord() and cup:GetBattleRecord().battleHeroFinalInfo and count(cup:GetBattleRecord().battleHeroFinalInfo[1]) == 5 and count(cup:GetBattleRecord().battleHeroFinalInfo[2]) == 5, "")
UIWindManage.HideWind("WndBattleInfoView")
local palace = page(CHAMPION_TAB_TYPE.Palace)
local first = RankModel:GetRankInfo(RANK_TYPE.ChampionBattle).mapRank:Find(1)
check("the palace shows the winner", first and first:RoleId() == OWN, first and first:RoleId())
step("like", function() palace:OnGreatClick(1) end, 20)
check("liked once", RankModel:GetRankInfo(RANK_TYPE.ChampionBattle).mapRank:Find(1):IsWorship(), "")
_, main = page(CHAMPION_TAB_TYPE.MyBattle)
check("over until tomorrow", main.curItem.Ctrl_Type.selectedIndex == 0 and not round(true), "")
step("records", function() main:OnRecordClick() end, 20)
check("eleven records, newest first", #cup:GetRecordList() == 11 and cup:GetRecordList()[1].type == 2, #cup:GetRecordList())
step("no recording", function() shown.WndBattleLog:OnbtnReportClick(cup:GetRecordList()[1].id) end, 20)
UIWindManage.HideWind("WndBattleLog")
for name, fn in pairs({ rewards = main.OnRewardClick, ranking = main.OnRankClick, guesses = main.OnGuessClick, shop = main.OnShopClick, rules = main.OnRuleClick }) do step(name, function() fn(main) end, 20) end
for _, name in ipairs({ "WndRankRewardView", "WndRankListMain", "WndMyGuessView", "WndRuleUI", "WndShopMain" }) do UIWindManage.HideWind(name) end
local list, own = api.boards[RANK_TYPE.ChampionBattleTop]()
check("ranking of 96", #list == 96 and own.rank == 1 and list[1].roleId == OWN, #list)
local seen = {}
for _, r in ipairs(list) do if r.roleId ~= OWN then seen[gapOf(r.roleId)] = true end end
check("all six levels are there", count(seen) == 6, count(seen))
UIWindManage.HideWind("WndChampionBattleMain")
frames(20)

------------------------------------------------------------ the next one, always losing
S.champion.day = "20000101"
page(CHAMPION_TAB_TYPE.MyBattle)
check("a new championship on a new day", S.champion.season == 2 and S.champion.phase == 1 and cup:GetServerChampionInfo().season == 2 and #S.champion.records == 0, S.champion.season)
for n = 1, 8 do round(false) end
check("out after the points", S.champion.phase == 0 and S.champion.lastRank > 8 and #S.champion.top1 == 1, S.champion.lastRank)
check("best place is kept", S.champion.best == 1, S.champion.best)
for _, n in pairs(CHAMPION_TAB_TYPE) do if n ~= CHAMPION_TAB_TYPE.Guess then page(n) end end
UIWindManage.HideWind("WndChampionBattleMain")
frames(20)
S.champion.day = "20000101"
page(CHAMPION_TAB_TYPE.Palace)
first = RankModel:GetRankInfo(RANK_TYPE.ChampionBattle).mapRank:Find(1)
check("the palace keeps the last winner", S.champion.season == 3 and first and first:RoleId() > 700000000, first and first:RoleId())
------------------------------------------------------------ a lost knockout fight
for n = 1, 8 do round(true) end
round(false)
check("out in the quarter final", S.champion.phase == 0 and S.champion.lastRank >= 5 and S.champion.lastRank <= 8, S.champion.lastRank)
check("a third championship leaves two in the save", count(S.champion.history) == 2, count(S.champion.history))
check("nothing is waiting", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
logs()
print(bad == 0 and "champion ok" or "champion FAILED")
return report("champion")
