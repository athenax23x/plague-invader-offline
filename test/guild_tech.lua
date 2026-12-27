-- Guild Tech without a guild (system 72): the way in, levels and their limits, skills, materials in the shop, the
-- strength it gives, an older save, and what the skills do in the client's own engine, for the player and for the opponents.
dofile("crawl.lua")
local TEAM = { 30014, 30018, 10012, 30016, 30015 }          -- one of every class
local CITY, SHOP = BUILD_TYPE and BUILD_TYPE.Guild, 410
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 1, 90
    S.heroes, S.nextHeroId = {}, 300
    for i, baseId in ipairs(TEAM) do S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 9, lv = 150, lock = 0 } end
    S.guildTech = nil                                       -- a save from before this feature
end)
live()
local bench = dofile("bench.lua")
bench.install()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local H, cfg = api.H, api.cfg
api.gearReady()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local ITEMS = { 82, 241, 242, 243, 244, 245, 281, 282, 283, 284, 285 }
local BOOK = { 241, 242, 243, 244, 245 }
local tech = DataMgr.Get(GuildTechData)
local function lv(class) return GuildTechModel.GetGuildTechEntityByProf(class):Lv() end
local function skillLv(class, sort) return GuildTechModel.GetSkillsByProfe(class)[sort]:Lv() end

---------------------------------------------------------------- the way in
check("the system is open", RoleSystemOpenModel.CheckSystemOpenByType(RoleSystemOpenModel.BaseSystemType.GuildTech, false, false))
check("the guild itself stays shut", not RoleSystemOpenModel.CheckSystemOpenByType(RoleSystemOpenModel.BaseSystemType.Guild, false, false))
for _, class in ipairs({ 0, 1, 2, 3, 4, 5 }) do check("an older save starts class " .. class .. " at 0", lv(class) == 0, lv(class)) end
require "UI/MainUI/ComCityMain"
local label = { GetController = function() return { SetSelectedIndex = function(_, i) label_state = i end } end }
step("city labels", function() ComCityMain.AddSystemOpen({ comBuildNameUIMap = { [BUILD_TYPE.Guild] = label }, MainIconList = {} }) end)
check("the building is named after what it opens", label.title == "Guild Tech", label.title)
check("the building has no lock", label_state == 0, label_state)
step("press the Guild building", function() ComCityMain.OnBuildingClick({}, BUILD_TYPE.Guild) frames(5) end)
local w = UIWindManage.GetWind("WndGuildTechMain")
check("it opens Guild Tech", w and UIWindManage.IsShowWind("WndGuildTechMain"))
UIWindManage.CloseWind("WndGuildTechMain")
step("the jump of other pages", function() HandlerJumpTo:JumpFunction("All#WndGuildTechMain") frames(5) end)
check("a jump opens it as well", UIWindManage.IsShowWind("WndGuildTechMain"))

---------------------------------------------------------------- materials
for _, id in ipairs(ITEMS) do
    local row
    for _, r in ipairs(api.eventShops[SHOP] or {}) do if r.itemID == id then row = r end end
    local before = BagModel.GetHaveNum(id)
    if row then ShopModel.ShopBuy(row.id, 2) frames(2) end
    check("item " .. id .. " is sold in a bundle", row and BagModel.GetHaveNum(id) - before == 2 * row.itemNum and row.itemNum >= 10, BagModel.GetHaveNum(id) - before)
    local ways = ItemResourceModel.GetResourceListByItemId(id)
    local way = #ways == 1 and cfg("BaseItemSource", ways[1])
    check("how to get " .. id .. " names the shop", way and way.jump == "All#WndShopMain#410", way and way.jump)
end
step("follow how to get", function() HandlerJumpTo:JumpFunction("All#WndShopMain#410") frames(5) end)
check("it opens that tab", UIWindManage.GetWind("WndShopMain") and UIWindManage.GetWind("WndShopMain").curShopType == SHOP)
UIWindManage.CloseWind("WndShopMain")

---------------------------------------------------------------- levels
local function ask(name, ...)                               -- the answer's code and message
    local code, msg
    local listen = function(c, r) code, msg = c, r and r.msg end
    local event = name == "SendGuildTechLvUp" and "ProtoID_GuildTechUp" or "ProtoID_GuildSkillUp"
    Event.AddListener(event, listen)
    HandlerGuildTech[name](...)
    frames(2)
    Event.RemoveListener(event, listen)
    return code, msg
