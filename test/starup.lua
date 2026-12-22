dofile("crawl.lua")
login()
local Server = package.loaded["Offline/Server"]
local S = Server.Data()
local a, b = Server.Api.addHero(10014), Server.Api.addHero(10014)
step("list", function() HandlerHero.SendGetHeroList() end)
Server.Api.grant({ { a = 252, b = 5 } })
frames(10)
local hd = DataMgr.Get(HeroData)
local e = hd:GetHeroEntityById(a.id)
local star = e:Star()
S.heroes[a.id].star = math.min(star, 5)
step("star", function()
  HeroModel.oldHeroEntity = e
  HandlerHero.SendHeroStarUp(a.id, b.id .. "#0", "0#10000252")
end)
print("star", star, "->", S.heroes[a.id].star, "copy left", S.heroes[b.id] ~= nil, "items", S.items[252])
print("client", hd:GetHeroEntityById(a.id):Star(), "waiting", next(ServerModel.CacheCountMap or {}))
---------------------------------------------------------------- gold after a hero is dismantled (PI-10)
do
  local function check(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
  local shown, role = live(), DataMgr.Get(RoleData)
  local id = Server.Api.addHero(30014).id
  step("hero list", function() HandlerHero.SendGetHeroList() frames(5) end)
  local hero = hd:GetHeroEntityById(id)
  open("WndHeroMain", { heroEntity = hero, heroEntityList = { hero }, showIndex = 1, showType = COM_HERO_TYPE.Hero })
  step("level tab", function() shown.WndHeroMain.curHeroTab = nil shown.WndHeroMain:OnListMenuClick(HREO_TAB.LevelUp) frames(3) end)
  local watched = false
  for _, v in pairs(HeroModel.saveRedKey) do watched = watched or v == id end
  check("the game remembers the hero", watched, watched)
  UIWindManage.HideWind("WndHeroMain")
  local need = HeroModel.GetHeroUpgradeNeedItem(hero)
  check("a hero still has a price", next(need) ~= nil, table.len(need))
  step("gold with the hero", function() Server.Api.ok("ProtoID_PushRoleAttr", { coin = 1000, designation = 5 }) frames(3) end)
  check("what follows the gold arrives", role:RoleEntity().raw.designation == 5, role:RoleEntity().raw.designation)
  step("dismantle", function() HandlerHero.SendHeroBreak(tostring(id)) frames(5) end)
  check("the hero is gone", hd:GetHeroEntityById(id) == nil, hd:GetHeroEntityById(id))
  step("gold without the hero", function() Server.Api.ok("ProtoID_PushRoleAttr", { coin = 2000, designation = 7 }) frames(3) end)
  check("what follows the gold still arrives", role:RoleEntity().raw.designation == 7, role:RoleEntity().raw.designation)
end
report("starup")
