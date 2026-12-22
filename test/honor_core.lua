-- PI-12: the Honor Core page. The page looks up a lit node by its position ("comCoreItem" .. value), so the reply
-- must carry positions 1-5, and "Activate All" lights every node of the level that can be paid.
dofile("crawl.lua")
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local S = Server.Data()
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
local function core() return DataMgr.Get(CoreData):GetRoleCore() end
local function lit() return table.len(core():GetDictActiveCore()) end
local function positions()
    for key, value in pairs(core():GetDictActiveCore()) do
        if key ~= value or value < 1 or value > 5 then return false, key .. "=" .. value end
    end
    return true
end

S.progress.core = { lv = 1, active = { 10011 } }   -- a save from an earlier build with one node lit
step("core data", function() HandlerCore.SendGetListRoleCore() frames(3) end)
check("the earlier save still has its node", core().coreLv == 1 and lit() == 1, lit())
check("nodes are sent as positions", positions())

open("WndResonanceMain", { type = ResonanceModel.Tab_Type.Core })
local wnd = shown.WndResonanceMain
step("core tab", function() wnd:OnListMenuClick(ResonanceModel.Tab_Type.Core) frames(3) end)
local page = wnd.curItem
-- the simulator's nodes are empty stand-ins: give them the game's class, and make an unknown node an error as on the phone
local plain = getmetatable(page).__index
local known = {}
for i = 1, 5 do
    local node = page["comCoreItem" .. i]
    for name, fn in pairs(ComSmallCore) do if type(fn) == "function" and name ~= "ctor" then rawset(node, name, fn) end end
    node.InitInfo = function() end
    known["comCoreItem" .. i] = node
    page.comCoreItems[i] = node
end
getmetatable(page).__index = function(t, key)
    if tostring(key):find("^comCoreItem%d") then
        return known[key] or error("field or property " .. key .. " does not exist")
    end
    if type(plain) == "function" then return plain(t, key) end
    return plain[key]
end
local atk = Server.Api.heroRecord(S.heroes[next(S.heroes)]).hp
step("activate all", function() page:onClick_btnActivate() frames(5) end)
check("the level is finished with one press", core().coreLv == 2 and lit() == 0, core().coreLv .. "/" .. lit())
check("the save says the same", S.progress.core.lv == 2 and #S.progress.core.active == 0, S.progress.core.lv)
check("the button works again", page.isPlayAnim == false, page.isPlayAnim)
check("heroes are stronger", Server.Api.heroRecord(S.heroes[next(S.heroes)]).hp > atk, atk)
for i = 3, 6 do step("press " .. i, function() page:onClick_btnActivate() frames(5) end) end
check("every press is a level", core().coreLv == 6, core().coreLv)

-- material for two nodes only
local pay, left = Server.Api.pay, 2
Server.Api.pay = function(...) if left <= 0 then return false end left = left - 1 return pay(...) end
step("two nodes can be paid", function() page:onClick_btnActivate() frames(5) end)
check("two nodes lit, same level", core().coreLv == 6 and lit() == 2 and #S.progress.core.active == 2, core().coreLv .. "/" .. lit())
check("still positions", positions())
check("the page shows two lit nodes", page.comCoreItem1.ctrl_state.selectedIndex == 1 and page.comCoreItem2.ctrl_state.selectedIndex == 1
    and page.comCoreItem3.ctrl_state.selectedIndex == 0, page.comCoreItem2.ctrl_state.selectedIndex)
check("the button works again after two", page.isPlayAnim == false, page.isPlayAnim)
step("nothing can be paid", function() HandlerCore.SendActivateCore() frames(3) end)
check("nothing changes without material", core().coreLv == 6 and lit() == 2, lit())
Server.Api.pay = pay

-- the last level
S.progress.core.lv, S.progress.core.active = 150, {}
step("core data", function() HandlerCore.SendGetListRoleCore() frames(3) end)
step("last level", function() HandlerCore.SendActivateCore() frames(5) end)
check("the last level is complete", core().coreLv == 150 and lit() == 5 and CoreModel.IsMaxLv(), core().coreLv .. "/" .. lit())
step("past the end", function() HandlerCore.SendActivateCore() frames(5) end)
check("it stays complete", core().coreLv == 150 and lit() == 5, core().coreLv .. "/" .. lit())
UIWindManage.HideWind("WndResonanceMain")
print("waiting", next(ServerModel.CacheCountMap or {}))
report("honor_core")