end
local badges = S.items[82]
local code = ask("SendGuildTechLvUp", 1)
check("one level up", code == 1 and lv(1) == 1 and lv(0) == 0, code)
check("it costs the badges of its row", badges - S.items[82] == tonumber((cfg("BaseGuildSkillUp", 10000).materialCount):match("#(%d+)")), badges - S.items[82])
for _ = 1, 20 do ask("SendGuildTechLvUp", 1) end
local ahead = lv(1)
check("one class cannot run ahead", ahead < 10 and not GuildTechModel.CanProfessionLvUp(1), ahead)
for class = 2, 5 do ask("SendGuildTechLvUp", class) end
check("the general level is the lowest class", lv(0) == 1, lv(0))
S.items[82] = 0
code = ask("SendGuildTechLvUp", 2)
check("without badges nothing happens", code == 0 and lv(2) == 1, code)
S.items[82] = 1000000
for _, bad in ipairs({ 0, 6, -1, 101, "x" }) do
    H.ProtoID_GuildTechUp({ profession = bad })
    H.ProtoID_GuildSkillUp({ profession = bad, skillSort = 1 })
end
for _, bad in ipairs({ 0, 4, -1, 1.5, "x" }) do H.ProtoID_GuildSkillUp({ profession = 1, skillSort = bad }) end
H.ProtoID_GuildTechUp({}) H.ProtoID_GuildSkillUp({})
frames(3)
check("requests that make no sense change nothing", lv(0) == 1 and lv(1) == ahead and skillLv(1, 1) == 0)

---------------------------------------------------------------- skills
code = ask("SendGuildTechSkillLvUp", 2, 3)
check("the third skill waits for level 10", code == 0 and skillLv(2, 3) == 0, code)
local mark = api.steppers.guildTech()
check("the jump names level 50", mark and mark.to == "Lv.50", mark and mark.to)
mark.go() frames(5)
for class = 0, 5 do check("class " .. class .. " is at 50", lv(class) == 50, lv(class)) end
local books = S.items[BOOK[1]]
code = ask("SendGuildTechSkillLvUp", 1, 1)
check("a skill learns its first level", code == 1 and skillLv(1, 1) == 1, code)
check("for the books of its row", books - S.items[241] == cfg("BaseGuildSkills", 10100).materialCount, books - S.items[241])
S.items[241] = 0
code = ask("SendGuildTechSkillLvUp", 1, 2)
check("without books it does not", code == 0 and skillLv(1, 2) == 0, code)

-- the window on every class, with and without something to raise
local function window(what)
    step("window " .. what, function()
        UIWindManage.ShowWind("WndGuildTechMain") frames(10)
        local page = UIWindManage.GetWind("WndGuildTechMain")
        for class = 0, 5 do page:OnBtnProfessionItem({ sender = { iTag = class } }) frames(3) end
        for class = 1, 5 do
            for sort = 1, 3 do
                UIWindManage.ShowWind("WndTechSkillUp", { profession = class, skillSort = sort, skillLv = skillLv(class, sort), isFinalSkill = sort == 3 }) frames(3)
                UIWindManage.CloseWind("WndTechSkillUp")
            end
        end
        UIWindManage.ShowWind("WndTechAttrPreview") frames(3)
        UIWindManage.CloseWind("WndTechAttrPreview")
        UIWindManage.CloseWind("WndGuildTechMain")
    end)
end
window("half way")

---------------------------------------------------------------- strength: what the mod stores is what the game works out
local KEYS = { hp = ATTR_TYPE.Hp, atk = ATTR_TYPE.Atk, def = ATTR_TYPE.Def, power = ATTR_TYPE.Power }
local function strengths(what)
    frames(20)
    local out = {}
    for id = 101, 105 do
        local e = DataMgr.Get(HeroData):GetHeroEntityById(id)
        local map = AttrModel.GetAttrByHeroEntity(e)
        for key, kind in pairs(KEYS) do
            local game, ours = map:Find(kind) or 0, e.raw[key]
            check(what .. ": " .. key .. " of " .. e.raw.baseId .. " as in the game", math.abs(game - ours) <= math.max(3, game * 1e-6), ours .. " not " .. game)
        end
        out[id] = e.raw.power
    end
    return out
