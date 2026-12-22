-- Polar march: four stages a day, three computer players each, one own team per fight.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local TEAMS = { 140, 141, 142 }
    local limits = function() return cfg("BaseGameConfig", 12) end     -- resets and new opponents a day

    local function count() return ConfigMgr.Get(ConfigData.BaseCampaignNode):GetCount() end

    -- zone numbers offered for one place of a stage
    local function choices(node, slot)
        local groups = string.split(cfg("BaseCampaignNode", node).robotFormation, "|")
        return api.split(groups[slot])
    end

    local function newRun(m)
        m.node, m.stars, m.boxes, m.total, m.stages = 0, 0, {}, {}, {}
        for node = 1, count() do
            local stage = { targets = {}, done = { 0, 0, 0 }, items = { "", "", "" }, teams = {} }
            for slot = 1, 3 do
                local list = choices(node, slot)
                stage.targets[slot] = list[math.random(#list)]
            end
            m.stages[node] = stage
        end
    end

    local function data()
        local S, today = api.save(), os.date("%Y%m%d")
        S.march = S.march or {}
        local m = S.march
        if m.day ~= today then
            m.day, m.resets, m.refreshes = today, 0, 0
            newRun(m)
            api.markDirty()
        end
        return m
    end

    local function record()
        local m, total = data(), {}
        for key, n in pairs(m.total) do total[#total + 1] = key:sub(2) .. ":" .. n end
        return { roleId = api.ROLE_ID, nodeId = m.node, starNum = m.stars, resetTimes = m.resets,
            refreshTimes = m.refreshes, clearanceTime = 0, drawBoxRewardList = api.copy(m.boxes),
            drawRewardMapStr = table.concat(total, ";"), chooseBuffList = {} }
    end

    local function stageRecord(node)
        local stage = data().stages[node]
        -- challengeTime 1: the button for new opponents is shown
        local r = { baseId = node, roleId = api.ROLE_ID, star = 0, challengeTime = 1,
            useForamtionType = table.concat(stage.teams, "#") }
        for slot = 1, 3 do
            local zone = stage.targets[slot]
            local t = "target" .. slot
            r.star = r.star + stage.done[slot]
            r["status" .. slot], r["item" .. slot] = stage.done[slot], stage.items[slot]
            r[t .. "Id"], r[t .. "Name"], r[t .. "Guild"], r[t .. "SerId"] = -zone, api.robotName(zone), "", 0
            r[t .. "Power"] = cfg("BaseInstanceZone", zone).combat
            r["skinId" .. slot], r["partId" .. slot] = 0, 0
        end
        return r
    end

    function H.ProtoID_ChampionRoleInfo()
        -- the gifts and the shop behind the last stage are read without being asked for
        H.ProtoID_PushShopInfo({ shopType = SHOP_TYPE.ChampionGift })
        H.ProtoID_PushShopInfo({ shopType = SHOP_TYPE.MysteryShop })
        local list = {}
        for node = 1, count() do list[node] = stageRecord(node) end
        ok("ProtoID_ChampionRoleInfo", { roleCampaign = record(), roleCampaignNodeList = list,
            roleCampaignNodeFormationList = {}, roleCampaignNodeHeroList = {}, roleCampaignNodeEquipList = {},
            roleList = {} })
    end

    function H.ProtoID_ChampionBaseInfo() ok("ProtoID_ChampionBaseInfo", { roleCampaign = record() }) end

    function H.ProtoID_ChampionRefresh()
        local m = data()
        if m.resets >= limits().param1 then
            send("ProtoID_ChampionRefresh", 0, { msg = "reset hari ini habis" })
            return
        end
        m.resets = m.resets + 1
        newRun(m)
        api.markDirty()
        H.ProtoID_ChampionRoleInfo()
        ok("ProtoID_ChampionRefresh", {})
    end

    -- new opponents for the places of the current stage that are not beaten yet
    function H.ProtoID_ChampionChangeOpponent()
        local m = data()
        local node = m.node + 1
        local stage = m.stages[node]
        if not stage or m.refreshes >= limits().param2 then
            send("ProtoID_ChampionChangeOpponent", 0, { msg = "ganti lawan hari ini habis" })
            return
        end
        m.refreshes = m.refreshes + 1
        for slot = 1, 3 do
            if stage.done[slot] == 0 then
                local list = choices(node, slot)
                for k, zone in ipairs(list) do
                    if zone == stage.targets[slot] then
                        stage.targets[slot] = list[(k + math.random(math.max(#list - 1, 1)) - 1) % #list + 1]
                        break
                    end
                end
                stage.items[slot] = ""
            end
        end
        api.markDirty()
        ok("ProtoID_ChampionChangeOpponent", { roleCampaign = record(), roleCampaignNode = stageRecord(node) })
    end

    ------------------------------------------------------------ gifts that weaken an opponent
    local function uses(text)
        local n, effect = 0, 0
        for part in string.gmatch(text, "[^#]+") do
            n, effect = n + 1, effect + (tonumber(part:match("|(%d+)")) or 0)
        end
        return n, effect
    end

    function H.ProtoID_CampaignUseItem(p)
        local S, m, item, slot = api.save(), data(), tonumber(p.itemId), tonumber(p.index)
        local stage, row = m.stages[m.node + 1], nil
        local t = ConfigMgr.Get(ConfigData.BaseCampaignProp)
        for i = 1, t:GetCount() do
            local r = t:GetByIndex(i)
            if r and r.itemId == item then row = r end
        end
        local rule = cfg("BaseGameConfig", 187)
        local used = 0
        if stage then for i = 1, 3 do used = used + uses(stage.items[i]) end end
        if not row or not stage or stage.done[slot] ~= 0 or (S.items[item] or 0) < 1 or used >= rule.param1
            or uses(stage.items[slot]) >= rule.param2 then
            send("ProtoID_CampaignUseItem", 0, { msg = "hadiah tidak bisa dipakai" })
            return
        end
        S.items[item] = S.items[item] - 1
        ok("ProtoID_PushItemInfo", { type = 3, roleItems = { api.itemRecord(item, S.items[item]) } })
        local effect = item .. "|" .. math.random(tonumber(row.param1), tonumber(row.param2))
        stage.items[slot] = stage.items[slot] == "" and effect or stage.items[slot] .. "#" .. effect
        api.markDirty()
        ok("ProtoID_CampaignUseItem", { roleCampaignNode = stageRecord(m.node + 1) })
    end

    ------------------------------------------------------------ fights
    local pending

    function H.ProtoID_ChampionChallenge(p)
        local m, slot, team = data(), tonumber(p.fightIndex), tonumber(p.formationType)
        local node = m.node + 1
        local stage = m.stages[node]
        local fine = stage and tonumber(p.nodeId) == node and stage.done[slot] == 0
        for _, used in ipairs(fine and stage.teams or {}) do
            if used == team then fine = false end
        end
        if not fine then
            send("ProtoID_ChampionChallenge", 0, { msg = "lawan atau tim ini sudah dipakai" })
            send("ProtoID_GoToBattle", 0, { msg = "" })
            return
        end
        pending = { node = node, slot = slot, team = team }
        local _, effect = uses(stage.items[slot])
        api.startBattle(BattleType.ECampaian, stage.targets[slot], team, { enemyLife = 10000 - effect })
    end

    api.battles[BattleType.ECampaian] = function(_, isWin)
        local fight, m = pending, data()
        pending = nil
        local stage = fight and m.stages[fight.node]
        -- a fight that ran past midnight belongs to yesterday's march
        if not stage or fight.node ~= m.node + 1 or stage.done[fight.slot] ~= 0 then isWin = false end
        if not isWin then
            ok("ProtoID_ChampionResult", { isWin = false, isPass = false, rewardList = {} })
            return
        end
        local row, rewards, boxes = cfg("BaseCampaignNode", fight.node), {}, {}
        local function pay(giftId, list)
            for _, r in ipairs(api.giftRewards(giftId)) do
                list[#list + 1] = r
                m.total["i" .. r.a] = (m.total["i" .. r.a] or 0) + r.b
            end
        end
        stage.done[fight.slot] = 1
        stage.teams[#stage.teams + 1] = fight.team
        m.stars = m.stars + (api.split(row.star)[fight.slot] or 1)
        pay(api.split(row.reward)[fight.slot], rewards)
        if math.random(10000) <= (api.split(row.propRewardProb)[fight.slot] or 0) then
            pay(api.split(row.propReward)[fight.slot], rewards)
        end
        local t = ConfigMgr.Get(ConfigData.BaseCampaignBox)
        for i = 1, t:GetCount() do
            local box, drawn = t:GetByIndex(i), false
            for _, id in ipairs(m.boxes) do if box and id == box.id then drawn = true end end
            if box and not drawn and m.stars >= box.num then
                m.boxes[#m.boxes + 1] = box.id
                pay(box.reward, boxes)
            end
        end
        local pass = stage.done[1] + stage.done[2] + stage.done[3] == 3
        if pass then m.node = fight.node end
        api.grant(rewards)
        api.grant(boxes)
        api.markDirty()
        ok("ProtoID_ChampionResult", { isWin = true, isPass = pass, rewardList = rewards, exRewardList = {},
            boxRewardList = boxes, roleCampaign = record(), roleCampaignNode = stageRecord(fight.node) })
    end

    -- star boxes are paid with the fight that fills them, so there is nothing left to draw
    function H.ProtoID_GetChampionStarBox()
        send("ProtoID_GetChampionStarBox", 0, { msg = "sudah diambil" })
    end

    function H.ProtoID_ChampionSelectBuff()
        send("ProtoID_ChampionSelectBuff", 0, { msg = "" })
    end

    api.onEnterGame[#api.onEnterGame + 1] = function() H.ProtoID_ChampionRoleInfo() end
end
