-- Fight laboratory: a synthetic player, the Arena's computer teams, and the client's own battle engine (bench.lua).
io.stdout:setvbuf("line")
dofile("crawl.lua")
local TANK, HEAL, A, B, C = 30014, 30018, 10012, 30016, 30015           -- a whole team of one faction
local MESS = { 10007, 20007, 50001, 10012, 10010 }                      -- no tank, no healer, mixed
local HEROES = { TANK, HEAL, A, B, C, 10007, 20007, 50001, 10010 }
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 1, 90
    S.heroes, S.nextHeroId = {}, 130
    for i, baseId in ipairs(HEROES) do S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 9, lv = 150, lock = 0 } end
end)
live()
local bench = dofile("bench.lua")
bench.install()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
api.gearReady()
local L = { api = api, S = S, TEAM = { TANK, HEAL, A, B, C }, MESS = MESS, TANK = TANK, HEAL = HEAL, A = A, B = B, C = C }

function L.say(...) io.write("R ", table.concat({ ... }, " "), "\n") end
local function idOf(baseId) for id, h in pairs(S.heroes) do if h.baseId == baseId then return id end end end

-- positions 1..5 as given
function L.field(baseIds)
    local places = {}
    for pos, baseId in ipairs(baseIds) do places[pos] = idOf(baseId) .. "," .. pos .. ";" end
    S.formations[100] = S.formations[100] or {}
    S.formations[100].heroListStr = table.concat(places)
    S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = table.concat(places) }
end

-- the watches of one hero: a list of skill pairs, nothing = no watch
function L.watches(owners)
    S.gear.equip = {}
    local n = 0
    for baseId, pieces in pairs(owners) do
        for slot, skills in ipairs(pieces) do
            n = n + 1
            S.gear.equip[2000000 + n] = { id = 2000000 + n, equipId = 501, quality = 8, place = 4 + slot, setId = 0,
                setStar = 0, star = 0, starExp = 0, heroId = idOf(baseId), count = 1, skills = skills }
        end
    end
end

local fighters, bfId
Event.AddListener("ProtoID_GoToBattle", function(_, r) fighters, bfId = r.battleHeros, r.bfId end)
local Unit = require("Battle/DefineEnum").EUnitType

local function power(side)
    local hp, atk = 0, 0
    for _, u in ipairs(fighters) do
        if u.side == side and u.isFighting ~= false then hp, atk = hp + (u.attrInfo.hp or 0), atk + (u.attrInfo.atk or 0) end
    end
    return hp, atk
end

