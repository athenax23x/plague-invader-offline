-- Polar march: four stages a day, three computer players each, one own team per fight. The player picks one of four
-- difficulties for the day; the game's table says how strong the opponents of each stage are. The owner wants every
-- opponent above the player, so its range is mapped onto the steps of Bots.lua.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg
    local TEAMS = { 140, 141, 142 }
    local limits = function() return cfg("BaseGameConfig", 12) end     -- resets and new opponents a day

    local LEVELS, NODES = 4, 4

    -- the game's row for a stage of a difficulty
    local function rowOf(m, node) return cfg("BaseCampaignNode", math.max(m.difficulty, 1) * 100 + node) end

    -- how far below the hardest an opponent stands: the table's weakest five steps, its strongest none
    local LOWEST, HIGHEST = 1000, 10500
    local function gapOf(m, node, npc)
        local row = rowOf(m, node)
        local from, to = tonumber(row.fightPowerMin), tonumber(row.fightPowerMax)
        local part = (from + (to - from) * (npc % 11) / 10 - LOWEST) / (HIGHEST - LOWEST)
        return math.max(math.min(math.floor(api.BOT_GAPS * (1 - part) + 0.5), api.BOT_GAPS), 0)
    end
    -- An opponent's power and its part of the player's team it meets. Each team fights once in a stage: until one is
    -- chosen the opponents show what they have against the next one.
    local function matched(m, node, npc, team)
        for _, kind in ipairs(TEAMS) do
            local used = false
            for _, id in ipairs(m.stages[node].teams) do used = used or id == kind end
            if not team and not used then team = kind end
        end
        return api.matched({ team or TEAMS[1] }, api.botEdge(gapOf(m, node, npc), npc))
    end

    -- three different bots
    local function pick(m, node, others)
        local npc, taken
        repeat
            npc, taken = math.random(api.ROBOTS), false
            for _, id in pairs(others) do
                local _, other = api.botOf(id)
                taken = taken or other == npc
            end
        until not taken
        return api.botRole(gapOf(m, node, npc), npc)
    end

    local function newRun(m, difficulty)
        m.difficulty = difficulty
        m.node, m.stars, m.boxes, m.total, m.stages = 0, 0, {}, {}, {}
        for node = 1, NODES do
            local stage = { targets = {}, done = { 0, 0, 0 }, items = { "", "", "" }, teams = {} }
            for slot = 1, 3 do stage.targets[slot] = pick(m, node, stage.targets) end
            m.stages[node] = stage
        end
    end

    local function data()
        local S, today = api.save(), os.date("%Y%m%d")
        S.march = S.march or {}
        local m = S.march
        if api.newDay(m.day, today) then
            m.day, m.resets, m.refreshes = today, 0, 0
            newRun(m, 0)
            api.markDirty()
        elseif not m.difficulty then
            newRun(m, 0)          -- a march from before there were difficulties
            api.markDirty()
        end
        return m
    end

    local function record()
        local m, total = data(), {}
        for key, n in pairs(m.total) do total[#total + 1] = key:sub(2) .. ":" .. n end
        return { roleId = api.ROLE_ID, nodeId = m.node, starNum = m.stars, resetTimes = m.resets,
            refreshTimes = m.refreshes, clearanceTime = 0, drawBoxRewardList = api.copy(m.boxes),
            drawRewardMapStr = table.concat(total, ";"), chooseBuffList = {},
            -- from the second day on the game asks for the difficulty; on the first it takes the easiest by itself
            difficulty = m.difficulty, playDay = 2, lastPlayDayUtc = 0, fightTime = 0 }
    end

    local function stageRecord(node)
        local m = data()
        local stage = m.stages[node]
        -- challengeTime 1: the button for new opponents is shown
        local r = { baseId = rowOf(m, node).id, roleId = api.ROLE_ID, star = 0, challengeTime = 1,
            useForamtionType = table.concat(stage.teams, "#") }
        for slot = 1, 3 do
            local id = stage.targets[slot]
            local _, npc = api.botOf(id)
            local t = "target" .. slot
            r.star = r.star + stage.done[slot]
            r["status" .. slot], r["item" .. slot] = stage.done[slot], stage.items[slot]
            r[t .. "Id"], r[t .. "Name"], r[t .. "Guild"], r[t .. "SerId"] = id, api.robotName(npc), "", 0
            r[t .. "Power"] = (matched(m, node, npc))
            r[t .. "SkinId"], r["skinId" .. slot], r["partId" .. slot] = 1001 + npc % 5, 0, 0
            r["formationType" .. slot] = TEAMS[slot]
        end
        return r
    end

    -- the card of an opponent, by the stage it stands on
    table.insert(api.cardModes, { teams = TEAMS, fight = BattleType.ECampaian, power = function(roleId)
        local m = data()
        local node = math.min(m.node + 1, NODES)
        local _, npc = api.botOf(roleId)
        return (matched(m, node, npc))
    end })

    function H.ProtoID_ChampionRoleInfo()
        -- the gifts and the shop behind the last stage are read without being asked for
        H.ProtoID_PushShopInfo({ shopType = SHOP_TYPE.ChampionGift })
        H.ProtoID_PushShopInfo({ shopType = SHOP_TYPE.MysteryShop })
        local list = {}
        for node = 1, NODES do list[node] = stageRecord(node) end
        ok("ProtoID_ChampionRoleInfo", { roleCampaign = record(), roleCampaignNodeList = list,
            roleCampaignNodeFormationList = {}, roleCampaignNodeHeroList = {}, roleCampaignNodeEquipList = {},
            roleList = {}, recommendDifficulty = math.min((data().cleared or 0) + 1, LEVELS), recommendIcon = 1 })
    end

    function H.ProtoID_CampaignSetDifficulty(p)
        local m, wanted = data(), api.whole(p.difficulty) or 0
        if m.difficulty ~= 0 or wanted < 1 or wanted > LEVELS then
            send("ProtoID_CampaignSetDifficulty", 0, { msg = "tingkat kesulitan sudah dipilih" })
            return
        end
        newRun(m, wanted)
        api.markDirty()
        H.ProtoID_ChampionRoleInfo()
        ok("ProtoID_CampaignSetDifficulty", {})
    end

    function H.ProtoID_ChampionBaseInfo() ok("ProtoID_ChampionBaseInfo", { roleCampaign = record() }) end

    function H.ProtoID_ChampionRefresh()
        local m = data()
        if m.resets >= limits().param1 then
            send("ProtoID_ChampionRefresh", 0, { msg = "reset hari ini habis" })
            return
        end
        m.resets = m.resets + 1
        newRun(m, 0)
        api.markDirty()
        H.ProtoID_ChampionRoleInfo()
        ok("ProtoID_ChampionRefresh", {})
        -- the page only asks for the difficulty when it opens
        api.later(function()
            if UIWindManage.IsShowWind("WndChampionMain") then UIWindManage.ShowWind("WndChampioDifficulty") end
        end)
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
                stage.targets[slot] = pick(m, node, stage.targets)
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
        api.addItem(item, -1)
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
        local fine = stage and m.difficulty > 0 and tonumber(p.nodeId) == rowOf(m, node).id and stage.done[slot] == 0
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
        local gap, npc = api.botOf(stage.targets[slot])
        local _, share = matched(m, node, npc, team)
        api.startBattle(BattleType.ECampaian, api.split(string.split(rowOf(m, node).robotFormation, "|")[slot])[1], team,
            { enemyLife = 10000 - effect, rivals = { api.botTeams(npc, gap, 3, TEAMS)[slot] }, share = share })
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
        local row, rewards, boxes = rowOf(m, fight.node), {}, {}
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
            if box and not drawn and box.difficultyLevel == m.difficulty and m.stars >= box.num then
                m.boxes[#m.boxes + 1] = box.id
                pay(box.reward, boxes)
            end
        end
        local pass = stage.done[1] + stage.done[2] + stage.done[3] == 3
        if pass then m.node = fight.node end
        if m.node == NODES then m.cleared = math.max(m.cleared or 0, m.difficulty) end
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
