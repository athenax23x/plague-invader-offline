-- A role filter under the faction filter of the hero list. It is a second copy of the game's own selector, so both rows
-- have the same frame; each is drawn smaller so that the two fit where the one was.
local SCALE = 0.8
local ROLES = { PROFESSION.All, PROFESSION.Armed, PROFESSION.Shoot, PROFESSION.Raid, PROFESSION.Support, PROFESSION.Fire }

local function safe(label, fn, ...)
    local good, err = pcall(fn, ...)
    if not good then OfflineLog("role filter, " .. label .. ": " .. tostring(err)) end
    return good
end

-- the game draws a role button bare; this gives it the frame, the "All" face and the mark of a faction button
local function dress(selector)
    local draw = selector.CellOfCampItem
    selector.CellOfCampItem = function(self, index, item)
        draw(self, index, item)
        local role = item.iTag
        local all = role == PROFESSION.All
        if all then
            item.icon = HeroModel.GetHeroCampImage(CAMP_TYPE.All)
            item.title = L(7)
        end
        item:GetController("Ctrl_Type"):SetSelectedIndex(all and 1 or 0)
        item:GetController("Ctrl_Bg"):SetSelectedIndex(1)
        item:GetController("Ctrl_IsShow"):SetSelectedIndex(0)
        item:GetController("Ctrl_Select"):SetSelectedIndex(role == self.selectIndex and 1 or 0)
    end
end

local function build(page)
    local camps = page.ComCampSelect
    -- the game's own switch to roles goes: it has a row of its own now
    for i = #camps.showList, 1, -1 do
        if camps.showList[i] == CAMP_TYPE.Pro then table.remove(camps.showList, i) end
    end
    camps.listCamp.width = 110 * #camps.showList
    camps:UpdateList()

    local roles = UIPackage.CreateObject("公共ICON", "ComCampSelect")
    page:AddChild(roles)
    dress(roles)
    local list = {}
    for i, role in ipairs(ROLES) do list[i] = role end
    roles:InitInfo({ type = COM_SELECT_TYPE.Profession, showList = list, onlyInit = true,
        clickFun = function(role)             -- this selector keeps its choice in the field for factions
            page.offlineProfession = role
            page.heroList:ScrollToView(0)
            page.heroList.numItems = 0
            page.isShowAni = true
            page:OnCampClick(page.curCamp, role)
        end })
    roles:UpdateList()
    page.offlineRole = roles

    camps:SetScale(SCALE, SCALE)
    roles:SetScale(SCALE, SCALE)
    -- the list gives up the height of the second row; the faction row follows the end of the list
    local extra = math.floor(2 * camps.height * SCALE - camps.height)
    page.listHero.height = page.listHero.height - extra
end

-- the two rows under the list, in the middle, whatever the height of the screen
local function place(page)
    local camps, roles = page.ComCampSelect, page.offlineRole
    local x = (page.width - camps.width * SCALE) / 2
    camps:SetXY(x, page.listHero.y + page.listHero.height + 7)
    roles:SetXY(x, camps.y + camps.height * SCALE)
end

local function patchTab(class)
    local ctor, shown, pick = class.ctor, class.OnShown, class.OnCampClick
    class.ctor = function(self, ...)
        self.offlineRole, self.offlineProfession = false, false   -- on the phone a field never set is an error
        ctor(self, ...)
        safe("filter", build, self)
    end
    class.OnCampClick = function(self, camp, pro)
        return pick(self, camp, self.offlineProfession or pro)
    end
    class.OnShown = function(self, ...)
        if self.offlineRole then      -- the page opens on everyone, like the faction row
            self.offlineRole:SetCampByCamp(PROFESSION.All, PROFESSION.All)
            self.curPro, self.offlineProfession = PROFESSION.All, PROFESSION.All
            safe("place", place, self)
        end
        return shown(self, ...)
    end
end

local initWind = WindowBase.InitWind
local patched = false
WindowBase.InitWind = function(self, name, ...)
    local class = not patched and name == "WndMainUI" and rawget(_G, "ComHeroMain")
    if class then
        patched = true
        safe("patch", patchTab, class)
    end
    return initWind(self, name, ...)
end
