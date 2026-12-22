-- Opens the real login window the way GlobalFunc:GoToLoginUI does, then presses every button.
dofile("crawl.lua")
crawlWith({ { "WndLoginMain" }, { "WndTouchEffectMain" }, { "WndLoading" } }, 12)
crawlReport(20)
for _, l in ipairs(LOGS) do if l:sub(1, 1) == "E" then print(l:sub(1, 300)) end end
