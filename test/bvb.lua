-- BvB 6v6: beside the five places of its formation every team in the ordinary Arena brings a sixth hero. The
-- player's is the strongest saved hero not on the field, the opponent's is the sixth hero of its own roster; both
-- come in by the engine's reserve list (battleReinforceHeros), one on each side.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    local places = {}
    for i, baseId in ipairs({ 30014, 40002, 10018, 30015, 30018 }) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 248, lock = 0 }
        places[i] = (100 + i) .. "," .. i .. ";"
    end
    S.heroes[108] = { id = 108, baseId = 30014, star = 11, lv = 248, lock = 0 }     -- beside the formation, weaker
    S.heroes[107] = { id = 107, baseId = 10018, star = 13, lv = 248, lock = 0 }     -- beside the formation, the best
    S.formations[100].heroListStr = table.concat(places)
end)
live()
local api = package.loaded["Offline/Server"].Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local Hero = require("Battle/DefineEnum").EUnitType.Hero
local data = DataMgr.Get(ArenaData)

check("the sixth of the player is the best one outside the formation", api.bvb.reserveHero() == 107, api.bvb.reserveHero())
local used = api.save().formations[FORMATION_LOG_TYPE.Attack]
if not used or not tostring(used.heroListStr):find("%d") then used = api.save().formations[100] end
used.heroListStr = used.heroListStr .. "107,1;"
check("a hero on the field is not taken again", api.bvb.reserveHero() == 108, api.bvb.reserveHero())
used.heroListStr = string.gsub(used.heroListStr, "107,1;", "")

local teams = api.botTeams(1234, 0, 1, nil, true, true)
local plain = api.botTeams(1234, 0, 1, nil, true)
check("a bot team stays five on the field", #teams[1] == 5, #teams[1])
check("with its own sixth beside them", teams[1].reserve ~= nil and teams[1].reserve.pos <= 5, teams[1].reserve and teams[1].reserve.pos)
local same, onField = teams[1].reserve ~= nil, false
for i, m in ipairs(teams[1]) do
    same = same and m.hero.id == plain[1][i].hero.id and m.hero.baseId == plain[1][i].hero.baseId
    onField = onField or (m.hero.id == teams[1].reserve.hero.id)
end
check("the field five of a bot did not change", same, "")
check("the sixth is not one of them", not onField, teams[1].reserve.hero.id)
check("a team asked without a sixth has none", plain[1].reserve == nil, plain[1].reserve)

local battle
Event.AddListener("ProtoID_GoToBattle", function(_, result) battle = result end)
Battlefield:Instance():DestroyBattleFileZone(fightId(BattleType.ENArena))
HandlerArena.SendGetArenaAttack() frames(3)
local t = data:GetTargetList()[1]
HandlerArena.SendArenaAttack(t:RoleId(), t:Rank(), data:GetSelfData():Rank())
frames(40)

-- a series round that is still to be created (an empty locked table, Arena's fightSeries) must build its reserves;
-- a round that was already built keeps the sixth it was made with, without rolling again
local again, fresh = { locked = { { list = {}, reserve = { side = 1 }, skills = {} } } }, { locked = {} }
again.rivals, fresh.rivals = { { reserve = { hero = { id = 30019 } } } }, { { reserve = { hero = { id = 30019 } } } }
api.bvb.sixth(again)
api.bvb.sixth(fresh)
check("a built round keeps its sixth as it was", again.reserveHero == nil and again.rivalReserve == nil, tostring(again.reserveHero))
check("a fresh series round builds both sixths", fresh.reserveHero == 107 and fresh.rivalReserve ~= nil and
    fresh.rivalReserve[1].hero.id == 30019, tostring(fresh.reserveHero))

local mine, theirs, counts = 0, 0, {}
for _, u in ipairs(battle and battle.battleHeros or {}) do
    if u.objType == Hero then
        if u.side == 1 then mine = mine + 1 elseif u.side == 2 then theirs = theirs + 1 end
    end
end
check("five of the player stand on the field", mine == 5, mine)
check("five of the opponent stand on the field", theirs == 5, theirs)
for _, u in ipairs(battle and battle.battleReinforceHeros or {}) do counts[u.side] = (counts[u.side] or 0) + 1 end
check("one reserve for each side", counts[1] == 1 and counts[2] == 1 and #(battle and battle.battleReinforceHeros or {}) == 2,
    #(battle and battle.battleReinforceHeros or {}))
local sixth
for _, u in ipairs(battle and battle.battleReinforceHeros or {}) do
    if u.side == 1 then sixth = u end
    check("the opponent's sixth is a hero of its own", u.side ~= 2 or u.objType == Hero, u.objType)
end
check("the player's sixth is the hero chosen", sixth and sixth.id == 10018 and sixth.m_soleId == 107,
    sixth and (tostring(sixth.id) .. "/" .. tostring(sixth.m_soleId)))

-- Build 21.3: the reserve the player pins, and the pick button's order
local Save = api.save()
local best = api.bvb.candidates()[1]
check("the recommendation leads the candidates", best ~= nil and best.id == api.bvb.reserveHero(), best and best.id)
local onFieldId = tonumber(string.match(tostring(used.heroListStr or ""), "(%d+),"))
check("a hero already on the field cannot be pinned", onFieldId and not api.bvb.setReserve(onFieldId) and Save.bvbReserve == nil, onFieldId)
local second = api.bvb.candidates()[2]
check("a pinned hero off the field is the reserve", second and api.bvb.setReserve(second.id) and api.bvb.reserveHero() == second.id and Save.bvbReserve == second.id, second and second.id)
check("the pick moves on and not back to the same", second and api.bvb.nextReserve() ~= second.id, second and api.bvb.nextReserve())
check("automatic takes the strongest again", api.bvb.setReserve(nil) and api.bvb.reserveHero() == best.id and Save.bvbReserve == nil)

report("bvb")
