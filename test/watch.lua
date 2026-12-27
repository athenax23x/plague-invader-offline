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
---------------------------------------------------------------- what Super Vampirism and Super Bloodthirst also do
-- the leech of every wearer on both sides, step by step through a whole fight
local BuffMgr = require "Battle.Logic.Manager.BuffMgr"
local addBuff, came, step, lowSteps = BuffMgr.AddBuff, nil, 0, nil
BuffMgr.AddBuff = function(self, buff, ...)
    if came and buff then
        local key = self._camp .. ":" .. self._uid .. ":" .. buff:Bid()
        came[key] = (came[key] or 0) + 1
        if buff:Bid() == 488303 then
            lowSteps[self._camp] = lowSteps[self._camp] or {}
            lowSteps[self._camp][step] = true
        end
    end
    return addBuff(self, buff, ...)
end
local function through(skills, share)
    local list = {}
    for pos, baseId in ipairs(TEAM) do
        local id = 8800000 + pos
        list[pos] = { hero = { id = id, baseId = baseId, star = 9, lv = 150, lock = 0 }, pos = pos, gear = { rune = {}, toy = {},
            equip = { { id = id * 10, equipId = 501, quality = 8, place = 5, heroId = id, star = 0, count = 1, skills = pos == PLACE and skills or {} } } } }
    end
    wear(skills)
    math.randomseed(1)
    bench.reset()
    sent, came, step, lowSteps = nil, {}, 0, {}
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = { api.fighters(list) }, share = share })
    frames(20)
    local id = {}
    for _, u in ipairs(sent.battleHeros) do if u.objType == 1 and u.clientPos == PLACE then id[u.side] = u.objId end end
    local out = { { least = 1, most = 0, steps = 0, base = 0 }, { least = 1, most = 0, steps = 0, base = 0 } }
    bench.run(BattleType.ENArena, 1 / 30, 4500, function(zone)
        step = step + 1
        local um = zone._battleMgr and zone._battleMgr:GetUnitMgr()
        for side = 1, 2 do
            local unit = um and um:GetBattleUnits(side)[id[side]]
            if unit and not unit:IsDead() then
                local got, leech = out[side], tonumber(unit:GetParam("suckBloodValue")) or 0
                got.least = math.min(got.least, unit:GetParam("hp") / unit:GetParam("maxHp"))
                if got.steps == 0 then got.base = leech end
                got.steps = got.steps + 1
                got.most = math.max(got.most, leech)
                if leech > got.base + 0.005 then got.raised = (got.raised or 0) + 1 end
            end
        end
    end)
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
    for side = 1, 2 do
        for _, bid in ipairs({ 488302, 488303, 491302 }) do out[side][bid] = came[side .. ":" .. tostring(id[side]) .. ":" .. bid] or 0 end
        out[side].low = table.len(lowSteps[side] or {})
    end
    came = nil
    return out
end
-- the leech of a crit before and after Super Bloodthirst had its one chance
local Crit, crits = require "Battle.BuffSystem.BuffEntity_540", {}
local realize = Crit.OnRealizeEvent
function Crit:OnRealizeEvent(unit, damage, ...)
    local before = damage:GetParam("suckCritBloodValue")
    realize(self, unit, damage, ...)
    if came and self:Bid() == 491302 then
        local camp = self._unitTo:GetCamp()
        crits[camp] = crits[camp] or {}
        table.insert(crits[camp], damage:GetParam("suckCritBloodValue") / before)
    end
end
local plainFight = through({}, 1)
for side = 1, 2 do
    check("side " .. side .. " without the watch has none of it", plainFight[side][488302] + plainFight[side][488303] + plainFight[side][491302] == 0)
end
-- each side once in a fight it is losing slowly enough to be seen below 30% of its life
local raised = {}
for _, share in ipairs({ 0.9, 1.25 }) do
    crits = {}
    local on = through({ LEECH, CRITLEECH, CRIT }, share)
    for side = 1, 2 do
        local got = on[side]
        check("share " .. share .. ", side " .. side .. ": both effects are on the wearer once", got[488302] == 1 and got[491302] == 1, got[488302] .. got[491302])
        -- two hits in one step both set it off, because the engine takes the trigger away on its next update; the second only refreshes
        check("share " .. share .. ", side " .. side .. ": low life sets it off in one step of the fight, never again", got.low == (got[488303] > 0 and 1 or 0), got.low .. " steps, " .. got[488303] .. " times")
        check("share " .. share .. ", side " .. side .. ": and it never adds up", got.most - got.base < 0.1001, got.most - got.base)
        check("share " .. share .. ", side " .. side .. ": the first crit has twice the leech, only that one", crits[side] == nil or #crits[side] == 1 and near(crits[side][1], 2), crits[side] and #crits[side])
        check("share " .. share .. ", side " .. side .. ": nothing above 30% life", got.least < 0.3 or got[488303] == 0 and not got.raised, got.least)
        if got.raised then raised[side] = raised[side] or got end
    end
    print("note", share, on[1].least, on[1].most, on[1].raised, on[2].least, on[2].most, on[2].raised, crits[1] and #crits[1], crits[2] and #crits[2])
end
for side = 1, 2 do
    local got = raised[side]
    check("side " .. side .. " leeches 10% more once its life runs low", got and near(got.most - got.base, 0.1), got and got.most - got.base)
    check("side " .. side .. ": for five seconds of the fight", got and got.raised > 100 and got.raised <= 320, got and got.raised)
end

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
