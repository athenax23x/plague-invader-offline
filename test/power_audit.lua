-- Every hero, armour piece, armour set, watch and toy of the game's tables, one by one: the strength and stats the mod
-- stores are the ones the game works out itself, each step up makes stronger, wearing adds, taking off gives back exactly,
-- the same numbers enter a fight, and all of it is still there after the game was closed.
-- usage: luajit power_audit.lua [again]   (again: the second start, called by the first)
local again = arg and arg[1] == "again"
dofile("lib.lua")
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function rows(name) local t, out = ConfigMgr.Get(ConfigData[name]), {} for i = 1, t:GetCount() do out[i] = t:GetByIndex(i) end return out end
local KEYS = { hp = ATTR_TYPE.Hp, atk = ATTR_TYPE.Atk, def = ATTR_TYPE.Def, power = ATTR_TYPE.Power }
local bases = {}
for _, b in ipairs(rows("BaseHero")) do
    if b.id >= 10001 and b.id < 60000 and HeroModel.GetBaseHeroStarByIdAndStar(b.id, b.star) then bases[#bases + 1] = b end
end
if not again then
    login(function(S)
        S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
        S.heroes, S.nextHeroId, S.formations[100].heroListStr = {}, 9000, "101,1;102,2;103,3;104,4;105,5;"
        for i, b in ipairs(bases) do S.heroes[100 + i] = { id = 100 + i, baseId = b.id, star = b.star, lv = 1, lock = 0 } end
        S.gear = { seq = 1000000, rune = {}, equip = {}, toy = {} }
    end)
else login() end
frames(200)
local Server = package.loaded["Offline/Server"]
local S, A = Server.Data(), Server.Api
local hd = DataMgr.Get(HeroData)
-- what the game works out for its detail screen against what was sent
local function wrong(id)
    local e, out = hd:GetHeroEntityById(id), ""
    local map = AttrModel.GetAttrByHeroEntity(e)
    for key, kind in pairs(KEYS) do
        local game, ours = map:Find(kind) or 0, e.raw[key]
        if math.abs(game - ours) > math.max(3, game * 1e-6) then out = out .. key .. " " .. ours .. " not " .. game .. " " end
    end
    return out ~= "" and out
end
local function power(id) return hd:GetHeroEntityById(id).raw.power end
local function refresh() A.markDirty() A.refreshHeroes() frames(#bases) end
local ids = {}
for i in ipairs(bases) do ids[i] = 100 + i end

local FILE = "data/power_audit.txt"
if again then
    local lost, n = "", 0
    for line in io.lines(FILE) do
        local id, before = line:match("^(%d+) (%S+)$")
        n = n + 1
        local e = hd:GetHeroEntityById(tonumber(id))
        if not e or e.raw.power ~= tonumber(before) then lost = lost .. " " .. id .. ": " .. before .. " -> " .. tostring(e and e.raw.power) end
    end
    check("after a new start all " .. n .. " heroes are as strong as before", n == #bases and lost == "", lost:sub(1, 300))
    return
end

---------------------------------------------------------------- heroes
local differ, weaker, states = {}, {}, 0
local function look(what, last)
    for _, id in ipairs(ids) do
        local bad, now = wrong(id), power(id)
        states = states + 1
        if bad then differ[#differ + 1] = S.heroes[id].baseId .. " " .. what .. ": " .. bad end
        if last and last[id] and last[id] >= now and last.moved[id] then weaker[#weaker + 1] = S.heroes[id].baseId .. " " .. what .. ": " .. last[id] .. " -> " .. now end
    end
end
local function snap() local out = { moved = {} } for _, id in ipairs(ids) do out[id] = power(id) end return out end
look("as drawn")
for _, lv in ipairs({ 2, 100, 240 }) do
    local last = snap()
    for _, id in ipairs(ids) do
        if HeroModel.GetBaseHeroLevelByIdAndLevel(S.heroes[id].baseId, lv) then S.heroes[id].lv, last.moved[id] = lv, true end
    end
    refresh() look("level " .. lv, last)
end
for star = 1, 20 do
    local last, any = snap(), false
    for i, id in ipairs(ids) do
        if star > S.heroes[id].star and HeroModel.GetBaseHeroStarByIdAndStar(bases[i].id, star) then S.heroes[id].star, last.moved[id], any = star, true, true end
    end
    if any then refresh() look("star " .. star, last) end
end
check(#bases .. " heroes in " .. states .. " states have the stats the game works out", #differ == 0, #differ .. ": " .. table.concat(differ, " | "):sub(1, 600))
check("every level and star makes a hero stronger", #weaker == 0, #weaker .. ": " .. table.concat(weaker, " | "):sub(1, 600))

---------------------------------------------------------------- everything that is worn
local bare = snap()
local G = S.gear
-- list: { kind, piece, name }; as many at a time as there are heroes. Returns the strength each one gave.
local function wear(list, what)
    local bad, idle, back, gave, worn = {}, {}, {}, {}, 0
    for first = 1, #list, #ids do
        local on = {}
        for n = first, math.min(first + #ids - 1, #list) do
            if list[n] then
                local kind, g, name, owner = unpack(list[n], 1, 4)
                local id = owner or ids[n - first + 1]
                G.seq = G.seq + 1
                g.id, g.heroId, g.count, g.star = G.seq, id, 1, g.star or 0
                G[kind][g.id] = g
                on[#on + 1] = { id, name, kind, g.id, n }
                worn = worn + 1
            end
        end
        A.H.ProtoID_GetAllRune({}) A.H.ProtoID_GetAllEquip({}) A.H.ProtoID_GetRoleToyList({})
        refresh()
        for _, o in ipairs(on) do
            local w = wrong(o[1])
            if w then bad[#bad + 1] = o[2] .. ": " .. w end
            gave[o[5]] = power(o[1]) - bare[o[1]]
            if gave[o[5]] <= 0 then idle[#idle + 1] = o[2] .. " " .. gave[o[5]] end
            G[o[3]][o[4]] = nil
        end
        refresh()
        for _, o in ipairs(on) do if power(o[1]) ~= bare[o[1]] then back[#back + 1] = o[2] end end
    end
    check(what .. ", " .. worn .. ": the game works out the same", #bad == 0, #bad .. ": " .. table.concat(bad, " | "):sub(1, 600))
    check(what .. ": every one makes stronger", #idle == 0, #idle .. ": " .. table.concat(idle, " | "):sub(1, 600))
    check(what .. ": taken off the hero is as before", #back == 0, #back .. ": " .. table.concat(back, " | "):sub(1, 300))
    return gave
end
local list, rising = {}, {}
for _, c in ipairs(rows("BaseRune")) do
    if c.attrId ~= 0 then list[#list + 1] = { "rune", { equipId = math.floor(c.id / 100), quality = c.id % 100, setId = 0, setStar = 0, starExp = 0 }, "armour " .. c.id } end
end
wear(list, "plain armour")
-- a set piece: new, with every set star, and refined
local setStars = ConfigMgr.Get(ConfigData.BaseEquipmentSetStar)
list = {}
for _, c in ipairs(rows("BaseEquipmentSet")) do
    for star = 0, 30 do
        if star > 0 and not setStars:GetById(c.id * 100 + star) then break end
        list[#list + 1] = { "rune", { equipId = c.equipPool, quality = c.setType, setId = c.id, setStar = star, starExp = 0 }, "set " .. c.id .. " star " .. star }
        rising[#list] = star > 0
    end
end
local function climbs(what, gave)
    local flat = {}
    for n, up in pairs(rising) do if up and gave[n] <= gave[n - 1] then flat[#flat + 1] = list[n][3] .. " " .. gave[n - 1] .. " -> " .. gave[n] end end
    check(what, #flat == 0, #flat .. ": " .. table.concat(flat, " | "):sub(1, 600))
end
climbs("every set star makes stronger", wear(list, "set armour"))
list, rising = {}, {}
for _, c in ipairs(rows("BaseEquip")) do
    list[#list + 1] = { "equip", { equipId = math.floor(c.id / 100), quality = c.id % 100, skills = {} }, "watch " .. c.id }
end
wear(list, "watches")
-- toys: on any hero, and on the one they were made for
list = {}
local owners = {}
for i, b in ipairs(bases) do owners[b.id] = 100 + i end
for _, t in ipairs(rows("BaseToyStar")) do
    list[#list + 1] = { "toy", { toyId = t.toyId, star = t.starLv }, "toy " .. t.id }
    -- the hero a toy was made for gets more from it: only two stars on other heroes can be compared
    local made = owners[(ConfigMgr.Get(ConfigData.BaseToy):GetById(t.toyId) or {}).exclusiveHeroId]
    rising[#list] = #list > 1 and list[#list - 1][2].toyId == t.toyId and made ~= ids[(#list - 1) % #ids + 1] and made ~= ids[(#list - 2) % #ids + 1]
end
climbs("every toy star makes stronger", wear(list, "toys"))
list, rising = {}, {}
local stars = ConfigMgr.Get(ConfigData.BaseToyStar)
for star = 0, 30 do                    -- one star at a time, so that nobody wears two
    local seen, before = {}, #list
    for _, c in ipairs(rows("BaseToy")) do
        local owner = owners[c.exclusiveHeroId]
        if owner and not seen[owner] and stars:GetById(c.id * 100 + star) then
            seen[owner] = true
            list[#list + 1] = { "toy", { toyId = c.id, star = star }, "own toy " .. c.id .. " star " .. star, owner }
        end
    end
    while #list > before and #list % #ids ~= 0 do list[#list + 1] = false end
end
local gave, last, flat = wear(list, "toys on their own hero"), {}, {}
for n = 1, #list do
    local toy = list[n] and list[n][2].toyId
    if toy then
        if last[toy] and gave[n] <= last[toy] then flat[#flat + 1] = list[n][3] .. " " .. last[toy] .. " -> " .. gave[n] end
        last[toy] = gave[n]
    end
end
check("every star of the own toy makes stronger", #flat == 0, #flat .. ": " .. table.concat(flat, " | "):sub(1, 600))

---------------------------------------------------------------- into the fight, and a new start
local set = rows("BaseEquipmentSet")[1]
for i = 1, 5 do
    for _, c in ipairs(rows("BaseEquipmentSet")) do
        if c.setId == set.setId then G.seq = G.seq + 1 G.rune[G.seq] = { id = G.seq, heroId = 100 + i, equipId = c.equipPool, quality = c.setType, setId = c.id, setStar = 1, star = 0, starExp = 0, count = 1 } end
    end
    G.seq = G.seq + 1 G.equip[G.seq] = { id = G.seq, heroId = 100 + i, equipId = 501, quality = 8, skills = {}, star = 0, count = 1 }
end
refresh()
local bar, sum = DataMgr.Get(RoleData):RoleEntity():Power(), 0
for i = 1, 5 do sum = sum + power(100 + i) end
sum = sum + A.carrierRecord().power
check("the power on the top bar is the five heroes and the vehicle", math.abs(bar - sum) <= 5, bar .. " not " .. sum)
local sent
Event.AddListener("ProtoID_GoToBattle", function(_, r) sent = r end)
A.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = A.botTeams(1, 0), share = 1 })
frames(20)
local off, n = "", 0
for _, u in ipairs(sent and sent.battleHeros or {}) do
    if u.side == 1 and u.objType == 1 then
        local r
        for i = 1, 5 do if S.heroes[100 + i].baseId == u.id then r = hd:GetHeroEntityById(100 + i).raw end end
        n = n + 1
        for key in pairs({ hp = 1, atk = 1, def = 1 }) do
            if not r or u.attrInfo[key] < r[key] * 0.999 then off = off .. " " .. u.id .. " " .. key .. " " .. tostring(u.attrInfo[key]) .. " not " .. tostring(r and r[key]) end
        end
    end
end
check("the five heroes enter a fight with at least the stats on their page", n == 5 and off == "", n .. off:sub(1, 300))
Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
local out = io.open(FILE, "w")
for _, id in ipairs(ids) do out:write(id, " ", string.format("%.17g", power(id)), "\n") end
out:close()
A.markDirty()
frames(400)
local child = io.popen("luajit power_audit.lua again 2>&1")
local text = child:read("*a") child:close()
print(text:match("ok   after a new start[^\n]*") or text:match("FAIL[^\n]*") or "FAIL the second start: " .. text:sub(-300))
report("power_audit")
