-- Long upgrades jump to their next milestone with one button on their own page, for free, and never past the last
-- level of the game. Every page is opened on the strict user interface and its button pressed.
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
local H, cfg = Api.H, Api.cfg
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function trouble()
    local list = {}
    for _, line in ipairs(LOGS) do
        if line:find("ERROR in") or line:find("lua error") or line:find("window .- failed") then list[#list + 1] = line:sub(1, 200) end
    end
    return table.concat(list, "; ")
end

-- the states the jumps start from
H.ProtoID_GetListRoleCore()
H.ProtoID_RoleLeagueList()
S.progress.core.lv, S.progress.core.active = 24, {}
S.progress.trophy, S.progress.gem = 155, 0
for camp = 1, 6 do S.progress.league[camp] = { lv = 44, skill = {} } end
H.ProtoID_SecretTreasureList()
S.misc.treasure[12007] = 5
H.ProtoID_GetAllMonsterInfo()
local titan
for id in pairs(S.behemoth.own) do titan = id end
S.behemoth.own[titan].star = 1
H.ProtoID_PGRoleCarrierList({})
S.carrier.gemLv = 130
frames(5)

-- presses the page's button and answers yes; returns the title it had and the question it asked
local function press(name)
    local made = Api.stepButtons and Api.stepButtons[name]
    local button = made and made.button
    if not button or not button.visible then return nil end
    local title, asked = button.title, nil
    local tip = UIModel.ShowCommonTip
    UIModel.ShowCommonTip = function(data) asked = data end
    PhoneFire(button, "onClick")
    UIModel.ShowCommonTip = tip
    if asked then asked.sureFun() end
    frames(30)
    return title, asked and asked.des
end
local function titleOf(name)
    local made = Api.stepButtons and Api.stepButtons[name]
    if not made then return "no button" end
    return made.button.visible and made.button.title or "hidden"
end

-- one page: open it, press twice, then from the last level see the button gone
-- page = { name, window, data, get = current level, set = put a level, marks = { from the start, after two presses },
--          top = the last level }
local function walk(page)
    local function open()
        UIWindManage.ShowWind(page.window, page.data) frames(30)
        -- the resonance window keeps the tab it showed last, so press the tab as a player would
        if page.window == "WndResonanceMain" then
            UIWindManage.GetWind(page.window):OnListMenuClick(page.data.type) frames(30)
        end
        if page.opened then page.opened(UIWindManage.GetWind(page.window)) frames(30) end
    end
    step("open " .. page.name, open)
    local made = Api.stepButtons and Api.stepButtons[page.name]
    check(page.name .. ": the page has the button", made and made.button.visible == true, titleOf(page.name))
    if made then
        for _, mark in ipairs(page.marks) do
            local title, asked = press(page.name)
            check(page.name .. ": the button names " .. mark, title and title:find(tostring(mark) .. "$") ~= nil, title)
            check(page.name .. ": it asks first", asked and asked:find(tostring(mark), 1, true) ~= nil, asked)
            check(page.name .. ": it is at " .. mark, page.get(page.made or made) == mark, page.get(made))
        end
        if page.after then check(page.name .. ": the button names the next", titleOf(page.name):find(tostring(page.after) .. "$") ~= nil, titleOf(page.name)) end
    end
    local function close()
        if page.close then page.close() end
        UIWindManage.HideWind(page.window) frames(10)
    end
    close()
    page.set(page.top)
    step("open " .. page.name .. " at the top", open)
    check(page.name .. ": no button at the last level", titleOf(page.name) == "hidden", titleOf(page.name))
    check(page.name .. ": nothing goes past it", page.get(Api.stepButtons and Api.stepButtons[page.name]) == page.top, page.get(made))
    close()
end

local camp = function(made) return made and made.page.tabSelect or 1 end
walk({ name = "faction", window = "WndResonanceMain", data = { type = ResonanceModel.Tab_Type.Element },
    get = function(made) return S.progress.league[camp(made)].lv end,
    set = function(top) for c = 1, 6 do S.progress.league[c].lv = top end H.ProtoID_RoleLeagueList() frames(5) end,
    marks = { 50, 100 }, after = 150, top = 300 })
walk({ name = "factionSkill", window = "ElementSkillInfo", data = { element = 1, skillSort = 1, skillLv = 0, isFinalSkill = false },
    get = function() return S.progress.league[1].skill[1] or 0 end,
    set = function(top) S.progress.league[1].skill[1] = top H.ProtoID_RoleLeagueList() frames(5) end,
    marks = { 1, 2 }, after = 3, top = 8 })
walk({ name = "guildTech", window = "WndGuildTechMain",
    get = function() return DataMgr.Get(GuildTechData):GetGuildTechMap()[PROFESSION.All]:Lv() end,
    set = function(top) for c = 1, 5 do S.guildTech.lv[c] = top end H.ProtoID_GuildTechInfo() frames(5) end,
    marks = { 50, 100 }, after = 150, top = 400 })
-- the test screen keeps only a few rows of a long list, so the core page cannot scroll to its own level there
local clickRow = UIModel.ClickListItem
UIModel.ClickListItem = function(list, index) if index < list.numChildren then return clickRow(list, index) end end
walk({ name = "honorCore", window = "WndResonanceMain", data = { type = ResonanceModel.Tab_Type.Core },
    get = function() return S.progress.core.lv end,
    set = function(top)
        S.progress.core.lv, S.progress.core.active = top, {}
        for i = 1, 5 do S.progress.core.active[i] = (1000 + top) * 10 + i end
        H.ProtoID_GetListRoleCore() frames(5)
    end,
    marks = { 50, 100 }, after = 150, top = 150 })
walk({ name = "honorEnhance", window = "WndResonanceMain", data = { type = ResonanceModel.Tab_Type.Trophy },
    get = function() return S.progress.trophy end,
    set = function(top) S.progress.trophy = top H.ProtoID_GetResonanceTrophy() frames(5) end,
    marks = { 200, 250 }, after = 300, top = 2000 })
walk({ name = "honorCauldron", window = "WndResonanceGem",
    get = function() return S.progress.gem end,
    set = function(top) S.progress.gem = top H.ProtoID_GetResonanceGem() frames(5) end,
    marks = { 50, 100 }, after = 150, top = 2000 })
walk({ name = "cauldron", window = "WndCarrierGem",
    get = function() return S.carrier.gemLv end,
    set = function(top) S.carrier.gemLv = top H.ProtoID_PGRoleCarrierList({}) frames(5) end,
    marks = { 150, 200 }, after = 250, top = 2000 })
-- the shared level of the resonance above 240: it stops at what the twelve-star heroes allow (240 + 5 each)
local rows, added = ConfigMgr.Get(ConfigData.BaseHero), 0
for i = 1, rows:GetCount() do
    local r = rows:GetByIndex(i)
    if added < 6 and r and r.officialHero == 1 and r.illustratedOrder > 0 and r.id < 100000 and r.maxStar >= 12 then
        Api.addHero(r.id, 12, 240)
        added = added + 1
    end
end
S.progress.high = { lv = 248, small = 3 }
HandlerHero.SendGetHeroList()
H.ProtoID_GetResonanceInfo()
H.ProtoID_ResonanceHigh()
frames(10)
walk({ name = "resonance", window = "WndResonanceMain", data = { type = ResonanceModel.Tab_Type.Center },
    get = function()
        local rd = DataMgr.Get(ResonanceData)
        return rd:GetHighLv() + rd:GetHighSmallLv() / 100          -- the small steps start over
    end,
    set = function(top) S.progress.high.lv, S.progress.high.small = top, 0 H.ProtoID_ResonanceHigh() frames(5) end,
    marks = { 250, 255 }, after = 260, top = 270 })
walk({ name = "treasure", window = "WndSecretTreasureProperty",
    data = { id = 12007, star = 5, isHave = true, rollList = { 12007 }, curPos = 1 },
    get = function() return S.misc.treasure[12007] end,
    set = function(top) S.misc.treasure[12007] = top H.ProtoID_SecretTreasureList() frames(5) end,
    marks = { 10, 15 }, after = 20, top = 20 })

-- the Behemoth stops at each star that unlocks a skill
walk({ name = "behemoth", window = "WndCarrierMonsterMain",
    -- the page opens on its first Behemoth; pick the owned one
    opened = function(w)
        for i, monster in ipairs(w.MonsterInfos) do
            if monster.id == titan then w.SelectIndex = i end
        end
        w:SetMonsterSelect(true)                    -- without building its 3D scene
    end,
    -- the test has no 3D scene for the page to take down
    close = function() UIWindManage.GetWind("WndCarrierMonsterMain").MonsterScene = {} end,
    data = { MonsterInfos = TiTanMonsterModel.GetAllShowMonster(), SceneMonsterParent = {}, curMonsterScene = {},
        ObjModel_Item = {}, select_monster_id = titan },
    get = function() return S.behemoth.own[titan].star end,
    set = function(top) S.behemoth.own[titan].star = top H.ProtoID_GetAllMonsterInfo() frames(5) end,
    marks = { 10, 25 }, after = 50, top = 1000 })

check("no script error", trouble() == "", trouble())
report("milestones")
