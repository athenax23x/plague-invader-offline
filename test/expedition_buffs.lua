-- Every buff an expedition can offer must do something the battle engine knows: an unknown skill freezes the fight.
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    S.heroes, S.nextHeroId = {}, 100
    local list = {}
    -- every camp and every profession is in the team
    for pos, want in ipairs({ { 1, 1 }, { 3, 2 }, { 2, 3 }, { 1, 4 }, { 2, 5 } }) do
        local heroes, baseId = ConfigMgr.Get(ConfigData.BaseHero), nil
        for i = 1, heroes:GetCount() do
            local h = heroes:GetByIndex(i)
            if h and h.id > 10005 and h.id < 100000 and h.id % 10000 > 5 and h.camp == want[1] and h.profession == want[2] then baseId = h.id break end
        end
        assert(baseId, "no hero of camp " .. want[1] .. " and profession " .. want[2])
        S.heroes[100 + pos] = { id = 100 + pos, baseId = baseId, star = 13, lv = 200, lock = 0 }
        list[pos] = (100 + pos) .. "," .. pos .. ";"
    end
    S.nextHeroId = 110
    S.formations[100].heroListStr = table.concat(list)
end)
local bad = 0
local function expect(what, good, value)
    if not good then bad = bad + 1 print("FAIL " .. what .. " (" .. tostring(value) .. ")") end
end
local save = package.loaded["Offline/Server"].Data()
local kind = BattleType.EExpedition
local function units(buffs, wins)
    save.expedition = { pass = {}, best = {}, fights = 1, run = { level = 1, wave = wins or 0, rank = 0, exp = 0, buffs = buffs,
        at = {}, choices = {}, life = {}, mp = {}, revives = 3, rewards = {} } }
    for i = 1, #buffs do save.expedition.run.at[i] = 0 end
    HandlerExpedition.SendRoleExpeditionInfo(true)
    frames(3)
    HandlerExpedition.SendExpeditionBattleBegin(1, 1, (wins or 0) + 1)
    frames(5)
    local id = fightId(kind)
    local team = DataMgr.Get(BattleData):GetAttackerTeamEnetity(id, 1):Formation(1)
    local sum = {}
    for _, unit in pairs(team) do
        local info = unit:AttrInfo()
        for k, v in pairs(info) do if type(v) == "number" then sum[k] = (sum[k] or 0) + v end end
    end
    local skills = {}
    for _, s in pairs(DataMgr.Get(BattleData):GetFormationBuffs(id, 1)) do skills[#skills + 1] = s end
    return sum, skills
end
local plain = units({})
local seen, count = {}, 0
local t = ConfigMgr.Get(ConfigData.BaseExpeditionBuff)
for i = 1, t:GetCount() do
    local row = t:GetByIndex(i)
    if row and row.diffGroup < 100 and not seen[row.buffId] then
        seen[row.buffId], count = true, count + 1
        local sum, skills = units({ row.id }, 1)
        local changed = false
        for k, v in pairs(sum) do if v ~= (plain[k] or 0) then changed = true end end
        for _, s in ipairs(skills) do
            local skill = ConfigMgr.Get(ConfigData.BaseSkills):GetById(s)
            expect("buff " .. row.buffId .. " has a battle skill", skill and (skill.skillType == 101 or skill.skillType == 102), s)
        end
        expect("buff " .. row.buffId .. " does something", changed or #skills > 0, "")
    end
end
-- numbers: attack +20% on every hero; one that grows by 5% with each win, up to 25%
local function pick(buffId)
    for i = 1, t:GetCount() do local row = t:GetByIndex(i) if row and row.buffId == buffId then return row.id end end
end
local function ratio(buffs, wins, stat) return math.floor(units(buffs, wins)[stat] / plain[stat] * 1000 + 0.5) / 1000 end
expect("all heroes attack +20%", ratio({ pick(610069) }, 0, "atk") == 1.2, ratio({ pick(610069) }, 0, "atk"))
expect("no wins yet", ratio({ pick(610051) }, 0, "atk") == 1, ratio({ pick(610051) }, 0, "atk"))
expect("three wins", ratio({ pick(610051) }, 3, "atk") == 1.15, ratio({ pick(610051) }, 3, "atk"))
expect("many wins stop at the limit", ratio({ pick(610051) }, 6, "atk") == 1.25, ratio({ pick(610051) }, 6, "atk"))
expect("two heroes of camp 1", ratio({ pick(610055) }, 0, "atk") == 1.8, ratio({ pick(610055) }, 0, "atk"))
local _, twice = units({ pick(610015), pick(610015), pick(610095) })
expect("doubled gene fragments", #twice == 3 and twice[1] == 2327, #twice)
expect("all buffs are tried", count > 100, count)
print(count .. " buffs, bad " .. bad)
report("expedition buffs")
