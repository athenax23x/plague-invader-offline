dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 40, 10, 120 end)
local S = package.loaded["Offline/Server"].Data()
local list = {}
for id in pairs(S.heroes) do list[#list+1] = DataMgr.Get(HeroData):GetHeroEntityById(id) end
local entries = {}
for i, e in ipairs(list) do
  entries[#entries+1] = { "WndHeroMain", { heroEntity = e, heroEntityList = list, showIndex = i, showType = COM_HERO_TYPE and COM_HERO_TYPE.Hero or 1 } }
end
crawlWith({ entries[1], entries[3] }, tonumber(arg[1]) or 200)
crawlReport(tonumber(arg[2]) or 0)
