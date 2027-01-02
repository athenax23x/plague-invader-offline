-- Hero Combo ("Bond" in the game's texts): a pair of heroes that were both owned once makes the first of the two stronger.
-- The window is the game's own; its button in the hero gallery was switched off and its two requests had lost their numbers.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    for i, name in ipairs({ "ProtoID_HeroComboList", "ProtoID_HeroCombo" }) do
        netEventIDs[name] = 990000 + i                         -- its old numbers belong to other requests now
        netEventHandler[990000 + i] = name
    end

    local function active() return api.save().heroCombo or {} end      -- combo id -> true
    local function list()
        local out = {}
        for id in pairs(active()) do out[#out + 1] = { comboId = id } end
        return { heroComboList = out }
    end
    function H.ProtoID_HeroComboList() ok("ProtoID_HeroComboList", list()) end
    function H.ProtoID_HeroCombo(p)
        local id = api.whole(p.comboId)
        local row = id and cfg("BaseHeroCombo", id)
        local both = row and select(2, HeroModel.IsNewHero(row.hero1, true)) and select(2, HeroModel.IsNewHero(row.hero2, true))
        if not both or active()[id] then return send("ProtoID_HeroCombo", 0, { msg = "tidak bisa" }) end
        api.save().heroCombo = active()
        active()[id] = true
        api.markDirty()
        api.refreshHeroes()
        ok("ProtoID_HeroCombo", {})
        ok("ProtoID_HeroComboList", list())
    end

    local function bonuses(baseId, add)
        for id in pairs(active()) do
            local row = cfg("BaseHeroCombo", id)
            if row and row.hero1 == baseId then add(row.attrId1) end
        end
    end
    -- the opponents' heroes go through here as well, so both sides have the same combos
    api.statSources[#api.statSources + 1] = function(h, total)
        bonuses(h.baseId, function(attrId) api.addAttr(total, attrId) end)
    end
    -- the game works out strength by itself for its previews of the next level or star, where it had left combos out
    local attrOf = AttrModel.GetAttrByBaseId
    function AttrModel.GetAttrByBaseId(baseId, lv, star, resonanceLv, params, ...)
        local entity = attrOf(baseId, lv, star, resonanceLv, params, ...)
        if not AttrModel.ChkHeroAttrPassInfo(params or {}) then
            bonuses(baseId, function(attrId) entity:AddCfgAttr(cfg("BaseAttr", attrId)) end)
        end
        return entity
    end

    api.onEnterGame[#api.onEnterGame + 1] = function()         -- a change of language loads the tables again
        -- six combos name bonuses that do not exist (120021, 120022); the other camps' pairs (120011, 120012) all have the same two
        local rows = ConfigMgr.Get(ConfigData.BaseHeroCombo)
        for i = 1, rows:GetCount() do
            local row = cfg("BaseHeroCombo", rows:GetByIndex(i).id)
            if not cfg("BaseAttr", row.attrId1) then rawset(row, "attrId1", row.attrId1 - 10) end
        end
        -- two English texts that only this window uses are broken: "0.0" and "Have {0{1}"
        local tips = LanguageModel.GetBaseTipsTable()
        for id, text in pairs({ ["500355"] = "+{0}", ["500358"] = "Have {0}" }) do
            if tips[id] and tips[id].en then tips[id].en = text end
        end
    end

    -- its button on a hero's page of the gallery, below Story: placed by the developer, then hidden for good
    api.patchWindows({ heroCombo = function()
        local Book = require(uiTable.WndHeroBook.script)
        local update = Book.UpdateView
        function Book:UpdateView()
            update(self)
            self.btnCombo.title, self.btnCombo.icon = L(500357), "ui://资源_公共资源/anniu_xt01_jiban"        -- it has Story's icon
            self.btnCombo.visible = HeroModel.GetTbCombo(self.heroEntity:BaseId()) ~= nil
            self.btnCombo.onClick:Set(self.OnComboClick, self)
        end
    end })
end
