-- Everything that grows can grow to the last row of its table: vehicle stars and skins, stories, collectibles, toys, hero bonds.
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200 end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function send(name, ...) HandlerServer.SendClientCall(netEventIDs[name], ...) frames(2) end
local function rows(name, fn) local t = ConfigMgr.Get(ConfigData[name]) for i = 1, t:GetCount() do fn(t:GetByIndex(i)) end end
local function count(name) return ConfigMgr.Get(ConfigData[name]):GetCount() end

-- the vehicle's last star
local top = count("BaseCarrierStar")
for star = 1, top + 2 do S.items[219] = 100000 send("ProtoID_CarrierUpStar", "star", star) end
check("vehicle reaches star " .. top, S.carrier.star == top, S.carrier.star)
-- its skins
rows("BaseCarrierSkin", function(row)
    S.items[row.costId] = 50
    send("ProtoID_BuyCarrierSkin", "skinId", row.id)
    send("ProtoID_CarrierSkinWear", "skinId", row.id)
    check("skin " .. row.id .. " can be worn", S.carrier.skinId == row.id, S.carrier.skinId)
end)

-- the last story chapters
local last = 0
while ConfigMgr.Get(ConfigData.BaseHeroMemory):GetById((last + 1) * 100 + 1) do last = last + 1 end
local before = ConfigMgr.Get(ConfigData.BaseHeroMemory):GetById((last - 6) * 100 + 1)
S.story = { group = before.group, order = 5, chapter = last - 6, talk = 0 }
for n = last - 5, last do
    local row = ConfigMgr.Get(ConfigData.BaseHeroMemory):GetById(n * 100 + 1)
    HandlerHeroMemory.SendUnlockGroup(n) frames(3)
    check("chapter " .. n .. " opens", S.story.chapter == n, S.story.chapter)
    for order = 1, 5 do
        HandlerHeroMemory.SendFightHeroMemoryPoint(row.group * 100 + order) frames(10)
        HandlerBattle.SendBattleEndResult(1, BattleType.HeroMemory, fightId(BattleType.HeroMemory)) frames(5)
        if shown.WndBattleSettlement then shown.WndBattleSettlement:OnCloseClick() frames(3) end
        UIWindManage.HideWind("WndShowReward")
    end
    check("chapter " .. n .. " can be finished", S.story.group == row.group and S.story.order == 5, S.story.group .. "/" .. S.story.order)
end
open("ComHeroMemory")

-- collectibles
rows("BaseSecretTreasure", function(row)
    api.grant({ { a = row.treasureItem, b = 1 } }) frames(1)
    local star = 1
    while ConfigMgr.Get(ConfigData.BaseSecretTreasureStar):GetById(row.id * 100 + star + 1) do
        local need = ConfigMgr.Get(ConfigData.BaseSecretTreasureStar):GetById(row.id * 100 + star)
        for _, id in ipairs(api.split(need.upLvItemId)) do S.items[id] = 100000 end
        HandlerSecretTreasure.SendUpgradeSecretTreasure(row.id) star = star + 1
    end
    frames(1)
    check("collectible " .. row.id .. " reaches " .. star, S.misc.treasure[row.id] == star, S.misc.treasure[row.id])
end)

-- toys
rows("BaseToy", function(row)
    local known = {}
    for id in pairs(S.gear.toy) do known[id] = true end
    api.grant({ { a = row.toyItem, b = 1 } }) frames(1)
    local got
    for id, g in pairs(S.gear.toy) do if not known[id] then got = g end end
    check("toy " .. row.id .. " can be owned", got and got.toyId == row.id, got and got.toyId)
end)

-- hero bonds
send("ProtoID_RoleFetterInfo")
rows("BaseFetter", function(row)
    local skill = ConfigMgr.Get(ConfigData.BaseFetterSkill):GetById(row.id * 100 + 1)
    check("bond " .. row.id .. " has a skill", skill and ConfigMgr.Get(ConfigData.BaseSkills):GetById(skill.skillId) ~= nil)
end)
open("WndBookMain")
report("tops")
