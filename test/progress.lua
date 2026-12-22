dofile("lib.lua")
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
print("waiting", next(ServerModel.CacheCountMap or {}))
report("progress")
