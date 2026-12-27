-- The opponent's orders in a tactical Arena fight: the player's rules, a moment to react, no look at the player's orders,
-- another plan when one fails, and what is remembered afterwards.
dofile("crawl.lua")
dofile("world.lua")
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    local places = {}
    for i, baseId in ipairs({ 30014, 40002, 10018, 30015, 30018 }) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 248, lock = 0 }
        places[i] = (100 + i) .. "," .. i .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
end)
local shown = live()
open("WndMainUI")
local api, S = package.loaded["Offline/Server"].Api, package.loaded["Offline/Server"].Data()
local pace, brain, commander, prepare, rivals = api.pace, api.brain, api.commander, api.prepare, api.rivals
api.matched = function() return 1, 0.35 end
local data = DataMgr.Get(ArenaData)
local result
Event.AddListener("ProtoID_ArenaAttackResult", function(_, r) result = r end)

---------------------------------------------------------------- what it does, written down
local mode = "watch"
local given, peeked, inside = {}, 0, false
local give = brain.give
brain.give = function(unit, order)
    local good, why = give(unit, order)
    if inside then given[#given + 1] = { at = brain.clock, unit = unit, order = order, good = good, camp = unit:GetCamp() } end
    return good, why
end
-- the hook of the commander is the one that gives orders: every hook of a step is watched, the brain's own is not
for i, fn in ipairs(pace.onStep) do
    local name = debug.getinfo(fn, "S").source
    if name:find("Commander") then
        pace.onStep[i] = function(run)
            inside = true
            for unit, mind in pairs(brain.mind) do
                if mind.camp == brain.MINE and not getmetatable(mind) then
                    setmetatable(mind, { __index = function(_, key) if inside and key == "order" then peeked = peeked + 1 end end })
                end
            end
            fn(run)
            inside = false
        end
    end
end
-- mode "hold": nobody falls; "losing": the opponent's side bleeds, the player's does not
pace.onStep[#pace.onStep + 1] = function(run)
    if mode == "watch" then return end
    pace.eachUnit(run.zone, function(unit)
        if brain.mind[unit] then
            if unit:GetParam("maxHp") < 1e12 then unit:SetParam("maxHp", 1e13) end          -- no blow ends it early
            local most, camp = unit:GetParam("maxHp"), unit:GetCamp()
            unit:SetParam("hp", most * (mode == "losing" and camp ~= brain.MINE and math.max(0.9 - brain.clock * 0.02, 0.1) or 0.55))
        end
    end)
end
local function start()
    HandlerArena.SendGetArenaAttack() frames(5)
    local t = data:GetTargetList()[1]
    result, given, peeked = nil, {}, 0
    HandlerArena.SendArenaAttack(t:RoleId(), t:Rank(), data:GetSelfData():Rank())
    play(20, function() return prepare.on end)
    check("nothing is ordered while the places are chosen", #given == 0 and prepare.on, #given)
    prepare.finish()
    return -t:RoleId()
end
local function finish()
    mode = "watch"
    step("skip", function() shown.WndBattleFighting:OnPassClick({ sender = shown.WndBattleFighting.btnPass }) end, 0)
    play(120, function() return result ~= nil end)
    play(5, function() return shown.WndBattleSettlement ~= nil end)
    step("close the result", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
    play(3)
end

---------------------------------------------------------------- orders
mode = "hold"
local id = start()
local state
play(200, function() state = commander.state() or state return #given >= 4 end)
check("the opponent has a commander of its own", state and state.id == id and state.temper == rivals.nature(id).temper, state and state.id)
check("it gives orders", #given > 0, #given)
local own, possible, apart, last = true, 0, math.huge, nil
for _, one in ipairs(given) do
    own = own and one.camp ~= brain.MINE
    if one.good then possible = possible + 1 end
    if last then apart = math.min(apart, one.at - last) end
    last = one.at
end
check("only to its own heroes", own, "")
check("orders that can be carried out", possible > 0, possible)
check("one at a time, with time to think in between", apart >= state.temper.react * 1.7, apart .. " " .. state.temper.react)
check("the first after it could see something", given[1] and given[1].at >= state.temper.react * 0.8, given[1] and given[1].at)
check("the player's orders are never looked at", peeked == 0, peeked)
check("nothing failed", brain.faults == 0, brain.faults)
finish()

---------------------------------------------------------------- a plan that fails
mode = "losing"
id = start()
local first, changes = nil, 0
play(200, function() local now = commander.state() if now then first, changes, state = first or now.first, now.changes, now end return changes > 0 end)
check("losing without an answer changes the plan", changes > 0 and (state.failed[first] or 0) > 0, changes)
finish()

---------------------------------------------------------------- what stays
mode = "watch"
id = start()
local wins, seen = rivals.life(id).mw + rivals.life(id).ml, nil
local met = rivals.met
rivals.met = function(who, won, main, what) seen = { who = who, main = main, what = what } return met(who, won, main, what) end
play(200, function() return result ~= nil end)
check("a fight to its end is remembered", seen and seen.who == id and seen.what and seen.what.plan >= 1 and seen.what.plan <= 4
    and rivals.life(id).mw + rivals.life(id).ml == wins + 1, seen and seen.what)
check("with the faction the player's team had", seen and seen.main == 1, seen and seen.main)
play(5, function() return shown.WndBattleSettlement ~= nil end)
step("close", function() shown.WndBattleSettlement:OnCloseClick() end, 0) play(3)
rivals.met = met

---------------------------------------------------------------- the game's own fight
pace.set("on", false)
HandlerArena.SendGetArenaAttack() frames(5)
local t = data:GetTargetList()[1]
result, given = nil, {}
HandlerArena.SendArenaAttack(t:RoleId(), t:Rank(), data:GetSelfData():Rank())
play(8)
check("the game's own fight has none", commander.state() == nil and #given == 0, #given)
report("commander")
