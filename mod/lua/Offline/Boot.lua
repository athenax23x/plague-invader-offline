-- Offline mod entry point. Loaded once, after all game scripts.
if rawget(_G, "OfflineBooted") then return true end
OfflineBooted = true

local LOG = UnityEngine.Application.persistentDataPath .. "/offline_log.txt"
-- the game is often started again before anyone copies the log, so the one before is kept
pcall(function()
    local before = UnityEngine.Application.persistentDataPath .. "/offline_log_before.txt"
    os.remove(before)
    os.rename(LOG, before)
end)
do
    local f = io.open(LOG, "w")
    if f then
        f:write("offline mod start\n")
        f:close()
    end
end
-- Ordinary lines stop after a while; errors have their own room, and the same error is written five times at most.
local MAX_LINES, MAX_ERRORS, MAX_SAME = 3000, 2000, 5
local ERRORS = { "error", "ERROR", "^logError", "failed", "Exception", "^not implemented", "^cannot " }
local lines, errors, same = 0, 0, {}
local function write(text)
    local f = io.open(LOG, "a")
    if f then
        f:write(os.date("%H:%M:%S "), text, "\n")
        f:close()
    end
end
function OfflineLog(msg)
    msg = tostring(msg)
    local head, isError = msg:match("^[^\n]*"):sub(1, 300), false
    for _, pattern in ipairs(ERRORS) do isError = isError or head:find(pattern) ~= nil end
    if isError then
        if errors >= MAX_ERRORS then return end
        same[head] = (same[head] or 0) + 1
        if same[head] > MAX_SAME then return end
        errors = errors + 1
    else
        lines = lines + 1
        if lines == MAX_LINES then write("log is full, only errors from here") end
        if lines >= MAX_LINES then return end
    end
    write(msg)
    pcall(logError, "[OFFLINE] " .. msg)
end

-- The game runs event handlers inside coroutines and drops their errors; keep them.
local rawResume = coroutine.resume
local function check(co, okay, ...)
    if not okay then
        OfflineLog("lua error: " .. tostring((...)) .. "\n" .. debug.traceback(co))
    end
    return okay, ...
end
coroutine.resume = function(co, ...)
    return check(co, rawResume(co, ...))
end

local Server = require("Offline/Server")

