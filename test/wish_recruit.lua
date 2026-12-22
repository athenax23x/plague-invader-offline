-- Permanent Wish Recruit (system 178): info, choose two wish heroes, draw 1x and 5x with pity.
dofile("lib.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local Server = package.loaded["Offline/Server"]
local S, A = Server.Data(), Server.Api
local function check(name, good, value)
    print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")"))
end

-- 1. System 178 should be unlocked (not PENDING)
check("system 178 not in PENDING", not Server.PENDING[17800], Server.PENDING[17800])

-- 2. WishSummonInfo populates pool, openUtc in past, and pity countdown
step("wish info", function() HandlerPermanentRecruitHero.SendWishSummonInfo() end)
local wd = DataMgr.Get(PermanentRecruitHeroData)
local pool = wd:GetHeroPool()
check("wish hero pool non-empty", type(pool) == "table" and #pool >= 20, pool and #pool)
check("openUtc allows opening", (wd:GetOpenTime() or 0) <= os.time(), wd:GetOpenTime())
check("initial pity countdown is 40", wd:GetMustGetCount() == 40, wd:GetMustGetCount())

-- 3. Draw before choosing wish heroes must fail cleanly without consuming pity
local lastResult
local listener = function(res) lastResult = res end
WindEvent.AddListener(HandlerPermanentRecruitHero.DRAW_RECRUIT_REWARD, listener)
step("draw without wishes", function() HandlerPermanentRecruitHero.SendWishSummonLottery(90101) end)
check("draw blocked before choosing wishes", lastResult == nil and wd:GetMustGetCount() == 40, wd:GetMustGetCount())

-- 4. Choose two distinct heroes from pool (does not crash missing onNetWishSummonChoose)
local h1, h2 = pool[1], pool[2]
step("choose wishes", function() HandlerPermanentRecruitHero.SendWishSummonChoose({ h1, h2 }) end)
local info = wd:GetRecruitHeroData()
check("wish heroes saved", info.wishHero1 == h1 and info.wishHero2 == h2,
    tostring(info.wishHero1) .. "," .. tostring(info.wishHero2))

-- 5. Single draw and 5x draw return expected countType and rewardList
lastResult = nil
local drawsBefore = (S.stats and S.stats.draw) or 0
step("draw 1x", function() HandlerPermanentRecruitHero.SendWishSummonLottery(90101) end)
check("1x draw returned 1 reward and countType 1",
    lastResult ~= nil and lastResult.countType == 1 and #lastResult.rewardList == 1,
    lastResult and (tostring(lastResult.countType) .. ":" .. #lastResult.rewardList))

lastResult = nil
step("draw 5x", function() HandlerPermanentRecruitHero.SendWishSummonLottery(90201) end)
check("5x draw returned 5 rewards and countType 3",
    lastResult ~= nil and lastResult.countType == 3 and #lastResult.rewardList == 5,
    lastResult and (tostring(lastResult.countType) .. ":" .. #lastResult.rewardList))
check("draw event counted 6 draws", ((S.stats and S.stats.draw) or 0) == drawsBefore + 6, S.stats and S.stats.draw)

-- 6. Pity guarantees a wish hero on the 40th pull and resets pity to 40
S.wishRecruit.pity = 39
lastResult = nil
step("pity draw", function() HandlerPermanentRecruitHero.SendWishSummonLottery(90101) end)
local item1, item2 = A.cfg("BaseHero", h1).itemId, A.cfg("BaseHero", h2).itemId
local got = lastResult and lastResult.rewardList[1] and lastResult.rewardList[1].a
check("pity draw grants chosen wish hero and resets",
    (got == item1 or got == item2) and lastResult.giftList[1] == 1 and wd:GetMustGetCount() == 40,
    tostring(got) .. " pity=" .. tostring(wd:GetMustGetCount()))

WindEvent.RemoveListener(HandlerPermanentRecruitHero.DRAW_RECRUIT_REWARD, listener)
report("wish_recruit")