end
S.guildTech = nil
H.ProtoID_GuildTechInfo() H.ProtoID_GuildSkillInfo() api.refreshHeroes()
local bare = strengths("nothing raised")
local function raise(level, skill)
    S.guildTech = { lv = {}, skill = {} }
    for class = 1, 5 do S.guildTech.lv[class], S.guildTech.skill[class] = level, { skill, skill, skill } end
    H.ProtoID_GuildTechInfo() H.ProtoID_GuildSkillInfo() api.refreshHeroes()
    frames(5)
end
raise(400, 8)
local full = strengths("everything raised")
for id = 101, 105 do check("hero " .. id .. " is stronger for it", full[id] > bare[id], full[id] - bare[id]) end
check("no jump past the last level", api.steppers.guildTech() == nil)
code = ask("SendGuildTechLvUp", 1)
check("no level past the last", code == 0 and lv(1) == 400, lv(1))
code = ask("SendGuildTechSkillLvUp", 1, 1)
check("no skill level past the last", code == 0 and skillLv(1, 1) == 8, skillLv(1, 1))
window("at the top")

---------------------------------------------------------------- the effects in a fight, both sides
local sent, seen
Event.AddListener("ProtoID_GoToBattle", function(_, result) sent = result end)
local BuffMgr = require "Battle.Logic.Manager.BuffMgr"
local add = BuffMgr.AddBuff
BuffMgr.AddBuff = function(self, buff, ...)
    if seen and buff then
        seen[self._camp] = seen[self._camp] or {}
        seen[self._camp][buff:Bid()] = (seen[self._camp][buff:Bid()] or 0) + 1
    end
    return add(self, buff, ...)
end
local places = {}
for pos = 1, 5 do places[pos] = (100 + pos) .. "," .. pos .. ";" end
S.formations[100].heroListStr = table.concat(places)
S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = table.concat(places) }
local function fight()
    local list = {}
    for pos, baseId in ipairs(TEAM) do
        list[pos] = { hero = { id = 8800000 + pos, baseId = baseId, star = 9, lv = 150, lock = 0 }, pos = pos, gear = { rune = {}, equip = {}, toy = {} } }
    end
    math.randomseed(1)
    bench.reset()
    sent, seen = nil, {}
    api.startBattle(BattleType.ENArena, 10, FORMATION_LOG_TYPE.Attack, { rivals = { api.fighters(list) }, share = 1 })
    frames(20)
    bench.run(BattleType.ENArena, 1 / 30, 4500, function() end)
    Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
    UIWindManage.CloseWind("WndBattleFighting")
    frames(3)
    local got = seen
    seen = nil
    return got
end
local function attrs()
    local out = { {}, {} }
    for _, u in ipairs(sent.battleHeros) do if u.objType == 1 then out[u.side][u.clientPos] = u.attrInfo end end
    return out
end
raise(400, 0)
fight()
local before = attrs()
raise(400, 8)
local got = fight()
local after = attrs()
for side = 1, 2 do
    for pos = 1, 5 do
        local a, b = after[side][pos], before[side][pos]
        -- the opponents are fitted to the player, whose life and attack are the same before the skills
        check("side " .. side .. ", place " .. pos .. ": life and attack +12%", math.abs(a.maxHp / b.maxHp - 1.12) < 0.03 and math.abs(a.atk / b.atk - 1.12) < 0.03, a.maxHp / b.maxHp .. " " .. a.atk / b.atk)
    end
end
local EFFECTS = { [601801] = "Tank energy", [602801] = "Fighting Spirit", [611801] = "Firepower energy every 9 seconds", [612801] = "Energy Infusion",
    [621801] = "Support energy", [622801] = "Energization", [631801] = "Assault energy", [632801] = "Weakness Strike",
    [641801] = "Shooter energy", [642801] = "Victory Rush" }
for id, name in pairs(EFFECTS) do
    for side = 1, 2 do check(name .. " works for side " .. side, got[side] and (got[side][id] or 0) > 0, got[side] and got[side][id]) end
end
-- what follows from them later in the fight
local FOLLOW = { [601802] = "Tank energy", [602802] = "Fighting Spirit", [612802] = "Energy Infusion", [621803] = "Support energy",
    [631802] = "Assault energy", [632802] = "Weakness Strike", [641802] = "Shooter energy", [642802] = "Victory Rush" }
for id, name in pairs(FOLLOW) do
    print("note " .. name .. " took effect: mine " .. tostring(got[1][id]) .. ", theirs " .. tostring(got[2][id]))
    check(name .. " takes effect in the fight", (got[1][id] or 0) + (got[2][id] or 0) > 0)
end

report("guild_tech")
