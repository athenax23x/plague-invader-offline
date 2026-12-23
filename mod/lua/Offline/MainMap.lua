-- The client comes from Idle Survivors, which put a street board where Plague Invader had its map. This keeps Plague's
-- main page: the world map is always the page shown, the AFK chest, City Event and the main task are back on it, and the
-- board is never built. Called by Boot once the client's scripts are there.
return function(Server, log)
    local WORLD, BOARD = WroldMapType.World, WroldMapType.Monopoly
    local api = Server.Api

    ---------------------------------------------------------------- no board
    local function silence(object, names)
        for _, name in ipairs(names) do
            if type(object[name]) == "function" then object[name] = function() end end
        end
    end
    local function silenceAll(object)
        for name, value in pairs(object) do if type(value) == "function" then object[name] = function() end end end
    end
    silenceAll(MonopolyRoadManager)
    silenceAll(MonopolyPlayerMove)
    silenceAll(MonopolyCameraMove)
    silence(MonopolyMain, { "ExitGame", "Move", "RefreshMap", "Update" })
    -- the loading bar waits for the board
    function MonopolyMain:InitMonopoly()
        Event.Broadcast(LoadingModel.WND_EVET_UPDATE_SLIDER_RES, "大富翁预制体")
    end

    GameMain.lastMapType = WORLD
    local setMap, clearMap = GameMain.SetWorldMapType, GameMain.ClearWorldMap
    function GameMain:SetWorldMapType(kind, ...) return setMap(self, kind == BOARD and WORLD or kind, ...) end
    function GameMain:SetLastMapType() GameMain.lastMapType = WORLD end
    function GameMain:ClearWorldMap(...)
        clearMap(self, ...)
        GameMain.lastMapType = WORLD
    end
    -- shortcuts to the board lead to the map
    HandlerJumpTo.SecondPanel.ComMonopoly = HandlerJumpTo.SecondPanel.ComWorldMain

    function api.H.ProtoID_MonopolyInfo()
        api.ok("ProtoID_MonopolyInfo", { roleMainMonopoly = { cell = 1, circleNum = 1, eventGroup = 0, eventId = 0, cellFinish = 1,
            diceCount = 0, diceMultiple = 1, nextRecoverUtc = 0, baseLapsId = 0, receiveFlotageCellList = {}, baseRewardList = {} } })
    end
    function api.H.ProtoID_MonopolyDailyTask() api.ok("ProtoID_MonopolyDailyTask", { roleTaskList = {} }) end
    function api.H.ProtoID_MonopolyPlunderReocrd() api.ok("ProtoID_MonopolyPlunderReocrd", { enemyList = {} }) end

    ---------------------------------------------------------------- campaign
    -- AFK pays by the last stage won, not by laps around the board
    function ChapterModel.GetMonopolyHangUpByRound()
        local chapters = DataMgr.Get(RoleChapterData)
        local chapter, floor = chapters:PassChapter(), chapters:PassFloor()
        if chapter == 0 and floor == 0 then return { hourGiftId = "", hourGiftNum = "" } end
        return ChapterModel.GetCheckPointByCAndF(chapter, floor)
    end
    -- there is no limit to the stages of one day
    function RoleChapterData:GetDailyMaxLevel() return true end

    ---------------------------------------------------------------- texts
    -- tables that kept Plague's rows carry the text itself where Idle's have a number
    local textOf = BaseI18nMode.GetLangById
    function BaseI18nMode:GetLangById(key, ...)
        if type(key) == "string" and not tonumber(key) then return key end
        return textOf(self, key, ...)
    end

    ---------------------------------------------------------------- the main page
    local found, page = pcall(function()
        require "UI/MainUI/ComWorldMain"
        return ComWorldMain
    end)
    if not found or type(page) ~= "table" then return log("main map setup failed: " .. tostring(page)) end

    silence(page, { "CheckMonopolyContinua", "AddTalk", "ShowTalk", "AddHideTalk", "RemoveTalk", "InitRatioBtn", "RefreshRatioBtn",
        "RefreshSwitchBtn", "SetMonopolySwtichBtnRed", "RefreshRedChest", "RefreshMap", "OnSwitchBtnClick", "PlayWeeklyGuide",
        "PlayMonopolyWeekly", "OnItemRefresh" })

    local create = page.ctor
    function page:ctor(...)
        -- on the phone a field that was never set is an error, not nil
        self.cityEventTurn = 0
        self.offlineRefresh = function()
            self:CityEventRefresh()
            self:RefreshHangTime()
        end
        create(self, ...)
        self.ComSwitchBtn.visible = false
        -- the bar of the main task belongs to the board's page and cannot be shown on the map's: the map gets its own
        local bar = UIPackage.CreateObject("游戏主界面", "ComDes")
        if bar then
            bar:SetXY(self.ComMonopolyMainTask.x, self.ComMonopolyMainTask.y)
            self.ComMonopolyMainTask = bar
            self:AddChild(bar)
        end
        self.chestEffects = {
            full = { self.btnQuickly:GetChild("ComEffect"), "Assets/ResSource/FX_Prefab/UI_TreasureBox/FX_UI_TreasureBox2.prefab", Vector3.New(100, -100, 0) },
            some = { self.btnQuickly:GetChild("ComEffect1"), "Assets/ResSource/FX_Prefab/FX_Common/FX_UI_Reward.prefab", Vector3.zero },
        }
        for _, effect in pairs(self.chestEffects) do
            effect[1]:SetModelAsync({ path = effect[2], scale = Vector3.New(195, 195, 195), diffPos = effect[3] })
        end
    end

    local bind = page.BindEvent
    function page:BindEvent(...)
        bind(self, ...)
        self.btnQuickly.onClick:Set(self.OnQuicklyClick, self)
        local event = self.ComCityEvent
        event:GetChild("ComCityEventItem").onClick:Set(self.onCityEventClick_Main, self)
        event:GetChild("ComCityEventName").onClick:Set(self.onCityEventClick_Navigation, self)
        event:GetChild("BtnKong").onClick:Set(self.onClick_CityEventNothing, self)
    end

    -- AFK chest: how full it is
    local kinds = RoleSystemOpenModel.BaseSystemType
    local function isOpen(kind) return (RoleSystemOpenModel.CheckSystemOpenByType(kind, false, false)) end
    function page:RefreshHangTime()
        local chest, open = self.btnQuickly, isOpen(kinds.HangUp)
        chest.visible = open
        if not open then return end
        local unit, most = ChapterModel.GetUnitTime(), ChapterModel.GetMaxTime()
        local time = math.min(TimeModel.WorldTime() - DataMgr.Get(RoleChapterData):HangBeginTime(), most)
        local boxes = math.floor(time / unit)
        chest.title = time >= most and L(218028) or TimeModel.GetTimeFormat(time)
        chest:GetChild("title").visible = true
        local bar = chest:GetChild("Bar")
        bar.visible, bar.max, bar.value = true, most, time
        chest:GetController("Ctrl_Red"):SetSelectedIndex(0)
        chest:GetController("Ctrl_State"):SetSelectedIndex(boxes > 0 and 1 or 0)
        self.chestEffects.full[1].visible = time >= most
        self.chestEffects.some[1].visible = boxes > 0
    end
    function page:RefreshHangUpChest() self:RefreshHangTime() end
    function page:OnQuicklyClick()
        soundMgr:PlayUISound(AUDIO_UI.Click)
        UIWindManage.ShowWind("WndHangUp")
    end

    -- City Event: the first one waiting, or the time until the next
    function page:CityEventRefresh()
        local box, open = self.ComCityEvent, isOpen(kinds.TaskBranch)
        box.visible = open
        if not open then return end
        local first = DataMgr.Get(RoleData):RoleBranchEntity():BranchIdList()[1]
        local row = first and ConfigMgr.Get(ConfigData.BaseBranchEvent):GetById(first.eventId)
        local item, name = box:GetChild("ComCityEventItem"), box:GetChild("ComCityEventName")
        item:GetChild("img").url = row and row.icon or "ui://资源_游戏主界面/icon_shijian_wangyuanjing_01"
        name:GetChild("Text_Name").text = row and row.name or L(801212)
        name:GetChild("Img_Arrow").visible = row ~= nil
        box:GetChild("BtnKong").visible = row == nil
    end
    function page:RefreshCityEventTime()
        if not self.ComCityEvent.visible then return end
        local events = DataMgr.Get(RoleData):RoleBranchEntity()
        local wait = math.max((tonumber(events:RefreshTime()) or 0) - TimeModel.WorldTime(), 0)
        local list = events:BranchIdList()
        if #list >= events:GetMaxHaveCount() then wait = 0 end
        local name = self.ComCityEvent:GetChild("ComCityEventName")
        name:GetChild("Text_Time").text = TimeModel.GetTimeFormat(wait)
        -- the name and the time take turns
        self.cityEventTurn = (self.cityEventTurn + 1) % 12
        local showTime = wait > 0 and (#list == 0 or self.cityEventTurn >= 6)
        name:GetController("Ctrl_ShowType"):SetSelectedIndex(showTime and 1 or 0)
    end

    function page:OnUpdateTime()
        self:RefreshHangTime()
        self:RefreshCityEventTime()
    end

    local listen, quiet = page.OnShownRegisterEvent, page.OnHideRegisterEvent
    function page:OnShownRegisterEvent(...)
        listen(self, ...)
        for _, name in ipairs({ HandlerBranch.WND_EVENT_BRANCH_REFRESH, HandlerBranch.WND_EVENT_BRANCH_ADD, HandlerBranch.WND_EVENT_BRANCH_FINISH,
            HandlerBranch.WND_EVENT_BRANCHBOX, HandlerRoleSystemOpen.WND_EVENT_NEWROLESYSTEMOPEN }) do
            WindEvent.AddListener(name, self.offlineRefresh)
        end
        self:CityEventRefresh()
    end
    function page:OnHideRegisterEvent(...)
        quiet(self, ...)
        for _, name in ipairs({ HandlerBranch.WND_EVENT_BRANCH_REFRESH, HandlerBranch.WND_EVENT_BRANCH_ADD, HandlerBranch.WND_EVENT_BRANCH_FINISH,
            HandlerBranch.WND_EVENT_BRANCHBOX, HandlerRoleSystemOpen.WND_EVENT_NEWROLESYSTEMOPEN }) do
            WindEvent.RemoveListener(name, self.offlineRefresh)
        end
    end

    local addRed, removeRed = page.AddRedPoint, page.RemoveRedPoint
    function page:AddRedPoint(...)
        addRed(self, ...)
        RedPointSys:InsertChildItem(self.ComCityEvent:GetChild("ComCityEventItem"), RedPointIds.Branch, nil, { x = -15, y = -10 })
    end
    function page:RemoveRedPoint(...)
        removeRed(self, ...)
        RedPointSys:RemoveChildItem(self.ComCityEvent:GetChild("ComCityEventItem"), RedPointIds.Branch)
    end
end
