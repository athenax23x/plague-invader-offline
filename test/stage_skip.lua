-- A save from before build 10 that is well on its way is taken once to stage 37-10, the last one a feature waits for.
-- usage: stage_skip.lua mid|early|far|new
local kind = arg[1] or "mid"
local AT = { mid = { 9, 1 }, early = { 6, 9 }, far = { 52, 3 } }
local WANTED = { mid = "37-10", early = "6-9", far = "52-3", new = "1-0" }
local at = AT[kind]
os.execute("mkdir -p data")
if at then
    local f = io.open("data/offline_save.lua", "w")
    f:write('{["version"]=1,["nextHeroId"]=101,["heroes"]={[100]={["id"]=100,["baseId"]=30001,["lv"]=80,["star"]=3}},["formations"]={},["items"]={},'
        .. '["roleName"]="Test",["roleLevel"]=81,["chapter"]={["curChapter"]=' .. at[1] .. ',["curFloor"]=' .. at[2] .. ',["drawChapterBoxListStr"]=""}}')
    f:close()
end
dofile("crawl.lua")
login()
live()
local Server = package.loaded["Offline/Server"]
local S = Server.Data()
local function check(what, good, value) print((good and "ok   " or "FAIL ") .. what .. (good and "" or " (" .. tostring(value) .. ")")) end
local function stage() return S.chapter.curChapter .. "-" .. S.chapter.curFloor end
check("the save was read", at == nil or S.roleName == "Test" and S.heroes[100] ~= nil, S.roleName)
check("stage " .. WANTED[kind], stage() == WANTED[kind], stage())
-- the next start of the game changes nothing, also when the player has come past chapter 8 by then
if kind ~= "mid" then S.chapter.curChapter, S.chapter.curFloor = math.max(S.chapter.curChapter, 12), 3 end
local wanted = stage()
package.loaded["Offline/Save"].Write(S)
Server.Init()
S = Server.Data()
check("only once", stage() == wanted, stage())
if kind == "mid" then
    local waiting, C = {}, ConfigMgr.Get(ConfigData.BaseCondition)
    for i = 1, ConfigMgr.Get(ConfigData.BaseSystem):GetCount() do
        local row = ConfigMgr.Get(ConfigData.BaseSystem):GetByIndex(i)
        for id in tostring(row.condition):gmatch("%d+") do
            local c = C:GetById(tonumber(id))
            if c and c.type == 2 and c.param1 > S.chapter.curChapter * 1000 + S.chapter.curFloor and c.param1 < 200000 then waiting[#waiting + 1] = row.id end
        end
    end
    check("no feature waits for a later stage", #waiting == 0, table.concat(waiting, " "))
end
report("stage_skip")
