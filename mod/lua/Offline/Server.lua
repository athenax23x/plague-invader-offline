-- Fake game server for offline play. Replies are built here and delivered on the
-- next frame through MinaClientLua.OnNetPacket, the same way real packets are.
local Save = require("Offline/Save")

local Server = {}

local BIG = 999999999          -- diamonds, gold and every other currency
local ROLE_ID = 100001
local VIP = 12                 -- V level of a new game; S.vipLv once it was raised
local HERO_CAP = 1000
local FORMATION_STAGE = 100    -- FORMATION_LOG_TYPE.Attack
local STARTERS = { 10001, 10002, 20001, 20002 }

Server.HERO_CAP = HERO_CAP

local S                        -- save table
local queue = {}
local dirty = false
local saveWait = 0             -- frames to wait after a failed write
local unknownSeen = {}

local function olog(msg)
    if OfflineLog then OfflineLog(msg) end
end

local function vipLevel() return S and S.vipLv or VIP end

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

local function send(name, retcode, result)
    local id = netEventIDs[name]
    if id == nil then
        olog("unknown reply name " .. tostring(name))
        return
    end
    queue[#queue + 1] = { id = id, retcode = retcode or 1, result = result or {} }
end

local function ok(name, result) send(name, 1, result) end

local function cfg(name, id)
    local t = ConfigMgr.Get(ConfigData[name])
    if not t then return nil end
    return t:GetById(id)
end

local entered = false        -- true once the role was sent to the game
local accountTotal          -- stats every hero gets; worked out again after a change
local function markDirty() dirty, accountTotal = true, nil end

-- Lifetime action counters; task modules listen to them.
local onEvent, onRequest = {}, {}
local function event(key, n)
    S.stats = S.stats or {}
    S.stats[key] = (S.stats[key] or 0) + (n or 1)
    for _, fn in ipairs(onEvent) do fn(key, n or 1) end
    markDirty()
end

-- whether `today` is a later day than the saved one; a clock set back is not, a stamp that is no date always is
local function newDay(saved, today)
    saved = tostring(saved or "")
    return not saved:find("^%d%d%d%d%d%d%d%d$") or saved < today
end

local function split(str)
    local list = {}
    for n in string.gmatch(tostring(str or ""), "%d+") do list[#list + 1] = tonumber(n) end
    return list
end

-- A quantity or an id of a request: 1, 2, 3 ... or nil for anything else (zero, negative, broken, endless, no number)
local function whole(value)
    local n = tonumber(value)
    if n and n >= 1 and n <= BIG and n == math.floor(n) then return n end
end

---------------------------------------------------------------- feature unlocks
-- Features that need other players, real money or a third party SDK stay locked.
local LOCKED = {}
for _, t in ipairs({ 20, 51, 60, 61, 62, 63, 64, 65, 73, 77, 100,
    133, 171, 182, 184,                                   -- other players
    125, 142, 147, 166, 176, 177 }) do                               -- money / SDK
    LOCKED[t * 100] = true
end

-- modes this server does not play yet: closed with their own message instead of breaking
local PENDING = {}
for _, t in ipairs({
    105, 107, 108,                      -- artifacts, pets
    99, 78, 119, 130, 131, 155 }) do                                     -- wheels and mini games
    LOCKED[t * 100], PENDING[t * 100] = true, true
end
-- the street board of Idle Survivors: the owner does not want it. 194 is a giveaway between players.
for _, t in ipairs({ 193, 194, 196, 197, 198, 200, 202, 203, 205, 208 }) do LOCKED[t * 100] = true end
Server.LOCKED = LOCKED

-- The owner wants every feature from the first stage on: stage, player level and account age hold nothing back. Level
-- 9999 is how the game marks what it never finished; that stays shut, and so does what depends on the features' own
-- progress.
local UNFINISHED = 9999
local function conditionMet(conditionId, depth)
    local c = cfg("BaseCondition", conditionId)
    if not c then return false end
    if c.exid ~= 0 and (depth or 0) < 10 and not conditionMet(c.exid, (depth or 0) + 1) then return false end
    local t, need = c.type, c.param1
    if t == 1 then return need < UNFINISHED end
    if t == 2 or t == 31 then return true end
    if t == 25 then return vipLevel() >= need end
    if t == 42 then return (S.carrier and S.carrier.level or 0) >= need end
    if t == 108 then   -- so many heroes of such a level
        local n = 0
        for _, h in pairs(S.heroes) do if h.lv >= c.param2 then n = n + 1 end end
        return n >= need or (S.progress and S.progress.high ~= nil)
    end
    if t == 251 then return (S.carrier and S.carrier.evolveRank or 0) >= need end
    return false
end

-- "5|7#9": 5 or 7, and 9
local function conditionsMet(list)
    for _, group in ipairs(StringUtils.Split(tostring(list or ""), "#")) do
        local any = group == ""
        for id in group:gmatch("%d+") do any = any or conditionMet(tonumber(id)) end
        if not any then return false end
    end
    return true
end

-- Subscribe Perks waits for a condition only the shop servers could meet: it opens together with Super Perks. Spin and
-- Senior Spin wait for a chapter that was never made: they open with the Talent Center.
local OPENS_WITH = { [13500] = 7600, [8600] = 1500, [8700] = 1500 }

-- the AFK chest and Fast Rewards pay by the last stage won, so there has to be one
local NEEDS_A_WIN = { [3300] = true, [7000] = true }

local function openIds()
    local list = {}
    local systems = ConfigMgr.Get(ConfigData.BaseSystem)
    for i = 1, systems:GetCount() do
        local row = systems:GetByIndex(i)
        if row and not LOCKED[row.id] then
            local met = not NEEDS_A_WIN[row.id] or S.chapter.curChapter > 1 or S.chapter.curFloor > 0
            local like = OPENS_WITH[row.id] and systems:GetById(OPENS_WITH[row.id]) or row
            if met and conditionsMet(like.condition) then list[#list + 1] = row.id end
        end
    end
    return list
end

local sentOpen
local function systemOpenRecord(list)
    local read = {}
    for _, id in ipairs(list) do
        if S.readSystems[id] then read[#read + 1] = id end
    end
    local open = table.concat(list, ",")
    return { openSystemIdListStr = open, drawSystemIdListStr = open, readSystemIdListStr = table.concat(read, ",") }
end

local function pushOpen(force)
    local list = openIds()
    local key = table.concat(list, ",")
    if force or key ~= sentOpen then
        sentOpen = key
        ok("ProtoID_PushRoleSystemOpen", { roleSystemOpen = systemOpenRecord(list) })
    end
end
Server.PushOpen = pushOpen

---------------------------------------------------------------- heroes
local onHero = {}   -- functions(baseId) told about every new hero
local function addHero(baseId, star, lv)
    local base = cfg("BaseHero", baseId)
    if not base then return nil end
    S.nextHeroId = S.nextHeroId + 1
    local h = { id = S.nextHeroId, baseId = baseId, star = star or base.star, lv = lv or 1, lock = 0 }
    S.heroes[h.id] = h
    markDirty()
    for _, fn in ipairs(onHero) do fn(baseId) end
    return h
end

-- Hero stats follow the game's own formula (AttrModel.GetAttrByHeroEntity): every column of BaseAttr is
-- summed up first, then turned into values; armour pieces are turned into values one by one.
local statColumns
local function columns()
    if not statColumns then
        statColumns = {}
        for key in pairs(ConfigMgr.Get(ConfigData.BaseAttr):GetKeyList()) do
            if key ~= "id" then statColumns[#statColumns + 1] = key end
        end
    end
    return statColumns
end

-- adds a BaseAttr row to a running total; buffType: account bonus on this kind of stats
local function addAttr(total, attrId, times, buffType)
    local a = (tonumber(attrId) or 0) > 0 and cfg("BaseAttr", tonumber(attrId))
    if not a then return end
    for _, key in ipairs(columns()) do
        local value = (tonumber(a[key]) or 0) * (times or 1)
        if value ~= 0 then
            if buffType and value > 0 then value = RoleBuffModel.Get_AttrUpPercent(buffType, key, value) end
            total[key] = (total[key] or 0) + value
        end
    end
end

-- { hp, atk, def, power } of a running total
local function statValues(total)
    local e = AttrEntity.New()
    e.cfg = total
    local map = AttrModel.ConverToValue(e)
    return { hp = map:Find(ATTR_TYPE.Hp) or 0, atk = map:Find(ATTR_TYPE.Atk) or 0, def = map:Find(ATTR_TYPE.Def) or 0,
        power = map:Find(ATTR_TYPE.Power) or 0 }
end

-- functions(hero, total, record) that add what gear and account progress give to a hero. They may also add to
-- total.powerInit, powerExtraEnd, powerPercentEnd (strength of skills), total.pieces (values of worn armour) and
-- total.special (its other columns).
local statSources, accountSources, skillSources = {}, {}, {}
local heroLevel
local function heroTotal(h, r)
    if not accountTotal then
        accountTotal = {}
        for _, fn in ipairs(accountSources) do
            local good, err = pcall(fn, accountTotal)
            if not good then olog("account stats: " .. tostring(err)) end
        end
    end
    local lv, ownLv, levelAttr = h.lv, 0, nil
    if heroLevel then lv, ownLv, levelAttr = heroLevel(h) end
    local levelRow, star = HeroModel.GetBaseHeroLevelByIdAndLevel(h.baseId, lv), HeroModel.GetBaseHeroStarByIdAndStar(h.baseId, h.star)
    local total = { pieces = { hp = 0, atk = 0, def = 0, power = 0 }, special = {} }
    addAttr(total, levelAttr or (levelRow and levelRow.attrId))
    if star then addAttr(total, star.attr) end
    for key, value in pairs(accountTotal) do total[key] = (total[key] or 0) + value end
    for _, fn in ipairs(statSources) do
        local good, err = pcall(fn, h, total, r or {})
        if not good then olog("hero stats: " .. tostring(err)) end
    end
    return total, lv, ownLv
end

local function heroRecord(h)
    local e = HeroEntity.New()
    local base = cfg("BaseHero", h.baseId)
    local built, err = pcall(e.CreatMaxById, e, h.baseId, { star = h.star, lv = h.lv, onlyId = h.id, noAttr = true })
    if not built then
        olog("hero build error " .. tostring(err))
        return nil
    end
    local r = e.raw
    if not r or not r.baseId then
        olog("cannot build hero " .. tostring(h.baseId) .. " star " .. tostring(h.star))
        return nil
    end
    r = copy(r)
    r.ownerId = ROLE_ID
    r.key = ROLE_ID
    r.lock = h.lock or 0
    r.upStarExpend = h.upStarExpend or ""
    if Server.Api.awakening then r.awakeningTimes, r.awakeningSkill, r.isAwakeningUpStar = Server.Api.awakening(h) end
    local total, lv, ownLv = heroTotal(h, r)
    r.heroLv, r.resonateLv = lv, ownLv
    local pieces = total.pieces
    total.pieces, total.special = nil, nil
    total.hpInit, total.atkInit, total.defInit = base.hp, base.atk, base.def
    total.AtkSpeed = (total.AtkSpeed or 0) + base.atkSpeed
    local values = statValues(total)
    r.hp, r.atk, r.def = values.hp + pieces.hp, values.atk + pieces.atk, values.def + pieces.def
    r.power = values.power + math.floor(pieces.power * (1 + (total.powerPercentEnd or 0)) + 0.5)
    return r
end

local function heroList(ids)
    local list = {}
    if ids then
        for _, id in ipairs(ids) do
            local r = S.heroes[id] and heroRecord(S.heroes[id])
            if r then list[#list + 1] = r end
        end
    else
        for _, h in pairs(S.heroes) do
            local r = heroRecord(h)
            if r then list[#list + 1] = r end
        end
    end
    return list
end

-- skills a hero has in a fight besides its own four
local function extraSkills(h)
    local out = Server.Api.gearSkills(h.id)
    for _, fn in ipairs(skillSources) do
        for _, id in pairs(fn(h)) do
            if cfg("BaseSkills", id) then out[#out + 1] = id end
        end
    end
    return out
end

-- after a change that touches every hero (or every hero of a camp): the main team goes out with the reply,
-- the others follow a few per frame
local stale = {}
local function refreshHeroes(camp)
    accountTotal = nil
    local team = {}
    for id in tostring(S.formations[100] and S.formations[100].heroListStr or ""):gmatch("(%d+),") do team[tonumber(id)] = true end
    local now = {}
    for id, h in pairs(S.heroes) do
        local base = not camp or cfg("BaseHero", h.baseId)
        if not camp or (base and base.camp == camp) then
            if team[id] then now[#now + 1] = id else stale[id] = true end
        end
    end
    if #now > 0 then ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = heroList(now) }) end
end

local function refreshSome()
    local ids = {}
    for id in pairs(stale) do
        ids[#ids + 1] = id
        if #ids == 4 then break end
    end
    if #ids == 0 then return end
    for _, id in ipairs(ids) do stale[id] = nil end
    local list = heroList(ids)
    if #list > 0 then ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = list }) end
end

local function heroCount()
    local n = 0
    for _ in pairs(S.heroes) do n = n + 1 end
    return n
end

local onGone = {}   -- functions() told that heroes left
local function removeHeroes(ids)
    local removed, gone = {}, {}
    for _, id in ipairs(ids) do
        if S.heroes[id] then
            S.heroes[id] = nil
            gone[id] = true
            removed[#removed + 1] = id
        end
    end
    if #removed > 0 then
        local formChanged = false
        for _, f in pairs(S.formations or {}) do
            local kept, changed = {}, false
            for hid, pos in string.gmatch(tostring(f.heroListStr or ""), "(%d+),(%d+)") do
                if gone[tonumber(hid)] then
                    changed = true
                else
                    kept[#kept + 1] = hid .. "," .. pos .. ";"
                end
            end
            if changed then
                f.heroListStr = table.concat(kept)
                formChanged = true
            end
        end
        if S.progress and S.progress.slots then
            for _, slot in pairs(S.progress.slots) do
                if slot.heroId and gone[slot.heroId] then
                    slot.heroId = 0
                end
            end
        end
        markDirty()
        ok("ProtoID_PushHeroRefresh", { type = 2, roleHeroList = removed })
        for _, fn in ipairs(onGone) do fn() end
        if formChanged then
            local list = {}
            for _, f in pairs(S.formations) do
                list[#list + 1] = { type = f.type,
                    heroListStr = string.gsub(f.heroListStr or "", "[;,]+$", ""),
                    carrierListStr = string.gsub(f.carrierListStr or "", "[;,]+$", ""),
                    supportHeroListStr = string.gsub(f.supportHeroListStr or "", "[;,]+$", ""),
                    hideHeroStr = string.gsub(f.hideHeroStr or "", "[;,]+$", ""),
                    autoHidePosStr = "", coachListStr = "", leaderPos = 6, shape = 1, power = 0 }
            end
            ok("ProtoID_RoleFormation", { roleFormationList = list })
        end
    end
    return removed
end

---------------------------------------------------------------- items
-- Wallet items never run out: the built-in money types plus every shop coin.
local currencies
local function currencySet()
    if currencies then return currencies end
    currencies = {}
    for _, v in pairs(MONEY_TYPE) do currencies[v] = true end
    for _, source in ipairs({ { "BaseShop", "cointype" }, { "BaseShopRefresh", "refreshItemId" } }) do
        local t = ConfigMgr.Get(ConfigData[source[1]])
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            local id = row and tonumber(row[source[2]])
            if id and id > 0 then currencies[id] = true end
        end
    end
    return currencies
end

local function isCurrency(itemId)
    return currencySet()[itemId] == true
end

local function itemRecord(itemId, count)
    local base = cfg("BaseItem", itemId)
    local money = isCurrency(itemId)
    return { id = money and -itemId or (10000000 + itemId), itemId = itemId, count = count,
        itemType = money and 0 or (base and base.type or 0), recycleTime = 0, roleId = ROLE_ID }
end

local function itemList()
    local list, seen = {}, {}
    for id in pairs(currencySet()) do
        seen[id] = true
        if cfg("BaseItem", id) then
            list[#list + 1] = itemRecord(id, BIG)
        end
    end
    for itemId, count in pairs(S.items) do
        if not seen[itemId] and count > 0 then list[#list + 1] = itemRecord(itemId, count) end
    end
    return list
end

-- Adds rewards ({a=itemId,b=count}) to the save and pushes what changed.
local grantByType = {}         -- item types that become their own records
local function grant(rewards)
    local newHeroes, changed = {}, {}
    for _, r in ipairs(rewards) do
        local count = tonumber(r and r.b) or 0
        local base = r and r.a and count > 0 and cfg("BaseItem", r.a)
        if not base then
            -- ignore missing or non-positive rewards
        elseif isCurrency(r.a) then
            -- currencies never run out
        elseif base.type == ITEM_TYPE.Hero then
            for _ = 1, count do                      -- above the limit too: a reward that is paid must not get lost
                local h = addHero(base.effectValue2, tonumber(base.effectValueStr))       -- "6-Star ..."
                if h then newHeroes[#newHeroes + 1] = h.id end
            end
        elseif grantByType[base.type] then
            grantByType[base.type](base, count)
        else
            S.items[r.a] = (S.items[r.a] or 0) + count
            changed[r.a] = true
            markDirty()
        end
    end
    if #newHeroes > 0 then
        ok("ProtoID_PushHeroRefresh", { type = 1, roleHeroList = heroList(newHeroes) })
    end
    local items = {}
    for itemId in pairs(changed) do items[#items + 1] = itemRecord(itemId, S.items[itemId]) end
    if #items > 0 then ok("ProtoID_PushItemInfo", { type = 3, roleItems = items }) end
end

local function pushItems(ids)
    local items = {}
    for _, id in ipairs(ids) do
        if (S.items[id] or 0) > 0 then
            items[#items + 1] = itemRecord(id, S.items[id])
        else
            -- used up: taken out of the bag, otherwise it stays there as "0"
            S.items[id] = nil
            ok("ProtoID_PushItemInfo", { type = 2, roleItems = itemRecord(id, 0).id })
        end
    end
    if #items > 0 then ok("ProtoID_PushItemInfo", { type = 3, roleItems = items }) end
end

-- a negative count takes items away
local function addItem(id, count)
    if not id or count == 0 or isCurrency(id) then return end
    S.items[id] = math.max((S.items[id] or 0) + count, 0)
    markDirty()
    pushItems({ id })
end

-- a number or a "5#6" text as a list; nil when it holds anything but whole numbers from 0 up
local function amounts(value)
    if value == nil then return {} end
    if type(value) == "number" then
        return value >= 0 and value < 1e15 and value == math.floor(value) and { value } or nil
    end
    if type(value) ~= "string" or value:find("[^%d#,;|%s]") then return nil end
    return split(value)
end

-- takes every "id#id" / "count#count" pair, or nothing when one of them is short or makes no sense
local function pay(idText, countText)
    local ids, counts = amounts(idText), amounts(countText)
    if not ids or not counts then return false end
    local total, used = {}, {}
    for i, id in ipairs(ids) do
        local need = counts[i]
        if id > 0 and not need then return false end
        if id > 0 and need > 0 and not isCurrency(id) then
            if not total[id] then used[#used + 1] = id end
            total[id] = (total[id] or 0) + need           -- an item can be listed more than once
        end
    end
    for _, id in ipairs(used) do
        if (S.items[id] or 0) < total[id] then return false end
    end
    for _, id in ipairs(used) do S.items[id] = S.items[id] - total[id] end
    if #used > 0 then
        markDirty()
        pushItems(used)
    end
    return true
end

-- isSingle: 0 = every entry has its own chance, 1 = one entry of the whole chain, 3 = one entry of each group
local function giftRewards(giftId)
    local rewards, seen, groups, order = {}, {}, {}, {}
    giftId = tonumber(giftId) or 0
    while giftId > 0 and not seen[giftId] do
        seen[giftId] = true
        local g = cfg("BaseGift", giftId)
        if not g then break end
        for i = 1, 5 do
            local item, ratio = tonumber(g["item" .. i]) or 0, tonumber(g["ratio" .. i]) or 0
            local low, high = tonumber(g["minNum" .. i]) or 0, tonumber(g["maxNum" .. i]) or 0
            if item > 0 and ratio > 0 and math.max(low, high) > 0 then
                local entry = { a = item, b = high > low and math.random(low, high) or low }
                if g.isSingle == 1 or g.isSingle == 3 then
                    local key = g.isSingle == 3 and tonumber(g["group" .. i]) or 0
                    if not groups[key] then
                        -- a single pick always pays; a group with less than 100% may stay empty
                        groups[key] = { total = 0, least = g.isSingle == 3 and 10000 or 0 }
                        order[#order + 1] = key
                    end
                    local group = groups[key]
                    group.total = group.total + ratio
                    group[#group + 1] = { entry = entry, upTo = group.total }
                elseif math.random(10000) <= ratio then
                    rewards[#rewards + 1] = entry
                end
            end
        end
        giftId = tonumber(g.exId) or 0
    end
    for _, key in ipairs(order) do
        local group = groups[key]
        local roll = math.random(math.max(group.total, group.least))
        for _, choice in ipairs(group) do
            if roll <= choice.upTo then
                rewards[#rewards + 1] = choice.entry
                break
            end
        end
    end
    return rewards
end

---------------------------------------------------------------- role
-- strength of one formation: its heroes plus the vehicle
local function teamPower(teamType)
    local f, power = S.formations[teamType], 0
    for id in string.gmatch(tostring(f and f.heroListStr or ""), "(%d+),%d+") do
        local r = S.heroes[tonumber(id)] and heroRecord(S.heroes[tonumber(id)])
        power = power + (r and tonumber(r.power) or 0)
    end
    local fine, vehicle = pcall(function() return Server.Api.carrierRecord().power end)
    return power, power + (fine and tonumber(vehicle) or 0)
end

-- the main team's strength; several features open at a certain best strength
local toldPower          -- what the top bar has: a record made for another page works the power out as well, but tells nobody
local function powerKey() return S.power .. " " .. S.heroPower .. " " .. S.maxPower end
local function updatePower()
    local heroes, total = teamPower(100)
    S.power, S.heroPower, S.maxPower = total, heroes, math.max(S.maxPower or 0, total)
    if toldPower == powerKey() then return end
    return { power = S.power, heroPower = S.heroPower, maxPower = S.maxPower }
end

local function roleRecord()
    local t = os.time() * 1000
    local look = Server.Api.look and Server.Api.look() or { icon = 10011, headFrame = 0, designation = 0 }
    updatePower()
    return { id = ROLE_ID, userId = ROLE_ID, serId = 1, name = S.roleName, level = S.roleLevel, exp = 0,
        diamond = BIG, coin = BIG, payDiamond = 0, payMoney = 0, publicExp = 0, vipLv = vipLevel(), vipPoint = Server.Api.vipPoint(),
        sex = 1, power = S.power, maxPower = S.maxPower, heroPower = S.heroPower, headFrame = look.headFrame, icon = look.icon, image = 0,
        regTime = S.regTime, lastLoginTime = t, lastLogoutTime = t - 60000, quality = 0, baseRoleId = 1,
        guildId = 0, guildName = "", isFirstPay = 0, rechargeGiftState = 0, showFirstCount = 0,
        timeEnergy = 0, heroPoint = 0, language = 1, currencyCode = "", designation = look.designation, arrayIndex = 0,
        key = ROLE_ID, isRobot = 0, isDisableSendMsg = 0, disabledMsgTime = 0, showVip = 1 }
end

---------------------------------------------------------------- formation, chapter, afk
-- The game sends lists with a trailing separator but cannot parse one back.
local function trim(str)
    return (string.gsub(str or "", "[;,]+$", ""))
end

local function formationRecord(f)
    return { type = f.type, heroListStr = trim(f.heroListStr), carrierListStr = trim(f.carrierListStr),
        supportHeroListStr = trim(f.supportHeroListStr), hideHeroStr = trim(f.hideHeroStr),
        autoHidePosStr = "", coachListStr = "", leaderPos = 6, shape = 1, power = 0 }
end

local function formationList()
    local list = {}
    for _, f in pairs(S.formations) do list[#list + 1] = formationRecord(f) end
    return list
end

local function chapterRecord()
    return { id = ROLE_ID, curChapter = S.chapter.curChapter, curFloor = S.chapter.curFloor,
        drawChapterBoxListStr = S.chapter.drawChapterBoxListStr, lastPassTime = os.time() * 1000,
        waveNum = 0, key = ROLE_ID, arrayIndex = 0 }
end

-- how long AFK rewards pile up grows with the V level, like the game itself shows it
local function hangLimit() return cfg("BaseVip", vipLevel()).hangUpTime end

local function hangRecord()
    return { hangBeginTime = S.hangBegin, hangEndTime = S.hangBegin + hangLimit(), quickHangTimes = 0,
        deductionReward = "" }
end

-- AFK income is what the checkpoint and commander level tables give per hour.
local function afkRewards(seconds)
    local hours = math.min(math.max(seconds, 0), hangLimit()) / 3600
    local total, order = {}, {}
    local function add(ids, nums)
        local n = split(nums)
        for i, id in ipairs(split(ids)) do
            if not total[id] then order[#order + 1] = id end
            total[id] = (total[id] or 0) + (n[i] or 0)
        end
    end
    local cp = ChapterModel.GetCheckPointByCAndF(S.chapter.curChapter, math.max(S.chapter.curFloor, 1))
    if cp then add(cp.hourGiftId, cp.hourGiftNum) end
    local lv = cfg("BaseRoleLevel", S.roleLevel)
    if lv then add(lv.hourGiftId, lv.hourGiftNum) end
    local rewards = {}
    local bonus = { [MONEY_TYPE.Gold] = 2, [MONEY_TYPE.Hero_Exp] = 3, [MONEY_TYPE.Role_Exp] = 4 }   -- buff types
    for _, id in ipairs(order) do
        local n = math.floor(total[id] * hours * (1 + (bonus[id] and Server.Api.buffValue(bonus[id]) or 0)))
        if n > 0 then rewards[#rewards + 1] = { a = id, b = n } end
    end
    return rewards
end

local function timeZoneString()
    local now = os.time()
    local utc, loc = os.date("!*t", now), os.date("*t", now)
    utc.isdst, loc.isdst = false, false
    local diff = os.difftime(os.time(loc), os.time(utc))
    local sign = diff >= 0 and "+" or "-"
    diff = math.abs(diff)
    return string.format("%s%02d%02d", sign, math.floor(diff / 3600), math.floor(diff % 3600 / 60))
end

---------------------------------------------------------------- gacha
local pool

local function buildPool()
    pool = {}
    local items = ConfigMgr.Get(ConfigData.BaseItem)
    for i = 1, items:GetCount() do
        local it = items:GetByIndex(i)
        if it and it.type == ITEM_TYPE.Hero and it.id >= 100000 and it.id < 200000 then
            local h = cfg("BaseHero", it.effectValue2)
            if h and it.id == h.id + 100000 and h.officialHero == 1 and h.illustratedOrder > 0 then
                pool[#pool + 1] = { itemId = it.id, heroId = h.id, quality = h.quality, camp = h.camp }
            end
        end
    end
    olog("gacha pool size " .. #pool)
end

local function pick(quality, camp)
    local list = {}
    for _, e in ipairs(pool) do
        if e.quality == quality and (camp == 0 or e.camp == camp) then list[#list + 1] = e end
    end
    if #list == 0 then
        for _, e in ipairs(pool) do
            if e.quality == quality then list[#list + 1] = e end
        end
    end
    if #list == 0 then list = pool end
    return list[math.random(#list)]
end

local function drawInfo()
    local sec = os.time()
    local t = os.date("*t", sec)
    local nextMidnight = sec + 86400 - (t.hour * 3600 + t.min * 60 + t.sec)
    local now = sec * 1000
    return { id = ROLE_ID, curCamp = S.curCamp, openCampList = { 1, 2, 3, 4 }, campCnt = 0, campResetTime = nextMidnight,
        dailyCountResetTime = nextMidnight * 1000, diamondCnt = 0, firstTenReset = 0, friendCnt = 0,
        highLastResetTime = now, normalLastResetTime = now }
end

local function drawCounters()
    local list = {}
    for funcType, c in pairs(S.drawCount) do
        list[#list + 1] = { id = funcType, funcType = funcType, roleId = ROLE_ID,
            totalCount = c.total, dayCount = c.day, updateTime = os.time() * 1000 }
    end
    return list
end

local function countDraw(funcType, n)
    local today = os.date("%Y%m%d")
    if (S.drawDay or "") < today then        -- a clock set back starts no new day
        S.drawDay = today
        for _, c in pairs(S.drawCount) do c.day = 0 end
    end
    local c = S.drawCount[funcType] or { total = 0, day = 0 }
    c.total, c.day = c.total + n, c.day + n
    S.drawCount[funcType] = c
end

local function draw(protoName, baseId)
    local r = cfg("BaseRecruit", tonumber(baseId))
    if not r then
        send(protoName, 0, { msg = "banner tidak dikenal" })
        return
    end
    if r.case == DRAWCARD_CASE.CatchEgg then
        send(protoName, 0, { msg = "gacha pet belum didukung" })
        return
    end
    if not pool then buildPool() end
    local n = (r.time and r.time > 0) and r.time or 1
    if heroCount() + n > math.max(HERO_CAP, HeroModel.MaxHaveNum()) then
        send(protoName, 0, { msg = "hero sudah penuh" })
        return
    end
    local camp = 0
    if r.case == 3 then camp = (r.camp and r.camp > 0) and r.camp or S.curCamp end
    local top, mid = 10, 40
    if r.case == 2 then top, mid = 3, 22 end
    local rewards, ids, gotTop = {}, {}, false
    for i = 1, n do
        local roll = math.random() * 100
        local quality = roll < top and 8 or (roll < top + mid and 6 or 4)
        if n >= 10 and i == n and not gotTop and r.case ~= 2 then quality = 8 end
        if quality == 8 then gotTop = true end
        local e = pick(quality, camp)
        local h = addHero(e.heroId)
        if h then
            ids[#ids + 1] = h.id
            rewards[#rewards + 1] = { a = e.itemId, b = 1 }
        end
    end
    countDraw(r.funcType, n)
    event("draw", n)
    ok("ProtoID_PushHeroRefresh", { type = 1, roleHeroList = heroList(ids) })
    ok("ProtoID_PushRoleAttr", { diamond = BIG, coin = BIG })
    ok("ProtoID_PushRoleDrawCardInfo", { roleRecruit = drawInfo(), roleRecruitFunc = drawCounters() })
    ok(protoName, { rewards = rewards, fixRewards = {}, lvRewards = {}, resolveRewardList = {},
        roleRecruit = drawInfo() })
end

---------------------------------------------------------------- handlers
local function versionList()
    return { { id = 20000, beginServerId = 1, endServerId = 999999, des = "offline", itemNotShow = "0",
        campAmount = 6, key = 0 } }     -- with fewer the game hides the heroes of the sixth faction, which the shop sells
end

local H = {}

function H.ProtoID_Login() ok("ProtoID_Login", {}) end
function H.ProtoID_ReLogin() ok("ProtoID_ReLogin", {}) end
function H.ProtoID_Tick() ok("ProtoID_Tick", {}) end
function H.ProtoID_PushHangUpInfo() ok("ProtoID_PushHangUpInfo", { roleHang = hangRecord() }) end

function H.ProtoID_EnterGame()
    ok("ProtoID_EnterGame", { role = roleRecord() })
    toldPower = powerKey()
    entered = true
    -- never requested: without it the main menu stays in its empty tutorial scene
    H.ProtoID_GetGuideInfo()
    ok("ProtoID_PushChapterInfo", { roleCheckPoint = chapterRecord() })
    ok("ProtoID_RoleFormation", { roleFormationList = formationList() })
    ok("ProtoID_BaseVersionDifference", { dataList = versionList() })
    ok("ProtoID_PushShopAllInfo", { roleShopInfoList = Server.Api.allShops() })
    ok("ProtoID_PushRoleDrawCardInfo", { roleRecruit = drawInfo(), roleRecruitFunc = drawCounters() })
    ok("ProtoID_PushHangUpInfo", { roleHang = hangRecord() })
    -- what is open at login does not pop up: nearly everything is, and each feature has a window of its own
    S.readSystems = S.readSystems or {}
    for _, id in ipairs(openIds()) do
        if not S.readSystems[id] then
            S.readSystems[id] = true
            markDirty()
        end
    end
    pushOpen(true)
    for _, fn in ipairs(Server.Api.onEnterGame) do
        local good, err = pcall(fn)
        if not good then olog("enter game hook failed: " .. tostring(err)) end
    end
end

function H.ProtoID_SendReadSystemOpen(p)
    for _, id in ipairs(split(p.readIdStr)) do S.readSystems[id] = true end
    markDirty()
    ok("ProtoID_SendReadSystemOpen", { roleSystemOpen = systemOpenRecord(openIds()) })
end

function H.GetSystemNow()
    ok("GetSystemNow", { now = os.time() * 1000, timeZone = timeZoneString(), isdst = false })
end

function H.ProtoID_GetPaymentList()
    ok("ProtoID_GetPaymentList", { group = {}, paymentList = {}, payTimes = {}, generateStateOrderList = {} })
end

function H.ProtoID_Notify_Lantern() ok("ProtoID_Notify_Lantern", { LanternInfoList = {} }) end

function H.ProtoID_GetSeverOpenList() ok("ProtoID_GetSeverOpenList", { openHeroList = {} }) end
function H.ProtoID_GetHeroList()
    Server.Api.syncBuffs()
    ok("ProtoID_GetHeroList", { heroList = heroList() })
end
function H.ProtoID_GetAllRune() ok("ProtoID_GetAllRune", { roleRuneList = {} }) end
function H.ProtoID_GetAllEquip() ok("ProtoID_GetAllEquip", { roleEquipList = {} }) end
function H.ProtoID_GetRoleToyList() ok("ProtoID_GetRoleToyList", { roleToyList = {} }) end
function H.ProtoID_ItemList() ok("ProtoID_ItemList", { roleItems = itemList(), roleUseItems = {} }) end
function H.ProtoID_RoleFormation() ok("ProtoID_RoleFormation", { roleFormationList = formationList() }) end
function H.ProtoID_PushChapterInfo() ok("ProtoID_PushChapterInfo", { roleCheckPoint = chapterRecord() }) end
function H.ProtoID_BaseVersionDifference() ok("ProtoID_BaseVersionDifference", { dataList = versionList() }) end
function H.ProtoID_SetGuideStep() ok("ProtoID_SetGuideStep", {}) end
function H.ProtoID_GetGuideInfo()
    ok("ProtoID_GetGuideInfo", { roleGuide = { index = 100000, completeGuideList = {} } })
end

function H.ProtoID_PushRoleDrawCardInfo()
    ok("ProtoID_PushRoleDrawCardInfo", { roleRecruit = drawInfo(), roleRecruitFunc = drawCounters() })
end
function H.ProtoID_InitDrawCardInfo()
    ok("ProtoID_InitDrawCardInfo", { roleRecruit = drawInfo(), roleRecruitFunc = drawCounters() })
end
function H.ProtoID_DrawCard(p) draw("ProtoID_DrawCard", p.baseId) end
function H.ProtoID_DrawCardFirst(p) draw("ProtoID_DrawCardFirst", p.baseId) end
function H.ProtoID_DrawCardFirstEnd()
    ok("ProtoID_DrawCardFirstEnd", { rewards = {}, fixRewards = {}, lvRewards = {} })
end
function H.ProtoID_SetCamp(p)
    local camp = tonumber(p.camp) or tonumber(p.curCamp)
    if camp and camp >= 1 and camp <= 5 then
        S.curCamp = math.floor(camp)
        markDirty()
    end
    ok("ProtoID_SetCamp", { roleRecruit = drawInfo() })
end

local function saveFormation(p)
    local t = tonumber(p.type) or FORMATION_STAGE
    local prev = S.formations[t]
    local f = {
        type = t,
        heroListStr = p.heroList ~= nil and p.heroList or (prev and prev.heroListStr or ""),
        carrierListStr = p.carrierList ~= nil and p.carrierList or (prev and prev.carrierListStr or ""),
        supportHeroListStr = p.supportHeroList ~= nil and p.supportHeroList or (prev and prev.supportHeroListStr or ""),
        hideHeroStr = p.hideHeroStr ~= nil and p.hideHeroStr or (prev and prev.hideHeroStr or ""),
    }
    S.formations[t] = f
    markDirty()
    return formationRecord(f)
end
function H.ProtoID_SetRoleFormation(p)
    local f = saveFormation(p)
    ok("ProtoID_SetRoleFormation", { formation = f, fightType = tonumber(p.fightType) or 0 })
end
function H.ProtoID_SetFormationOnly(p)
    ok("ProtoID_SetFormationOnly", { formation = saveFormation(p) })
end
-- modes with several teams save them together, one list entry per team
function H.ProtoId_SetMultipleFormation(p)
    local list = {}
    local function entry(v, i) if type(v) == "table" then return v[i] end return v end
    for i, t in ipairs(type(p.type) == "table" and p.type or { p.type }) do
        list[i] = saveFormation({ type = t, heroList = entry(p.heroList, i), carrierList = entry(p.carrierList, i),
            supportHeroList = entry(p.supportHeroList, i) })
    end
    ok("ProtoId_SetMultipleFormation", { formationList = list, fight = tonumber(p.fight) or 0 })
end

local pendingBoss
function H.ProtoID_ChallengeCheckPointBoss(p)
    local cp = cfg("BaseCheckPoint", tonumber(p.checkPointId))
    if not cp then
        send("ProtoID_ChallengeCheckPointBoss", 0, { msg = "stage tidak ada" })
        return
    end
    ok("ProtoID_ChallengeCheckPointBoss", { eventId = 0 })
    if Server.Api.startBattle(BattleType.EBoss, cp.formationId, FORMATION_STAGE) then
        pendingBoss = cp.id
    end
end
function H.ProtoID_CheckPointRefreshMonster() ok("ProtoID_CheckPointRefreshMonster", {}) end
function H.ProtoID_CheckPointKillMonsterTeam()
    ok("ProtoID_CheckPointKillMonsterTeam", { passCheckPoint = 0, roleCheckPoint = {}, rewardList = {},
        exRewardList = {} })
end

function H.ProtoID_ChallengeBossResult(p)
    local win = p.isWin == true or tonumber(p.isWin) == 1
    local cp = cfg("BaseCheckPoint", tonumber(p.checkPointId))
    local rewards, passChapter = {}, 0
    if win and cp then
        local chapter = cfg("BaseChapter", cp.chapter)
        local first = cp.chapter > S.chapter.curChapter
            or (cp.chapter == S.chapter.curChapter and cp.floor > S.chapter.curFloor)
        if first then
            S.chapter.curChapter, S.chapter.curFloor = cp.chapter, cp.floor
            local leveled = false
            if cfg("BaseRoleLevel", S.roleLevel + 1) then
                S.roleLevel = S.roleLevel + 1
                leveled = true
            end
            rewards = giftRewards(cp.passReward)
            markDirty()
            if leveled then ok("ProtoID_PushRoleAttr", { level = S.roleLevel }) end
            pushOpen()
        end
        if chapter and cp.floor >= chapter.pointNum then passChapter = 1 end
        grant(rewards)
    end
    ok("ProtoID_ChallengeBossResult", { isWin = win, roleCheckPoint = chapterRecord(), rewardList = rewards,
        exRewardList = {}, isPassChapter = passChapter, eventId = 0 })
end

function H.ProtoID_ReceiveChapterBox(p)
    local chapter = cfg("BaseChapter", whole(p.baseId) or 0)
    local taken = {}
    for _, id in ipairs(split(S.chapter.drawChapterBoxListStr)) do taken[id] = true end
    local rewards, at = {}, S.chapter
    -- the same rule as the game's list of cleared chapters
    local cleared = chapter and (chapter.id < at.curChapter
        or (chapter.id == at.curChapter and at.curFloor >= chapter.pointNum))
    if cleared and not taken[chapter.id] then
        local list = split(S.chapter.drawChapterBoxListStr)
        list[#list + 1] = chapter.id
        S.chapter.drawChapterBoxListStr = table.concat(list, ",")
        rewards = giftRewards(chapter.reward)
        markDirty()
        grant(rewards)
    end
    ok("ProtoID_ReceiveChapterBox", { roleCheckPoint = chapterRecord(), rewardList = rewards })
end

-- AFK pays gear, shards and chips in fragments: full sets in the bag become the whole item, the rest waits for more.
-- Grants the rewards and returns what to show for them: whole items only, like the preview of the AFK window
local function assemble(rewards)
    grant(rewards)
    local whole, used = {}, {}
    for id, count in pairs(S.items) do
        local base = cfg("BaseItem", id)
        local need = base and base.type == ITEM_TYPE.Chapter_Chip and base.synthesisItem > 0 and base.synthesisCount or 0
        if need > 0 and count >= need then
            whole[#whole + 1] = { a = base.synthesisItem, b = math.floor(count / need) }
            used[#used + 1] = id
            S.items[id] = count % need
        end
    end
    if #used > 0 then
        markDirty()
        pushItems(used)
    end
    grant(whole)
    for _, r in ipairs(rewards) do
        local base = cfg("BaseItem", r.a)
        if base and base.type ~= ITEM_TYPE.Chapter_Chip then whole[#whole + 1] = r end
    end
    return whole
end

local function collectAfk(name)
    local rewards = afkRewards(name == "ProtoID_ChapterQuickly" and 2 * 3600 or (os.time() - S.hangBegin))
    if name == "ProtoID_ChapterReward" then
        S.hangBegin = os.time()
        markDirty()
    end
    local got = assemble(Server.Api.perkRewards(Server.Api.PERK.Afk, rewards))
    event(name == "ProtoID_ChapterReward" and "afk" or "quickAfk")
    ok(name, { roleHang = hangRecord(), rewardList = got, activityRewardList = {} })
end
function H.ProtoID_ChapterReward() collectAfk("ProtoID_ChapterReward") end
function H.ProtoID_ChapterQuickly() collectAfk("ProtoID_ChapterQuickly") end

function H.ProtoID_HeroLvUp(p)
    local h = S.heroes[tonumber(p.heroId)]
    if not h then send("ProtoID_HeroLvUp", 0, { msg = "hero tidak ada" }) return end
    h.lv = math.max(tonumber(p.level) or (h.lv + 1), h.lv, 1)
    markDirty()
    ok("ProtoID_HeroLvUp", { roleHero = heroRecord(h) })
end

function H.ProtoID_HeroStarUp(p)
    local h = S.heroes[split(p.heroIdList)[1] or 0]
    local base = h and cfg("BaseHero", h.baseId)
    if not h or not base or h.star >= base.maxStar or not cfg("BaseHeroStar", h.baseId * 100 + h.star + 1) then
        send("ProtoID_HeroStarUp", 0, { msg = "bintang sudah maksimal" })
        return
    end
    local used, seenUsed = {}, {}
    for _, id in ipairs(split(p.useHeroIdList)) do
        if id ~= 0 and id ~= h.id and not seenUsed[id] then
            local fodder = S.heroes[id]
            if fodder and (fodder.lock or 0) == 1 then
                send("ProtoID_HeroStarUp", 0, { msg = "hero bahan terkunci" })
                return
            end
            if fodder then
                seenUsed[id] = true
                used[#used + 1] = id
            end
        end
    end
    -- stand-in items arrive as record ids, one entry per piece
    local itemNeeds, itemIds, itemCnts = {}, {}, {}
    for _, id in ipairs(split(p.useItemList)) do
        if id > 10000000 then
            local itemId = id - 10000000
            if not itemNeeds[itemId] then itemIds[#itemIds + 1] = itemId end
            itemNeeds[itemId] = (itemNeeds[itemId] or 0) + 1
        end
    end
    for i, itemId in ipairs(itemIds) do itemCnts[i] = itemNeeds[itemId] end
    if #itemIds > 0 and not pay(table.concat(itemIds, "#"), table.concat(itemCnts, "#")) then
        send("ProtoID_HeroStarUp", 0, { msg = "bahan kurang" })
        return
    end
    -- what went into the stars, for the rollback: "item,count#item,count"
    local spent = {}
    local function note(id, n) if id and id > 0 then spent[id] = (spent[id] or 0) + n end end
    local function noteList(text) for id, n in tostring(text or ""):gmatch("(%d+),(%d+)") do note(tonumber(id), tonumber(n)) end end
    noteList(h.upStarExpend)
    for _, id in ipairs(used) do
        local row = cfg("BaseHero", S.heroes[id].baseId)
        note(row and row.itemId, 1)
        noteList(S.heroes[id].upStarExpend)
    end
    for i, itemId in ipairs(itemIds) do note(itemId, itemCnts[i]) end
    local parts = {}
    for id, n in pairs(spent) do parts[#parts + 1] = id .. "," .. n end
    h.upStarExpend = table.concat(parts, "#")
    removeHeroes(used)
    h.star = h.star + 1
    markDirty()
    ok("ProtoID_HeroStarUp", { roleHeroList = { heroRecord(h) }, backRewardList = {}, roleEquipList = {},
        roleRuneList = {}, roleToyList = {} })
end

-- Also check the saved assignments: the client may not have loaded every formation.
function Server.assignedHeroes()
    local used = {}
    for _, f in pairs(S.formations or {}) do
        for id in tostring(f.heroListStr or ""):gmatch("(%d+),%d+") do used[tonumber(id)] = true end
    end
    for _, slot in pairs(S.progress and S.progress.slots or {}) do
        if slot.heroId then used[slot.heroId] = true end
    end
    return used
end

function H.ProtoID_HeroBreak(p)
    local ids, rewards = {}, {}
    local used = Server.assignedHeroes()
    for _, id in ipairs(split(p.heroIdList)) do
        if not S.heroes[id] or used[id] or S.heroes[id].lock == 1 or #ids >= 100 then
            send("ProtoID_HeroBreak", 0, { msg = "Periksa lagi hero yang dipilih", resolveRewardList = {}, baseEqupList = {} })
            return
        end
        used[id] = true
        ids[#ids + 1] = id
    end
    local fine, list = pcall(HeroModel.GetBreakReward, ids)
    if not fine then      -- never take heroes without paying for them
        olog("hero break failed: " .. tostring(list))
        send("ProtoID_HeroBreak", 0, { resolveRewardList = {}, baseEqupList = {} })
        return
    end
    for _, r in pairs(list) do rewards[#rewards + 1] = { a = r:BaseId(), b = r:Num() } end
    removeHeroes(ids)
    grant(rewards)
    event("dismiss", #ids)
    ok("ProtoID_HeroBreak", { resolveRewardList = rewards, baseEqupList = {} })
end

function H.ProtoID_CalcSingleHeroAttr(p)
    local h = S.heroes[tonumber(p.heroId)]
    ok("ProtoID_CalcSingleHeroAttr", { roleHero = h and heroRecord(h) or nil })
end

-- battle results arrive as one request; modules register per battle type
local battles = {}
function H.ProtoID_BattleEnd(p)
    -- the player walked out of the fight: nothing is won or lost and the game expects no result
    if tonumber(p.pause) == 1 then return end
    p.bfId = p.bfId or Server.ending          -- see Boot.lua
    local handler = battles[tonumber(p.fightType) or -1]
    if handler then
        handler(p, p.isWin == true or tonumber(p.isWin) == 1)
    else
        olog("battle result not handled, type " .. tostring(p.fightType))
        send("ProtoID_BattleEnd", 0, { msg = "" })
    end
end

---------------------------------------------------------------- feature modules
local api = {
    grantByType = grantByType, addAttr = addAttr, statSources = statSources, accountSources = accountSources, skillSources = skillSources, extraSkills = extraSkills,
    refreshHeroes = refreshHeroes, heroTotal = heroTotal, statValues = statValues,
    battles = battles,
    H = H, ok = ok, send = send, cfg = cfg, markDirty = markDirty, olog = olog, split = split, copy = copy,
    grant = grant, assemble = assemble, afkRewards = afkRewards, addItem = addItem, pay = pay, giftRewards = giftRewards, isCurrency = isCurrency, whole = whole, itemRecord = itemRecord,
    heroRecord = heroRecord, addHero = addHero, pushOpen = pushOpen, roleRecord = roleRecord,
    BIG = BIG, ROLE_ID = ROLE_ID, vipLevel = vipLevel, onEnterGame = {},
    newDay = newDay,
    pushHang = function() ok("ProtoID_PushHangUpInfo", { roleHang = hangRecord() }) end,
    event = event, onEvent = onEvent, onRequest = onRequest, onHero = onHero, onGone = onGone, locked = LOCKED, grantRewards = grant,
    save = function() return S end, later = function(fn) Server.Later(fn) end, formationRecord = formationRecord,
    -- the jumps to a next milestone: name -> function(...) returning { to = "Lv.50", go = function() end }, or nil at
    -- the last level. Steps.lua puts a button for each on its page.
    steppers = {},
    nextMark = function(current, step, most)
        if current >= most then return nil end
        return math.min(most, (math.floor(current / step) + 1) * step)
    end,
}
Server.Api = api

-- One milestone for a hero, free: the next star with its top level, what the game has opened of the potentials and
-- the awakening by one stage, and the gear and toy it wears by one step each. nil when there is nothing left.
function api.steppers.hero(heroId)
    local h = S.heroes[tonumber(heroId) or 0]
    local base = h and cfg("BaseHero", h.baseId)
    if not base then return nil end
    local star = h.star < base.maxStar and cfg("BaseHeroStar", h.baseId * 100 + h.star + 1)
    local now = cfg("BaseHeroStar", h.baseId * 100 + h.star)
    local level = now and h.lv < now.maxLv
    if not (star or level or api.potentialStep(h) or api.gearStep(h.id)) then return nil end
    return { to = star and "★" .. (h.star + 1) or "tahap berikutnya", go = function()
        if star then h.star, h.lv = h.star + 1, math.max(h.lv, star.maxLv)
        elseif level then h.lv = now.maxLv end
        local potential = api.potentialStep(h)
        if potential then potential() end
        markDirty()
        ok("ProtoID_PushHeroRefresh", { type = 3, roleHeroList = { heroRecord(h) } })
        H.ProtoID_GetPotentialInfo({ heroId = h.id })
        local gear = api.gearStep(h.id)
        if gear then gear() end
        -- what follows a new level or star, like the shared level of the resonance
        for _, name in ipairs({ "ProtoID_HeroLvUp", "ProtoID_HeroStarUp" }) do
            for _, fn in ipairs(onRequest) do
                local fine, problem = pcall(fn, name, { heroId = h.id })
                if not fine then olog("after " .. name .. ": " .. tostring(problem)) end
            end
        end
    end }
end

Server.PENDING = PENDING
Server.UNFINISHED = UNFINISHED
battles[BattleType.EBoss] = function(_, isWin)
    H.ProtoID_ChallengeBossResult({ checkPointId = pendingBoss, isWin = isWin })
    pendingBoss = nil
end
for _, name in ipairs({ "Offline/Carrier", "Offline/Tasks", "Offline/Shop", "Offline/EventShop", "Offline/Welfare", "Offline/Buffs", "Offline/Perks", "Offline/Premium", "Offline/Activities", "Offline/FirstOffers", "Offline/Funds", "Offline/Packs", "Offline/Passes", "Offline/Battle", "Offline/Gear", "Offline/Progress", "Offline/Tower", "Offline/Misc", "Offline/Campaign", "Offline/Expedition", "Offline/Bots", "Offline/Rivals", "Offline/Arena", "Offline/Bvb", "Offline/Arena3", "Offline/Championship", "Offline/March", "Offline/City", "Offline/Bag", "Offline/Profile", "Offline/Rank", "Offline/WishRecruit", "Offline/Buildings", "Offline/Turnable", "Offline/Giant", "Offline/GodGun", "Offline/DigitalStorm", "Offline/MapEvent", "Offline/CarrierNuclear", "Offline/Behemoth", "Offline/WorldBoss", "Offline/MiniGame", "Offline/Events", "Offline/Weekly", "Offline/GuildTech", "Offline/HeroCombo", "Offline/Costume", "Offline/Mastery", "Offline/RivalPages", "Offline/Steps" }) do
    local good, err = pcall(function() require(name)(api) end)
    if not good then olog("module " .. name .. " failed: " .. tostring(err)) end
end
heroLevel = api.heroLevel

---------------------------------------------------------------- plumbing
local function blankSave()
    local now = os.time()
    return { version = 1, nextHeroId = 100, heroes = {}, formations = {}, items = {}, roleName = "Commander",
        roleLevel = 1, regTime = now * 1000, curCamp = 1, hangBegin = now, drawCount = {}, drawDay = "",
        chapter = { curChapter = 1, curFloor = 0, drawChapterBoxListStr = "" } }
end

-- Stage 37-10 is the last one that a feature waits for. A save from before this rule that is well on its way (chapter 8)
-- is taken there once; new accounts and those still at the beginning play their way.
local ALL_OPEN, ON_ITS_WAY = { 37, 10 }, 8
local function skipAhead()
    if S.stageSkip then return end
    S.stageSkip, dirty = 1, true
    local at = S.chapter
    if at.curChapter < ON_ITS_WAY or at.curChapter * 1000 + at.curFloor >= ALL_OPEN[1] * 1000 + ALL_OPEN[2] then return end
    olog("stage " .. at.curChapter .. "-" .. at.curFloor .. " moved to " .. table.concat(ALL_OPEN, "-"))
    S.stageSkip = at.curChapter * 1000 + at.curFloor
    at.curChapter, at.curFloor = ALL_OPEN[1], ALL_OPEN[2]
end

-- Save.Load only asks for heroes: what else every save needs is filled in, and nothing that is there is changed.
local function fillGaps()
    local filled = {}
    local function fill(have, blank, prefix)
        for key, value in pairs(blank) do
            if have[key] == nil then
                have[key] = value
                filled[#filled + 1] = prefix .. key
            elseif key == "chapter" and type(have[key]) == "table" then
                fill(have[key], value, "chapter.")
            end
        end
    end
    local numbered = S.nextHeroId ~= nil
    fill(S, blankSave(), "")
    if not numbered then           -- a new hero must not take the place of one that is there
        for id in pairs(S.heroes) do
            if type(id) == "number" and id > S.nextHeroId then S.nextHeroId = id end
        end
    end
    if #filled == 0 then return end
    table.sort(filled)
    olog("save was incomplete, filled in: " .. table.concat(filled, ", "))
    dirty = true
end

local function newSave()
    S = blankSave()
    local slots = {}
    for i, baseId in ipairs(STARTERS) do
        local h = addHero(baseId)
        if h then slots[#slots + 1] = h.id .. "," .. i .. ";" end
    end
    S.formations[FORMATION_STAGE] = { type = FORMATION_STAGE, heroListStr = table.concat(slots) }
    S.stageSkip = 1
    dirty = true
end

function Server.Init()
    math.randomseed(os.time())
    S = Save.Load()
    if not S or not S.heroes then
        olog("new game")
        newSave()
    else
        olog("save loaded")
        fillGaps()
        skipAhead()
    end
end

local nameById

-- Called by the fake socket for every request the game sends.
function Server.OnRequest(id, ...)
    if not nameById then
        nameById = {}
        for name, v in pairs(netEventIDs) do nameById[v] = name end
    end
    if not S then Server.Init() end
    local p, n = {}, select("#", ...)
    for i = 1, n, 2 do
        local k, v = select(i, ...)
        if k ~= nil then p[k] = v end
    end
    local name = nameById[id] or tostring(id)
    local handler = H[name]
    if handler then
        local good, err = pcall(handler, p)
        if good then
            for _, fn in ipairs(onRequest) do
                local fine, problem = pcall(fn, name, p)
                if not fine then olog("after " .. name .. ": " .. tostring(problem)) end
            end
        end
        if not good then
            olog("handler " .. name .. " failed: " .. tostring(err))
            queue[#queue + 1] = { id = id, retcode = 0, result = { msg = "offline error" } }
        end
    else
        if not unknownSeen[name] then
            unknownSeen[name] = true
            olog("not implemented: " .. name)
        end
        queue[#queue + 1] = { id = id, retcode = 0, result = { msg = "" } }
    end
end

function Server.Later(fn)
    queue[#queue + 1] = { fn = fn }
end

function Server.Pump()
    if #queue == 0 then
        if saveWait > 0 then saveWait = saveWait - 1 end
        if dirty and S and saveWait == 0 then
            dirty = false
            if entered then
                local good, change = pcall(updatePower)
                if not good then olog("power: " .. tostring(change)) end
                if good and change then
                    ok("ProtoID_PushRoleAttr", change)
                    toldPower = powerKey()
                    if Server.Api.pushVehicle then Server.Api.pushVehicle() end
                end
            end
            if not Save.Write(S) then
                olog("save write failed")
                dirty, saveWait = true, 300
            end
        elseif entered then
            refreshSome()
            if Server.Api.vehicleTick then Server.Api.vehicleTick() end
        end
        return
    end
    local batch = queue
    queue = {}
    for _, m in ipairs(batch) do
        local good, err
        if m.fn then
            good, err = pcall(m.fn)
        else
            good, err = pcall(MinaClientLua.OnNetPacket, 0, m.id, m.retcode, m.result)
        end
        if not good then olog("delivery of " .. tostring(m.id) .. " failed: " .. tostring(err)) end
    end
end

function Server.Data() return S end
function Server.Pending() return #queue end

return Server
