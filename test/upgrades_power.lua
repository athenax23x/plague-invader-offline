-- Every upgrade outside the equipment itself reaches what the player sees: the stats of the heroes of the main team
-- in the game, and the power on the top bar (heroes and vehicle; a Behemoth counts on the formation screen only).
dofile("lib.lua")
local function rows(name) local t, out = ConfigMgr.Get(ConfigData[name]), {} for i = 1, t:GetCount() do out[i] = t:GetByIndex(i) end return out end
local function row(name, id) return ConfigMgr.Get(ConfigData[name]):GetById(id) end
local team = {}
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 200
    -- one awakenable hero of each of the five factions
    local found = {}
    for _, b in ipairs(rows("BaseHero")) do
        if b.id >= 10001 and b.id < 60000 and b.quality >= 8 and b.camp >= 1 and b.camp <= 5 and not found[b.camp]
            and HeroModel.GetBaseHeroStarByIdAndStar(b.id, 13) then found[b.camp] = b.id end
    end
    S.formations[100].heroListStr = ""
    for camp = 1, 5 do
        local id = 100 + camp
        S.heroes[id] = { id = id, baseId = assert(found[camp]), star = 13, lv = 200, lock = 0 }
        team[#team + 1] = id
        S.formations[100].heroListStr = S.formations[100].heroListStr .. id .. "," .. camp .. ";"
    end
    local P = { slots = {}, core = { lv = 7, active = {} }, league = {}, potential = {}, trophy = 40, gem = 60 }
    for i = 1, 6 do P.slots[i] = { heroId = 0 } end
    for camp = 1, 6 do P.league[camp] = { lv = 20, skill = {} } end
    S.progress = P
    S.misc = { exchange = {}, best = {}, fetter = {}, book = {}, treasure = { [12007] = 1 } }   -- the Turkey
    -- armour and two watches for every hero, so that a boost of equipment has something to work on
    local G = { seq = 1000000, rune = {}, equip = {}, toy = {} }
    S.gear = G
    local function put(kind, g) G.seq = G.seq + 1 g.id, g.star, g.count = G.seq, g.star or 0, 1 G[kind][g.id] = g end
    local set = rows("BaseEquipmentSet")[1]
    for _, hero in ipairs(team) do
        for _, c in ipairs(rows("BaseEquipmentSet")) do
            if c.setId == set.setId then
                put("rune", { heroId = hero, equipId = c.equipPool, quality = c.setType, setId = c.id, setStar = 1, starExp = 0 })
            end
        end
        put("equip", { heroId = hero, equipId = 501, quality = 8, skills = {} })
    end
end)
frames(200)
local S, Api = package.loaded["Offline/Server"].Data(), package.loaded["Offline/Server"].Api
local H = Api.H
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end

-- what the game shows: the stats of the team's heroes and the power on the top bar
local function seen()
    local out = { heroes = 0, top = DataMgr.Get(RoleData):RoleEntity():Power() }
    local hd = DataMgr.Get(HeroData)
    for _, id in ipairs(team) do out.heroes = out.heroes + hd:GetHeroEntityById(id).raw.power end
    return out
end
-- the game's own sum for a hero's detail screen agrees with what was sent
local function agrees()
    local hd, bad = DataMgr.Get(HeroData), ""
    for _, id in ipairs(team) do
        local e = hd:GetHeroEntityById(id)
        local map = AttrModel.GetAttrByHeroEntity(e)
        for key, kind in pairs({ hp = ATTR_TYPE.Hp, atk = ATTR_TYPE.Atk, def = ATTR_TYPE.Def, power = ATTR_TYPE.Power }) do
            local game, ours = map:Find(kind) or 0, e.raw[key]
            if math.abs(game - ours) > math.max(3, game * 1e-6) then bad = bad .. " " .. id .. " " .. key .. " " .. ours .. " not " .. game end
        end
    end
    return bad == "", bad:sub(1, 200)
