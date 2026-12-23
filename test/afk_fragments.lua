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
report("afk_fragments")
