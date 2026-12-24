-- Nothing the mod adds goes past the game's own limits: every free upgrade is pressed until it is gone, then each
-- value is looked up in the game's tables. The free choice of watch skills keeps the rules of the game's own screen,
-- and the computer opponents bring no hero above its last ascension and level.
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.readSystems = { [1000] = true, [1600] = true }
end)
frames(60)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local H, cfg = Api.H, Api.cfg
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function each(name, fn)
    local t = ConfigMgr.Get(name)
    for i = 1, t:GetCount() do fn(t:GetByIndex(i)) end
end

---------------------------------------------------------------- a full account
-- every released hero, and gear of every kind at the bottom of its ladder
each(ConfigData.BaseHero, function(r)
    if r and r.officialHero == 1 and r.illustratedOrder > 0 and r.id < 100000 then Api.addHero(r.id) end
end)
local seen = {}
each(ConfigData.BaseItem, function(item)
    local rune = item and item.type == ITEM_TYPE.Rune and cfg("BaseRune", item.effectValue1)
    if rune and rune.attrId > 0 and rune.quality == 1 and not seen[rune.type] then
        seen[rune.type] = true
        Api.grant({ { a = item.id, b = 3 } })
    end
end)
Api.grant({ { a = 1502000, b = 6 }, { a = 3006010, b = 3 } })
H.ProtoID_GetListRoleCore()
H.ProtoID_RoleLeagueList()
H.ProtoID_SecretTreasureList()
S.misc.treasure[12007] = 1
H.ProtoID_GetAllMonsterInfo()
H.ProtoID_PGRoleCarrierList({})
S.progress.high = { lv = 240, small = 3 }
frames(10)

