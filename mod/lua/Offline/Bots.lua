-- Computer opponents for every mode against other players. The owner set how strong they are: never weaker than the
-- player's whole team (heroes, vehicle and Behemoth) and never more than 2 million above it. Their heroes are really developed: rank SSS or SSS+,
-- awakened three times, fully ascended, highest level, potentials and gear raised as far as they go. Their line-up
-- answers the player's factions, and they bring a Behemoth and one of the newest mecha.
return function(api)
    local cfg, copy = api.cfg, api.copy
    local GAPS = 5
    local ABOVE = 2000000                                     -- the owner's number: the most an opponent has more
    local PART = 7 / 150                                      -- but a small team meets no more than this part of its own
    local TOP_SET, TOP_WATCH, SIZE, AWAKE, ROLLS = 18, 501, 5, 3, 6
    local HERO_ID = 900000000          -- the player's own heroes count up from 100
    local MECHA, BEHEMOTHS = { 100008, 100007, 100006 }, { 2001, 2002 }

    -- the same opponent always brings the same team, so its choices come from its own number
    local function dice(seed)
        local state = (math.floor(seed) * 7919 + 104729) % 2147483647
        return function(n)
            state = (state * 48271) % 2147483647
            return n and state % n + 1 or state / 2147483647
        end
    end

    api.dice = dice

    -- place 1-10 of a ladder: the strongest; from there down to its last place five steps weaker
    function api.botGap(place, places)
        if place <= 10 then return 0 end
        return math.min(math.floor(GAPS * math.log(place / 10) / math.log(places / 10) + 0.5), GAPS)
    end
    -- which part of what an opponent may have more this one has: gap 5 near a seventh, gap 0 most of it, every bot a
    -- little off in its own direction
    function api.botEdge(gap, botId)
        local value = 6 - math.max(math.min(gap, GAPS), 0) / GAPS * 5 + (((botId or 0) * 7) % 11 - 5) * 0.18
        return math.max(math.min(value, 7), 1) / 7
    end
    -- the power of an opponent of a player with this much, both whole numbers
    function api.rivalPower(own, edge)
        own = math.floor(own)
        return own + math.floor(math.min(ABOVE, own * PART) * math.max(math.min(edge, 1), 0))
    end
    api.BOT_GAPS = GAPS

    -- everything a team of the player brings, as the formation screen adds it up; then the heroes' part of it
    function api.wholePower(kind)
        local S = api.save()
        if tostring(kind):find("^series") then kind = FORMATION_LOG_TYPE.Attack end          -- see api.seriesScout
        local f = S.formations[kind or 100]
        if not f or not tostring(f.heroListStr):find("%d") then kind, f = 100, S.formations[100] end
        local heroes = 0
        for id in tostring(f and f.heroListStr or ""):gmatch("(%d+),%d+") do
            local h = S.heroes[tonumber(id)]
            local r = h and api.heroRecord(h)
            if r then heroes = heroes + (tonumber(r.power) or 0) end
        end
        local fine, vehicle = pcall(function() return api.carrierRecord().power end)
        return heroes + (fine and tonumber(vehicle) or 0) + (api.behemothPower and api.behemothPower(kind or 100) or 0), heroes
    end

    -- What the opponents of a mode are measured by: the most its teams (kinds) had together since the player last looked
    -- for opponents or started the game, so that taking a hero out for a moment does not change them. Not in the save:
    -- it is always worked out from what the player has. Then what the teams have now, together and each.
    local highest = {}
    function api.reference(kinds)
        local key, sum, each = table.concat(kinds, "-"), 0, {}
        for i, kind in ipairs(kinds) do
            each[i] = math.floor((api.wholePower(kind)))
            sum = sum + each[i]
        end
        highest[key] = math.max(highest[key] or 0, sum)
        return highest[key], sum, each
    end
    -- the power of an opponent in a mode, and its strength as a part of the player's teams as they are now
    function api.matched(kinds, edge)
        local own, now, each = api.reference(kinds)
        local power = api.rivalPower(own, edge)
        return power, now > 0 and power / now or 1, each
    end

    ------------------------------------------------------------ what the opponents answer
    local BEATS = { [1] = 2, [2] = 3, [3] = 1, [4] = 5, [5] = 4 }          -- the game's faction restraint

    -- The factions of a team of the player, weighed by attack, as it stood when the player last looked for opponents:
    -- so that the team a screen showed is the team that fights, whatever the player changes afterwards.
    local function scout(kind)
        local S, today = api.save(), os.date("%Y%m%d")
        if not S.scout or api.newDay(S.scout.day, today) then
            local kept = {}
            for key, seen in pairs(S.scout and S.scout.teams or {}) do
                if tostring(key):find("^series") then kept[key] = seen end          -- an Arena series can last over midnight
            end
            S.scout = { day = today, teams = kept }
        end
        local key = tostring(kind)
        local seen = S.scout.teams[key]
        if not seen then
            local f = S.formations[kind]
            if not f or not tostring(f.heroListStr):find("%d") then f = S.formations[100] end
            seen = {}
            for id in tostring(f and f.heroListStr or ""):gmatch("(%d+),%d+") do
                local h = S.heroes[tonumber(id)]
                local r = h and api.heroRecord(h)
                if r then
                    local camp = "c" .. cfg("BaseHero", h.baseId).camp
                    seen[camp] = (seen[camp] or 0) + math.max(tonumber(r.atk) or 0, 1)
                end
            end
            S.scout.teams[key] = seen
            api.markDirty()
        end
        return seen
    end
    -- What the opponent of an Arena series knows when it makes its team number n: for the first what every opponent knows,
    -- for a later one the player's team of the round that is starting now. botTeams and botFormation take the name as a kind.
    function api.seriesScout(n)
        local known, teams = scout(FORMATION_LOG_TYPE.Attack), api.save().scout.teams
        if n == 1 then
            for key in pairs(teams) do if key:find("^series") then teams[key] = nil end end
            teams.series1 = api.copy(known)
        else
            teams["series" .. n] = nil
            scout("series" .. n)
        end
        api.markDirty()
    end
    -- the player asks for new opponents: they look at these teams again
    function api.rescout(kinds)
        local S = api.save()
        for _, kind in ipairs(S.scout and kinds or {}) do S.scout.teams[tostring(kind)] = nil end
        highest[table.concat(kinds, "-")] = nil
    end

    -- the factions, the one that answers such a team best first
    local function answers(seen, roll)
        local list = {}
        for camp = 1, 6 do
            local score = 0
            for other = 1, 6 do
                local weight = seen["c" .. other] or 0
                if BEATS[camp] == other then score = score + weight end
                if BEATS[other] == camp then score = score - weight end
            end
            list[camp] = { camp = camp, score = score, tie = roll() + (camp == 6 and 1 or 0) }     -- the sixth has no SSS+
        end
        table.sort(list, function(a, b)
            if a.score ~= b.score then return a.score > b.score end
            return a.tie < b.tie
        end)
        local out, score = {}, {}
        for i, one in ipairs(list) do out[i], score[one.camp] = one.camp, one.score end
        return out, score
    end

    -- How many heroes of the best, second and third answering faction; the number of the bot picks one of the ways.
    -- Never all of one: a faction has a single SSS+, and the owner allows two in a team.
    local BUILDS = { { 4, 1 }, { 3, 2 }, { 4, 1 }, { 3, 2 }, { 4, 0, 1 }, { 3, 2 }, { 4, 1 }, { 3, 1, 1 } }
    api.BOT_TEAMS = #BUILDS

    ------------------------------------------------------------ heroes and gear
    local SSS, PLUS, MOST_PLUS = 4, 5, 2          -- quality1 of the tables; the owner allows two SSS+ in a team
    local function role(r) return r.profession == 1 and "tank" or r.profession == 4 and "healer" or "other" end

    -- Build 21.4: what a reserve candidate is worth to a rival's five: its stats (attack twice, health a fifth,
    -- defence twice), a little more for an SSS+ hero, more again for the role the five lack and for the side its
    -- temper or its record against the player asks for; a favourite hero breaks a near tie. Deterministic.
    function api.reserveScore(r, ctx)
        local q = tonumber(r.quality1) or 0
        local base = (q >= PLUS and 1.25 or 1) * ((tonumber(r.atk) or 0) * 2 + (tonumber(r.hp) or 0) / 5 + (tonumber(r.def) or 0) * 2 + 1)
        local kind, bonus = role(r), 0
        if kind == "healer" and not ctx.healer then bonus = bonus + 0.45 end
        if kind == "tank" and not ctx.tank then bonus = bonus + 0.25 end
        if kind == "other" and (ctx.others or 0) < 2 then bonus = bonus + 0.30 end
        if ctx.guard and (kind == "healer" or kind == "tank") then bonus = bonus + 0.15 end
        if ctx.push and kind == "other" then bonus = bonus + 0.35 end
        if ctx.favour and ctx.favour > 0 then bonus = bonus + ctx.favour / 100000 end
        return base * (1 + bonus)
    end

    -- heroes of a faction
    local pool
    local function heroes(faction)
        if not pool then
            pool = {}
            local t = ConfigMgr.Get(ConfigData.BaseHero)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and r.officialHero == 1 and r.quality >= 8 and r.quality1 >= SSS and tostring(r.name) ~= "" then
                    pool[r.camp] = pool[r.camp] or {}
                    table.insert(pool[r.camp], r)
                end
            end
        end
        return pool[faction]
    end

    -- whole armour sets by the profession they are made for
    local sets
    local function armour(profession, roll)
        if not sets then
            sets = {}
            local t = ConfigMgr.Get(ConfigData.BaseEquipmentSet)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and r.setType == TOP_SET then
                    sets[r.setId] = sets[r.setId] or { profession = r.profession }
                    table.insert(sets[r.setId], r)
                end
            end
        end
        local fit, any = {}, {}
        for id, set in pairs(sets) do
            any[#any + 1] = id
            if set.profession == profession then fit[#fit + 1] = id end
        end
        local list = #fit > 0 and fit or any
        table.sort(list)
        return sets[list[roll(#list)]] or {}
    end

    local function raisedToy(toyId)
        local star = 0
        while cfg("BaseToyStar", toyId * 100 + star + 1) do star = star + 1 end
        return star, cfg("BaseToyStar", toyId * 100 + star)
    end
    -- the toy made for the hero, else the strongest one anyone can wear
    local toys, spare
    local function toyOf(baseId)
        if not toys then
            toys = {}
            local most = -1
            local t = ConfigMgr.Get(ConfigData.BaseToy)
            for i = 1, t:GetCount() do
                local r = t:GetByIndex(i)
                if r and cfg("BaseToyStar", r.id * 100) then
                    if r.exclusiveHeroId > 0 then toys[r.exclusiveHeroId] = r.id
                    else
                        local _, row = raisedToy(r.id)
                        if row and (row.power or 0) > most then spare, most = r.id, row.power or 0 end
                    end
                end
            end
        end
        return toys[baseId] or spare
    end

    local function skillPower(ids)
        local sum = 0
        for _, id in ipairs(ids) do sum = sum + ((cfg("BaseSkills", id) or {}).power or 0) end
        return sum
    end

    -- the whole set and two watches, raised as the player could raise them; of a few rolls a watch keeps the best skills
    local function gearFor(r, roll)
        local gear = { rune = {}, equip = {}, toy = {} }
        for i, piece in ipairs(armour(r.profession, roll)) do
            local g = { equipId = piece.equipPool, quality = piece.setType, setId = piece.id, setStar = 0, star = 0, starExp = 0 }
            api.maxPiece("rune", g)
            gear.rune[i] = g
        end
        for i = 1, 2 do
            local g = { equipId = TOP_WATCH, quality = 8, place = 4 + i, star = 0, starExp = 0 }
            api.maxPiece("equip", g)
            local most = -1
            for _ = 1, ROLLS do
                local skills = api.rollWatchSkills(g, roll)
                local power = skillPower(skills)
                if power > most then g.skills, most = skills, power end
            end
            gear.equip[i] = g
        end
        local toy = toyOf(r.id)
        if toy then gear.toy[1] = { toyId = toy, star = (raisedToy(toy)) } end
        return gear
    end

    -- What else the player may do with a hero: a specialization, or none, and the armour in the form of another role for
    -- one hero in three. With dice of its own, so the teams stay those they were.
    local function trained(hero, gear)
        local roll = dice(hero.id)
        roll()                                       -- the first throw of a dice follows its seed
        hero.spec = roll(3) - 1
        if roll(3) > 1 then return end
        for _, g in ipairs(gear.rune) do
            local forms = api.reforms(g.setId)
            local form = forms[roll(#forms)]
            g.reforge = form and form.id ~= g.setId and form.id or nil
        end
    end

    -- last ascension and the highest level of it
    local function developed(r)
        local star = r.star
        while star < r.maxStar and cfg("BaseHeroStar", r.id * 100 + star + 1) do star = star + 1 end
        local lv = (cfg("BaseHeroStar", r.id * 100 + star) or {}).maxLv or 1
        while lv > 1 and not HeroModel.GetBaseHeroLevelByIdAndLevel(r.id, lv) do lv = lv - 1 end
        return star, lv
    end

    -- the highest level shown on a hero of the player's main team
    local function topLevel()
        local S, lv = api.save(), 1
        for id in tostring((S.formations[100] or {}).heroListStr or ""):gmatch("(%d+),%d+") do
            local h = S.heroes[tonumber(id)]
            if h then lv = math.max(lv, (api.heroLevel(h)) or h.lv) end
        end
        return lv
    end

    -- Who the opponent brings: heroes with their gear, in the save's own form. used keeps heroes from coming twice,
    -- kind is the team of the player this one answers. own: somebody of the Arena's ladder (Rivals.lua), whose other heroes
    -- are of its own factions, but for one the player beats, and always its favourites.
    local function lineup(botId, team, used, kind, own, spare)
        local number = (botId + team - 1) % #BUILDS + 1
        local roll = dice((botId % 100000) * 10 + team)
        local ranked, score = answers(scout(kind), dice(botId * 31 + team))
        if own then
            local home, rest, theirs = {}, {}, {}
            for _, camp in ipairs(api.rivals.homes(botId)) do theirs[camp] = score[camp] >= 0 end
            if score[ranked[1]] > 0 then theirs[ranked[1]] = true end          -- what beats the player leads, whoever it is
            for _, camp in ipairs(ranked) do table.insert(theirs[camp] and home or rest, camp) end
            ranked = {}
            for _, list in ipairs({ home, rest }) do for _, camp in ipairs(list) do ranked[#ranked + 1] = camp end end
        end
        local picked, plus = {}, 0
        -- one of a faction and, if wanted, of a role; an SSS+ before an SSS while the team may take one
        local function take(faction, wanted, into, pool)
            into, pool = into or picked, pool or used
            local top, fit = -1, {}
            for _, r in ipairs(heroes(faction) or {}) do
                if not pool[r.id] and (not wanted or role(r) == wanted) and not (r.quality1 >= PLUS and plus >= MOST_PLUS) then
                    local score = r.quality1 >= PLUS and 1 or 0
                    if score > top then top, fit = score, { r } elseif score == top then fit[#fit + 1] = r end
                end
            end
            if #fit == 0 then return false end
            local r = fit[roll(#fit)]
            if own then
                for _, other in ipairs(fit) do
                    if api.rivals.favour(botId, other.id) > api.rivals.favour(botId, r.id) then r = other end
                end
            end
            pool[r.id] = true
            if r.quality1 >= PLUS then plus = plus + 1 end
            into[#into + 1] = r
            return true
        end
        local left = {}
        for i, n in ipairs(BUILDS[number]) do left[i] = n end
        -- someone in front and a healer first, from the factions of the build if they have one
        for _, wanted in ipairs({ "tank", "healer" }) do
            local got = false
            for i, n in ipairs(left) do
                if n > 0 and take(ranked[i], wanted) then left[i], got = n - 1, true break end
            end
            for i = 1, 6 do
                if got then break end
                if take(ranked[i], wanted) then
                    got = true
                    for k = #left, 1, -1 do
                        if left[k] > 0 then left[k] = left[k] - 1 break end
                    end
                end
            end
        end
        for i, n in ipairs(left) do
            for _ = 1, n do take(ranked[i], "other") end
        end
        -- a second or third team can find its faction used up
        for _, wanted in ipairs({ "other", false }) do
            for i = 1, 6 do
                while #picked < SIZE and take(ranked[i], wanted or nil) do end
            end
        end
        table.sort(picked, function(a, b)
            if a.firstPosition ~= b.firstPosition then return tostring(a.firstPosition) < tostring(b.firstPosition) end
            return a.id < b.id
        end)
        local shown, out, reserve = topLevel(), {}, nil
        local function entryOf(r, slot)
            local pos = math.min(slot, SIZE)
            local star, lv = developed(r)
            local id = HERO_ID + (botId % 100000) * 100 + team * 10 + slot
            local gear = gearFor(r, roll)
            local at = 0
            for _, part in ipairs({ "rune", "equip", "toy" }) do
                for _, g in ipairs(gear[part]) do
                    at = at + 1
                    g.id, g.heroId, g.count = id * 10 + at, id, 1
                end
            end
            local hero = { id = id, baseId = r.id, star = star, lv = lv, lock = 0 }
            trained(hero, gear)
            return { hero = hero, pos = pos, gear = gear,
                awake = AWAKE, path = roll(2), max = true, shown = math.max(lv, shown) }
        end
        for slot, r in ipairs(picked) do out[slot] = entryOf(r, slot) end
        -- the reserve waits outside the formation: chosen after the five, out of its own rolls, and it marks nothing in
        -- used, so the five heroes, their gear and the bot's other teams stay what they are without it
        -- Build 21.4: the sixth hero is a choice of its own: a legal hero of its factions not already brought, by what
        -- the five lack (healer, tank, a third attacker), more on the side its temper likes and on what the player
        -- did to it: Jaga, and a rival the player has beaten or that saw the player dive its back row, go for a
        -- healer or a tank; Kepung, Terobos and a rival that has been winning for one more attacker. Its favourite
        -- heroes break a tie. No dice of its own: the same rival always gets the same sixth, and the five above stay
        -- what they were.
        if spare then
            local taken = {}
            for id in pairs(used) do taken[id] = true end
            for _, r in ipairs(picked) do taken[r.id] = true end
            local ctx = { tank = false, healer = false, others = 0, guard = false, push = false }
            for _, r in ipairs(picked) do
                if role(r) == "tank" then ctx.tank = true elseif role(r) == "healer" then ctx.healer = true else ctx.others = ctx.others + 1 end
            end
            local plan = own and api.rivals.nature(botId).temper.plan or nil
            local life = own and api.rivals.life(botId) or nil
            ctx.guard, ctx.push = plan == 3, plan == 1 or plan == 2
            if life then
                if life.ml > life.mw or life.dive > 35 then ctx.guard, ctx.push = true, false
                elseif life.mw > life.ml then ctx.guard, ctx.push = false, true end
            end
            local best, bestScore
            for _, faction in ipairs(ranked) do
                for _, r in ipairs(heroes(faction) or {}) do
                    if not taken[r.id] and not (r.quality1 >= PLUS and plus >= MOST_PLUS) then
                        ctx.favour = own and api.rivals.favour(botId, r.id) or 0
                        local score = api.reserveScore(r, ctx)
                        if not bestScore or score > bestScore then best, bestScore = r, score end
                    end
                end
            end
            if best then reserve = entryOf(best, SIZE + 1) end
        end
        return out, reserve
    end

    -- Stats are worked out by the same code as the player's, which looks heroes and gear up in the save. The opponent's
    -- are there only while fn runs; nothing is written in between.
    local function visiting(list, fn)
        local S = api.save()
        api.gearReady()
        local function each(put)
            for _, m in ipairs(list) do
                S.heroes[m.hero.id] = put and m.hero or nil
                if m.awake then
                    api.awaken(m.hero, put and m.awake or nil, m.path)
                    if put and m.max then api.maxPotentials(m.hero) end
                end
                for kind, pieces in pairs(m.gear or {}) do
                    for _, g in ipairs(pieces) do S.gear[kind][g.id] = put and g or nil end
                end
            end
        end
        each(true)
        local good, result = pcall(fn)
        each(false)
        if not good then
            api.olog("opponent's team: " .. tostring(result))
            return
        end
        return result
    end

    -- One fighter for the battle each: its record, extra skills and total of stats. Entries of the list: hero as the save
    -- keeps it, pos, and maybe gear, awake = how often it is awakened, path = on which of the two paths, max = every
    -- potential at its last level, shown = the level its card says.
    function api.fighters(list)
        return visiting(list, function()
            local out = {}
            for _, m in ipairs(list) do
                local r = api.heroRecord(m.hero)
                if r then
                    r.heroLv = m.shown or r.heroLv
                    out[#out + 1] = { hero = m.hero, pos = m.pos, record = r, skills = api.extraSkills(m.hero),
                        total = api.heroTotal(m.hero) }
                end
            end
            return out
        end) or {}
    end

    -- One team each; team i answers the player's team of kinds[i], or the main one. Battle.lua fits them to their
    -- strength. skin and titan: the mecha and the Behemoth the team brings.
    function api.botTeams(botId, gap, count, kinds, own, spare)
        local used, teams = {}, {}
        for team = 1, count or 1 do
            local picked, sixth = lineup(botId, team, used, kinds and kinds[team] or 100, own, spare)
            local list = api.fighters(picked)
            list.skin = MECHA[(botId + team) % #MECHA + 1]
            list.titan = BEHEMOTHS[(botId + team) % #BEHEMOTHS + 1]
            if spare and sixth then list.reserve = api.fighters({ sixth })[1] end
            teams[team] = list
        end
        return teams
    end

    -- The vehicle and the Behemoth an opponent brings to a kind of fight, where the player can bring one too; their
    -- strength is the player's times share.
    function api.rivalExtras(team, fightType, share)
        local out = {}
        local me = api.carrierRecord and RoleSystemOpenModel.CheckSystemOpenByType(106, false, false) and api.carrierRecord()
        local row = team.skin and cfg("BaseCarrierSkin", team.skin)
        if me and (me.atk or 0) > 0 and row then
            local partId = (row.partsId or 0) > 0 and row.partsId or 0
            local fine, heroId = pcall(CarrierModel.GetCarrierSkin_HeroId, team.skin, partId)
            if fine and heroId and cfg("BaseHero", heroId) then
                local record = copy(me)
                record.skinId, record.partId = team.skin, partId
                for _, name in ipairs({ "hp", "atk", "def", "power" }) do
                    record[name] = math.floor((tonumber(me[name]) or 0) * share)
                end
                out.vehicle = { heroId = heroId, record = record }
            end
        end
        if team.titan and api.rivalBehemoth then out.behemoth = api.rivalBehemoth(fightType, team.titan, share) end
        return out
    end

    -- What the game shows when an opponent's card is opened: formation, heroes, Behemoth and vehicle. power: of this
    -- team, roleId: its number in modes that do not use the arena's.
    function api.botFormation(botId, gap, formationType, team, power, roleId, kinds, fightType)
        team = team or 1
        local list, sum = api.botTeams(botId, gap, team, kinds, fightType == BattleType.ENArena)[team], 0
        local whole, ofHeroes = api.wholePower(kinds and kinds[team] or formationType)
        local share = whole > 0 and power / whole or 1
        for _, m in ipairs(list) do sum = sum + (tonumber(m.record.power) or 0) end
        local scale = sum > 0 and whole > 0 and power * ofHeroes / whole / sum or 1
        local heroList, places = {}, {}
        roleId = roleId or -botId
        for i, m in ipairs(list) do
            local r = copy(m.record)
            r.ownerId, r.key = roleId, roleId
            for _, name in ipairs({ "hp", "atk", "def", "power" }) do r[name] = math.floor((tonumber(r[name]) or 0) * scale) end
            heroList[i], places[i] = r, m.hero.id .. "," .. m.pos
        end
        local extras = api.rivalExtras(list, fightType or BattleType.ENArena, share)
        local titan = extras.behemoth and { a = extras.behemoth.id, b = extras.behemoth.star } or {}
        local carriers = { extras.vehicle and extras.vehicle.record or nil }
        return { type = formationType, roleId = roleId, heroListStr = table.concat(places, ";"), carrierListStr = "",
            supportHeroListStr = "", hideHeroStr = "", autoHidePosStr = "", coachListStr = "", leaderPos = 6, shape = 1,
            power = power }, heroList, titan, carriers
    end
end
