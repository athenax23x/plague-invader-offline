-- Arcade MiniGame hub & Lucky Turn (system 153): open Giant/GodGun/DigitalStorm and spin Lucky Turn.
return function(api)
    local H, ok, send = api.H, api.ok, api.send
    local OPEN_GAMES = { 10117, 20117, 60111 }

    local function state()
        local S = api.save()
        if not S.miniGame then
            S.miniGame = { day = "", dayLotteryCnt = 0, buySweepCnt = 0 }
        end
        local today = os.date("%Y%m%d")
        if api.newDay(S.miniGame.day, today) then
            S.miniGame.day = today
            S.miniGame.dayLotteryCnt = 0
            S.miniGame.buySweepCnt = 0
            api.markDirty()
        end
        return S.miniGame
    end

    local function roleRecord(m)
        return {
            buySweepCnt = m.buySweepCnt or 0,
            nextRefreshTime = 0,
            dayLotteryCnt = m.dayLotteryCnt or 0,
            playNumStr = "",
        }
    end

    local function lotteryPool()
        local pool, total = {}, 0
        local t = ConfigMgr.Get(ConfigData.BaseMiniGameLottery)
        local floor = (api.towerFloor and api.towerFloor(1)) or 1
        for i = 1, t:GetCount() do
            local r = t:GetByIndex(i)
            if r and (tonumber(r.pro) or 0) > 0 and (tonumber(r.gift) or 0) > 0 then
                local lo, hi = tostring(r.campTower or ""):match("(%d+)#(%d+)")
                if not lo or (floor >= tonumber(lo) and floor <= tonumber(hi)) then
                    local w = tonumber(r.pro)
                    pool[#pool + 1] = { id = r.id, gift = r.gift, weight = w }
                    total = total + w
                end
            end
        end
        if #pool == 0 then
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and (tonumber(r.pro) or 0) > 0 and (tonumber(r.gift) or 0) > 0 then
                    local w = tonumber(r.pro)
                    pool[#pool + 1] = { id = r.id, gift = r.gift, weight = w }
                    total = total + w
                end
            end
        end
        return pool, total
    end

    local function pickLottery(pool, total)
        if #pool == 0 or total <= 0 then return nil end
        local roll = math.random(total)
        for _, entry in ipairs(pool) do
            roll = roll - entry.weight
            if roll <= 0 then return entry end
        end
        return pool[#pool]
    end

    local function mergeRewards(dst, src)
        for _, r in ipairs(src or {}) do
            dst[#dst + 1] = r
        end
    end

    -- what a score is worth: the table the page shows before a sweep; past its end the last row counts
    function api.miniGameReward(gameType, difficulty, score)
        local t, best, last = ConfigMgr.Get(ConfigData.BaseMiniGameReward), nil, nil
        for i = 1, t:GetCount() do
            local r = t:GetByIndex(i)
            if r and r.type == gameType and r.difficulty == difficulty then
                local lo, hi = tostring(r.intgInterval):match("(%d+)#(%d+)")
                if lo and score >= tonumber(lo) and score <= tonumber(hi) then best = best or r.intgReward end
                last = r.intgReward
            end
        end
        local gift = best or last or 0
        return gift > 0 and api.giftRewards(gift) or {}
    end

    function H.ProtoID_NotifyMiniGameOpen()
        if H.ProtoID_RoleKyojinInfo then H.ProtoID_RoleKyojinInfo() end
        if H.ProtoID_RoleSuperShot then H.ProtoID_RoleSuperShot() end
        if H.ProtoID_PlayerDigitalStormLevelData then H.ProtoID_PlayerDigitalStormLevelData() end
        if H.ProtoID_MiniGameChallengeInfo then H.ProtoID_MiniGameChallengeInfo() end
        local endTime = os.time() + 7 * 86400
        local list = {}
        for _, id in ipairs(OPEN_GAMES) do
            list[#list + 1] = id .. "," .. endTime .. ",1"
        end
        ok("ProtoID_NotifyMiniGameOpen", { expireList = list })
    end

    function H.ProtoID_MiniGameChallengeInfo()
        ok("ProtoID_MiniGameChallengeInfo", { roleMinigame = roleRecord(state()) })
    end

    function H.ProtoID_MiniGameLuckTurn(p)
        local m = state()
        local count = math.max(tonumber(p.count) or 1, 1)
        local shopList = ShopModel.GetItemListByType(SHOP_TYPE.LuckTurn) or {}
        local pool, total = lotteryPool()
        if #pool == 0 then
            return send("ProtoID_MiniGameLuckTurn", 0, { msg = "tidak ada hadiah" })
        end
        local rewards, lastId = {}, 0
        local done = 0
        for _ = 1, count do
            local cost = shopList[m.dayLotteryCnt + 1]
            if not cost then break end
            if not api.pay(cost.cointype, cost.coinNum) then break end
            local picked = pickLottery(pool, total)
            if not picked then break end
            lastId = picked.id
            mergeRewards(rewards, api.giftRewards(picked.gift))
            m.dayLotteryCnt = m.dayLotteryCnt + 1
            done = done + 1
        end
        if done == 0 then
            return send("ProtoID_MiniGameLuckTurn", 0, { msg = "sudah maksimal atau koin kurang" })
        end
        if #rewards > 0 then api.grant(rewards) end
        api.markDirty()
        ok("ProtoID_MiniGameLuckTurn", {
            roleMinigame = roleRecord(m),
            lotteryId = lastId,
            rewardList = rewards,
        })
    end

    function H.ProtoID_GetLuckyLotteryInfo()
        send("ProtoID_GetLuckyLotteryInfo", 0, { msg = "tidak ada event upgrade" })
    end
end
