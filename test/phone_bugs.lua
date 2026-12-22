-- Bugs seen on the phone with build 3: black screen after a stage battle, empty faction cards.
dofile("crawl.lua")
login()
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end

-- The battle window shows an icon for every fighting leader, so that leader needs a hero config.
local function leader(label)
    HandlerWorld.SendChallengeBoss()
    frames(40)
    local unit = DataMgr.Get(BattleData):GetAttackerTeamEnetity(fightId(BattleType.EBoss), 1):LeaderAttrEntity(1)
    local fights = unit:IsFighting()
    expect("battle window can open, " .. label, not fights or ConfigMgr.Get(ConfigData.BaseHero):GetById(unit:CfgID()) ~= nil,
        "leader " .. tostring(unit:CfgID()) .. ", fights " .. tostring(fights))
end
leader("no mecha")

-- Faction picker
local good, err = pcall(function()
    local cls = require(uiTable.DrawCardCamp.script)
    local open = DataMgr.Get(RoleData):DrawCardEntity():OpenCampList()
    for _, camp in ipairs({ CAMP_TYPE.Camp1, CAMP_TYPE.Camp2, CAMP_TYPE.Camp3 }) do
        assert(cls.IsInOpen({ tbOpenCamp = open }, camp) == 1, "faction " .. camp .. " is closed")
    end
end)
expect("faction cards are filled and open", good, err)
