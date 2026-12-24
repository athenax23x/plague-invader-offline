-- The random effects of a watch that add to a stat (attack, life, crit, leech, healing) have to work in a fight,
-- for the player and for the opponents. Checked on the units of the client's own battle engine.
dofile("crawl.lua")
local TEAM = { 30014, 30018, 10012, 30016, 30015 }      -- camp 1, one of every role
local ATTACK, LIFE, CRIT, CRITDMG, LEECH, CRITLEECH, HEALING = 4003, 4533, 4053, 4093, 4883, 4913, 4923  -- the best of each
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 1, 90
    S.heroes, S.nextHeroId = {}, 130
    for i, baseId in ipairs(TEAM) do S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 9, lv = 150, lock = 0 } end
end)
live()
local bench = dofile("bench.lua")
bench.install()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
api.gearReady()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end

local places = {}
for pos = 1, 5 do places[pos] = (100 + pos) .. "," .. pos .. ";" end
S.formations[100].heroListStr = table.concat(places)
S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = table.concat(places) }
local SHOOTER, PLACE = 103, 3

local sent
Event.AddListener("ProtoID_GoToBattle", function(_, result) sent = result end)
local NAMES = { "atk", "maxHp", "hp", "critCorrect", "critHarmtCorrect", "suckBloodValue", "suckCritBloodValue",
    "cureAddition", "toShieldCorrect" }

-- One fight in the arena. Returns the values of the unit of this side and place shortly after the start, the healing it
-- had done when the fight was over, and how the fight ended.
local function fight(rivals, share, side, place, wholeFight)
    math.randomseed(1)
    bench.reset()
    sent = nil
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = rivals, share = share })
    frames(20)
    api.skipResult(BattleType.ENArena)
    local id
    for _, u in ipairs(sent.battleHeros) do
        if u.side == side and u.clientPos == place then id = u.objId end
    end
    local values
    local won = bench.run(BattleType.ENArena, 1 / 30, wholeFight and 4500 or 91, function(zone, frame)
        local um = not values and zone._battleMgr and zone._battleMgr:GetUnitMgr()
        local unit = um and um:GetBattleUnits(side)[id]
        if unit then
            values = {}
            for _, name in ipairs(NAMES) do values[name] = tonumber(unit:GetParam(name)) or 0 end
        end
    end)
    local record = (DataMgr.Get(BattleRecordData):GetClientReport(sent.bfId, 1) or {})[id]
    local cured = record and math.abs(tonumber(record:GetCure()) or 0) or 0
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
    return values or {}, cured, won
end

---------------------------------------------------------------- the player's watch
local function wear(skills)
    S.gear.equip = { [2000001] = { id = 2000001, equipId = 501, quality = 8, place = 5, setId = 0, setStar = 0, star = 0,
        starExp = 0, heroId = SHOOTER, count = 1, skills = skills } }
end
local rivals = api.botTeams(1, 0)
rivals[1].skin, rivals[1].titan = nil, nil        -- tough.lua covers their vehicle and Behemoth
local function mine(skills)
    wear(skills)
    return (fight(rivals, 1, 1, PLACE))
end
local function near(a, b) return a and b and math.abs(a - b) < 0.005 end

local plain = mine({})
check("the shooter is in the fight", (plain.atk or 0) > 0, plain.atk)
local got = mine({ ATTACK, LIFE })
check("an attack watch adds 8% attack", near((got.atk or 0) / plain.atk, 1.08), (got.atk or 0) / plain.atk)
check("a life watch adds 28% life", near((got.maxHp or 0) / plain.maxHp, 1.28), (got.maxHp or 0) / plain.maxHp)
-- both shooters have been hurt about alike by now, so the life left differs by what the watch added
check("the added life is there from the start", got.hp - plain.hp > 0.95 * (got.maxHp - plain.maxHp),
    (got.hp - plain.hp) .. " more life left of " .. (got.maxHp - plain.maxHp) .. " added")
