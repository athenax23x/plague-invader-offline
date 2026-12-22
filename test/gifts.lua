-- Gift tables: independent entries, one random entry, and one entry per group.
dofile("lib.lua")
login()
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local api = package.loaded["Offline/Server"].Api
local function always(gift, tries, check)
    for _ = 1, tries do
        local list = api.giftRewards(gift)
        if not check(list) then return false, #list end
    end
    return true, tries
end
local function one(list) return #list == 1 end
expect("plain gift pays every entry", always(153091, 20, one))
expect("random hero gift pays exactly one", always(1001, 300, one))
expect("random part gift pays exactly one", always(601, 300, one))
local seen, kinds = {}, 0
for _ = 1, 600 do
    local r = api.giftRewards(1001)[1]
    if r and not seen[r.a] then seen[r.a], kinds = true, kinds + 1 end
end
expect("entries of linked rows are drawn too", kinds == 12, kinds)
expect("one entry of each group", always(381081, 100, function(list) return #list == 4 end))
local rare = 0
local good = always(970002, 2000, function(list)
    if #list == 2 then rare = rare + 1 end
    return list[1] and list[1].a == 319
end)
expect("a rare group is paid rarely", good and rare > 40 and rare < 180, rare)
local low, high = math.huge, 0
for _ = 1, 200 do
    for _, r in ipairs(api.giftRewards(700001)) do
        if r.a == 2 then low, high = math.min(low, r.b), math.max(high, r.b) end
    end
end
expect("amount between the two limits", low >= 40000 and high <= 50000 and high > low, low .. "-" .. high)
