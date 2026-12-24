-- The arena screens that show an opponent before a fight must show the team that fights, at the power of the list.
dofile("crawl.lua")
local TEAM = { 10019, 20019, 30019, 40006, 50006 }      -- five factions and no one in front: the strengths say "weaker"
login(function(S)
    S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248
    S.heroes, S.nextHeroId = {}, 130
    for i, baseId in ipairs(TEAM) do S.heroes[100 + i] = { id = 100 + i, baseId = baseId, star = 13, lv = 248, lock = 0 } end
end)
local shown = live()
open("WndMainUI")
local Server = package.loaded["Offline/Server"]
local S, api = Server.Data(), Server.Api
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end

-- puts five of the heroes above into the team the arena fights with
local function field_team(first)
    local places = {}
    for pos = 1, 5 do places[pos] = (first + pos) .. "," .. pos .. ";" end
    S.formations[100].heroListStr = table.concat(places)
    S.formations[FORMATION_LOG_TYPE.Attack] = { heroListStr = table.concat(places) }
    api.roleRecord()      -- the power the list is made from
end
field_team(100)

local sent
Event.AddListener("ProtoID_GoToBattle", function(_, r) sent = r end)
-- the formation screen is opened on its own scene, which the harness cannot load
function SceneManager:LoadingEnvironment(_, _, _, done) if done then done() end end
local window = UIWindManage.GetWind
UIWindManage.GetWind = function(name)
    return window(name) or name == "WndMainUI" and { SetIsMoveOutScreen = function() end } or nil
end

open("ArenaMain")
step("arena tab", function() UIWindManage.GetWind("ArenaMain"):OnListMenuClick(ARENA_TAB.Arena) end)
local data = DataMgr.Get(ArenaData)
local targets = data:GetTargetList()
local list = UIWindManage.GetWind("ArenaMain").tbView[ARENA_TAB.Arena]
check("six opponents in the arena list", targets and #targets == 6 and list, targets and #targets)

local function sorted(ids) table.sort(ids) return table.concat(ids, " ") end
-- the heroes on the formation screen and its number
local function preview(index)
    step("challenge " .. index, function() list:OnClickChallenge(index) end)
    local screen = window("WndBattleFormation")
    local entity = screen and screen.ComFormationMonster.formationMonsterEntity
    local ids = {}
    for _, m in pairs(entity and entity:MonsterEntityList() or {}) do
        local id = tonumber(m.BaseId and m:BaseId() or m.baseId)
        if id and id > 10000 then ids[#ids + 1] = id end
    end
    local power = entity and tonumber(entity:Power())
    step("close the formation screen", function() UIWindManage.CloseWind("WndBattleFormation") end)
    return sorted(ids), power
end
local function popup(index)
    step("card " .. index, function()
        UIWindManage.ShowWind("ChatPlayerInfo", { data = data:GetTargetList()[index], type = OTHER_ROLE_INFO_TYPE.Arena,
            formationType = FORMATION_LOG_TYPE.Defense })
    end)
    local card, ids = window("ChatPlayerInfo"), {}
    for _, h in ipairs(card and card.tbHero or {}) do
        local id = tonumber(h.BaseId and h:BaseId() or h.baseId)
        if id and id > 10000 then ids[#ids + 1] = id end
    end
    step("close the card", function() UIWindManage.CloseWind("ChatPlayerInfo") end)
    return sorted(ids)
end

local function fighting()
    local ids = {}
    for _, u in ipairs(sent and sent.battleHeros or {}) do
        if u.side == 2 and u.objType == require("Battle.DefineEnum").EUnitType.Hero then ids[#ids + 1] = u.id end
    end
    return sorted(ids)
end

for _, index in ipairs({ 1, 4 }) do
    local seen, power = preview(index)
    local card = popup(index)
    local target, me = data:GetTargetList()[index], data:GetSelfData()
    local listed = tonumber(target:Power())
    sent = nil
    step("attack " .. index, function() HandlerArena.SendArenaAttack(target:RoleId(), target:Rank(), me:Rank()) end, 20)
    local real = fighting()
    check(index .. ": the formation screen shows the heroes that fight", seen == real and real ~= "", seen .. " / " .. real)
    check(index .. ": the opponent's card shows the heroes that fight", card == real, card .. " / " .. real)
    check(index .. ": the formation screen shows the power of the list", power and math.abs(power - listed) <= 5,
        tostring(power) .. " / " .. tostring(listed))
    step("leave " .. index, function()
        Battlefield:Instance():DestroyBattleFileZone(Battlefield:Instance():GetBattlefiledID(BattleType.ENArena))
        UIWindManage.CloseWind("WndBattleFighting")
    end)
end

report("rivals")
