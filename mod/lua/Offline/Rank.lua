-- Rankings: 100 computer players from the arena's robot table, with the player in between.
return function(api)
    local unreleased = require("Offline/Unreleased").heroes
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local LAST = 100
    local HERO_CAMP = { [RANK_TYPE.Camp1Rank] = 1, [RANK_TYPE.Camp2Rank] = 2, [RANK_TYPE.Camp3Rank] = 3,
        [RANK_TYPE.Camp4Rank] = 4, [RANK_TYPE.Camp5Rank] = 5, [RANK_TYPE.Camp6Rank] = 6 }
    -- tower of each ranking and the floor its best robot reached
    local TOWER = { [RANK_TYPE.CampTower] = { 99, 120 }, [RANK_TYPE.CampTowerOne] = { 1, 60 },
        [RANK_TYPE.CampTowerTwo] = { 2, 60 }, [RANK_TYPE.CampTowerThree] = { 3, 60 },
        [RANK_TYPE.CampTowerFour] = { 4, 60 }, [RANK_TYPE.CampHiveTower] = { 97, 10 } }

    local campHeroes
    local function heroOf(camp, i)
        if not campHeroes then
            campHeroes = {}
            local t = ConfigMgr.Get(ConfigData.BaseHero)
            for n = 1, t:GetCount() do
                local row = t:GetByIndex(n)
                if row and row.quality == 8 and row.star <= 5 and row.camp > 0 and row.itemId ~= 0 and not unreleased[row.id] then
                    campHeroes[row.camp] = campHeroes[row.camp] or {}
                    table.insert(campHeroes[row.camp], row)
                end
            end
        end
        local list = campHeroes[camp] or {}
        return list[(i * 7) % math.max(#list, 1) + 1]
    end

    local function robot(i, kind)
        local row = cfg("BaseArenaNpc", i)
        if not row then return end
        local r = { id = -i, roleId = -i, serId = 1, name = api.robotName(i), icon = row.icon, headFrame = 0,
            curHead = 0, designation = 0, lv = row.lv, vipLv = 0, power = row.arenaPower, score = 0, image = 0,
            guildId = 0, guildName = "", heroId = 0, heroLv = 0, heroStar = 0 }
        if kind == RANK_TYPE.Power then
            r.score = row.arenaPower
        elseif HERO_CAMP[kind] then
            local hero = heroOf(HERO_CAMP[kind], i)
            if not hero then return end
            r.score, r.heroId, r.heroLv, r.heroStar = math.floor(row.arenaPower / 5), hero.id, row.lv * 4, hero.star
        elseif TOWER[kind] then
            local top = TOWER[kind][2]
            r.score = math.max(top - math.floor((i - 1) * top / (LAST + 10)), 1)
        elseif kind == RANK_TYPE.LastWeekly then
            r.score = math.max(42 - i * 2, 1) * 1000000 + 12005
        else
            return
        end
        return r
    end

    local function bestHeroes()
        local best = {}
        for _, h in pairs(api.save().heroes) do
            local base = cfg("BaseHero", h.baseId)
            local r = base and base.camp > 0 and api.heroRecord(h)
            if r and r.power > (best[base.camp] and best[base.camp].power or 0) then best[base.camp] = r end
        end
        return best
    end

    local function me(kind, heroes)
        local role = api.roleRecord()
        local r = { id = role.id, roleId = role.id, serId = 1, name = role.name, icon = role.icon,
            headFrame = role.headFrame, curHead = 0, designation = role.designation, lv = role.level,
            vipLv = role.vipLv, power = role.power, score = 0, image = role.image, guildId = 0, guildName = "",
            heroId = 0, heroLv = 0, heroStar = 0, rank = 0 }
        if kind == RANK_TYPE.Power then
            r.score = role.power
        elseif HERO_CAMP[kind] then
            local h = (heroes or bestHeroes())[HERO_CAMP[kind]]
            if h then r.score, r.heroId, r.heroLv, r.heroStar = h.power, h.baseId, h.heroLv, h.star end
        elseif TOWER[kind] then
            r.score = api.towerFloor(TOWER[kind][1])
        elseif kind == RANK_TYPE.LastWeekly then
            local last, chapter = api.cityRecord().lastFinishEvent or 0, api.save().chapter
            r.score = last > 0 and last * 1000000 + chapter.curChapter * 1000 + chapter.curFloor or 0
        end
        return r
    end

    -- the whole list, best first, and the player's own row (rank 0 = not on the list)
    local function standings(kind, heroes, p)
        if api.boards and api.boards[kind] then return api.boards[kind](p) end
        local list, own = {}, me(kind, heroes)
        for i = 1, LAST do list[#list + 1] = robot(i, kind) end
        if #list > 0 and own.score > 0 then list[#list + 1] = own end
        table.sort(list, function(a, b)
            if a.score ~= b.score then return a.score > b.score end
            return a.roleId > b.roleId
        end)
        while #list > LAST do table.remove(list) end
        for i, r in ipairs(list) do r.rank = i end
        return list, own
    end

    function H.ProtoID_GetRankInfo(p)
        local kind = tonumber(p and p.rankType)
        if not kind or kind ~= kind or math.abs(kind) == math.huge then
            return send("ProtoID_GetRankInfo", 0, { msg = "ranking tidak valid" })
        end
        local from = tonumber(p.fromRank) or 0
        local list, own = standings(kind, nil, p)
        local part = {}
        for i = from + 1, math.min(from + (tonumber(p.rankNum) or LAST), #list) do part[#part + 1] = list[i] end
        ok("ProtoID_GetRankInfo", { rankType = kind, ranks = part, self = own, rankCondition = 0 })
    end

    function H.ProtoID_GetPopularityRank(p)
        ok("ProtoID_GetPopularityRank", { rankType = tonumber(p.rankType), ranks = {}, self = me(0) })
    end

    function H.ProtoID_GetRankInfoCount(p)
        local kinds, tops, heroes = {}, {}, bestHeroes()
        for _, kind in ipairs(p.rankTypeList or {}) do
            kinds[#kinds + 1] = kind
            tops[#tops + 1] = { (standings(kind, heroes))[1] }
        end
        ok("ProtoID_GetRankInfoCount", { rankTypeList = kinds, rankList = tops })
    end

    ------------------------------------------------------------ "first to reach" gifts
    local function firsts()
        local best, heroes, list = {}, bestHeroes(), {}
        local t = ConfigMgr.Get(ConfigData.BaseTop)
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            if row then
                if best[row.type] == nil then best[row.type] = (standings(row.type, heroes))[1] or false end
                local first = best[row.type]
                if not first or first.score < row.param then first = nil end
                list[#list + 1] = { row = row, first = first }
            end
        end
        return list
    end

    function H.ProtoID_GetTopRankInfo()
        local list = {}
        for _, f in ipairs(firsts()) do
            list[#list + 1] = { serverRankTop = { id = f.row.id, baseId = f.row.id, roleId = f.first and f.first.roleId or 0,
                rankValue = f.row.param }, roleInfo = f.first or {} }
        end
        ok("ProtoID_GetTopRankInfo", { serverRankTopInfoList = list })
    end

    function H.ProtoID_RankReward(p)
        local S, id = api.save(), tonumber(p.baseId)
        S.rankGifts = S.rankGifts or {}
        local row
        for _, f in ipairs(firsts()) do if f.row.id == id and f.first then row = f.row end end
        for _, had in ipairs(S.rankGifts) do if had == id then row = nil end end
        if not row then return send("ProtoID_RankReward", 0, { msg = "belum bisa diambil" }) end
        S.rankGifts[#S.rankGifts + 1] = id
        local rewards = api.giftRewards(row.giftId)
        api.grant(rewards)
        api.markDirty()
        api.pushExtend()
        ok("ProtoID_RankReward", { rewardList = rewards })
    end
end
