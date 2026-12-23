-- AFK pays gear, hero shards, chips and gene potions in fragments. The claim must hand out the whole items the AFK
-- window promises: gear from AFK is what the "Synthesize Gear" quest (17) at 3-3 is done with.
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel, S.items = 3, 3, 24, {} end)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local ITEMS = ConfigMgr.Get(ConfigData.BaseItem)
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local pages, shown = live(), nil
local plain = BagModel.OnShowReward
BagModel.OnShowReward = function(k, list, ...) shown = list return plain(k, list, ...) end
local function answered(list) shown = BagModel.ChangeToRewardEntityList(list) end
WindEvent.AddListener(HandlerHang.WND_EVENT_CHAPTER_REWARD, answered)
WindEvent.AddListener(HandlerHang.WND_EVENT_CHAPTER_QUICKLY, answered)
-- seconds: AFK time to collect; nil = quick AFK; press: another way to ask for it
local function claim(name, seconds, press)
    shown = nil
    step(name, function()
        if seconds then S.hangBegin = os.time() - seconds end
        if press then return press() end
        HandlerServer.SendClientCall(seconds and netEventIDs.ProtoID_ChapterReward or netEventIDs.ProtoID_ChapterQuickly)
    end, 5)
    local got = {}
    for _, e in ipairs(shown or {}) do got[e:BaseId()] = (got[e:BaseId()] or 0) + e:Num() end
    return got
end
local function isFragment(id) local base = ITEMS:GetById(id) return base ~= nil and base.type == ITEM_TYPE.Chapter_Chip end
local function fragments(list) for id in pairs(list) do if isFragment(id) then return id end end end
-- fragments in the bag that would make one more whole item
local function unused()
    for id, n in pairs(S.items) do if isFragment(id) and n >= ITEMS:GetById(id).synthesisCount then return id .. " x" .. n end end
end
local function gear()
    local n, best = 0, 0
    for _, g in pairs(S.gear.rune) do n, best = n + (g.count or 1), math.max(best, g.count or 1) end
    return n, best
end
-- what the window of the game promises for the same time
local function promised(seconds)
    S.hangBegin = os.time() - seconds
    step("ask for the state", function() HandlerServer.SendClientCall(netEventIDs.ProtoID_EnterGame) end, 5)
    ChapterModel.tbHangUpTime = { { chapter = S.chapter.curChapter, floor = S.chapter.curFloor } }
    local list = {}
    for _, r in ipairs(ChapterModel.CalculateHangUpReward()) do list[r.a] = (list[r.a] or 0) + r.b end
    return list
end

