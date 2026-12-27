-- The people of the ordinary Arena's ladder. Who somebody is follows from the number alone: temper, hours, favourite
-- factions and heroes, talent. What somebody has been through is kept: the 500 at the top fight each other while the
-- player is away, learn from it, copy who beats them and have scores to settle; further down only those the player has
-- met are remembered. They know what everybody can see: teams that fought, results, and what heroes did in a fight.
return function(api)
    local ACTIVE, MET = 500, 60            -- how many live on their own; how many others are remembered
    local HOUR, LONGEST = 3600, 48         -- the time they missed is made up for by the hour, two days at the most
    local FIGHTS, NEWS, DAYS = 5, 40, 14   -- what is kept of a rival's fights, of the news, of who was first
    local PATIENT = 5 * 24                 -- hours a rematch is wanted
    local cfg = api.cfg

    -- plan: what somebody likes to do in a fight (Commander.lua). react: seconds until a decision is carried out. slip: how
    -- often it is a bad one. copy: how readily others are imitated
    local PLANS = { "Kepung", "Terobos", "Jaga", "Sabar" }
    local BEST = { 3, 1, 2, 1 }            -- plan i does well against plan BEST[i]
    local TEMPERS = {
        { name = "Pemburu", plan = 1, react = 0.9, slip = 0.12, copy = 0.3 },
        { name = "Penyerbu", plan = 2, react = 0.8, slip = 0.18, copy = 0.2 },
        { name = "Penjaga", plan = 3, react = 1.2, slip = 0.08, copy = 0.3 },
        { name = "Penyabar", plan = 4, react = 1.5, slip = 0.05, copy = 0.2 },
        { name = "Peniru", react = 1.1, slip = 0.12, copy = 0.9 },
        { name = "Ahli Strategi", react = 1.3, slip = 0.04, copy = 0.5 },
    }
    local HOURS = { { 7, "pagi" }, { 13, "siang" }, { 20, "malam" }, { 1, "tengah malam" } }
    local BEATEN = { [1] = 3, [2] = 1, [3] = 2, [4] = 5, [5] = 4 }          -- the faction that beats this one

    local rivals = { PLANS = PLANS, ACTIVE = ACTIVE }
    api.rivals = rivals
    local dice = api.dice

    ---------------------------------------------------------------- who somebody is
    local born = {}
    function rivals.nature(id)
        local n = born[id]
        if n then return n end
        local roll = dice(id * 17 + 5)
        roll()
        n = { temper = TEMPERS[roll(#TEMPERS)], hours = HOURS[roll(#HOURS)], homes = {}, seed = roll(1000) }
        -- two of the three factions that beat each other in a circle, and one of the other two
        local out = roll(3)
        for camp = 1, 3 do if camp ~= out then n.homes[#n.homes + 1] = camp end end
        n.homes[3] = 3 + roll(2)
        n.talent = 100 - 12 * math.log(id + 6) + roll() * 8 - 4
        n.ceiling = roll(9) - 1
        -- a past from before this ladder was kept
        n.fought = 60 + roll(400)
        n.won = math.floor(n.fought * math.max(math.min(0.3 + n.talent / 250, 0.75), 0.25))
        born[id] = n
        return n
    end
    -- the heroes of a faction somebody likes best come first, always the same ones
    function rivals.favour(id, heroId) return (id * 7919 + heroId * 104729) % 9973 end

    ---------------------------------------------------------------- what somebody has been through
    -- w, l: fights here; streak: won in a row, below 0 lost; form: how it goes lately; grow: what training gave; best: the
    -- best place; extra: a faction taken up later; foe, fw, fl: the one there is a score to settle with; p1-p4: what the
    -- plans were worth; mw, ml, met, again, dive: against the player: won, lost, when, wants a rematch, how much the
    -- player's fighters go for the back row
    local FIELDS = { "w", "l", "streak", "form", "grow", "best", "extra", "foe", "fw", "fl", "p1", "p2", "p3", "p4", "mw", "ml", "met", "again", "dive" }
    local cache, owner = {}, nil
    local function store()
        local S = api.save()
        if type(S.rivals) ~= "table" then S.rivals = {} end
        local s = S.rivals
        for _, name in ipairs({ "list", "news", "tops" }) do if type(s[name]) ~= "table" then s[name] = {} end end
        if owner ~= s then owner, cache = s, {} end
        return s
    end
    -- as one line each: the whole save is written again after every change
    local function read(text)
        local r, at = { fights = {} }, 0
        local numbers, fights = tostring(text or ""):match("^([^|]*)|?(.*)$")
        for value in (numbers .. ","):gmatch("([^,]*),") do
            at = at + 1
            if FIELDS[at] then r[FIELDS[at]] = math.floor(tonumber(value) or 0) end
        end
        for _, name in ipairs(FIELDS) do r[name] = r[name] or 0 end
        for hour, foe, won, change in fights:gmatch("(%d+):(%d+):(%d):(-?%d+)") do
            r.fights[#r.fights + 1] = { tonumber(hour), tonumber(foe), tonumber(won), tonumber(change) }
        end
        return r
    end
    local function write(r)
        local numbers, fights = {}, {}
        for i, name in ipairs(FIELDS) do numbers[i] = string.format("%d", r[name]) end
        for i, f in ipairs(r.fights) do fights[i] = string.format("%d:%d:%d:%d", f[1], f[2], f[3], f[4]) end
        return table.concat(numbers, ",") .. "|" .. table.concat(fights, ";")
    end
    -- of somebody nobody ever met: an empty one, which is not kept
    function rivals.life(id)
        local s = store()
        if not cache[id] then cache[id] = read(s.list["r" .. id]) end
        return cache[id]
    end
    local function keep(id) store().list["r" .. id] = write(rivals.life(id)) end

    local function clamp(value, low, high) return math.max(math.min(value, high), low) end
    -- a part of what an opponent may have more than the player, for good or bad days and for training; Arena.lua keeps it
    -- inside the owner's bounds
    function rivals.edge(id)
        local r = rivals.life(id)
        return (r.form + r.grow - 4) / 100
    end
    function rivals.homes(id)
        local homes, extra = api.copy(rivals.nature(id).homes), rivals.life(id).extra
        if extra > 0 then homes[#homes + 1] = extra end
        return homes
    end
    local function has(id, camp)
        for _, home in ipairs(rivals.homes(id)) do if home == camp then return true end end
        return false
    end
    -- The plan somebody goes into a fight with: what is liked, what was worth it, what is known about the other one.
    -- shy: plans that failed in this series
    function rivals.plan(id, roll, shy)
        local nature, r = rivals.nature(id), rivals.life(id)
        local best, most
        for i = 1, #PLANS do
            local worth = r["p" .. i] / 10 + (nature.temper.plan == i and 0.5 or 0) + (i == 3 and r.dive > 35 and 0.5 or 0)
                - (shy and shy[i] or 0) + (roll and roll() * 0.5 or 0)
            if not most or worth > most then best, most = i, worth end
        end
        return best
    end

    local function news(hour, kind, a, b, x)
        local list = store().news
        table.insert(list, 1, string.format("%d;%s;%d;%d;%d", hour, kind, a, b or 0, x or 0))
        while #list > NEWS do table.remove(list) end
        store().unread = (store().unread or 0) + 1
    end
    -- takes up a faction it has not, in place of the one before
    local function adopt(id, camp, hour, from)
        if camp < 1 or camp > 5 or has(id, camp) then return false end
        rivals.life(id).extra = camp
        if hour then news(hour, "learn", id, from, camp) end
        return true
    end

    ---------------------------------------------------------------- the ladder without the player
    local function record(id, hour, foe, won, change)
        local r = rivals.life(id)
        r[won and "w" or "l"] = r[won and "w" or "l"] + 1
        r.streak = won and math.max(r.streak, 0) + 1 or math.min(r.streak, 0) - 1
        r.form = clamp(r.form + (won and 2 or -2), -10, 10)
        table.insert(r.fights, 1, { hour, foe, won and 1 or 0, change })
        r.fights[FIGHTS + 1] = nil
        return r
    end
    -- one of them challenges another; at: their places
    local function fight(a, b, at, hour, roll)
        local na, nb, ra, rb = rivals.nature(a), rivals.nature(b), rivals.life(a), rivals.life(b)
        local pa, pb = rivals.plan(a, roll), rivals.plan(b, roll)
        local ahead = na.talent + ra.form + ra.grow - nb.talent - rb.form - rb.grow
        if BEST[pa] == pb then ahead = ahead + 3 elseif BEST[pb] == pa then ahead = ahead - 3 end
        for _, camp in ipairs(rivals.homes(a)) do if has(b, BEATEN[camp]) then ahead = ahead - 1 end end
        for _, camp in ipairs(rivals.homes(b)) do if has(a, BEATEN[camp]) then ahead = ahead + 1 end end
        local won = roll() < 1 / (1 + math.exp(-ahead / 6))
        local from, to = at[a], at[b]
        local change = won and from > to and from - to or 0
        record(a, hour, b, won, change)
        record(b, hour, a, not won, change)
        local winner, loser = won and a or b, won and b or a
        local rw, rl, plan = rivals.life(winner), rivals.life(loser), won and pa or pb
        local used = won and pb or pa
        rw["p" .. plan] = clamp(rw["p" .. plan] + 1, -10, 10)
        rl["p" .. used] = clamp(rl["p" .. used] - 1, -10, 10)
        -- a score to settle: the same two again and again
        if rl.foe == winner then rl.fl = rl.fl + 1 elseif rl.fw + rl.fl < 3 or roll(4) == 1 then rl.foe, rl.fw, rl.fl = winner, 0, 1 end
        if rw.foe == loser then rw.fw = rw.fw + 1 end
        if rl.foe == winner and rl.fw + rl.fl == 5 and at[winner] <= 100 then news(hour, "feud", loser, winner, rl.fw) end
        local temper = rivals.nature(loser).temper
        if roll() < temper.copy * 0.5 then rl["p" .. plan] = clamp(rl["p" .. plan] + 2, -10, 10) end
        if rl.streak <= -3 and roll() < temper.copy * 0.3 then
            -- copies who beats it, or takes what beats that one
            local camp = rivals.nature(winner).homes[roll(3)]
            adopt(loser, roll() < temper.copy and camp or BEATEN[camp], to <= 50 and hour or nil, winner)
        end
        if rw.streak == 8 and at[winner] <= 100 then news(hour, "streak", winner, 0, 8) end
        if change > 0 then
            api.ladder.swap(from, to)
            at[a], at[b] = to, from
            if ra.best == 0 or to < ra.best then ra.best = to end
            if to <= 10 then news(hour, "climb", a, b, to) end
        end
    end
    local function anHour(hour, holder, at)
        local roll, clock = dice(hour), tonumber(os.date("%H", hour * HOUR))
        roll()
        if clock == 0 or #store().tops == 0 then
            local first = api.ladder.rank() == 1 and 0 or holder[1]
            table.insert(store().tops, 1, os.date("%d/%m", hour * HOUR) .. ";" .. first)
            store().tops[DAYS + 1] = nil
        end
        for place = ACTIVE, 2, -1 do
            local id = holder[place]
            if id then
                local nature, r = rivals.nature(id), rivals.life(id)
                local far = math.abs(clock - nature.hours[1])
                local awake = math.min(far, 24 - far) <= 3
                if r.form ~= 0 and roll(12) == 1 then r.form = r.form - (r.form > 0 and 1 or -1) end
                if awake and r.grow < nature.ceiling and roll(60) == 1 then r.grow = r.grow + 1 end
                if roll() < (awake and 0.4 or 0.02) then
                    -- the one there is a score to settle with if near enough, else somebody a little above
                    local target = place - roll(2 + math.floor(place * 0.12))
                    local score = r.foe > 0 and at[r.foe]
                    if score and score < place and score >= place * 0.7 - 5 and roll(2) == 1 then target = score end
                    local other = holder[target]
                    if other then
                        fight(id, other, at, hour, roll)
                        holder[at[id]], holder[at[other]] = id, other
                    end
                end
            end
        end
    end
    local function ladder()
        local holder, at, own = {}, {}, api.ladder.rank()
        for place = 1, ACTIVE do
            if place ~= own then
                holder[place] = api.ladder.who(place)
                at[holder[place]] = place
            end
        end
        return holder, at
    end
    -- what happened since the last look. Not while the player has a fight or a series going: the opponent stays where it is
    function rivals.catchUp()
        if api.ladder.busy() then return false end
        local s, now = store(), math.floor(os.time() / HOUR)
        local last = tonumber(s.hour)
        if last == now then return false end
        if not last then last = now - LONGEST / 2 end          -- the first time: a day, so that there is something to tell
        s.hour = now                                           -- also when the clock was set back
        if last > now then api.markDirty() return false end
        local holder, at = ladder()
        for hour = math.max(last, now - LONGEST) + 1, now do anHour(hour, holder, at) end
        -- who fell out of the top is forgotten, but for those the player has met
        local list, known = {}, {}
        for id, r in pairs(cache) do
            if at[id] then list["r" .. id] = write(r) elseif r.met > 0 then known[#known + 1] = id end
        end
        for key, text in pairs(s.list) do
            local id = tonumber(key:sub(2))
            if id and not cache[id] then
                if at[id] then list[key] = text elseif rivals.life(id).met > 0 then known[#known + 1] = id end
            end
        end
        table.sort(known, function(a, b)
            local x, y = cache[a].met, cache[b].met
            if x ~= y then return x > y end
            return a < b
        end)
        for i = 1, math.min(#known, MET) do list["r" .. known[i]] = write(cache[known[i]]) end
        s.list = list
        api.markDirty()
        return true
    end

    ---------------------------------------------------------------- the player
    -- After a fight or a whole series: won = the player did. main: the faction most of the player's team had, as everybody
    -- saw it. seen: what the fight showed, nil when it was skipped
    function rivals.met(id, won, main, seen)
        local hour = math.floor(os.time() / HOUR)
        local roll = dice(id * 31 + hour)
        roll()
        local temper = rivals.nature(id).temper
        local r = record(id, hour, 0, not won, 0)
        r.met = hour
        r[won and "ml" or "mw"] = r[won and "ml" or "mw"] + 1
        if seen then
            r["p" .. seen.plan] = clamp(r["p" .. seen.plan] + (won and -2 or 2), -10, 10)
            r.dive = math.floor((r.ml + r.mw > 1 and r.dive or seen.dive) * 0.5 + seen.dive * 0.5 + 0.5)
        end
        r.again = won and roll() < 0.7 and 1 or 0
        if won then
            if r.again == 1 then news(hour, "again", id, 0, 0) end
            if main and roll() < 0.7 then adopt(id, roll() < temper.copy * 0.6 and main or BEATEN[main] or 0, hour, 0) end
        end
        keep(id)
        api.markDirty()
    end
    -- the place of somebody near who wants to meet the player again
    function rivals.rematch(rank)
        local hour, best, when = math.floor(os.time() / HOUR), nil, 0
        for key in pairs(store().list) do
            local id = tonumber(key:sub(2))
            local r = id and rivals.life(id)
            if r and r.again == 1 and hour - r.met < PATIENT and r.met * 10000 + id > when then
                local place = api.ladder.find(id)
                if place ~= rank and place >= rank * 0.5 - 5 and place <= rank * 1.4 + 10 then best, when = place, r.met * 10000 + id end
            end
        end
        return best
    end
    function rivals.wantsRematch(id)
        local r = rivals.life(id)
        return r.again == 1 and math.floor(os.time() / HOUR) - r.met < PATIENT
    end

    ---------------------------------------------------------------- what the screens tell
    local function name(id) return id == 0 and "kamu" or api.robotName(id) end
    local function campName(camp) return HeroModel.GetHeroCampName(camp) end
    local TEXT = {
        climb = function(a, b, x) return name(a) .. " rebut peringkat " .. x .. " dari " .. name(b) end,
        streak = function(a, _, x) return name(a) .. " menang " .. x .. " kali beruntun" end,
        feud = function(a, b, x) return name(a) .. " vs " .. name(b) .. " makin panas, skor " .. x .. "-" .. 5 - x end,
        learn = function(a, b, x) return name(a) .. " mulai pakai hero " .. campName(x) .. " setelah kalah dari " .. name(b) end,
        again = function(a) return name(a) .. " minta rematch lawan kamu" end,
    }
    -- the latest first; id: only those about one rival
    function rivals.news(id, most)
        local out = {}
        for _, line in ipairs(store().news) do
            local hour, kind, a, b, x = tostring(line):match("^(%d+);(%a+);(%d+);(%d+);(%d+)$")
            a, b = tonumber(a), tonumber(b)
            if TEXT[kind] and (not id or a == id or b == id) and #out < (most or NEWS) then
                out[#out + 1] = os.date("%d/%m %H:00  ", tonumber(hour) * HOUR) .. TEXT[kind](a, b, tonumber(x))
            end
        end
        return out
    end
    function rivals.unread() return store().unread or 0 end
    function rivals.seen() if store().unread then store().unread = nil api.markDirty() end end
    -- days somebody was first
    local function crowns(id)
        local n = 0
        for _, line in ipairs(store().tops) do if tonumber(tostring(line):match(";(%d+)$")) == id then n = n + 1 end end
        return n
    end
    local function lines(list, none) return #list > 0 and table.concat(list, "\n") or none end

    function rivals.summary(id)
        local n, r = rivals.nature(id), rivals.life(id)
        local fought, won = n.fought + r.w + r.l, n.won + r.w
        return "Gaya: " .. n.temper.name .. ", aktif " .. n.hours[2],
            string.format("Menang %d%% dari %d match", math.floor(won * 100 / fought + 0.5), fought)
    end
    -- pages of the game's notice window: { title, text }
    function rivals.profile(id)
        local n, r, camps = rivals.nature(id), rivals.life(id), {}
        for i, camp in ipairs(rivals.homes(id)) do camps[i] = campName(camp) end
        local place = api.ladder.find(id)
        local best = r.best > 0 and math.min(r.best, place) or place
        local streak = r.streak > 1 and r.streak .. " kali menang beruntun" or r.streak < -1 and -r.streak .. " kali kalah beruntun" or "Belum ada"
        local first, second = rivals.summary(id)
        local score = r.foe > 0 and name(r.foe) .. ", skor " .. r.fw .. "-" .. r.fl or "Belum ada"
        local own = r.mw + r.ml > 0 and "Lawan kamu: menang " .. r.mw .. ", kalah " .. r.ml or "Belum pernah lawan kamu"
        return {
            { "Profil", first .. "\nFaksi andalan: " .. table.concat(camps, ", ") },
            { "Statistik", "Peringkat: " .. place .. "\nPeringkat terbaik: " .. best .. "\n" .. second .. "\nBeruntun: " .. streak
                .. "\nJadi nomor 1: " .. crowns(id) .. " dari " .. #store().tops .. " hari terakhir" },
            { "Rivalitas", "Musuh bebuyutan: " .. score .. "\n" .. own .. (rivals.wantsRematch(id) and "\nMinta rematch!" or "") },
            { "Kabar", lines(rivals.news(id, 8), "Belum ada kabar") },
        }
    end
    function rivals.gazette()
        local feuds, days, own = {}, {}, {}
        for key in pairs(store().list) do
            local id = tonumber(key:sub(2))
            local r = rivals.life(id)
            if r.foe > 0 and r.fw + r.fl >= 3 and r.fw > 0 then feuds[#feuds + 1] = { id, r.fw + r.fl } end
            if r.mw + r.ml > 0 then own[#own + 1] = { id, r.met } end
        end
        local function order(a, b)
            if a[2] ~= b[2] then return a[2] > b[2] end
            return a[1] < b[1]
        end
        table.sort(feuds, order) table.sort(own, order)
        local told, hot = {}, {}
        for _, f in ipairs(feuds) do
            local r = rivals.life(f[1])
            local pair = math.min(f[1], r.foe) .. "-" .. math.max(f[1], r.foe)
            if not told[pair] then told[pair], hot[#hot + 1] = true, name(f[1]) .. " vs " .. name(r.foe) .. "  " .. r.fw .. "-" .. r.fl end
        end
        feuds = hot
        for i, f in ipairs(own) do
            local r = rivals.life(f[1])
            own[i] = "Kamu vs " .. name(f[1]) .. "  " .. r.ml .. "-" .. r.mw .. (rivals.wantsRematch(f[1]) and "  (minta rematch)" or "")
        end
        for _, line in ipairs(store().tops) do
            local day, id = tostring(line):match("^(.*);(%d+)$")
            if id then days[#days + 1] = day .. "  " .. name(tonumber(id)) end
        end
        for _, list in ipairs({ feuds, own }) do for i = #list, 11, -1 do list[i] = nil end end
        return {
            { "Kabar terbaru", lines(rivals.news(nil, 15), "Belum ada kabar") },
            { "Rivalitas panas", lines(feuds, "Belum ada") },
            { "Kamu dan rival", lines(own, "Kamu belum lawan siapa pun") },
            { "Peringkat 1 tiap hari", lines(days, "Belum ada") },
        }
    end
    -- the last fights as the game's battle report wants them
    function rivals.fights(id)
        local out, me = {}, nil
        for i, f in ipairs(rivals.life(id).fights) do
            local foe = f[2]
            me = me or api.roleRecord()
            local npc = cfg("BaseArenaNpc", foe) or {}
            local power = foe == 0 and me.power or api.ladder.power(foe)
            out[i] = { id = i, lv = foe == 0 and me.level or npc.lv or 1, icon = foe == 0 and me.icon or npc.icon or 0, name = foe == 0 and me.name or name(foe),
                vipLv = 0, headFrame = 0, designation = 0, isWin = f[3] == 1, time = f[1] * HOUR * 1000, score = f[4], scoreChange = f[4], serId = 1,
                isAttack = 1, bfId = 0, roleId = foe == 0 and api.ROLE_ID or -foe, targetId = foe == 0 and api.ROLE_ID or -foe, power = power, arenaPower = power }
        end
        return out
    end
end
