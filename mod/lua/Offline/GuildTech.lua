-- Guild Tech without a guild: a level for each hero class, three skills each, and the general level all classes share.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local SYSTEM, WINDOW, SHOP_TAB, SHOP_SOURCE = 7200, "WndGuildTechMain", 410, 9001
    local CLASSES = { PROFESSION.Armed, PROFESSION.Shoot, PROFESSION.Raid, PROFESSION.Support, PROFESSION.Fire }
    local SKILLS, TOP_SKILL = 3, 8

    local function fail(name, msg) send(name, 0, { msg = msg or "tidak bisa" }) end

    local function state()
        local S = api.save()
        if not S.guildTech then S.guildTech = { lv = {}, skill = {} } end
        return S.guildTech
    end
    local function level(class)
        if class ~= PROFESSION.All then return state().lv[class] or 0 end
        local least
        for _, c in ipairs(CLASSES) do least = math.min(least or math.huge, level(c)) end
        return least
    end
    local function skillLevel(class, sort) return (state().skill[class] or {})[sort] or 0 end

    local function techRow(class, lv) return cfg("BaseGuildSkillUp", (class == PROFESSION.All and 10 or class) * 10000 + lv * 10) end
    local function skillRow(class, sort, lv) return cfg("BaseGuildSkills", class * 10000 + sort * 100 + lv) end
    local function classOf(p)
        local class = tonumber(p.profession)
        for _, c in ipairs(CLASSES) do if c == class then return class end end
    end

    local function levels()
        local list = {}
        for i, class in ipairs({ PROFESSION.All, unpack(CLASSES) }) do
            list[i] = { id = i, roleId = 1, profession = class, lv = level(class) }
        end
        return { guildSkillUpList = list }
    end
    local function skills()
        local list = {}
        for _, class in ipairs(CLASSES) do
            for sort = 1, SKILLS do
                local lv = skillLevel(class, sort)
                list[#list + 1] = { profession = class, skillSort = sort, lv = lv, skillId = skillRow(class, sort, lv).skillId }
            end
        end
        return { guildSkillUpList = list, guildSkillsList = list }
    end

    function H.ProtoID_GuildTechInfo() ok("ProtoID_GuildTechInfo", levels()) end
    function H.ProtoID_GuildSkillInfo() ok("ProtoID_GuildSkillInfo", skills()) end

    function H.ProtoID_GuildTechUp(p)
        local name, class = "ProtoID_GuildTechUp", classOf(p)
        if not class then return fail(name) end
        local row = techRow(class, level(class))
        if not techRow(class, row.lv + 1) then return fail(name, "sudah maksimal") end
        if level(PROFESSION.All) < tonumber(row.lvLimit:match("#(%d+)")) then return fail(name, "naikkan kelas lain dulu") end
        if not api.pay(row.materialId, row.materialCount) then return fail(name, "bahan kurang") end
        state().lv[class] = row.lv + 1
        api.markDirty()
        api.refreshHeroes()
        ok(name, levels())
    end

    function H.ProtoID_GuildSkillUp(p)
        local name, class, sort = "ProtoID_GuildSkillUp", classOf(p), api.whole(p.skillSort)
        if not class or not sort or sort > SKILLS then return fail(name) end
        local lv = skillLevel(class, sort)
        local row = skillRow(class, sort, lv)
        if not skillRow(class, sort, lv + 1) then return fail(name, "sudah maksimal") end
        if level(class) < row.unlockLevel then return fail(name, "level kelas kurang") end
        if not api.pay(row.materialId, row.materialCount) then return fail(name, "bahan kurang") end
        state().skill[class] = state().skill[class] or {}
        state().skill[class][sort] = lv + 1
        api.markDirty()
        api.refreshHeroes()
        ok(name, skills())
    end

    -- all classes together: one class alone may only be a few levels ahead of the others
    function api.steppers.guildTech()
        local mark = api.nextMark(level(PROFESSION.All), 50, GuildTechModel.GetMaxLvByProfe(PROFESSION.Armed))
        return mark and { to = "Lv." .. mark, go = function()
            for _, class in ipairs(CLASSES) do state().lv[class] = math.max(level(class), mark) end
            api.markDirty()
            api.refreshHeroes()
            ok("ProtoID_GuildTechUp", levels())
        end }
    end

    ---------------------------------------------------------------- what it gives the heroes, the opponents' too
    local function skillsOf(class)
        local out = {}
        for sort = 1, SKILLS do
            local lv = skillLevel(class, sort)
            if lv > 0 then out[#out + 1] = skillRow(class, sort, lv).skillId end
        end
        return out
    end
    api.skillSources[#api.skillSources + 1] = function(h) return skillsOf(cfg("BaseHero", h.baseId).profession) end
    api.statSources[#api.statSources + 1] = function(h, total)
        local class = cfg("BaseHero", h.baseId).profession
        for _, c in ipairs({ class, PROFESSION.All }) do
            local row = techRow(c, level(c))
            if row then api.addAttr(total, row.attrId, 1, RoleBuffModel.BuffType.GuildTechAttrUpPercent) end
        end
        for _, id in ipairs(skillsOf(class)) do
            local skill = cfg("BaseSkills", id)
            total.powerInit = (total.powerInit or 0) + skill.power
            total.powerPercentEnd = (total.powerPercentEnd or 0) + skill.powerPercent / 10000
        end
    end

    -- Some of the skills work for a whole team (types 101 and 102). The engine runs those through an observer that only
    -- the player's side is given skills for; the opponents' observer gets the ones their heroes bring.
    local ofTeam                                        -- skill id -> true
    function api.isTechTeamSkill(id)
        if not ofTeam then
            ofTeam = {}
            for _, class in ipairs(CLASSES) do
                for sort = 1, SKILLS do
                    for lv = 1, TOP_SKILL do
                        local skill = cfg("BaseSkills", skillRow(class, sort, lv).skillId)
                        if skill.skillType == 101 or skill.skillType == 102 then ofTeam[skill.id] = true end
                    end
                end
            end
        end
        return ofTeam[id] == true
    end
    local ObserverMgr = require("Battle.Logic.ObserverMgr")
    local DEFENDER = require("Battle.DefineEnum").ECamp.EDefender
    local create = ObserverMgr.CreateObserver
    function ObserverMgr:CreateObserver(camp, ...)
        create(self, camp, ...)
        if camp ~= DEFENDER then return end
        local team, list, have = DataMgr.Get(BattleData):GetDefenderTeamEnetity(self._battlefiledID), {}, {}
        for _, unit in pairs(team.Formation and team:Formation(1) or {}) do
            for _, id in ipairs(unit:SkillIds()) do
                if api.isTechTeamSkill(id) and not have[id] then
                    have[id] = true
                    list[#list + 1] = id
                end
            end
        end
        if #list > 0 then self._observers[camp]:OnRefresh(list) end
    end

    ---------------------------------------------------------------- the way there: the city's Guild building
    api.building(BUILD_TYPE.Guild, { system = SYSTEM, window = WINDOW, name = "Guild Tech" })
    HandlerJumpTo.SecondPanel[WINDOW].OpenFunction = function() UIWindManage.ShowWind(WINDOW) end
    function GuildModel:GetGuildEnter()
        local function due(kind)
            return FguiTimeModel.CheckTimeOver(kind, FguiTimeModel.TimeType.Daily) and FguiTimeModel.CheckTimeOver(kind, FguiTimeModel.TimeType.Login)
        end
        return GuildTechModel.CheckGuildSkillEnterRed() and due(FguiTimeModel.Type.GuildTechSkillUp)
            or GuildTechModel.CheckGuildTechEnterRed() and due(FguiTimeModel.Type.GuildTechSkillMain)
    end

    -- after every login, because a change of language loads the tables again; a row refuses to be written the usual way
    api.onEnterGame[#api.onEnterGame + 1] = function()
        -- "Enhanced Firepower" adds to stats like the same skill of the other classes, which are of type 100
        for lv = 1, TOP_SKILL do rawset(cfg("BaseSkills", skillRow(PROFESSION.Fire, 1, lv).skillId), "skillType", 100) end
        -- its materials came from guild fights; now they are in the city shop, and "how to get" leads there
        api.addRow("BaseItemSource", SHOP_SOURCE, { systemId = 1700, name = "Shop", jump = "All#WndShopMain#" .. SHOP_TAB })
        for _, goods in ipairs(api.eventShops[SHOP_TAB] or {}) do
            rawset(cfg("BaseItem", goods.itemID), "source", tostring(SHOP_SOURCE))
            ItemResourceModel.resourceMap[goods.itemID] = nil
        end
    end
end
