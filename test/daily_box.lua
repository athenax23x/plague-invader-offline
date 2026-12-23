-- Boxes that pay once a day (Super Weekly Card 40104 and the like): the clock of the phone set back pays nothing early,
-- and a broken id is refused like any unknown one.
dofile("crawl.lua")
-- noon, so that whole days never touch midnight
local plainTime, moved = os.time, 0
os.time = function(t) if t then return plainTime(t) end return plainTime() + moved end
do local t = os.date("*t") moved = os.time({ year = t.year, month = t.month + 1, day = 15, hour = 12 }) - plainTime() end
local function days(n) moved = moved + n * 86400 end
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150 end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. " (" .. tostring(value) .. ")") end
local function use(id)
    local code
    local function listen(c) code = c end
    Event.AddListener("ProtoID_UseRepeatGift", listen)
    step("use", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_UseRepeatGift, "id", id) end, 5)
    Event.RemoveListener("ProtoID_UseRepeatGift", listen)
    return code
end
local ID, DAILY = 10000000, 7

-- every kind of daily box in the game's tables
local kinds, t = {}, ConfigMgr.Get(ConfigData.BaseItem)
for i = 1, t:GetCount() do
    local r = t:GetByIndex(i)
    local row = r and r.type == ITEM_TYPE.Item_Use and r.effectType1 == DAILY and ConfigMgr.Get(ConfigData.BaseRepeatProps):GetById(r.effectValue1)
    if row then kinds[#kinds + 1] = { id = r.id, days = #api.split(row.giftId) } end
end
table.sort(kinds, function(a, b) return a.id < b.id end)
local card = false
for _, k in ipairs(kinds) do card = card or k.id == 40104 and k.days == 7 end
check("the Super Weekly Card is one of them", card, #kinds)

for _, k in ipairs(kinds) do
    S.items[k.id], S.boxes = nil, {}
    api.grant({ { a = k.id, b = 1 } })
    frames(3)
    local function drawn() local box = S.boxes["b" .. k.id] return box and box.drawn or k.days end
    local first = use(ID + k.id)
    local today = drawn()
    local again = use(ID + k.id)
    local early = {}
    for _, back in ipairs({ -1, -2, -6, -30 }) do
        days(back)
        if use(ID + k.id) == 1 or drawn() ~= today then early[#early + 1] = back end
        days(-back)
    end
    check(k.id .. " pays today, once", first == 1 and again ~= 1, tostring(first) .. " " .. tostring(again))
    check(k.id .. " pays nothing with the clock set back", #early == 0 and drawn() == today, table.concat(early, " "))
    -- the days that really come still pay
    local paid = true
    for _ = 1, 400 do
        if not S.boxes["b" .. k.id] then break end
        days(1)
        local before = drawn()
        if use(ID + k.id) ~= 1 or drawn() ~= before + 1 then paid = false end
    end
    check(k.id .. " is used up in the end", paid and not S.items[k.id] and not S.boxes["b" .. k.id], S.items[k.id])
end

-- broken ids; a request that breaks its handler is answered with 0 as well, so the log decides
local function broken()
    local f, n = io.open("data/offline_log.txt"), 0
    for line in f:lines() do if line:find("handler ProtoID_UseRepeatGift failed", 1, true) then n = n + 1 end end
    f:close()
    return n
end
api.grant({ { a = 40104, b = 1 } })
local before = S.items[40104]
local list = { 0 / 0, 1 / 0, -1 / 0, -1, 0, ID, ID + 40104.5, "x", "nan", {}, true }
for i, id in ipairs(list) do
    local was, code = broken(), use(id)
    check("broken id " .. i .. " is refused", code ~= nil and code ~= 1 and broken() == was, code)
end
check("without an id too", (function() local c = use(nil) return c ~= nil and c ~= 1 end)(), "")
check("the box is untouched", S.items[40104] == before and S.boxes.b40104.drawn == 0, S.boxes.b40104.drawn)
check("a good id still works", use(ID + 40104) == 1, S.boxes.b40104.drawn)
report("daily_box")
