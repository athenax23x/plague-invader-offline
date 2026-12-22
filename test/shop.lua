dofile("lib.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 40, 10, 120 end)
local total, types = 0, {101,102,103,104,106,107,116,118,201,301}
for _, t in ipairs(types) do
  step("shop " .. t, function() HandlerShop.SendPushShopInfo(t) end)
  local e = DataMgr.Get(ShopData):GetEntityByType(t)
  local list = e and e:ShopItemList() or {}
  print("shop", t, "items", #list)
  if list[1] then step("buy " .. t, function() ShopModel.ShopBuy(list[1].shopId, 1) end) end
  total = total + #list
end
step("refresh", function() HandlerShop.SendRefreshShop(101) end)
print("total", total, "shop buys counted", package.loaded["Offline/Server"].Data().stats.shopBuy)
report("shop")
