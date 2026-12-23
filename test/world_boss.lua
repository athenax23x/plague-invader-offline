-- World Crusade: the boss on the map, its three visits a day, fights, targets, ranking, mail and the perk.
dofile("crawl.lua")
local now, real = nil, os.time
os.time = function(t) if t then return real(t) end return now or real() end
local realDate = os.date
os.date = function(f, t) return realDate(f, t or os.time()) end
local function clock(day, hour) now = real({ year = 2026, month = 5, day = day, hour = hour, min = 30, sec = 0 }) end
clock(4, 9)
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
TimeModel.WorldTime = function() return os.time() end
local data = DataMgr.Get(WorldBossData)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function hear(name, fn)
    local got
    local function listen(code, result) if code == 1 then got = result end end
    Event.AddListener(name, listen) fn() frames(3) Event.RemoveListener(name, listen)
    return got
end
local function list() return hear("ProtoID_WorldBossList", HandlerWorldBoss.SendGetWorldBossList) end
local function info() return hear("ProtoID_WorldBossInfo", function() HandlerWorldBoss.SendGetWorldBossInfo(S.worldBoss.id) end) end
-- a fight as the game reports it
local function fight(harm, left)
    HandlerWorldBoss.SendFightWorldBoss(S.worldBoss.id) frames(3)
    return hear("ProtoID_FightWorldBossResult", function()
        HandlerServer.SendClientCall(netEventIDs.ProtoID_BattleEnd, "isWin", left == 0 and 1 or 0, "fightType", BattleType.EWorldBoss,
            "damageStr", tostring(harm), "wb_endHp", tostring(left))
    end)
end

