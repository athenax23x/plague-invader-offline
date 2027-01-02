-- A button on each long upgrade page that jumps to the next milestone. The jump is free and stops at the last level
-- of the game; the page's own button works as before. What each jump does is next to its data (api.steppers).
return function(api)
    local SCALE, W, H, GAP = 0.6, 240, 84, 14           -- the game's button is 400 x 140 at full size

    api.stepButtons = {}                                -- name -> { button, page }: the last page of each kind shown
    local buttons = setmetatable({}, { __mode = "k" })  -- page -> its buttons by name

    local function press(name, find, again)
        local step = find()
        if not step then return end
        api.confirm("Naikkan langsung ke " .. step.to .. "? Gratis.", function()
            local now = find()                          -- the page may have moved on while the question stood
            if now and now.to == step.to then now.go() end
            api.later(function()
                local good, why = pcall(again)
                if not good then api.olog("step button " .. name .. ": " .. tostring(why)) end
            end)
        end)
    end

    -- shows the button beside the page's own one (anchor), naming the next milestone, or hides it at the last level.
    -- beside(anchor) gives the place from the anchor's top left corner.
    local function show(name, page, anchor, find, beside)
        local own = buttons[page] or {}
        buttons[page] = own
        local button = own[name]
        if button == nil then
            button = api.gameButton(anchor.parent, "", 0, 0, SCALE, function()
                press(name, find, function() show(name, page, anchor, find, beside) end)
            end) or false
            own[name] = button
        end
        if not button then return end
        api.stepButtons[name] = { button = button, page = page }
        local step = find()
        button.visible = step ~= nil
        if not step then return end
        button.title = "Ke " .. step.to
        local x, y = 0, 0
        if beside then x, y = beside(anchor) else x, y = anchor.width + GAP, (anchor.height - H) / 2 end
        button:SetXY(anchor.x + x, anchor.y + y)
    end

    -- after the page has drawn itself, by any of these methods, its button follows
    local function follow(name, script, methods, parts, class)
        local got = require(script)
        class = class or got
        for _, method in ipairs(methods) do
            local draw = class[method]
            class[method] = function(self, ...)
                local out = draw(self, ...)
                local good, why = pcall(function()
                    local anchor, find, beside = parts(self)
                    if anchor then show(name, self, anchor, find, beside) end
                end)
                if not good then api.olog("step button " .. name .. ": " .. tostring(why)) end
                return out
            end
        end
    end

    local S = api.steppers
    local function confirmOf(self) return self.comBg:GetChild("btnSure") end

    api.patchWindows({
        stepFaction = function()
            require("UI/Resonance/ElementMain")
            follow("faction", "UI/Resonance/ElementMain", { "RefreshUpData" }, function(self)
                -- low, under the line of text the last three factions show above their button
                return self.BtnSynthesis, function() return S.faction(self.tabSelect) end,
                    function(anchor) return anchor.width + GAP, anchor.height - H end
            end)
        end,
        stepFactionSkill = function()
            follow("factionSkill", uiTable.ElementSkillInfo.script, { "Refresh" }, function(self)
                return confirmOf(self), function() return S.factionSkill(self.element, self.skillSort) end
            end)
        end,
        stepGuildTech = function()
            follow("guildTech", uiTable.WndGuildTechMain.script, { "RefreshCostAndBtn", "RefreshSkillList" }, function(self)
                return self.btnUpgrade, function() return self.m_curSelectedProfession ~= PROFESSION.All and S.guildTech() or nil end
            end)
        end,
        stepResonance = function()
            require("UI/Resonance/ComResonanceCenter")      -- this one only sets a global
            follow("resonance", "UI/Resonance/ComResonanceCenter", { "RefreshLv" }, function(self)
                return self.btnSure, S.resonance
            end, ComResonanceCenter)
        end,
        stepHonorCore = function()
            require("UI/Resonance/ComResonanceCore")         -- this one only sets a global
            follow("honorCore", "UI/Resonance/ComResonanceCore", { "InitInfo" }, function(self)
                return self.btnActivate, function() return S.honorCore() end
            end, ComResonanceCore)
        end,
        stepHonorEnhance = function()
            follow("honorEnhance", "UI/Resonance/WndResonanceTrophy", { "RefreshInfo" }, function(self)
                return self.btnUpLv, function() return S.honorEnhance() end
            end)
        end,
        stepHonorCauldron = function()
            follow("honorCauldron", uiTable.WndResonanceGem.script, { "RefreshInfo" }, function(self)
                return confirmOf(self), function() return S.honorCauldron() end
            end)
        end,
        stepCauldron = function()
            follow("cauldron", uiTable.WndCarrierGem.script, { "RefreshInfo" }, function(self)
                return confirmOf(self), function() return S.cauldron() end
            end)
        end,
        stepMecha = function()
            local script = "UI/CarrierMain/ComCarrierMain"
            require(script)                                 -- this one only sets a global
            -- one button on each tab; only the one of the tab that is open shows
            for _, tab in ipairs({ { "carrierLevel", "UpLevel", "Btn_UpLevel" },
                { "carrierMod", "Transform", "BtnTransform" }, { "carrierStar", "UpStar", "Btn_UpStar" } }) do
                local name, menu, own = tab[1], tab[2], tab[3]
                follow(name, script, { "RefrreshInfo_MenuInfo" }, function(self)
                    -- the buttons of the last two tabs stand near the right edge: the jump goes above them there
                    return self[own], function()
                        if self.SelectMenu ~= self.MenuType[menu] then return nil end
                        return S[name]()
                    end, menu ~= "UpLevel" and function(anchor) return anchor.width - W, -H - 8 end or nil
                end, ComCarrierMain)
            end
        end,
        stepTreasure = function()
            follow("treasure", uiTable.WndSecretTreasureProperty.script, { "InitPage" }, function(self)
                local id = self.itemID ~= 0 and self.itemID or self.id
                return self.UpgradeNeeds:GetChild("btnSure"), function() return S.treasure(id) end
            end)
        end,
        stepRefine = function()
            require("UI/HeroUp/ComHeroRuneRefine")          -- this one only sets a global
            follow("refine", "UI/HeroUp/ComHeroRuneRefine", { "RefreshInfo" }, function(self)
                return self.Btn_Left, function() return S.refine(self.equipEntity:Id()) end,
                    function(anchor) return (anchor.parent.width - W) / 2 - anchor.x, anchor.height + 12 end
            end, ComHeroRuneRefine)
        end,
        stepSetStar = function()
            require("UI/HeroUp/ComHeroRuneUpStar")
            follow("setStar", "UI/HeroUp/ComHeroRuneUpStar", { "RefreshInfo" }, function(self)
                return self.Btn_Confirm, function() return S.setStar(self.RuneEntity:Id()) end,
                    function(anchor) return 80, anchor.height + 54 end
            end, ComHeroRuneUpStar)
        end,
        stepToy = function()
            require("UI/Toy/ComToyUpStar")
            follow("toy", "UI/Toy/ComToyUpStar", { "RefreshInfo" }, function(self)
                return self.BtnBaseReward, function()
                    local step = S.toy(self._ToyEntity:Id())
                    return step and { to = step.to, go = function()
                        step.go(function(id)        -- on the phone a field set to nil is gone, so only a known toy
                            local toy = ToyModel.GetEntityById(id)
                            if toy then self._ToyId, self._ToyEntity = id, toy end
                        end)
                    end }
                end, function() return 320, 65 end
            end, ComToyUpStar)
        end,
        stepBehemoth = function()
            require("UI.TaiTanJuShou.ComCarrierMonsterMainBottom")
            follow("behemoth", "UI.TaiTanJuShou.ComCarrierMonsterMainBottom", { "RefreshMonsterInfo" }, function(self)
                return self.btn_upgrade, function() return S.behemoth(self.monster_id) end
            end)
        end,
    })
end
