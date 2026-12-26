-- The Arena clock: the same start gives the same fight at every speed and frame rate, a pause stands still, slow motion
-- replaces the speed instead of multiplying it, Skip and the end of a fight clear both, and other modes keep the clock of
-- the game. The simulator has no Unity navigation or animation: this proves the scripts, not the phone.
-- pace.lua child FPS RATE SEED SHARE OUT runs one fight and writes what happened; without arguments: the whole test.
arg = arg or {}
local child = arg[1] == "child"
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
if not child then
    -- every fight in a process and a folder of its own, all at once
    local runs, jobs = { { 30, 1 }, { 60, 0.75 }, { 60, 0.25 }, { 45, 1.5 }, { 20, 2 } }, {}
    os.execute("ln -sfn ../mod mod")
    for seed, share in ipairs({ 0.2, 0.1 }) do
        for i, r in ipairs(runs) do
            local dir = "run" .. seed .. i
            os.execute("mkdir " .. dir .. " && cp *.* " .. dir)
            jobs[#jobs + 1] = { seed = seed, fps = r[1], rate = r[2], dir = dir, pipe = io.popen(string.format(
                "cd %s && luajit pace.lua child %s %s %d %s trace.txt 2>&1", dir, r[1], r[2], seed, share)) }
        end
    end
    local first, seconds
    for i, job in ipairs(jobs) do
        local name = string.format("fight %d at %s fps and %sx", job.seed, job.fps, job.rate)
        local out = job.pipe:read("*a")
        job.pipe:close()
        local took = tonumber(out:match("TOOK ([%d%.]+)"))
        local f = io.open(job.dir .. "/trace.txt")
        local trace = f and f:read("*a") or ""
        if f then f:close() end
        check(name .. " is fought to its end", took and #trace > 200 and not out:find("FAIL"), out:sub(-600))
        if (i - 1) % #runs == 0 then first, seconds = trace, took or 0 end
        check(name .. " is the same fight", trace == first, "another course")
        check(name .. " takes its time", took and math.abs(took * job.rate - seconds) < 1.5, took)
    end
end

-- one date for every run, set before the mod reads it
local clock = os.time
os.time = function(t) if t then return clock(t) end return 1790000000 + math.floor(WORLD and WORLD.time or 0) end
dofile("crawl.lua")
dofile("world.lua")
dofile("plates.lua")
local seed, share = tonumber(arg[4]) or 1, tonumber(arg[5]) or 0.2
math.randomseed(seed)
local heroes = { 10019, 20019, 30019, 40006, 50006, 30014, 30015, 30016, 30017, 30018, 40002, 50004, 40003 }
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    local places = {}
    for i = 1, 5 do
        S.heroes[100 + i] = { id = 100 + i, baseId = table.remove(heroes, math.random(#heroes)), star = 13, lv = 248, lock = 0 }
        places[i] = (100 + i) .. "," .. i .. ";"
    end
    S.formations[100].heroListStr = table.concat(places)
end)
local shown = live()
open("WndMainUI")
local api = package.loaded["Offline/Server"].Api
local pace, S = api.pace, api.save()
check("the Arena clock is there", pace ~= nil, "no Pace module")
if not pace then return report("pace") end
api.botShare = function() return share end
PlayerPrefsModel.FirstBattleSpeed(1)
local field = Battlefield:Instance()
local result
Event.AddListener("ProtoID_ArenaAttackResult", function(_, r) result = r end)
local zone, trace
local function note(text) if trace then trace[#trace + 1] = string.format("%s @%.3f", text, zone and zone._curBattleTime or 0) end end
local attack, dead = require("Battle.Logic.AI.AttackFsm"), require("Battle.Logic.AI.DeadFsm")
local useSkill, die = attack.UseSkill, dead.OnEnter
function attack:UseSkill(skill, ...)
    note("cast " .. self._unit:GetUid() .. " " .. tostring(skill._sid) .. " > " .. tostring(self._unit:GetCurTargetUID()))
    return useSkill(self, skill, ...)
end
function dead:OnEnter(...) note("dead " .. self._unit:GetUid()) return die(self, ...) end

local function start(dt)
    HandlerArena.SendGetArenaAttack() play(1)
    local data = DataMgr.Get(ArenaData)
    math.randomseed(seed)
    result, zone, trace = nil, nil, {}
    HandlerArena.SendArenaAttack(data:GetTargetList()[1]:RoleId(), data:GetTargetList()[1]:Rank(), data:GetSelfData():Rank())
    play(20, function()
        zone = field:GetBFZone(field:GetBattlefiledID(BattleType.ENArena))
        return zone and zone._bfZoneState == 5
    end)
    math.randomseed(seed)
    zone.hpAtEnd = ""
end
local function state()
    local list = {}
    pace.eachUnit(zone, function(u)
        list[#list + 1] = string.format("%s %.4f %.4f %.5f %.5f", u:GetUid(), u:GetParam("hp"), u:GetParam("curMp"), u._basePos.x, u._basePos.z)
    end)
    table.sort(list)
    return table.concat(list, "\n")
end
if child then
    pace.set("rate", tonumber(arg[3]))
    start()
    local last, steps = "", 0
    pace.onStep[#pace.onStep + 1] = function()
        steps = steps + 1
        if zone._battleMgr then last = state() end
        if steps % 30 == 0 then trace[#trace + 1] = last end
    end
    local took = play(2000, function() return zone._bfZoneState ~= 5 end, 1 / tonumber(arg[2]))
    play(20, function() return result ~= nil end)
    print("TOOK " .. took)
    worldErrors(3)
    local f = io.open(arg[6], "w")
    f:write(table.concat(trace, "\n"), "\n", last, "\nwin ", tostring(result and result.isWin), "\n")
    f:close()
    return
end

---------------------------------------------------------------- one fight by hand
check("a new player starts at 0.75x", pace.settings().rate == 0.75 and pace.settings().on, pace.settings().rate)
start()
local wnd = shown.WndBattleFighting
local run = pace.run
check("the Arena runs on it", run ~= nil and run.zone == zone, run)
check("at the chosen speed", field:GetTimeScale() == 0.75, field:GetTimeScale())
play(1)
local before, at, unity = state(), zone._curBattleTime, nil
step("pause", function() pace.pause(true) end, 0)
play(30)
check("a pause moves nothing", state() == before and zone._curBattleTime == at, zone._curBattleTime - at)
check("a pause holds the animations", UnityEngine.Time.timeScale == 0, UnityEngine.Time.timeScale)
step("resume", function() pace.pause(false) end, 0)
play(0.5)
check("time goes on without catching up", zone._curBattleTime > at and zone._curBattleTime - at <= 0.5, zone._curBattleTime - at)
step("slow", function() pace.slow(true) end, 0)
play(4, function() return not field:IsPause() end)      -- an ultimate that holds the fight keeps its own speed
at = zone._curBattleTime
play(2)
check("slow motion replaces the speed", pace.rate() == 0.1 and zone._curBattleTime - at < 0.24, zone._curBattleTime - at)
step("the game's own pause window", function() wnd:OnBtnPauseClick() end, 0)
at = zone._curBattleTime
play(3)
check("it stands still too", zone._curBattleTime == at, "")
if shown.WndBattlePause then step("continue", function() shown.WndBattlePause:OnBtnContinueClick() end, 0) end
step("normal again", function() pace.slow(false) end, 0)
step("speed button", function() wnd:OnBtnSpeedClick({ sender = wnd.btnSpeed }) end, 0)
check("the speed button takes the next rate", pace.settings().rate == 1 and S.pace.rate == 1, S.pace.rate)
check("the panel is closed at first", not PLATES.find("0,25x"), "")
check("the speed panel opens", PLATES.press("1x") and PLATES.find("0,25x"), "")
step("quarter speed", function() PLATES.press("0,25x") end, 0)
check("a rate can be chosen on it", pace.rate() == 0.25 and field:GetTimeScale() == 0.25, pace.rate())
step("what choosing a hero does", function() PLATES.press("Pilih hero: pelan 0,1x") end, 0)
check("slowing down for orders can be changed", pace.settings().pick == "pause" and PLATES.find("Pilih hero: jeda penuh"), pace.settings().pick)
step("pause button", function() PLATES.press("Jeda") end, 0)
check("the button pauses and offers to go on", run.paused and PLATES.find("Lanjut"), run.paused)
step("go on", function() PLATES.press("Lanjut") end, 0)
check("and goes on", not run.paused, run.paused)
S.pace.rate = "broken"
check("a damaged choice falls back", pace.settings().rate == 0.75, S.pace.rate)
-- Skip in the middle of a pause
step("pause", function() pace.pause(true) end, 0)
step("skip", function() wnd:OnPassClick({ sender = wnd.btnPass }) end, 0)
check("Skip ends the pause", not run.paused, run.paused)
play(120, function() return result ~= nil end)
check("Skip brings a result", result ~= nil, "")
play(5, function() return shown.WndBattleSettlement ~= nil end)
step("close the result", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
play(3)
check("the clock is given back", pace.run == nil and field:GetTimeScale() == 1, field:GetTimeScale())
start()
check("the next fight has the chosen speed again", pace.rate() == 0.75 and not pace.run.paused and not pace.run.rush, pace.rate())
-- switched off in this fight: this one goes on, the next is the game's own
PLATES.press("0,75x")
if not PLATES.find("Tempo Arena: aktif") then PLATES.press("0,75x") end
check("it can be switched off", PLATES.press("Tempo Arena: aktif") and not pace.settings().on, pace.settings().on)
step("leave", function() shown.WndBattleFighting:OnPassClick({ sender = shown.WndBattleFighting.btnPass }) end, 0)
play(120, function() return result ~= nil end)
play(5, function() return shown.WndBattleSettlement ~= nil end)
step("close the result", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
play(3)
start()
check("switched off, the game's own clock runs", pace.run == nil and field:GetTimeScale() >= 1, field:GetTimeScale())
worldErrors(5)
report("pace")
