-- The player's own page: portraits and frames, the hero album, V gifts and recommended teams.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local HEAD, FRAME, TITLE = 1, 2, 3
    local PORTRAIT_ITEM, PORTRAIT_SKIN = 11000000, 100000   -- portrait item / skin number of a hero

    local function profile()
        local S = api.save()
        S.profile = S.profile or { skins = { s1001 = 1 }, icon = 10011, frame = 0, title = 0, album = {},
            frames = {}, vipGifts = {}, lineups = {} }
        return S.profile
    end
    local function fail(name, msg) send(name, 0, { msg = msg or "tidak bisa" }) end

    ------------------------------------------------------------ portraits, frames, titles
    local function skinRow(skinId, level) return cfg("BaseSkin", skinId * 10 + level) end

    local function skinRecord(skinId)
        return { id = skinId * 10 + profile().skins["s" .. skinId], skinId = skinId,
            skinLv = profile().skins["s" .. skinId], recycleTime = 0, roleId = api.ROLE_ID }
    end

    -- roleRecord reads these, so the choice survives a restart
    function api.look()
        local p = profile()
        return { icon = p.icon, headFrame = p.frame, designation = p.title }
    end

    function H.ProtoID_GetHeadSkinList()
        local list = {}
        for key in pairs(profile().skins) do list[#list + 1] = skinRecord(tonumber(key:sub(2))) end
        ok("ProtoID_GetHeadSkinList", { roleItems = list })
    end

    local function raise(name, row)
        if not row or row.upLvItemId == 0 or not api.pay(row.upLvItemId, row.upLvItemCnt) then
            return fail(name, "bahan tidak cukup")
        end
        local p, before = profile(), row.id - 1
        p.skins["s" .. row.skinId] = row.skinLv
        if p.icon == before then p.icon = row.id end
        if p.frame == before then p.frame = row.id end
        api.markDirty()
        api.refreshBuffs()
        ok(name, { roleSkin = skinRecord(row.skinId) })
    end

    function H.ProtoID_ActiveHeadSkin(p)
        local row = cfg("BaseSkin", tonumber(p.id))
        if row and profile().skins["s" .. row.skinId] then row = nil end
        raise("ProtoID_ActiveHeadSkin", row)
    end

    function H.ProtoID_UpgradeHeadSkin(p)
        local skinId = tonumber(p.skinId)
        local level = profile().skins["s" .. skinId]
        raise("ProtoID_UpgradeHeadSkin", level and skinRow(skinId, level + 1))
    end

    function H.ProtoID_SetHeadSkin(p)
        local me, skinId = profile(), tonumber(p.skinId)
        local level = me.skins["s" .. skinId]
        local row = level and skinRow(skinId, level)
        if not row then return fail("ProtoID_SetHeadSkin", "belum terbuka") end
        if row.skinType == HEAD then me.icon = row.id
        elseif row.skinType == FRAME then me.frame = row.id
        elseif row.skinType == TITLE then me.title = row.id end
        api.markDirty()
        ok("ProtoID_SetHeadSkin", api.look())
    end

    function H.ProtoID_ClickRedDotInfo() ok("ProtoID_ClickRedDotInfo", {}) end

    -- an unlocked portrait or frame makes every hero a little stronger
    api.buffSources[#api.buffSources + 1] = function()
        local out = {}
        for key, level in pairs(profile().skins) do
            local row = skinRow(tonumber(key:sub(2)), level)
            if row and row.buffId > 0 then out[#out + 1] = row.buffId end
        end
        return out
    end

    ------------------------------------------------------------ album of heroes ever owned
    local function pushAlbum()
        local ids = {}
        for key in pairs(profile().album) do ids[#ids + 1] = key:sub(2) end
        table.sort(ids)
        ok("ProtoID_PushHeroData", { heroRecord = { haveHeroIdStr = table.concat(ids, ",") } })
    end

    local pushing, portraits = false, {}
    -- one album entry per hero, one portrait item per copy
    local function noteHero(baseId)
        local album = profile().album
        album["h" .. baseId] = (album["h" .. baseId] or 0) + 1
        local item = PORTRAIT_ITEM + baseId * 10 + 1
        if cfg("BaseItem", item) and skinRow(PORTRAIT_SKIN + baseId, 1) then
            portraits[#portraits + 1] = { a = item, b = 1 }
        end
        api.markDirty()
    end

    local function pushNews()
        pushing = false
        pushAlbum()
        local list = portraits
        portraits = {}
        if #list > 0 then api.grant(list) end
    end

    api.onHero[#api.onHero + 1] = function(baseId)
        noteHero(baseId)
        if not pushing then
            pushing = true
            api.later(pushNews)
        end
    end

    ------------------------------------------------------------ extra player data, V gifts
    local function extend()
        return { id = api.ROLE_ID, ownerId = api.ROLE_ID, newsDrawStr = "", resonateUnfixEquip = api.save().unfixGear == true,
            drawTopGiftStr = table.concat(api.save().rankGifts or {}, ","), drawVipGiftList = api.copy(profile().vipGifts),
            isBuyFund = api.growthBought(),
            openMergeTips = true }          -- the Championship would tell about merged servers
    end
    function api.pushExtend() ok("ProtoID_RoleExtendInfo", { roleExtend = extend() }) end

    -- whether a hero taken out of a resonance slot also takes off the gear
    function H.ProtoID_SetResonanceEquip(p)
        api.save().unfixGear = tonumber(p.open) == 1
        api.markDirty()
        ok("ProtoID_SetResonanceEquip", { roleExtend = extend() })
    end

    function H.ProtoID_GetVipGift(p)
        local level, me = tonumber(p.vipLv), profile()
        local row = level and cfg("BaseVip", level)
        for _, lv in ipairs(me.vipGifts) do if lv == level then row = nil end end
        if not row or level > api.vipLevel() then return fail("ProtoID_GetVipGift", "sudah diambil") end
        me.vipGifts[#me.vipGifts + 1] = level
        local rewards = api.giftRewards(row.vipGift)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_GetVipGift", { roleExtend = { drawVipGiftList = api.copy(me.vipGifts) }, rewardList = rewards })
    end

    ------------------------------------------------------------ recommended teams
    local function lineups() return { giftListStr = table.concat(profile().lineups, ",") } end

    function H.ProtoID_RoleHeroLineupShow() ok("ProtoID_RoleHeroLineupShow", { roleHeroLineupShow = lineups() }) end

    function H.ProtoID_DrawHeroLineupShowGift(p)
        local row, me = cfg("BaseHeroLineupShow", tonumber(p.id)), profile()
        for _, id in ipairs(me.lineups) do if row and id == row.id then row = nil end end
        for id in tostring(row and row.lineup or ""):gmatch("%d+") do
            if not me.album["h" .. id] then row = nil end
        end
        if not row then return fail("ProtoID_DrawHeroLineupShowGift", "hero belum lengkap") end
        me.lineups[#me.lineups + 1] = row.id
        local rewards = api.giftRewards(row.giftID)
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_DrawHeroLineupShowGift", { roleHeroLineupShow = lineups(), rewardList = rewards })
    end

    ------------------------------------------------------------ entering the game
    api.onEnterGame[#api.onEnterGame + 1] = function()
        local p = profile()
        for _, h in pairs(api.save().heroes) do           -- heroes from before the album existed
            if not p.album["h" .. h.baseId] then noteHero(h.baseId) end
        end
        pushNews()
        api.pushExtend()
        H.ProtoID_GetHeadSkinList()
    end
end
