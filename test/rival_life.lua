-- The people of the ordinary Arena's ladder: 500 who live on while the player is away, keep who they are, learn, want
-- rematches and stay inside the owner's bounds; what the game's windows tell of them; saves from before.
dofile("crawl.lua")
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    local places = {}
    for i, baseId in ipairs({ 30014, 30015, 30016, 30017, 30018 }) do
        S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 248, lock = 0 }
        places[i] = (100 + i) .. "," .. i .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
end)
local shown = live()
open("WndMainUI")
local Server = package.loaded["Offline/Server"]
local api, S = Server.Api, Server.Data()
local rivals, ladder, cfg = api.rivals, api.ladder, api.cfg
local data = DataMgr.Get(ArenaData)
local clock, real = os.time(), os.time
os.time = function(t) if t then return real(t) end return clock end
local HOUR = 3600
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local function fresh() S.arena, S.rivals = nil, nil HandlerArena.SendGetArenaAttack() frames(5) end
local function everyone()          -- the ladder holds everybody exactly once, but for the player's place
    local met, own = {}, S.arena.rank
    for place = 1, 5000 do
        if place ~= own or own == 5000 then
            local id = ladder.who(place)
            if met[id] then return false, "twice " .. id end
            met[id] = true
        end
    end
    return true
end

