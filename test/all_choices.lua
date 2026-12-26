-- The player fights with everything that could be chosen: the awaken window lights Light and Dark, and a Behemoth's
-- entrance and ultimate do what all three choices do. Its passives count. An opponent's Behemoth keeps to one of each.
-- Fought on the client's own battle engine.
dofile("crawl.lua")
local TEAM = { 30014, 30018, 10017, 40001, 30017 }
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 300
    local places = {}
    for pos, baseId in ipairs(TEAM) do
        S.heroes[100 + pos] = { id = 100 + pos, baseId = baseId, star = 13, lv = 240, lock = 0 }
        places[pos] = (100 + pos) .. "," .. pos .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
    S.formations[FORMATION_LOG_TYPE.Attack] = { type = FORMATION_LOG_TYPE.Attack, heroListStr = table.concat(places) }
end)
live()
local bench = dofile("bench.lua")
bench.install()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end

---------------------------------------------------------------- the windows
local window = require(uiTable.WndAwakenSkillSelect.script)
local function lit(times, path)
    api.awaken(S.heroes[105], times, path)
    api.H.ProtoID_GetPotentialInfo({ heroId = 105 })
    frames(2)
    local got, at = {}, nil
    local data = DataMgr.Get(PotentialSystemData)
    local add = fgui.add_timer
    fgui.add_timer = function(_, _, fn) fn() end
    local item = function(i) return { InitSkill = function() end, SetAni = function() got[i] = true end } end
    local view = setmetatable({ curSkillId = data:GetRolePotentialInfo(105, 6).skillsId,
        skillCfgList = data:GetSkillIdList(data:GetPotentialCfg(105, 6).id), lanMap = data:LanPicMap(),
        Ctrl_SwitchPos = {}, Ctrl_SkillType = {}, SetEffect = function() end }, { __index = window })
    for i = 1, 5 do view["skill_" .. i] = item(i) end
    local chosen = view.curSkillId
    local good, why = pcall(view.RefreshLine, view)
    fgui.add_timer = add
    if not good then print("ERROR in RefreshLine " .. tostring(why)) end
    for i = 1, 5 do at = (at or "") .. (got[i] and i or "-") end
    return at .. (view.curSkillId == chosen and "" or " choice lost"), view.Ctrl_SwitchPos.selectedIndex
end
check("the first awakening lights one skill", lit(1, 1) == "1----", lit(1, 1))
for path = 1, 2 do
    local got, switch = lit(2, path)
    check("the second lights Light and Dark, path " .. path .. " chosen", got == "123--", got)
    got = lit(3, path)
    check("the third lights all five, path " .. path .. " chosen", got == "12345", got)
    check("the switch button stays under the other path " .. path, switch == 3 - path, switch)
end

