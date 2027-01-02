-- What the game's shop servers sent about activities: one list for every module that sells through an activity,
-- and gifts of our own for them. Nothing here is saved.
return function(api)
    local H, ok = api.H, api.ok
    local NEVER = 4102444800
    local gifts, activities = {}, {}

    ------------------------------------------------------------ gifts
    -- api.gift(id, item, count, item, count, ...): a row for the table BaseGift with up to five items
    function api.gift(id, ...)
        local row, items = { id = id, exId = 0, isSingle = 0 }, { ... }
        for i = 1, 5 do
            local item, count = items[i * 2 - 1] or 0, items[i * 2] or 0
            row["item" .. i], row["minNum" .. i], row["maxNum" .. i] = item, count, count
            row["ratio" .. i] = item > 0 and 10000 or 0
        end
        gifts[id] = row
        return id
    end

    -- the same rows for the windows that want them from the server
    function api.giftRows(ids)
        local list = {}
        for i, id in ipairs(ids) do list[i] = api.copy(gifts[id]) end
        return list
    end

    ------------------------------------------------------------ days, weeks, months
    -- The running "day", "week" (from Monday) or "month": the date it began, to be compared with `<` so that a clock
    -- set back starts no new one, and the second it ends.
    function api.period(kind)
        local t, length = os.date("*t"), 1
        local first = t.day
        if kind == "week" then first, length = t.day - (t.wday + 5) % 7, 7 end
        if kind == "month" then first = 1 end
        local function at(day, month) return os.time({ year = t.year, month = month, day = day, hour = 0 }) end
        return os.date("%Y%m%d", at(first, t.month)), kind == "month" and at(1, t.month + 1) or at(first + length, t.month)
    end

    ------------------------------------------------------------ playing
    -- api.onPlay: functions(points) for what fills up by playing. An action is one point, a battle won is five.
    api.onPlay = {}
    local function played(points)
        for _, fn in ipairs(api.onPlay) do fn(points) end
    end
    api.onEvent[#api.onEvent + 1] = function(_, count) played(math.min(count, 10)) end
    api.onRequest[#api.onRequest + 1] = function(name, p)
        if name == "ProtoID_BattleEnd" and not p.outdated and tonumber(p.pause) ~= 1 and (p.isWin == true or tonumber(p.isWin) == 1) then played(5) end
    end

    ------------------------------------------------------------ activities
    -- open(): whether it is there at all; red(): whether there is something to collect
    function api.activity(fields)
        fields.open = fields.open or function() return true end
        fields.red = fields.red or function() return false end
        activities[#activities + 1] = fields
        return fields
    end

    -- the tabs of the event window: { id, showType, entryName, entryIcon, sort }
    api.entryTypes = {}

    local function record(a)
        local one = { subType = 0, entryClassify = "", entryType = 0, sort = a.id, relateId = a.id, reuseRelateId = 0,
            timeType = 1, showBeginTime = 0, showEndTime = NEVER, beginTime = 0, endTime = NEVER, redItem = "",
            paramStr = "", content = "", bannerPic1 = "", bannerPic2 = "", bannerPic3 = "", bannerText1 = "",
            bannerText2 = "", bannerText3 = "", bannerText4 = "", bannerPic4 = "", itemTextShow = "", activityButton = "" }
        for key, value in pairs(a) do
            if (key == "beginTime" or key == "endTime" or key == "subType" or key == "paramStr") and type(value) == "function" then value = value() end
            if type(value) ~= "function" then one[key] = value end
        end
        if one.showEndTime == 0 then one.showEndTime = one.endTime end          -- shown as long as it runs
        return one
    end

    local function redDots()
        local list = {}
        for _, a in ipairs(activities) do
            if a.open() then list[#list + 1] = { id = a.id, value = a.red() and 1 or 0, classify = 0 } end
        end
        return list
    end

    local sent                                      -- the ids of the last list
    local function openNow()
        local ids = {}
        for _, a in ipairs(activities) do
            if a.open() then ids[#ids + 1] = a.id end
        end
        return table.concat(ids, ",")
    end

    function H.ProtoID_ActivityInfoList()
        local list = {}
        for _, a in ipairs(activities) do
            if a.open() then list[#list + 1] = record(a) end
        end
        sent = openNow()
        ok("ProtoID_ActivityInfoList", { activities = list, redDotInfos = redDots(), activityEntryTypeList = api.entryTypes,
            conditionChangeList = {}, activitytargettype = {}, baseLangType = {} })
    end

    -- the game asks at a login and at midnight only, but a level, a chapter or the Sky Tower opens more of them
    api.onRequest[#api.onRequest + 1] = function()
        if sent and sent ~= openNow() then H.ProtoID_ActivityInfoList() end
    end

    function api.pushRed() ok("ProtoID_UpdateActivityRed", { redDotInfos = redDots() }) end
    function H.ProtoID_ActivityOnClick() ok("ProtoID_ActivityOnClick", {}) end
    function H.ProtoID_ActivityClickButton() ok("ProtoID_ActivityClickButton", {}) end

    -- at every login: a change of language loads the tables again
    api.onEnterGame[#api.onEnterGame + 1] = function()
        for id, row in pairs(gifts) do api.addRow("BaseGift", id, row) end
    end
end
