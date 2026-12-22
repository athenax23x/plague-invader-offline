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

    local function tower()
        local S = api.save()
        S.tower = S.tower or { day = "", dayPass = {}, exDrawn = {} }
        local w, today = S.tower, os.date("%Y%m%d")
        if w.day ~= today then
            w.yesterday99, w.yesterdayClaimed = w.camp99 or 0, false
            w.day, w.dayPass = today, {}
            api.markDirty()
        end
        return w
    end

    local function record()
        local w = tower()
        local r = { roleId = api.ROLE_ID, curCamp = 1, camp99OpenDay = 30, dayPassFloor = w.dayPass[1] or 0,
            camp99DayPassFloor = w.dayPass[99] or 0, camp99YesterdayFloor = w.yesterday99 or 0,
            camp99YesterdayReward = w.yesterdayClaimed and 1 or 0, buffId = 0, isOpen98Tower = 1,
            refreshBuffId = 0, refreshBuffTimes = 0 }
        for _, camp in ipairs(CAMPS) do
            r["camp" .. camp .. "Floor"] = w["camp" .. camp] or 0
            r["camp" .. camp .. "ExRewardStr"] = table.concat(w.exDrawn[camp] or {}, ",")
        end
        return r
    end

    function H.ProtoID_RoleCampTowerInfo()
        ok("ProtoID_RoleCampTowerInfo", { roleCampTowerInfo = record() })
    end

    function H.ProtoID_OpenCamp98Tower()
        ok("ProtoID_OpenCamp98Tower", { roleCampTowerInfo = record() })
    end

    local pending

    -- returns the rewards of the floor when it is newly cleared
    local function pass(camp, floor)
        local w, row = tower(), floorRow(camp, floor)
        if not row or floor ~= (w["camp" .. camp] or 0) + 1 then return {} end
        w["camp" .. camp] = floor
        w.dayPass[camp] = (w.dayPass[camp] or 0) + 1
        local rewards = api.giftRewards(row.reward)
        api.grant(rewards)
        api.markDirty()
        return rewards
    end

    local function result(camp, floor, isWin, isQuick)
        local rewards = isWin and pass(camp, floor) or {}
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
        pending = { camp = camp, floor = floor }
        ok("ProtoID_CampTowerChallenge", {})
        api.startBattle(BattleType[KIND[camp] or "ECampTower"], row.monsterFormation, TEAM[camp])
    end

    local function finished(_, isWin)
        if not pending then
            send("ProtoID_CampTowerResult", 0, { msg = "" })
            return
        end
        result(pending.camp, pending.floor, isWin, false)
        pending = nil
    end
    api.battles[BattleType.ECampTower] = finished
    api.battles[BattleType.EMainTower] = finished
    api.battles[BattleType.Camp98Tower] = finished
    api.battles[BattleType.Camp97Tower] = finished

    function H.ProtoID_QuickChallengeCampTower(p)
        local camp, floor = tonumber(p.camp), tonumber(p.floor)
        local w, row = tower(), camp and floor and floorRow(camp, floor)
        if not row or floor ~= (w["camp" .. camp] or 0) + 1 then
            send("ProtoID_QuickChallengeCampTower", 0, { msg = "lantai belum terbuka" })
            return
        end
        result(camp, floor, true, true)
        ok("ProtoID_QuickChallengeCampTower", { roleCampTowerInfo = record() })
    end

    function H.ProtoID_GetExReward(p)
        local camp, floor = tonumber(p.camp), tonumber(p.floor)
        local w, row = tower(), floorRow(camp, floor)
        local drawn = w.exDrawn[camp] or {}
        for _, f in ipairs(drawn) do if f == floor then row = nil end end
        if not row or floor > (w["camp" .. camp] or 0) then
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
        local row = floorRow(99, w.yesterday99 or 0)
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
