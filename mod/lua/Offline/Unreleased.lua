-- Four heroes in the game's tables were never released: no name, model and skills borrowed from another hero.
-- The old server kept them hidden. Here every id that leads to one leads to the hero it borrows from.
local M = {}

-- unreleased hero -> the hero whose model and skills it borrows
M.heroes = { [20019] = 20014, [30019] = 30014, [40006] = 30014, [50006] = 30014 }

local items, skins = {}, {}
for fake, real in pairs(M.heroes) do
    local function short(id) return math.floor(id / 10000) * 100 + id % 100 end
    for _, first in ipairs({ 100000, 200000, 300000 }) do items[first + fake] = first + real end     -- hero, shards, 6 stars
    for _, first in ipairs({ 370000, 371000 }) do items[first + short(fake)] = first + short(real) end   -- 10 and 11 stars
    for lv = 1, 5 do items[11000000 + fake * 10 + lv] = 11000000 + real * 10 + lv end                -- portraits
    skins[100000 + fake] = 100000 + real
end

function M.hero(baseId) return M.heroes[baseId] or baseId end
function M.item(itemId) return items[tonumber(itemId) or 0] or itemId end

-- what the client asks for at login: heroes that open far in the future stay out of the book, shops and chests
function M.openList()
    local list, never = {}, 4102444800
    for baseId in pairs(M.heroes) do
        list[#list + 1] = { type = 1, heroId = baseId, openTime = never, openDay = 0, openLv = 0,
            shopTime = never, shopOpenDay = 0, giftTime = never, giftOpenDay = 0 }
    end
    return list
end

-- Saves of earlier builds: owned ones become the real hero and keep level, stars and gear. Returns how many heroes changed.
function M.upgrade(S)
    local changed = 0
    for id, h in pairs(S.heroes) do
        if M.heroes[h.baseId] then
            h.baseId = M.heroes[h.baseId]
            changed = changed + 1
            for _, own in pairs(S.progress and S.progress.potential and S.progress.potential[id] or {}) do
                own.skill = nil      -- a chosen skill can be one the real hero does not have
            end
            -- a team holds a hero only once
            for _, f in pairs(S.formations or {}) do
                local text, own, twin = tostring(f.heroListStr or ""), false, false
                for hid in text:gmatch("(%d+),%d+") do
                    local other = S.heroes[tonumber(hid)]
                    if tonumber(hid) == id then own = true
                    elseif other and other.baseId == h.baseId then twin = true end
                end
                if own and twin then
                    local kept = {}
                    for hid, pos in text:gmatch("(%d+),(%d+)") do
                        if tonumber(hid) ~= id then kept[#kept + 1] = hid .. "," .. pos .. ";" end
                    end
                    f.heroListStr = table.concat(kept)
                end
            end
        end
        if h.upStarExpend then
            h.upStarExpend = h.upStarExpend:gsub("(%d+),", function(item) return M.item(item) .. "," end)
        end
    end
    for fake, real in pairs(items) do
        if S.items and S.items[fake] then
            S.items[real], S.items[fake] = (S.items[real] or 0) + S.items[fake], nil
        end
    end
    local w = S.wishRecruit
    if w then
        w.wish1, w.wish2 = M.hero(w.wish1), M.hero(w.wish2)
        if w.wish1 == w.wish2 then w.wish2 = 0 end
    end
    local p = S.profile
    if p then
        for fake, real in pairs(M.heroes) do
            local a, b = "h" .. fake, "h" .. real
            if p.album and p.album[a] then p.album[b], p.album[a] = (p.album[b] or 0) + p.album[a], nil end
        end
        for fake, real in pairs(skins) do
            local a, b = "s" .. fake, "s" .. real
            if p.skins and p.skins[a] then p.skins[b], p.skins[a] = math.max(p.skins[b] or 0, p.skins[a]), nil end
            local lv = (tonumber(p.icon) or 0) - fake * 10
            if lv >= 1 and lv <= 5 then p.icon = real * 10 + lv end
        end
    end
    return changed
end

return M
