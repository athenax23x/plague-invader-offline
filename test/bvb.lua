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

---------------------------------------------------------------- Build 21.4: names, the strategic pick, persistence, speed and the rival's sixth
local KNOWN = "Martial Maiden"
check("a hero's name is the game's own name of its baseId, not of its instance id",
    api.bvb.name(107) == KNOWN and api.cfg("BaseHero", 10018).name == KNOWN and api.cfg("BaseHero", 107) == nil, api.bvb.name(107))
check("an id that is no hero falls back to the id itself", api.bvb.name(999999) == "999999", api.bvb.name(999999))
Save.heroes[109] = { id = 109, baseId = 10018, star = 5, lv = 100, lock = 0 }
check("two copies of one hero carry the same name and stay two heroes", api.bvb.name(109) == KNOWN and api.bvb.name(107) == KNOWN and
    api.bvb.setReserve(109) and api.bvb.picked() == 109 and api.bvb.setReserve(nil), api.bvb.name(109))
Save.heroes[109] = nil

local snapA, snapB = api.bvb.snapshot(), api.bvb.snapshot()
check("the same roster and formation always recommend the same hero, with a reason",
    snapA.rec ~= nil and snapA.rec == snapB.rec and snapA.why ~= nil and snapA.why == snapB.why and api.bvb.why(snapA.rec) == snapA.why,
    tostring(snapA.rec) .. "/" .. tostring(snapA.why))
