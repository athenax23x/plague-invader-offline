-- The main menu stays in its empty tutorial scene unless the server says the tutorial is done.
dofile("crawl.lua")
local atMenu
local show = UIWindManage.ShowWind
UIWindManage.ShowWind = function(name, ...)
    if name == "WndMainUI" and not atMenu then atMenu = PlayerPrefsModel.GetGuideForce() end
    return show(name, ...)
end
login(function() end)
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
expect("the main menu opened", atMenu ~= nil, atMenu)
expect("tutorial done when the menu opens", (atMenu or 0) >= ENUM_PVE_GUIDETYPE.GUIDETYPE_10, atMenu)
expect("server step is past the last tutorial", DataRookieGuide:GetGuideTurInfo() >= HandlerRookieGuideMain.MaxGuidId, DataRookieGuide:GetGuideTurInfo())
expect("no tutorial is running", not HandlerRookieGuideMain:CheckIsGuide(), DataRookieGuide:GetGuideType())