-- One fight. rivals as api.botTeams gives them, share = their strength relative to the player's.
function L.fight(rivals, share, seed, dt)
    math.randomseed(seed or 1)
    bench.reset()
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = rivals, share = share })
    frames(20)
    local quick = api.skipResult(BattleType.ENArena)
    local out = { quick = quick, units = {}, order = {} }
    for _, u in ipairs(fighters) do
        if u.objId and u.isFighting ~= false then
            out.units[u.objId] = { side = u.side, kind = u.objType, hp = u.attrInfo.maxHp, atk = u.attrInfo.atk }
            for _, baseId in ipairs(HEROES) do if u.objType == Unit.Hero and tostring(u.cfgId or u.id) == tostring(baseId) then out.units[u.objId].base = baseId end end
            out.order[#out.order + 1] = u.objId
        end
    end
    out.hp1, out.atk1 = power(1)
    out.hp2, out.atk2 = power(2)
    math.randomseed(seed or 1)
    local died = {}
    local won, seconds = bench.run(BattleType.ENArena, dt or 1 / 30, 9000, function(zone, frame, elapsed)
        local um = zone._battleMgr and zone._battleMgr:GetUnitMgr()
        if not um then return end
        for camp = 1, 2 do
            for uid, unit in pairs(um:GetBattleUnits(camp) or {}) do
                if out.units[uid] and not died[uid] and unit:IsDead() then died[uid] = elapsed end
            end
        end
    end)
    out.won, out.seconds = won, seconds
    local seen = DataMgr.Get(BattleRecordData):GetClientReport(bfId, 1) or {}
    for objId, u in pairs(out.units) do
        local r = seen[objId]
        local function value(name) return r and math.abs(tonumber(r[name](r)) or 0) or 0 end
        u.dealt, u.taken, u.cured, u.died = value("GetDamage"), value("GetTakeDamage"), value("GetCure"), died[objId]
    end
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
    return out
end

-- A whole set by profession, the same way Bots.lua dresses its teams
local sets
local function armour(profession)
    if not sets then
        sets = {}
        local t = ConfigMgr.Get(ConfigData.BaseEquipmentSet)
        for i = 1, t:GetCount() do
            local r = t:GetByIndex(i)
            if r and r.setType == 18 then
                sets[r.setId] = sets[r.setId] or { profession = r.profession }
                table.insert(sets[r.setId], r)
            end
        end
    end
    local fit = {}
    for id, set in pairs(sets) do if set.profession == profession then fit[#fit + 1] = id end end
    table.sort(fit)
    return sets[fit[1]] or {}
end

-- Watch effects by name, the best quality (BaseEquipSkillRandom group 4)
L.W = { atk = 4003, morale = 4013, crit = 4053, critdmg = 4093, life = 4533, vamp = 4883, blood = 4913, immortal = 4803,
    survive = 4563, healcut = 4153, armorpen = 4163, vitality = 4543, affinity = 4923, tenacity = 4953, spike = 4573 }
local function W(a, b) return { L.W[a], L.W[b] } end

-- A team of the given heroes, positions in order; watches[baseId] = { {skill,skill}, {skill,skill} }
function L.build(baseIds, watches, ids)
    local list = {}
    for pos, baseId in ipairs(baseIds) do
        local id = (ids or 8800000) + pos
        local row = ConfigMgr.Get(ConfigData.BaseHero):GetById(baseId)
        local gear = { rune = {}, equip = {}, toy = {} }
        for i, piece in ipairs(armour(row.profession)) do
            gear.rune[i] = { equipId = piece.equipPool, quality = piece.setType, setId = piece.id, setStar = 0, starExp = 0 }
        end
        for i, skills in ipairs(watches and watches[baseId] or {}) do
            gear.equip[i] = { equipId = 501, quality = 8, place = 4 + i, skills = skills }
        end
        local at = 0
        for _, kind in ipairs({ "rune", "equip", "toy" }) do
            for _, g in ipairs(gear[kind]) do at = at + 1 g.id, g.heroId, g.star, g.count = id * 10 + at, id, 0, 1 end
        end
        list[pos] = { hero = { id = id, baseId = baseId, star = 9, lv = 150, lock = 0 }, pos = pos, gear = gear }
    end
    return api.fighters(list)
end

-- the same plain watches for every hero of a team
function L.plain(baseIds, pairA, pairB)
    local w = {}
    for _, id in ipairs(baseIds) do w[id] = { W(pairA or "atk", pairB or "life"), W("crit", "critdmg") } end
    return w
end

-- One fight of two built teams: the client's engine only, without vehicle, Behemoth or line-up factors.
-- share = strength of team 2 relative to team 1 (life and attack of the whole team, as the mod measures it)
function L.duel(one, two, share, seed, dt)
    math.randomseed(seed or 1)
    bench.reset()
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { team = one, rivals = { two }, share = share or 1 })
    frames(20)
    local quick = api.skipResult(BattleType.ENArena)
    local out = { quick = quick, units = {}, order = {} }
    for _, u in ipairs(fighters) do
        if u.objId and u.isFighting ~= false then
            out.units[u.objId] = { side = u.side, kind = u.objType, hp = u.attrInfo.maxHp, atk = u.attrInfo.atk, pos = u.clientPos }
            out.order[#out.order + 1] = u.objId
        end
    end
    local n = { 0, 0 }
    for _, id in ipairs(out.order) do
        local u = out.units[id]
        n[u.side] = n[u.side] + 1
        local team = u.side == 1 and one or two
        u.base = team[n[u.side]] and team[n[u.side]].hero.baseId
    end
    out.hp1, out.atk1 = power(1)
    out.hp2, out.atk2 = power(2)
    math.randomseed(seed or 1)
    local died = {}
    local won, seconds = bench.run(BattleType.ENArena, dt or 1 / 30, 9000, function(zone, frame, elapsed)
        local um = zone._battleMgr and zone._battleMgr:GetUnitMgr()
        if not um then return end
        for camp = 1, 2 do
            for uid, unit in pairs(um:GetBattleUnits(camp) or {}) do
                if out.units[uid] and not died[uid] and unit:IsDead() then died[uid] = elapsed end
            end
        end
    end)
    out.won, out.seconds = won, seconds
    local seen = DataMgr.Get(BattleRecordData):GetClientReport(bfId, 1) or {}
    for objId, u in pairs(out.units) do
        local r = seen[objId]
        local function value(name) return r and math.abs(tonumber(r[name](r)) or 0) or 0 end
        u.dealt, u.taken, u.cured, u.died = value("GetDamage"), value("GetTakeDamage"), value("GetCure"), died[objId]
    end
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
    return out
end

-- the first frames of a duel: fn(unitMgr) is called on the last one
function L.peek(one, two, frameCount, fn)
    math.randomseed(1)
    bench.reset()
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { team = one, rivals = { two }, share = 1 })
    frames(20)
    api.skipResult(BattleType.ENArena)
    bench.run(BattleType.ENArena, 1 / 30, frameCount, function(zone, frame)
        local um = zone._battleMgr and zone._battleMgr:GetUnitMgr()
        if um and frame == frameCount - 2 then fn(um) end
    end)
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
end

-- the units of the last battle request
function L.units() return fighters end

-- wins of team 1 over seeds 1..n, and the average of one hero of team 1 (by baseId)
function L.series(one, two, share, n, baseId, dt)
    local r = { wins = 0, n = n, t = 0, alive = 0, dealt = 0, cured = 0, taken = 0, quick = 0, deaths1 = 0, deaths2 = 0 }
    for seed = 1, n do
        local o = L.duel(one, two, share, seed, dt)
        io.write("F ", seed, " ", tostring(o.won), " ", tostring(o.quick), " ", string.format("%.1f", o.seconds), "\n")
        if o.won == o.quick then r.agree = (r.agree or 0) + 1 end
        if o.won then r.wins = r.wins + 1 end
        if o.quick then r.quick = r.quick + 1 end
        r.t = r.t + o.seconds / n
        for _, u in pairs(o.units) do
            if u.died then if u.side == 1 then r.deaths1 = r.deaths1 + 1 / n else r.deaths2 = r.deaths2 + 1 / n end end
            if u.side == 1 and u.base == baseId then
                r.alive = r.alive + (u.died or o.seconds) / n
                r.dealt, r.cured, r.taken = r.dealt + u.dealt / n, r.cured + u.cured / n, r.taken + u.taken / n
            end
        end
    end
    return r
end

return L