---------------------------------------------------------------- what the Behemoth brings into a fight
local behemoth = require("Battle.DefineEnum").EUnitType.Behemoth
local sent
Event.AddListener("ProtoID_GoToBattle", function(_, result) sent = result end)
S.behemoth = S.behemoth or { own = {}, teams = {} }
local kinds = {}
for kind in pairs(S.behemoth.teams) do kinds[kind] = true end
kinds[tostring(FORMATION_LOG_TYPE.Attack)] = true
local rivals = api.botTeams(1, 0)
rivals[1].skin = nil
-- a fight with this Behemoth, or without one; answers its fighter, the opponent's one, the heroes and the rest of what was sent
local function fight(id, star)
    -- the second of each choice picked
    if star then S.behemoth.own[id] = { star = star, count = 0, skill = { ["6"] = 1, ["8"] = 1 } } end
    for kind in pairs(kinds) do S.behemoth.teams[kind] = star and id or 0 end
    math.randomseed(1)
    bench.reset()
    sent = nil
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = rivals, share = 1 })
    frames(20)
    local own, other, heroes, theirs = nil, nil, {}, {}
    for _, u in ipairs(sent.battleHeros) do
        if u.objType == behemoth and u.side == 1 then own = u elseif u.objType == behemoth then other = u
        elseif u.attrInfo and u.attrInfo.maxHp then
            local list = u.side == 1 and heroes or theirs
            list[#list + 1] = { profession = u.profession, hp = u.attrInfo.maxHp, less = u.attrInfo.pDamageReduce or 0 }
        end
    end
    return own, other, heroes, theirs
end
local function over()
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
end
local function has(list, id) for _, one in ipairs(list) do if one == id then return true end end return false end
local AURA = { [2001] = 2001150, [2002] = 2002155, [2003] = 2003150 }
local TANK = 1
local _, _, plain, plainRivals = fight(2001)
over()
for id, aura in pairs(AURA) do
    for _, star in ipairs({ 99, 100, 1000 }) do
        local own, _, heroes, theirs = fight(id, star)
        local name = id .. " with " .. star .. " stars"
        check(name .. " brings its aura", has(own.skillIds, aura), table.concat(own.skillIds, " "))
        check(name .. " waits as long as its text says", (own.titanBehemothTime == 0) == (star >= 100), own.titanBehemothTime)
        local bonus = star >= 1000 and 2500 or 0
        check(name .. " deals more and takes less", own.attrInfo.pDamageAdd == bonus and own.attrInfo.pDamageReduce == bonus,
            tostring(own.attrInfo.pDamageAdd) .. " " .. tostring(own.attrInfo.pDamageReduce))
        if id == 2002 then                                                  -- counted into the Armed heroes
            local wrong, armed = {}, 0
            for i, hero in ipairs(heroes) do
                local mine = hero.profession == TANK
                if mine then armed = armed + 1 end
                if math.abs(hero.hp / plain[i].hp - (mine and 1.2 or 1)) > 0.001 or hero.less - plain[i].less ~= (mine and 2000 or 0) then
                    wrong[#wrong + 1] = i .. ": " .. hero.hp / plain[i].hp .. " " .. hero.less
                end
            end
            check(name .. ": 20 % life and protection for the Armed heroes only", armed > 0 and #wrong == 0, table.concat(wrong, ", "))
        else check(name .. ": the engine runs the aura for the team", has(sent.formationBuffList, aura), table.concat(sent.formationBuffList, " ")) end
        local same = #theirs == #plainRivals
        for i, hero in ipairs(theirs) do same = same and hero.hp == plainRivals[i].hp and hero.less == plainRivals[i].less end
        check(name .. ": the opponents stay as they are", same)
        over()
    end
end

---------------------------------------------------------------- and what it does there, in a fight as it is, with a grown team
for id = 101, 105 do
    for _ = 1, 200 do
        local step = api.steppers.hero(id)
        if not step then break end
        step.go()
        frames(1)
    end
end
local choices = { [2001] = {}, [2002] = {}, [2003] = {} }
for i = 1, ConfigMgr.Get(ConfigData.BaseTitanMonsterSkills):GetCount() do
    local row = ConfigMgr.Get(ConfigData.BaseTitanMonsterSkills):GetByIndex(i)
    for _, skill in ipairs(row and row.skillsType == 2 and api.split(row.skills) or {}) do table.insert(choices[row.monsterId], skill) end
end
local landed = {}
local logic = require "Battle.Logic.BattleSkillsLogic"
local hit = logic.SkillLogic
logic.SkillLogic = function(self, from, to, buffs, ...)
    if from and from.GetUnitType and from:GetUnitType() == behemoth and from:GetCamp() == 1 then
        for _, buff in pairs(buffs or {}) do if buff._sid then landed[buff._sid] = true end end
    end
    return hit(self, from, to, buffs, ...)
end
for _, id in ipairs({ 2001, 2002, 2003 }) do
    local _, other = fight(id, 1000)
    local theirs = {}
    for _, skill in ipairs(other.skillIds) do
        local row = api.cfg("BaseSkills", skill)
        theirs[row.skillTag] = (theirs[row.skillTag] or 0) + 1
    end
    check(id .. ": the opponent's has one of each", theirs[2] == 1 and theirs[3] == 1, theirs[2])
    landed = {}
    PlayerPrefsModel.SetBattleAutoBehemoth(1)
    local lack
    local _, seconds = bench.run(BattleType.ENArena, 1 / 30, 2700, function()
        lack = {}
        for _, skill in ipairs(choices[id]) do if not landed[skill] then lack[#lack + 1] = skill end end
        if #lack == 0 then Event.Broadcast(GameMain.EVENT_BATTLE_OVER, nil, nil, 1) end           -- seen enough
    end)
    check(id .. ": all six choices land in " .. math.floor(seconds or 0) .. " s", #choices[id] == 6 and #lack == 0, "lacks " .. table.concat(lack, " "))
    over()
end
report("all_choices")
