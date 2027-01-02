-- The game's own Christmas and Lunar New Year costumes (BaseRoleSkin) for the three people and the floor of the city, the
-- commander on the map and the one of the battle page. A season of the year brings them, or the player's choice (settings).
return function(api)
    local NONE, CHRISTMAS, SPRING = RoleActivityType.Normal, RoleActivityType.Christmas, RoleActivityType.Spring
    local NAME = { [NONE] = "Biasa", [CHRISTMAS] = "Natal", [SPRING] = "Imlek" }
    local ORDER = { NONE, CHRISTMAS, SPRING }

    local function season()
        local day = tonumber(os.date("%m%d", os.time()))
        if day >= 1215 or day <= 106 then return CHRISTMAS end
        return day >= 120 and day <= 220 and SPRING or NONE        -- the new year of the moon falls from 21 January to 20 February
    end
    function api.costume()
        local own = api.save().costume
        return NAME[own] and own or season()
    end

    -- every page asks for the activity that dresses them up, on opening and at midnight
    local running = ActivityData.CheckDayHaveActivity
    function ActivityData:CheckDayHaveActivity(kind, ...)
        if kind ~= ActivityModel.ActivityType.RoleChangesClothes then return running(self, kind, ...) end
        DataMgr.Get(RoleSkinData).CurActivityType = api.costume()
        return api.costume() ~= NONE
    end

    local city
    local function choose(costume)
        local S, before = api.save(), api.costume()
        S.costume = S.costume ~= costume and costume or nil            -- a second tap goes back to the season
        api.markDirty()
        if city and api.costume() ~= before then
            city:ChangeRoleRender()
            city.RoleShowType = MainCityModel.RoleShowType[api.costume() == NONE and "Normal" or "Activity"]
        end
        GlobalFunc.ShowTipWin(S.costume and "Kostum: " .. NAME[costume] .. ". Ketuk lagi untuk ikut tanggal."
            or "Kostum ikut tanggal. Sekarang: " .. NAME[api.costume()], false)
    end

    api.patchWindows({ costume = function()
        require "UI/MainUI/ComCityMain"
        local create = ComCityMain.CreateRoleRender
        function ComCityMain:CreateRoleRender(...)
            city = self
            return create(self, ...)
        end
        -- one more row in the game's settings, like the one for the quality
        local Setting = require(uiTable.WndSettingUI.script)
        local bind, show = Setting.BindEvent, Setting.OnShown
        local function tick(window)
            for i, costume in ipairs(ORDER) do
                window.costume:GetChild("check" .. i):GetController("Ctrl_Select"):SetSelectedIndex(api.costume() == costume and 1 or 0)
            end
        end
        function Setting:BindEvent(...)
            bind(self, ...)
            self.costume = self.ComCheckList:AddItemFromPool("ui://角色/ComQuality")
            self.costume:GetChild("txtTitle").text = "Kostum kota"
            for i, costume in ipairs(ORDER) do
                local check = self.costume:GetChild("check" .. i)
                check.title = NAME[costume]
                check.onClick:Set(function()
                    choose(costume)
                    tick(self)
                end, self)
            end
        end
        function Setting:OnShown(...)
            tick(self)
            return show(self, ...)
        end
    end })
end