---------------------------------------------------------------- who they are
fresh()
check("the first look finds a day of life", S.rivals and count(S.rivals.list) >= 495 and #S.rivals.news > 0, S.rivals and count(S.rivals.list))
local names, twice = {}, 0
for id = 1, 500 do local n = api.robotName(id) if names[n] then twice = twice + 1 end names[n] = true end
check("500 names, none twice", twice == 0, twice)
check("the names known so far stay", api.robotName(1) == "Night Raven" and api.robotName(323) == "Iron Hunter", api.robotName(1) .. " " .. api.robotName(323))
local kinds, same = {}, true
for id = 1, 500 do
    local n = rivals.nature(id)
    kinds[n.temper.name] = (kinds[n.temper.name] or 0) + 1
    same = same and #n.homes == 3 and n.homes[3] >= 4 and n.homes[1] < n.homes[2] and n.homes[2] <= 3
end
check("all six tempers, three factions each", count(kinds) == 6 and same, count(kinds))

---------------------------------------------------------------- time goes by
check("nobody is on the ladder twice", everyone())
local before = api.copy(S.arena.moved)
check("nothing happens twice in one hour", rivals.catchUp() == false, "")
clock = clock + 5 * HOUR
local arena, life = api.copy(S.arena), api.copy(S.rivals)
check("five hours go by", rivals.catchUp() == true, "")
check("the ladder moved and is whole", count(S.arena.moved) > 0 and everyone(), count(before))
local text = {}
for key, line in pairs(S.rivals.list) do text[key] = line end
-- the same time gives the same ladder, in one piece or hour by hour
for key in pairs(S.arena) do S.arena[key] = nil end
for key, value in pairs(arena) do S.arena[key] = value end
S.rivals = life
clock = clock - 5 * HOUR
for _ = 1, 5 do clock = clock + HOUR rivals.catchUp() end
local differ = 0
for key, line in pairs(text) do if S.rivals.list[key] ~= line then differ = differ + 1 end end
check("hour by hour gives the same", differ == 0, differ)
local hour = S.rivals.hour
clock = clock - 30 * 24 * HOUR
check("a clock set back changes nothing", rivals.catchUp() == false and S.rivals.hour < hour and everyone(), S.rivals.hour)
clock = clock + 400 * 24 * HOUR
local started = os.clock()
rivals.catchUp()
local took = os.clock() - started
local fought, most, longest = 0, 0, 0
for id = 1, 500 do
    local r = rivals.life(id)
    fought = fought + r.w + r.l
    for _, f in ipairs(r.fights) do longest = math.max(longest, f[1]) end
end
check("a year away is made up for by two days at most", took < 2 and everyone(), took)
print("note", "seconds for 48 hours", took, "size of the save's part", #table.concat((function() local t = {} for _, l in pairs(S.rivals.list) do t[#t + 1] = l end return t end)()))
check("what is kept has an end", #S.rivals.news <= 40 and #S.rivals.tops <= 14 and count(S.rivals.list) <= 560, #S.rivals.news)
local good, least, highest = true, 1, 0
for place = 1, 600 do
    if place ~= S.arena.rank then
        local id = ladder.who(place)
        local own = api.reference({ FORMATION_LOG_TYPE.Attack })
        local card = api.robotCard(id, FORMATION_LOG_TYPE.Defense)
        good = good and card.power >= own and card.power <= own + 2000000
        least, highest = math.min(least, rivals.edge(id)), math.max(highest, rivals.edge(id))
    end
    if place == 40 then place = 60 end
end
check("everybody has from as much as the player to 2 million more", good, "")
check("good and bad days differ", highest > least, highest)
local spread, camps, extra = 0, {}, 0
for id = 1, 500 do
    local r = rivals.life(id)
    if ladder.find(id) ~= id then spread = spread + 1 end
    if r.extra > 0 then extra = extra + 1 end
end
check("places changed hands", spread > 100, spread)
check("some took up another faction", extra > 5, extra)

---------------------------------------------------------------- a team of one's own
local mine = api.botTeams(12, 0, 1, nil, true)[1]
local again = api.botTeams(12, 0, 1, nil, true)[1]
local eq = #mine == 5
for i, m in ipairs(mine) do eq = eq and again[i].hero.baseId == m.hero.baseId end
check("a rival's team stays the same", eq, #mine)
local home, led, weak, all = 0, 0, 0, 0
for id = 1, 60 do
    local homes, beats = {}, 0
    for _, camp in ipairs(rivals.homes(id)) do homes[camp] = true end
    for _, m in ipairs(api.botTeams(id, 0, 1, nil, true)[1]) do
        local camp = cfg("BaseHero", m.hero.baseId).camp
        all = all + 1
        if camp == 3 then beats = beats + 1 elseif homes[camp] then home = home + 1 end          -- the player's are all of faction 1
        if camp == 2 then weak = weak + 1 end
    end
    if beats >= 3 then led = led + 1 end
    home = home + beats
end
check("what beats the player leads every team", led == 60, led)
check("nobody brings what the player beats", weak == 0, weak)
check("the others are of their own factions, but where none of those has a tank or a healer", home >= all * 0.95, home .. "/" .. all)

---------------------------------------------------------------- the player and a rival
local result
Event.AddListener("ProtoID_ArenaAttackResult", function(_, r) result = r end)
local function attack(i)
    HandlerArena.SendGetArenaAttack() frames(5)
    local t = data:GetTargetList()[i]
    HandlerArena.SendArenaAttack(t:RoleId(), t:Rank(), data:GetSelfData():Rank())
    frames(20)
    return -t:RoleId(), t:Rank()
end
local function over(won) HandlerBattle.SendBattleEndResult(won and 1 or 0, BattleType.ENArena, fightId(BattleType.ENArena)) frames(20) end
S.arena.rank, S.arena.best, S.arena.targets, S.arena.moved = 5000, 5000, nil, {}
S.arena.rank = 300 S.arena.moved = { r5000 = 300 }
check("the player at 300", everyone())
local id, rank = attack(1)
clock = clock + 3 * HOUR
local kept = api.copy(S.arena.moved)
check("nobody moves while the player fights", rivals.catchUp() == false and S.arena.moved.r1 == kept.r1, "")
over(true)
local r = rivals.life(id)
check("the rival remembers the loss", r.ml == 1 and r.mw == 0 and r.fights[1][2] == 0 and r.fights[1][3] == 0, r.ml)
check("the player took the place and the ladder is whole", S.arena.rank == rank and everyone())
S.rivals.list["r" .. id] = nil
local asked, adopted
for try = 1, 40 do
    local one = 1000 + try
    rivals.met(one, true, 1, { plan = 2, dive = 80 })
    if rivals.wantsRematch(one) then asked = asked or one end
    local camp = rivals.life(one).extra
    if camp > 0 then adopted = (adopted or 0) + 1 good = good and (camp == 1 or camp == 3) end
end
check("many want a rematch", asked, "")
check("some learn what beats the player's faction, or copy it", adopted and good, adopted)
check("they remember who goes for the back row", rivals.life(1001).dive == 80 and rivals.life(1001).p2 == -2, rivals.life(1001).dive)
clock = clock + HOUR
rivals.catchUp()
check("those the player met are not forgotten", S.rivals.list["r1001"] ~= nil and S.rivals.list["r1040"] ~= nil, "")
-- a rematch near the player's place is offered
S.arena.rank, S.arena.moved = 1100, { r5000 = 1100 }
HandlerArena.SendRefreshArenaAttack() frames(5)
local offered, sorted_ = false, true
for i, t in ipairs(data:GetTargetList()) do
    if rivals.wantsRematch(-t:RoleId()) then offered = i end
    sorted_ = sorted_ and (i == 1 or t:Rank() > data:GetTargetList()[i - 1]:Rank())
end
check("somebody who wants a rematch is among the six", offered and #data:GetTargetList() == 6 and sorted_, #data:GetTargetList())
clock = clock + 6 * 24 * HOUR
check("after five days it is off", not rivals.wantsRematch(asked), "")

---------------------------------------------------------------- windows
local function notice() return UIWindManage.IsShowWind("NoticeMain") and UIWindManage.GetWind("NoticeMain") end
rivals.met(1001, true, 1)
open("ArenaMain") frames(5)
UIWindManage.GetWind("ArenaMain"):OnListMenuClick(ARENA_TAB.Arena) frames(5)
local page = UIWindManage.GetWind("ArenaMain").tbView[ARENA_TAB.Arena]
local buttons = api.series.controls[page]
check("the Arena has its news, in the place of the series' button", buttons and buttons.news.root.visible and not buttons.go.root.visible
    and buttons.news.root.x == buttons.go.root.x, "")
check("what is new is counted", buttons.news.root.title:find("^Kabar %(%d+%)$"), buttons.news.root.title)
rivals.gazetteOpen() frames(3)
local window = notice()
check("it opens the game's notice window with four pages", window and #window.listData == 4 and window.listData[1]:Context() ~= "", window and #window.listData)
for _, entity in ipairs(window and window.listData or {}) do print("note", entity:Title(), (entity:Context():gsub("\n", " / "):sub(1, 300))) end
check("then nothing is new", rivals.unread() == 0, rivals.unread())
window:OnBtnClose() frames(3)
check("and closes", not notice(), "")
UIWindManage.ShowWind("NoticeMain") frames(3)
check("the game's own notices are still its own", notice() and notice().listData == DataMgr.Get(GameNoticeData):GetNoticeTb(), "")
notice():OnBtnClose() frames(3)

local function card(roleId, kind)
    UIWindManage.ShowWind("ChatPlayerInfo", { data = SkyArenaRecordEntity.New(), type = kind or OTHER_ROLE_INFO_TYPE.BattleLog, formationType = FORMATION_LOG_TYPE.Defense })
end
UIWindManage.ShowWind("ChatPlayerInfo", { data = data:GetTargetList()[1], type = OTHER_ROLE_INFO_TYPE.Arena, formationType = FORMATION_LOG_TYPE.Defense }) frames(5)
local info = UIWindManage.GetWind("ChatPlayerInfo")
local who = -data:GetTargetList()[1]:RoleId()
check("the card says who it is", info.txtServer.text:find("^Gaya: ") and info.txtGuild.text:find("^Menang %d+%% dari %d+ match$"), info.txtServer.text .. " " .. info.txtGuild.text)
check("and has two buttons of the game", info.BtnChat.title == "Profil" and info.BtnFight.title == "Riwayat", info.BtnChat.title)
info:OnChatClick() frames(3)
window = notice()
check("the profile has four pages", window and #window.listData == 4 and window.comBg:GetChild("txtTitle").text == api.robotName(who), "")
for _, entity in ipairs(window and window.listData or {}) do print("note", entity:Title(), (entity:Context():gsub("\n", " / "))) end
window:OnBtnClose() frames(3)
-- from fight to fight: the card of the other one, and its fights
UIWindManage.HideWind("ChatPlayerInfo") frames(3)
local known = ladder.who(20)
UIWindManage.ShowWind("WndBattleLog", { skyArenaRecordEntityList = (function()
    local list = {} for i, record in ipairs(rivals.fights(known)) do list[i] = SkyArenaRecordEntity.New() list[i]:Parse(record) end return list end)() }) frames(3)
local report_ = UIWindManage.GetWind("WndBattleLog")
check("the last fights are in the game's report", report_ and #report_.skyArenaRecordEntityList > 0 and #report_.skyArenaRecordEntityList <= 5, "")
report_:OnItemClick(report_.skyArenaRecordEntityList[1]) frames(3)
info = UIWindManage.IsShowWind("ChatPlayerInfo") and UIWindManage.GetWind("ChatPlayerInfo")
check("which leads to the card of the other one", info and info.rival == -report_.skyArenaRecordEntityList[1]:TargetId(), info and info.rival)
local first = report_.skyArenaRecordEntityList[1]
check("with the strength the board shows", first:Power() > 0 and info.btnPower.title == StringUtils.ConvertNum(ladder.power(info.rival)), tostring(info.btnPower.title))
info:OnFightClick() frames(3)
check("and to that one's fights", UIWindManage.IsShowWind("WndBattleLog") and not UIWindManage.IsShowWind("ChatPlayerInfo"), "")
UIWindManage.HideWind("WndBattleLog") frames(3)
-- the player's own card keeps the game's words
UIWindManage.ShowWind("ChatPlayerInfo", { data = data:GetSelfData(), type = OTHER_ROLE_INFO_TYPE.Rank }) frames(5)
info = UIWindManage.GetWind("ChatPlayerInfo")
check("the player's own card is the game's", info.rival == false and info.BtnChat.title == L(500210) and info.BtnFight.title == L(700113), info.BtnChat.title)
UIWindManage.HideWind("ChatPlayerInfo") frames(3)

---------------------------------------------------------------- saves
local Save = require("Offline/Save")
Save.Write(S)
local loaded = Save.Load()
local lost = 0
for key, line in pairs(S.rivals.list) do if loaded.rivals.list[key] ~= line then lost = lost + 1 end end
check("it is all in the file", lost == 0 and loaded.rivals.hour == S.rivals.hour, lost)
S.rivals = { list = { r5 = "x,,7|9:9", r6 = 3 }, news = { "nonsense", 4 }, tops = "no" }
S.rivals.tops = { "bad" }
good = pcall(function() rivals.catchUp() rivals.gazette() rivals.profile(5) rivals.profile(6) end)
check("a broken entry does no harm", good, "")
report("rival_life")
