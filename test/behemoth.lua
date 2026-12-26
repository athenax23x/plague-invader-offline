-- Titan Behemoths: owning, raising, choosing skills, their place in the teams, the factory, and the vehicle of every team.
dofile("crawl.lua")
-- as if the shops did not sell the goods of the packs: the pack window is tried as well
package.loaded["Offline/Server"].Api.inShops = function() return false end
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    S.items[329], S.items[330] = 40, 40
end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local model, titans = TiTanMonsterModel, DataMgr.Get(TiTanMonsterData)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function call(name, ...) HandlerServer.SendClientCall(netEventIDs[name], ...) frames(3) end
local SKY, ONE = BattleType.ESkyArena, BattleType.EForever

local first = titans:GetBigMonsterEntity(2002)
check("the first one is a gift", first and first:Own() and first:Star() == 1, first and first:Star())
check("the others are not owned", not titans:GetBigMonsterEntity(2001):Own() and not titans:GetBigMonsterEntity(2003):Own())
check("it stands behind the main team", model.GetCarrierMonsterFormationInfo(ONE, 1) == 2002, model.GetCarrierMonsterFormationInfo(ONE, 1))
check("it has stats", first:Hp() > 0 and first:Atk() > 0 and first:Power() > 0, first:Power())
-- the game loads a 3D scene first and hands it to the page
step("open the page", function()
    local infos = model.GetAllShowMonster()
    open("WndCarrierMonsterMain", { MonsterInfos = infos, SceneMonsterParent = {}, curMonsterScene = {},
        ObjModel_Item = {}, select_monster_id = 2002 })
    check("the page lists all three", #infos == 3, #infos)
end)

step("get two more", function() api.grant({ { a = 500001, b = 1 }, { a = 500003, b = 5 } }) frames(3) end)
check("both joined", titans:GetBigMonsterEntity(2001):Own() and titans:GetBigMonsterEntity(2003):Own())
check("extra copies are kept for stars", BagModel.GetHaveNum(500003) == 4 and BagModel.GetHaveNum(500001) == 0, BagModel.GetHaveNum(500003))

local power = titans:GetBigMonsterEntity(2003):Power()
step("raise a star", function() HandlerTiTanMonster.SendCarrierMonsterUpgradeStar(2003) frames(3) end)
local third = titans:GetBigMonsterEntity(2003)
check("a star for one copy", third:Star() == 2 and BagModel.GetHaveNum(500003) == 3, third:Star())
check("it got stronger", third:Power() > power, third:Power())
check("client and server count the same power", math.abs(third:Power() - third:ServerPower()) <= 1, third:ServerPower())
step("without copies", function() HandlerTiTanMonster.SendCarrierMonsterUpgradeStar(2001) frames(3) end)
check("no star without a copy", titans:GetBigMonsterEntity(2001):Star() == 1)
step("not owned", function() call("ProtoID_CarrierMonsterUpgradeStar", "monsterId", 999) end)

-- the Fairy Lamp strengthens the Behemoth itself: 2 % of its own life and attack at 20 stars. It strengthens the heroes
-- too, and a Behemoth takes a part of theirs, so the same moment is looked at with and without the part for Behemoths.
step("Fairy Lamp", function()
    local function now() HandlerTiTanMonster.SendGetAllMonsterInfo() frames(3) return third:Hp(), third:Atk() end
    S.misc.treasure[12009] = 20
    api.refreshBuffs()
    local hp, atk = now()
    HandlerTiTanMonster.SendCarrierMonsterUpgradeStar(2003) frames(3)
    check("client and server count the same power with it", math.abs(third:Power() - third:ServerPower()) <= 1, third:ServerPower())
    S.behemoth.own[2003].star, S.behemoth.own[2003].count = 2, 3
    local all = api.buffParts
    api.buffParts = function()
        local out = {}
        for _, r in ipairs(all()) do if api.cfg("BaseBuffPart", r.id).type ~= BUFFPART_TYPE.carrier_monster_2 then out[#out + 1] = r end end
        return out
    end
    local hp0, atk0 = now()
    api.buffParts = all
    local own = api.cfg("BaseAttr", model.GetMonsterAttrId(2003, 2))
    local life, attack = own.hp * (1 + own.hpR / 10000) * 0.02, own.atk * (1 + own.atkR / 10000) * 0.02
    check("a collectible for Behemoths strengthens them", math.abs(hp - hp0 - life) <= 1 and math.abs(atk - atk0 - attack) <= 1,
        hp - hp0 .. " for " .. life .. ", " .. atk - atk0 .. " for " .. attack)
    S.misc.treasure[12009] = nil
    api.refreshBuffs()
end)
S.behemoth.own[2003].star, S.behemoth.own[2003].count = 199, 2000
local opened
local hear = function(list) opened = list end
WindEvent.AddListener(HandlerTiTanMonster.WND_EVENT_MONSTER_UPGRADE_STAR, hear)
step("star 200", function() HandlerTiTanMonster.SendCarrierMonsterUpgradeStar(2003) frames(3) end)
WindEvent.RemoveListener(HandlerTiTanMonster.WND_EVENT_MONSTER_UPGRADE_STAR, hear)
check("a skill with a choice opens", opened and opened[1] == 2 and third:GetType12SkillsSort() == 6, third:GetType12SkillsSort())
check("its first choice works", model.GetMonsterSkillType2SelectSkillId(2003, 6, "2003121#2003221#2003321") == 2003121,
    model.GetMonsterSkillType2SelectSkillId(2003, 6, "2003121#2003221#2003321"))
step("another choice", function() HandlerTiTanMonster.SendCarrierMonsterSkillChange(2003, 6, 2) frames(3) end)
check("the choice is kept", model.GetMonsterSkillType2SelectSkillId(2003, 6, "2003121#2003221#2003321") == 2003321,
    model.GetMonsterSkillType2SelectSkillId(2003, 6, "2003121#2003221#2003321"))
step("a choice that does not exist", function() HandlerTiTanMonster.SendCarrierMonsterSkillChange(2003, 6, 3) frames(3) end)
step("a skill that is shut", function() HandlerTiTanMonster.SendCarrierMonsterSkillChange(2003, 8, 1) frames(3) end)
check("nothing else changed", S.behemoth.own[2003].skill["6"] == 2 and S.behemoth.own[2003].skill["8"] == nil)
S.behemoth.own[2003].star = 1000
step("full stars", function() HandlerTiTanMonster.SendCarrierMonsterUpgradeStar(2003) frames(3) end)
check("1000 stars are the end", S.behemoth.own[2003].star == 1000, S.behemoth.own[2003].star)

------------------------------------------------------------ teams
step("main team", function() HandlerTiTanMonster.SendCarrierMonsterFormationSignTeamChange(2003) frames(3) end)
check("the main team changed", model.GetCarrierMonsterFormationInfo(ONE, 1) == 2003, model.GetCarrierMonsterFormationInfo(ONE, 1))
local types = BattleTypeAssociationFormationType[SKY]
step("three teams", function() HandlerTiTanMonster.SendCarrierMonsterFormationChange(SKY, { 1, 2, 3 }, { 2001, 2002, 2003 }, types) frames(3) end)
local function teams(mode) local t = {} for i = 1, 3 do t[i] = model.GetCarrierMonsterFormationInfo(mode, i) end return table.concat(t, " ") end
check("each team has its own", teams(SKY) == "2001 2002 2003", teams(SKY))
step("one of them moves", function() HandlerTiTanMonster.SendCarrierMonsterFormationChange(SKY, { 3 }, { 2001 }, { types[3] }) frames(3) end)
check("nobody stands in two teams", teams(SKY) == "0 2002 2001", teams(SKY))
step("the hive", function() HandlerTiTanMonster.SendCarrierMonsterFormationChange(BattleType.Camp97Tower, { 1, 2, 3 }, { 2003, 2001, 2002 }, {}) frames(3) end)
check("the hive's teams", teams(BattleType.Camp97Tower) == "2003 2001 2002", teams(BattleType.Camp97Tower))
step("a stranger", function() call("ProtoID_SetCarrierMonsterFormation", "battleType", SKY, "formationTypeList", { types[1] }, "titanList", { 9999 }) end)
check("only owned ones", teams(SKY) == "0 2002 2001", teams(SKY))

local evolve = ConfigMgr.Get(ConfigData.BaseCarrierEvolve)
S.carrier.evolveRank = CarrierModel.GetCarrier_GemMaxEvolution()
S.carrier.skins[100002], S.carrier.skins[100003] = { id = 100002, lv = 1, partId = 0, partStatus = 0 }, { id = 100003, lv = 1, partId = 0, partStatus = 0 }
step("vehicles", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_PGRoleCarrierList) frames(3)
    HandlerCarrierFormation.SendCarrierFormationInfo() frames(3) end)
local function skins(mode) local t = {} for i = 1, 3 do t[i] = CarrierFormationModel.GetCarrierFormationSkinInfo(mode, i) end return table.concat(t, " ") end
check("plain vehicles first", skins(SKY):find("100001 100001$") ~= nil, skins(SKY))
step("a vehicle for each team", function() HandlerCarrierFormation.SendCarrierFormationChange(SKY, { 1, 2, 3 }, { 100002, 100001, 100003 }, types) frames(3) end)
check("the teams drive them", skins(SKY) == "100002 100001 100003", skins(SKY))
check("a fight sees them", api.vehicleFor(types[3]).skinId == 100003 and api.vehicleFor(100) == nil)
step("one that is not owned", function() HandlerCarrierFormation.SendCarrierFormationChange(SKY, { 1 }, { 100004 }, { types[1] }) frames(3) end)
check("only owned vehicles", skins(SKY) == "100002 100001 100003", skins(SKY))

------------------------------------------------------------ factory
local factory = DataMgr.Get(MonsterFactoryData)
local function state(kind) return factory:GetRoleRecruitData()[kind] end
check("the factory is empty", state(50101) and state(50101).costNum == 0 and state(50102).costNum == 0)
step("free charge", function() HandlerMonsterFactory.SendMonsterFactroyInjection(5010101, 0) frames(3) end)
check("one a day is free", state(50101).costNum == 1 and state(50101).useFreeTimes == 1 and S.items[329] == 40, state(50101).costNum)
step("free again", function() HandlerMonsterFactory.SendMonsterFactroyInjection(5010101, 0) frames(3) end)
check("but only one", state(50101).costNum == 1, state(50101).costNum)
step("draw too early", function() HandlerMonsterFactory.SendMonsterFactroyDraw(5010101) frames(3) end)
check("no draw before it is full", state(50101).costNum == 1, state(50101).costNum)
step("fill it", function() HandlerMonsterFactory.SendMonsterFactroyInjection(5010101, 50) frames(3) end)
check("it takes only what fits", state(50101).costNum == 5 and S.items[329] == 36, S.items[329])
local function owned() local n = 0 for i = 1, 3 do n = n + (S.items[510000 + i] or 0) + 50 * S.behemoth.own[2000 + i].count end return n end
local before = owned()
step("draw", function() HandlerMonsterFactory.SendMonsterFactroyDraw(5010101) frames(3) end)
check("four prizes", owned() - before >= 40 and state(50101).costNum == 0, owned() - before)
before = owned()
step("the big one", function()
    HandlerMonsterFactory.SendMonsterFactroyInjection(5010201, 5) frames(3)
    HandlerMonsterFactory.SendMonsterFactroyDraw(5010201) frames(3)
end)
check("nine prizes", owned() - before >= 90 and S.items[330] == 35, owned() - before)
UIWindManage.HideWind("WndRewardMultipleUse")
step("shards into one", function()
    S.items[510001] = 100
    local copies = S.behemoth.own[2001].count
    HandlerBag.SendUseGift(10510001, 100) frames(3)
    check("50 shards make a behemoth", S.behemoth.own[2001].count == copies + 2 and (S.items[510001] or 0) == 0, S.behemoth.own[2001].count - copies)
end)
step("weekly packs", function() HandlerJumpTo:JumpFunction("All#WndDirectPurchaseLocal#60") frames(5) end)
check("the factory's packs open", shown.WndDirectPurchaseLocal ~= nil)
report("behemoth")
