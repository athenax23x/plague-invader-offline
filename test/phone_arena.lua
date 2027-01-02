-- The Arena page with its series, the result window of a round and the controls of an Arena fight, on the strict user
-- interface (phone_ui.lua): every position, name and property the mod uses has to exist on the phone.
PHONE = true
dofile("lib.lua")
ENDLESS_TIMERS = true
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    S.readSystems = { [1000] = true, [1600] = true }
end)
frames(60)
local CS, api = PhoneState, package.loaded["Offline/Server"].Api
local S, series = api.save(), api.series
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local seen = 0
local function trouble()
    local list = {}
    for i = seen + 1, #LOGS do
        if LOGS[i]:find("ERROR in") or LOGS[i]:find("lua error") or LOGS[i]:find("failed") then list[#list + 1] = LOGS[i]:sub(1, 400) end
    end
    seen = #LOGS
    return table.concat(list, "; ")
end
local function part(name, fn, n)
    local good, why = xpcall(fn, debug.traceback)
    frames(n or 20)
    local errors = trouble()
    check(name, good and errors == "", good and errors or why)
end
trouble()

local page
part("the Arena opens", function()
    UIWindManage.ShowWind("ArenaMain", { type = ARENA_TAB.Arena })
    frames(20)
    local main = UIWindManage.GetWind("ArenaMain")
    if main.curTab ~= ARENA_TAB.Arena then main:OnListMenuClick(ARENA_TAB.Arena) end
    frames(20)
    page = main.curItem
end)
local c = series.controls[page]
check("the page has the buttons of the series", c ~= nil, "")
if not c then report("phone_arena") os.exit(1) end
local function press(plate) if plate.root.visible then PhoneFire(plate.root, "onClick") end end
check("one fight at first", c.length.root.title == "Seri: BO1" and not c.go.root.visible and not c.quit.root.visible, c.length.root.title)
part("the length is pressed", function() press(c.length) end)
check("best of three", c.length.root.title == "Seri: BO3" and series.length() == 3, c.length.root.title)
-- the news, a rival's card, its profile and its last fights, up to the card and the fights of the one it fought
local function top(name) return UIWindManage.IsShowWind(name) and UIWindManage.GetWind(name) or nil end
check("the news stand where the next round does", c.news.root.visible and c.news.root.title:find("^Kabar") ~= nil and c.news.root.x == c.go.root.x, c.news.root.title)
part("the news are pressed", function() press(c.news) end)
local paper = top("NoticeMain")
check("they are on the screen", paper ~= nil and paper.treeNotice.numChildren == 8, paper and paper.treeNotice.numChildren)
for i = 1, 4 do
    part("page " .. i .. " of the news", function()
        local tab = paper.treeNotice:GetChildAt(i * 2 - 2)
        tab.selected = true
        paper:OnTreeItemClick({ data = tab })
    end)
    check("page " .. i .. " has text", paper.selectIndex == i and paper.treeNotice:GetChildAt(i * 2 - 1).visible
        and #paper.treeNotice:GetChildAt(i * 2 - 1).txtDes:GetChild("txtDes").text > 5, paper.selectIndex)
end
part("the news are closed", function() paper:OnBtnClose() end)
check("and gone", top("NoticeMain") == nil and c.news.root.title == "Kabar", c.news.root.title)
part("a rival's card opens", function()
    UIWindManage.ShowWind("ChatPlayerInfo", { data = DataMgr.Get(ArenaData):GetTargetList()[1], type = OTHER_ROLE_INFO_TYPE.Arena, formationType = FORMATION_LOG_TYPE.Defense })
end)
local card = top("ChatPlayerInfo")
check("with style and record", card and card.txtServer.text:find("^Gaya: ") and card.txtGuild.text:find("^Menang ") and card.BtnChat.title == "Profil", card and card.txtServer.text)
part("the profile is pressed", function() PhoneFire(card.BtnChat, "onClick") end)
check("the profile is there", top("NoticeMain") ~= nil and top("NoticeMain").treeNotice.numChildren == 8, "")
part("and closed", function() top("NoticeMain"):OnBtnClose() UIWindManage.HideWind("ChatPlayerInfo") end)
part("a well known rival's card opens", function()
    local who = api.ladder.who(20)
    local entity = ArenaRankEntity.New()
    entity:Parse({ id = -who, roleId = -who, serId = 1, rank = 20, power = 5, score = 5, name = api.robotName(who), lv = 100, vipLv = 0,
        icon = api.cfg("BaseArenaNpc", who).icon, headFrame = 0, curHead = 0, image = 0, designation = 0, guildName = "", guildId = 0 })
    UIWindManage.ShowWind("ChatPlayerInfo", { data = entity, type = OTHER_ROLE_INFO_TYPE.Arena, formationType = FORMATION_LOG_TYPE.Defense })
end)
part("the last fights are pressed", function() PhoneFire(top("ChatPlayerInfo").BtnFight, "onClick") end)
local log_ = top("WndBattleLog")
check("they are there and the card is gone", log_ ~= nil and top("ChatPlayerInfo") == nil and #log_.skyArenaRecordEntityList > 0, "")
part("one of them is pressed", function() log_:OnItemClick(log_.skyArenaRecordEntityList[1]) end)
card = top("ChatPlayerInfo")
check("the card of the other one has a strength", card and #card.btnPower.title > 1, card and card.btnPower.title)
part("and its last fights", function() PhoneFire(card.BtnFight, "onClick") end)
part("closed", function() UIWindManage.HideWind("WndBattleLog") end)

-- nothing of the page may lie under the buttons, and no button on another
local function box(o) return { o.x, o.y, o.x + o.width, o.y + o.height, o.name } end
local function small(o)                 -- the game's button is drawn smaller, around its middle
    local w, h = o.width * o.scaleX, o.height * o.scaleY
    return { o.x + (o.width - w) / 2, o.y + (o.height - h) / 2, o.x + (o.width + w) / 2, o.y + (o.height + h) / 2, o.title }
end
local boxes = { small(c.length.root), small(c.go.root), small(c.quit.root), small(c.mode.root), box(c.sizes), small(c.pick.root) }
for _, name in ipairs({ "txtCD", "btnRule", "listMenu", "btnReward", "btnRank", "btnShop", "comRankList", "btnTimesRemain", "btnRfresh" }) do boxes[#boxes + 1] = box(page[name]) end
for i = 1, 6 do
    check("button " .. i .. " is on the page", boxes[i][1] >= 0 and boxes[i][3] <= 1080, boxes[i][1] .. " " .. boxes[i][3])
    for k = i + 1, #boxes do
        local a, b = boxes[i], boxes[k]
        check("button " .. i .. " is clear of " .. (k > 5 and tostring(b[5]) or "button " .. k), a[3] <= b[1] or b[3] <= a[1] or a[4] <= b[2] or b[4] <= a[2],
            (b[5] or "") .. " " .. table.concat({ a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4] }, " "))
    end
end

check("the Arena is tactical at first", api.pace.settings().on and c.mode.root.title == "Mode: taktis", c.mode.root.title)
part("the other mode is pressed", function() press(c.mode) end)
check("the Arena of the game itself", not api.pace.settings().on and c.mode.root.title == "Mode: asli", c.mode.root.title)
check("which has no sizes to choose", not c.sizes.visible, "")
part("and back", function() press(c.mode) end)
check("tactical again", api.pace.settings().on and c.sizes.visible, "")

---------------------------------------------------------------- the reserve the player pins (Build 21.3)
S.heroes[105] = { id = 105, baseId = 10001, star = 3, lv = 10, lock = 0 }
S.heroes[106] = { id = 106, baseId = 20001, star = 3, lv = 10, lock = 0 }
part("the page is drawn again", function() press(c.mode) end)
part("and back", function() press(c.mode) end)
check("the reserve is automatic at first", c.pick.root.title == "Cadangan: otomatis", c.pick.root.title)
local PICKER = "WndPotentialSkillSelectNew"
local function picker() return UIWindManage.IsShowWind(PICKER) and UIWindManage.GetWind(PICKER) or nil end
part("Cadangan is pressed", function() press(c.pick) end)
local list = picker()
local options = list and list.data.choice or {}
check("the game's own list opens with automatic and every candidate", list ~= nil and #options == 1 + #api.bvb.candidates() and options[1].name == "Otomatis",
    list and #options)
check("the strongest off the field is first and marked as the recommendation", options[2] and options[2].name == api.bvb.name(api.bvb.recommended()) and
    options[2].text:find("Rekomendasi") ~= nil, options[2] and options[2].text)
check("each with the sign of its role and its stars", options[2] and options[2].icon:find("^tex://") and options[2].text:find("^Bintang %d+"), options[2] and options[2].icon)
part("the recommended one is chosen", function() list:OnItemClick({ data = { data = 2 } }) frames(3) end)
check("which pins the strongest hero off the field", api.bvb.picked() == api.bvb.recommended() and c.pick.root.title == "Cadangan: " .. api.bvb.name(api.bvb.picked()),
    c.pick.root.title)
check("and the list marks it as in use", list.curSelectSkill == 2, list.curSelectSkill)
part("another candidate is chosen", function() list:OnItemClick({ data = { data = 3 } }) frames(3) end)
check("then the next candidate", options[3] and #api.bvb.candidates() > 1 and api.bvb.picked() == api.bvb.candidates()[2].id and
    c.pick.root.title == "Cadangan: " .. options[3].name, c.pick.root.title)
part("automatic is chosen", function() list:OnItemClick({ data = { data = 1 } }) frames(3) end)
check("back to automatic", api.bvb.picked() == nil and c.pick.root.title == "Cadangan: otomatis" and list.curSelectSkill == 1, c.pick.root.title)
part("the list is closed", function() UIWindManage.HideWind(PICKER) end)
check("and gone", picker() == nil, "")

---------------------------------------------------------------- the sizes of the large models, in the game's settings
local sight = api.sight
check("a new player's sizes", sight.settings().behemoth == 75 and sight.settings().mecha == 85, "")
local function chosen(kind)
    local list = {}
    for i = 1, 3 do
        local one = UIWindManage.GetWind("WndSettingUI").sight[kind]:GetChild("check" .. i)
        if one:GetController("Ctrl_Select").selectedIndex == 1 then list[#list + 1] = one.title end
    end
    return table.concat(list, " ")
end
part("the gear opens the game's settings", function() PhoneFire(c.sizes, "onClick") end, 20)
local options = UIWindManage.GetWind("WndSettingUI")
check("with a row for each", options.sight ~= nil and options.sight.behemoth ~= nil and options.sight.mecha ~= nil, "")
check("its own rows are still first", options.itemQuality == options.ComCheckList:GetChildAt(0) and options.ComCheckList.numItems == 6, options.ComCheckList.numItems)
check("the sizes of now are ticked", chosen("behemoth") == "75%" and chosen("mecha") == "85%", chosen("behemoth") .. " " .. chosen("mecha"))
do
    -- the list grows with its rows and pushes the buttons down; the window is drawn for four rows with 60 between them
    local list, seen, high = options.ComCheckList, 0, -60
    for i = 0, list.numItems - 1 do
        local row = list:GetChildAt(i)
        if row.visible then seen, high = seen + 1, high + row.height + 60 end
    end
    check("from the Arena it shows these two rows alone", seen == 2 and options.sight.behemoth.visible and options.sight.mecha.visible and list.foldInvisibleItems, seen)
    check("the rows fit into the window", high <= 704, high)
end
part("the original size is chosen", function() PhoneFire(options.sight.behemoth:GetChild("check3"), "onClick") end)
check("for the Behemoth alone", sight.settings().behemoth == 100 and sight.settings().mecha == 85 and chosen("behemoth") == "100%" and chosen("mecha") == "85%", chosen("behemoth"))
part("and one for the Mecha, twice", function() for _ = 1, 2 do PhoneFire(options.sight.mecha:GetChild("check1"), "onClick") end end)
check("one size at a time", chosen("mecha") == "75%" and S.sight.mecha == 75, chosen("mecha"))
part("the window is closed and opened again", function() options:OnCloseClick() frames(20) PhoneFire(c.sizes, "onClick") end, 20)
options = UIWindManage.GetWind("WndSettingUI")
check("the choice is kept and no row came twice", chosen("behemoth") == "100%" and chosen("mecha") == "75%" and options.ComCheckList.numItems == 6, options.ComCheckList.numItems)
part("reset is pressed", function() PhoneFire(options.sight.reset, "onClick") end)
check("the sizes a new player has", chosen("behemoth") == "75%" and chosen("mecha") == "85%", chosen("behemoth") .. " " .. chosen("mecha"))
S.sight = { behemoth = 40, mecha = "x" }
check("a save with nonsense starts with them too", sight.settings().behemoth == 75 and sight.settings().mecha == 85, "")
part("the settings are closed", function() options:OnCloseClick() end, 20)

local data = DataMgr.Get(ArenaData)
part("a series starts", function()
    local t = data:GetTargetList()[1]
    HandlerArena.SendArenaAttack(t:RoleId(), t:Rank(), data:GetSelfData():Rank())
end, 40)
check("round one is running", series.state() and series.state().fight ~= nil, "")

---------------------------------------------------------------- the controls of the fight
local pace, field, prepare, hands, brain = api.pace, api.field, api.prepare, api.hands, api.brain
local fight = UIWindManage.GetWind("WndBattleFighting")
local run = pace.run
check("the fight runs on the mod's clock", run ~= nil and run.window == fight, "")
local function says() return fight.btnSpeed:GetController("Ctrl_Type").selectedIndex .. " " .. fight.btnSpeed:GetChild("text").text end
check("the game's speed button says 0,75x", says() == "8 0,75x", says())
part("it is pressed", function() PhoneFire(fight.btnSpeed, "onClick") end, 3)
check("then it shows the game's own 1x", pace.settings().rate == 1 and fight.btnSpeed:GetController("Ctrl_Type").selectedIndex == 9, says())
part("Auto is pressed", function() PhoneFire(fight.btnAuto, "onClick") end, 3)
check("ultimates by hand, on the game's button", not pace.settings().auto and fight.btnAuto:GetController("Ctrl_Type").selectedIndex == 6, fight.btnAuto:GetController("Ctrl_Type").selectedIndex)
part("and again", function() PhoneFire(fight.btnAuto, "onClick") end, 3)
check("by themselves again", pace.settings().auto and fight.btnAuto:GetController("Ctrl_Type").selectedIndex == 13, "")

-- No heroes stand on the field in this simulator, so two stand in: what is drawn and pressed has to exist on the phone.
if run then
    local function hero(uid, camp, x, z)
        local u = { _basePos = { x = x, y = 0, z = z }, _monsterInfo = { _profession = 1 }, _preferenceTAG = {} }
        local values = { hp = 10, maxHp = 10, def = 1, radius = 0.6 }
        local skills = { GetNormalRadius = function() return 0.6 end, GetReadySkill = function() end }
        for name, value in pairs({ GetUid = uid, GetCamp = camp, GetUnitType = 1, GetCfgID = uid, GetBPFlag = 1, SymbioticTag = false, IsDead = false,
            IsAction = true, CheckBattleIn = false }) do u[name] = function() return value end end
        function u:CurFsmType() return 3 end
        for _, name in ipairs({ "TryGetSymbioticUnit", "GetForceUnit", "GetCurTarget", "SetAgetPos", "UpdateBasePos", "SetFormationPos", "UpdateRender" }) do u[name] = function() end end
        function u:GetSkillMgr() return skills end
        function u:GetParam(k) return values[k] end
        function u:GetCurPos() return self._basePos end
        function u:SetPos(p) self._basePos = { x = p.x, y = p.y, z = p.z } end
        return u
    end
    local mine, theirs = hero(1, 1, 31.7, 20), hero(2, 2, 39.8, 20)
    local zone = run.zone
    local kept = { zone._attackerTeam, zone._curTargetTeam, zone._bfZoneState, zone._cameraMgr }
    local function team(unit, x) return { _tbUnits = { unit }, _teamLeader = hero(9, unit:GetCamp(), x, 20), UpdateRender = function() end,
        GetBehemoth = function() end } end
    rawset(zone, "_attackerTeam", team(mine, 28)) rawset(zone, "_curTargetTeam", team(theirs, 43.5))
    rawset(zone, "_bfZoneState", require("Battle.DefineEnum").EZoneState.EMoveToNode)
    rawset(UnityEngine.Screen, "width", 1080) rawset(UnityEngine.Screen, "height", 1920) rawset(Stage.inst, "height", 1920)
    local input = UnityEngine.Input
    for _, name in ipairs({ "GetMouseButtonDown", "GetMouseButtonUp", "GetMouseButton" }) do rawset(input, name, function() return false end) end
    rawset(input, "mousePosition", Vector3.New(0, 0, 0))
    local camera = {}
    function camera:ScreenPointToRay(p)
        local right, up = (p.x - 540) * 0.00917, (p.y - 960) * 0.00917
        return { origin = { x = 35.07 - 19.28 + 0.766 * up, y = 22.98 + 0.643 * up, z = 20 - right }, direction = { x = 0.643, y = -0.766, z = 0 } }
    end
    rawset(zone, "_cameraMgr", { _mainCamera = camera, OnUpdate = function() end })
    local update = zone.OnBattleUpdate
    rawset(zone, "OnBattleUpdate", function() end)
    part("the preparation opens", function() run.hold() end, 5)
    check("both teams wait", prepare.on and prepare.side[1][mine] ~= nil and prepare.side[2][theirs] ~= nil, "")
    local ready
    for i = 0, fight.numChildren - 1 do
        local one = fight:GetChildAt(i)
        if CS[one].source == "公共ICON/BtnCommon" and one.title == "Siap" then ready = one end
    end
    check("the game's button says Siap", ready ~= nil, "")
    prepare.chosen = mine
    local function frame() for _, fn in ipairs(pace.onFrame) do fn(run, 0.03) end end
    part("a chosen hero shows its plans", frame, 0)
    local drawn = {}
    for i = 0, fight:GetChildAt(0).numChildren - 1 do
        local one = fight:GetChildAt(0):GetChildAt(i)
        if one.visible then drawn[one.name ~= "" and one.name or "circle"] = (drawn[one.name ~= "" and one.name or "circle"] or 0) + 1 end
    end
    check("30 places, its own, its reach and an arrow", (drawn.pz_xuanzhong_01 or 0) >= 31 and drawn.img_battle_arrow_01 and drawn.circle == 1,
        tostring(drawn.pz_xuanzhong_01) .. " " .. tostring(drawn.img_battle_arrow_01) .. " " .. tostring(drawn.circle))
    if ready then part("Siap is pressed", function() PhoneFire(ready, "onClick") end, 2) end
    local gone = true
    for i = 0, fight.numChildren - 1 do gone = gone and fight:GetChildAt(i) ~= ready end
    check("the fight may start", gone and not prepare.on and run.hold == nil and field.hand == hands.hand, "")
    brain.scout({ mine, theirs })
    part("a hero of the fight is chosen", function() hands.chosen = mine brain.mind[mine].order = { kind = "move", x = 33, z = 18 } frame() end, 0)
    local let
    for i = 0, fight.numChildren - 1 do
        local one = fight:GetChildAt(i)
        if CS[one].source == "战斗界面/BtnIcon" and one.x == 374 then let = one end
    end
    check("the button that lets it go is there", let and let.visible, "")
    if let then part("it is pressed", function() PhoneFire(let, "onClick") end, 0) end
    check("the hero is on its own again", brain.mind[mine].order == nil, "")
    hands.chosen, field.hand = nil, nil
    rawset(zone, "OnBattleUpdate", update)
    for i, name in ipairs({ "_attackerTeam", "_curTargetTeam", "_bfZoneState", "_cameraMgr" }) do rawset(zone, name, kept[i]) end
end

---------------------------------------------------------------- the result of a round
part("round one is won", function() HandlerBattle.SendBattleEndResult(1, BattleType.ENArena, fightId(BattleType.ENArena)) end)
local window = UIWindManage.GetWind("WndBattleSettlement")
check("the plain win page", window and window.type == 1, window and window.type)
check("with the score", window and window.titleTxt.text == "BO3  1-0", window and window.titleTxt.text)
part("it closes", function() window:OnCloseClick() end, 40)
check("the fight is gone", not UIWindManage.IsShowWind("WndBattleSettlement") and not UIWindManage.IsShowWind("WndBattleFighting"), "")
if not UIWindManage.IsShowWind("ArenaMain") then UIWindManage.ShowWind("ArenaMain", { type = ARENA_TAB.Arena }) frames(20) end
check("the next round is offered with the score", c.go.root.visible and c.go.root.title == "Lanjut ronde 2" and c.length.root.title == "BO3  1-0",
    c.go.root.title .. " " .. c.length.root.title)
S.arena.used, S.items[MONEY_TYPE.Arena_Battle] = 20, nil
part("it is pressed without a ticket left", function() press(c.go) end, 60)
check("the formation opens", UIWindManage.IsShowWind("WndBattleFormation"), "")
local formation = UIWindManage.GetWind("WndBattleFormation")
part("round two starts from there", function() formation.data.callBack() end, 60)
check("it runs", series.state().fight ~= nil and series.state().round == 2, "")
part("round two is lost", function() HandlerBattle.SendBattleEndResult(0, BattleType.ENArena, fightId(BattleType.ENArena)) end)
window = UIWindManage.GetWind("WndBattleSettlement")
check("the page of a defeat with the score", window and window.type == 0 and window.titleTxt.text == "BO3  1-1", window and window.titleTxt.text)
part("it closes too", function() window:OnCloseClick() end, 40)
UIWindManage.HideWind("WndBattleFormation")
if not UIWindManage.IsShowWind("ArenaMain") then UIWindManage.ShowWind("ArenaMain", { type = ARENA_TAB.Arena }) end
frames(20)
part("round three is won", function()
    local run = series.state()
    HandlerArena.SendArenaAttack(-run.id, run.rank, data:GetSelfData():Rank())
    frames(40)
    HandlerBattle.SendBattleEndResult(1, BattleType.ENArena, fightId(BattleType.ENArena))
end)
window = UIWindManage.GetWind("WndBattleSettlement")
check("the last round has the three cards", window and window.type == 2 and window.titleTxt.text == "BO3  2-1", window and window.type)
part("a card is turned", function() window:TurnCard(0) end)
part("and it closes", function() window:OnCloseClick() end, 40)
check("the series is over", series.state() == nil and not c.go.root.visible and c.length.root.title == "Seri: BO3", c.length.root.title)

S.arena.used = 0
part("another series, one round", function()
    local t = data:GetTargetList()[1]
    HandlerArena.SendArenaAttack(t:RoleId(), t:Rank(), data:GetSelfData():Rank())
    frames(40)
    HandlerBattle.SendBattleEndResult(0, BattleType.ENArena, fightId(BattleType.ENArena))
    frames(20)
    UIWindManage.GetWind("WndBattleSettlement"):OnCloseClick()
end, 40)
part("giving up is pressed", function() press(c.quit) end)
check("it asks first", series.state() ~= nil and c.quit.root.title == "Yakin?", c.quit.root.title)
part("and again", function() press(c.quit) end)
check("then the series is over", series.state() == nil and not c.quit.root.visible, "")
report("phone_arena")