---------------------------------------------------------------- fake network
local app = { ResetDnotClearCache = false }
function app:SendClientCall(tcpIndex, id, ...) Server.OnRequest(id, ...) end
function app:ConnectServer() Server.Later(function() MinaClientLua.OnConnectState(true) end) end
function app:Close() end
function app:IsConnecting() return false end
-- which waiting request a reply answers (the C# client keeps this table natively)
function app:RemoveLoadingIndex(tcpIndex, id)
    local waiting = ServerModel and ServerModel.CacheCountMap or {}
    if waiting[id] then return id end
    for request in pairs(waiting) do
        for _, reply in ipairs(LoadingNetEventIDs and LoadingNetEventIDs[request] or {}) do
            if reply == id then return request end
        end
    end
    return id
end
function app:RemoveLoadingAll() end
function app:SendClientCallLose() return true end
function app:SendClientCallReConnect() end
function app:SendRequestToCache() end
function app:ClearRequestCache() end
function app:ClearMinaClientCache() end
function app:Equals(other) return other ~= nil and rawequal(self, other) end     -- the client asks whether it is gone
function app:CheckCIsBack() return true end

local function createHTTPRequest(data, callback)
    return {
        Start = function()
            Server.Later(function()
                callback({ Error = nil, GetResponseText = function() return "{\"code\":0}" end })
            end)
        end
    }
end

local realMina = Mina
Mina = setmetatable({ MinaClient = { app = app, CreateHTTPRequest = createHTTPRequest } },
    { __index = realMina })

UpdateBeat:Add(function() Server.Pump() end)

---------------------------------------------------------------- login without account server or SDK
AccountSDK.IsLogin = function() return true end
HandlerLogin.IsReleaseChannel = function() return false end
HandlerLogin.IsDebugChannel = function() return false end
HandlerLogin.IsGM = function() return false end
HandlerLogin.IsPayFree = function() return false end

HandlerLogin.RequestGetServerList = function()
    local data = DataMgr.Get(ServerData)
    data:InitServerData({
        recommendSerId = 1,
        server_list = { { ServerID = 1, name = "Offline", ip = "127.0.0.1", port = 1, hport = 1,
            scope = "offline", state = 1, group = 1, opentime = 0, merge_id = 0 } },
        server_group = { { id = 1, sort = 1, name = "Offline" } },
        myServers = { { serverid = 1 } },
    })
    data:SetMyServerInfo()
    WindEvent.Broadcast(HandlerLogin.WND_EVENT_GET_SERVER_LIST)
end
-- Leaving the game for the login page clears every page and all data, and without an account SDK it calls itself without end.
-- There is one account and nowhere to go: say so, and let the language take effect at the next start.
HandlerLogin.LogoutGame = function(isLogoutSdk, isNotChangeToMain, callBack)
    if callBack then callBack() end
    OfflineLog("logout skipped, sdk " .. tostring(isLogoutSdk))
    if isLogoutSdk then
        GlobalFunc.ShowTipWin("Versi offline cuma punya satu akun, tidak perlu ganti akun")
    else
        GlobalFunc.ShowTipWin("Tutup game lalu buka lagi supaya perubahannya berlaku")
    end
end
HandlerLogin.RequestLoginInfo = function() HandlerLogin.RequestGetServerList() end

HandlerLogin.RequestLoginAccount = function()
    MinaClientLua.sdkAccountId = "offline"
    MinaClientLua.sdkAccountPwd = "offline"
    MinaClientLua.accountid = 1
    MinaClientLua.token = "offline"
    HandlerLogin.isLoginAccount = true
    NetLoader.ShowLoadingHttp("LoginGameServer")
    HandlerLogin.LoginGameServer()
end
HandlerLogin.RequestRegisterAccount = HandlerLogin.RequestLoginAccount

HandlerLogin.LoginGameServer = function()
    MinaClientLua.SetLoginServer("127.0.0.1", 1, 1, "offline", 1)
    MinaClientLua.ConnectServer()
end

MinaClientLua.OnConnectState = function(isSuccess)
    NetLoader.HideLoadingHttp("connect_server")
    NetLoader.HideLoadingHttp("LoginGameServer")
    if isSuccess then
        NetLoader.ShowLoadingHttp("netEventIDs.ProtoID_Login")
        HandlerServer.SendClientCall(netEventIDs.ProtoID_Login, "accountid", 1, "serId", 1)
    end
end
MinaClientLua.OnDisconnected = function() end

local quietUntil = os.time() + 15     -- automatic popups right after login stay silent

HandlerLogin.LoginRequest = function()
    quietUntil = os.time() + 15
    NetLoader.ShowLoadingHttp("netEventIDs.ProtoID_EnterGame")
    HandlerServer.SendClientCall(netEventIDs.ProtoID_EnterGame, "os", 2)
end

-- web calls to the old company servers answer empty instead of hanging
GameRequest.ctor = function(self, url, method, params, callFunc)
    local body = "{\"code\":0}"
    if tostring(url):find("announcement") then body = "{\"code\":0,\"announcements\":[]}" end
    Server.Later(function()
        if callFunc then callFunc(nil, body) end
    end)
end
HandlerLogin.GetFission = function() end

---------------------------------------------------------------- locked features
local checkOpen = RoleSystemOpenModel.CheckSystemOpen
RoleSystemOpenModel.CheckSystemOpen = function(systemId, showTips, ...)
    if Server.LOCKED[systemId] then
        local text = Server.PENDING[systemId] and "Mode ini belum tersedia di versi offline"
            or "Fitur ini butuh server online, tidak tersedia di mode offline"
        if showTips then GlobalFunc.ShowTipWin(text) end
        return false, text, {}
    end
    return checkOpen(systemId, showTips, ...)
end

-- Hero stories, expedition levels and city notes ask here instead: stage, player level and account age open everything,
-- as in Server.lua. What a mode asks of itself (the level before must be beaten) still counts.
local checkCondition = ConditionModel.CheckIsOpen
ConditionModel.CheckIsOpen = function(conditionId, ...)
    local good, have, need = checkCondition(conditionId, ...)
    local row = not good and ConfigMgr.Get(ConfigData.BaseCondition):GetById(conditionId)
    local kinds = ConditionModel.Type
    if row and (row.type == kinds.Chapter or row.type == kinds.OpenDay
        or row.type == kinds.RoleLevel and need < Server.UNFINISHED) then
        return true, need, need
    end
    return good, have, need
end

-- windows that need other players, real money or the company's web pages
local ONLINE_ONLY = {}
OfflineBlockedWindows = ONLINE_ONLY
for name in string.gmatch([[ChatMain WndChatOption WndChatFace
    WndContinueRecharge WndDayRechargeIntegral WndDailyRecharge WndDailyPay
    WndMonthFundShop WndBuyDailyGift WndCommunity WndSVIPQRCode WndInvite WndUseInviteCode
    WndGiftCode WndFriendMain WndFriendManage WndRankActivity
    WndPeopleRankActivity WndMergeActivityRank
    WndGuildBattleMain WndGuildTechMain WndGuildDnf]], "%S+") do
    ONLINE_ONLY[name] = true
end
OfflineRedirect = { WndVipMain = "WndVipPrivileges" }   -- the top-up page: V gifts instead
local PENDING_WINDOWS = {}
for name in pairs(PENDING_WINDOWS) do ONLINE_ONLY[name] = true end
local function blocked(windName)
    if not ONLINE_ONLY[windName] then return false end
    OfflineLog("blocked online window " .. windName)
    if os.time() > quietUntil then
        GlobalFunc.ShowTipWin(PENDING_WINDOWS[windName] and "Mode ini belum tersedia di versi offline"
            or "Fitur ini butuh server online, tidak tersedia di mode offline")
    end
    return true
end
for _, fn in ipairs({ "ShowWind", "CreatWind", "PopupShowWind" }) do
    local original = UIWindManage[fn]
    UIWindManage[fn] = function(windName, ...)
        windName = OfflineRedirect[windName] or windName
        if blocked(windName) then return end
        return original(windName, ...)
    end
end

-- shortcuts to pages that sell things: the game expects data only the shop servers had
local function shut(panel, onlyTabs)
    local original = panel.OpenCondition
    panel.OpenCondition = function(index, ...)
        if onlyTabs and not onlyTabs[tonumber(index) or 0] then return original(index, ...) end
        return false, "Fitur ini butuh server online, tidak tersedia di mode offline"
    end
end
local T = WelfareModel.Type
shut(HandlerJumpTo.SecondPanel.GetDiamond)
shut(HandlerJumpTo.SecondPanel.WndWelfareMain, { [T.Subscribe] = true, [T.SubscribePri] = true, [T.WarOrder] = true, [T.ActivityNews] = true, [T.ComSdk] = true,
    [T.SVIP] = true, [T.FriendInvite] = true })

---------------------------------------------------------------- offline comforts
HandlerRookieGuideMain.isOpenGuide = false
PlayerPrefsModel.GetGuideForce = function() return 100000 end
HeroModel.MaxHaveNum = function() return Server.HERO_CAP end
-- every hero whose level page was opened is looked up again when gold changes, even after it was dismantled
local levelCost = HeroModel.GetHeroUpgradeNeedItem
HeroModel.GetHeroUpgradeNeedItem = function(hero)
    return hero and levelCost(hero) or {}
end
ServerModel.ReConnectTime = 1000000000
HandlerMessage.ShowTimeOutTips = function() end

-- Both handlers receive GetRoleFormation. Chat already publishes the full team.
-- Keep Arena's cache and its own event without sending a second, empty chat event.
local arenaFormation = HandlerArena.onNetGetRoleFormation
function HandlerArena.onNetGetRoleFormation(code, result)
    if code ~= 1 then return arenaFormation(code, result) end
    if result and result.formation then
        DataMgr.Get(ArenaData):SetRoleFormationInfo(result)
        WindEvent.Broadcast(HandlerArena.WND_EVENT_ARENA_ATTACK_RESULT, result)
    end
end
-- called whenever extra player data arrives, but the game no longer has it
FirstRechargeModel.GetRed = FirstRechargeModel.GetRed or function() return false end
-- the game asks for red dots that no longer exist, which aborts the handler that asked
local broadcastRed = RedPointSys.Broadcast
RedPointSys.Broadcast = function(self, id, ...)
    if id ~= nil then return broadcastRed(self, id, ...) end
end

Server.Init()
do
    for _, name in ipairs({ "MainMap", "ClientFixes" }) do
        local good, problem = pcall(function() require("Offline/" .. name)(Server, OfflineLog) end)
        if not good then OfflineLog(name .. " setup failed: " .. tostring(problem)) end
    end
end
-- When a fight ends, its zone can be gone before BattleMgr:Destroy tells
-- the view to fold its controls. There is no team left to render then.
local loaded, fighting = pcall(function() return require(uiTable.WndBattleFighting.script) end)
local controls = loaded and rawget(_G, "ComBtnUnit")
if controls and type(controls.PutAwayView) == "function" then
    local putAway = controls.PutAwayView
    function controls:PutAwayView(...)
        if not BattleHelperUtility:GetAttackTeam(Battlefield:Instance():GetCurBattlefiledID()) then return end
        return putAway(self, ...)
    end
else
    OfflineLog("fight view setup failed: " .. tostring(fighting))
end

-- The arenas with three teams: every round is fought, also after a lost one, and the better of three wins.
for _, kind in ipairs({ BattleType.ESkyArena, BattleType.PinnacleArena }) do BattleTypeModel.ForceNextBattleType[kind] = true end
-- the window that shows the opponent closes when the fight is on the screen
local MATCH = { [BattleType.ESkyArena] = "WndArena33LoadingEnd", [BattleType.PinnacleArena] = "WndCrossArenaMatch" }
local enterBattle = GameMain.CreateAndEnterBattle
function GameMain:CreateAndEnterBattle(bfid, battleType, index, callBack)
    local window, done = MATCH[battleType], callBack
    if window then
        done = function(isEnter, ...)
            if isEnter and UIWindManage.IsShowWind(window) then UIWindManage.HideWind(window) end
            if callBack then return callBack(isEnter, ...) end
        end
    end
    return enterBattle(self, bfid, battleType, index, done)
end
-- The end of a fight says its kind but not its number, which the game knows here: Arena.lua needs it to tell a late end
-- of the round before from the end of this one.
local finish = HandlerBattle.SendBattleEndResult
HandlerBattle.SendBattleEndResult = function(isWin, battleType, bfId, ...)
    Server.ending = bfId
    local good, err = pcall(finish, isWin, battleType, bfId, ...)
    Server.ending = nil
    if not good then error(err, 0) end
end
-- the 3v3 window waited for a recorded fight from the server; here it asks for a real one
local found, versus = pcall(function() return require(uiTable.WndArena33LoadingEnd.script) end)
if found and type(versus) == "table" then
    function versus:FightNow()
        self.WaitTime = self.WaitTime + 1
        if self.WaitTime < 4 then return end
        fgui.remove_timer(self.FightNow, self)
        HandlerArena33.SendSkyArenaBattle(DataMgr.Get(Arena33Data):Get_TargetRoleId())
    end
else
    OfflineLog("3v3 window setup failed: " .. tostring(versus))
end
-- Skip: the rounds left over must not start behind the result, and the 3v3 window wants its result at once.
-- The strengths only guess who wins and are often wrong when they say the player loses (skills, awakenings and the
-- carrier are not in them). Such a fight plays itself out fast, everything on automatic, and what happens counts.
local RUSH, LONGEST = 4, 0.2      -- speed, and the longest step the engine takes itself (2x at 10 frames a second)
if loaded and type(fighting) == "table" and type(fighting.OnPassClick) == "function" then
    local pass, passAll = fighting.OnPassClick, fighting.OnPassAllClick
    local speed, auto = fighting.SetSpeedScale, fighting.SetAuto
    local rushed
    local function shut(button) return button and button.sender and (tonumber(button.sender.iTag) or 0) > 0 end
    local function number(window) return Battlefield:Instance():GetBattlefiledID(window._battleType) end
    local function everything(window) return BattleFormationModel.CheckBattleTypeCarrier(window._battleType) and 2 or 1 end
    -- true: the button does not decide this fight
    local function rush(window, button)
        if not button or shut(button) then return end
        local bfid = number(window)
        local zone = Battlefield:Instance():GetBFZone(bfid)
        if not zone or zone._bfZoneState == require("Battle/DefineEnum").EZoneState.EOver
            or not Server.Api.skipUnsure(bfid) then return end
        if rushed ~= bfid then
            rushed = bfid
            GlobalFunc.ShowTipWin("Lawan kuat: pertarungan dipercepat, hasil aslinya yang dihitung")
        end
        Battlefield:Instance():SetTimeScale(RUSH)
        auto(window, everything(window))
        if window.com_BtnUnits then window.com_BtnUnits:OnBtnAutoEvent() end
        return true
    end
    -- a new round sets the speed and the automatic fighting of the settings again
    function fighting:SetSpeedScale(...)
        speed(self, ...)
        if rushed and rushed == number(self) then Battlefield:Instance():SetTimeScale(RUSH) end
    end
    function fighting:SetAuto(value, ...)
        if value == nil and rushed and rushed == number(self) then value = everything(self) end
        return auto(self, value, ...)
    end
    function fighting:OnPassClick(clickItem, ...)
        if rush(self, clickItem) then return end
        if MATCH[self._battleType] and not shut(clickItem) then
            local zone = Battlefield:Instance():GetBFZone(number(self))
            if zone then zone:OnSetBattleOverState() end
            if self._battleType == BattleType.ESkyArena then Server.Api.finishSky() end
        elseif self._battleType == BattleType.EChampione and not shut(clickItem) then
            Server.Api.finishCup()
        end
        return pass(self, clickItem, ...)
    end
    function fighting:OnPassAllClick(clickItem, ...)
        if rush(self, clickItem) then return end
        return passAll(self, clickItem, ...)
    end
    local step = Battlefield.BattleDeltaTime
    function Battlefield:BattleDeltaTime() return math.min(step(self), LONGEST) end
end

-- each builds on the one before
for _, part in ipairs({ "Pace", "Brain", "Field", "Prepare", "Hands", "Series", "Sight" }) do
    local good, problem = pcall(function() require("Offline/" .. part)(Server, OfflineLog) end)
    if not good then OfflineLog(part .. " setup failed: " .. tostring(problem)) break end
end

-- The opponent's Titan Behemoth: the engine can field one for either side, but only the player's was ever called. The
-- opponent calls theirs as soon as its time is up, at its own call point.
local called, problem = pcall(function()
    local DefineEnum = require "Battle.DefineEnum"
    local mgr = require"Battle.Logic.BehemothMgr"
    local DEFENDER = DefineEnum.ECamp.EDefender
    local function entity(bfid, index)
        local team = DataMgr.Get(BattleData):GetZoneTeamEntity(bfid, DEFENDER, index)
        return team and team:BehemothAttrEntity()
    end
    -- which ones have been called: the game's own note for the defender reads as set before anything happened
    local done = setmetatable({}, { __mode = "k" })
    local function call(self)
        local bfid = self._battlefiledID
        local zone = Battlefield:Instance():GetBFZone(bfid)
        if not zone or zone._bfZoneState == DefineEnum.EZoneState.EOver then return false end
        local team = zone._curTargetTeam or zone._monsterTeamMap and zone._monsterTeamMap:Front()
        local index, wave = BattleHelperUtility:GetBFZoneIndex(bfid), BattleHelperUtility:GetBFZoneBattleIndex(bfid)
        local behemoth = entity(bfid, index)
        if not team or not behemoth or not self._unitMgr then return false end
        local point = behemoth:Profession() ~= 1 and BattleHelperUtility:GetBattleMapCallPos(bfid, wave, DEFENDER)
        if not point or not BattleHelperUtility:CheckPointInRange(bfid, point) then
            point = BattleHelperUtility:GetBattleMapCenterPos(bfid, wave)
        end
        local offset = BattleHelperUtility:GetBattleMapOffset(bfid)
        behemoth:IsPos(1)
        behemoth:PosX(point.x - offset.x)
        behemoth:PosY(point.z - offset.z)
        local unit = team:CreateBehemothToTeam(behemoth)
        if not unit then return false end
        self._unitMgr:AddBattleBehemoth(DEFENDER, unit)
        self._unitMgr:ClearLogicUnits(DEFENDER)
        unit:BattleIn()
        done[behemoth] = true
        return true
    end
    local enable, update, destroy = mgr.Enable, mgr.Update, mgr.Destroy
    function mgr:Enable(unitMgr)
        enable(self, unitMgr)
        local bfid = self._battlefiledID
        local index = BattleHelperUtility:GetBFZoneIndex(bfid)
        local own = entity(bfid, index)
        if not self._rivalTime and own and not done[own] then
            self._rivalTime = DataMgr.Get(BattleData):GetZoneBehemothTime(bfid, DEFENDER, index) or 0
        end
    end
    function mgr:Update(deltaTime)
        update(self, deltaTime)
        if not self._rivalTime then return end
        self._rivalTime = self._rivalTime - deltaTime
        if self._rivalTime > 0 then return end
        local fine, came = pcall(call, self)
        if not fine then
            OfflineLog("opponent's behemoth: " .. tostring(came))
            self._rivalTime = nil
        elseif came then self._rivalTime = nil end
    end
    function mgr:Destroy(...)
        self._rivalTime = nil
        return destroy(self, ...)
    end
end)
if not called then OfflineLog("opponent's behemoth setup failed: " .. tostring(problem)) end

-- The engine ends a fight as soon as the vehicle of a side falls, whatever its heroes are doing. Skills that take a
-- share of the life reach a vehicle too, so between two teams with one the first of them would settle the fight before
-- it began: there the heroes decide. Their summons and the Behemoth do not fight on for them.
local judged, unfair = pcall(function()
    local mgr = require"Battle.Logic.BattleMgr"
    local define = require"Battle.DefineEnum"
    local result = mgr.GetBattleResult
    local function standing(units, camp)
        if next(units:GetPrepareUnits(camp) or {}) then return true end
        for _, unit in pairs(units:GetBattleUnits(camp) or {}) do
            if unit:GetUnitType() == define.EUnitType.Hero and unit:GetBelongUID() == -1 then return true end
        end
        return false
    end
    function mgr:GetBattleResult(...)
        if not self._UnitMgr or not Server.Api.heroesDecide(self._battlefiledID) then return result(self, ...) end
        if not standing(self._UnitMgr, define.ECamp.EAttacker) then return define.EBattleResult.EFail end
        if not standing(self._UnitMgr, define.ECamp.EDefender) then return define.EBattleResult.EVictory end
        return define.EBattleResult.ENone
    end
end)
if not judged then OfflineLog("vehicle rule setup failed: " .. tostring(unfair)) end

-- The skills of both paths of an awakening (Light in slot 6, Dark in slot 7) begin with the bonus of the first
-- awakening. A hero with both would have it twice: the narrower of the two goes, and so does any effect they share.
local joined, apart = pcall(function()
    local skills = require"Battle.Logic.SkillsMgr"
    local SkillsEnum, DefineEnum = require"Battle.Data.SkillsEnum", require"Battle.DefineEnum"
    local addSkill = skills.AddSkill
    local function row(buff) return buff:BuffCfg() end
    local function reach(r) return #tostring(r.tParam) + #tostring(r.tParam2) end
    -- a skill that is also used later keeps what it starts the fight with in a list of its own
    local function opening(skill) return next(skill._startBuffGroup) and skill._startBuffGroup or skill._buffGroup end
    local function once(light, dark)
        local first = Server.Api.cfg("BaseSkills", math.floor(light._sid / 100) * 100 + 11)
        local bonus = {}
        for _, id in ipairs(first and Server.Api.split(first.buffs) or {}) do
            local r = Server.Api.cfg("BaseSkillBuff", id)
            if r and r.buffType ~= 100 then bonus[r.buffType] = true end        -- 100: plain stats, the same in both
        end
        local function same(a, b)
            return a.id == b.id or a.buffType == b.buffType and (bonus[a.buffType]
                or a.tParam == b.tParam and a.tParam2 == b.tParam2 and a.percent == b.percent and a.offset == b.offset)
        end
        for _, ours in ipairs(opening(light)) do
            for _, theirs in ipairs(opening(dark)) do
                for i = #ours, 1, -1 do
                    for k = #theirs, 1, -1 do
                        local a, b = row(ours[i]), row(theirs[k])
                        if same(a, b) then
                            if reach(b) > reach(a) then
                                table.remove(ours, i)
                                break
                            end
                            table.remove(theirs, k)
                        end
                    end
                end
            end
        end
    end
    -- The player's Behemoth brings all there is to choose for its entrance and its ultimate, but does not live long enough
    -- to use them one by one: the chosen one also does what the others do, and what they share once.
    local function together(self)
        for _, kind in ipairs({ SkillsEnum.ESkillType.Initiative, SkillsEnum.ESkillType.CountDown }) do
            local chosen, other = self._skillInfos[kind][1], table.remove(self._skillInfos[kind], 2)
            if other then
                self._skillTags[other._skillTag] = chosen
                chosen._useAddMp = math.max(chosen._useAddMp, other._useAddMp)
                for i, group in ipairs(other._buffGroup) do
                    local into, have = chosen._buffGroup[i], {}
                    for _, buff in ipairs(into) do have[row(buff).id] = true end
                    for _, buff in ipairs(group) do if not have[row(buff).id] then into[#into + 1] = buff end end
                end
            end
        end
    end
    function skills:AddSkill(sid, ...)
        local light, dark = self._skillTags[6], self._skillTags[7]
        local result = addSkill(self, sid, ...)
        local a, b = self._skillTags[6], self._skillTags[7]
        if a and b and (a ~= light or b ~= dark) and math.floor(a._sid / 100) == math.floor(b._sid / 100) then once(a, b) end
        if self._unitType == DefineEnum.EUnitType.Behemoth and not ... then together(self) end
        return result
    end
end)
if not joined then OfflineLog("both paths setup failed: " .. tostring(apart)) end

-- A skill that calls a creature to where the enemies are fails when none are left, and an error in a fight takes its
-- update out of the game's loop: the screen stands still. The creature then appears next to whoever called it.
local aimed, blind = pcall(function()
    local buff = require"Battle.BuffSystem.BuffEntity_4000"
    local create = buff.CreateHeroAttrEntity
    function buff:CreateHeroAttrEntity(id, percentage, kind, skills, target, ...)
        return create(self, id, percentage, kind, skills, target or self._unitTo, ...)
    end
end)
if not aimed then OfflineLog("creature target setup failed: " .. tostring(blind)) end

-- Championship: the server fought every round at a fixed hour and players watched the recording. Here the player's own
-- round waits for a tap on the button that played it.
local cup, battle = pcall(function()
    require(uiTable.Champion_MyBattle.script)
    require(uiTable.ChampionGuess.script)
    return Champion_MyBattle
end)
if cup and type(battle) == "table" then
    local round, play, clock = battle.RefreshInfo_Round, battle.OnPlayBackClick, battle.RefreshInfo_BattleTime
    local function ready()
        return ChampionBattleModel.Chk_Round_Guess() and (ChampionBattleModel.Chk_Battle_Score() or ChampionBattleModel.Chk_Battle_Champion())
    end
    function battle:RefreshInfo_Round(...)
        round(self, ...)
        if not ready() or self.Ctrl_Type.selectedIndex ~= 1 then return end
        self.Com_BattleStart:GetController("Ctrl_State"):SetSelectedIndex(1)
        self.Com_BattleStart:GetChild("Btn_PlayBack").title = "TANDING"
    end
    function battle:OnPlayBackClick(...)
        if ready() then return Server.Api.startCup() end
        return play(self, ...)
    end
    function battle:RefreshInfo_BattleTime(...)
        clock(self, ...)
        if ready() then self.Text_TimeUp.text = "Tekan TANDING untuk mulai ronde ini" end
    end
    -- the main window calls this after a new team is saved; the page never had it
    battle.UpdateBattleFormation = battle.UpdateBattleFormation or battle.CallBack_formationChange
    local tick = ChampionGuess.UpdateTime
    function ChampionGuess:UpdateTime(...)
        tick(self, ...)
        if ready() then self.Text_Time.text = "Tebakan ditutup saat kamu tanding" end
    end
else
    OfflineLog("championship setup failed: " .. tostring(battle))
end

local trash, reason = pcall(require, "Offline/HeroTrash")
if not trash then OfflineLog("no hero dismiss button: " .. tostring(reason)) end
local roles, missing = pcall(require, "Offline/RoleFilter")
if not roles then OfflineLog("no role filter: " .. tostring(missing)) end
local diag, why = pcall(require, "Offline/Diag")
if not diag then OfflineLog("no diagnostics: " .. tostring(why)) end
OfflineLog("offline mod ready")

return true
