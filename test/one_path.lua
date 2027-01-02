-- Light and Dark in every mode: the player's awakened heroes fight with both, an opponent's hero with exactly one that is
-- its own, also when a round of a series is fought again out of the save. Read from the units the game is sent; that the
-- engine really runs both is awaken_paths.lua.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 330
end)
live()
open("WndMainUI")
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
-- the two skills of each hero at its last awakening
local pairOf, heroes = {}, {}
local rows, BASE = ConfigMgr.Get(ConfigData.BasePotential), ConfigMgr.Get(ConfigData.BaseHero)
for n = 1, rows:GetCount() do
    local row = rows:GetByIndex(n)
    if row and row.sort == 6 and row.wakeTimes == 3 and BASE:GetById(row.heroid) then
        local a, b = tostring(row.skills):match("^(%d+)%D+(%d+)$")
        if a then
            if not pairOf[row.heroid] and BASE:GetById(row.heroid).officialHero == 1 then heroes[#heroes + 1] = row.heroid end
            pairOf[row.heroid] = { [tonumber(a)] = true, [tonumber(b)] = true }
        end
    end
end
table.sort(heroes)
check("heroes with two paths", #heroes >= 30, #heroes)
api.gearReady()
for i = 1, 15 do
    S.heroes[100 + i] = { id = 100 + i, baseId = heroes[i * 2], star = BASE:GetById(heroes[i * 2]).maxStar, lv = 150, lock = 0 }
    api.awaken(S.heroes[100 + i], 3, i % 2 + 1)
end
local function team(kind, first)
    local places = {}
    for pos = 1, 5 do places[pos] = (first + pos) .. "," .. pos .. ";" end
    S.formations[kind] = { type = kind, heroListStr = table.concat(places) }
end
team(100, 100)
for i, kind in ipairs(PinnacleArenaModel.FormationList) do team(kind, 95 + i * 5) end
for i, kind in ipairs({ FORMATION_LOG_TYPE.SkyArenaOne, FORMATION_LOG_TYPE.SkyArenaTwo, FORMATION_LOG_TYPE.SkyArenaThree }) do team(kind, 95 + i * 5) end

local sent, answer = {}, {}
Event.AddListener("ProtoID_GoToBattle", function(code, r) if r.battleHeros then sent[#sent + 1] = api.copy(r) end end)
for _, name in ipairs({ "ProtoID_newMatchCrossArena", "ProtoID_MatchingSkyArena", "ProtoID_ChampionRoleInfo" }) do
    Event.AddListener(name, function(_, r) answer[name] = r end)
end
local function paths(u)
    local n, seen = 0, {}
    for _, id in ipairs(u.skillIds) do
        if (pairOf[u.id] or {})[id] and not seen[id] then seen[id], n = true, n + 1 end
    end
    return n
end
local function look(name, rounds, versus)
    check(name .. ": the fights are there", #sent == rounds, #sent)
    for i, r in ipairs(sent) do
        local mine, theirs, wrong = 0, 0, {}
        for _, u in ipairs(r.battleHeros) do
            if u.objType == 1 and u.side == 1 then
                mine = mine + 1
                if paths(u) ~= 2 then wrong[#wrong + 1] = u.id .. " has " .. paths(u) end
            elseif u.objType == 1 and versus and pairOf[u.id] then
                theirs = theirs + 1
                if paths(u) ~= 1 then wrong[#wrong + 1] = "opponent " .. u.id .. " has " .. paths(u) end
            end
        end
        check(name .. " " .. i .. ": both for the player" .. (versus and ", one for each opponent" or ""),
            mine == 5 and #wrong == 0 and (theirs > 0 or not versus), mine .. "/" .. theirs .. " " .. table.concat(wrong, ", "))
    end
    sent = {}
end

S.arena = nil
HandlerArena.SendGetArenaAttack() frames(5)
local data = DataMgr.Get(ArenaData)
local function attack()
    local run, t = api.series.state(), data:GetTargetList()[1]
    HandlerArena.SendArenaAttack(run and -run.id or t:RoleId(), run and run.rank or t:Rank(), data:GetSelfData():Rank()) frames(20)
end
local function over(won) HandlerBattle.SendBattleEndResult(won and 1 or 0, BattleType.ENArena, fightId(BattleType.ENArena)) frames(10) end
attack() look("arena", 1, true) over(false)
api.series.nextLength()
attack() look("series round one", 1, true) over(true)
attack() look("series round two", 1, true)
local Save = require "Offline/Save"
check("the save takes the round", Save.Write(S) == true, "")
S.arena = Save.Load().arena
Battlefield:Instance():DestroyBattleFileZone(fightId(BattleType.ENArena))
attack() look("series round two out of the save", 1, true) over(true)

HandlerPinnacleArena.SendMatch() frames(3)
api.H.ProtoID_newFightCrossArena({ targetId = answer.ProtoID_newMatchCrossArena.targetId }) frames(3) look("Pinnacle Arena", 3, true)
api.H.ProtoID_MatchingSkyArena() frames(3)
api.H.ProtoID_SkyArenaBattle({ targetId = answer.ProtoID_MatchingSkyArena.targetInfo.roleId }) frames(3) look("3v3 Arena", 3, true)
api.startCup() frames(3) look("Championship", 1, true)
api.H.ProtoID_CampaignSetDifficulty({ difficulty = 2 }) frames(3)
api.H.ProtoID_ChampionChallenge({ nodeId = answer.ProtoID_ChampionRoleInfo.roleCampaignNodeList[1].baseId, fightIndex = 1, formationType = 140 }) frames(3)
look("Polar March", 1, true)
for _, kind in ipairs({ "EBoss", "EMainTower", "EHeroBattle", "HeroMemory", "EExpedition", "EBranchEvent", "EWorldBoss" }) do
    api.startBattle(BattleType[kind], 10, 100) frames(1) look(kind, 1)
end
report("one_path")
