-- one experiment per process: luajit cases.lua NAME [seeds]
local name, N = arg[1], tonumber(arg[2]) or 24
local L = dofile("lab.lua")
local G1, G2 = L.TEAM, { 50002, 50004, 50001, 50003, 50005 }
local TANK, HEAL, A, B, C = L.TANK, L.HEAL, L.A, L.B, L.C
local function mirror() return L.build(G1, L.plain(G1), 8900000) end
local function side1(order, watches) return L.build(order or G1, watches or L.plain(G1), 8800000) end
-- watches of G1 with the pair "special" (leech) on one hero instead of the plain attack/life pair
local function special(owner)
    local w = L.plain(G1)
    w[owner] = { { L.W.vamp, L.W.blood }, { L.W.crit, L.W.critdmg } }
    return w
end
local cases = {
    mirror = function() return side1(), mirror(), 1.0, A end,
    strong22 = function() return side1(), mirror(), 1.022, A end,
    weak22 = function() return side1(), mirror(), 0.978, A end,
    g1g2 = function() return side1(), L.build(G2, L.plain(G2), 8900000), 1.0, A end,
    g2g1 = function() return L.build(G2, L.plain(G2), 8800000), mirror(), 1.0, A end,
    tankback = function() return side1({ A, HEAL, TANK, B, C }), mirror(), 1.0, TANK end,
    healfront = function() return side1({ HEAL, TANK, A, B, C }), mirror(), 1.0, HEAL end,
    jamcarry = function() return side1(nil, special(A)), mirror(), 1.0, A end,
    jamtank = function() return side1(nil, special(TANK)), mirror(), 1.0, TANK end,
    carrybase = function() return side1(), mirror(), 1.0, A end,
    tankbase = function() return side1(), mirror(), 1.0, TANK end,
    mess = function() return L.build(L.MESS, L.plain(L.MESS), 8800000), mirror(), 1.0, A end,
    mess_weakbot = function() return L.build(L.MESS, L.plain(L.MESS), 8800000), mirror(), 0.978, A end,
    good_vs_mess22 = function() return side1(), L.build(L.MESS, L.plain(L.MESS), 8900000), 1.022, A end,
    g2minus20 = function() return side1(), L.build(G2, L.plain(G2), 8900000), 0.80, A end,
    g2minus35 = function() return side1(), L.build(G2, L.plain(G2), 8900000), 0.65, A end,
    immorttank = function()
        local w = L.plain(G1) w[TANK] = { { L.W.survive, L.W.immortal }, { L.W.crit, L.W.critdmg } }
        return side1(nil, w), mirror(), 1.0, TANK end,
    immortcarry = function()
        local w = L.plain(G1) w[A] = { { L.W.survive, L.W.immortal }, { L.W.crit, L.W.critdmg } }
        return side1(nil, w), mirror(), 1.0, A end,
    tankback60 = function() return side1({ A, HEAL, TANK, B, C }), mirror(), 1.0, TANK, 1 / 60 end,
}
-- one hero of G1 replaced: same role (control), the tank gone, the healer gone
local function swapped(at, baseId)
    local g = { TANK, HEAL, A, B, C } g[at] = baseId
    return function() return L.build(g, L.plain(g), 8800000), mirror(), 1.0, at == 3 and baseId or A end
end
cases.samerole = swapped(4, 30012)
cases.notank = swapped(1, 30012)
cases.noheal = swapped(2, 30017)
local one, two, share, watch, dt = cases[name]()
local r = L.series(one, two, share, N, watch, dt)
L.say("CASE", name, "wins", r.wins, "of", r.n, "quickwins", r.quick, "time", string.format("%.1f", r.t), "deaths", string.format("%.1f", r.deaths1), "vs", string.format("%.1f", r.deaths2),
    "hero", watch, "alive", string.format("%.1f", r.alive), "dealt", math.floor(r.dealt), "cured", math.floor(r.cured), "taken", math.floor(r.taken), "agree", r.agree)