check("the snapshot is the candidate list and the recommendation", #snapA.list == #api.bvb.candidates() and snapA.rec == api.bvb.recommended() and snapA.picked == nil, #snapA.list)

-- a formation with no healer: the healer off the field is worth more than a stronger fighter
local before = used.heroListStr
Save.heroes[110] = { id = 110, baseId = 10017, star = 13, lv = 248, lock = 0 }
used.heroListStr = string.gsub(before, "105,%d+;", "110,5;")
local healSnap = api.bvb.snapshot()
check("a healer the formation lacks is recommended", healSnap.rec == 105 and healSnap.why == "penyembuh yang belum ada", tostring(healSnap.rec) .. "/" .. tostring(healSnap.why))
used.heroListStr = before
Save.heroes[110] = nil

-- persistence: pin, save and reload; the hero moves into the formation, is removed, or the id is no good
local SaveMod = require("Offline/Save")
check("the pinned hero is written to the save", api.bvb.setReserve(108) and SaveMod.Write(Save) == true and Save.bvbReserve == 108, Save.bvbReserve)
local reloaded = SaveMod.Load()
check("and comes back after a reload", reloaded and reloaded.bvbReserve == 108, reloaded and reloaded.bvbReserve)
for _, suffix in ipairs({ "", ".tmp", ".bak", ".bad" }) do os.remove(SaveMod.path .. suffix) end    -- leaves no save for the next run
used.heroListStr = before .. "108,1;"
check("a pinned hero moved into the formation is no longer the reserve", api.bvb.picked() == nil and api.bvb.reserveHero() == snapA.rec and Save.bvbReserve == 108,
    tostring(api.bvb.picked()))
used.heroListStr = before
Save.heroes[108] = nil
check("a pinned hero removed from the roster is no longer the reserve", api.bvb.picked() == nil and not api.bvb.setReserve(108), tostring(api.bvb.picked()))
Save.heroes[108] = { id = 108, baseId = 30014, star = 11, lv = 248, lock = 0 }
Save.bvbReserve = 424242
check("an invalid saved id is ignored and not pinned", api.bvb.picked() == nil and api.bvb.reserveHero() == snapA.rec and not api.bvb.setReserve(424242), tostring(api.bvb.picked()))
Save.bvbReserve = nil
check("a save from before the reserve existed stays automatic", api.bvb.picked() == nil and api.bvb.reserveHero() == snapA.rec, tostring(api.bvb.picked()))
local allIds = {}
for id in pairs(Save.heroes) do allIds[#allIds + 1] = id end
local full = {}
for i, id in ipairs(allIds) do full[i] = id .. "," .. ((i - 1) % 5 + 1) .. ";" end
used.heroListStr = table.concat(full)
local none = api.bvb.snapshot()
check("an empty candidate list recommends nobody and does not fail", #none.list == 0 and none.rec == nil and api.bvb.reserveHero() == nil and api.bvb.setReserve(107) == false, none.rec)
used.heroListStr = before

-- speed: one snapshot for the whole list, not a scan and a sort for every row
local added = {}
for i = 1, 300 do
    local id = 2000 + i
    Save.heroes[id] = { id = id, baseId = 10018, star = 5 + (i % 8), lv = 100 + (i % 100), lock = 0 }
    added[#added + 1] = id
end
local t0 = os.clock()
local big = api.bvb.snapshot()
local ms = (os.clock() - t0) * 1000
check("one snapshot of a 300-hero roster stays quick", ms < 500 and #big.list > 300 and big.rec ~= nil and big.why ~= nil, string.format("%.0f ms", ms))
check("the big snapshot agrees with the candidates and the recommendation", #big.list == #api.bvb.candidates() and big.rec == api.bvb.recommended(), #big.list)
for _, id in ipairs(added) do Save.heroes[id] = nil end

-- Build 21.4: the rival's sixth hero is a strategic pick: legal, deterministic, by temper and by what the player did
local rival1, rival2 = api.botTeams(1234, 0, 1, nil, true, true)[1], api.botTeams(1234, 0, 1, nil, true, true)[1]
check("the same rival gets the same sixth every time", rival1.reserve and rival2.reserve and rival1.reserve.hero.baseId == rival2.reserve.hero.baseId and
    rival1.reserve.hero.id == rival2.reserve.hero.id, rival1.reserve and rival1.reserve.hero.baseId)
local inFive, pluses = false, 0
for _, m in ipairs(rival1) do
    inFive = inFive or m.hero.id == rival1.reserve.hero.id
    if api.cfg("BaseHero", m.hero.baseId).quality1 >= 5 then pluses = pluses + 1 end
end
local rq = api.cfg("BaseHero", rival1.reserve.hero.baseId).quality1
check("the rival's sixth is not one of its five and is an SSS hero", not inFive and rq >= 4, rq)
check("with at most two SSS+ in the whole team", pluses + (rq >= 5 and 1 or 0) <= 2, pluses)

local function mk(id, prof) return { id = id, profession = prof, quality1 = 4, atk = 100, hp = 5000, def = 0 } end
local other, healer, tank = mk(1, 2), mk(2, 4), mk(3, 1)
local same = { tank = true, healer = true, others = 2 }
check("a role the five lack is worth more", api.reserveScore(healer, { tank = true, healer = false, others = 2 }) > api.reserveScore(other, { tank = true, healer = false, others = 2 }) and
    api.reserveScore(tank, { tank = false, healer = true, others = 2 }) > api.reserveScore(other, { tank = false, healer = true, others = 2 }), "")
check("a guarding rival takes a tank over a fighter, a pushing rival the reverse",
    api.reserveScore(tank, { tank = true, healer = true, others = 2, guard = true }) > api.reserveScore(other, { tank = true, healer = true, others = 2, guard = true }) and
    api.reserveScore(other, { tank = true, healer = true, others = 2, push = true }) > api.reserveScore(tank, { tank = true, healer = true, others = 2, push = true }), "")
check("the same candidate and team always give the same score", api.reserveScore(tank, same) == api.reserveScore(tank, same), "")

local fresh = {}
for id = 9501, 9900 do
    if api.rivals.nature(id).temper.plan == 1 then fresh[#fresh + 1] = id; if #fresh == 2 then break end end
end
local function lifeRow(id, f)
    local F = { "w", "l", "streak", "form", "grow", "best", "extra", "foe", "fw", "fl", "p1", "p2", "p3", "p4", "mw", "ml", "met", "again", "dive" }
    local n = {}
    for i, k in ipairs(F) do n[i] = tostring(f[k] or 0) end
    Save.rivals = Save.rivals or { list = {}, news = {}, tops = {} }
    Save.rivals.list = Save.rivals.list or {}
    Save.rivals.list["r" .. id] = table.concat(n, ",") .. "|"
end
lifeRow(fresh[1], { mw = 4 })
lifeRow(fresh[2], { ml = 4 })
local function reserveRole(id)
    local t = api.botTeams(id, 0, 1, nil, true, true)[1]
    local c = t.reserve and api.cfg("BaseHero", t.reserve.hero.baseId)
    return c and c.profession, t
end
local wonRole = reserveRole(fresh[1])
local lostRole = reserveRole(fresh[2])
check("a rival that has been winning keeps an attacking sixth", wonRole ~= nil and wonRole ~= 1 and wonRole ~= 4, wonRole)
check("a rival that has been losing takes a tank or a healer", lostRole == 1 or lostRole == 4, lostRole)

report("bvb")
