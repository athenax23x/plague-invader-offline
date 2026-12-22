dofile("crawl.lua")
login()
local Server = package.loaded["Offline/Server"]
local S = Server.Data()
local hd = DataMgr.Get(HeroData)
local id = next(S.heroes)
step("lock", function() HandlerHeroLock.SendHeroLockStatusChange(id) end)
print("lock", hd:GetHeroEntityById(id):LockState())
step("name", function() HandlerRole.SendChangeName("Tester") end)
print("name", DataMgr.Get(RoleData):RoleEntity():Name())
step("random", function() HandlerRole.SendRandomName() end)
step("exchange info", function() HandlerMoneyExchange:RequestMoneyExchangeInfo() end)
for i = 1, 2 do step("exchange", function() HandlerMoneyExchange:RequestMoneyExchange(1) end) end
print("exchange used", DataMgr.Get(MoneyExchangeData):GetBuyTimes(1))
S.heroes[id].lv = 40
step("rebirth", function() HandlerHero.SendHeroRebirth(id) end)
print("level after reset", hd:GetHeroEntityById(id):Level())
for _, base in ipairs({ 20014, 30014, 10014 }) do Server.Api.addHero(base) end
step("any", function() HandlerRole.SendRandomName() end)
local f = DataMgr.Get(HeroFetterData):Get_FetterData(1001)
print("bond", f and f.heroInfo, f and f.integer)
step("bond gift", function() HandlerHeroFetter.SendGetFetterUnlockGift(1001) end)
step("bond skill", function() HandlerHeroFetter.SendUpFetterSkillLv(1001) end)
f = DataMgr.Get(HeroFetterData):Get_FetterData(1001)
print("bond gift", f and f.unlockGift, "skill", f and f.skillLv)
step("book", function() HandlerHero.SendGetHeroRollbackGift(10014, ATLAS_TYPE.Hero) end)
step("treasure", function() Server.Api.grant({ { a = 2004010, b = 3 }, { a = 201, b = 500 } }) end)
step("treasure up", function() HandlerSecretTreasure.SendUpgradeSecretTreasure(4001) end)
local t = DataMgr.Get(SecretTreasureData):GetRoleSecretTreasureMap(4001)
print("treasure star", t and t.star, "left", S.items[2004010])
---------------------------------------------------------------- the simulator finds the text that belongs to each key (PI-09)
do
  local texts, all, wrong, english, example = ConfigMgr.Get(ConfigData.BaseI18n), 0, 0, 0, nil
  for key in pairs(texts._baseData.id2Index) do
    local row = texts:GetById(key)
    all = all + 1
    if not row or row.id ~= key then wrong, example = wrong + 1, key .. " gives " .. tostring(row and row.id) end
    if row and (row.en or "") ~= "" then english = english + 1 end
  end
  print((all > 30000 and wrong == 0 and "ok   " or "FAIL ") .. "texts (" .. all .. ", " .. wrong .. " wrong, " .. tostring(example) .. ")")
  print((english > all * 0.95 and "ok   " or "FAIL ") .. "in English (" .. english .. ")")
end
-- the collection pages read a pattern from their text, so a wrong text stops them
do
  local shown, list, stars = live(), ConfigMgr.Get(ConfigData.BaseSecretTreasure), ConfigMgr.Get(ConfigData.BaseSecretTreasureStar)
  local pages, texts, broken, unread = 0, 0, {}, {}
  open("WndSecretTreasureProperty", { id = list:GetByIndex(1).id, star = 1, isHave = true, curPos = 1, rollList = { 1 } })
  local Page = shown.WndSecretTreasureProperty          -- the same window is used for every page
  local realItem = Page.SetBuffItem
  Page.SetBuffItem = function(self, item, text, value, ...)
    local good, why = pcall(realItem, self, item, text, value, ...)
    texts = texts + 1
    if not good then broken[self.id] = why
    elseif tostring(item:GetChild("TextSpecialBuff").text):find("{%d}") then unread[self.id] = item:GetChild("TextSpecialBuff").text end
  end
  for i = 1, list:GetCount() do
    local id = list:GetByIndex(i).id
    for star = 1, stars:GetMaxById(id) do
      step("collection " .. id, function() open("WndSecretTreasureProperty", { id = id, star = star, isHave = true, curPos = 1, rollList = { 1 } }) end)
      UIWindManage.HideWind("WndSecretTreasureProperty")
      pages = pages + 1
    end
  end
  local function names(t) local out = {} for id, why in pairs(t) do out[#out + 1] = id .. " " .. tostring(why) end return table.concat(out, "; ") end
  print((pages > 300 and texts > 0 and "ok   " or "FAIL ") .. "collection pages opened (" .. pages .. ", " .. texts .. " texts)")
  print((next(broken) == nil and "ok   " or "FAIL ") .. "no page fails (" .. names(broken) .. ")")
  print((next(unread) == nil and "ok   " or "FAIL ") .. "no text is left unfilled (" .. names(unread) .. ")")
end
---------------------------------------------------------------- a save that failed is tried again without a new change (PI-02)
do
  local Save, tries = require("Offline/Save"), 0
  local realWrite, realLog, noted = Save.Write, OfflineLog, 0
  -- the failure is wanted here, so it is counted instead of logged
  OfflineLog = function(msg) if msg == "save write failed" then noted = noted + 1 else realLog(msg) end end
  Save.Write = function() tries = tries + 1 return false end
  S.roleName = "Retry"
  Server.Api.markDirty()
  frames(30)
  local early = tries
  Save.Write = function(data) tries = tries + 1 return realWrite(data) end
  frames(400)
  Save.Write, OfflineLog = realWrite, realLog
  local stored = Save.Load()
  print((early == 1 and "ok   " or "FAIL ") .. "a failed save is not tried every frame (" .. early .. ")")
  print((noted == 1 and "ok   " or "FAIL ") .. "the failure is logged (" .. noted .. ")")
  print((stored and stored.roleName == "Retry" and "ok   " or "FAIL ") .. "a failed save is tried again later (" .. tries .. ")")
  -- a blank file in front of a good backup must not start a new game
  local kept = io.open(Save.path, "rb"):read("*a")
  for name, text in pairs({ [Save.path] = "{}", [Save.path .. ".bak"] = kept }) do
    local f = io.open(name, "wb") f:write(text) f:close()
  end
  Server.Init()
  print((Server.Data().roleName == "Retry" and "ok   " or "FAIL ") .. "the backup is used when the save is blank (" .. tostring(Server.Data().roleName) .. ")")
end
print("waiting", next(ServerModel.CacheCountMap or {}))
report("misc")
