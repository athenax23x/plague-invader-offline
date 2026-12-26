-- The player fights with everything that could be chosen: the awaken window lights Light and Dark, and a Behemoth uses all
-- three entrances and ultimates. An opponent's Behemoth keeps to one of each. Fought on the client's own battle engine.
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

---------------------------------------------------------------- the fight
local used = {}
local SkillsMgr = require "Battle.Logic.SkillsMgr"
local ready = SkillsMgr.SetReadySkill
local use = SkillsMgr.UseSkill
local behemoth = require("Battle.DefineEnum").EUnitType.Behemoth
SkillsMgr.UseSkill = function(self, skill, ...)
    if self._unitType == behemoth and used.last ~= skill then
        used[#used + 1], used.last = self._camp .. ":" .. skill._sid, skill
    end
    return use(self, skill, ...)
end
local sent
Event.AddListener("ProtoID_GoToBattle", function(_, result)
    sent = result
    for _, u in ipairs(result.battleHeros) do
        u.titanBehemothTime = u.titanBehemothTime and 0
        if u.side == 2 and u.attrInfo then u.attrInfo.atk = 1 end            -- the fight has to last
        if u.attrInfo and u.attrInfo.hp then u.attrInfo.hp, u.attrInfo.maxHp = u.attrInfo.hp * 200, u.attrInfo.maxHp * 200 end
    end
end)
local rivals = api.botTeams(1, 0)
rivals[1].skin = nil
S.behemoth = S.behemoth or { own = {}, teams = {} }
for _, id in ipairs({ 2001, 2002, 2003 }) do
    -- the second of each choice picked
    S.behemoth.own[id] = { star = 1000, count = 0, skill = { ["6"] = 1, ["8"] = 1 } }
    for kind in pairs(S.behemoth.teams) do S.behemoth.teams[kind] = id end
    S.behemoth.teams[tostring(FORMATION_LOG_TYPE.Attack)] = id
    math.randomseed(1)
    bench.reset()
    sent, used = nil, {}
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = rivals, share = 1 })
    frames(20)
    local theirs
    for _, u in ipairs(sent.battleHeros) do
        if u.objType == behemoth and u.side == 2 then
            theirs = {}
            for _, skill in ipairs(u.skillIds) do
                local row = api.cfg("BaseSkills", skill)
                theirs[row.skillTag] = (theirs[row.skillTag] or 0) + 1
            end
        end
    end
    PlayerPrefsModel.SetBattleAutoBehemoth(1)
    bench.run(BattleType.ENArena, 1 / 30, 5400, function(zone, frame)
        local um = zone._battleMgr and zone._battleMgr:GetUnitMgr()
        for _, unit in pairs(um and frame % 15 == 0 and um:GetBattleUnits(1) or {}) do
            if unit:GetUnitType() == behemoth then unit:UpdateCurMp(5000, false) end    -- energy to spare
        end
    end)
    local seen, order = {}, {}
    for _, key in ipairs(used) do
        local camp, skill = key:match("(%d+):(%d+)")
        local row = api.cfg("BaseSkills", tonumber(skill))
        if camp == "1" and (row.skillType == 2 or row.skillType == 4) then seen[row.id] = (seen[row.id] or 0) + 1 order[#order + 1] = row.id end
    end
    local lack = {}
    for i = 1, ConfigMgr.Get(ConfigData.BaseTitanMonsterSkills):GetCount() do
        local row = ConfigMgr.Get(ConfigData.BaseTitanMonsterSkills):GetByIndex(i)
        for _, skill in ipairs(row and row.monsterId == id and row.skillsType == 2 and api.split(row.skills) or {}) do
            if not seen[skill] then lack[#lack + 1] = skill end
        end
    end
    local text = table.concat(order, " ")
    check(id .. " uses all six skills", #lack == 0, "lacks " .. table.concat(lack, " ") .. "; used " .. text)
    local first
    for _, skill in ipairs(order) do first = first or api.cfg("BaseSkills", skill).skillType == 2 and skill end
    check(id .. " starts with the ultimate that was chosen", first and math.floor(first / 100) % 10 == 2, first)
    check(id .. ": the opponent's has one of each", theirs and theirs[2] == 1 and theirs[3] == 1, theirs and theirs[2])
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
end
report("all_choices")
