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
check("one fight at first", c.length.text.text == "Seri: BO1" and not c.go.root.visible and not c.quit.root.visible, c.length.text.text)
part("the length is pressed", function() press(c.length) end)
check("best of three", c.length.text.text == "Seri: BO3" and series.length() == 3, c.length.text.text)
-- nothing of the page may lie under the buttons, and no button on another
local function box(o) return { o.x, o.y, o.x + o.width, o.y + o.height, o.name } end
local boxes = { box(c.length.root), box(c.go.root), box(c.quit.root) }
for _, name in ipairs({ "txtCD", "btnRule", "listMenu", "btnReward", "btnRank", "btnShop", "comRankList", "btnTimesRemain", "btnRfresh" }) do boxes[#boxes + 1] = box(page[name]) end
for i = 1, 3 do
    for k = i + 1, #boxes do
        local a, b = boxes[i], boxes[k]
        check("button " .. i .. " is clear of " .. (k > 3 and tostring(b[5]) or "button " .. k), a[3] <= b[1] or b[3] <= a[1] or a[4] <= b[2] or b[4] <= a[2],
            (b[5] or "") .. " " .. table.concat({ a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4] }, " "))
    end
    local t = ({ c.length, c.go, c.quit })[i].text
    check("the text of button " .. i .. " fits", t.width <= boxes[i][3] - boxes[i][1], t.width)
end

local data = DataMgr.Get(ArenaData)
local fighting
part("a series starts", function()
    local t = data:GetTargetList()[1]
    HandlerArena.SendArenaAttack(t:RoleId(), t:Rank(), data:GetSelfData():Rank())
end, 40)
check("round one is running", series.state() and series.state().fight ~= nil, "")

---------------------------------------------------------------- the controls of the fight
local pace, tactics = api.pace, api.tactics
local fight = UIWindManage.GetWind("WndBattleFighting")
local tempo = pace.controls[fight]
check("the fight has the button of the tempo", tempo ~= nil and tempo.tempo.root.visible, "")
local function every(plate, found)          -- every button the mod drew, deepest first
    found = found or {}
    if type(plate) == "table" and not CS[plate] then
        if plate.root and plate.set then found[#found + 1] = plate return found end
        for _, one in pairs(plate) do every(one, found) end
    end
    return found
end
if tempo then
    part("the panel of the tempo opens", function() press(tempo.tempo) end)
    check("it is open", tempo.panel.visible, "")
    for i, plate in ipairs(every(tempo)) do
        if plate ~= tempo.tempo then
            part("tempo button " .. i .. ": " .. plate.text.text, function() press(plate) press(plate) end, 3)
            check("its text fits: " .. plate.text.text, plate.text.width <= plate.w, plate.text.width .. "/" .. plate.w)
        end
    end
end

local panel = tactics.controls[fight]
check("the fight has the button of the team", panel ~= nil and panel.team.root.visible, "")
if panel then
    part("the panel of the team opens", function() press(tempo.pause) press(panel.team) end, 3)
    check("it is open and the other one shut", panel.info.root.visible and not tempo.panel.visible, "")
    -- no heroes stand on the field here, so the row of the chosen hero is left to tactics.lua
    for i, plate in ipairs(every({ panel.all })) do
        if plate.root.visible then
            part("panel button " .. i .. ": " .. plate.text.text:gsub("\n", " "), function() press(plate) end, 3)
            check("its text fits: " .. plate.text.text:gsub("\n", " "), plate.text.width <= plate.w and plate.text.height <= plate.h, plate.text.width .. "x" .. plate.text.height)
        end
    end
    part("it is shut", function() press(panel.shut) end)
end

---------------------------------------------------------------- the result of a round
part("round one is won", function() HandlerBattle.SendBattleEndResult(1, BattleType.ENArena, fightId(BattleType.ENArena)) end)
local window = UIWindManage.GetWind("WndBattleSettlement")
check("the plain win page", window and window.type == 1, window and window.type)
check("with the score", window and window.titleTxt.text == "BO3  1-0", window and window.titleTxt.text)
part("it closes", function() window:OnCloseClick() end, 40)
check("the fight is gone", not UIWindManage.IsShowWind("WndBattleSettlement") and not UIWindManage.IsShowWind("WndBattleFighting"), "")
if not UIWindManage.IsShowWind("ArenaMain") then UIWindManage.ShowWind("ArenaMain", { type = ARENA_TAB.Arena }) frames(20) end
check("the next round is offered with the score", c.go.root.visible and c.go.text.text == "Lanjut ronde 2" and c.length.text.text == "BO3  1-0",
    c.go.text.text .. " " .. c.length.text.text)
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
check("the series is over", series.state() == nil and not c.go.root.visible and c.length.text.text == "Seri: BO3", c.length.text.text)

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
check("it asks first", series.state() ~= nil and c.quit.text.text == "Yakin?", c.quit.text.text)
part("and again", function() press(c.quit) end)
check("then the series is over", series.state() == nil and not c.quit.root.visible, "")
report("phone_arena")
