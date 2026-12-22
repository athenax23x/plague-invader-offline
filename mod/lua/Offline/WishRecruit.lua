-- Permanent Wish Recruit (system 178): pick two wish heroes and draw 1x or 5x with pity.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local Unreleased = require("Offline/Unreleased")
    local MAX_PITY = 40
    local FILLERS = {
        { a = 16, b = 200 },
        { a = 17, b = 200 },
        { a = 22, b = 100 },
        { a = 23, b = 10 },
        { a = 32, b = 50 },
    }

    local function state()
        local S = api.save()
        if not S.wishRecruit then
            S.wishRecruit = { wish1 = 0, lock1 = 0, wish2 = 0, lock2 = 0, pity = 0 }
        end
        return S.wishRecruit
    end

    local poolCache, inPool
    local function heroPool()
        if not poolCache then
            poolCache, inPool = {}, {}
            local seen = {}
            local t = ConfigMgr.Get(ConfigData.BaseHero)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and r.star == 5 and r.quality == 8 and r.camp >= 1 and r.camp <= 5 and Unreleased.item(r.itemId) == r.itemId
                    and r.itemId ~= 0 and not seen[r.itemId] and cfg("BaseItem", r.itemId) then
                    seen[r.itemId] = true
                    poolCache[#poolCache + 1] = r.id
                    inPool[r.id] = true
                end
            end
            table.sort(poolCache)
        end
        return poolCache, inPool
    end

    local function infoPayload()
        local w, pool = state(), heroPool()
        return {
            heroPool = api.copy(pool),
            roleWish = {
                wishHero = w.wish1,
                wishLock = w.lock1,
                wishHero2 = w.wish2,
                wishLock2 = w.lock2,
            },
            newestHero = pool[#pool] or 0,
            reset = 0,
            openUtc = os.time() - 86400,
            mustGetCount = math.max(MAX_PITY - w.pity, 0),
        }
    end

    local function parseIds(raw)
        local out = {}
        if type(raw) == "table" then
            for i = 1, #raw do
                local n = tonumber(raw[i])
                if n and n > 0 then out[#out + 1] = n end
            end
        elseif raw ~= nil then
            for s in tostring(raw):gmatch("%d+") do
                local n = tonumber(s)
                if n and n > 0 then out[#out + 1] = n end
            end
        end
        return out
    end

    local function filler()
        for _ = 1, #FILLERS do
            local pick = FILLERS[math.random(#FILLERS)]
            if cfg("BaseItem", pick.a) then return { a = pick.a, b = pick.b } end
        end
        return { a = 16, b = 100 }
    end

    function H.ProtoID_WishSummonInfo()
        ok("ProtoID_WishSummonInfo", infoPayload())
    end

    function H.ProtoID_WishSummonChoose(p)
        local w = state()
        local _, allowed = heroPool()
        local ids = parseIds(p.heroList)
        local h1, h2 = ids[1], ids[2]
        if not h1 or not h2 or h1 == h2 or not allowed[h1] or not allowed[h2] then
            send("ProtoID_WishSummonInfo", 0, { msg = "pilih 2 hero berbeda dari daftar" })
            return
        end
        if w.lock1 == 0 then w.wish1 = h1 end
        if w.lock2 == 0 then w.wish2 = h2 end
        api.markDirty()
        -- Client handler has no onNetWishSummonChoose function; refresh via WishSummonInfo.
        ok("ProtoID_WishSummonInfo", infoPayload())
    end

    function H.ProtoID_WishSummonLottery(p)
        local w = state()
        local row = cfg("BaseRecruit", tonumber(p.baseId))
        if not row or row.case ~= 9 then
            return send("ProtoID_WishSummonLottery", 0, { msg = "tidak bisa" })
        end
        if w.wish1 <= 0 or w.wish2 <= 0 then
            return send("ProtoID_WishSummonLottery", 0, { msg = "pilih hero terlebih dahulu" })
        end
        if not api.pay(row.coinType, row.coinNum) then
            return send("ProtoID_WishSummonLottery", 0, { msg = "tiket kurang" })
        end
        local count = (row.funcType == 902) and 5 or 1
        local rewards, giftList = {}, {}
        for i = 1, count do
            w.pity = w.pity + 1
            if w.pity >= MAX_PITY or math.random(100) <= 4 then
                local chosen = math.random(2) == 1 and w.wish1 or w.wish2
                local hcfg = cfg("BaseHero", chosen)
                if hcfg and hcfg.itemId > 0 and cfg("BaseItem", hcfg.itemId) then
                    rewards[#rewards + 1] = { a = hcfg.itemId, b = 1 }
                    giftList[#giftList + 1] = i
                    w.pity = 0
                else
                    rewards[#rewards + 1] = filler()
                end
            else
                rewards[#rewards + 1] = filler()
            end
        end
        api.grant(rewards)
        api.event("draw", count)
        api.markDirty()
        ok("ProtoID_WishSummonLottery", {
            countType = count == 5 and 3 or 1,
            rewardList = rewards,
            giftList = giftList,
        })
        ok("ProtoID_WishSummonInfo", infoPayload())
    end
end
