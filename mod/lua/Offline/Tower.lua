-- Skyscraper (camp 99), faction towers (1-5), Sky tower (98) and Hive (97).
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local CAMPS = { 1, 2, 3, 4, 5, 97, 98, 99 }
    local byCamp

    local function floorRow(camp, floor)
        if not byCamp then
            byCamp = {}
            local t = ConfigMgr.Get(ConfigData.BaseCampTower)
            for i = 1, t:GetCount() do
                local row = t:GetByIndex(i)
                if row then
                    byCamp[row.camp] = byCamp[row.camp] or {}
                    byCamp[row.camp][row.floor] = row
                end
            end
        end
        return byCamp[camp] and byCamp[camp][floor]
    end

    local SKY, MAIN = 98, 99
    local SKY_START = 1100                          -- the Sky tower goes on above the last floor of the main one
    local BEFORE_SKY = { [99] = 1100, [1] = 800, [2] = 800, [3] = 800 }

    -- floors cleared so far
    local function cleared(w, camp)
        return w["camp" .. camp] or camp == SKY and SKY_START or 0
    end

    local function tower()
        local S = api.save()
        S.tower = S.tower or { day = "", dayPass = {}, exDrawn = {} }
        local w, today = S.tower, os.date("%Y%m%d")
        if api.newDay(w.day, today) then
            w.yesterday99 = w.openSky and cleared(w, SKY) or w.camp99 or 0
            -- nothing cleared yet: nothing to collect
            w.yesterdayClaimed = w.yesterday99 == 0
            w.day, w.dayPass, w.draws = today, {}, 0
            api.markDirty()
        end
        return w
    end

    -- height for the ranking: Sky floors count on top of the main tower
    function api.towerFloor(camp)
        local w = tower()
        if camp == MAIN and w.openSky then return cleared(w, SKY) end
        return cleared(w, camp)
    end

    ---------------------------------------------------------------- buffs of the Sky tower
    local function drawBuff(w)
        local t, floor, list, sum = ConfigMgr.Get(ConfigData.BaseCampBuff), cleared(w, SKY) + 1, {}, 0
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            local low, high = tostring(row.adventLv):match("(%d+)#(%d+)")
            if row.id ~= w.buff and row.id ~= w.newBuff and (not low or floor >= tonumber(low) and floor <= math.max(tonumber(high), 1700)) then
                list[#list + 1], sum = row, sum + row.pro
            end
        end
        local at = math.random() * sum
        for _, row in ipairs(list) do
            at = at - row.pro
            if at <= 0 then return row.id end
        end
        return list[1] and list[1].id or 0
    end

    function H.ProtoID_RefreshCampTowerBuff()
        local w, rule = tower(), cfg("BaseGameConfig", GameConfigModel.SeniorTower)
        local free = (w.draws or 0) == 0 and rule.param2 == 1
        if not w.openSky or (w.draws or 0) >= rule.param4
            or not (free or api.pay(tostring(MONEY_TYPE.Diamond), tostring(rule.param3))) then
            send("ProtoID_RefreshCampTowerBuff", 0, { msg = "jatah hari ini habis" })
            return
        end
        w.newBuff, w.draws = drawBuff(w), (w.draws or 0) + 1
        api.markDirty()
        ok("ProtoID_RefreshCampTowerBuff", { refreshBuffId = w.newBuff, refreshBuffTimes = w.draws })
    end

    function H.ProtoID_ReplaceCampTowerBuff()
        local w = tower()
        if (w.newBuff or 0) == 0 then
            send("ProtoID_ReplaceCampTowerBuff", 0, { msg = "belum ada buff baru" })
            return
        end
        w.buff, w.newBuff = w.newBuff, 0
        api.markDirty()
        ok("ProtoID_ReplaceCampTowerBuff", { buffId = w.buff, refreshBuffId = 0 })
    end

    ---------------------------------------------------------------- instant wins when far stronger (system 136)
    -- how many are left today; count uses that many up
    function api.instantWins(systemId, count)
        local S, today = api.save(), os.date("%Y%m%d")
        if not S.instant or api.newDay(S.instant.day, today) then S.instant = { day = today, used = {} } end
        local used, key = S.instant.used, "s" .. systemId
        if (count or 0) > 0 then
            used[key] = (used[key] or 0) + count
            api.markDirty()
            ok("ProtoID_PushRoleCombatTranscend", { list = { { id = systemId, skipNum = used[key] } } })
        end
        local rule = cfg("BaseCombatTranscend", systemId)
        return (rule and rule.everydayNumber or 0) - (used[key] or 0)
    end

    function H.ProtoID_RoleCombatTranscendInfo()
        local list = {}
        for _, id in ipairs({ 21, 90 }) do
            local rule = cfg("BaseCombatTranscend", id)
            list[#list + 1] = { id = id, skipNum = rule.everydayNumber - api.instantWins(id) }
        end
        ok("ProtoID_RoleCombatTranscendInfo", { list = list })
    end

    local function record()
        local w = tower()
        local r = { roleId = api.ROLE_ID, curCamp = 1, dayPassFloor = w.dayPass[1] or 0,
            camp99DayPassFloor = w.dayPass[99] or 0, camp99YesterdayFloor = w.yesterday99 or 0,
            camp99YesterdayReward = w.yesterdayClaimed and 1 or 0, buffId = w.buff or 0, isOpen98Tower = w.openSky and 1 or 0,
            refreshBuffId = w.newBuff or 0, refreshBuffTimes = w.draws or 0 }
        for _, camp in ipairs(CAMPS) do
            r["camp" .. camp .. "Floor"] = cleared(w, camp)
            r["camp" .. camp .. "DayPassFloor"] = w.dayPass[camp] or 0
            -- the game allows so many floors per day the tower has been open: no limit offline
            r["camp" .. camp .. "OpenDay"] = 999
            r["camp" .. camp .. "ExRewardStr"] = table.concat(w.exDrawn[camp] or {}, ",")
        end
        return r
    end

    function H.ProtoID_RoleCampTowerInfo()
        ok("ProtoID_RoleCampTowerInfo", { roleCampTowerInfo = record() })
    end

    function H.ProtoID_OpenCamp98Tower()
        local w = tower()
        for camp, last in pairs(BEFORE_SKY) do
            if cleared(w, camp) < last then
                send("ProtoID_OpenCamp98Tower", 0, { msg = "selesaikan semua menara dulu" })
                return
            end
        end
        if not w.openSky then
            w.openSky, w.camp98 = true, SKY_START
            w.buff = drawBuff(w)
            api.markDirty()
        end
        ok("ProtoID_OpenCamp98Tower", { roleCampTowerInfo = record() })
    end

    local pending = {}       -- by kind of fight: one tower may run in the background while another is fought

    -- returns the rewards of the floor when it is newly cleared
    local function pass(camp, floor)
        local w, row = tower(), floorRow(camp, floor)
        if not row or floor ~= cleared(w, camp) + 1 then return {} end
        w["camp" .. camp] = floor
        w.dayPass[camp] = (w.dayPass[camp] or 0) + 1
        api.passExp("camp" .. camp, 1)
        local rewards = api.giftRewards(row.reward)
        api.grant(rewards)
        api.markDirty()
        return rewards
    end

    local function result(camp, floor, isWin, isQuick)
        local rewards, w = {}, tower()
        if isWin then
            -- an instant win may clear many floors at once: pay each of them
            for f = isQuick and cleared(w, camp) + 1 or floor, floor do
                for _, r in ipairs(pass(camp, f)) do rewards[#rewards + 1] = r end
            end
        end
        ok("ProtoID_CampTowerResult", { isWin = isWin, camp = camp, floor = floor, rewardList = rewards,
            exRewardList = {}, isQuick = isQuick, roleCampTowerInfo = record() })
    end

    local KIND = { [99] = "EMainTower", [98] = "Camp98Tower", [97] = "Camp97Tower" }
    -- each faction tower keeps its own saved team
    local TEAM = { [1] = 105, [2] = 106, [3] = 107, [4] = 108 }

    function H.ProtoID_CampTowerChallenge(p)
        local camp, floor = tonumber(p.camp), tonumber(p.floor)
        local row = camp and floor and floorRow(camp, floor)
        if not row then
            send("ProtoID_CampTowerChallenge", 0, { msg = "lantai tidak ada" })
            return
        end
        local kind = BattleType[KIND[camp] or "ECampTower"]
        pending[kind] = { camp = camp, floor = floor }
        ok("ProtoID_CampTowerChallenge", {})
        local buff = camp == SKY and cfg("BaseCampBuff", tower().buff or 0)
        api.startBattle(kind, row.monsterFormation, TEAM[camp],
            buff and { buffs = { { id = buff.buffId } } } or nil)
    end

    for _, name in ipairs({ "ECampTower", "EMainTower", "Camp98Tower", "Camp97Tower" }) do
        local kind = BattleType[name]
        api.battles[kind] = function(_, isWin)
            local fight = pending[kind]
            if not fight then
                send("ProtoID_CampTowerResult", 0, { msg = "" })
                return
            end
            pending[kind] = nil
            result(fight.camp, fight.floor, isWin, false)
        end
    end

    function H.ProtoID_QuickChallengeCampTower(p)
        local camp, floor = tonumber(p.camp), tonumber(p.floor)
        local w, row = tower(), camp and floor and floorRow(camp, floor)
        local count = row and floor - cleared(w, camp) or 0
        if count < 1 or count > api.instantWins(21) then
            send("ProtoID_QuickChallengeCampTower", 0, { msg = "lantai belum terbuka" })
            return
        end
        api.instantWins(21, count)
        result(camp, floor, true, true)
        ok("ProtoID_QuickChallengeCampTower", { roleCampTowerInfo = record() })
    end

    function H.ProtoID_GetExReward(p)
        local camp, floor = tonumber(p.camp), tonumber(p.floor)
        local w, row = tower(), floorRow(camp, floor)
        local drawn = w.exDrawn[camp] or {}
        for _, f in ipairs(drawn) do if f == floor then row = nil end end
        if not row or floor > cleared(w, camp) then
            send("ProtoID_GetExReward", 0, { msg = "belum bisa diambil" })
            return
        end
        drawn[#drawn + 1], w.exDrawn[camp] = floor, drawn
        local rewards = api.giftRewards(row.exReward)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetExReward", { rewardList = rewards, roleCampTowerInfo = record() })
    end

    function H.ProtoID_GetDailyReward()
        local w = tower()
        local row = floorRow(99, w.yesterday99 or 0) or floorRow(SKY, w.yesterday99 or 0)
        if w.yesterdayClaimed or not row then
            send("ProtoID_GetDailyReward", 0, { msg = "belum bisa diambil" })
            return
        end
        w.yesterdayClaimed = true
        local rewards = api.giftRewards(row.dailyReward)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetDailyReward", { rewardList = rewards, roleCampTowerInfo = record() })
    end

    api.onEnterGame[#api.onEnterGame + 1] = function() H.ProtoID_RoleCampTowerInfo() end
end
