-- What Idle Survivors' client got wrong or left to its street board, in the parts Plague Invader has as well. Called by
-- Boot once the client's scripts are there.
return function(Server, log)
    local api = Server.Api

    ---------------------------------------------------------------- mini games
    -- the difficulties of Digital Storm have no kind in the tables; the client files them by it
    function DigitalStomModel.StructureDifficulty()
        local rows = ConfigMgr.Get(ConfigData.BaseBlockBasics)
        for i = 1, rows:GetCount() do
            local row = rows:GetByIndex(i)
            local kind = row.type or 1
            DigitalStomModel.CfgInfo[kind] = DigitalStomModel.CfgInfo[kind] or {}
            DigitalStomModel.CfgInfo[kind][row.difficulty] = row
        end
    end
    local difficulties = DigitalStomModel.GetCfgList
    function DigitalStomModel.GetCfgList(...)
        if next(DigitalStomModel.CfgInfo) == nil then DigitalStomModel.StructureDifficulty() end
        return difficulties(...)
    end

    -- an unfinished run is kept again
    function HandlerGodGun.SendSetSuperShotInfo(integral, chapterInfo, pause)
        HandlerServer.SendClientCall(netEventIDs.ProtoID_SetSuperShotInfo, "chapterInfo", chapterInfo or "", "integral", integral or 0,
            "pause", pause or 0)
    end
    function HandlerDigital.SendRoleBattleStay(id, integer, stageInfo, pause)
        HandlerServer.SendClientCall(netEventIDs.ProtoID_PlayerDigitalStormBattleStay, "id", id, "integer", integer,
            "stageInfo", stageInfo, "pause", pause or 0)
    end

    -- the giant game started from the Game Machine: no parameters, and giving up has to be told to the server
    local enter, finish = HappyGiantMain.EnterGaint, HappyGiantMain.DoEventResult
    function HappyGiantMain:EnterGaint(data, param) return enter(self, data, param or {}) end
    function HappyGiantMain:DoEventResult(result, gaveUp)
        if not gaveUp or self:GetBattleType() ~= SmallGame_Type.System then return finish(self, result, gaveUp) end
        self:SetGameState(HappyGiantMain.State.Fail)
        HandlerGiant.KyojinBattleEnd(GiantData:GetBaseId(), GiantData:GetStage() - 1)
    end

    -- a game closes without the board's clouds
    function SceneManager:HideMiniGame(name, after)
        if UIWindManage.IsShowWind(name) then UIWindManage.HideWind(name) end
        if after then after() end
    end

    ---------------------------------------------------------------- pop-ups and fights
    -- a pop-up that fails stays at the head of the queue and holds back all that come after it
    local show = HandlerMessage.ShowMessage
    function HandlerMessage:ShowMessage(message, ...)
        local entry = message or self.MessageMgrData[1]
        if entry and entry.func and entry.showFunc == 0 and not entry.offlineGuard then
            local func = entry.func
            entry.offlineGuard = true
            entry.func = function(...)
                local good, why = xpcall(func, debug.traceback, ...)
                if good then return end
                log("pop-up " .. tostring(entry.soloKey) .. " failed: " .. tostring(why))
                fgui.add_timer(0.1, 1, function()
                    if self.MessageMgrData[1] == entry then self:ShowNextMessage() end
                end, entry)
            end
        end
        return show(self, message, ...)
    end

    -- without a publisher the client takes itself for the Korean one too, whose window of chances is not in the package:
    -- the rules of the recruit pages open in the window all others use
    local channel = GameAnalysis.CheckChannel
    function GameAnalysis:CheckChannel(wanted, ...)
        return wanted ~= CHANNEL_TYPE.KO_KY and channel(self, wanted, ...)
    end

    ---------------------------------------------------------------- windows, once the game has their scripts
    api.patchWindows({
        -- the card of the Game Machine says "Coming soon" and leads nowhere, because the games moved to the street
        warpath = function()
            require "UI/MainUI/ComRiskMain"
            local place, press = ComRiskMain.InitBulding, ComRiskMain.OnBuildingClick
            function ComRiskMain:InitBulding(...)
                place(self, ...)
                local source = ConfigMgr.Get(ConfigData.BaseItemSource):GetById(57)
                for _, card in ipairs(self.systemOpenItemList) do
                    if card.iTag == BUILD_TYPE.SmallGame then card.title = source and source.name or "Game Machine" end
                end
            end
            function ComRiskMain:OnBuildingClick(click, ...)
                local card = click.sender
                if card.iTag ~= BUILD_TYPE.SmallGame or card.iTagSystem > 0 and not RoleSystemOpenModel.CheckSystemOpen(card.iTagSystem, false, false) then
                    return press(self, click, ...)
                end
                UIWindManage.ShowWind("WndHappyTownMain")
            end
        end,
        -- the English line is wider than its field: the number went to a second line behind the button
        -- and the strength of the cores was only written after two of them were joined
        titanCore = function()
            local core = require(uiTable.WndCarrierNuclear.script)
            local start, check = core.DoInit, core.CheckActivted
            function core:CheckActivted(...)
                check(self, ...)
                local power = 0
                for _, list in pairs(self.CarrierNuclearData:GetCurActivityList()) do power = power + list[1].power end
                self.Btn_Nuclear:GetChild("power").text = StringUtils.ConvertNum(power)
            end
            function core:DoInit(...)
                local text, more = self.freeTime, 140
                text.width, text.x = text.width + more, text.x - more / 2
                return start(self, ...)
            end
        end,
        -- the street board hid both ways to Mecha Evolution: the button for the skins and the icon on the main map
        mechaEvolution = function()
            require "UI/CarrierMain/ComCarrierMain"
            local page, open = ComCarrierMain, RoleSystemOpenModel.CheckSystemOpenByType
            local kind = RoleSystemOpenModel.BaseSystemType.CarrierEvolution
            local refresh = page.RefrreshInfo_MenuInfo
            function page:RefrreshInfo_MenuInfo(...)
                refresh(self, ...)
                self.BtnSkin.visible = (open(kind, false, false))
            end
            -- asked for a place without icons, the game adds every icon to its lists once more
            local byPlace, lists = MainIconModel.GetMainIconByArena, {}
            MainIconModel.MainIconTypeMap = lists
            function MainIconModel.GetMainIconByArena(place, ...)
                if next(lists) and not lists[place] then lists[place] = {} end
                local icons = byPlace(place, ...)
                if not icons then icons = {} lists[place] = icons end
                return icons
            end
            local list = ActivityModel.GetMainShowList
            function ActivityModel.GetMainShowList(place, tab, ...)
                local icons = list(place, tab, ...)
                for _, icon in ipairs(MainIconModel.GetMainIconByArenaAndTab(place, tab, true)) do
                    if icon.type == MainIconModel.FunctionType.CarrierEvolution and open(kind, false, false) then
                        local at = 1
                        while icons[at] and (icons[at].base and icons[at].base.iconPosition or icons[at].activity.sort) <= icon.iconPosition do at = at + 1 end
                        table.insert(icons, at, { base = icon })
                    end
                end
                return icons
            end
        end,
        -- the main window can turn to a page that is still being loaded; the page does this by itself once it is there
        mainPage = function()
            local main = require(uiTable.WndMainUI.script)
            local move = main.MoveOutScreenCallBack
            function main:MoveOutScreenCallBack(...)
                local good, why = pcall(move, self, ...)
                if good then return end
                local there, call = pcall(function() return self.curWind.MoveOutScreenCallBack end)
                if there and call then error(why, 0) end
            end
        end,
        -- the purse listens from the moment it is made, and on the phone also after its window is gone
        purse = function()
            require "UI/CommonUI/ComMoneyMain"
            local event, listen = HandlerBag.WND_EVENT_UPDATE_MONEY, ComMoneyMain.OnShownRegisterEvent
            function ComMoneyMain:OnShownRegisterEvent(...)
                listen(self, ...)
                local changed = self.moneyCallBack
                WindEvent.RemoveListener(event, changed)
                local function guarded(...)
                    local alive, update = pcall(function() return self.UpdateMoneyList end)
                    if not alive or not update then return WindEvent.RemoveListener(event, guarded) end
                    return changed(...)
                end
                self.moneyCallBack = guarded
                WindEvent.AddListener(event, guarded)
            end
        end,
        -- one button that takes a hero one milestone further
        maxHero = function()
            local hero = require(uiTable.WndHeroMain.script)
            local init, tabs = hero.DoInit, hero.UpdateBtnReBoth
            local function raise(window)
                local id = window.heroEntity:Id()
                local step = api.steppers.hero(id)
                if not step then return end
                local good, why = pcall(step.go)
                if not good then return log("hero step failed: " .. tostring(why)) end
                api.later(function()
                    if not UIWindManage.IsShowWind("WndHeroMain") then return end
                    WindEvent.Broadcast(HandlerHero.WND_EVENT_HERO_MAIN_CHANGE_TYPE, HREO_TAB.LevelUp)
                    WindEvent.Broadcast(HandlerHero.WND_EVENT_HERO_MAIN_UPDATE, id)
                    window:UpdateView(id)
                    window:UpdateBtnReBoth()
                    GlobalFunc.ShowTipWin("Hero naik satu tahap")
                end)
            end
            function hero:DoInit(...)
                init(self, ...)
                self.offlineMax = false                 -- on the phone a field that was never set is an error, not nil
                local button = UIPackage.CreateObject("公共ICON", "BtnCommon")
                if not button then return end
                button:SetScale(0.55, 0.55)               -- 400 x 140 at full size
                button:SetXY(760, 40)                  -- it shrinks around its middle: 760 keeps it on a screen 1080 wide
                button.onClick:Set(function()
                    local step = api.steppers.hero(self.heroEntity:Id())
                    if step then
                        api.confirm("Naikkan hero ke " .. step.to .. "? Potensial, gear dan toy ikut satu tahap; armor jadi set Rainbow sesuai role. Gratis.",
                            function() raise(self) end)
                    end
                end, self)
                self:AddChild(button)
                self.offlineMax = button
            end
            -- called for every tab and every hero
            function hero:UpdateBtnReBoth(...)
                tabs(self, ...)
                if not self.offlineMax then return end
                local step = self.showType == COM_HERO_TYPE.Hero
                    and (self.curHeroTab == HREO_TAB.LevelUp or self.curHeroTab == HREO_TAB.Equip or self.curHeroTab == HREO_TAB.Star)
                    and api.steppers.hero(self.heroEntity:Id())
                self.offlineMax.visible = step and true or false
                if step then self.offlineMax.title = step.to:sub(1, 3) == "★" and "Ke " .. step.to or "Naik Tahap" end
            end
        end,
        -- after a lost fight on the map the window forgets its own mark, and the next reward stays on the screen
        eventReward = function()
            local reward = require(uiTable.WndEventShowReward.script)
            local hide = reward.OnHide
            function reward:OnHide(...)
                hide(self, ...)
                self.ComFailView = 0
            end
        end,
        -- the grand prize can be looked at before the last photo; its button then started a fight without enemies
        photoPrize = function()
            local photo = require(uiTable.WndHeroPhotoReward.script)
            local sure = photo.OnSureBtnClick
            function photo:OnSureBtnClick(...)
                if self.data.bigReward and (self.data.roleInfo == nil or self.data.roleInfo.state == 0) then return self:OnCloseClick() end
                return sure(self, ...)
            end
        end,
    })

    ---------------------------------------------------------------- script errors behind a button
    -- On the phone, reading a field that a screen does not have is an error, and it stops the rest of that step.
    local function has(object, field)
        local good, value = pcall(function() return object[field] end)
        return good and value ~= nil and value ~= false
    end
    -- the fields a step reads are there before it runs
    local function fill(class, method, fields, value)
        local step = class[method]
        class[method] = function(self, ...)
            for _, field in ipairs(fields) do
                if not has(self, field) then self[field] = value end
            end
            return step(self, ...)
        end
    end
    local function nothing() end
    local function script(name) return require(uiTable[name].script) end

    api.patchWindows({
        -- An opponent with a negative number was shown with one of the game's fixed monster teams, while the fight used
        -- the team made for it. Both screens now ask for that team, like for a real player.
        rivals = function()
            local formation = script("WndBattleFormation")
            local shown = formation.InitMonsterByArena
            function formation:InitMonsterByArena(roleId, name, formationType)
                if roleId >= 0 then return shown(self, roleId, name, formationType) end
                HandlerChat.SendGetRoleFormation(roleId, formationType or FORMATION_LOG_TYPE.Defense)
            end
            local monsters = ChatModel.GetMonsterFormation
            function ChatModel.GetMonsterFormation(robot, isCross)
                local card = not isCross and api.robotCard(robot, FORMATION_LOG_TYPE.Defense)
                if not card then return monsters(robot, isCross) end
                return ChatModel.GetChatPlayInfoHeroList(card.heroList, card.formation), {}
            end
        end,
        -- closing the screen stopped listeners that were never started
        vehiclePicker = function() fill(script("WndCarrierFormation"), "OnHideRegisterEvent", { "formation_guide_end" }, nothing) end,
        behemothPicker = function() fill(script("WndMonsterFormation"), "OnHideRegisterEvent", { "formation_guide_end" }, nothing) end,
        heroBook = function() fill(script("WndHeroBook"), "OnHideRegisterEvent", { "event" }, nothing) end,
        numberStorm = function() fill(script("WndDigitalMain"), "OnHideRegisterEvent", { "PlayerUpLevel", "BoomAction" }, nothing) end,
        titanGame = function()
            fill(script("WndGiantMain"), "OnHideRegisterEvent", { "callBackBossSlider", "callBackPlayerSlider", "playerSkillCallBack",
                "dangerCallback", "cameraCallBack", "roleGiantCallBack", "battleEndCallBack", "eventRewardClose" }, nothing)
        end,
        -- leaving a fight stopped half way: its speed stayed on for the map
        fightScreen = function()
            local fight = script("WndBattleFighting")
            fill(fight, "OnHide", { "_battleTimeSeq" }, false)
            fill(fight, "OnReload", { "_battleTimeSeq" }, false)
        end,
        -- the faction tile of a fight stayed empty for a line-up whose bonus is a skill and not a number (Reconstructors
        -- alone); the formation screen shows it
        factionTile = function()
            require "UI/Battle/ComFetter"
            local show = ComFetter.InitFettersView
            function ComFetter:InitFettersView(camp, ...)
                show(self, camp, ...)
                local active = self.tActiveFettersData[camp]
                if not (active and active.baseCfg) or next(self.tActiveFettersValueList[camp] or {}) then return end
                local tile = camp == require("Battle.DefineEnum").ECamp.EAttacker and self.btnJb1 or self.btnJb2
                tile:GetChild("btnCamp").icon = active.baseCfg.pic
                tile:GetController("Ctrl_Type"):SetSelectedIndex(#active.conditionList)
                for i, need in ipairs(active.conditionList) do tile:GetChild("btnLevel" .. i).title = need.count end
            end
        end,
        -- screens that are gone kept listening to what changes
        toys = function()
            require "UI/Toy/ComToyUpStar"
            local listen = ComToyUpStar.OnShownRegisterEvent
            function ComToyUpStar:OnShownRegisterEvent(...)
                listen(self, ...)
                local heard = self.eventUpdateToy
                WindEvent.RemoveListener(HandlerToy.WND_EVENT_TOY_UPDATEVALUE, heard)
                self.eventUpdateToy = function(...) if has(self, "_ToyEntity") then return heard(...) end end
                WindEvent.AddListener(HandlerToy.WND_EVENT_TOY_UPDATEVALUE, self.eventUpdateToy)
            end
            for _, name in ipairs({ "RefreshInfo", "RefreshInfo_Cost" }) do
                local show = ComToyUpStar[name]
                ComToyUpStar[name] = function(self, ...) if has(self, "_ToyEntity") then return show(self, ...) end end
            end
            local look = script("WndToyLook")
            local refresh = look.RefreshInfo
            function look:RefreshInfo(...) if has(self, "_ToyEntity") then return refresh(self, ...) end end
        end,
        vehicleModify = function()
            local look = script("WndCarrierTransformLook")
            local close = look.OnHideRegisterEvent
            function look:OnHideRegisterEvent(...)
                WindEvent.RemoveListener(HandlerCarrier.TRANSFORM_CARRIER_DATA, self.event_CarrierTransform)
                return close(self, ...)
            end
        end,
        -- the second and third page of the vehicle's tasks are empty
        vehicleTasks = function()
            local page = script("WndCarrierEvolutionMain")
            local list = page.RefreshInfo_TaskInfo
            function page:RefreshInfo_TaskInfo(...)
                local good, why = pcall(list, self, ...)
                if not good and not tostring(why):find("child index", 1, true) then error(why, 0) end
            end
        end,
        -- "Go" to the vehicle came before its page was loaded
        goToVehicle = function()
            local main = script("WndMainUI")
            local listen = main.OnShownRegisterEvent
            local function go(window, jump, menu, tab, tries)
                if menu ~= MainIconModel.MenuType.Carrier or not tab then return jump(menu, tab) end
                jump(menu)
                local function pick()
                    if has(window, "curWind") and window.curWind ~= 0 and has(window.curWind, "OnMenuClick") then
                        return window.curWind:OnMenuClick({ data = { iTag = tab } })
                    end
                    tries = tries - 1
                    if tries > 0 then fgui.add_timer(0.1, 1, pick) end
                end
                pick()
            end
            function main:OnShownRegisterEvent(...)
                local add, first = WindEvent.AddListener, true
                WindEvent.AddListener = function(event, heard, ...)
                    if first and event == HandlerJumpTo.WND_EVENT_JUMP_UPDATE_VIEW then
                        first = false
                        local jump = heard
                        heard = function(menu, tab) return go(self, jump, menu, tab, 30) end
                    end
                    return add(event, heard, ...)
                end
                local good, why = pcall(listen, self, ...)
                WindEvent.AddListener = add
                if not good then error(why, 0) end
            end
        end,
        -- the team of the Championship is saved after its page was put away
        championTeam = function()
            local window = script("WndChampionBattleMain")
            local press = window.OnFormationClick
            function window:OnFormationClick(...)
                local open = BattleFormationModel.OpenWnd
                BattleFormationModel.OpenWnd = function(data, ...)
                    local save = data.callBack
                    data.callBack = function(...)
                        if save and has(self, "curItem") and self.curItem ~= 0 then return save(...) end
                    end
                    return open(data, ...)
                end
                local good, why = pcall(press, self, ...)
                BattleFormationModel.OpenWnd = open
                if not good then error(why, 0) end
            end
        end,
        -- the player's heroes use both paths of their awakening: the window lights both, the chosen one last
        bothPaths = function()
            local window = script("WndAwakenSkillSelect")
            local light = window.RefreshLine
            function window:RefreshLine(...)
                local mine = self.curSkillId
                for i, other in pairs({ [2] = 3, [3] = 2, [4] = 5, [5] = 4 }) do
                    if self.skillCfgList[i].id == mine then
                        self.curSkillId = self.skillCfgList[other].id
                        light(self, ...)
                        self.curSkillId = mine
                    end
                end
                return light(self, ...)
            end
        end,
        -- and the player's Behemoth all three skills of a choice: each is marked as in use
        allBehemothSkills = function()
            local window = script("WndMonsterSkillSelectNew")
            local show = window.OnItemRefresh
            function window:OnItemRefresh(index, item, ...)
                show(self, index, item, ...)
                item:GetChild("curTip").visible = self.SelectSkillId ~= 0
            end
        end,
        -- the recruit points window before anything was chosen
        recruitPoints = function()
            local window = script("IntegralDrawCard")
            local sure = window.OnOkClick
            function window:OnOkClick(...)
                if self.tStructureData and self.tStructureData.nMax then return sure(self, ...) end
            end
        end,
    })
end
