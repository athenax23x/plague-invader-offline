-- The hero stats the server sends must equal what the game works out itself for its detail screens.
dofile("lib.lua")
local function rows(name) local t, out = ConfigMgr.Get(ConfigData[name]), {} for i = 1, t:GetCount() do out[i] = t:GetByIndex(i) end return out end
local function pick(list) return list[math.random(#list)] end
math.randomseed(tonumber(arg and arg[1]) or 1)
login(function(S)
  S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
  S.heroes, S.nextHeroId = {}, 200
  local base = {}
  for _, b in ipairs(rows("BaseHero")) do
    if b.id >= 10001 and b.id < 60000 and b.star >= 5 and HeroModel.GetBaseHeroStarByIdAndStar(b.id, 13) then base[#base + 1] = b.id end
  end
  for i = 1, 30 do S.heroes[100 + i] = { id = 100 + i, baseId = pick(base), star = math.random(5, 13), lv = math.random(1, 240), lock = 0 } end
  S.formations[100].heroListStr = "101,1;102,2;103,3;104,4;105,5;"
  -- Titan Cores on the board, and awakened heroes
  local types, levels, cores, n = {}, rows("BaseCoreLv"), {}, 0
  for _, c in ipairs(rows("BaseCoreType")) do types[c.id] = c end
  for _, r in ipairs(levels) do
    if r.coreLv == 5 and types[r.coreType] then n = n + 1 cores[n] = { id = n, type = r.coreType, lv = 5, coreLvId = r.id,
      cellType = types[r.coreType].cellType, cellId = 0, position = 0 } end
  end
  S.nuclear = { nextId = n + 1, cores = cores }
  for pos = 0, 1 do S.nuclear[pos] = {} for i = 1, 60 do S.nuclear[pos][i] = { id = i - 1, state = 1, coreId = 0 } end end
  local P = { slots = {}, core = { lv = 7, active = {} }, league = {}, potential = {}, trophy = 40, gem = 60 }
  for i = 1, 6 do P.slots[i] = { heroId = i < 4 and 110 + i or 0 } end
  for camp = 1, 6 do P.league[camp] = { lv = math.random(1, 60), skill = {} } end
  for _, k in ipairs(rows("BaseLeagueSkill")) do
    local camp, sort, lv = math.floor(k.id / 10000), math.floor(k.id / 100) % 100, k.id % 100
    if P.league[camp] and math.random(2) == 1 then P.league[camp].skill[sort] = lv end
  end
  for i = 1, 30 do P.potential[100 + i] = {} for sort = 1, 5 do P.potential[100 + i][sort] = { level = math.random(0, 3) } end end
  S.progress = P
  S.misc = { exchange = {}, best = {}, fetter = {}, book = {}, treasure = {} }
  for _, f in ipairs(rows("BaseFetter")) do S.misc.fetter[f.id] = { skillLv = math.random(0, 2) } end
  for _, t in ipairs(rows("BaseSecretTreasureStar")) do if math.random(3) == 1 then S.misc.treasure[math.floor(t.id / 100)] = t.id % 100 end end
  local G = { seq = 1000000, rune = {}, equip = {}, toy = {} }
  S.gear = G
  local function put(kind, g) G.seq = G.seq + 1 g.id, g.star, g.count = G.seq, g.star or 0, 1 G[kind][g.id] = g end
  local sets, skills, toys = rows("BaseEquipmentSet"), rows("BaseEquipSkillRandom"), rows("BaseToyStar")
  for hero = 101, 120 do
    local set = pick(sets)
    for _, c in ipairs(sets) do
      if c.setId == set.setId then
        put("rune", { heroId = hero, equipId = c.equipPool, quality = c.setType, setId = c.id, setStar = math.random(0, 5), star = 0, starExp = 0 })
      end
    end
    for part = 5, 5 do put("equip", { heroId = hero, equipId = part * 100 + 1, quality = 8, skills = { pick(skills).skillId, pick(skills).skillId } }) end
    local toy = pick(toys)
    put("toy", { heroId = hero, toyId = toy.toyId, star = toy.starLv })
  end
  for hero = 121, 125 do for part = 1, 4 do put("rune", { heroId = hero, equipId = part * 100 + 1, quality = math.random(1, 16), setId = 0, setStar = 0, starExp = 0 }) end end
end)
frames(200)
local S, A = package.loaded["Offline/Server"].Data(), package.loaded["Offline/Server"].Api
local hd = DataMgr.Get(HeroData)
local function compare(what)
  local bad, worst = 0, 0
  for id, h in pairs(S.heroes) do
    local e = hd:GetHeroEntityById(id)
    local fine, map = xpcall(function() return AttrModel.GetAttrByHeroEntity(e) end, debug.traceback)
    if not fine then print("FAIL " .. what .. " " .. id .. " " .. map) return end
    local diff = {}
    for key, kind in pairs({ hp = ATTR_TYPE.Hp, atk = ATTR_TYPE.Atk, def = ATTR_TYPE.Def, power = ATTR_TYPE.Power }) do
      local game, ours = map:Find(kind) or 0, e.raw[key]
      if math.abs(game - ours) > math.max(3, game * 1e-6) then diff[#diff + 1] = key .. " " .. ours .. " instead of " .. game end
    end
    if #diff > 0 then
      bad = bad + 1
      if bad <= 6 then print("  ", id, h.baseId, "star " .. h.star, table.concat(diff, ", ")) end
    end
  end
  print((bad == 0 and "ok   " or "FAIL ") .. what .. (bad > 0 and ": " .. bad .. " heroes differ" or ""))
end
-- the game only loads the potentials of the main team by itself
local ids = {}
for id in pairs(S.heroes) do ids[#ids + 1] = id end
step("potentials", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_GetPotentialListInfo, "heroIdStr", table.concat(ids, ",")) end)
compare("stats after login")
step("core", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_ActivateCore) end)
step("trophy", function() HandlerResonance.SendUpResonanceTrophy(41) end)
step("gem", function() HandlerResonance.SendUpResonanceGem(2, 1) end)
step("league", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_UpLeagueLevel, "camp", 3, "nextLv", S.progress.league[3].lv + 1) end)
frames(120)
compare("stats after raising account bonuses")
local awake = 0
for id, h in pairs(S.heroes) do
  local base = ConfigMgr.Get(ConfigData.BaseHero):GetById(h.baseId)
  if base.quality >= 8 and awake < 8 then awake = awake + 1 A.awaken(h, 3, awake % 2 + 1) end
end
step("awakening", function() A.markDirty() A.refreshHeroes() end)       -- as the page does it
frames(240)
step("potentials again", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_GetPotentialListInfo, "heroIdStr", table.concat(ids, ",")) end)
compare("stats with " .. awake .. " awakened heroes")
-- the vehicle: the game works its numbers out on the vehicle page and complains when the server's differ
local function vehicle(what)
  local mine, data = A.carrierRecord(), DataMgr.Get(CarrierData):GetEntityByBaseId()
  local fine, values = pcall(CarrierModel.GetCarrierAttr_ValueForThree)
  local power = CarrierModel.GetCarrier_Power()
  local good = fine and math.abs(power - data:Power()) <= 5 and math.abs(values[ATTR_TYPE.Atk] - data:Atk()) <= 5
    and math.abs(values[ATTR_TYPE.Hp] - data:Hp()) <= 5 and math.abs(values[ATTR_TYPE.Def] - data:Def()) <= 5
  print((good and "ok   " or "FAIL ") .. what .. (good and "" or ": server " .. data:Power() .. " atk " .. data:Atk() .. ", game " .. power .. " atk " .. tostring(fine and values[ATTR_TYPE.Atk]) .. " (record now " .. mine.power .. ")"))
end
vehicle("vehicle stats")
local before = os.clock()
for _ = 1, 20 do for _, h in pairs(S.heroes) do A.heroRecord(h) end end
print(string.format("one hero record takes %.2f ms", (os.clock() - before) / 600 * 1000))
report("stats")
