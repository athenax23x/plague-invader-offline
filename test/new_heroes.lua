-- The four heroes the first game never released are real ones here: name, model and skills of their own. They can be
-- drawn, bought, picked, starred and awakened like every other red hero.
dofile("crawl.lua")
local NEW = { [20019] = "Astro-Prophet", [30019] = "Final Witch", [40006] = "Moonlit Twins", [50006] = "Crimson Count" }
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    S.heroes, S.nextHeroId = {}, 200
    S.items[317], S.items[328] = 100000, 100000
end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local hd = DataMgr.Get(HeroData)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function rows(name) local t, out = ConfigMgr.Get(ConfigData[name]), {} for i = 1, t:GetCount() do out[i] = t:GetByIndex(i) end return out end

for id, name in pairs(NEW) do
    local base = ConfigMgr.Get(ConfigData.BaseHero):GetById(id)
    check(id .. " has its name", base.name == name, base.name)
    for kind, place in pairs({ [1] = "book", [2] = "shop", [3] = "chest" }) do
        check(name .. " is shown in the " .. place, HeroModel.CheckHeroServerOpen(id, kind) == true)
    end
    local before = {}
    for own in pairs(S.heroes) do before[own] = true end
    step("get " .. name, function() Api.grant({ { a = 100000 + id, b = 1 }, { a = 200000 + id, b = 3 } }) frames(3) end)
    local own
    for new, h in pairs(S.heroes) do if not before[new] then own = h end end
    check(name .. " joins as itself", own and own.baseId == id and hd:GetHeroEntityById(own.id):BaseId() == id, own and own.baseId)
    check("shards of " .. name, S.items[200000 + id] == 3, S.items[200000 + id])
    if own then
        own.star, own.lv = 13, 300
        step("show " .. name, function()
            local entity = hd:GetHeroEntityById(own.id)
            open("WndHeroMain", { heroEntity = entity, heroEntityList = { entity }, showIndex = 1, showType = COM_HERO_TYPE.Hero })
        end)
        UIWindManage.HideWind("WndHeroMain")
        local awake = DataMgr.Get(PotentialSystemData)
        check(name .. " can awaken", awake:CheckAwakenOpen(base) and base.quality1 >= awake:GetAwakeCondition().quality1)
    end
end

math.randomseed(1)
local bots = {}
for gap = 0, 5 do
    for npc = 1, 12 do
        for _, team in ipairs(Api.botTeams(npc, gap, 1)) do
            for _, m in ipairs(team) do if NEW[m.hero.baseId] then bots[m.hero.baseId] = true end end
        end
    end
end
local met = 0 for _ in pairs(bots) do met = met + 1 end
check("bots use them too", met == 4, met)
local wish = 0
for _, id in pairs(DataMgr.Get(PermanentRecruitHeroData):GetHeroPool()) do if NEW[id] then wish = wish + 1 end end
check("wish recruit offers them", wish == 4, wish)
step("many draws", function()
    for _ = 1, 12 do
        for _, r in ipairs(rows("BaseRecruit")) do HandlerServer.SendClientCall(netEventIDs.ProtoID_DrawCard, "baseId", r.id) end
        frames(1)
    end
end)
local drawn, names = {}, 0
for _, h in pairs(S.heroes) do if h.star < 13 and NEW[h.baseId] and not drawn[h.baseId] then drawn[h.baseId] = true names = names + 1 end end
check("the gacha gives them", names > 0, names)
report("new_heroes")
