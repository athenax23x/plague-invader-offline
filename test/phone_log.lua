-- PI-15: the log of a phone must still take errors after a long session; screen dumps must not use it up.
dofile("lib.lua")
login()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function read(name) local f = io.open("data/" .. name) local s = f and f:read("*a") or "" if f then f:close() end return s end
local function count(text, what) local n = 0 for _ in text:gmatch(what) do n = n + 1 end return n end

-- a long session: many windows, many different screens
local first = read("offline_log.txt")
for i = 1, 5000 do OfflineLog("> CallOnShown Wnd" .. i) end
OfflineLog("lua error: late one\nstack line")
OfflineLog("handler ProtoID_X failed: late two")
OfflineLog("ERROR in window: late three")
OfflineLog("unity Exception: late four")
OfflineLog("not implemented: ProtoID_Late")
local text = read("offline_log.txt")
for _, what in ipairs({ "late one\nstack line", "late two", "late three", "late four", "ProtoID_Late" }) do
    check("kept after a long session: " .. what:match("^[^\n]+"), text:find(what, 1, true) ~= nil)
end
check("ordinary lines still end somewhere", count(text, "> CallOnShown") < 3500, count(text, "> CallOnShown"))
check("the log says that it left lines out", text:find("only errors from here", 1, true) ~= nil)

-- an error in every frame must not push out the others
for _ = 1, 5000 do OfflineLog("lua error: every frame") end
OfflineLog("lua error: after the flood")
text = read("offline_log.txt")
check("a repeated error is written a few times", count(text, "every frame") <= 5 and count(text, "every frame") > 0, count(text, "every frame"))
check("the next error is still written", text:find("after the flood", 1, true) ~= nil)
for i = 1, 5000 do OfflineLog("lua error: number " .. i) end
check("the file stays small", #read("offline_log.txt") < 3000000 and count(read("offline_log.txt"), "number %d") <= 2000, count(read("offline_log.txt"), "number %d"))

-- the log of the session before is kept: the game is often started again before the file is copied
OfflineBooted = nil
local chunk = assert(loadfile("../mod/lua/Offline/Boot.lua"))
local old = read("offline_log.txt")
local real = require
require = function(name) error("stop", 0) end
pcall(chunk)
require = real
check("the log before is kept", read("offline_log_before.txt") == old and #old > 1000, #read("offline_log_before.txt"))
check("the new log starts empty", #read("offline_log.txt") < 200, #read("offline_log.txt"))

-- the runner reads this file: leave it as the real start wrote it, without the errors made up here
local f = io.open("data/offline_log.txt", "w") f:write(first) f:close()