---------------------------------------------------------------- press everything until nothing is left
local presses, stuck = 0, {}
local function drain(name, find)
    for n = 1, 400 do
        local step = find()
        if not step then return end
        step.go()
        presses = presses + 1
        if presses % 25 == 0 then frames(2) end
        if n == 400 then stuck[#stuck + 1] = name end
    end
end
local heroIds = {}
for id in pairs(S.heroes) do heroIds[#heroIds + 1] = id end
table.sort(heroIds)
for _, id in ipairs(heroIds) do drain("hero " .. id, function() return Api.steppers.hero(id) end) end
frames(5)
for id in pairs(S.behemoth.own) do drain("behemoth " .. id, function() return Api.steppers.behemoth(id) end) end
for camp = 1, 6 do
    drain("faction " .. camp, function() return Api.steppers.faction(camp) end)
    for sort = 1, 9 do drain("skill " .. camp, function() return Api.steppers.factionSkill(camp, sort) end) end
end
drain("core", Api.steppers.honorCore)
drain("enhance", Api.steppers.honorEnhance)
drain("honor cauldron", Api.steppers.honorCauldron)
drain("vehicle cauldron", Api.steppers.cauldron)
drain("resonance", Api.steppers.resonance)
drain("treasure", function() return Api.steppers.treasure(12007) end)
local function ids(kind)
    local out = {}
    for id in pairs(S.gear[kind]) do out[#out + 1] = id end
    table.sort(out)
    return out
end
for _, id in ipairs(ids("rune")) do
    drain("refine " .. id, function() return Api.steppers.refine(id) end)
    drain("set star " .. id, function() return Api.steppers.setStar(id) end)
end
for _, id in ipairs(ids("toy")) do drain("toy " .. id, function() return Api.steppers.toy(id) end) end
frames(10)
check("every button ends (" .. presses .. " presses)", #stuck == 0, table.concat(stuck, ", "))

---------------------------------------------------------------- every value has a row in the game's tables
local bad = {}
local function no(text) bad[#bad + 1] = text end
local function result(name)
    check(name, #bad == 0, table.concat(bad, ", ", 1, math.min(#bad, 8)))
    bad = {}
end

local function heroOk(h, who)
    local base = cfg("BaseHero", h.baseId)
    local row = cfg("BaseHeroStar", h.baseId * 100 + h.star)
    if h.star > base.maxStar or not row then no(who .. " star " .. h.star) end
    if row and h.lv > row.maxLv then no(who .. " lv " .. h.lv .. "/" .. row.maxLv) end
end
local top = 0
for _, id in ipairs(heroIds) do
    local h = S.heroes[id]
    heroOk(h, "hero " .. h.baseId)
    if h.star == cfg("BaseHero", h.baseId).maxStar then top = top + 1 end
end
check("every hero reached its last ascension (" .. top .. "/" .. #heroIds .. ")", top == #heroIds, top)
result("heroes: star and level")

local types = ConfigMgr.Get(ConfigData.BasePotentialType)
local own = {}
each(ConfigData.BasePotential, function(row)
    if row and row.level == 0 then
        own[row.heroid] = own[row.heroid] or {}
        own[row.heroid][row.sort] = row
    end
end)
local at = {}
each(ConfigData.BasePotential, function(row) if row then at[row.heroid .. "/" .. row.sort .. "/" .. row.level] = true end end)
for _, id in ipairs(heroIds) do
    for sort, value in pairs(S.progress.potential[id] or {}) do
        local start = (own[S.heroes[id].baseId] or {})[sort]
        if not start or not at[start.heroid .. "/" .. sort .. "/" .. value.level]
            or value.level > types:GetById(start.group).levelMax then
            no("hero " .. S.heroes[id].baseId .. " potential " .. sort .. ": " .. value.level)
        end
    end
end
result("potentials and awakening")

local function toyTop(toyId)
    local n = 0
    while cfg("BaseToyStar", toyId * 100 + n + 1) do n = n + 1 end
    return n
end
for _, kind in ipairs({ "rune", "equip" }) do
    for _, g in pairs(S.gear[kind]) do
        if not cfg(kind == "rune" and "BaseRune" or "BaseEquip", g.equipId * 100 + g.quality) then no(kind .. " quality " .. g.quality) end
        if (g.star or 0) > 0 and not cfg("BaseEquipStar", g.equipId * 100 + g.star) then no(kind .. " refine " .. g.star) end
        if (g.setId or 0) > 0 then
            local row = cfg("BaseEquipmentSetStar", g.setId * 100 + (g.setStar or 0))
            if not row then no("set star " .. tostring(g.setStar))
            elseif (g.star or 0) > row.refineLvMax then no("refine " .. g.star .. "/" .. row.refineLvMax) end
        end
    end
end
for _, g in pairs(S.gear.toy) do
    if g.star > toyTop(g.toyId) then no("toy " .. g.star .. "/" .. toyTop(g.toyId)) end
end
result("runes, watches and toys")

for id, mine in pairs(S.behemoth.own) do
    if mine.star > cfg("BaseGameConfig", 214).param1 then no("behemoth " .. id .. ": " .. mine.star) end
end
result("Behemoths")

for camp = 1, 6 do
    local league = S.progress.league[camp]
    if league.lv > 0 and not cfg("BaseLeagueUp", camp * 10000 + league.lv) then no("faction " .. camp .. ": " .. league.lv) end
    for sort, lv in pairs(league.skill) do
        if not cfg("BaseLeagueSkill", camp * 10000 + sort * 100 + lv) then no("faction skill " .. camp .. "/" .. sort .. ": " .. lv) end
    end
end
if not cfg("BaseHonorTrophy", 10000 + S.progress.trophy) then no("enhancement " .. S.progress.trophy) end
if not cfg("BaseHonorGem", 10000 + S.progress.gem) then no("honor cauldron " .. S.progress.gem) end
if #S.progress.core.active > 5 or S.progress.core.lv > 150 then no("core " .. S.progress.core.lv) end
local gemTop = CarrierModel.GetCarrier_GemMaxLevel() % 10000
if S.carrier.gemLv > gemTop then no("vehicle cauldron " .. S.carrier.gemLv .. "/" .. gemTop) end
if not cfg("BaseSecretTreasureStar", 12007 * 100 + S.misc.treasure[12007]) then no("collectible " .. S.misc.treasure[12007]) end
local rule, stars = cfg("BaseGameConfig", GameConfigModel.HighResona), 0
for _, h in pairs(S.heroes) do if h.star >= rule.param1 then stars = stars + 1 end end
if S.progress.high.lv > math.min(rule.param3 + rule.param2 * stars, rule.param4) then no("resonance " .. S.progress.high.lv) end
result("faction, honor, cauldrons, collectible and resonance")

---------------------------------------------------------------- free watch skills keep the game's rules
local watch
for _, g in pairs(S.gear.equip) do watch = g.quality == 8 and g.skills and g.skills[2] and g or watch end
local allowed, other = {}, nil
local group = cfg("BaseEquip", watch.equipId * 100 + watch.quality).optionalSkillGroup
each(ConfigData.BaseEquipSkillRandom, function(row) if row and row.group == group then allowed[row.skillId] = true end end)
each(ConfigData.BaseEquipSkillRandom, function(row)
    if row and not allowed[row.skillId] and cfg("BaseSkills", row.skillId) then other = other or row.skillId end
end)
local function kind(skillId) return cfg("BaseSkills", skillId).ringType end
local function pick(pos, skillId) H.ProtoID_RingRefineSkillChange({ id = watch.id, pos = pos - 1, skillId = skillId }) frames(2) end
local first, second = watch.skills[1], watch.skills[2]
if other then
    pick(1, other)
    check("a skill from another watch's list is refused", watch.skills[1] == first, watch.skills[1])
end
pick(1, second)
check("the same skill twice is refused", watch.skills[1] == first, watch.skills[1])
local twin, good
for skillId in pairs(allowed) do
    if skillId ~= first and skillId ~= second then
        if kind(skillId) == kind(second) then twin = twin or skillId
        elseif kind(skillId) ~= kind(first) then good = good or skillId end
    end
end
if twin then
    pick(1, twin)
    check("two skills of one kind are refused", watch.skills[1] == first, watch.skills[1])
end
pick(1, good)
check("a skill of the list is taken", watch.skills[1] == good, watch.skills[1])

---------------------------------------------------------------- computer opponents
local fighters = 0
for bot = 1, 8 do
    for _, team in ipairs(Api.botTeams(bot, 0, 3)) do
        for _, m in ipairs(team) do
            fighters = fighters + 1
            heroOk(m.hero, "bot " .. bot .. " hero " .. m.hero.baseId)
        end
    end
end
check("opponents were built", fighters >= 100, fighters)
result("opponents: star and level")
report("limits")
