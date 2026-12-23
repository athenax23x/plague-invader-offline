-- Dismissing spare heroes: a button on the hero tab that opens the game's own dismiss page, and a tier filter there.
-- Everything drawn here is made of plain FairyGUI objects; if that fails the pages stay as the game made them.
local MAX = 100                       -- heroes per press
local Server = require("Offline/Server")
local ROW, GAP = 64, 6
local TIERS = { { "Semua", 0, 99 }, { "Basic 3", 0, 3 }, { "Basic 4", 4, 4 }, { "Basic 5", 5, 5 },
    { "Merah 1", 6, 6 }, { "Merah 2", 7, 7 }, { "Merah 3", 8, 8 }, { "Merah 4", 9, 9 }, { "Mahkota", 10, 99 } }

local function safe(label, fn, ...)
    local good, err = pcall(fn, ...)
    if not good then OfflineLog("hero dismiss, " .. label .. ": " .. tostring(err)) end
    return good
end

-- the table names a reward for the first three camps only; the others get the same
local campReward = HeroModel.GetBreakCampReward
HeroModel.GetBreakCampReward = function()
    local list = campReward()
    if not getmetatable(list) then
        setmetatable(list, { __index = function(t) return rawget(t, 1) or {} end })
    end
    return list
end

---------------------------------------------------------------- drawing
local function paint(b, on)
    local color = on and Color.New(0.93, 0.55, 0.13, 1) or Color.New(0.16, 0.2, 0.27, 0.95)
    b.back:DrawRect(b.w, b.h, 0, color, color)
end

local function button(parent, owner, text, w, h, size, fn)
    local b = { w = w, h = h, root = GComponent.New(), back = GGraph.New(), text = GTextField.New() }
    b.root:SetSize(w, h)
    b.root.opaque = true              -- takes the touch itself
    b.back:SetSize(w, h)
    b.back.touchable = false
    paint(b, false)
    b.root:AddChild(b.back)
    local format = b.text.textFormat
    format.size = size
    format.color = Color.New(1, 1, 1, 1)
    b.text.textFormat = format
    b.text.text = text
    b.text.touchable = false
    b.root:AddChild(b.text)
    b.text:SetXY(math.floor((w - b.text.width) / 2), math.floor((h - b.text.height) / 2))
    b.root.onClick:Set(fn, owner)
    parent:AddChild(b.root)
    return b
end

---------------------------------------------------------------- hero tab
local function stronger(a, b)
    if a:Star() ~= b:Star() then return a:Star() > b:Star() end
    if a:Level() ~= b:Level() then return a:Level() > b:Level() end
    return a:Id() < b:Id()
end

local function keep(best, hero)
    local id = hero:BaseId()
    if not best[id] or stronger(hero, best[id]) then best[id] = hero end
end

local function keepers(page)
    local best = {}
    for _, hero in page.dataHero:MapHaveHero():pairs() do keep(best, hero) end
    return best
end

local function openPage()
    soundMgr:PlayUISound(AUDIO_UI.Click)
    if RoleSystemOpenModel.CheckSystemOpen(RoleSystemOpenModel.BaseSystemType.HeroBreak, true) then
        UIWindManage.ShowWind("WndRebirthMain", { type = HREO_TAB.Break })
    end
end

