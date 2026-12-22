dofile("lib.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150 end)
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local api = package.loaded["Offline/Server"].Api
local data = DataMgr.Get(ExpeditionData)
local function role() return data:GetRoleExpedition() end
local function units()
    local list = {}
    for _, e in pairs(DataMgr.Get(BattleData):GetAttackerTeamEnetity(BattleType.EExpedition, 1):Formation(1)) do
        if e:SoleId() ~= 0 then list[#list + 1] = e end
    end
    return list
end
local function begin(level)
    local row = ConfigMgr.Get(ConfigData.BaseExpedition):GetById(level * 1000 + role().wave + 1)
    HandlerExpedition.SendExpeditionBattleBegin(level, row.wave, role().wave + 1)
    frames(40)
end
local hpResult
GameMain:Instance().GetAllBattleUnitInfo = function() return hpResult or "" end
local function finish(win) HandlerBattle.SendBattleEndResult(win, BattleType.EExpedition, BattleType.EExpedition) frames(10) end

expect("feature is open", RoleSystemOpenModel.CheckSystemOpenByType(122, false, false), true)
expect("run info arrives at login", role().chooseLevel == 0 and role().nextRefreshTime > os.time(), role().chooseLevel)
step("window", function() UIWindManage.ShowWind("WndExpeditionMain") end)
step("level 2 is locked", function() begin(2) end)
expect("locked level refused", api.save().expedition == nil or api.save().expedition.run == nil, "")
step("first fight", function() begin(1) end)
expect("heroes are in the fight", #units() > 0, #units())
local hero = units()[1]
hpResult = "1#" .. hero:SoleId() .. "#5000#300,97#1#0#0"
step("win", function() finish(1) end)
expect("one wave cleared", role().wave == 1 and data:GetMaxWave(1) == 1, role().wave)
print("     sent " .. tostring(hpResult) .. " kept " .. role().leftHeroHpCache)
expect("life is remembered", data:GetLeftHeroHpCache()[hero:SoleId()] == 5000, data:GetLeftHeroHpCache()[hero:SoleId()])
expect("level up offers three buffs", role().expeditionLevel == 1 and #role().chooseBuffList == 3, #role().chooseBuffList)
step("cheers window", function() UIWindManage.ShowWind("WndExpeditionCheers", { buffList = role().chooseBuffList, level = 1, nextFight = false }) end)
local picked = role().chooseBuffList[2]
step("pick", function() HandlerExpedition.SendExpeditionChooseBuff(picked) end)
expect("buff kept", role().buffList[1] == picked and #role().chooseBuffList == 0, role().buffList[1])
step("second fight", function() begin(1) end)
local again
for _, e in ipairs(units()) do if e:SoleId() == hero:SoleId() then again = e end end
expect("hero starts with half life and his energy", again and again:Angry() == 300 and again:GetHpAndMaxHp() < select(2, again:GetHpAndMaxHp()) * 0.51,
    again and table.concat({ again:GetHpAndMaxHp() }, "/"))
local buffs = DataMgr.Get(BattleData):GetFormationBuffs(BattleType.EExpedition, 1)
expect("buff is active in the fight", buffs and next(buffs) ~= nil, buffs and next(buffs))
hpResult = "1#" .. hero:SoleId() .. "#0#0"
step("lose, then revive", function() HandlerExpedition.SendExpeditionRevive(22001, "") end)
expect("one revive used", role().reviveCount == 0, role().reviveCount)
step("fight again", function() begin(1) finish(1) end)
expect("wave 2 cleared", role().wave == 2, role().wave)
step("give up", function() HandlerExpedition.SendExpeditionReChallenge(1) end)
expect("run is closed, best wave stays", role().chooseLevel == 0 and data:GetMaxWave(1) == 2, role().chooseLevel)

hpResult = nil
step("whole run", function()
    for _ = 1, 40 do
        begin(1)
        if role().chooseBuffList[1] then HandlerExpedition.SendExpeditionChooseBuff(role().chooseBuffList[1]) frames(5) end
        finish(1)
        if role().chooseLevel == 0 then break end
    end
end)
expect("boss ends the run", role().chooseLevel == 0 and data:GetPassCounts(1) == 1, data:GetPassCounts(1))
expect("next level opens", ExpeditionModel.CheckIsLevelOpen(2) or not ConditionModel.CheckIsOpen(62002), "")
-- waves followed by an event
local role100 = DataMgr.Get(RoleData):RoleEntity()
expect("team strength is known", role100:Power() > 0 and role100:MaxPower() >= role100:Power(), role100:Power())
api.save().maxPower, api.save().power = 90000000, 0
api.markDirty() frames(10)
expect("best strength is sent when it changes", role100:MaxPower() == 90000000, role100:MaxPower())
local exp = api.save().expedition
for level = 1, 15 do exp.pass["d" .. level] = 9 end
local count = 0
for level = 2, 16 do
    step("level " .. level, function()
        HandlerExpedition.SendRoleExpeditionInfo() frames(5)
        if not ExpeditionModel.CheckIsLevelOpen(level) then print("     level " .. level .. " closed by condition") return end
        for _ = 1, 60 do
            begin(level) finish(1)
            if role().expeditionEvent ~= 0 then
                count = count + 1
                UIWindManage.ShowWind("WndShopEvent", { tag = 0 }) HandlerShop.SendPushShopInfo(SHOP_TYPE.ExpeditionEvent) frames(20)
                UIWindManage.HideWind("WndShopEvent")
                HandlerExpedition.SendExpeditionEventEnd() frames(5)
            end
            if role().chooseBuffList[1] then HandlerExpedition.SendExpeditionChooseBuff(role().chooseBuffList[1]) frames(5) end
            if role().chooseLevel == 0 then break end
        end
        expect("level " .. level .. " can be finished", role().chooseLevel == 0 and data:GetPassCounts(level) >= 1, data:GetPassCounts(level))
    end)
end
expect("event shops appear", count > 0, count)
local bought = DataMgr.Get(ShopData):GetShopItemListByType(SHOP_TYPE.ExpeditionEvent)
expect("event shop has goods", next(bought or {}) ~= nil, table.len(bought or {}))
step("skip button", function() begin(1) HandlerServer.SendClientCall(netEventIDs.ProtoID_SkipBattle, "bfId", tostring(BattleType.EExpedition), "index", 1) end)
expect("skipping ends the fight", role().wave == 1 or role().chooseLevel == 0, role().wave)
for _, shop in ipairs({ SHOP_TYPE.ChampionStore, SHOP_TYPE.NChampionStore }) do
    step("shop " .. shop, function() HandlerJumpTo:JumpFunction("All#WndShopMain#" .. shop) HandlerShop.SendPushShopInfo(shop) end)
    local goods = DataMgr.Get(ShopData):GetShopItemListByType(shop) or {}
    expect("shop " .. shop .. " has goods", next(goods) ~= nil, table.len(goods))
end
expect("no request is left waiting", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
step("main screen", function() UIWindManage.ShowWind("WndFightMain") frames(30) end)
report("expedition")