end
local function upgrade(name, fn, vehicle)
    local before = seen()
    step(name, fn, 200)
    local after = seen()
    if not vehicle then
        check(name .. ": the heroes are stronger", after.heroes > before.heroes, before.heroes .. " -> " .. after.heroes)
        check(name .. ": the detail screen says the same", agrees())
    end
    check(name .. ": the top bar goes up", after.top > before.top, before.top .. " -> " .. after.top)
end
local function jump(name, ...)
    local made = Api.steppers[name](...)
    if not made then print("FAIL " .. name .. ": no step left") return end
    made.go()
end
step("potentials", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_GetPotentialListInfo, "heroIdStr", table.concat(team, ",")) end)
step("treasures", function() H.ProtoID_SecretTreasureList() H.ProtoID_PGRoleCarrierList({}) end)

check("right after login the detail screen says the same", agrees())
upgrade("resonance trophy", function() jump("honorEnhance") end)
upgrade("resonance gem", function() jump("honorCauldron") end)
upgrade("honor core", function() jump("honorCore") end)
upgrade("faction boost", function() jump("faction", 3) end)
upgrade("faction skill", function() jump("factionSkill", 3, 1) end)
upgrade("awakening", function()
    for _, id in ipairs(team) do Api.awaken(S.heroes[id], 3, 1) end
    Api.markDirty()
    Api.refreshHeroes()
    HandlerServer.SendClientCall(netEventIDs.ProtoID_GetPotentialListInfo, "heroIdStr", table.concat(team, ","))
end)

-- alien collectibles: a new one, its stars, and the boosts the higher grades give to the rest
upgrade("a new collectible", function()
    local item = row("BaseItem", row("BaseSecretTreasure", 6001).treasureItem)
    Api.grantByType[item.type](item, 1)
end)
upgrade("collectible stars", function() jump("treasure", 6001) end)
local BOOSTS = { { 12001, 201, "armour" }, { 12002, 202, "watches" }, { 12003, 203, "faction boost" },
    { 12005, 205, "hero bonds" }, { 12006, 206, "resonance trophy" } }
for _, one in ipairs(BOOSTS) do
    local id, kind, what = one[1], one[2], one[3]
    upgrade("collectible for " .. what, function()
        S.misc.treasure[id] = 1
        Api.markDirty()
        H.ProtoID_SecretTreasureList()
        Api.refreshBuffs()
    end)
    local function percent()                  -- over every stat this kind of boost names
        local sum = 0
        for index = 1, 40 do sum = sum + RoleBuffModel.Get_BuffData_PercentValue(kind, index) end
        return sum
    end
    local at = percent()
    check(what .. ": the game has its boost", at > 0, at)
    upgrade("its stars (" .. what .. ")", function() jump("treasure", id) end)
    upgrade("its red stars (" .. what .. ")", function() jump("treasure", id) end)
    check(what .. ": the boost grows with the stars", percent() > at, percent())
end
-- what collectibles give beside stats
check("they add to the banknotes of idle play", Api.buffValue(2) > 0, Api.buffValue(2))
local skills = {}
for _, skill in ipairs(Api.extraSkills(S.heroes[101])) do skills[skill] = true end
check("the turkey has no skill yet", not skills[5505] and not skills[5525], "")
jump("treasure", 12007) jump("treasure", 12007)        -- to its tenth star
skills = {}
for _, skill in ipairs(Api.extraSkills(S.heroes[101])) do skills[skill] = true end
check("its skill for every faction is in the fight", skills[5505] and skills[5525], "")

upgrade("vehicle cauldron", function() jump("cauldron") end, true)
upgrade("vehicle level", function() H.ProtoID_CarrierLevelUp({ level = 100 }) end, true)
upgrade("vehicle star", function() H.ProtoID_CarrierUpStar({ star = 10 }) end, true)
report("upgrades_power")
