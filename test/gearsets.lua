-- the merge screen, set gear, ascending, watch skills, toys and resets, as the game's own screens use them

dofile("lib.lua")
dofile("world.lua")
login()
local Server = package.loaded["Offline/Server"]
local S, A = Server.Data(), Server.Api
local ed, bag = DataMgr.Get(EquipData), DataMgr.Get(BagData)
local heroId = next(S.heroes)
local function hero() return DataMgr.Get(HeroData):GetHeroEntityById(heroId) end
local function check(name, good) print((good and "ok   " or "FAIL ") .. name) end
local function cfgKind(id) return ConfigMgr.Get(ConfigData.BaseSkills):GetById(id).ringType end
local function n(t) local c = 0 for _ in pairs(t) do c = c + 1 end return c end

-- stacks and merging
A.grant({ { a = 1102100, b = 7 }, { a = 1112300, b = 4 }, { a = 35, b = 4 } })
frames(5)
local low = ConfigMgr.Get(ConfigData.BaseRune):GetById(10102)
local count, _, _, have = EquipModel.CheckEquipCanMerge(low)
check("the merge screen sees seven pieces and offers two merges", have == 7 and count == 2)
local list = EquipModel.GetOneKeyMergeList(ITEM_QUALITY.Rainbow1 or 14)
check("one-key merge lists something", #list > 0)
local stack = ed:GetMergeRuneEntityByBaseId(10101)
step("merge from the screen", function() HandlerEquip.SendEquipUpLv("", "", tostring(stack:Id()), "2") end)
check("one piece left, two better ones", ed:GetMergeRuneEntityByBaseId(10101):Count() == 1 and ed:GetMergeRuneEntityByBaseId(10102):Count() == 2)
local top = ed:GetMergeRuneEntityByBaseId(10116)
step("merge rainbow into set gear", function() HandlerEquip.SendEquipUpLv("", "", tostring(top:Id()), "4") end)
local sets = 0
for _, g in pairs(S.gear.rune) do if g.setId > 0 then sets = sets + 1 end end
check("four random set pieces", sets == 4 and not ed:GetMergeRuneEntityByBaseId(10116))
check("carbon fibre was used", BagModel.GetHaveNum(35) == 0)

-- wearing from a stack and taking off again
step("wear", function() HandlerRune.SendRuneDress(ed:GetMergeRuneEntityByBaseId(10102):Id(), heroId, 1) end)
check("one on the hero, one in the bag", ed:GetRuneEntityById(hero():Equip(1)):Count() == 1 and ed:GetMergeRuneEntityByBaseId(10102):Count() == 1)
step("take off", function() HandlerRune.SendRuneTakeOff(hero():Equip(1)) end)
check("back on the stack", hero():Equip(1) == 0 and ed:GetMergeRuneEntityByBaseId(10102):Count() == 2)

-- a whole set, refining, ascending
A.grant({ { a = 1114001, b = 3 }, { a = 1214001, b = 1 }, { a = 1314001, b = 1 }, { a = 1414001, b = 1 }, { a = 13, b = 100000 }, { a = 250, b = 3 } })
frames(5)
local first
for id, g in pairs(S.gear.rune) do if g.setId == 10101 and (not first or id < first) then first = id end end
step("wear the set", function()
    local ids = {}
    for id, g in pairs(S.gear.rune) do if (g.setId > 20000 and g.setId % 100 == 1) or id == first then ids[#ids + 1] = id end end
    HandlerRune.SendRuneDressOneKeyNew(heroId, table.concat(ids, ","))
end)
check("four set pieces worn", hero():Equip(1) == first and hero():Equip(2) > 0 and hero():Equip(3) > 0 and hero():Equip(4) > 0)
local skills = table.concat(A.gearSkills(heroId), ",")
check("set skills reach the fight", skills:find("5300") and skills:find("5301"))
local atk = hero().raw.atk
step("refine one step", function() HandlerRune.SendRuneRefine(first) end)
step("refine to the next level", function() HandlerRune.SendRuneRefineNext(first) end)
check("refined to level 1", S.gear.rune[first].star == 1 and S.gear.rune[first].starExp == 50)
for _ = 1, 8 do step("refine on", function() HandlerRune.SendRuneRefineNext(first) end) end
check("refining stops at the limit of the star", S.gear.rune[first].star == 5)
check("refining gives attack or life", hero().raw.atk > atk or hero().raw.hp > 0)
local card
for _, e in pairs(bag:GetEntityLiseByBaseId(250)) do card = e:Id() end
local spare
for id, g in pairs(S.gear.rune) do if g.setId == 10101 and g.heroId == 0 then spare = id end end
step("ascend with a piece", function() HandlerRune.SendRuneUpStar(tostring(first), tostring(spare), "") end)
step("ascend with cards", function() HandlerRune.SendRuneUpStar(tostring(first), "", card .. "," .. card) end)
check("two set stars, one card left", ed:GetRuneEntityById(first):SetStar() == 2 and BagModel.GetHaveNum(250) == 1)
step("ascend without material", function() HandlerRune.SendRuneUpStar(tostring(first), "", "") end)
check("nothing happens without material", S.gear.rune[first].setStar == 2)
local shows = {}
for _, m in ipairs(ed:GetRuneEntityById(first):GetRefineCostMaterial()) do shows[#shows + 1] = m.id .. "x" .. m.num end
table.sort(shows)
check("the reset screen lists one piece and two cards", table.concat(shows, " ") == "1114001x1 250x2" )
local before = n(S.gear.rune)
step("reset the piece", function() HandlerRune.SendRuneRebirth(first) end)
check("the piece, the cards and the parts come back", n(S.gear.rune) == before + 1 and BagModel.GetHaveNum(250) == 3 and S.gear.rune[first].setStar == 0)

-- watches
A.grant({ { a = 1502000, b = 1 }, { a = 1510000 + 0, b = 0 }, { a = 46, b = 5000 }, { a = 51, b = 40 } })
frames(5)
local ring
for id, g in pairs(S.gear.equip) do ring = id end
S.gear.equip[ring].quality = 3
S.gear.equip[ring].skills = nil
HandlerEquip.SendGetAllEquip() frames(5)
check("a purple watch carries two skills", #ed:GetRingEntityById(ring):GetSkillList() == 2)
step("wear the watch", function() HandlerEquip.SendEquipDress(ring, heroId, 5) end)
local old = table.concat(ed:GetRingEntityById(ring):GetSkillList(), ",")
step("recast", function() HandlerEquip.SendRingRefineSkill(ring) end)
local fresh = table.concat(ed:GetRingEntityById(ring):GetLastSkillList(), ",")
check("recasting offers two skills and keeps the old ones", #ed:GetRingEntityById(ring):GetLastSkillList() == 2 and table.concat(ed:GetRingEntityById(ring):GetSkillList(), ",") == old)
check("recasting costs potions and gives a crystal", BagModel.GetHaveNum(46) == 4750 and BagModel.GetHaveNum(51) == 41)
step("take the new skills", function() HandlerEquip.SendRingRefineSkillReplace(ring, heroId) end)
check("new skills taken", table.concat(ed:GetRingEntityById(ring):GetSkillList(), ",") == fresh and #ed:GetRingEntityById(ring):GetLastSkillList() == 0)
local mine, want = ed:GetRingEntityById(ring):GetSkillList()
for _, id in pairs(EquipModel.GetSkillList(2)) do
    if id ~= mine[1] and id ~= mine[2] and cfgKind(id) ~= cfgKind(mine[2]) then want = id end
end
step("choose a skill", function() HandlerEquip.SendRingRefineSkillChange(ring, want, 0) end)
check("chosen skill in the first slot, for free", ed:GetRingEntityById(ring):GetSkillList()[1] == want and BagModel.GetHaveNum(51) == 41)
check("watch skills reach the fight", table.concat(A.gearSkills(heroId), ","):find(tostring(want)))

-- toys
A.grant({ { a = 3006010, b = 4 } })
frames(5)
local td = DataMgr.Get(ToyData)
local toy = td:Get_ToyEntity_ByToyId(6001)
check("toys stack", toy:Count() == 4)
step("wear a toy", function() HandlerToy.SendToyWear(toy:Id(), heroId) end)
local worn = hero():Equip(ToyModel.PosIndex)
check("one toy on the hero, three left", worn > 0 and td:Get_ToyEntity_ById(worn):Count() == 1 and td:Get_ToyEntity_ById(toy:Id()):Count() == 3)
step("star up the toy", function() HandlerToy.SendToyUpStar(worn, td:Get_ToyEntity_ById(worn):Get_MySelf_Idle():Id()) end)
check("toy star 1, two left", td:Get_ToyEntity_ById(worn):Star() == 1 and td:Get_ToyEntity_ById(toy:Id()):Count() == 2)
check("the toy skill reaches the fight", table.concat(A.gearSkills(heroId), ","):find("6602"))
step("toy off", function() HandlerToy.SendToyTakeOff(worn) end)
step("reset the toy", function() HandlerToy.SendRebirthToy(worn) end)
check("four toys again", td:Get_ToyEntity_ById(toy:Id()):Count() == 4)
step("dismantle", function() HandlerToy.SendBreakToy(toy:Id() .. "#4") end)
check("toys gone", next(S.gear.toy) == nil and td:Get_ToyEntity_ById(toy:Id()) == nil)

-- resets of heroes
S.heroes[heroId].lv = 50
step("reset a hero", function() HandlerHero.SendHeroRebirth(heroId) end)
check("level 1, gear back in the bag", hero():Level() == 1 and hero():Equip(1) == 0 and hero():Equip(5) == 0)
local star = A.addHero(30014)
A.addHero(30014) A.addHero(10002)
local fodder = { star.id + 1, star.id + 2 }
HandlerHero.SendGetHeroList() frames(5)
local function drawn() return DataMgr.Get(HeroData):GetHeroEntityById(star.id) end
local first = drawn():Star()
step("star up", function() HeroModel.oldHeroEntity = drawn() HandlerHero.SendHeroStarUp(star.id, table.concat(fodder, ","), "") end)
local heroes = n(S.heroes)
check("star up remembers what it used", drawn():Star() == first + 1 and drawn():upStarExpend() ~= "")
step("roll back", function() HandlerHero.SendHeroRollBack(star.id) end)
check("first star again, both heroes back", drawn():Star() == first and n(S.heroes) == heroes + 2)
step("dismiss", function() HandlerHero.SendHeroBreak(tostring(S.nextHeroId)) end)
check("one hero less", n(S.heroes) == heroes + 1)

report("gearsets")
