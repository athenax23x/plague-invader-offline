-- The faction tile of a fight: what it shows, for every line-up that has a faction bonus, is what the formation screen
-- shows. Four Reconstructors had an empty tile, because their bonus is a skill and not a number.
dofile("lib.lua")
login(function(S) S.roleLevel = 248 end)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
require "UI/Battle/ComFetter"
local DefineEnum = require "Battle.DefineEnum"
local ATTACKER, DEFENDER = DefineEnum.ECamp.EAttacker, DefineEnum.ECamp.EDefender
local ofCamp = {}
local heroes = ConfigMgr.Get(ConfigData.BaseHero)
for i = 1, heroes:GetCount() do
    local row = heroes:GetByIndex(i)
    ofCamp[row.camp] = ofCamp[row.camp] or row.id
end
local function team(camps)
    local out = {}
    for i, camp in ipairs(camps) do
        out[i] = { Type = function() return DefineEnum.EUnitType.Hero end, CfgID = function() return ofCamp[camp] end }
    end
    return { Formation = function() return out end }
end
local function tile()
    local t = { icon = nil, levels = {} }
    local child = {}
    function t:GetChild(name)
        child[name] = child[name] or {}
        return child[name]
    end
    function t:GetController() return { SetSelectedIndex = function(_, i) t.kind = i end } end
    t.child = child
    return t
end
local data = DataMgr.Get(BattleData)
local function show(mine, theirs)
    local com = { _battleType = BattleType.ENArena, _battleIndex = 1, campCountMap = {}, tActiveFettersData = {},
        tActiveFettersValueList = {}, btnJb1 = tile(), btnJb2 = tile() }
    data.GetAttackerTeamEnetity = function() return team(mine) end
    data.GetDefenderTeamEnetity = function() return team(theirs) end
    ComFetter.InitFettersView(com, ATTACKER, 1)
    ComFetter.InitFettersView(com, DEFENDER, 1)
    return com
end
local function look(t) return tostring((t.child.btnCamp.icon or ""):match("[^_/]+$")) .. " " .. tostring(t.kind)
    .. " " .. tostring((t.child.btnLevel1 or {}).title) .. " " .. tostring((t.child.btnLevel2 or {}).title) end
for _, case in ipairs({
    { "four Reconstructors", { 5, 5, 5, 5, 1 }, "05 1 4 nil" },
    { "five Reconstructors", { 5, 5, 5, 5, 5 }, "05 1 5 nil" },
    { "one Reconstructor", { 5, 1, 2, 3 }, "05 1 1 nil" },
    { "a line-up of one faction", { 1, 1, 1, 1, 1 }, "01 1 5 nil" },
    { "a mixed line-up", { 5, 5, 5, 1, 1 }, "51 2 3 2" },
    { "no bonus", { 1, 2, 3 }, "00nothing 0 nil nil" },
}) do
    local com = show(case[2], { 1, 2, 3 })
    check(case[1], look(com.btnJb1) == case[3], look(com.btnJb1))
    com = show({ 1, 2, 3 }, case[2])
    check(case[1] .. ", as the opponent", look(com.btnJb2) == case[3], look(com.btnJb2))
end
report("fetter badge")
