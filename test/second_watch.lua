-- PI-19: every watch in the tables is of type 5; the slot (5 or 6) is what the player picked.
dofile("lib.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 10, 200 end)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local ids = {}
for id in pairs(S.heroes) do ids[#ids + 1] = id end
table.sort(ids)
local a, b = ids[1], ids[2]
local function hero(id) return DataMgr.Get(HeroData):GetHeroEntityById(id) end
local function slots(id) return hero(id):Equip(5) .. "/" .. hero(id):Equip(6) end
S.gear.equip = {}
local w = {}
for i = 1, 6 do
    w[i] = 990000 + i
    S.gear.equip[w[i]] = { id = w[i], star = 0, starExp = 0, heroId = 0, count = 1, equipId = 501, quality = i }
end
step("watches", function() HandlerEquip.SendGetAllEquip() frames(5) end)
local bare = hero(a):Power()
step("first slot", function() HandlerEquip.SendEquipDress(w[1], a, 5) frames(5) end)
local one = hero(a):Power()
step("second slot", function() HandlerEquip.SendEquipDress(w[2], a, 6) frames(5) end)
check("both slots are filled", slots(a) == w[1] .. "/" .. w[2], slots(a))
check("both count", one > bare and hero(a):Power() > one, bare .. " " .. one .. " " .. hero(a):Power())
step("another one in the second slot", function() HandlerEquip.SendEquipReplace(w[3], a, 6) frames(5) end)
check("only the second slot changes", slots(a) == w[1] .. "/" .. w[3] and S.gear.equip[w[2]].heroId == 0, slots(a))
step("the second slot of another hero", function() HandlerEquip.SendEquipDress(w[4], b, 6) frames(5) end)
check("the second slot alone", slots(b) == "0/" .. w[4], slots(b))
step("taken over from the other hero", function() HandlerEquip.SendEquipReplace(w[4], a, 5) frames(5) end)
check("moved to the first slot", slots(a) == w[4] .. "/" .. w[3] and slots(b) == "0/0", slots(a) .. " " .. slots(b))
step("off", function() HandlerEquip.SendEquipTakeOff(w[4]) frames(5) end)
check("the second stays in its slot", slots(a) == "0/" .. w[3], slots(a))
step("one key", function() Api.H.ProtoID_EquipDressOneKey({ heroId = b }) frames(5) end)
check("one key fills both", hero(b):Equip(5) > 0 and hero(b):Equip(6) > 0 and hero(b):Equip(5) ~= hero(b):Equip(6), slots(b))
check("and leaves the other hero alone", slots(a) == "0/" .. w[3], slots(a))
local before = slots(b)
step("one key again", function() Api.H.ProtoID_EquipDressOneKey({ heroId = b }) frames(5) end)
check("nothing better, nothing changes", slots(b) == before, slots(b))
-- a save of an earlier build knows no slots
S.gear.equip[w[3]].place = nil
step("old save", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_GetHeroList) frames(5) end)
check("a watch of an older save sits in the first slot", slots(a) == w[3] .. "/0", slots(a))
step("all off", function() Api.H.ProtoID_EquipTakeOffOneKey({ heroId = b }) frames(5) end)
check("all off", slots(b) == "0/0", slots(b))
report("second_watch")
