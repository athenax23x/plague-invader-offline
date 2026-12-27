-- Real fights in every mode, from start to result: 2x, 3x and auto are pressed, skills are used, the game is paused,
-- and the result screen goes on to the next fight. Optional arguments: mode, fights per mode, random seed, hero level
-- (a low level loses fights: revives, lost results), "new" for an account that has not won a stage yet.
dofile("crawl.lua")
dofile("world.lua")
arg = arg or {}
local only, rounds, seed, heroLevel = arg[1] and arg[1]:gsub("_", " "), tonumber(arg[2]) or 3, tonumber(arg[3]) or 1, tonumber(arg[4]) or 300
if only == "all" then only = nil end
math.randomseed(seed)
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 200
    if arg[5] == "new" then S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 1, 0, 1 end
    S.heroes, S.nextHeroId = {}, 100
    local list = {}
    for pos, baseId in ipairs({ 30014, 40002, 50004, 40003, 50006 }) do
        S.heroes[100 + pos] = { id = 100 + pos, baseId = baseId, star = heroLevel < 200 and 6 or 13, lv = heroLevel, lock = 0 }
        list[pos] = (100 + pos) .. "," .. pos .. ";"
    end
    S.nextHeroId = 110
    -- every hero in random gear: a whole set, two watches with their skills, a toy
    if heroLevel >= 200 then
        local function rows(name) local t, out = ConfigMgr.Get(ConfigData[name]), {} for i = 1, t:GetCount() do out[i] = t:GetByIndex(i) end return out end
        local sets, skills, toys = rows("BaseEquipmentSet"), {}, {}
        for _, c in ipairs(rows("BaseEquipSkillRandom")) do if c.group == 4 then skills[#skills + 1] = c.skillId end end
        for _, c in ipairs(rows("BaseToyStar")) do if c.starLv > 0 then toys[#toys + 1] = c end end
        local G = { seq = 1000000, rune = {}, equip = {}, toy = {} }
        S.gear = G
        local function put(kind, g) G.seq = G.seq + 1 g.id, g.star, g.count = G.seq, g.star or 0, 1 G[kind][g.id] = g end
        for hero = 101, 105 do
            local pick = sets[math.random(11)]
            for _, c in ipairs(sets) do
                if c.setId == pick.setId then
                    put("rune", { heroId = hero, equipId = c.equipPool, quality = c.setType, setId = c.id, setStar = 5, starExp = 0 })
                end
            end
            for part = 5, 5 do
                put("equip", { heroId = hero, equipId = part * 100 + 1, quality = 8, skills = { skills[math.random(#skills)], skills[math.random(#skills)] } })
            end
            local toy = toys[math.random(#toys)]
            put("toy", { heroId = hero, toyId = toy.toyId, star = toy.starLv })
        end
    end
    S.formations[100].heroListStr = table.concat(list)
    S.carrier = { level = 100, star = 3, evolveRank = math.random(1, 9), smallGrade = 0, transformRank = 1, gemLv = 0,
        skinId = 0, carPoint = 0, taskGroup = 1, claimed = {}, skins = {} }
end)
local shown = live()
open("WndMainUI")
LOGS = {}
local field, game = Battlefield:Instance(), GameMain:Instance()
local function expect(what, good, value) if not good then print("FAIL " .. what .. " (" .. tostring(value) .. ")") end return good end

local revives = 0
-- the Titan Behemoth comes by itself once its button is on
local behemoths, due = 0, 0
local manager = require("Battle.Logic.BehemothMgr")
local autoCreate = manager.CheckAutoCreate
function manager:CheckAutoCreate()
    local index = BattleHelperUtility:GetBFZoneIndex(self._battlefiledID)
    local team = DataMgr.Get(BattleData):GetAttackerTeamEnetity(self._battlefiledID, index)
    if PlayerPrefsModel.GetBattleAutoBehemoth() == 1 and team:BehemothAttrEntity() then due = due + 1 end
    return autoCreate(self)
end
WindEvent.AddListener(BattleHelperUtility.WND_EVENT_BEHEMOTHPOPUPUI, function() behemoths = behemoths + 1 end)
PlayerPrefsModel.SetBattleAutoBehemoth(1)
-- what the player closes by hand
local function popups()
    local talk = shown.WndTalkMain
    if talk then
        if talk.data.finishFunc then step("talk", function() talk.data.finishFunc(0) end, 0) end
        UIWindManage.HideWind("WndTalkMain")
    end
    if shown.WndBattleRelive and not shown.WndCommonTip then
        revives = revives + 1
        if math.random(3) == 1 then step("no revive", function() shown.WndBattleRelive:OnBtnReturnClick() end, 0)
        else step("revive", function() shown.WndBattleRelive:OnBtnComfirmClick() end, 0) end
        if shown.WndCommonTip then
            step("pay the revive", function() shown.WndCommonTip.data.sureFun(true) end, 0)
            UIWindManage.HideWind("WndCommonTip")
        end
    end
    local cheers = shown.WndExpeditionCheers
    if cheers then
        if cheers.clickMask then
            step("pick a buff", function() cheers:OnBuffClick({ sender = cheers.listBuff:GetChildAt(0) }) end, 0)
        else UIWindManage.HideWind("WndExpeditionCheers") end
    end
    if shown.WndSystemOpen and field:GetCurBattlefiledID() < 1000 then UIWindManage.HideWind("WndSystemOpen") end
end
local pressed = {}
local function press(what)
    local wnd = shown.WndBattleFighting
    if not wnd then return end
    if shown.WndBattlePause then
        step("resume", function() shown.WndBattlePause:OnBtnContinueClick() end, 0)
        expect("resume works", not field:IsPause(), "")
        return
    end
    pressed[what] = (pressed[what] or 0) + 1
    if what == "speed" then
        local before, state = field:GetTimeScale(), wnd.btnSpeed.sTag
        step("speed", function() wnd:OnBtnSpeedClick({ sender = wnd.btnSpeed }) end, 0)
        expect("the speed button changes the speed", state ~= "" or field:IsPause() or field:GetTimeScale() ~= before, before)
    elseif what == "auto" then
        local before, state = game:SkillTag(), wnd.btnAuto.sTag
        step("auto", function() wnd:OnBtnAutoClick({ sender = wnd.btnAuto }) end, 0)
        if not BattleTypeModel.PVP[wnd._battleType] then
            expect("the auto button changes auto", state ~= "" or game:SkillTag() ~= before, before)
        end
    elseif what == "behemoth" then
        if wnd.btnAutoBehemoth.visible then
            for _ = 1, 2 do step("auto behemoth", function() wnd:OnBtnAutoBehemothClick({ sender = wnd.btnAutoBehemoth }) end, 0) end
        end
    elseif what == "pause" then step("pause", function() wnd:OnBtnPauseClick() end, 0)
    elseif what == "skip clip" then step("skip clip", function() wnd:OnSkillShowSkip() end, 0)
    else for _, btn in pairs(wnd._btnUnits) do step("skill", function() wnd:OnBtnUnitSkillClick({ sender = btn }) end, 0) end end
end

local function running(kind)
    local prepare = package.loaded["Offline/Server"].Api.prepare
    if prepare and prepare.on then prepare.finish() end          -- the Arena waits for the player's places
    local id = field:GetBattlefiledID(kind)
    local zone = field:GetBFZone(id)
    return zone and zone._bfZoneState == 5 and shown.WndBattleFighting and id
end
local function fight(name, kind, start)
    if only and only ~= name then return end
    local last = nil
    behemoths, due = 0, 0
    step(name .. ": start", start, 0)
    for round = 1, rounds do
        play(20, function() popups() local id = running(kind) return id and id ~= last end)
        local id = running(kind)
        if not expect(name .. ": fight " .. round .. " starts", id and id ~= last, id) then return worldErrors(5) end
        last = id
        local buttons = { "speed", "auto", "pause", "skill", "behemoth" }
        local took = play(180, function()
            popups()
            if shown.WndBattlePause or math.random(40) == 1 then press(buttons[math.random(#buttons)]) end
            -- an expedition goes straight on to the next fight, without a result screen
            return shown.WndBattleSettlement or field:GetBattlefiledID(kind) ~= id
        end)
        local result = shown.WndBattleSettlement
        print(string.format("%s fight %d: %.0f s, result %s, x%s, auto %s", name, round, took,
            tostring(result and result.type), field:GetTimeScale(), game:SkillTag()))
        if not result and kind == BattleType.EExpedition and field:GetBattlefiledID(kind) ~= id then goto next end
        if not expect(name .. ": result is shown", result, (field:GetBFZone(id) or {})._bfZoneState) then return worldErrors(5) end
        -- the countdown on the result screen starts the next fight; otherwise the player goes back
        play(6, function() popups() return not shown.WndBattleSettlement end)
        if shown.WndBattleSettlement then step(name .. ": close", function() shown.WndBattleSettlement:OnCloseClick() end, 0) end
        play(3, function() popups() return not shown.WndBattleSettlement end)
        expect(name .. ": result is closed", not shown.WndBattleSettlement, "")
        play(1, popups)
        if round < rounds and field:GetBattlefiledID(kind) < 0 then step(name .. ": start again", start, 0) end
        ::next::
    end
    -- leave with each button of the pause menu
    for _, way in ipairs({ "OnBtnCloseClick", "OnBtnCutoutClick", "OnBtnRestartClick" }) do
        play(20, function() popups() return running(kind) or field:GetBattlefiledID(kind) < 0 end)
        if field:GetBattlefiledID(kind) < 0 then
            step(name .. ": start for " .. way, start, 0)
            play(20, function() popups() return running(kind) end)
        end
        local id = running(kind)
        if not expect(name .. ": fight for " .. way, id, id) then return worldErrors(5) end
        local battleView = shown.WndBattleFighting
        press("pause")
        if shown.WndBattlePause then
            step(name .. ": " .. way, function() shown.WndBattlePause[way](shown.WndBattlePause) end, 0)
            play(4, function()
                popups()
                if shown.WndCommonTip then shown.WndCommonTip.data.sureFun(false) UIWindManage.HideWind("WndCommonTip") end
            end)
            if shown.WndBattleSettlement then
                step(name .. ": close", function() shown.WndBattleSettlement:OnCloseClick() end, 0)
                play(3, popups)
            end
            expect(name .. ": " .. way .. " ends the fight", field:GetBattlefiledID(kind) < 0, field:GetBattlefiledID(kind))
            expect(name .. ": " .. way .. " closes the windows", not shown.WndBattleFighting and not shown.WndBattlePause
                and not shown.WndBattleSettlement, "")
            if way == "OnBtnCloseClick" then
                -- Destroy clears the type-to-zone mapping before the last UI notification.
                local ok, err = pcall(battleView.PutAwayView, battleView)
                expect(name .. ": late put-away is safe after close", ok, err)
            end
        end
    end
    if arg[5] ~= "new" and BattleFormationModel.CheckBattleTypeMonster(kind) then
        print(name .. ": Behemoth joined " .. behemoths .. " times, " .. due .. " times it was due")
        expect(name .. ": the Behemoth joins", behemoths >= due, behemoths .. " of " .. due)
    end
    expect(name .. ": nothing is waiting", next(ServerModel.CacheCountMap) == nil, next(ServerModel.CacheCountMap))
    worldErrors(5)
end

fight("campaign", BattleType.EBoss, function() HandlerWorld.SendChallengeBoss() end)
fight("tower", BattleType.EMainTower, function()
    CampTowerModel.SetCampType(99)
    HandlerCampTower.SendCampTowerChallenge(99, (package.loaded["Offline/Server"].Data().tower.camp99 or 0) + 1)
end)
fight("hero campaign", BattleType.EHeroBattle, function()
    DataMgr.Get(HeroBattleData):SetChapterBattleId(1, 1)
    HandlerHeroBattle.SendAttack(101)
end)
fight("story", BattleType.HeroMemory, function()
    HandlerHeroMemory.SendUnlockGroup(1)
    local order = HeroMemoryModel.GetHeroMemory_Order() + 1
    DataMgr.Get(HeroMemoryData):SetNextParam(3, order)
    HandlerHeroMemory.SendFightHeroMemoryPoint(300 + order)
end)
fight("arena", BattleType.ENArena, function()
    HandlerArena.SendGetArenaAttack()
    play(1)
    local target = DataMgr.Get(ArenaData):GetTargetList()[1]
    HandlerArena.SendArenaAttack(target:RoleId(), target:Rank(), DataMgr.Get(ArenaData):GetSelfData():Rank())
end)
fight("expedition", BattleType.EExpedition, function()
    local wave = DataMgr.Get(ExpeditionData):GetRoleExpedition().wave + 1
    local row = ConfigMgr.Get(ConfigData.BaseExpedition):GetById(1000 + wave)
    HandlerExpedition.SendExpeditionBattleBegin(1, row.wave, wave)
end)
fight("march", BattleType.ECampaian, function()
    local data = DataMgr.Get(ChampionData)
    local node = data:GetRoleChampion().nodeId + 1
    if data:GetDifficulty() == 0 then HandlerServer.SendClientCall(netEventIDs.ProtoID_CampaignSetDifficulty, "difficulty", 1) play(1) end
    local done, target, team = package.loaded["Offline/Server"].Data().march.stages[node].done, nil, nil
    for slot = 3, 1, -1 do
        if done[slot] == 0 then target = slot end
        if not data:CheckFormationIsUse(139 + slot) then team = 139 + slot end
    end
    HandlerChampion.SendChampionChallenge(100 + node, target, team)
end)
fight("world boss", BattleType.EWorldBoss, function()
    local S = package.loaded["Offline/Server"].Data()
    -- heroes on the bench are sent in while the fight goes on
    local bench = {}
    for i, baseId in ipairs({ 30014, 40002, 50004, 40003, 50006, 30014 }) do
        S.heroes[200 + i] = S.heroes[200 + i] or { id = 200 + i, baseId = baseId, star = 13, lv = 300, lock = 0 }
        bench[i] = (200 + i) .. "," .. i .. ";"
    end
    S.formations[181] = { type = 181, heroListStr = table.concat(bench) }
    HandlerWorldBoss.SendGetWorldBossList() play(1)
    S.worldBoss.tries = 3
    HandlerWorldBoss.SendFightWorldBoss(S.worldBoss.id)
end)
fight("hero photo", BattleType.EHeroPhoto, function()
    local S = package.loaded["Offline/Server"].Data()
    S.formations[120] = { type = 120, heroListStr = "", supportHeroListStr = "510014,1;550001,2;620015,3;530014,4;560001,5;" }
    local photo = 1
    while S.events.photos["p" .. photo] do photo = photo + 1 end
    if photo > 7 then S.events.photos, photo = {}, 1 end
    print("photo " .. photo)
    HandlerHeroPhoto.SendHeroPhotoFight(9401, photo)
end)
print(string.format("pressed: speed %d, auto %d, pause %d, skill %d; mecha clips %d, revives %d", pressed.speed or 0, pressed.auto or 0,
    pressed.pause or 0, pressed.skill or 0, WORLD.clips or 0, revives))
local seen = {}
for _, line in ipairs(LOGS) do
    local text = tostring(line):sub(1, 250)
    if text:sub(1, 1) == "E" and not seen[text] then seen[text] = true print("LOG " .. text) end
end
report("fights")
