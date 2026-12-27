-- Hero Combo: the way in (city, gallery, hero, Bond), what it takes, the strength it gives on every screen and to both
-- sides of a fight, the six combos whose bonus was missing, and an older save.
dofile("crawl.lua")
local TEAM = { 10005, 20005, 30005, 10010, 20010 }
local STAR = { 5, 5, 5, 9, 9 }                               -- the first three cannot have more
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 30, 1, 90
    S.heroes, S.nextHeroId = {}, 300
    for i, baseId in ipairs(TEAM) do S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = STAR[i], lv = 150, lock = 0 } end
    S.heroCombo = nil                                       -- a save from before this feature
end)
live()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local H, cfg = api.H, api.cfg
api.gearReady()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function entity(id) return DataMgr.Get(HeroData):GetHeroEntityById(id) end
local function ask(id)                                      -- the answer's code
    local code
    local listen = function(c) code = c end
    Event.AddListener("ProtoID_HeroCombo", listen)
    HandlerHero.SendHeroCombo(id)
    frames(3)
    Event.RemoveListener("ProtoID_HeroCombo", listen)
    return code
end
local function count() local n = 0 for _ in pairs(S.heroCombo or {}) do n = n + 1 end return n end

---------------------------------------------------------------- the table
local rows, whole, dearest = ConfigMgr.Get(ConfigData.BaseHeroCombo), true, {}
for i = 1, rows:GetCount() do
    local row = cfg("BaseHeroCombo", rows:GetByIndex(i).id)
    local attr = cfg("BaseAttr", row.attrId1)
    if not attr or attr.hp1 <= 0 or attr.atk1 <= 0 or not cfg("BaseHero", row.hero1) or not cfg("BaseHero", row.hero2) then whole = false print("note", row.id) end
    local d = dearest[row.hero1] or { hp = 0, atk = 0 }
    dearest[row.hero1] = { hp = d.hp + (attr and attr.hp1 or 0), atk = d.atk + (attr and attr.atk1 or 0) }
end
check("all 36 combos have both heroes and a bonus", whole and rows:GetCount() == 36, rows:GetCount())
local even = true
for _, d in pairs(dearest) do even = even and d.hp == 72000 and d.atk == 1800 end
check("every hero can get as much as the others", even)

---------------------------------------------------------------- the way in, and only where there is a combo
UIWindManage.ShowWind("WndHeroBook", { heroEntityList = { 10005, 30014 }, showIndex = 1 }) frames(5)
local book = UIWindManage.GetWind("WndHeroBook")
check("the gallery shows the button on a hero with combos", book.btnCombo.visible == true, book.btnCombo.visible)
step("next hero", function() book:OnRightClick() frames(3) end)
check("and not on one without", book.btnCombo.visible == false, book.btnCombo.visible)
step("back", function() book:OnLeftClick() frames(3) end)
check("and again on the first", book.btnCombo.visible == true, book.btnCombo.visible)
step("press it", function() book:OnComboClick() frames(5) end)
check("it opens the game's own window", UIWindManage.IsShowWind("WndHeroCombo"))
check("with both combos of the hero", #UIWindManage.GetWind("WndHeroCombo").tbCombo == 2)

---------------------------------------------------------------- what it takes
check("an older save has none", count() == 0, count())
local KEYS = { hp = ATTR_TYPE.Hp, atk = ATTR_TYPE.Atk, def = ATTR_TYPE.Def, power = ATTR_TYPE.Power }
local function strengths(what)
    frames(10)
    local out = {}
    for id = 101, 105 do
        local e = entity(id)
        local map = AttrModel.GetAttrByHeroEntity(e)
        for key, kind in pairs(KEYS) do
            local game, ours = map:Find(kind) or 0, e.raw[key]
            check(what .. ": " .. key .. " of " .. e.raw.baseId .. " as on the game's previews", math.abs(game - ours) <= math.max(3, game * 1e-6), ours .. " not " .. game)
        end
        out[id] = { hp = e.raw.hp, atk = e.raw.atk, power = e.raw.power }
    end
    return out
end
local bare = strengths("none")
check("the first one", ask(100051) == 1 and count() == 1, count())
local one = strengths("one")
check("its hero gets the life and attack of the table or more", one[101].hp - bare[101].hp >= 24000 and one[101].atk - bare[101].atk >= 600,
    one[101].hp - bare[101].hp .. " " .. one[101].atk - bare[101].atk)
check("and is stronger for it", one[101].power > bare[101].power, one[101].power - bare[101].power)
for id = 102, 105 do check("hero " .. id .. " gets nothing from it", one[id].hp == bare[id].hp and one[id].power == bare[id].power) end
check("the window knows it is active", HeroModel.GetCombo(10005)[1].haveActive == true and not HeroModel.GetCombo(10005)[2].haveActive)
check("a second press gives nothing more", ask(100051) == 0 and entity(101).raw.hp == one[101].hp, count())
check("one whose second hero was never owned stays shut", ask(100101) == 0 and count() == 1, count())
for _, bad in ipairs({ 0, -1, 1.5, "x", 999999 }) do H.ProtoID_HeroCombo({ comboId = bad }) end
H.ProtoID_HeroCombo({})
frames(3)
check("requests that make no sense change nothing", count() == 1, count())
check("a combo whose bonus was missing", ask(100102) == 1 and entity(104).raw.hp - one[104].hp >= 48000, entity(104).raw.hp - one[104].hp)
ask(100052)
local both = strengths("both")
print("note", "10005 with both: hp +" .. both[101].hp - bare[101].hp, "atk +" .. both[101].atk - bare[101].atk, "power +" .. both[101].power - bare[101].power)
S.heroes[102] = nil                                         -- the other hero of an active combo leaves
api.refreshHeroes()
frames(5)
check("an active combo stays when its other hero is gone", entity(101).raw.hp == both[101].hp, entity(101).raw.hp)
check("closing and reopening", pcall(function() UIWindManage.HideWind("WndHeroCombo") frames(3) UIWindManage.ShowWind("WndHeroCombo", { baseId = 10005 }) frames(5) end)
    and HeroModel.GetCombo(10005)[1].haveActive and HeroModel.GetCombo(10005)[2].haveActive)

---------------------------------------------------------------- the opponents
local function rival()
    local list = { { hero = { id = 8800001, baseId = 10005, star = 5, lv = 150, lock = 0 }, pos = 1, gear = { rune = {}, equip = {}, toy = {} } } }
    return api.fighters(list)[1].record
end
local with = rival()
local kept = S.heroCombo
S.heroCombo = nil
local without = rival()
S.heroCombo = kept
check("an opponent's hero gets the same", with.hp - without.hp == both[101].hp - bare[101].hp, tostring(with.hp) .. " " .. tostring(without.hp))
