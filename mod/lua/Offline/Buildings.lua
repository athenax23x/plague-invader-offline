-- City buildings whose own feature needs other players open another page of the game instead.
return function(api)
    local BUILD = RoleSystemOpenModel.OpenType.Build
    local mine = {}                                     -- building -> { system, window, name }
    function api.building(id, what) mine[id] = what end

    local find = RoleSystemOpenModel.GetBaseSystemOpenConfig
    function RoleSystemOpenModel.GetBaseSystemOpenConfig(id, kind)
        local own = kind == BUILD and mine[id]
        return own and ConfigMgr.Get(ConfigData.BaseSystem):GetById(own.system) or find(id, kind)
    end

    api.patchWindows({
        cityBuildings = function()
            require "UI/MainUI/ComCityMain"
            local press, open = ComCityMain.OnBuildingClick, ComCityMain.AddSystemOpen
            function ComCityMain:OnBuildingClick(id, ...)
                local own = mine[id]
                if not own or not RoleSystemOpenModel.CheckSystemOpen(own.system, false) then return press(self, id, ...) end
                UIWindManage.ShowWind(own.window)
            end
            function ComCityMain:AddSystemOpen(...)
                for id, label in pairs(self.comBuildNameUIMap or {}) do
                    if mine[id] then label.title = mine[id].name end
                end
                return open(self, ...)
            end
        end,
    })
end
