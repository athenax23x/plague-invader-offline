-- What a hero can be made for: the specializations of its role, and signature toys for the ascending heroes the game
-- gave none. Also the list both this and the reforging of armour (Gear.lua) are picked from.
return function(api)
    local cfg = api.cfg

    ---------------------------------------------------------------- the picker
    -- The game's own list of talents ("Select a talent to replace"), with other rows. options = { { icon, name, text } },
    -- current = the place of the one in use, pick(place) takes another; true when it was taken.
    function api.choose(options, current, tip, pick)
        UIWindManage.ShowWind("WndPotentialSkillSelectNew", { choice = options, current = current, tip = tip, pick = pick })
    end

    ---------------------------------------------------------------- specializations
    -- Two for each of the five professions: a gain and a price, in ten-thousandths, under the names of the battle engine.
    -- The price is always one that bites: a damage bonus of gear cannot go below nothing there, the final damage can.
    -- The strength shown stays as it is. In a Tactical Arena the second one also changes how the hero moves (Brain.lua).
    -- None chosen: everything as before.
    local ICON = "tex://UIDynamic/AttrIcon/AttrIcon1/Attricon_qn_"
    local SPECS = {
        [1] = { { name = "Benteng", icon = "01_10", stats = { finalImmuneDamage = 1000, finalDamage = -1000 }, arena = "selalu jaga barisan belakang" },
            { name = "Penerobos", icon = "01_11", stats = { finalDamage = 1000, finalImmuneDamage = -1000 }, arena = "maju duel, nggak jaga belakang" } },
        [2] = { { name = "Penembak Jitu", icon = "02_04", stats = { critOffset = 1200, finalImmuneDamage = -800 } },
            { name = "Penembak Lincah", icon = "02_08", stats = { dodgeOffset = 1000, finalDamage = -800 } } },
        [3] = { { name = "Eksekutor", icon = "03_09", stats = { critOffset = 1200, finalImmuneDamage = -800 }, arena = "incar barisan belakang lawan" },
            { name = "Petarung", icon = "03_07", stats = { finalImmuneDamage = 1200, finalDamage = -800 }, arena = "bertarung di depan bareng tim" } },
        [4] = { { name = "Tabib", icon = "04_12", stats = { recoveryRate = 2000, finalImmuneDamage = -800 }, arena = "dekat teman yang terluka" },
            { name = "Pendeta Perang", icon = "04_10", stats = { finalDamage = 1200, recoveryRate = -2000 }, arena = "incar kerumunan lawan" } },
        [5] = { { name = "Penghancur", icon = "05_14", stats = { atkErpct = 1500, finalImmuneDamage = -800 } },
            { name = "Penyihir Perisai", icon = "20", stats = { finalImmuneDamage = 1000, finalDamage = -1000 } } },
    }
    api.SPECS = SPECS
    local LABEL = { { "finalDamage", "Damage" }, { "finalImmuneDamage", "Damage Reduction" }, { "critOffset", "Crit Rate" }, { "dodgeOffset", "Dodge" },
        { "recoveryRate", "Heal" }, { "atkErpct", "Isi Energi" } }

    local function specsOf(h) return SPECS[(cfg("BaseHero", h.baseId) or {}).profession] or {} end

    -- the opponents' heroes go through here as well
    api.statSources[#api.statSources + 1] = function(h, total)
        local spec = specsOf(h)[h.spec or 0]
        if not spec then return end
        total.special.spec, total.special.fight = h.spec, spec.stats
    end

    local function describe(spec)
        local gain, price = {}, {}
        for _, label in ipairs(LABEL) do
            local value = spec.stats[label[1]]
            if value then
                table.insert(value > 0 and gain or price, addUBBColor(string.format("%s %+g%%", label[2], value / 100),
                    value > 0 and COLOR_COM_NUM.Green3 or COLOR_COM_NUM.Red))
            end
        end
        return table.concat(gain, "  ") .. "  " .. table.concat(price, "  ") .. (spec.arena and "\nTactical Arena: " .. spec.arena or "")
    end

    function api.chooseSpec(heroId, tip)
        local h = api.save().heroes[heroId]
        if not h then return false end
        local options = { { name = "Tanpa Spesialisasi", icon = HeroModel.GetHeroProfessionImage(cfg("BaseHero", h.baseId).profession),
            text = "Stat dan gaya main bawaan hero." } }
        for i, spec in ipairs(specsOf(h)) do options[i + 1] = { name = spec.name, icon = ICON .. spec.icon, text = describe(spec) } end
        api.choose(options, (h.spec or 0) + 1, tip, function(place)
            local mine = api.save().heroes[heroId]              -- it may be gone by now
            if not mine then return false end
            mine.spec = place > 1 and place - 1 or nil
            api.markDirty()
            return true
        end)
        return true
    end

    ---------------------------------------------------------------- signature toys
    -- The game has one for each of its 33 best heroes. These are for the 13 others that ascend as far, made the same way:
    -- effect = the toy whose skill it has, bonus = the toy whose bonus stat it gives, icon = the picture of a common toy.
    local SIGNATURE = {
        { hero = 10010, name = "Lily's Needle", icon = 3004010, effect = 110115, bonus = 110316 },
        { hero = 10011, name = "Samurai's Twin Gyro", icon = 3010010, effect = 110218, bonus = 110115 },
        { hero = 10012, name = "Captain's Whistle", icon = 3008030, effect = 110315, bonus = 110501 },
        { hero = 10013, name = "Medic's Stethoscope", icon = 3008040, effect = 110215, bonus = 110116 },
        { hero = 20010, name = "Champion's Hammer", icon = 3008050, effect = 110117, bonus = 110314 },
        { hero = 20011, name = "Shadow Yo-yo", icon = 3008010, effect = 110604, bonus = 110214 },
        { hero = 20012, name = "Blessed Bubble Gun", icon = 3010020, effect = 110116, bonus = 110318 },
        { hero = 20013, name = "Magician's Wand", icon = 3006040, effect = 110114, bonus = 110217 },
        { hero = 30010, name = "Outlaw's Slingshot", icon = 3006010, effect = 110317, bonus = 110406 },
        { hero = 30011, name = "Slime Capsule", icon = 3006030, effect = 110314, bonus = 110117 },
        { hero = 30012, name = "Killer's Boomerang", icon = 3004040, effect = 110316, bonus = 110503 },
        { hero = 30013, name = "Poison Bubble Ring", icon = 3004020, effect = 110216, bonus = 110505 },
        { hero = 60003, name = "Wonder Cat's Duck", icon = 3006020, effect = 110402, bonus = 110216 },
    }
    api.SIGNATURE = SIGNATURE

    local function clone(tableName, from, id, changes)
        local row, source = {}, cfg(tableName, from)
        for column in pairs(ConfigMgr.Get(ConfigData[tableName])._baseData.tab2Index) do row[column] = source[column] end
        for column, value in pairs(changes) do row[column] = value end
        row.id = nil
        return api.addRow(tableName, id, row)
    end

    -- numbered as the game numbers its own: hero 20016, toy 110216, item 3112160. A change of language loads the tables
    -- again, and the shop that sells them is filled at login, so EventShop.lua calls this first.
    function api.signatureToys()
        for _, one in ipairs(SIGNATURE) do
            local toy = 110000 + math.floor(one.hero / 10000) * 100 + one.hero % 100
            local item = 3110000 + (toy - 110000) * 10
            one.toy, one.item = toy, item
            local hero = cfg("BaseHero", one.hero)
            clone("BaseToy", one.effect, toy, { exclusiveHeroId = one.hero, toyItem = item })
            clone("BaseItem", cfg("BaseToy", one.effect).toyItem, item, { name = one.name, effectValue1 = toy, effectValue2 = toy,
                bIcon = "tex://UIDynamic/Toy/Toy_" .. one.icon, desc = "An exclusive toy for " .. hero.name .. "." })
            local star = 0
            while cfg("BaseToyStar", one.effect * 100 + star) do
                clone("BaseToyStar", one.effect * 100 + star, toy * 100 + star,
                    { toyId = toy, extraAttr = cfg("BaseToyStar", one.bonus * 100 + star).extraAttr })
                star = star + 1
            end
        end
    end

    -- A build from before these toys would stumble over one on a hero. In the file they stand apart from the others, where
    -- it does not look and leaves them alone.
    local Save = require("Offline/Save")
    local ours = {}
    for _, one in ipairs(SIGNATURE) do ours[110000 + math.floor(one.hero / 10000) * 100 + one.hero % 100] = true end
    local function apart(save)
        local list
        for id, g in pairs(save.gear and save.gear.toy or {}) do
            if ours[g.toyId] then
                list = list or {}
                list[id] = g
            end
        end
        for id in pairs(list or {}) do save.gear.toy[id] = nil end
        save.signature = list
    end
    local function together(save)
        local toys, dressed = save.gear and save.gear.toy, {}
        if not toys or not save.signature then return end
        for _, g in pairs(toys) do dressed[g.heroId] = true end
        for id, g in pairs(save.signature) do
            if g.heroId ~= 0 and dressed[g.heroId] then g.heroId = 0 end        -- put on another one in the meantime
            toys[id] = g
        end
        save.signature = nil
    end
    local load, write = Save.Load, Save.Write
    function Save.Load()
        local save = load()
        if save then together(save) end
        return save
    end
    function Save.Write(save)
        if type(save) ~= "table" then return write(save) end
        apart(save)
        local good, wrote = pcall(write, save)
        together(save)
        return good and wrote
    end

    ---------------------------------------------------------------- on the game's own screens
    api.patchWindows({ mastery = function()
        local Pick = require(uiTable.WndPotentialSkillSelectNew.script)
        local shown, click, refresh = Pick.OnShown, Pick.OnItemClick, Pick.OnItemRefresh
        function Pick:OnShown()
            if not self.data.choice then return shown(self) end
            self.curSelectSkill = self.data.current
            self.SkillItemList.numItems = #self.data.choice
            self.SkillItemList:ScrollToView(0)
            self.tip.text = self.data.tip or ""
        end
        function Pick:OnItemClick(event)
            if not self.data.choice then return click(self, event) end
            local place = event.data.data
            if place == self.curSelectSkill or not self.data.pick(place) then return end
            self.curSelectSkill = place
            self.SkillItemList.numItems = #self.data.choice
        end
        function Pick:OnItemRefresh(index, item)
            if not self.data.choice then return refresh(self, index, item) end
            local option, used = self.data.choice[index + 1], self.curSelectSkill == index + 1
            item.data = index + 1
            item:GetChild("name").text = option.name
            item:GetChild("des_list"):GetChildAt(0).title = option.text
            item:GetChild("starList").numItems = 0
            item:GetChild("curTip").text = "Dipakai"
            item:GetChild("curTip").visible = used
            item:GetChild("skillItem"):GetChild("MaskSkill").icon = option.icon
            item:GetController("Ctrl_Select"):SetSelectedIndex(used and 1 or 0)
        end

        -- the sign of the role on a hero's page: it told the role in a bubble, now it opens the list with that text below
        local Hero = require(uiTable.WndHeroMain.script)
        local bind = Hero.BindEvent
        function Hero:BindEvent()
            bind(self)
            self.btnProfession.onClick:Set(function()
                if self.showType == COM_HERO_TYPE.Hero and api.chooseSpec(self.heroEntity:Id(), self.ProfessionDes) then return end
                UIWindManage.PopupShowWind("WndProfessionTips", nil, nil, nil, function(view)
                    view:InitInfo(self.btnProfession, self.ProfessionDes, 0, -25)
                end)
            end, self)
        end
    end })
end
