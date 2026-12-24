-- Super Perks (system 76): bonuses that are bought once with diamonds and stay for good.
-- Saved as S.perks = { p2 = 0, ... }: the second a perk runs out, or 0 when it never does.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local DIAMOND, SYSTEM = 1, 76
    local EVENT, AFK, MAIN, DAILY, MECHA, AD, CRUSADE = 2, 3, 5, 6, 7, 10, 11

    -- icon: a picture, or the item whose picture is used. The game's tables have no texts for these.
    local PERKS = {
        { id = EVENT, price = 1500, name = "Event Perk", icon = "tex://UIDynamic/ItemIcon/ItemIcon_1005",
            title = "Double rewards from city and map events", tips = "Works at once",
            des = "City events and map events pay twice the rewards. Level and weekly boxes stay the same." },
        { id = AFK, price = 2000, name = "AFK Perk", icon = "tex://UIDynamic/ItemIcon/ItemIcon_1006",
            title = "Double AFK rewards", tips = "Works at once", buff = "80031#80032",
            des = "AFK rewards and Fast Rewards pay twice as much when you collect them." },
        { id = MAIN, price = 2500, name = "Main Stage Perk", icon = "tex://UIDynamic/ItemIcon/ItemIcon_1008",
            title = "Double rewards from main tasks", tips = "Works at once",
            des = "Main tasks pay twice the rewards. Tasks you finished before are paid once more by mail." },
        { id = DAILY, price = 500, name = "Daily Pack Perk", icon = 40001,
            title = "Buy all daily packs with one tap", tips = "Works at once",
            des = "Adds the One-Tap Pack to the daily packs: it buys every daily pack you have not bought today." },
        { id = MECHA, price = 3000, name = "Mecha Perk", icon = 301,
            title = "Access to every vehicle part", tips = "Already active offline",
            des = "The offline game gives everyone the vehicle benefits of this perk, with or without buying it." },
        { id = 8, price = 1000, name = "Adventure Perk", icon = 315,
            title = "Faster stamina in guild adventures", tips = "No effect offline",
            des = "Guild adventures need other players and are closed offline, so this perk has no effect here." },
        { id = AD, price = 500, name = "Ad Perk", icon = 400,
            title = "Ad rewards without watching ads", tips = "No ads offline",
            des = "The offline game shows no ads. The perk counts as owned wherever the game asks for it." },
        { id = CRUSADE, price = 2000, name = "World Crusade Perk", icon = 330,
            title = "Stronger heroes against the World Boss", tips = "Works at once", buff = "810030#810031",
            des = "One more fight against every World Boss. All heroes deal 20% more damage and take 20% less in it." },
    }
    local byId = {}
    for _, perk in ipairs(PERKS) do byId[perk.id] = perk end

    local function owned() return api.save().perks or {} end

    function api.hasPerk(id)
        local untilTime = owned()["p" .. id]
        return untilTime ~= nil and (untilTime == 0 or untilTime > os.time())
    end

    -- the same rewards, twice as many when the perk is owned
    function api.perkRewards(id, rewards)
        if not api.hasPerk(id) then return rewards end
        local list = {}
        for i, r in ipairs(rewards) do
            list[i] = api.copy(r)
            list[i].b = r.b * 2
        end
        return list
    end
    api.PERK = { Event = EVENT, Afk = AFK, Main = MAIN, Daily = DAILY }

    local function records()
        local list = {}
        for _, perk in ipairs(PERKS) do
            local untilTime = owned()["p" .. perk.id]
            if untilTime then list[#list + 1] = { id = perk.id, expireTime = untilTime } end
        end
        return list
    end

    function H.ProtoID_ActivityPrivilegeList()
        local list = {}
        for i, perk in ipairs(PERKS) do
            local item = type(perk.icon) == "number" and cfg("BaseItem", perk.icon)
            list[i] = { id = perk.id, name = perk.name, title = perk.title, tips = perk.tips, des = perk.des,
                icon = item and item.bIcon or perk.icon, payType = DIAMOND, payId = perk.price, day = 0, gift = 0,
                buff = perk.buff or "", isShow = 1 }
        end
        -- windows look the gift of a perk up without asking whether there is one: number 0 is an empty gift
        ok("ProtoID_ActivityPrivilegeList", { activityGift = { { id = 0 } }, activityPrivilegeList = list,
            roleActivityPrivilegeList = records() })
    end

    -- what the main tasks collected before the perk would have paid on top; wallet items never run out
    local function mainArrears()
        local total, order = {}, {}
        for _, id in ipairs(api.collectedMainTasks()) do
            for _, r in ipairs(api.giftRewards(cfg("BaseMainTask", id).reward)) do
                if not api.isCurrency(r.a) then
                    if not total[r.a] then order[#order + 1] = r.a end
                    total[r.a] = (total[r.a] or 0) + r.b
                end
            end
        end
        local gift = {}
        for i, id in ipairs(order) do gift[i] = { a = id, b = total[id] } end
        return gift
    end

    function H.ProtoID_GetActivityPrivilegeGift(p)
        local perk = byId[tonumber(p.id) or 0]
        local problem = not perk and "perk tidak ada" or api.hasPerk(perk.id) and "perk sudah dimiliki"
        if problem or not api.pay(DIAMOND, perk.price) then
            send("ProtoID_GetActivityPrivilegeGift", 0, { msg = problem or "diamond kurang" })
            return
        end
        local S = api.save()
        S.perks = S.perks or {}
        S.perks["p" .. perk.id] = 0
        api.markDirty()
        if perk.id == MAIN then
            local gift = mainArrears()
            if #gift > 0 then
                api.mail("Main Stage Perk", "Hadiah tambahan untuk tugas utama yang sudah selesai.", gift)
                H.ProtoID_GetMailList()
            end
        end
        ok("ProtoID_GetActivityPrivilegeGift", { roleActivitys = records() })
        if perk.id == DAILY then H.ProtoID_DrechargePackage() end
        if perk.id == CRUSADE then api.moreWorldBoss() end
    end

    ------------------------------------------------------------ what the game asks about perks
    -- the game takes a perk that never ends for one that has ended, and an ended ad perk for a running one
    local have = WelfareData.HaveRolePrivilege
    function WelfareData:HaveRolePrivilege(id)
        return self.mapBasePrivilege:Find(id) ~= nil and have(self, id)
    end
    function WelfareData:IsDoubleWelfare() return self:HaveRolePrivilege(EVENT) end
    function AdvertisementModel.CheckIsHavePrivilege()
        return DataMgr.Get(WelfareData):HaveRolePrivilege(AD)
    end

    -- the top-up window, which is replaced by the V gifts offline, can only advertise perks that cost real money
    local ads = VipModel.GetAdList
    function VipModel.GetAdList(...)
        local list = {}
        for _, ad in ipairs(ads(...) or {}) do
            if ad.relateType ~= VipModel.RelateType.Privilege then list[#list + 1] = ad end
        end
        return list
    end

    -- The page is a tab of the pack window. Both open together: before that the packs stay hidden, and without any
    -- pack to buy the window would stay shut.
    local function pageOpen()
        local kinds = RoleSystemOpenModel.BaseSystemType
        return RoleSystemOpenModel.CheckSystemOpenByType(kinds.ActivityPricilege, false, false)
            or RoleSystemOpenModel.CheckSystemOpenByType(kinds.SubscribePrivilege, false, false)
    end
    api.packsOpen = pageOpen
    local packs = DrechargeData.GetDrechargeInfo
    function DrechargeData:GetDrechargeInfo(page)
        if not page and not pageOpen() then return {} end
        local list = packs(self, page)
        if page or (list and next(list)) then return list end
        return { true }          -- only ever asked whether it is empty
    end

    local function patchPackWindow()
        local window = require(uiTable.DrechargeMain.script)
        local init = window.InitData
        function window:InitData(...)
            init(self, ...)
            local real = self.m_drechargeData
            if not next(real.drechargeData) then
                self.m_drechargeData = setmetatable({ drechargeData = { true } }, { __index = real })
                self.m_drechargeData.GetDrechargeInfo = function(_, page) return real:GetDrechargeInfo(page) end
            end
        end
    end

    -- the page leaves the ad perk out when there are no ads
    local function patchPage()
        require(uiTable.ComSubscribe.script)
        local shown = ComSubscribe.OnShown
        function ComSubscribe:OnShown(...)
            local ads = AdvertisementModel.CheckIsCanAdvertisement
            AdvertisementModel.CheckIsCanAdvertisement = function() return true end
            local good, why = pcall(shown, self, ...)
            AdvertisementModel.CheckIsCanAdvertisement = ads
            if not good then error(why, 0) end
        end
    end

    -- the vehicle window can only ask for real money
    local function patchMechaWindow()
        local window = require(uiTable.WndCarrierSkinPrivileges.script)
        local refresh, pay = window.RefreshInfo, window.OnPayClick
        function window:RefreshInfo(...)
            refresh(self, ...)
            local info = self.PrivilegeInfo
            if type(info) ~= "table" or info.payType ~= DIAMOND then return end
            local mine = api.hasPerk(info.id)
            self.comBg:GetController("Ctrl_Button"):SetSelectedIndex(mine and 0 or 1)
            self.comBg:GetChild("btnSure").title = info.payId .. " Diamonds"
            self.Text_BuyStr.visible = mine
            self.Text_Time.text = mine and "Permanent" or info.tips
        end
        function window:OnPayClick(...)
            local info = self.PrivilegeInfo
            if type(info) ~= "table" or info.payType ~= DIAMOND then return pay(self, ...) end
            if not api.hasPerk(info.id) then HandlerWelfare.SendPrivilegeGift(info.id) end
        end
    end

    -- window scripts can only be changed once the game has loaded everything
    function api.patchWindows(patches)
        local done
        api.onEnterGame[#api.onEnterGame + 1] = function()
            if done then return end
            done = true
            for name, patch in pairs(patches) do
                local good, why = pcall(patch)
                if not good then api.olog("window " .. name .. " failed: " .. tostring(why)) end
            end
        end
    end
    -- the game's own yellow button, for the extra buttons of the mod, and its own yes/no question
    function api.gameButton(parent, title, x, y, scale, press)
        local button = UIPackage.CreateObject("公共ICON", "BtnCommon")
        if not button then return end
        button.title = title
        button:SetScale(scale, scale)                   -- 400 x 140 at full size
        button:SetXY(x, y)
        button.onClick:Set(press, {})                   -- the game asks every click to have an owner
        parent:AddChild(button)
        return button
    end
    function api.confirm(text, yes)
        UIModel.ShowCommonTip({ btnType = WND_COMMON_BTN_TYPE.TowButton, sureFun = yes, des = text })
    end

    api.patchWindows({ packs = patchPackWindow, perks = patchPage, mecha = patchMechaWindow })
    api.onEnterGame[#api.onEnterGame + 1] = function() H.ProtoID_ActivityPrivilegeList() end
end