got = mine({ CRIT, CRITDMG })
check("a crit watch adds 10% crit", near((got.critCorrect or 0) - plain.critCorrect, 0.1), got.critCorrect)
check("a crit damage watch adds 40%", near((got.critHarmtCorrect or 0) - plain.critHarmtCorrect, 0.4), got.critHarmtCorrect)
got = mine({ LEECH, CRITLEECH })
check("a leech watch gives 14% leech", near((got.suckBloodValue or 0) - plain.suckBloodValue, 0.14), got.suckBloodValue)
check("a crit leech watch gives 35% on crits", near((got.suckCritBloodValue or 0) - plain.suckCritBloodValue, 0.35), got.suckCritBloodValue)
got = mine({ HEALING })
check("a healing watch adds 20% healing", near((got.cureAddition or 0) - plain.cureAddition, 0.2), got.cureAddition)
check("and 20% shields", near((got.toShieldCorrect or 0) - plain.toShieldCorrect, 0.2), got.toShieldCorrect)

-- every effect counts beside the others: the engine would keep only one of several of its own bonuses
got = mine({ LIFE, LEECH })
check("life and leech on one watch: the life", near((got.maxHp or 0) / plain.maxHp, 1.28), (got.maxHp or 0) / plain.maxHp)
check("life and leech on one watch: the leech", near((got.suckBloodValue or 0) - plain.suckBloodValue, 0.14), got.suckBloodValue)

-- the leech really gives life back; the shooter heals nobody by itself
local function healed(skills)
    wear(skills)
    local _, cured, won = fight(rivals, 0.7, 1, PLACE, true)
    return cured, won
end
local without, ended = healed({})
check("the fight is played to its end", ended ~= nil, ended)
check("no healing without a leech watch", without == 0, without)
local with = healed({ LEECH, CRITLEECH })
check("a leech watch gives life back in the fight", with > 0, with)

---------------------------------------------------------------- the opponent's watch
-- the same opponent with and without a life watch on its first hero
local function against(skills)
    local list = {}
    for pos, baseId in ipairs(TEAM) do
        local id = 8800000 + pos
        local gear = { rune = {}, equip = { { id = id * 10, equipId = 501, quality = 8, place = 5, heroId = id, star = 0, count = 1,
            skills = pos == 1 and skills or {} } }, toy = {} }
        list[pos] = { hero = { id = id, baseId = baseId, star = 9, lv = 150, lock = 0 }, pos = pos, gear = gear }
    end
    wear({})
    return (fight({ api.fighters(list) }, 1, 2, 1))
end
local bare, armed = against({}), against({ LIFE })
check("an opponent's watch works as well", (bare.maxHp or 0) > 0 and near((armed.maxHp or 0) / bare.maxHp, 1.28),
    (armed.maxHp or 0) / math.max(bare.maxHp or 1, 1))
---------------------------------------------------------------- the skip button
-- how strong the opponents sent to the fight are beside the player, and who the skip button gives it to
local function compare(skills, share)
    wear(skills)
    bench.reset()
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = rivals, share = share })
    frames(3)
    local hp, atk = { 0, 0 }, { 0, 0 }
    for _, u in ipairs(sent.battleHeros) do
        if u.objType ~= require("Battle.DefineEnum").EUnitType.Behemoth then    -- the mod does not count it either
            hp[u.side] = hp[u.side] + (u.attrInfo.hp or 0)
            atk[u.side] = atk[u.side] + (u.attrInfo.atk or 0)
        end
    end
    return math.sqrt(hp[2] * atk[2] / (hp[1] * atk[1])), api.skipResult(BattleType.ENArena)
end
-- a share at which the opponents are stronger than the player's team without the watch and weaker than with it
local share = 1 / math.sqrt(compare({}, 1) * compare({ LIFE, ATTACK }, 1))
local theirs, won = compare({}, share)
check("without a watch the stronger opponent wins a skipped fight", theirs > 1 and won == false, theirs)
theirs, won = compare({ LIFE, ATTACK }, share)
check("the watch's life and attack count for the skip button", theirs < 1 and won == true, theirs)

report("watch")
