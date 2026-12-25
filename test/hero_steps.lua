-- A hero, the gear it wears and its toy go up one milestone for each press, never past the last level of the game.
-- The pages of one piece (refine, set stars, toy stars) have the same kind of button. Strict user interface.
PHONE = true
dofile("lib.lua")
ENDLESS_TIMERS = true
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.readSystems = { [1000] = true, [1600] = true }
end)
frames(60)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local cfg = Api.cfg
local ed = DataMgr.Get(EquipData)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function trouble()
    local list = {}
    for _, line in ipairs(LOGS) do
        if line:find("ERROR in") or line:find("lua error") or line:find("window .- failed") then list[#list + 1] = line:sub(1, 200) end
    end
    return table.concat(list, "; ")
end

-- a hero with potentials and awakening, gear for every place and a stack of one toy
local hero = Api.addHero(30019)
local base = cfg("BaseHero", hero.baseId)
local startStar = hero.star
local places, items = {}, ConfigMgr.Get(ConfigData.BaseItem)
for i = 1, items:GetCount() do
    local item = items:GetByIndex(i)
    local rune = item and item.type == ITEM_TYPE.Rune and cfg("BaseRune", item.effectValue1)
    if rune and rune.attrId > 0 and rune.quality == 1 and not places[rune.type] then
        places[rune.type] = item.id
        Api.grant({ { a = item.id, b = 1 } })
    end
end
Api.grant({ { a = 1502000, b = 2 }, { a = 3006010, b = 1 } })
HandlerHero.SendGetHeroList()
frames(10)

local function toyTop(id)
    local n = 0
    while cfg("BaseToyStar", id * 100 + n + 1) do n = n + 1 end
    return n
end
local function worn(kind, heroId)
    local list = {}
    for _, g in pairs(S.gear[kind]) do
        if g.heroId == heroId then list[#list + 1] = g end
    end
    return list
end
local function setStarRow(g, star) return cfg("BaseEquipmentSetStar", g.setId * 100 + star) end

-- every value over what the game has a row for
local function beyond()
    local list = {}
    local function bad(text) list[#list + 1] = text end
    local star = cfg("BaseHeroStar", hero.baseId * 100 + hero.star)
    if hero.star > base.maxStar or not star then bad("star " .. hero.star) end
    if star and hero.lv > star.maxLv then bad("level " .. hero.lv .. "/" .. star.maxLv) end
    local rows, kinds = ConfigMgr.Get(ConfigData.BasePotential), ConfigMgr.Get(ConfigData.BasePotentialType)
    for i = 1, rows:GetCount() do
        local row = rows:GetByIndex(i)
        local own = row.heroid == hero.baseId and (S.progress.potential[hero.id] or {})[row.sort]
        if own and row.level == 0 and own.level > kinds:GetById(row.group).levelMax then
            bad("potential " .. row.sort .. ": " .. own.level)
        end
    end
    for _, kind in ipairs({ "rune", "equip" }) do
        for _, g in pairs(S.gear[kind]) do
            if not cfg(kind == "rune" and "BaseRune" or "BaseEquip", g.equipId * 100 + g.quality) then bad(kind .. " quality " .. g.quality) end
            if (g.star or 0) > 0 and not cfg("BaseEquipStar", g.equipId * 100 + g.star) then bad(kind .. " refine " .. g.star) end
            if (g.setId or 0) > 0 then
                local row = setStarRow(g, g.setStar or 0)
                if not row then bad("set star " .. tostring(g.setStar))
                elseif (g.star or 0) > row.refineLvMax then bad("refine " .. g.star .. "/" .. row.refineLvMax) end
            end
        end
    end
    for _, g in pairs(S.gear.toy) do
        if g.star > toyTop(g.toyId) then bad("toy " .. g.star .. "/" .. toyTop(g.toyId)) end
    end
    return table.concat(list, ", ")
end

local tip, asked = UIModel.ShowCommonTip
local function press(button)
    asked = nil
    UIModel.ShowCommonTip = function(data) asked = data end
    PhoneFire(button, "onClick")
    UIModel.ShowCommonTip = tip
    if asked then asked.sureFun() end
    frames(30)
    return asked and asked.des
end

---------------------------------------------------------------- the hero window
local entity = DataMgr.Get(HeroData):GetHeroEntityById(hero.id)
check("the game knows the hero", entity ~= nil)
UIWindManage.ShowWind("WndHeroMain", { heroEntity = entity, heroEntityList = { entity }, showIndex = 1, showType = COM_HERO_TYPE.Hero })
frames(30)
local window = UIWindManage.GetWind("WndHeroMain")
window:OnListMenuClick(HREO_TAB.LevelUp) frames(30)
local button = window.offlineMax
check("the hero window has the button", button and button.visible == true, button and button.visible)
-- the game scales its button around the middle
local right = button and button.x + button.width * (1 + button.scaleX) / 2
check("the whole button is on the screen", right and right <= window.width, tostring(right) .. " of " .. window.width)
check("it names the next star", button and button.title == "Ke ★" .. (startStar + 1), button and button.title)
check("it starts inside the limits", beyond() == "", beyond())

local question = press(button)
check("it asks first", question ~= nil, question)
check("one star only", hero.star == startStar + 1, hero.star)
check("the level of that star", hero.lv == cfg("BaseHeroStar", hero.baseId * 100 + hero.star).maxLv, hero.lv)
check("gear is worn", #worn("rune", hero.id) == 4 and #worn("equip", hero.id) == 2 and #worn("toy", hero.id) == 1,
    #worn("rune", hero.id) .. "/" .. #worn("equip", hero.id) .. "/" .. #worn("toy", hero.id))
local low = true                -- the armour is the rainbow set of the role at once (role_gear.lua), from its first step
for _, g in ipairs(worn("rune", hero.id)) do low = low and g.quality == 18 and (g.setStar or 0) == 0 end
check("armour is rainbow with no set star yet, watches go up one step, not to the top",
    low and worn("equip", hero.id)[1].quality == 2, worn("equip", hero.id)[1].quality)
check("the toy goes to 5 stars", worn("toy", hero.id)[1].star == math.min(5, toyTop(6001)), worn("toy", hero.id)[1].star)
check("still inside the limits", beyond() == "", beyond())
check("the window shows the new star", window.heroEntity:Star() == hero.star, window.heroEntity:Star())

local presses, over = 1, ""
while button.visible and presses < 60 and over == "" do
    press(button)
    presses = presses + 1
    over = beyond()
end
check("never past a limit on the way (" .. presses .. " presses)", over == "", over)
check("the button goes away at the end", button.visible == false, presses)
check("top star and level", hero.star == base.maxStar and hero.lv == cfg("BaseHeroStar", hero.baseId * 100 + hero.star).maxLv, hero.star .. "/" .. hero.lv)
local low_potential, count = {}, 0
do
    Api.H.ProtoID_GetPotentialInfo({ heroId = hero.id }) frames(2)
    for sort, row in pairs(DataMgr.Get(PotentialSystemData):GetPotentialCfgByHeroId(hero.id)) do
        count = count + 1
        local cap = cfg("BasePotentialType", row.group).levelMax
        if row.level ~= cap then low_potential[#low_potential + 1] = sort .. ":" .. row.level .. "/" .. cap end
    end
end
check("every potential and the awakening at their last level (" .. count .. ")", count >= 4 and #low_potential == 0, table.concat(low_potential, " "))
local runesDone = true
for _, g in ipairs(worn("rune", hero.id)) do
    local top = (g.setId or 0) > 0 and setStarRow(g, g.setStar)
    runesDone = runesDone and top and not setStarRow(g, g.setStar + 1) and g.star == top.refineLvMax
end
check("set gear at its top stars and refine", runesDone, worn("rune", hero.id)[1].star)
check("watches at the best quality", worn("equip", hero.id)[1].quality == 8 and worn("equip", hero.id)[2].quality == 8, worn("equip", hero.id)[1].quality)
check("the toy at its last star", worn("toy", hero.id)[1].star == toyTop(6001), worn("toy", hero.id)[1].star)
UIWindManage.HideWind("WndHeroMain") frames(10)

---------------------------------------------------------------- the pages of one piece
local function stepButton(name)
    local made = Api.stepButtons and Api.stepButtons[name]
    return made and made.button.visible and made.button or nil
end
local function title(name) local b = stepButton(name) return b and b.title or "no button" end

local spare
Api.grant({ { a = places[1], b = 1 } }) frames(5)
for id, g in pairs(S.gear.rune) do
    if g.heroId == 0 and g.quality == 1 then spare = id end
end
local function openPiece(id, tab)
    HandlerEquip.SendGetAllEquip()
    if HandlerRune.SendGetAllRune then HandlerRune.SendGetAllRune() end
    frames(5)
    UIWindManage.ShowWind("WndEquipGrowUp", { equipEntity = ed:GetRuneEntityById(id), heroEntity = entity })
    frames(30)
    UIWindManage.GetWind("WndEquipGrowUp"):OnListMenuClick(tab) frames(30)
end

openPiece(spare, HREO_TAB.LevelUp)
check("refine page: the button names level 5", title("refine") == "Ke Lv.5", title("refine"))
if stepButton("refine") then press(stepButton("refine")) end
check("refine page: at level 5", S.gear.rune[spare].star == 5, S.gear.rune[spare].star)
check("refine page: the button names level 10", title("refine") == "Ke Lv.10", title("refine"))
UIWindManage.HideWind("WndEquipGrowUp") frames(10)

-- the same piece as set gear: the set stars hold the refine level
local piece = S.gear.rune[spare]
piece.quality = 17
piece.setId = worn("rune", hero.id)[1].setId
for _, g in ipairs(worn("rune", hero.id)) do
    if g.equipId == piece.equipId then piece.setId = g.setId end
end
piece.setStar, piece.star, piece.starExp = 0, 0, 0
openPiece(spare, HREO_TAB.Star)
check("set page: the button names star 1", title("setStar") == "Ke ★1", title("setStar"))
if stepButton("setStar") then press(stepButton("setStar")) end
check("set page: one set star", piece.setStar == 1, piece.setStar)
check("set page: the button names star 2", title("setStar") == "Ke ★2", title("setStar"))
for _ = 1, 8 do
    if UIWindManage.IsShowWind("WndHeroRuneUpStarEnd") then UIWindManage.HideWind("WndHeroRuneUpStarEnd") frames(10) end
    if stepButton("setStar") then press(stepButton("setStar")) end
end
check("set page: no button past the last set star", piece.setStar == 5 and title("setStar") == "no button", piece.setStar)
UIWindManage.CloseWind("WndHeroRuneUpStarEnd")
UIWindManage.HideWind("WndEquipGrowUp") frames(10)

-- a toy from a stack of three
Api.grant({ { a = 3006010, b = 3 } }) frames(5)
local stack
for id, g in pairs(S.gear.toy) do
    if g.heroId == 0 and g.star == 0 then stack = id end
end
UIWindManage.ShowWind("WndToyMain", { toyId = stack, heroEntity = entity }) frames(30)
UIWindManage.GetWind("WndToyMain"):OnListMenuClick(TOY_TAB.UpStar) frames(30)
check("toy page: the button names 5 stars", title("toy") == "Ke ★5", title("toy"))
if stepButton("toy") then press(stepButton("toy")) end
local raised
for id, g in pairs(S.gear.toy) do
    if g.heroId == 0 and g.star == 5 then raised = g end
end
check("toy page: one toy of the stack has 5 stars", raised and raised.count == 1 and S.gear.toy[stack].count == 2 and S.gear.toy[stack].star == 0,
    raised and (raised.count .. "/" .. S.gear.toy[stack].count))
local good, shows = pcall(function() return Api.stepButtons.toy.page._ToyEntity:Id() end)
check("toy page: the page follows the toy that was raised", good and raised and shows == raised.id, shows)
check("still inside the limits", beyond() == "", beyond())

local logged = ""
for line in io.lines("data/offline_log.txt") do
    -- the game writes the last one for a click that was attached without an owner
    if line:find("lua error") or line:find("step button") or line:find("memory leak") then logged = logged .. line:sub(1, 160) .. "; " end
end
check("nothing about an error in the mod's log", logged == "", logged)
check("no script error", trouble() == "", trouble())
report("hero_steps")
