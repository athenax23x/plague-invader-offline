-- A button on each long upgrade page that jumps to the next milestone. The jump is free and stops at the last level
-- of the game; the page's own button works as before. What each jump does is next to its data (api.steppers).
return function(api)
    local SCALE, W, H, GAP = 0.6, 240, 84, 14           -- the game's button is 400 x 140 at full size

    api.stepButtons = {}                                -- name -> { button, page }: the last page of each kind shown
    local buttons = setmetatable({}, { __mode = "k" })  -- page -> its button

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
        local button = buttons[page]
        if button == nil then
            button = api.gameButton(anchor.parent, "", 0, 0, SCALE, function()
                press(name, find, function() show(name, page, anchor, find, beside) end)
            end) or false
            buttons[page] = button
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
        stepTreasure = function()
            follow("treasure", uiTable.WndSecretTreasureProperty.script, { "InitPage" }, function(self)
                local id = self.itemID ~= 0 and self.itemID or self.id
                return self.UpgradeNeeds:GetChild("btnSure"), function() return S.treasure(id) end
            end)
        end,
        stepBehemoth = function()
            require("UI.TaiTanJuShou.ComCarrierMonsterMainBottom")
            follow("behemoth", "UI.TaiTanJuShou.ComCarrierMonsterMainBottom", { "RefreshMonsterInfo" }, function(self)
                return self.btn_upgrade, function() return S.behemoth(self.monster_id) end
            end)
        end,
    })
end
