dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150 end)
local shown = live()
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local M = HeroMemoryModel
M.Get_BaseHeroMemory()
local function at() return M.GetHeroMemory_MemoryGroup() .. ":" .. M.GetHeroMemory_Group() .. "-" .. M.GetHeroMemory_Order() end
-- one stage as the player goes through it: tap it on the map, see its target, fight, close the result
local function play(id, win)
    local map, order = shown.WndHeroMemoryMap, id % 100
    if not map then return expect("map is open for stage " .. id, false, "") end
    map:OnCheckClick(order)
    frames(2)
    expect("stage " .. id .. " is selected on the map", map.SelectOrder == order, map.SelectOrder)
    local target = shown.WndHeroMemoryTarget
    expect("target of stage " .. id .. " is shown", target and target.memorypoint.id == id, target and target.memorypoint.id)
    UIWindManage.HideWind("WndHeroMemoryTarget")
    HandlerHeroMemory.SendFightHeroMemoryPoint(id)
    frames(40)
    expect("fight " .. id .. " is on screen", shown.WndBattleFighting ~= nil, "")
    HandlerBattle.SendBattleEndResult(win or 1, BattleType.HeroMemory, fightId(BattleType.HeroMemory))
    frames(10)
    -- the last stage of a chapter has no next one, its result stays until the player closes it
    if shown.WndBattleSettlement then shown.WndBattleSettlement:OnCloseClick() frames(5) end
    expect("result of " .. id .. " is closed", not shown.WndBattleSettlement and not shown.WndBattleFighting, "")
end
expect("feature is open", RoleSystemOpenModel.CheckSystemOpenByType(89, false, false), true)
expect("starts at zero", at() == "0:0-0", at())
expect("chapter 1 can be opened", M.Chk_MemoryGroupState(1) == M.HeroState.CanOpen, M.Chk_MemoryGroupState(1))
-- the main screen is always there on the phone; leaving a fight asks it for its state
open("WndMainUI")
step("window", function() UIWindManage.ShowWind("ComHeroMemory") frames(20) end)
step("open chapter 1", function() HandlerHeroMemory.SendUnlockGroup(1) frames(10) end)
expect("chapter 1 is open", at() == "1:0-0", at())
step("map", function() M.OrderMapOpen(nil, 1, 3) frames(20) end)
step("lose 1", function() play(301, 0) end)
expect("losing does not advance", at() == "1:0-0", at())
step("win 1", function() play(301) end)
expect("stage 1 recorded", at() == "1:3-1", at())
step("rest", function() for id = 302, 305 do play(id) end end)
expect("chapter 1 finished", M.Chk_MemoryGroupState(1) == M.HeroState.Finish, at())
expect("chapter 2 can be opened", M.Chk_MemoryGroupState(2) == M.HeroState.CanOpen, M.Chk_MemoryGroupState(2))
expect("chapter gift is shown", shown.WndShowReward ~= nil, "")
step("take the gift", function() shown.WndShowReward:OnCloseClick() end)
expect("the finished map closes with the gift", not shown.WndHeroMemoryMap, "")
step("chapter 2", function() HandlerHeroMemory.SendUnlockGroup(2) frames(10) M.OrderMapOpen(nil, 2, 6) frames(20) play(601) end)
expect("chapter 2 playable", at() == "2:6-1", at())
-- the log does not show errors raised inside timers
local late = {}
for _, line in ipairs(LOGS) do if line:find("^E timer: ") then late[#late + 1] = line end end
expect("no errors in timers", #late == 0, late[1] or 0)
report("story")
