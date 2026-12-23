dofile("crawl.lua")
login()
local Server = package.loaded["Offline/Server"]
local S = Server.Data()
local ids = {}
for id in pairs(S.heroes) do ids[#ids + 1] = id end
table.sort(ids)
for i = 1, 5 do S.heroes[ids[1]].lv = 1 end
local hd = DataMgr.Get(HeroData)
local low = ids[1]
for _, id in ipairs(ids) do if id ~= low then S.heroes[id].lv = 30 end end
step("resonance info", function() HandlerResonance.SendGetResonanceInfo() end)
step("resonance up", function() HandlerResonance.SendResonanceUp(1, low) end)
print("level", hd:GetHeroEntityById(low):Level(), "own", hd:GetHeroEntityById(low):ResonateLv())
step("resonance down", function() HandlerResonance.SendResonanceDown(1) end)
print("after down", hd:GetHeroEntityById(low):Level())
step("unlock", function() HandlerResonance.SendResonanceUnlockPos(7) end)
step("cores", function() HandlerCore.SendGetListRoleCore() end)
for i = 1, 6 do step("core up", function() HandlerCore.SendActivateCore() end) end
local c = DataMgr.Get(CoreData):GetRoleCore()
print("core", c:GetCoreLv(), table.len(c:GetDictActiveCore()))
step("league", function() HandlerElement.SendRoleLeagueList() end)
step("league up", function() HandlerElement.SendUpLeagueLevel(1, 1) end)
step("skill up", function() HandlerElement.SendUpLeagueSkill(1, 1) end)
local lg = DataMgr.Get(ElementData):GetAllLeague()[1]
print("league", lg and lg.campLv, lg and lg.skill1Lv)
local extra = Server.Api.addHero(10014)
Server.Api.grant({})
step("heroes", function() HandlerHero.SendGetHeroList() end)
for _, id in ipairs({ extra and extra.id }) do
  local h = S.heroes[id]
  step("potential info", function() HandlerPotentialSystem.SendGetPotentialInfo(id) end)
  local pd = DataMgr.Get(PotentialSystemData)
  local rp = pd:GetRolePotentialInfo(id, 1)
  print("hero", h.baseId, "potential", rp and rp.id, rp and rp.skillsId)
  if rp then
    local before = hd:GetHeroEntityById(id).raw.atk
    step("potential up", function() pd:SetPotentialLvUpInfo(id, 1); HandlerPotentialSystem.SendPotentialUpStar(rp.id, "", "", 1) end)
    print("atk", before, "->", hd:GetHeroEntityById(id).raw.atk)
    break
  end
end
---------------------------------------------------------------- the awakening skill page (PI-07)
do
  local function check(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
  local shown, H, pd = live(), Server.Api.H, DataMgr.Get(PotentialSystemData)
  local hero = Server.Api.addHero(30014)
  hero.star, hero.lv = 13, 240
  step("hero list", function() HandlerHero.SendGetHeroList() HandlerPotentialSystem.SendGetPotentialInfo(hero.id) frames(5) end)
  local function times() return pd:GetPotentialCfg(hero.id, 6).wakeTimes end
  step("awaken", function()
    for _ = 1, 60 do
      if times() >= 2 then break end
      H.ProtoID_PotentialUpStar({ potentialId = hero.id * 100 + 6 })
      frames(2)
    end
  end)
  check("awakened twice", times() >= 2, times())
  local rule = ConfigMgr.Get(ConfigData.BaseGameConfig):GetById(GameConfigModel.AwakeningCost)
  local each, most = tonumber(rule.param2), tonumber(rule.param3)
  local paid, realPay = {}, Server.Api.pay
  Server.Api.pay = function(id, count) paid[#paid + 1] = tostring(id) .. ":" .. tostring(count) return realPay(id, count) end
  step("skill page", function() open("WndAwakenSkillSelect", { heroId = hero.id }) frames(5) end)
  local wnd = shown.WndAwakenSkillSelect
  local first = wnd.curSkillId
  check("the page shows a skill", (first or 0) > 0, first)
  local total = math.ceil(most / each) + 2
  for i = 0, total do
    check("price of change " .. i + 1, wnd.costNum == math.min(i * each, most), wnd.costNum)
    if i == total then break end
    paid = {}
    step("change skill", function()
      wnd:OnSwitchClick()
      if shown.WndCommonTip then shown.WndCommonTip.data.sureFun(false) UIWindManage.HideWind("WndCommonTip") end
      frames(5)
    end)
    check("the other skill after change " .. i + 1, wnd.curSkillId and (wnd.curSkillId ~= first) == (i % 2 == 0), wnd.curSkillId)
    local want = i == 0 and "" or wnd.costId .. ":" .. math.min(i * each, most)
    check("charged for change " .. i + 1, table.concat(paid, " ") == want, table.concat(paid, " "))
  end
  Server.Api.pay = realPay
  -- refused when it cannot be paid
  local before = wnd.curSkillId
  Server.Api.pay = function() return false end
  step("change without diamonds", function() H.ProtoID_PotentialChangeSkills({ rolePotentialId = hero.id * 100 + 6, skillsId = first == before and 1 or first }) frames(3) end)
  Server.Api.pay = realPay
  check("nothing changes without diamonds", pd:GetRolePotentialInfo(hero.id, 6).skillsId == before, pd:GetRolePotentialInfo(hero.id, 6).skillsId)
  UIWindManage.HideWind("WndAwakenSkillSelect")
end
print("waiting", next(ServerModel.CacheCountMap or {}))
report("progress")
---------------------------------------------------------------- awakened heroes: the mark, the third step, taking it back
do
  local function check(what, good, value) print((good and "ok   " or "FAIL ") .. what .. (good and "" or " (" .. tostring(value) .. ")")) end
  local shown, api, pd = live(), Server.Api, DataMgr.Get(PotentialSystemData)
  local H, S = api.H, api.save()
  local hero = api.addHero(30014)
  hero.star, hero.lv = 13, 240
  local function up(n, choice)
    for _ = 1, n do H.ProtoID_PotentialUpStar({ potentialId = hero.id * 100 + 6, awakeningSkill = choice or -1 }) frames(1) end
  end
  local function entity() return DataMgr.Get(HeroData):GetHeroEntityById(hero.id) end
  step("hero list", function() HandlerHero.SendGetHeroList() HandlerPotentialSystem.SendGetPotentialInfo(hero.id) frames(5) end)
  check("a new hero is not awakened", entity():AwakeningTimes() == 0 and entity():IsAwakeningUpStar() == 0, entity():AwakeningTimes())
  up(6)
  check("awakened once", entity():AwakeningTimes() == 1 and entity():AwakeningSkill() == 1 and entity():IsAwakeningUpStar() == 1, entity():AwakeningTimes())
  up(5)
  local second = api.split(ConfigMgr.Get(ConfigData.BasePotential):GetById(pd:GetPotentialCfg(hero.id, 6).id + 1).skills)
  up(1, second[2])
  check("twice, on the second path", entity():AwakeningTimes() == 2 and entity():AwakeningSkill() == 2, entity():AwakeningSkill())
  up(6)
  local last = pd:GetPotentialCfg(hero.id, 6)
  check("three times: the same path, the stronger skill", entity():AwakeningTimes() == 3 and entity():AwakeningSkill() == 2
      and pd:GetRolePotentialInfo(hero.id, 6).skillsId == api.split(last.skills)[2], pd:GetRolePotentialInfo(hero.id, 6).skillsId)
  up(1)
  check("no fourth time", pd:GetPotentialCfg(hero.id, 6).level == 18, pd:GetPotentialCfg(hero.id, 6).level)

  S.items[317], S.items[328] = 5, 5
  local strong = api.heroRecord(hero).power
  step("the reset page", function() open("WndRebirthMain", { type = HREO_TAB.AwakenReturn, heroEntity = entity() }) frames(5) end)
  if shown.WndRebirthMain.curHeroTab ~= HREO_TAB.AwakenReturn then shown.WndRebirthMain:OnListMenuClick(HREO_TAB.AwakenReturn) frames(5) end
  local page = shown.WndRebirthMain.curItem
  if page ~= 0 and page.OnConfirmClick then
    page.heroEntity = entity()
    page.potentialCfg = pd:GetPotentialCfg(hero.id, 6)
    step("page with a hero", function() page:RefreshView_Hero() end)
    local promised = {}
    for _, r in ipairs(page.rewardList or {}) do promised[r:BaseId()] = r:Num() end
    S.items[316] = 0
    step("without the item", function() HandlerHero.SendAwakenHeroReturn(hero.id * 100 + 6) frames(3) end)
    check("it needs its item", entity():AwakeningTimes() == 3, entity():AwakeningTimes())
    S.items[316] = 10
    step("reset", function() HandlerHero.SendAwakenHeroReturn(hero.id * 100 + 6) frames(5) end)
    check("not awakened any more", entity():AwakeningTimes() == 0 and entity():IsAwakeningUpStar() == 0 and api.heroRecord(hero).power < strong,
        entity():AwakeningTimes())
    check("four of the item for the third awakening", S.items[316] == 6, S.items[316])
    check("what the page promised comes back", S.items[317] == 5 + (promised[317] or -1) and S.items[328] == 5 + (promised[328] or -1),
        S.items[317] .. " " .. S.items[328])
  else check("the reset page is there", false, page) end
  step("reset again", function() HandlerHero.SendAwakenHeroReturn(hero.id * 100 + 6) HandlerHero.SendAwakenHeroReturn(5) frames(3) end)
  check("nothing more to take back", S.items[316] == 6, S.items[316])

  -- a hero of a higher grade comes awakened once
  local high = api.addHero(10019)
  if high then
    high.star, high.lv = 13, 240
    UIWindManage.HideWind("WndRebirthMain")
    step("its potentials", function() HandlerHero.SendGetHeroList() HandlerPotentialSystem.SendGetPotentialInfo(high.id) frames(5) end)
    H.ProtoID_AwakenHeroReturn({ potentialId = high.id * 100 + 6 })
    for _ = 1, 12 do H.ProtoID_PotentialUpStar({ potentialId = high.id * 100 + 6 }) end
    H.ProtoID_AwakenHeroReturn({ potentialId = high.id * 100 + 6 })
    HandlerPotentialSystem.SendGetPotentialInfo(high.id) frames(5)
    check("and keeps the first awakening", pd:GetPotentialCfg(high.id, 6).level == 6, pd:GetPotentialCfg(high.id, 6).level)
  end
end
