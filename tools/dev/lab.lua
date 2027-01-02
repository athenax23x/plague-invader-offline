-- Whole tactical Arena fights at a chosen strength, without a picture: does a change make either side better?
-- Run by lab.sh inside a copy of test/. arg: first opponent, last opponent, share (1 = as strong as the player), and
-- "n" to switch the opponent's commander off. Prints: Z, opponent, life left of the player's team and of the other one
-- (0 to 1), orders the opponent gave.
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248 end)
live()
local bench = dofile("bench.lua")
bench.install()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
api.gearReady()
local sent, caught
Event.AddListener("ProtoID_GoToBattle", function(_, result) sent = result end)
local fighters = api.fighters
api.fighters = function(list) caught = list return fighters(list) end
local from, to, share = tonumber(arg[1]), tonumber(arg[2]), tonumber(arg[3])
api.commander.on = arg[4] ~= "n"
for bot = from, to do
    -- the player gets a computer team of its own as heroes and gear, so both sides are built alike
    api.botTeams(5000 + bot, 0)
    local places, gearId = {}, 1000
    S.gear.rune, S.gear.equip, S.gear.toy, S.heroes = {}, {}, {}, {}
    for i, m in ipairs(caught) do
        local id = 100 + i
        S.heroes[id] = { id = id, baseId = m.hero.baseId, star = m.hero.star, lv = m.hero.lv, lock = 0 }
        places[i] = id .. "," .. m.pos .. ";"
        for _, kind in ipairs({ "rune", "equip", "toy" }) do
            for _, piece in ipairs(m.gear[kind]) do
                gearId = gearId + 1
                local own = api.copy(piece)
                own.heroId, own.id, own.reforge = id, gearId, nil
                S.gear[kind][gearId] = own
            end
        end
        api.maxPotentials(S.heroes[id])
    end
    local list = table.concat(places)
    S.formations[100].heroListStr = list
    S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = list }
    local teams = api.botTeams(bot, 0)
    teams[1].skin, teams[1].titan = nil, nil          -- heroes only
    api.ladder.opponent = function() return bot end
    sent = nil
    math.randomseed(bot)
    bench.reset()
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = teams, share = share })
    frames(20)
    local left, state = {}, nil
    bench.run(BattleType.ENArena, 1 / 30, 3000, function(zone, frame)
        state = api.commander.state() or state
        local units = frame % 15 == 0 and zone._battleMgr and zone._battleMgr:GetUnitMgr()
        if not units then return end
        for side = 1, 2 do
            local life, count = 0, 0
            for _, u in ipairs(sent.battleHeros) do
                if u.side == side and u.objType == 1 then
                    count = count + 1
                    local unit = units:GetBattleUnits(side)[u.objId]
                    if unit and not unit:IsDead() then life = life + unit:GetParam("hp") / math.max(unit:GetParam("maxHp"), 1) end
                end
            end
            left[side] = life / count
        end
    end)
    print("Z", bot, string.format("%.3f %.3f %d", left[1] or 0, left[2] or 0, state and state.orders or 0))
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
end
