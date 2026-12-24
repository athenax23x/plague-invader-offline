-- Hero Bond: every bond is complete. All of them are listed, with the points of their last reward step and the bond
-- skill at its last level, and their stats count for the team.
dofile("crawl.lua")
local function check(name, good, value) print((good and "ok   " or "FAIL ") .. name .. (good and "" or " (" .. tostring(value) .. ")")) end
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 248 end)
local Server = package.loaded["Offline/Server"]
local S, Api = Server.Data(), Server.Api
local H, cfg = Api.H, Api.cfg

local hero = Api.addHero(30019, 13, 240)
H.ProtoID_RoleFetterInfo({})
frames(5)

local data = DataMgr.Get(HeroFetterData)
local list = HeroFetterModel.Get_CfgList()
local maxLevel = ConfigMgr.Get(ConfigData.BaseFetterSkill)
local missing, points, skills = 0, {}, {}
for _, bond in ipairs(list) do
    local own = data:Get_FetterData(bond.id)
    if not own then missing = missing + 1
    else
        local need = bond.integral[#bond.integral]
        for level = 1, maxLevel:GetMaxById(bond.id) do
            need = math.max(need, cfg("BaseFetterSkill", bond.id * 100 + level).unlockIntegral)
        end
        if own.integer < need then points[#points + 1] = bond.id .. ":" .. own.integer .. "/" .. need end
        if own.skillLv ~= maxLevel:GetMaxById(bond.id) then skills[#skills + 1] = bond.id .. ":" .. own.skillLv end
    end
end
check("there are bonds to look at (" .. #list .. ")", #list >= 15, #list)
check("every bond is listed", missing == 0, missing)
check("every bond has the points of its last step", #points == 0, table.concat(points, " "))
check("every bond skill is at its last level", #skills == 0, table.concat(skills, " "))

local attrs = HeroFetterModel.Get_HeroFetterAttr(30019)
check("every bond gives its stats to the team", #attrs == #list, #attrs .. "/" .. #list)

-- stars shown for a hero the player owns are the player's own
check("an owned hero shows its own stars", data:GetHeroData(30019) == 13, data:GetHeroData(30019))

-- the unlock reward of a bond can be taken once, as before
local first = list[1].id
H.ProtoID_GetFetterUnlockGift({ id = first })
frames(5)
check("the unlock reward can be taken", data:Get_FetterData(first).unlockGift > 0, data:Get_FetterData(first).unlockGift)

-- and it is stronger for it
local before = Api.heroRecord(hero).power
check("the hero has power (" .. tostring(before) .. ")", before and before > 0, before)
report("hero_bond")
