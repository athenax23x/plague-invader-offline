-- Progression of Build 19.3: reforging set armour, the specializations of a role and the signature toys of the heroes the
-- game gave none. The real windows, what a fight does with the numbers, both sides, and older saves.
dofile("crawl.lua")
local TEAM = { 30014, 40002, 10018, 30015, 30018 }          -- tank, assassin, marksman, mage, support
local OLD = 10010                                             -- ascends as far, and had no toy of its own
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 300
    for i, baseId in ipairs(TEAM) do S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 200, lock = 0 } end
    S.heroes[106] = { id = 106, baseId = OLD, star = 13, lv = 200, lock = 0 }
end)
live()
local bench = dofile("bench.lua")
bench.install()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local H, cfg = api.H, api.cfg
api.gearReady()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function entity(id) return DataMgr.Get(HeroData):GetHeroEntityById(id) end
local function piece(id) return DataMgr.Get(EquipData):GetRuneEntityById(id) end
local function near(a, b) return math.abs(a - b) < 0.0005 end
local tips = {}
GlobalFunc.ShowTipWin = function(text) tips[#tips + 1] = tostring(text) end
local PICK = "WndPotentialSkillSelectNew"
local function picker() return UIWindManage.IsShowWind(PICK) and UIWindManage.GetWind(PICK) end
local function cells(window)                                 -- what each row of the open list says
    local out = {}
    for i, option in ipairs(window.data.choice) do
        local cell = CreateMock and CreateMock() or nil
        local kids = {}
        local function kid(name)
            kids[name] = kids[name] or { GetChildAt = function(self) self.first = self.first or {} return self.first end,
                GetChild = function(self, n) self[n] = self[n] or {} return self[n] end }
            return kids[name]
        end
        cell = { GetChild = function(_, name) return kid(name) end, GetController = function() return { SetSelectedIndex = function(_, n) kids.select = n end } end }
        window:OnItemRefresh(i - 1, cell)
        out[i] = { name = kids.name.text, text = kids.des_list.first.title, icon = kids.skillItem.MaskSkill.icon, used = kids.select == 1 and kids.curTip.visible, data = cell.data }
    end
    return out
end
local function tap(window, place) window:OnItemClick({ data = { data = place } }) frames(3) end

---------------------------------------------------------------- specializations: the way in
local function heroPage(id)
    local e = entity(id)
    UIWindManage.ShowWind("WndHeroMain", { heroEntity = e, heroEntityList = { e }, showIndex = 1, showType = COM_HERO_TYPE.Hero })
    frames(5)
    return UIWindManage.GetWind("WndHeroMain")
end
local opened = {}
local show = UIWindManage.ShowWind
UIWindManage.ShowWind = function(name, ...) opened[name] = (opened[name] or 0) + 1 return show(name, ...) end
local bubbles = 0
local popup = UIWindManage.PopupShowWind
UIWindManage.PopupShowWind = function(name, ...) if name == "WndProfessionTips" then bubbles = bubbles + 1 return end return popup(name, ...) end
local page = heroPage(101)
local tapRole = page.btnProfession.onClick
local pressed = {}                                            -- the handler the page gave to the sign of the role
rawset(tapRole, "Set", function(_, fn) pressed[#pressed + 1] = fn end)
page:BindEvent()
opened[PICK] = 0
pressed[#pressed]() frames(3)
local list = picker()
check("the sign of the role opens the game's list, once", list and opened[PICK] == 1 and bubbles == 0, opened[PICK])
local rows = list and cells(list) or {}
check("with nothing chosen and two ways", #rows == 3 and rows[1].used and not rows[2].used and not rows[3].used, #rows)
check("each with a picture, a gain and a price", rows[2] and rows[2].icon:find("^tex://") and rows[2].text:find("%+") and rows[2].text:find("%-"), rows[2] and rows[2].text)
print("note", rows[2] and rows[2].name, rows[2] and rows[2].text)
local before = entity(101).raw.power
tap(list, 2)
check("a tap takes it", S.heroes[101].spec == 1 and cells(list)[2].used and not cells(list)[1].used, S.heroes[101].spec)
tap(list, 3)
check("another replaces it", S.heroes[101].spec == 2, S.heroes[101].spec)
tap(list, 1)
check("and the first takes it off", S.heroes[101].spec == nil, S.heroes[101].spec)
list.data.pick(2)
S.heroes[101], page.kept = nil, S.heroes[101]
check("a hero that is gone takes none", list.data.pick(3) == false)
S.heroes[101] = page.kept
S.heroes[101].spec = nil
UIWindManage.HideWind(PICK) frames(3)
check("the strength shown is the same", api.heroRecord(S.heroes[101]).power == before, api.heroRecord(S.heroes[101]).power .. " " .. before)
page.showType = -1
pressed[#pressed]() frames(3)
check("on the page of a hero that is not owned it still tells the role", bubbles == 1 and not picker(), bubbles)
UIWindManage.HideWind("WndHeroMain") frames(3)
UIWindManage.PopupShowWind = popup

---------------------------------------------------------------- the game's own use of the list is untouched
local pot
for i = 1, ConfigMgr.Get(ConfigData.BasePotential):GetCount() do
    local r = ConfigMgr.Get(ConfigData.BasePotential):GetByIndex(i)
    if r.heroid == 10014 and tostring(r.skills):find("#") then pot = r.skills break end
end
UIWindManage.ShowWind(PICK, { curSkillLv = 0, curTickSkillId = 0, skillCfgs = { pot }, potentialID = 1 }) frames(3)
check("talents still show in it", picker() and picker().skillCfgs and #picker().skillCfgs == 3, picker() and picker().skillCfgs and #picker().skillCfgs)
UIWindManage.HideWind(PICK) frames(3)

---------------------------------------------------------------- specializations in a fight
local places = {}
for pos = 1, 5 do places[pos] = (100 + pos) .. "," .. pos .. ";" end
S.formations[100].heroListStr = table.concat(places)
S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = table.concat(places) }
local sent
Event.AddListener("ProtoID_GoToBattle", function(_, result) sent = result end)
local rivals = api.botTeams(1, 0)
rivals[1].skin, rivals[1].titan = nil, nil
local PARAM = { finalDamage = "damageAddition", finalImmuneDamage = "damageReduction", critOffset = "critCorrect", dodgeOffset = "missCorrect",
    recoveryRate = "cureAdditionBase", atkErpct = "addAngerAddPercent" }
local function attrs(side)
    sent = nil
    math.randomseed(1)
    bench.reset()
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = rivals, share = 1 })
    frames(20)
    local out = {}
    for _, u in ipairs(sent.battleHeros) do if u.side == side and u.objType == 1 then out[u.clientPos] = u end end
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
    return out
end
local plain = attrs(1)
for way = 1, 2 do
    for i = 1, 5 do S.heroes[100 + i].spec = way end
    local with = attrs(1)
    for i, baseId in ipairs(TEAM) do
        local role = cfg("BaseHero", baseId).profession
        local spec, good, got = api.SPECS[role][way], with[i].spec == way, {}
        for name, value in pairs(spec.stats) do
            local more = (with[i].attrInfo[name] or 0) - (plain[i].attrInfo[name] or 0)
            got[#got + 1] = name .. "=" .. more
            good = good and more == value and PARAM[name] ~= nil
        end
        good = good and with[i].attrInfo.hp == plain[i].attrInfo.hp and with[i].attrInfo.atk == plain[i].attrInfo.atk
        check(spec.name .. " goes into the fight with its gain and its price", good, table.concat(got, " "))
    end
end
for i = 1, 5 do S.heroes[100 + i].spec = nil end

-- what the engine makes of them: the same blow between two heroes, with and without
require("Battle/Utility/BattleAlgorithmUtility")
local BFA = BattleAlgorithmUtility
local function blow(gave, took)
    return -BFA:GetPhysicalDamage(-1000, 0, 0, 0, 0, 0, 0, (gave or 0) / 10000, (took or 0) / 10000, 0, 0, 0, 0, 0)
end
local rival = blow()
check("a tenth more or less damage, given and taken, with no gear at all",
    near(blow(1000) / rival, 1.1) and near(blow(-1000) / rival, 0.9) and near(blow(0, 1000) / rival, 0.9) and near(blow(0, -1000) / rival, 1.1), blow(-1000) / rival)
local cure = function(v) return BFA:GetCureHp(1000, v / 10000, 0, 0) end
check("healing goes up and down", cure(2000) > cure(0) and cure(-2000) < cure(0), cure(-2000))

---------------------------------------------------------------- and how the hero moves
local brain = api.brain
local function roleIn(spec, profession, reach)
    local unit = { _monsterInfo = { _profession = profession, _heroAttrEntity = { raw = { spec = spec } } }, _basePos = { x = 0, z = 0 },
        SymbioticTag = function() return false end, GetParam = function(_, k) return ({ radius = 0.3, maxHp = 100, def = 0, hp = 100 })[k] or 0 end,
        GetCamp = function() return 1 end, GetSkillMgr = function() return { GetNormalRadius = function() return reach end } end }
    return unit
end
local function rolesOf(...)
    local units = { ... }
    brain.scout(units)
    local out = {}
    for i, u in ipairs(units) do out[i] = brain.mind[u].role end
    brain.scout({})
    return table.concat(out, " ")
end
check("without one everybody has the role of before", rolesOf(roleIn(nil, 1, 1), roleIn(nil, 2, 8), roleIn(nil, 3, 1), roleIn(nil, 4, 8), roleIn(nil, 5, 8)) == "tank marksman assassin support mage")
check("the second ways", rolesOf(roleIn(2, 1, 1), roleIn(2, 2, 8), roleIn(2, 3, 1), roleIn(2, 4, 8), roleIn(2, 5, 8)) == "fighter marksman fighter mage mage",
    rolesOf(roleIn(2, 1, 1), roleIn(2, 2, 8), roleIn(2, 3, 1), roleIn(2, 4, 8), roleIn(2, 5, 8)))
check("of two tanks the one made to guard does", rolesOf(roleIn(nil, 1, 1), roleIn(1, 1, 1)) == "fighter tank" and rolesOf(roleIn(1, 1, 1), roleIn(nil, 1, 1)) == "tank fighter")
check("an assassin with a long reach goes on as a shooter", rolesOf(roleIn(2, 3, 8)) == "marksman", rolesOf(roleIn(2, 3, 8)))

---------------------------------------------------------------- reforging
local function give(slot, setId, quality, heroId, setStar, refine)
    S.gear.seq = S.gear.seq + 1
    local pool = slot * 100 + (quality == 18 and 2 or 1)
    local g = { id = S.gear.seq, equipId = pool, quality = quality, setId = setId > 0 and pool * 100 + setId or 0, setStar = setStar or 0, star = refine or 0, starExp = 0,
        heroId = heroId, count = 1 }
    S.gear.rune[g.id] = g
    return g
end
local worn = { give(1, 11, 18, 101, 3, 10), give(2, 11, 18, 101), give(3, 11, 18, 101), give(4, 11, 18, 101) }
local spare, lower, sixth = give(1, 12, 18, 0), give(2, 3, 17, 0), give(1, 16, 18, 0)
H.ProtoID_GetAllRune({}) api.refreshHeroes() frames(20)
check("five forms for a piece of either colour", #api.reforms(worn[1].setId) == 5 and #api.reforms(lower.setId) == 5 and #api.reforms(sixth.setId) == 5 and #api.reforms(0) == 0,
    #api.reforms(worn[1].setId))
local main, gifts = true, {}
for _, form in ipairs(api.reforms(worn[1].setId)) do
    main = main and form.equipPool == 102 and form.setType == 18
    gifts[form.profession] = true
end
check("one for every role, of the same place and colour", main and gifts[1] and gifts[2] and gifts[3] and gifts[4] and gifts[5])

UIWindManage.ShowWind("WndEquipGrowUp", { equipEntity = piece(worn[1].id), heroEntity = entity(101) }) frames(5)
local grow = UIWindManage.GetWind("WndEquipGrowUp")
-- the menu itself is a component the simulator does not build: the game's own class around an empty list
local menu = setmetatable({ List_MenuList = { ScrollToView = function() end }, MenuInfo = {}, MenuWind = {} }, { __index = ComTabSelectedMenu })
local drawn = grow.List_Menu
rawset(grow, "List_Menu", menu)
grow:InitMenu()
check("a third entry in the menu of the piece", menu.MenuInfo and #menu.MenuInfo == 3 and menu.MenuInfo[3].iTag == "reforge", menu.MenuInfo and #menu.MenuInfo)
local tab = grow.curHeroTab
opened[PICK] = 0
menu:SelectByIndex(3) frames(3)
list = picker()
check("it opens the list once and leaves the page where it was", list and opened[PICK] == 1 and grow.curHeroTab == tab and menu.SelectItemID ~= 3, opened[PICK])
rows = list and cells(list) or {}
check("five rows, the piece's own form marked", #rows == 5 and rows[1].used and not rows[2].used, #rows)
local ROLE = {}
for i, form in ipairs(api.reforms(worn[1].setId)) do ROLE[form.profession] = i end

local function strength(id)
    frames(5)
    local e = entity(id)
    local map = AttrModel.GetAttrByHeroEntity(e)
    return { hp = e.raw.hp, atk = e.raw.atk, power = e.raw.power, same = math.abs((map:Find(ATTR_TYPE.Atk) or 0) - e.raw.atk) <= 3
        and math.abs((map:Find(ATTR_TYPE.Power) or 0) - e.raw.power) <= math.max(3, e.raw.power * 1e-6) }
end
local own, ownPiece = strength(101), piece(worn[1].id):GetClinePower("Value")
tap(list, ROLE[3])
local forged, map = strength(101), piece(worn[1].id):GetClinePower("Value")
check("the piece keeps its set, stars and refining", worn[1].setId == 10211 and worn[1].setStar == 3 and worn[1].star == 10 and worn[1].reforge == 10212, worn[1].reforge)
check("its page shows the other stat instead of its own", (map:Find(ATTR_TYPE.Crit) or 0) > (ownPiece:Find(ATTR_TYPE.Crit) or 0)
    and (map:Find(ATTR_TYPE.Atk_Less) or 0) < (ownPiece:Find(ATTR_TYPE.Atk_Less) or 0), map:Find(ATTR_TYPE.Atk_Less))
check("with the attack that goes with it", forged.atk - own.atk == 51756 - 44510 or forged.atk > own.atk, forged.atk - own.atk)
check("the hero is as strong as the game works out", own.same and forged.same, forged.power)
check("the list marks it", cells(list)[ROLE[3]].used and not cells(list)[1].used)
print("note", rows[ROLE[1]].name, rows[ROLE[1]].text) print("note", rows[ROLE[3]].name, rows[ROLE[3]].text)
local withSet = table.concat(api.gearSkills(101), ",")
tap(list, ROLE[1])
local back = strength(101)
check("and back again, to the same numbers", worn[1].reforge == nil and back.power == own.power and back.atk == own.atk, back.power - own.power)
check("the effects of the set were never lost", table.concat(api.gearSkills(101), ",") == withSet, withSet)
rawset(grow, "List_Menu", drawn)
UIWindManage.HideWind(PICK) UIWindManage.HideWind("WndEquipGrowUp") frames(3)

local common = give(1, 0, 5, 0)
common.equipId = 101
check("nothing for a piece without a set, a wrong form or no piece", not api.reforge(common.id, 10211) and not api.reforge(worn[1].id, 20211)
    and not api.reforge(worn[1].id, 10101) and not api.reforge(-1, 10211) and worn[1].reforge == nil and common.reforge == nil)
api.reforge(spare.id, 10215) frames(3)
local alike = give(1, 12, 18, 0)
H.ProtoID_GetAllRune({}) frames(5)
check("lists do not mix it up with one that is alike", piece(spare.id):GetClinePower("Power", true) == piece(spare.id):GetClinePower("Power")
    and piece(alike.id):GetClinePower("Power", true) == piece(alike.id):GetClinePower("Power")
    and piece(spare.id):GetClinePower("Power", true) ~= piece(alike.id):GetClinePower("Power", true), piece(spare.id):GetClinePower("Power", true))
local tank = attrs(1)[1].attrInfo
for i = 1, 4 do api.reforge(worn[i].id, worn[i].equipId * 100 + 14) end
frames(5)
local fought = attrs(1)[1].attrInfo
check("a tank in the form of firepower hits harder in a fight and bears less", fought.pDamageAdd - tank.pDamageAdd == 1200
    and fought.pDamageReduce - tank.pDamageReduce == -1200, fought.pDamageAdd - tank.pDamageAdd .. " " .. fought.pDamageReduce - tank.pDamageReduce)

---------------------------------------------------------------- signature toys
local TOY_ITEM, TOY = 3111100, 110110
local count, whole, had = 0, true, {}
for i = 1, ConfigMgr.Get(ConfigData.BaseToy):GetCount() do had[ConfigMgr.Get(ConfigData.BaseToy):GetByIndex(i).exclusiveHeroId] = true end
for _, one in ipairs(api.SIGNATURE) do
    local item, toy, top = cfg("BaseItem", one.item), cfg("BaseToy", one.toy), cfg("BaseToyStar", one.toy * 100 + 15)
    local fine = item and toy and top and item.name == one.name and item.type == ITEM_TYPE.Toy and item.effectValue1 == one.toy and toy.toyItem == one.item
        and toy.exclusiveHeroId == one.hero and top.toyId == one.toy and not cfg("BaseToyStar", one.toy * 100 + 16) and cfg("BaseSkills", top.skillId)
        and cfg("BaseSkills", top.extraSkillId) and cfg("BaseAttr", top.extraAttr) and not had[one.hero]
    if not fine then whole = false print("note", one.name) end
    count = count + 1
end
check("thirteen toys, whole, for heroes that had none", whole and count == 13, count)
local missing = 0
for i = 1, ConfigMgr.Get(ConfigData.BaseHero):GetCount() do
    local r = ConfigMgr.Get(ConfigData.BaseHero):GetByIndex(i)
    local mine = had[r.id]
    for _, one in ipairs(api.SIGNATURE) do mine = mine or one.hero == r.id end
    if r.officialHero == 1 and r.maxStar >= 13 and not mine then missing = missing + 1 print("note", r.id, r.name) end
end
check("every hero that ascends to 13 has one now", missing == 0, missing)
local sold = 0
for _, row in ipairs(api.eventShops[403]) do for _, one in ipairs(api.SIGNATURE) do if row.itemID == one.item then sold = sold + 1 end end end
check("all are sold with the other event toys", sold == 13, sold)
api.grant({ { a = TOY_ITEM, b = 1 } }) frames(3)
local mine
for _, g in pairs(S.gear.toy) do if g.toyId == TOY then mine = g end end
check("one arrives in the bag", mine ~= nil)
local bare = strength(106)
H.ProtoID_ToyWear({ id = mine.id, heroId = 106 }) frames(5)
local function has(id, skill) for _, s in ipairs(api.gearSkills(id)) do if s == skill then return true end end return false end
local first = cfg("BaseToyStar", TOY * 100)
check("its hero gets the stronger effect", has(106, first.extraSkillId) and not has(106, first.skillId))
local dressed = strength(106)
check("and strength, as the game works it out", dressed.power > bare.power and dressed.same, dressed.power - bare.power)
for _ = 1, 20 do
    local up = api.steppers.toy(mine.id)
    if not up then break end
    up.go() frames(3)
end
check("it can be raised to the top", mine.star == 15 and has(106, cfg("BaseToyStar", TOY * 100 + 15).extraSkillId), mine.star)
local toyEntity = DataMgr.Get(EquipData).GetToyEntityById and DataMgr.Get(EquipData):GetToyEntityById(mine.id)
UIWindManage.ShowWind("WndToyLook", { equipEntity = toyEntity, toyEntity = toyEntity, heroEntity = entity(106), equipType = 7 }) frames(5)
UIWindManage.HideWind("WndToyLook") frames(3)
H.ProtoID_ToyWear({ id = mine.id, heroId = 105 }) frames(5)
check("on another hero only the common effect", has(105, cfg("BaseToyStar", TOY * 100 + 15).skillId) and not has(105, cfg("BaseToyStar", TOY * 100 + 15).extraSkillId))

---------------------------------------------------------------- the opponents have all of it
local ways, reforged, dressedUp = { [0] = 0, 0, 0 }, 0, 0
for bot = 1, 60 do
    for _, m in ipairs(api.botTeams(bot, 0)[1]) do
        ways[m.hero.spec or 0] = ways[m.hero.spec or 0] + 1
        if (m.total.special.spec or 0) == m.hero.spec and m.hero.spec > 0 then dressedUp = dressedUp + 1 end
        for _, g in ipairs(m.gear and m.gear.rune or {}) do if g.reforge then reforged = reforged + 1 break end end
    end
end
check("some have none, some either way", ways[0] > 60 and ways[1] > 60 and ways[2] > 60, ways[0] .. "/" .. ways[1] .. "/" .. ways[2])
check("and they fight with it", dressedUp == ways[1] + ways[2], dressedUp)
local a, b = api.botTeams(7, 0)[1], api.botTeams(7, 0)[1]
check("the same opponent comes the same way again", a[1].hero.spec == b[1].hero.spec and a[1].record.power == b[1].record.power)

---------------------------------------------------------------- the tables loaded anew, and an older save
check("a save from before has nothing of this", S.heroes[102].spec == nil and lower.reforge == nil)
api.signatureToys() api.signatureToys()
check("adding the toys again changes nothing", cfg("BaseToyStar", TOY * 100 + 15).toyId == TOY and cfg("BaseItem", TOY_ITEM).name == api.SIGNATURE[1].name)

---------------------------------------------------------------- the file: a build from before must not find a toy it does not know
local Save = require("Offline/Save")
local mineAgain = S.gear.toy[mine.id]
check("it is written", Save.Write(S) == true)
check("writing leaves the toys where they are", S.gear.toy[mine.id] == mineAgain and S.signature == nil and mineAgain.heroId == 105)
local function raw()                                          -- as an older build reads it
    local names = io.popen("ls data") local out
    for name in names:lines() do
        local f = io.open("data/" .. name, "rb")
        local chunk = f and loadstring("return " .. f:read("*a"))
        local fine, t = pcall(chunk or error)
        if f then f:close() end
        if fine and type(t) == "table" and t.heroes and t.gear and (not out or name:find("save")) and not name:find("bak") then out = t end
    end
    return out
end
local seen, strange = raw(), 0
for _, g in pairs(seen and seen.gear.toy or {}) do if g.toyId == TOY then strange = strange + 1 end end
check("an older build finds none of them among its toys, but they are kept", seen and strange == 0 and seen.signature and seen.signature[mine.id].star == 15, strange)
local again = Save.Load()
check("this one has them back", again.gear.toy[mine.id] and again.gear.toy[mine.id].star == 15 and again.gear.toy[mine.id].heroId == 105 and again.signature == nil)
S.gear.toy[5] = { id = 5, toyId = 12001, star = 0, heroId = 105, count = 1 }        -- the older build dressed the hero anew
mine.heroId = 0
Save.Write(S)
S.gear.toy[5].heroId, mine.heroId = 105, 105
Save.Write(S)
again = Save.Load()
check("of two toys on one hero the common one stays", again.gear.toy[5].heroId == 105 and again.gear.toy[mine.id].heroId == 0)
