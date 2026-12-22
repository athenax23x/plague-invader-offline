-- every button that leads to a shop must open the shop it names, already on the first visit
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 100, 10, 150 end)
live()
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end
local data = DataMgr.Get(ShopData)
for _, style in ipairs({ SHOP_STYLE.City, SHOP_STYLE.Special, SHOP_STYLE.Friend }) do
    for _, shop in ipairs(data:GetShopMenuListByStyle(style)) do
        local system = data.shopTabOpenMap[shop]
        if system and RoleSystemOpenModel.CheckSystemOpenByType(system, false, false) then
            step("shop " .. shop, function() UIWindManage.ShowWind("WndShopMain", { type = shop, style = style }) frames(5) end)
            local w = UIWindManage.GetWind("WndShopMain")
            expect("shop " .. shop .. " opens its own page", w.curShopType == shop, w.curShopType)
            expect("shop " .. shop .. " has goods", w.shopList and #w.shopList > 0, w.shopList and #w.shopList)
            UIWindManage.CloseWind("WndShopMain")
        end
    end
end
report("shop_tabs")