local HOURS12 = 12 * 3600
local want, before = promised(HOURS12), gear()
open("WndHangUp")
local got = claim("claim 12 h", HOURS12, function() pages.WndHangUp:OnGetRewardClick() end)
local missing, kinds = {}, 0
for id, n in pairs(want) do
    if not Api.isCurrency(id) and n >= 1 then
        kinds = kinds + 1
        if (got[id] or 0) ~= math.floor(n) then missing[#missing + 1] = id .. " " .. (got[id] or 0) .. "/" .. math.floor(n) end
    end
end
check("the window promises whole items", kinds >= 4, kinds)
check("the claim gives all of them", #missing == 0, table.concat(missing, ", "))
check("no fragments among the rewards", not fragments(got), fragments(got))
check("no whole item is left in fragments", not unused(), unused())
local n, best = gear()
check("gear arrived", n > before, before .. " -> " .. n)
check("three of a kind for quest 17", best >= 3, best)

-- the rest is kept: many short claims give as much as a long one
S.items = {}
local PACKAGE, base = 30030, nil
for i = 1, ITEMS:GetCount() do
    local row = ITEMS:GetByIndex(i)
    if row and row.type == ITEM_TYPE.Chapter_Chip and row.synthesisItem == PACKAGE then base = row break end
end
local each, pieces = 0, 0
for _, r in ipairs(Api.afkRewards(3600)) do if r.a == base.id then each = r.b end end
for i = 1, 12 do pieces = pieces + (claim("hour " .. i, 3600)[PACKAGE] or 0) end
check("twelve claims of an hour", pieces == math.floor(12 * each / base.synthesisCount) and pieces > 0, pieces)
check("the rest stays", (S.items[base.id] or 0) == 12 * each % base.synthesisCount, S.items[base.id])

-- quick AFK, and the pile an older save has gathered
S.items = { [base.id] = base.synthesisCount * 7 + 5 }
local quick = claim("quick AFK")
check("the old pile is turned into gear", (quick[PACKAGE] or 0) >= 7, quick[PACKAGE])
check("nothing is paid twice", (claim("claimed again at once", 0)[PACKAGE] or 0) == 0, shown and #shown)
check("no whole item is left", not unused(), unused())
S.items = { [base.id] = base.synthesisCount - 1 }
local none = claim("one short", 0)
check("one fragment short gives nothing", not none[PACKAGE] and S.items[base.id] == base.synthesisCount - 1, S.items[base.id])
-- AFK tickets (10021 1 h ... 10026 24 h) pay in the same fragments and must hand out whole items just the same
local CHIP = 30004
local chip = ITEMS:GetById(CHIP)
local WHOLE, NEED = chip.synthesisItem, chip.synthesisCount
local function hourly() for _, r in ipairs(Api.afkRewards(3600)) do if r.a == CHIP then return r.b end end end
-- code: nil = no answer; ids: what the answer lists, before the game turns it into cards
local function ticket(name, id, count, chips, gearChips)
    S.items = { [id] = count, [CHIP] = chips, [base.id] = gearChips }
    local code, ids = nil, {}
    local function listen(c, result)
        code = c
        for _, r in ipairs(result.rewardList or {}) do ids[r.a] = (ids[r.a] or 0) + r.b end
    end
    Event.AddListener("ProtoID_UseItemGift", listen)
    step(name, function() HandlerBag.SendUseGift(10000000 + id, count) end, 5)
    Event.RemoveListener("ProtoID_UseItemGift", listen)
    return code, ids
end
local function paid(name, id, count, chips, total)
    local code, ids = ticket(name, id, count, chips)
    local whole, rest = math.floor(total / NEED), total % NEED
    check(name .. ": answered and used up", code == 1 and (S.items[id] or 0) == 0, tostring(code) .. ", left " .. tostring(S.items[id]))
    check(name .. ": no fragments among the rewards", not fragments(ids), fragments(ids))
    check(name .. ": whole items", (ids[WHOLE] or 0) == whole, tostring(ids[WHOLE]) .. "/" .. whole)
    check(name .. ": the exact rest stays", (S.items[CHIP] or 0) == rest, tostring(S.items[CHIP]) .. "/" .. rest)
    return ids
end
check("the stage pays these fragments", (hourly() or 0) >= NEED, hourly())
check("their whole item never runs out", Api.isCurrency(WHOLE) and BagModel.GetHaveNum(WHOLE) == Api.BIG, BagModel.GetHaveNum(WHOLE))
for _, t in ipairs({ { 10021, 1 }, { 10022, 2 }, { 10023, 6 }, { 10024, 8 }, { 10025, 12 }, { 10026, 24 } }) do
    paid("ticket of " .. t[2] .. " h", t[1], 1, nil, t[2] * hourly())
end
paid("three tickets at once", 10021, 3, nil, 3 * hourly())
paid("a ticket on top of a rest", 10021, 1, NEED - 1, NEED - 1 + hourly())
-- gear fragments left over by an older build turn into gear along with it, and that gear arrives
local had = gear()
local _, both = ticket("a ticket and an old pile", 10021, 1, nil, base.synthesisCount * 2 + 5)
check("the pile is listed as gear", both[PACKAGE] == 2 and not fragments(both), both[PACKAGE])
check("the gear arrived", gear() == had + 2 and S.items[base.id] == 5, gear() - had .. ", " .. tostring(S.items[base.id]))
-- a rate too low for a whole item: the ticket is used, the fragments wait in the bag and later ones complete them
local plainRewards = Api.afkRewards
Api.afkRewards = function() return { { a = CHIP, b = 7 } } end
local little = paid("a ticket for a few fragments", 10021, 1, nil, 7)
check("nothing to show for them yet", next(little) == nil, next(little))
paid("one fragment short", 10021, 1, NEED - 8, NEED - 1)
paid("the last fragments", 10021, 1, NEED - 7, NEED)
Api.afkRewards = plainRewards
local code = ticket("no ticket left", 10021, 0, 5)
check("a missing ticket gives nothing", code ~= 1 and S.items[CHIP] == 5, tostring(code) .. ", " .. tostring(S.items[CHIP]))
report("afk_fragments")
