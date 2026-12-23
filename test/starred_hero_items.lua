-- PI-16: "6-Star ...", "10-Star ..." hero items must give the hero with that many stars, not the one a draw gives.
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200 end)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local hd = DataMgr.Get(HeroData)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function give(itemId, count)
    local before, new = {}, {}
    for id in pairs(S.heroes) do before[id] = true end
    step("give " .. itemId, function() Api.grant({ { a = itemId, b = count or 1 } }) frames(3) end)
    for id, h in pairs(S.heroes) do if not before[id] then new[#new + 1] = h end end
    return new
end
local items = ConfigMgr.Get(ConfigData.BaseItem)
for itemId, star in pairs({ [120014] = 5, [320014] = 6, [370214] = 10, [371214] = 11 }) do
    local new = give(itemId, 2)
    check(itemId .. " gives two heroes with " .. star .. " stars", #new == 2 and new[1].star == star and new[2].star == star, new[1] and new[1].star)
    check(itemId .. " shown with " .. star .. " stars", new[1] and hd:GetHeroEntityById(new[1].id):Star() == star, new[1] and hd:GetHeroEntityById(new[1].id):Star())
end
-- every hero item says how many stars it means; none may be out of the range the game has rows for
local wrong = {}
for i = 1, items:GetCount() do
    local it = items:GetByIndex(i)
    local star = it and it.type == ITEM_TYPE.Hero and tonumber(it.effectValueStr)
    local base = star and ConfigMgr.Get(ConfigData.BaseHero):GetById(it.effectValue2)
    if base and star < base.star then wrong[#wrong + 1] = it.id .. ":" .. star end
end
check("no item means fewer stars than the hero starts with", #wrong == 0, table.concat(wrong, " "))
report("starred_hero_items")
