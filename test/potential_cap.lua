-- Potentials stop at the level the game allows (BasePotentialType.levelMax). The table goes on past that level, and the
-- potential page of a hero taken further stops with an error.
dofile("crawl.lua")
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248 end)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local H, cfg = Api.H, Api.cfg

local hero = Api.addHero(30019, 13, 240)
local function shown()
    H.ProtoID_GetPotentialInfo({ heroId = hero.id })
    frames(2)
    return DataMgr.Get(PotentialSystemData):GetPotentialCfgByHeroId(hero.id)
end
-- what is over the cap, as "sort:level/cap"
local function over()
    local list, count = {}, 0
    for sort, row in pairs(shown()) do
        local cap = cfg("BasePotentialType", row.group).levelMax
        count = count + 1
        if row.level > cap then list[#list + 1] = sort .. ":" .. row.level .. "/" .. cap end
    end
    table.sort(list)
    return table.concat(list, " "), count
end

-- the hero button, pressed until it goes away
for _ = 1, 100 do
    local step = Api.steppers.hero(hero.id)
    if not step then break end
    step.go()
end
frames(5)
local bad, count = over()
check("the hero has potentials to look at (" .. count .. ")", count >= 4, count)
check("MAX stops at the last level the game allows", bad == "", bad)
local power = Api.heroRecord(hero).power

-- a save from an earlier build, with every potential at the last row of the table
local rows, kinds = ConfigMgr.Get(ConfigData.BasePotential), ConfigMgr.Get(ConfigData.BasePotentialType)
local last, cap = {}, {}
for i = 1, rows:GetCount() do
    local row = rows:GetByIndex(i)
    if row.heroid == hero.baseId then
        last[row.sort] = math.max(last[row.sort] or 0, row.level)
        cap[row.sort] = kinds:GetById(row.group).levelMax
    end
end
local function strength(levels)
    local beyond = 0
    for sort, level in pairs(levels) do
        local own = (S.progress.potential[hero.id] or {})[sort]
        if own then
            if level > cap[sort] then beyond = beyond + 1 end
            own.level = level
        end
    end
    return Api.heroRecord(hero).power, beyond
end
local atCap = strength(cap)
local atEnd, beyond = strength(last)
check("the table really goes on past the cap", beyond >= 1, beyond)
bad = over()
check("such a save is shown at the cap", bad == "", bad)
check("and is as strong as at the cap, no more", atEnd == atCap, atEnd .. "/" .. atCap)
check("MAX gave what the cap gives", power == atCap, power .. "/" .. atCap)

-- the upgrade request refuses to go further
local sort, row
for s, r in pairs(shown()) do
    if kinds:GetById(r.group).type == 1 then sort, row = s, r break end
end
S.progress.potential[hero.id][sort].level = row.level
for _, id in ipairs({ 2010, 2011, 2012 }) do Api.grant({ { a = id, b = 100000 } }) end
H.ProtoID_PotentialUpStar({ potentialId = hero.id * 100 + sort })
check("no upgrade past the cap", S.progress.potential[hero.id][sort].level == row.level, S.progress.potential[hero.id][sort].level)
report("potential_cap")
