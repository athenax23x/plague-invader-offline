-- The bugs of the first phone run of Build 8, on the strict user interface (phone_ui.lua): the map page stopped while it
-- was opened, and with it the bottom menu, the loading screen and every page behind it.
PHONE = true
dofile("lib.lua")
ENDLESS_TIMERS = true
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 14, 9, 80
    S.readSystems = { [1000] = true, [1600] = true }
end)
frames(60)
local CS, Api = PhoneState, package.loaded["Offline/Server"].Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
-- errors since the last call
local seen = 0
local function trouble()
    local list = {}
    for i = seen + 1, #LOGS do
        if LOGS[i]:find("ERROR in") or LOGS[i]:find("lua error") then list[#list + 1] = LOGS[i]:sub(1, 200) end
    end
    seen = #LOGS
    return table.concat(list, "; ")
end
local function step(name, fn, n)
    local good, why = xpcall(fn, debug.traceback)
    frames(n or 10)
    check(name, good, why)
end
local function field(o, name) local good, value = pcall(function() return o[name] end) return good and value or nil end

-- the bottom menu
local main = UIWindManage.GetWind("WndMainUI")
check("the main menu is there after login", main and PhoneDrawn(main))
local errors = trouble()
check("the login has no script error", errors == "", errors)
if not main then os.exit(1) end
local T = MainIconModel.MenuType
for _, page in ipairs({ { "City", T.City }, { "Vehicle", T.Carrier }, { "Exploration", T.World }, { "Heroes", T.Hero }, { "Warpath", T.Risk },
    { "Exploration again", T.World } }) do
    step(page[1] .. " is pressed", function() main:SetMenuClick(page[2]) end, 20)
    local shown = field(main, "curWind")
    check(page[1] .. " is the page on the screen", main.curSelectIndex == page[2] and shown and shown ~= 0 and shown == main.tbWindView[page[2]]
        and PhoneDrawn(shown), main.curSelectIndex)
    local others = {}
    for kind, view in pairs(main.tbWindView) do if kind ~= page[2] and view ~= 0 and view.visible then others[#others + 1] = kind end end
    check(page[1] .. ": the other pages are hidden", #others == 0, table.concat(others, " "))
end
errors = trouble()
check("the pages have no script error", errors == "", errors)

-- Warpath: the Game Machine is back
main:SetMenuClick(T.Risk) frames(20)
local card
for _, one in ipairs(main.curWind.systemOpenItemList) do if one.iTag == BUILD_TYPE.SmallGame then card = one end end
check("the card has the name of the Game Machine", card and card.title == "Game Machine", card and card.title)
step("the card is pressed", function() PhoneFire(card, "onClick") end)
check("the Game Machine opens", UIWindManage.IsShowWind("WndHappyTownMain"))
UIWindManage.HideWind("WndHappyTownMain") frames(5)

-- Titan Core: room for the number
local plain = 366
step("Titan Core", function() UIWindManage.ShowWind("WndCarrierNuclear") end)
local label = UIWindManage.GetWind("WndCarrierNuclear").freeTime
check("the line of the free chances is wide enough", label.width >= plain + 100, label.width)
UIWindManage.HideWind("WndCarrierNuclear") frames(5)

-- the shop shows no tab for the packs that have their own window
step("the shop", function() UIWindManage.ShowWind("DrechargeMain") end)
for _, page in ipairs(DrechargeModel.GeneratePageData()) do check("tab " .. (page.pageName or page.name), page.page ~= 60 or page.pageType ~= DrechargeModel.PageType.Drecharge) end
UIWindManage.HideWind("DrechargeMain") frames(5)

-- the pop-up that offers a monthly fund
for _, fund in pairs(ActivityModel.GetMonthFund()) do
    local info = WelfareModel.GetSignFundInfoByActivityId(fund.id)
    step("offer of fund " .. fund.id, function() UIWindManage.ShowWind("WndPopMonthFund", { type = 1, activityInfo = info }) end)
    local wnd = UIWindManage.GetWind("WndPopMonthFund")
    check("it lists what the fund pays", wnd and wnd.listReward.numItems >= 6 and wnd.rewardEntityList[1]:Num() > 1, wnd and wnd.listReward.numItems)
    UIWindManage.HideWind("WndPopMonthFund") frames(5)
end

-- the box with ten thousand draws
Api.grant({ { a = 40119, b = 1 } }) frames(5)
step("the draw box", function() UIWindManage.ShowWind("WndThousandsDraw") end)
UIWindManage.HideWind("WndThousandsDraw") frames(5)

-- an achievement: the row that was claimed is the one the window animates
local task
Event.AddListener("ProtoID_GetAchievementReward", function(_, result) task = result end)
local claim
for _, entity in pairs(TaskModel.GetAchievementTaskList()) do if entity:State() == 2 then claim = claim or entity:Id() end end
check("an achievement can be claimed", claim)
if claim then
    HandlerTask.SendGetAchievementReward(claim) frames(5)
    check("the answer names the claimed row", task and task.taskId == claim and task.removeTaskId == claim, task and task.taskId)
end
-- the three behemoths are the first goods of the first extra tab of the city shop
step("the Behemoths tab", function() UIWindManage.ShowWind("WndShopMain", { type = 409, style = SHOP_STYLE.City }) end)
local shop = UIWindManage.GetWind("WndShopMain")
check("it opens", shop and shop.curShopType == 409, shop and shop.curShopType)
local titans = DataMgr.Get(TiTanMonsterData)
for i, id in ipairs({ 2001, 2002, 2003 }) do
    step("buy behemoth " .. id, function() ShopModel.ShopBuy(409000 + i, 1) end, 5)
    check("behemoth " .. id .. " is owned", titans:GetBigMonsterEntity(id):Own())
end
UIWindManage.CloseWind("WndShopMain") frames(5)
check("recruit rules use a window that exists", not GameAnalysis:CheckChannel(CHANNEL_TYPE.KO_KY))

-- the reward of a map event after a lost fight, and the next ones
for i, won in ipairs({ false, true, false, true }) do
    step("event " .. i .. " ends", function()
        UIWindManage.ShowWind("WndEventShowReward", { tbRewardEntity = {}, IsWin = won, IsFight = true })
    end, 20)
    step("its window closes", function() UIWindManage.HideWind("WndEventShowReward") end)
    check("nothing is left of it", not UIWindManage.IsShowWind("WndEventShowReward"))
end
-- the profile: its account button must not leave the game
step("the profile", function() UIWindManage.ShowWind("WndRoleInfo") end)
step("account button", function() UIWindManage.GetWind("WndRoleInfo"):OnAccountClick() end)
check("the game goes on", UIWindManage.GetWind("WndMainUI") ~= nil and DataMgr.Get(RoleData):RoleEntity() ~= 0)
UIWindManage.CloseWind("WndRoleInfo") frames(5)

errors = trouble()
check("the windows have no script error", errors == "", errors)

-- pop-ups that wait for each other: one that fails does not hold back the next
local came
HandlerMessage:ClearMessage()
HandlerMessage:AddMessage(function() error("on purpose") end, HandlerMessage.MessageType.MonthFund, "first")
HandlerMessage:AddMessage(function() came = true end, HandlerMessage.MessageType.MonthFund, "second")
HandlerMessage:ShowMessage()
frames(20)
check("the next pop-up comes after a broken one", came)
