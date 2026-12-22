-- Hero Return / Rollback (system 180): verify Misc.lua ProtoID_HeroRollBack resets star/level, refunds valid items, skips invalid IDs.
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local Server = package.loaded["Offline/Server"]
local S, A = Server.Data(), Server.Api
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- 1. System 180 unlocked
check("system 180 not in PENDING", not Server.PENDING[18000], Server.PENDING[18000])

-- 2. Prepare a hero raised above its base star with valid non-currency item + invalid item ID 23
local h = A.addHero(10014)
local base = A.cfg("BaseHero", h.baseId)
h.lv = 40
h.star = base.star + 2
h.upStarExpend = "23,12;250,3"
local item250Before = S.items[250] or 0
step("sync heroes", function() HandlerHero.SendGetHeroList() end)

-- 3. Roll back the hero (must not crash on invalid item 23)
step("hero rollback", function() HandlerHero.SendHeroRollBack(h.id) end)
local hd = DataMgr.Get(HeroData)
local he = hd:GetHeroEntityById(h.id)
check("hero reset to lv 1 and base star",
    h.lv == 1 and h.star == base.star and h.upStarExpend == nil and he:Level() == 1 and he:Star() == base.star,
    tostring(h.lv) .. ":" .. tostring(h.star))
check("rollback refunds valid item 250 and skips invalid 23",
    (S.items[250] or 0) == item250Before + 3 and S.items[23] == nil,
    tostring(S.items[250]) .. "/" .. tostring(S.items[23]))

-- 4. Rolling back again at base star must fail without changing hero or items
local before250 = S.items[250] or 0
step("rollback at base star", function() HandlerHero.SendHeroRollBack(h.id) end)
check("rollback refused at base star", h.star == base.star and (S.items[250] or 0) == before250, S.items[250])

report("hero_return")
