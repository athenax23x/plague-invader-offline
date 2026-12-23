-- What the owner found in Build 10: cores of the Titan Core without strength, and opponents that were too strong for
-- a team of 70 million. And what the audit after it found: script errors behind buttons, and screens that are gone but
-- still listen.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 37, 10, 90
    S.heroes, S.nextHeroId = {}, 110
    local places = {}
    for pos, baseId in ipairs({ 30014, 40002, 50004, 40003, 10014 }) do
        S.heroes[100 + pos] = { id = 100 + pos, baseId = baseId, star = 9, lv = 150, lock = 0 }
        places[pos] = (100 + pos) .. "," .. pos .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end

---------------------------------------------------------------- cores: strength, heroes, vehicle
local core, bare = DataMgr.Get(CarrierNuclearData), api.heroRecord(S.heroes[101])
check("without cores there is no skill of theirs", #api.coreSkills() == 0, #api.coreSkills())
HandlerCarrierNuclear.SendGetTitanCoreInfo() frames(5)
local cells = { [6] = 0, [7] = 2 }
local types = ConfigMgr.Get(ConfigData.BaseCoreType)
for coreType, cellId in pairs(cells) do
    local row = types:GetById(coreType)
    local id = S.nuclear.nextId
    S.nuclear.nextId = id + 1
    local level
    local levels = ConfigMgr.Get(ConfigData.BaseCoreLv)
    for i = 1, levels:GetCount() do
        local r = levels:GetByIndex(i)
        if r.coreType == coreType and r.coreLv == 2 then level = r end
    end
    S.nuclear.cores[id] = { id = id, type = coreType, lv = 2, coreLvId = level.id, cellType = row.cellType or 4, cellId = cellId, position = 0 }
end
local heard
WindEvent.AddListener(HandlerHero.WND_EVENT_HERO_REFRESH or "none", function() heard = true end)
HandlerCarrierNuclear.SendCoreEffectiveList() frames(5)
local sum = 0
for _, list in pairs(core:GetCurActivityList()) do
    check("core " .. list[1].type .. " has strength", list[1].power > 0, list[1].power)
    sum = sum + list[1].power
end
check("both count", sum > 0 and core:GetCurActivityList()[6] and core:GetCurActivityList()[7], sum)
local wearing = api.heroRecord(S.heroes[101])
check("they make the heroes stronger", wearing.power > bare.power and wearing.hp > bare.hp, bare.power .. " " .. wearing.power)
local known = DataMgr.Get(HeroData):GetHeroEntityById(101)
check("the phone knows the new strength", known and known:Power() == wearing.power, known and known:Power())
check("both bring a skill for the vehicle", #api.coreSkills() == 2, #api.coreSkills())

local window = setmetatable({}, { __index = require(uiTable.WndCarrierNuclear.script) })
local label = { text = "0" }
window.CarrierNuclearData, window.nuclearItems, window.mergeRefresh = core, {}, false
window.Btn_Nuclear = { GetChild = function() return label end }
step("page", function() window:CheckActivted() end)
check("the page writes their strength when it opens", label.text == StringUtils.ConvertNum(sum), label.text)

---------------------------------------------------------------- opponents: most below, the hardest a million above
local record = api.roleRecord
for _, power in ipairs({ 70000000, 500000000, 12000000 }) do
    S.power, S.heroPower = power, math.floor(power / 2)
    local least, most, total, below, count = math.huge, 0, 0, 0, 0
    HandlerServer.SendClientCall(netEventIDs.ProtoID_RefreshArenaAttack) frames(3)
    S.power, S.heroPower = power, math.floor(power / 2)
    for gap = 0, api.BOT_GAPS do
        for id = 1, 50 do
            local theirs = power * api.botShare(gap, id, power)
            least, most, total, count = math.min(least, theirs), math.max(most, theirs), total + theirs, count + 1
            if theirs < power then below = below + 1 end
        end
    end
    local name = math.floor(power / 1000000) .. " million: "
    local more = math.min(1000000, power * 0.05)
    check(name .. "the hardest is not more than a million above", math.abs(most - power - more) < 10, most)
    check(name .. "most are below", below / count > 0.8 and total / count < power, below / count)
    check(name .. "the weakest is a fair way below", math.abs(least / power - 0.75) < 0.001, least / power)
    check(name .. "the bigger arenas keep to it", 3 * S.heroPower * api.botMost() <= 1000001 and power * api.botMost() <= 1000001, api.botMost())
end
S.power = nil
api.roleRecord()
local ranks
local function listen(code, result) if code == 1 then ranks = result end end
Event.AddListener("ProtoID_ArenaAllRank", listen)
step("ranking", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_ArenaAllRank, "minRank", 1, "maxRank", 20) end)
Event.RemoveListener("ProtoID_ArenaAllRank", listen)
local over = 0
for _, r in ipairs(ranks and ranks.fixedList or {}) do over = math.max(over, r.power - ranks.self.power) end
check("nobody in the ranking is more than a million above", ranks and over > 0 and over <= 1000000, over)
---------------------------------------------------------------- screens that are gone, pages without data
local function quiet(name, fn)
    local good, why = pcall(fn)
    check(name, good, why)
end
local function as(class) return setmetatable({}, { __index = class }) end
local function look(name) return require(uiTable[name].script) end

require "UI/Toy/ComToyUpStar"
local toy = as(ComToyUpStar)
quiet("a toy window without a toy stays as it is", function()
    ComToyUpStar.OnShownRegisterEvent(toy)
    toy.eventUpdateToy()
    toy:RefreshInfo()
    toy:RefreshInfo_Cost()
    ComToyUpStar.OnHideRegisterEvent(toy)
end)

local heard = 0
local modify = as(look("WndCarrierTransformLook"))
modify.CallBack_CarrierTransform = function() heard = heard + 1 end
quiet("the closed modification window stops listening", function()
    modify:OnShownRegisterEvent()
    modify:OnHideRegisterEvent()
    WindEvent.Broadcast(HandlerCarrier.TRANSFORM_CARRIER_DATA, {})
    assert(heard == 0, "still heard")
end)

require "UI/SeriesGift/ComSeriesGiftMain"
quiet("a pack page without its packs yet waits for them", function() as(ComSeriesGiftMain):OnShown({ page = 999 }) frames(5) end)

local championship = as(look("WndChampionBattleMain"))
championship.OnFormationChange, championship.curItem, championship.nCurType = function() end, 0, CHAMPION_TAB_TYPE.MyBattle
local saved
local open = BattleFormationModel.OpenWnd
BattleFormationModel.OpenWnd = function(data) saved = data.callBack end
quiet("the Championship team is saved without its page", function()
    championship:OnFormationClick()
    assert(saved, "the team window was not asked for")
    saved()
end)
BattleFormationModel.OpenWnd = open

---------------------------------------------------------------- the shop of the Pinnacle Arena
UIWindManage.HideWind("WndShopMain")
quiet("the Pinnacle Arena's shop button opens its shop", function()
    HandlerJumpTo:JumpFunction("Main#WndShopMain#" .. SHOP_TYPE.CrossServer)
    frames(30)
    local window = shown.WndShopMain
    assert(window and window.curShopType == SHOP_TYPE.CrossServer, window and window.curShopType)
end)
local goods = api.save().shop[SHOP_TYPE.CrossServer]
check("it has goods", goods and #goods.items > 0, goods and #goods.items)
local function have() return BagModel.GetHaveNum(55042) end
local had = have()
step("buy", function() HandlerShop.SendShopBuy("108001", "1") frames(5) end)
check("its goods can be bought", have() > had, had .. " -> " .. have())

report("build10_fixes")
