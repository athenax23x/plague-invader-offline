-- Titan Core: one button throws away the purple cores that give nothing. The strongest core of each kind on the
-- board is in effect and stays, and so does every core of a better colour.
PHONE = true
dofile("lib.lua")
ENDLESS_TIMERS = true
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.readSystems = { [1000] = true, [1600] = true }
end)
frames(60)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local H, cfg = Api.H, Api.cfg
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function trouble()
    local list = {}
    for _, line in ipairs(LOGS) do
        if line:find("ERROR in") or line:find("lua error") or line:find("window .- failed") then list[#list + 1] = line:sub(1, 200) end
    end
    return table.concat(list, "; ")
end

-- a board and a bag with cores of every colour
for _ = 1, 40 do
    Api.grant({ { a = cfg("BaseRecruit", 30010101).coinType, b = cfg("BaseRecruit", 30010101).coinNum } })
    H.ProtoID_TitanCorePrizeDraw({})
end
frames(5)
local function purple(c) return cfg("BaseCoreType", c.type).quality == 6 end
-- one purple core goes to the bag
for _, c in pairs(S.nuclear.cores) do
    if purple(c) then H.ProtoID_TitanCorePutBag({ id = c.id }) break end
end
frames(5)
local function inEffect()
    local best = {}
    for _, c in pairs(S.nuclear.cores) do
        if c.position == 0 and (not best[c.type] or c.lv > best[c.type].lv) then best[c.type] = c end
    end
    local out = {}
    for _, c in pairs(best) do out[c.id] = true end
    return out
end
local kept, spare, others, bag = inEffect(), {}, {}, 0
for id, c in pairs(S.nuclear.cores) do
    if purple(c) and not kept[id] then
        spare[#spare + 1] = id
        if c.position == 1 then bag = bag + 1 end
    else
        others[id] = true
    end
end
check("there are purple cores to throw away, one of them in the bag (" .. #spare .. ")", #spare >= 3 and bag >= 1, #spare .. "/" .. bag)

H.ProtoID_GetTitanCoreInfo()
frames(5)
UIWindManage.ShowWind("WndCarrierNuclear")
frames(30)
local window = UIWindManage.GetWind("WndCarrierNuclear")
local good, button = pcall(function() return window.offlineDrop end)
check("the Titan Core page has the button", good and button and button.title == "Buang Ungu", good and button and button.title)

if good and button then
    local shownCore = spare[1]
    if S.nuclear.cores[shownCore].position ~= 0 then
        for _, id in ipairs(spare) do if S.nuclear.cores[id].position == 0 then shownCore = id break end end
    end
    check("the core is drawn before", window.nuclearItems[shownCore] ~= nil, shownCore)
    local tip, ask = UIModel.ShowCommonTip
    UIModel.ShowCommonTip = function(data) ask = data end
    PhoneFire(button, "onClick")
    UIModel.ShowCommonTip = tip
    check("it asks first, with the number", ask and ask.des:find(tostring(#spare), 1, true) ~= nil, ask and ask.des)
    check("nothing is gone before the answer", S.nuclear.cores[spare[1]] ~= nil, "gone")
    if ask then ask.sureFun() frames(30) end

    local left, lost = 0, 0
    for _, id in ipairs(spare) do if S.nuclear.cores[id] then left = left + 1 end end
    for id in pairs(others) do if not S.nuclear.cores[id] then lost = lost + 1 end end
    check("the spare purple cores are gone", left == 0, left)
    check("cores in effect and better colours stay", lost == 0, lost)
    local held = 0
    for _, pos in ipairs({ 0, 1 }) do
        for _, cell in ipairs(S.nuclear[pos]) do
            if cell.state == 2 and not S.nuclear.cores[cell.coreId] then held = held + 1 end
        end
    end
    check("their places are free again", held == 0, held)
    check("the page no longer draws them", window.nuclearItems[shownCore] == nil, shownCore)
    local data = DataMgr.Get(CarrierNuclearData)
    check("nor does the game keep them", data:GetCoreInfoByPositionTypeAndId(0, shownCore) == nil, shownCore)

    ask = nil
    UIModel.ShowCommonTip = function(d) ask = d end
    PhoneFire(button, "onClick")
    UIModel.ShowCommonTip = tip
    check("with none left it does not ask", ask == nil, ask and ask.des)
end
check("no script error", trouble() == "", trouble())
report("core_discard")
