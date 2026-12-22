-- PI-03: the simulator's timers wait for their interval, and a day can pass
dofile("lib.lua")
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local owner = {}
local function counter()
    local c = { n = 0 }
    c.fn = function(self) c.n = c.n + 1 c.self = self if c.also then c.also() end end
    return c
end

---------------------------------------------------------------- one timer at a time
local c = counter()
fgui.add_timer(0.3, 1, c.fn, owner)
expect("nothing runs before a frame", c.n == 0, c.n)
frames(1)
expect("a short timer is due in one frame", c.n == 1 and c.self == owner, c.n)
frames(5)
expect("and runs once", c.n == 1, c.n)

c = counter()
fgui.add_timer(3, 1, c.fn, owner)
frames(2)
expect("3 seconds: early", c.n == 0, c.n)
frames(1)
expect("3 seconds: due", c.n == 1, c.n)

c = counter()
fgui.add_timer(34000, 1, c.fn, owner)
frames(1)
expect("34000 seconds: not after one frame", c.n == 0, c.n)
frames(33, 1000)
expect("34000 seconds: not after 33001", c.n == 0, c.n)
frames(1, 998)
expect("34000 seconds: not after 33999", c.n == 0, c.n)
frames(1)
expect("34000 seconds: due", c.n == 1, c.n)
frames(3, 34000)
expect("34000 seconds: once", c.n == 1, c.n)

c = counter()
fgui.add_timer(2, 3, c.fn, owner)
local seen = {}
for i = 1, 10 do frames(1) seen[i] = c.n end
expect("three times, every 2 seconds", table.concat(seen, " ") == "0 1 1 2 2 3 3 3 3 3", table.concat(seen, " "))

---------------------------------------------------------------- cancelled and started again
c = counter()
fgui.add_timer(5, 1, c.fn, owner)
frames(4)
fgui.remove_timer(c.fn, owner)
frames(5)
expect("cancelled", c.n == 0, c.n)

local first, second = counter(), counter()
first.also = function() fgui.remove_timer(second.fn, owner) end
fgui.add_timer(2, 1, first.fn, owner)
fgui.add_timer(2, 1, second.fn, owner)
frames(5)
expect("cancelled by a timer of the same frame", first.n == 1 and second.n == 0, first.n .. " " .. second.n)

c = counter()
fgui.add_timer(5, 1, c.fn, owner)
frames(4)
fgui.add_timer(5, 1, c.fn, owner)
frames(4)
expect("started again: waits from the start", c.n == 0, c.n)
frames(1)
expect("started again: due once", c.n == 1, c.n)

c = counter()
c.also = function() if c.n < 3 then fgui.add_timer(4, 1, c.fn, owner) end end
fgui.add_timer(4, 1, c.fn, owner)
frames(11)
expect("starts itself again", c.n == 2, c.n)
frames(5)
expect("starts itself again: end", c.n == 3, c.n)

c = counter()
fgui.add_timer(2, 0, c.fn, owner)
frames(4)
expect("endless timers stay off by default", c.n == 0, c.n)
ENDLESS_TIMERS = true
frames(4)
ENDLESS_TIMERS = nil
fgui.remove_timer(c.fn, owner)
frames(4)
expect("endless timer every 2 seconds until cancelled", c.n == 2, c.n)

---------------------------------------------------------------- the mini-game page asks again after midnight
login()
local Server = package.loaded["Offline/Server"]
local H, S, asked = Server.Api.H, Server.Data(), 0
local answer = H.ProtoID_NotifyMiniGameOpen
H.ProtoID_NotifyMiniGameOpen = function(p) asked = asked + 1 return answer(p) end
step("mini games", function() HandlerHappyTown.SendGetHappyTownInfo() frames(20) end)
expect("asked once", asked == 1, asked)
local today, midnight = os.date("%Y%m%d"), TimeModel.GetLastDayZeroClockTimeSec(-1)
for day = 1, 2 do
    S.miniGame.dayLotteryCnt = 1
    frames(1, midnight - os.time() - 5)
    expect("day " .. day .. ": five seconds before midnight", asked == day and os.date("%Y%m%d") == today, asked)
    frames(20, 1)
    expect("day " .. day .. ": asked once after midnight", asked == day + 1 and os.date("%Y%m%d") ~= today, asked)
    expect("day " .. day .. ": the spins of the day start again", S.miniGame.dayLotteryCnt == 0, S.miniGame.dayLotteryCnt)
    local nextMidnight = TimeModel.GetLastDayZeroClockTimeSec(-1)
    expect("day " .. day .. ": the next midnight is a day later", nextMidnight - midnight == 86400, nextMidnight - midnight)
    today, midnight = os.date("%Y%m%d"), nextMidnight
end
report("timers")