local function patchTab(class)
    local ctor, shown, update = class.ctor, class.OnShown, class.UpdateHeroList
    class.ctor = function(self, ...)
        self.offlineHighest, self.offlineAscend = false, false
        self.offlineTrash = false     -- on the phone a field that was never set is an error, not nil
        ctor(self, ...)
        safe("button", function() self.offlineTrash = button(self, self, "Buang Hero", 180, 60, 28, openPage) end)
        safe("ascend", function()
            self.offlineAscend = button(self, self, "Ascend tertinggi", 228, 60, 25, function()
                self.offlineHighest = not self.offlineHighest
                paint(self.offlineAscend, self.offlineHighest)
                self.heroList.numItems = 0
                self:UpdateView()
                if #self.heroEntityList > 0 then self.heroList:ScrollToView(0) end
            end)
        end)
    end
    class.UpdateHeroList = function(self, ...)
        if self.offlineHighest then
            local best, visible = {}, {}
            for _, hero in ipairs(self.heroEntityList) do keep(best, hero) end
            for _, hero in pairs(best) do visible[#visible + 1] = hero end
            table.sort(visible, stronger)
            self.heroEntityList = visible
        end
        return update(self, ...)
    end
    class.OnShown = function(self, ...)
        shown(self, ...)
        if self.offlineTrash then
            safe("button place", function()
                self.offlineTrash.root:SetXY(self.btnLineup.x - 195, self.btnLineup.y - 5)
                if self.offlineAscend then
                    self.offlineAscend.root:SetXY(math.max(0, self.btnLineup.x - 435),
                        self.btnLineup.y - (self.btnLineup.x < 435 and 71 or 5))
                end
            end)
        end
    end
end

---------------------------------------------------------------- dismiss page
local function patchPage(class)
    local bind, list, shown, camp, dismiss = class.BindEvent, class.GetHeroList, class.OnShown, class.OnCampClick, class.OnBreakClick

    local function refresh(self)
        self:OnRefreshList()
        self:OnRefreshSelectNum()
        self:OnRefreshCancelBtn()
        self:RefreshBreakReward()
    end

    class.BindEvent = function(self, ...)
        self.offlineDuplicates = false
        self.offlineTier, self.offlineList, self.offlineChips = 1, false, false      -- see offlineTrash
        bind(self, ...)
        self.nLimitQuality, self.nMaxNum = 99, MAX
    end

    class.GetHeroList = function(self)
        local tier, out = TIERS[self.offlineTier], {}
        local used = Server.assignedHeroes()
        local best = self.offlineDuplicates and keepers(self)
        for _, hero in ipairs(list(self)) do
            if not used[hero:Id()] and hero:LockState() ~= 1 and hero:Star() >= tier[2] and hero:Star() <= tier[3]
                and (not best or best[hero:BaseId()]:Id() ~= hero:Id()) then out[#out + 1] = hero end
        end
        table.sort(out, function(a, b)
            if a:Star() ~= b:Star() then return a:Star() < b:Star() end
            if a:BaseId() ~= b:BaseId() then return a:BaseId() < b:BaseId() end
            if a:Level() ~= b:Level() then return a:Level() < b:Level() end
            return a:Id() < b:Id()
        end)
        return out
    end

    -- Keep the bottom edge fixed across repeated opens and the opening animation.
    local function place(self)
        local l, was = self.listHero, self.offlineList
        if not was then
            was = { x = l.x, y = l.y, w = l.width, h = l.height }
            self.offlineList = was
        end
        local offset = 2 * ROW + 3 * GAP
        l:SetXY(was.x, was.y + offset)
        l:SetSize(was.w, was.h - offset)
    end

    local function tiers(self)
        if not self.offlineChips then
            place(self)
            local was, chips = self.offlineList, {}
            local w = math.floor((was.w - GAP * (#TIERS - 1)) / #TIERS)
            for i, tier in ipairs(TIERS) do
                chips[i] = button(self.listHero.parent, self, tier[1], w, ROW, 24, function()
                    soundMgr:PlayUISound(AUDIO_UI.Click)
                    self.offlineTier, self.tbSelectId = i, {}
                    for n, chip in ipairs(chips) do paint(chip, n == i) end
                    refresh(self)
                end)
                chips[i].root:SetXY(was.x + (i - 1) * (w + GAP), was.y + GAP)
            end
            local width = math.floor((was.w - GAP) / 2)
            local toggle
            toggle = button(self.listHero.parent, self, "Duplikat saja", width, ROW, 26, function()
                self.offlineDuplicates = not self.offlineDuplicates
                self.tbSelectId = {}
                paint(toggle, self.offlineDuplicates)
                refresh(self)
            end)
            local pick = button(self.listHero.parent, self, "Pilih hingga " .. MAX, width, ROW, 26, function()
                self.offlineDuplicates = true
                paint(toggle, true)
                self:OnOnekeyClick()
            end)
            toggle.root:SetXY(was.x, was.y + ROW + 2 * GAP)
            pick.root:SetXY(was.x + width + GAP, was.y + ROW + 2 * GAP)
            self.offlineChips = chips
        end
        place(self)
        for n, chip in ipairs(self.offlineChips) do paint(chip, n == self.offlineTier) end
    end

    class.OnShown = function(self, ...)
        shown(self, ...)
        safe("tiers", tiers, self)
        -- the opening animation of the page may put the list back
        fgui.add_timer(0.6, 1, function() if self.offlineChips then safe("list place", place, self) end end)
    end

    -- what is selected is always on the screen
    class.OnCampClick = function(self, ...)
        self.tbSelectId = {}
        camp(self, ...)
        refresh(self)
    end

    -- quick select: of every hero the strongest copy stays
    class.OnOnekeyClick = function(self)
        soundMgr:PlayUISound(AUDIO_UI.Click)
        local best = keepers(self)
        self.tbSelectId = {}
        local count = 0
        for _, hero in ipairs(self:GetHeroList()) do
            if count >= self.nMaxNum then break end
            if best[hero:BaseId()]:Id() ~= hero:Id() then
                self.tbSelectId[hero:Id()] = hero:Id()
                count = count + 1
            end
        end
        if count == 0 then GlobalFunc.ShowTipWin("Tidak ada hero duplikat di sini") end
        refresh(self)
    end

    class.OnBreakClick = function(self, ...)
        local red, count, selected = 0, 0, {}
        for _, id in pairs(self.tbSelectId) do
            count, selected[id] = count + 1, true
            local hero = self.dataHero:GetHeroEntityById(id)
            if hero and hero:Star() > 5 then red = red + 1 end
        end
        if count == 0 or (red == 0 and not self.offlineDuplicates) then return dismiss(self, ...) end
        local duplicates = self.offlineDuplicates
        local message = "Buang " .. count .. (duplicates and " hero duplikat" or " hero") .. "?"
        if red > 0 then message = message .. " Termasuk " .. red .. " bintang merah atau mahkota." end
        UIWindManage.ShowWind("WndCommonTip", { des = message, btnType = WND_COMMON_BTN_TYPE.TowButton, sureFun = function()
            local valid = 0
            for _, hero in ipairs(self:GetHeroList()) do
                local id = hero:Id()
                if selected[id] and self.tbSelectId[id] == id then valid = valid + 1 end
            end
            if duplicates == self.offlineDuplicates and valid == count and table.len(self.tbSelectId) == count then
                return dismiss(self)
            end
            self.tbSelectId = {}
            refresh(self)
            GlobalFunc.ShowTipWin("Daftar hero berubah. Pilih ulang.")
        end })
    end
end

---------------------------------------------------------------- the two classes load with their windows
local WANTED = { WndMainUI = { "ComHeroMain", patchTab }, WndRebirthMain = { "ComHeroBreak", patchPage } }
local initWind = WindowBase.InitWind
WindowBase.InitWind = function(self, name, ...)
    local want = WANTED[name]
    local class = want and rawget(_G, want[1])
    if class then
        WANTED[name] = nil
        safe(want[1], want[2], class)
    end
    return initWind(self, name, ...)
end
