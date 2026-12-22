-- PI-13: four heroes were never released (no name, model and skills borrowed from another hero). None may be handed out,
-- offered or shown, and a save that already has some gets the hero whose looks and skills they borrow.
dofile("crawl.lua")
local FAKE = { [20019] = 20014, [30019] = 30014, [40006] = 30014, [50006] = 30014 }
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    S.heroes, S.nextHeroId = {}, 200
    for i, baseId in ipairs({ 40006, 30014, 50006, 20019, 10014, 40002 }) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 7 + i, lv = 100 + i, lock = i % 2 }
    end
    S.heroes[105].upStarExpend = "140006,2#110013,1"
    S.formations[100].heroListStr = "101,1;102,2;104,3;105,4;"        -- both a stand-in and its original
    S.formations[104] = { type = 104, heroListStr = "101,1;105,2;" }
    S.items[240006], S.items[230014], S.items[150006], S.items[220013] = 40, 5, 2, 7
    S.wishRecruit = { wish1 = 50006, lock1 = 0, wish2 = 30014, lock2 = 0, pity = 3 }
    S.profile = { skins = { s1001 = 1, s140006 = 2 }, icon = 1400062, frame = 0, title = 0, album = { h40006 = 1, h30014 = 2, h10014 = 1 }, vipGifts = {} }
    -- through the real loading of a save
    local Save, server = require("Offline/Save"), package.loaded["Offline/Server"]
    Save.Load = function() return S end
    server.Init()
end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local hd = DataMgr.Get(HeroData)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function rows(name) local t, out = ConfigMgr.Get(ConfigData[name]), {} for i = 1, t:GetCount() do out[i] = t:GetByIndex(i) end return out end

-- the four are exactly the official heroes without a name
local nameless = {}
for _, r in ipairs(rows("BaseHero")) do
    if r.officialHero == 1 and r.id < 1000000 and r.name == "" and r.star == 5 then nameless[#nameless + 1] = r.id end
end
table.sort(nameless)
check("the list matches the game's table", table.concat(nameless, " ") == "20019 30019 40006 50006", table.concat(nameless, " "))

-- the old save
local h = S.heroes
check("the yellow stand-in is the red hero again", h[101].baseId == 30014 and hd:GetHeroEntityById(101):BaseId() == 30014, h[101].baseId)
check("it keeps star, level and lock", h[101].star == 8 and h[101].lv == 101 and h[101].lock == 1, h[101].star)
check("the others too", h[103].baseId == 30014 and h[104].baseId == 20014, h[103].baseId .. " " .. h[104].baseId)
check("real heroes stay", h[102].baseId == 30014 and h[105].baseId == 10014 and h[106].baseId == 40002)
check("used up copies", h[105].upStarExpend == "130014,2#110013,1", h[105].upStarExpend)
check("no hero twice in a team", S.formations[100].heroListStr == "102,2;104,3;105,4;", S.formations[100].heroListStr)
check("other teams keep it", S.formations[104].heroListStr == "101,1;105,2;", S.formations[104].heroListStr)
check("shards and hero items", S.items[240006] == nil and S.items[230014] == 45 and S.items[150006] == nil and S.items[130014] == 2 and S.items[220013] == 7, S.items[230014])
check("wish heroes stay two different ones", S.wishRecruit.wish1 ~= 50006 and S.wishRecruit.wish1 ~= S.wishRecruit.wish2 and S.wishRecruit.pity == 3, S.wishRecruit.wish1)
check("album", S.profile.album.h40006 == nil and (S.profile.album.h30014 or 0) >= 3, S.profile.album.h30014)
check("portrait", S.profile.skins.s140006 == nil and (S.profile.skins.s130014 or 0) >= 2 and S.profile.icon == 1300142, S.profile.icon)

-- nothing hands them out
local function isFake(itemId)
    local it = ConfigMgr.Get(ConfigData.BaseItem):GetById(itemId)
    return it and FAKE[tonumber(it.effectValue2) or 0] ~= nil and it
end
local bad, seen = {}, {}
for _, g in ipairs(rows("BaseGift")) do
    for i = 1, 5 do
        if (tonumber(g["item" .. i]) or 0) > 0 and isFake(g["item" .. i]) and not seen[g.id] then
            seen[g.id] = true
            for _ = 1, 40 do
                for _, r in ipairs(Api.giftRewards(g.id)) do if isFake(r.a) then bad[g.id] = r.a end end
            end
        end
    end
end
check("chests with one of them were tried", next(seen) ~= nil)
check("no chest gives one", next(bad) == nil, next(bad))
local before = {}
for id in pairs(S.heroes) do before[id] = true end
step("granted directly", function() Api.grant({ { a = 140006, b = 1 }, { a = 220019, b = 3 }, { a = 340006, b = 1 } }) frames(5) end)
local got = {}
for id, hero in pairs(S.heroes) do if not before[id] then got[#got + 1] = hero.baseId end end
check("a direct grant gives the real hero", #got == 2 and got[1] == 30014 and got[2] == 30014, table.concat(got, " "))
check("and its shards", S.items[220019] == nil and S.items[220014] == 3, S.items[220014])

math.randomseed(1)
step("many draws", function()
    for _, r in ipairs(rows("BaseRecruit")) do
        for _ = 1, 25 do HandlerServer.SendClientCall(netEventIDs.ProtoID_DrawCard, "baseId", r.id) frames(1) end
    end
end)
local drawn = 0
for _, hero in pairs(S.heroes) do if FAKE[hero.baseId] then drawn = drawn + 1 end end
check("the gacha never gives one", drawn == 0, drawn)
local wish = {}
for _, id in pairs(DataMgr.Get(PermanentRecruitHeroData):GetHeroPool()) do
    wish[#wish + 1] = id
    if FAKE[id] or isFake(id) then wish.bad = id end
end
check("wish recruit offers released heroes only", #wish > 20 and not wish.bad, wish.bad or #wish)

-- the client hides them in the book, the shops and the chest previews
for fake in pairs(FAKE) do
    for kind, name in pairs({ [1] = "book", [2] = "shop", [3] = "chest" }) do
        check(fake .. " hidden in " .. name, HeroModel.CheckHeroServerOpen(fake, kind) == false)
    end
end
check("real heroes are shown", HeroModel.CheckHeroServerOpen(30014, 1) and HeroModel.CheckHeroServerOpen(30014, 2) and HeroModel.CheckHeroServerOpen(30014, 3))
for _, shop in pairs(Api.allShops()) do
    for _, it in pairs(shop.shopItemList or {}) do
        local row = ConfigMgr.Get(ConfigData.BaseShop):GetById(it.shopId)
        if row and isFake(row.itemID) then bad[it.shopId] = true end
    end
end
check("no shop sells one", next(bad) == nil, next(bad))
report("unreleased_heroes")
