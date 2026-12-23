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

    ------------------------------------------------------------ activities
    -- open(): whether it is there at all; red(): whether there is something to collect
    function api.activity(fields)
        fields.open = fields.open or function() return true end
        fields.red = fields.red or function() return false end
        activities[#activities + 1] = fields
        return fields
    end

    local function record(a)
        local one = { subType = 0, entryClassify = "", entryType = 0, sort = a.id, relateId = a.id, reuseRelateId = 0,
            timeType = 1, showBeginTime = 0, showEndTime = NEVER, beginTime = 0, endTime = NEVER, redItem = "",
            paramStr = "", content = "", bannerPic1 = "", bannerPic2 = "", bannerPic3 = "", bannerText1 = "",
            bannerText2 = "", bannerText3 = "", bannerText4 = "", activityButton = "" }
        for key, value in pairs(a) do
            if key == "endTime" and type(value) == "function" then value = value() end
            if type(value) ~= "function" then one[key] = value end
        end
        return one
    end

    local function redDots()
        local list = {}
        for _, a in ipairs(activities) do
            if a.open() then list[#list + 1] = { id = a.id, value = a.red() and 1 or 0, classify = 0 } end
        end
        return list
    end

    function H.ProtoID_ActivityInfoList()
        local list = {}
        for _, a in ipairs(activities) do
            if a.open() then list[#list + 1] = record(a) end
        end
        ok("ProtoID_ActivityInfoList", { activities = list, redDotInfos = redDots(), activityEntryTypeList = {},
            conditionChangeList = {}, activitytargettype = {}, baseLangType = {} })
    end

    function api.pushRed() ok("ProtoID_UpdateActivityRed", { redDotInfos = redDots() }) end
    function H.ProtoID_ActivityOnClick() ok("ProtoID_ActivityOnClick", {}) end

    -- at every login: a change of language loads the tables again
    api.onEnterGame[#api.onEnterGame + 1] = function()
        for id, row in pairs(gifts) do api.addRow("BaseGift", id, row) end
    end
end