local all = list()
local tip = data:GetWorldBossTipsInfo()
check("a boss is there", tip and tip.id == S.worldBoss.id, tip)
check("the next one is known", #all.bossTipsList == 3 and data:GetNextOpenTime() == tip.endUtc + 1, data:GetNextOpenTime())
local seen, chapters = {}, ConfigMgr.Get(ConfigData.BaseChapter)
for _, hour in ipairs({ 1, 13, 19 }) do
    clock(4, hour) list()
    local cfg = ConfigMgr.Get(ConfigData.BaseHero):GetById(data:GetBossConfig().heroId)
    seen[data:GetBossConfig().heroId] = cfg and data:GetWorldBossTipsInfo() ~= nil
    check(hour .. ":30: a place on the map", (chapters:GetById(data:GetWorldBossTipsInfo().position) or {}).isWorldBoss == 1)
end
local kinds = 0 for _ in pairs(seen) do kinds = kinds + 1 end
check("three visits, three bosses", kinds == 3, kinds)
clock(4, 13)
local id = S.worldBoss.id
list()
check("a clock set back brings no new boss", S.worldBoss.id == id, S.worldBoss.id)
clock(4, 19) list()

open("WndWorldBossFight")
open("WndWorldBossReward", { TabSelected = 1 })
UIWindManage.HideWind("WndWorldBossReward")

local i = info()
check("it is whole, with three fights left", i.hp == i.maxHp and i.hp > 1000 and i.leftPlayCount == 3, i.leftPlayCount)
local max, places = i.maxHp, S.worldBoss.place
local r = fight(math.floor(max * 0.1), max - math.floor(max * 0.1))
check("damage is counted", r and r.harm == math.floor(max * 0.1) and r.newRecord == 1 and #r.killReward == 0, r and r.harm)
i = info()
check("the boss stays hurt", i.hp == max - math.floor(max * 0.1) and i.leftPlayCount == 2, i.hp)
check("best and today", i.roleMaxHarm == math.floor(max * 0.1) and i.roleTodayHarm == i.roleMaxHarm, i.roleTodayHarm)

-- targets
local targets = hear("ProtoID_WorldBossTargetList", HandlerWorldBoss.SendGetWorldBossTargetList)
check("the first target is reached", targets.targetList[1].state == 0 and targets.targetList[2].state == 1, targets.targetList[1].state)
check("the button shows it", data:GetRewardRedValue() == 1)
local coins = S.items[329] or 0
step("collect", function() HandlerWorldBoss.SendWorldBossReceiveReward(1) frames(3) end)
check("it pays factory coins", (S.items[329] or 0) == coins + 2, S.items[329])
step("collect again", function() HandlerWorldBoss.SendWorldBossReceiveReward(1) HandlerWorldBoss.SendWorldBossReceiveReward(2)
    HandlerWorldBoss.SendWorldBossReceiveReward(99) frames(3) end)
check("only once", (S.items[329] or 0) == coins + 2 and data:GetRewardRedValue() == 0, S.items[329])

-- kill
local kills = S.items[330] or 0
local moved
WindEvent.AddListener(HandlerWorldBoss.WND_EVENT_REFRESH_BOSSREBORN_CALL, function(result) moved = result end)
r = fight(math.floor(max * 0.7), 0)
check("a boss without life is beaten", r and #r.killReward == 3 and (S.items[330] or 0) == kills + 5, S.items[330])
check("it comes back somewhere else", moved and moved.id == S.worldBoss.id and S.worldBoss.place ~= places, S.worldBoss.place)
check("whole again", S.worldBoss.hp == S.worldBoss.max)
local new = hear("ProtoID_WorldBossReborn", function() HandlerWorldBoss.SendFightWorldBossReborn(S.worldBoss.id) end)
check("the map gets its new place", new and new.newPosition == S.worldBoss.place)
check("the achievement counts it", api.save().worldBoss.kills == 1)
fight(10, S.worldBoss.hp - 10)
check("three fights and no more", info().leftPlayCount == 0 and fight(10, 1) == nil, info().leftPlayCount)

-- ranking
local ranks = hear("ProtoID_GetRankInfo", function() HandlerRank.SendGetRankInfo(RANK_TYPE.WorldBossDamage, 20, 0, 0) end)
check("the player is ranked among others", ranks and #ranks.ranks == 20 and ranks.self.rank > 0 and ranks.self.score == S.worldBoss.day.harm,
    ranks and ranks.self.rank)
local sorted = true
for n = 2, 20 do sorted = sorted and ranks.ranks[n - 1].score >= ranks.ranks[n].score end
check("best first", sorted)
open("WndPanelRank", { rankType = RANK_TYPE.WorldBossDamage, showType = 3 })

-- perk
step("perk", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_GetActivityPrivilegeGift, "id", 11) frames(3) end)
check("the perk adds a fight", info().leftPlayCount == 1 and info().roleBuff.buffId == "810031", info().leftPlayCount)
local units
Event.AddListener("ProtoID_GoToBattle", function(_, result) units = result end)
fight(5, S.worldBoss.hp - 5)
local bosses = 0
for _, u in ipairs(units.battleHeros) do if u.side == 2 then bosses = bosses + 1 end end
check("one boss with the life it has left", bosses == 1 and units.battleReinforceHeros ~= nil, bosses)

-- a new day: ranking and what was left by mail
local mails = #S.mail
clock(5, 3) list()
check("two mails: ranking and rewards left behind", #S.mail == mails + 2, #S.mail - mails)
check("the ranking pays", #S.mail[2].gift > 0 and not S.mail[2].content:find("{0}"), S.mail[2].content)
check("the day starts at nothing", info().roleTodayHarm == 0 and info().leftPlayCount == 4, info().leftPlayCount)

-- a fight that ends after the boss left
HandlerWorldBoss.SendFightWorldBoss(S.worldBoss.id) frames(3)
clock(5, 12)
local late = hear("ProtoID_FightWorldBossResult", function()
    HandlerServer.SendClientCall(netEventIDs.ProtoID_BattleEnd, "isWin", 0, "fightType", BattleType.EWorldBoss, "damageStr", "777", "wb_endHp", "5")
end)
check("its damage still counts, the new boss is not hurt", late and late.harm == 777 and S.worldBoss.hp == S.worldBoss.max, S.worldBoss.hp)
for _, bad in ipairs({ "nan", "inf", "-5", "x" }) do
    HandlerWorldBoss.SendFightWorldBoss(S.worldBoss.id) frames(3)
    HandlerServer.SendClientCall(netEventIDs.ProtoID_BattleEnd, "isWin", 0, "fightType", BattleType.EWorldBoss, "damageStr", bad) frames(3)
end
check("nonsense does no harm", S.worldBoss.hp == S.worldBoss.max and S.worldBoss.day.harm == 777, S.worldBoss.day.harm)
report("world_boss")
