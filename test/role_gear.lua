-- MAX puts on a hero the rainbow armour set of its role (the game tags every set with one): tanks DMG reduction,
-- shooters attack speed, assault crit, support healing and shields, firepower DMG bonus. Nothing is lost by it.
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
end)
frames(30)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local cfg = Api.cfg
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end

-- role -> the set the owner expects: Duelist, Marksman, Ambusher, Leader, Bombardier (all Divine)
local SETS = { 11, 13, 12, 15, 14 }
Api.gearReady()

local function piece(slot, set, setStar, refine)
    S.gear.seq = S.gear.seq + 1
    local row
    local t = ConfigMgr.Get(ConfigData.BaseEquipmentSet)
    for i = 1, t:GetCount() do
        local c = t:GetByIndex(i)
        if c.setType == 18 and c.setId == set and c.equipPool == slot * 100 + 2 then row = c end
    end
    local g = { id = S.gear.seq, equipId = row.equipPool, quality = 18, setId = row.id, setStar = setStar, star = refine,
        starExp = 0, heroId = 0, count = 1 }
    S.gear.rune[g.id] = g
    return g
end
local function worn(heroId)
    local list = {}
    for _, g in pairs(S.gear.rune) do
        if g.heroId == heroId then list[cfg("BaseRune", g.equipId * 100 + g.quality).type] = g end
    end
    return list
end
local function setOf(g) return g and (g.setId or 0) > 0 and cfg("BaseEquipmentSet", g.setId) end
local function wearsRole(heroId, role)
    local list, got = worn(heroId), {}
    for slot = 1, 4 do
        local set = setOf(list[slot])
        got[slot] = set and set.setId or "-"
        if not (set and set.setId == SETS[role] and list[slot].quality == 18) then got.bad = true end
    end
    return not got.bad, table.concat(got, "/")
end
local function count() local n = 0 for _ in pairs(S.gear.rune) do n = n + 1 end return n end
local function step(heroId)
    local s = Api.steppers.hero(heroId)
    if s then s.go() frames(3) end
    return s
end
local function power(h) return Api.heroRecord(h).power end

---------------------------------------------------------------- Astro-Prophet as on the owner's screen
local astro = Api.addHero(20019)
local role = cfg("BaseHero", astro.baseId).profession
check("Astro-Prophet is Support", role == 4, role)
local mixed = { piece(1, 14, 5, 25), piece(2, 12, 5, 25), piece(3, 14, 4, 20), piece(4, 14, 5, 25) }
for _, g in ipairs(mixed) do g.heroId = astro.id end
astro.star = cfg("BaseHero", astro.baseId).maxStar
astro.lv = cfg("BaseHeroStar", astro.baseId * 100 + astro.star).maxLv
Api.markDirty()
local before, pieces = power(astro), count()
check("the step is offered", step(astro.id) ~= nil)
local good, got = wearsRole(astro.id, role)
check("all four pieces are the Leader set (healing)", good, got)
local now = worn(astro.id)
for slot = 1, 4 do
    local g, old = now[slot], mixed[slot]
    check("slot " .. slot .. " keeps its set stars and refine", g and g.setStar >= old.setStar and g.star >= old.star,
        g and (g.setStar .. " " .. g.star))
    check("slot " .. slot .. ": the piece taken off is still in the bag, as it was",
        S.gear.rune[old.id] == old and old.heroId == 0 and old.setStar >= 4 and old.star >= 20, old.heroId)
end
check("the hero is not weaker", power(astro) >= before, before .. " -> " .. power(astro))
local skills = {}
for _, id in ipairs(Api.gearSkills(astro.id)) do skills[id] = true end
check("the set effects for healing and shields are on", skills[5332] and skills[5333])
check("the old effects are gone", not (skills[5342] or skills[5322]))
check("one new piece for each slot", count() == pieces + 4, count() - pieces)

---------------------------------------------------------------- one hero of every role, bare
local heroes = ConfigMgr.Get(ConfigData.BaseHero)
local picked = {}
for i = 1, heroes:GetCount() do
    local c = heroes:GetByIndex(i)
    if c.officialHero == 1 and c.maxStar >= 10 and c.id ~= 20019 and not picked[c.profession] then picked[c.profession] = c.id end
end
for r = 1, 5 do
    local h = Api.addHero(picked[r])
    step(h.id)
    local fine, has = wearsRole(h.id, r)
    check("role " .. r .. " gets set " .. SETS[r], fine, has)
end

---------------------------------------------------------------- the bag first, nobody else is stripped
local other = Api.addHero(30018)                  -- another Support
local spare = piece(1, 15, 3, 10)
pieces = count()
step(other.id)
check("a free piece of the set is taken from the bag", worn(other.id)[1] == spare, worn(other.id)[1] and worn(other.id)[1].id)
check("only the missing ones are made", count() == pieces + 3, count() - pieces)
check("the first hero keeps its set", wearsRole(astro.id, 4))

---------------------------------------------------------------- to the end
pieces = count()
local presses = 0
while presses < 80 and step(astro.id) do presses = presses + 1 end
check("the steps end (" .. presses .. ")", Api.steppers.hero(astro.id) == nil, presses)
check("no more pieces are made on the way", count() == pieces, count() - pieces)
local top = true
for slot = 1, 4 do
    local g = worn(astro.id)[slot]
    top = top and not cfg("BaseEquipmentSetStar", g.setId * 100 + g.setStar + 1)
        and g.star == cfg("BaseEquipmentSetStar", g.setId * 100 + g.setStar).refineLvMax
end
check("the set ends at its last star and refine", top)
report("role_gear")
