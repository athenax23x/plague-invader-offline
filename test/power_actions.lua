-- Random upgrades and changes as the game's pages send them, one after another: after each one every hero, the vehicle and
-- the top bar show the numbers the game works out itself. usage: luajit power_actions.lua [seed] [actions]
dofile("lib.lua")
local seed, COUNT = tonumber(arg and arg[1]) or 1, tonumber(arg and arg[2]) or 150
local function rows(name) local t, out = ConfigMgr.Get(ConfigData[name]), {} for i = 1, t:GetCount() do out[i] = t:GetByIndex(i) end return out end
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
math.randomseed(seed)
local function pick(list) return list[math.random(#list)] end
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 9000
    local base = {}
    for _, b in ipairs(rows("BaseHero")) do
        if b.id >= 10001 and b.id < 60000 and b.quality >= 8 and HeroModel.GetBaseHeroStarByIdAndStar(b.id, 13) then base[#base + 1] = b.id end
    end
    for i = 1, 12 do S.heroes[100 + i] = { id = 100 + i, baseId = table.remove(base, math.random(#base)), star = math.random(5, 10), lv = math.random(1, 200), lock = 0 } end
    S.formations[100].heroListStr = "101,1;102,2;103,3;104,4;105,5;"
end)
frames(100)
local Server = package.loaded["Offline/Server"]
local S, A = Server.Data(), Server.Api
local hd = DataMgr.Get(HeroData)
A.grant({ { a = 1102100, b = 6 }, { a = 1502000, b = 8 }, { a = 3004010, b = 6 }, { a = 252, b = 5000 } })
local ids = {}
for i = 1, 12 do ids[i] = 100 + i end
local function call(id, ...) HandlerServer.SendClientCall(netEventIDs[id], ...) end
call("ProtoID_GetPotentialListInfo", "heroIdStr", table.concat(ids, ","))
frames(100)
local function piece(kind, worn)
    local list = {}
    for id, g in pairs(S.gear[kind]) do if ((g.heroId or 0) > 0) == worn then list[#list + 1] = id end end
    table.sort(list)
    return #list > 0 and pick(list)
end
local ACTIONS = {
    { "level", function(h) call("ProtoID_HeroLvUp", "heroId", h, "level", math.min(S.heroes[h].lv + math.random(1, 20), 240)) end },
    { "star", function(h) HeroModel.oldHeroEntity = hd:GetHeroEntityById(h) HandlerHero.SendHeroStarUp(h, "0#0", "0#10000252") end },
    { "potential", function(h)
        local sort = math.random(1, 6)
        local pd = DataMgr.Get(PotentialSystemData)
        if not pcall(pd.SetPotentialLvUpInfo, pd, h, sort) then return end        -- this hero has none; the page remembers the old stats
        call("ProtoID_PotentialUpStar", "potentialId", h * 100 + sort)
    end },
    { "all armour on", function(h) HandlerRune.SendRuneDressOneKey(h) end },
    { "all armour off", function(h) HandlerRune.SendRuneTakeOffOneKey(h) end },
    { "refine", function() local g = piece("rune", true) if g then HandlerRune.SendRuneRefine(g) end end },
    { "refine a level", function() local g = piece("rune", true) if g then HandlerRune.SendRuneRefineNext(g) end end },
    { "watch on", function(h) local g = piece("equip", false) if g then HandlerEquip.SendEquipDress(g, h, 5) end end },
    { "watch off", function() local g = piece("equip", true) if g then HandlerEquip.SendEquipTakeOff(g) end end },
    { "toy on", function(h) local g = piece("toy", false) if g then HandlerToy.SendToyWear(g, h) end end },
    { "toy off", function() local g = piece("toy", true) if g then HandlerToy.SendToyTakeOff(g) end end },
    { "trophy", function() HandlerResonance.SendUpResonanceTrophy((S.progress.trophy or 0) + 1) end },
    { "gem", function() HandlerResonance.SendUpResonanceGem(2, 1) end },
    { "faction", function() local camp = math.random(1, 5) call("ProtoID_UpLeagueLevel", "camp", camp, "nextLv", ((S.progress.league[camp] or {}).lv or 0) + 1) end },
    { "vehicle level", function() A.H.ProtoID_CarrierLevelUp({}) end },
    { "vehicle star", function() A.H.ProtoID_CarrierUpStar({}) end },
    { "vehicle gem", function() A.H.ProtoID_CarrierGemUpLv({}) end },
    { "team", function()
        local left, list = { unpack(ids) }, {}
        for pos = 1, 5 do list[pos] = table.remove(left, math.random(#left)) .. "," .. pos end
        A.H.ProtoID_SetRoleFormation({ type = 100, heroList = table.concat(list, ";") .. ";" })
    end },
}
local KEYS = { hp = ATTR_TYPE.Hp, atk = ATTR_TYPE.Atk, def = ATTR_TYPE.Def, power = ATTR_TYPE.Power }
local function off(what, ours, game, slack) if math.abs(ours - game) > math.max(slack or 3, game * 1e-6) then return what .. " " .. ours .. " not " .. game .. " " end return "" end
local function wrong()
    local out = ""
    for _, id in ipairs(ids) do
        local e = hd:GetHeroEntityById(id)
        local map = AttrModel.GetAttrByHeroEntity(e)
        for key, kind in pairs(KEYS) do out = out .. off(id .. " " .. key, e.raw[key], map:Find(kind) or 0) end
    end
    local car, sum = DataMgr.Get(CarrierData):GetEntityByBaseId(), 0
    out = out .. off("vehicle", car:Power(), CarrierModel.GetCarrier_Power(), 5)
    for id in S.formations[100].heroListStr:gmatch("(%d+),%d+") do sum = sum + hd:GetHeroEntityById(tonumber(id)).raw.power end
    return out .. off("top bar", DataMgr.Get(RoleData):RoleEntity():Power(), sum + car:Power(), 5)
end
local start = wrong()
check("at the start", start == "", start)
local bad, moved, used = {}, 0, {}
local last = DataMgr.Get(RoleData):RoleEntity():Power()
for n = 1, COUNT do
    local a, h = pick(ACTIONS), pick(ids)
    step(a[1], function() a[2](h) end, 60)
    used[a[1]] = (used[a[1]] or 0) + 1
    local now = DataMgr.Get(RoleData):RoleEntity():Power()
    if now ~= last then moved, last = moved + 1, now end
    local why = wrong()
    if why ~= "" then bad[#bad + 1] = n .. " " .. a[1] .. ": " .. why:sub(1, 160) end
end
local kinds = 0
for _ in pairs(used) do kinds = kinds + 1 end
check(COUNT .. " changes of " .. kinds .. " kinds: every number is right after each one", #bad == 0, #bad .. ": " .. table.concat(bad, " | "):sub(1, 900))
check("they do change the power on the top bar", moved > COUNT / 5, moved)
print("     moved the top bar " .. moved .. " times")
report("power_actions")
