-- Requests and saves that do not add up: refused without a trace, never paid, never a crash.
dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 40, 10, 150 end)
local shown = live()
local Server = package.loaded["Offline/Server"]
local api = Server.Api
local S = Server.Data()
local ID = 10000000
local function expect(what, good, value) print((good and "ok   " or "FAIL ") .. what .. " (" .. tostring(value) .. ")") end

-- the answer to one request: worked or not, what came with it, the code; a crash in the handler counts as neither
local function answer(protocol, ask)
    local code, result
    local function listen(c, r) code, result = c, r or {} end
    Event.AddListener(protocol, listen)
    local good, err = pcall(ask)
    frames(3)
    Event.RemoveListener(protocol, listen)
    if not good then print("FAIL " .. protocol .. " " .. tostring(err)) end
    if result and result.msg == "offline error" then return nil, {}, "crash" end
    return code == 1, result or {}, code
end
local function ask(protocol, ...)
    local values, n = { ... }, select("#", ...)
    return answer(protocol, function() HandlerServer.SendClientCall(netEventIDs[protocol], unpack(values, 1, n)) end)
end
local function count(list, id)
    local n = 0
    for _, r in ipairs(list or {}) do if r.a == id then n = n + r.b end end
    return n
end
local function items(id) return S.items[id] or 0 end
local function flat(v)
    if type(v) ~= "table" then return tostring(v) end
    local keys, out = {}, {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. flat(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end
-- the clock of the phone, moved by whole days
local realTime, shift = os.time, 0
os.time = function(t) if t then return realTime(t) end return realTime() + shift * 86400 end
local BROKEN = { 0, -5, 0.5, 1.5, "abc", 0 / 0, math.huge, -math.huge }

---------------------------------------------------------------- paying
S.items[203] = 4
expect("an item listed twice needs both amounts", api.pay("203#203", "3#3") == false and items(203) == 4, items(203))
S.items[203] = 6
expect("and takes both amounts", api.pay("203#203", "3#3") == true and items(203) == 0, items(203))
S.items[203], S.items[708] = 5, 1
expect("one short item: nothing is taken", api.pay("203#708", "2#2") == false and items(203) == 5 and items(708) == 1, items(203))
for _, wrong in ipairs({ "-3", "1e+15", "inf", "x", -3, 0.5, math.huge, 0 / 0, 1e15 }) do
    expect("amount " .. tostring(wrong) .. " is refused", api.pay(203, wrong) == false and items(203) == 5, items(203))
end
expect("an item without an amount is refused", api.pay("203#708", "1") == false and items(203) == 5, items(203))
expect("a list is refused", api.pay({ { a = 203, b = 1 } }) == false and items(203) == 5, items(203))
expect("nothing to pay is fine", api.pay("", "") == true and api.pay(nil, nil) == true and api.pay(0, 0) == true, "")
expect("numbers work like texts", api.pay(203, 2) == true and items(203) == 3, items(203))
local portrait = "ProtoID_ActiveHeadSkin"      -- paid with a list once, which took nothing
S.items[11400011] = nil
expect("a portrait without its item stays locked", ask(portrait, "id", 1400011) == false and not S.profile.skins.s140001, "")
S.items[11400011] = 1
expect("a portrait uses its item up", (ask(portrait, "id", 1400011)) and S.profile.skins.s140001 == 1 and items(11400011) == 0, items(11400011))
expect("diamonds never run out", api.pay(MONEY_TYPE.Diamond, 999999999) == true, "")

---------------------------------------------------------------- collectibles
local BULLET, CHIP = 2004010, 251         -- "Revenge Bullet" is made from "Blue Collectibles"
local exchange = "ProtoID_TransformSecretTreasure"
local function trade(wanted, chip, n) return ask(exchange, "treasureItem", wanted, "universalItemId", chip, "count", n) end
api.grant({ { a = BULLET, b = 1 }, { a = CHIP, b = 5 } })
frames(5)
local bullets = items(BULLET)
UIWindManage.ShowWind("WndSecretTreasureExchange", { id = 4001, quality = 4, chipData = api.cfg("BaseItem", CHIP) })
frames(5)
local window = shown.WndSecretTreasureExchange
expect("the exchange window opens", window ~= nil, "")
window.ComSlider.data = { value = 3 }
window:RefreshSliderNum()
local good = answer(exchange, function() window:OnSureClick() end)
expect("the window turns 3 general collectibles into 3 of the one shown", good and items(CHIP) == 2 and items(BULLET) == bullets + 3,
    items(CHIP) .. " left, " .. items(BULLET) - bullets .. " made")
local before = flat(S.items)
local function untouched(what, worked, _, code)
    expect(what .. ": refused, nothing changes", worked == false and flat(S.items) == before, tostring(code))
end
untouched("more than there are", trade(BULLET, CHIP, 3))
untouched("diamonds as the material", trade(BULLET, MONEY_TYPE.Diamond, 500))
untouched("diamonds for any item", trade(MONEY_TYPE.Diamond, 203, 500))
untouched("an ordinary item as the result", trade(203, CHIP, 1))
untouched("the material of another quality", trade(2006010, CHIP, 1))
untouched("the wrong way round", trade(CHIP, BULLET, 1))
untouched("nothing named", ask(exchange))
for _, n in ipairs(BROKEN) do untouched("exchange " .. tostring(n), trade(BULLET, CHIP, n)) end
untouched("exchange 1e15", trade(BULLET, CHIP, 1e15))
untouched("exchange with a broken id", trade(0 / 0, CHIP, 1))

---------------------------------------------------------------- using items
local use = "ProtoID_UseItemGift"
local function open(id, n, picks, numbers)
    return ask(use, "id", ID + id, "count", n, "chooseItemIDList", picks, "chooseCountList", numbers)
end
S.items[708] = 2
before = flat(S.items)
for _, n in ipairs(BROKEN) do untouched("use " .. tostring(n) .. " boxes", open(708, n)) end
untouched("use 10 of 2 boxes", open(708, 10))
untouched("use a broken id", ask(use, "id", 0 / 0, "count", 1))
local worked, result = open(708, 2)
expect("both boxes at once", worked and items(708) == 0 and count(result.rewardList, 707) > 0, items(708))

-- choice boxes: one entry for each box
local BOX, A, B = 736, nil, nil
local gift = api.cfg("BaseGift", tonumber(api.cfg("BaseItem", BOX).effectValue1))
A, B = tonumber(gift.item1), tonumber(gift.item2)
local a, b = tonumber(gift.minNum1), tonumber(gift.minNum2)
local function fill(n) S.items[BOX], S.items[A], S.items[B] = n, nil, nil before = flat(S.items) end
fill(5)
worked, result = open(BOX, 5, { A }, { 1 })
expect("5 boxes the way the window sends them", worked and count(result.rewardList, A) == 5 * a and items(BOX) == 0 and items(A) == 5 * a, items(A))
fill(5)
worked = open(BOX, 5, { A }, { 5 })
expect("5 boxes with the number spelled out pay the same", worked and items(BOX) == 0 and items(A) == 5 * a, items(A))
fill(5)
worked = open(BOX, 5, { A, B }, { 2, 3 })
expect("5 boxes shared by two picks", worked and items(BOX) == 0 and items(A) == 2 * a and items(B) == 3 * b, items(A) .. ", " .. items(B))
fill(1)
untouched("999 entries from one box", open(BOX, 1, { A }, { 999 }))
untouched("the same entry twice from one box", open(BOX, 1, { A, A }, { 1, 1 }))
untouched("the same entry twice without numbers", open(BOX, 1, { A, A }))
untouched("two entries from one box", open(BOX, 1, { A, B }, { 1, 1 }))
untouched("an entry the box does not have", open(BOX, 1, { 203 }, { 1 }))
untouched("no choice", open(BOX, 1, {}, {}))
for _, n in ipairs(BROKEN) do untouched("choice box, number " .. tostring(n), open(BOX, 1, { A }, { n })) end
fill(3)
untouched("fewer picks than boxes", open(BOX, 3, { A, B }, { 1, 1 }))
S.items[BOX] = nil

---------------------------------------------------------------- shops
local buy = "ProtoID_ShopBuy"
local function order(ids, numbers) return ask(buy, "shopIdList", ids, "numberList", numbers) end
local function stock(shopType) ask("ProtoID_PushShopInfo", "shopType", shopType) return S.shop[shopType].items end
local limited, unlimited
for _, shopType in ipairs({ 101, 102, 103, 104, 106, 107, 116, 118, 201 }) do
    for _, item in ipairs(stock(shopType)) do
        local row = api.cfg("BaseShop", item.shopId)
        local kind = api.cfg("BaseItem", row.itemID).type
        local plain = kind ~= ITEM_TYPE.Hero and not api.grantByType[kind] and not api.isCurrency(row.itemID)
        if plain and item.leftCnt >= 1 and not limited then limited = { item = item, row = row } end
        if plain and item.leftCnt < 0 and not unlimited then unlimited = { item = item, row = row } end
    end
end
expect("a limited and an unlimited thing for sale", limited and unlimited, limited and limited.row.id)
local L, U = limited.row, unlimited and unlimited.row
local HERO = 401001
expect("a hero for sale", api.cfg("BaseItem", api.cfg("BaseShop", HERO).itemID).type == ITEM_TYPE.Hero, HERO)
local function world() return flat({ S.items, S.shop, S.heroes, (S.stats or {}).shopBuy }) end
local function refused(what, worked, _, code)
    expect(what .. ": refused, nothing changes", worked == false and world() == before, tostring(code))
end
before = world()
for _, n in ipairs(BROKEN) do
    refused("buy " .. tostring(n) .. " of a limited thing", order({ L.id }, { n }))
    refused("buy " .. tostring(n) .. " of an unlimited thing", order({ U.id }, { n }))
end
refused("buy -5 as a text", order(tostring(L.id), "-5"))
refused("buy more than the stock", order({ L.id }, { limited.item.leftCnt + 1 }))
refused("the stock split over two lines", order({ L.id, L.id }, { limited.item.leftCnt, 1 }))
refused("a thing that does not exist", order({ 99999999 }, { 1 }))
refused("nothing", order({}, {}))
refused("a good line, then too many heroes", order({ L.id, HERO }, { 1, Server.HERO_CAP }))
refused("a good line, then nonsense", order({ L.id, U.id }, { 1, 0 }))
refused("a good line, then an unknown thing", order({ L.id, 99999999 }, { 1, 1 }))
local owned = 0
for _ in pairs(S.heroes) do owned = owned + 1 end
local half = math.floor((Server.HERO_CAP - owned) / 2) + 1
refused("heroes above the limit together", order({ HERO, HERO + 1 }, { half, half }))

local left, had = limited.item.leftCnt, items(L.itemID)
worked, result = order({ L.id, U.id }, { 1 })
expect("two lines, the second without a number", worked and #result.rewardList == 2 and limited.item.leftCnt == left - 1
    and result.rewardList[2].b == U.itemNum, worked and #result.rewardList)
expect("the goods arrive", L.itemID == U.itemID or items(L.itemID) == had + L.itemNum, items(L.itemID))
-- no shop coin can run out, so one is made finite for this: the whole order is paid, or nothing
local isCurrency, coin = api.isCurrency, 203
local first, second = api.cfg("BaseShop", 402001), api.cfg("BaseShop", 402002)
local coinA, coinB, numA, numB = first.cointype, second.cointype, first.coinNum, second.coinNum
first.cointype, second.cointype, first.coinNum, second.coinNum = coin, coin, 3, 3
S.items[coin] = 4
before = world()
refused("two lines that cost more than there is", order({ 402001, 402002 }, { 1, 1 }))
S.items[coin] = 6
worked = order({ 402001, 402002 }, { 1, 1 })
expect("two lines are paid together", worked and items(coin) == 0, items(coin))
first.cointype, second.cointype, first.coinNum, second.coinNum = coinA, coinB, numA, numB

---------------------------------------------------------------- chapter boxes
local box = "ProtoID_ReceiveChapterBox"
local function chapterBox(id) local _, r, code = ask(box, "baseId", id) return code == "crash" and -1 or #(r.rewardList or {}) end
local at = S.chapter
UIWindManage.ShowWind("WndChapterReward", {})          -- the answer is shown in this window
frames(5)
local points = api.cfg("BaseChapter", 10).pointNum
at.curChapter, at.curFloor, at.drawChapterBoxListStr = 1, 0, ""
expect("no box of a chapter far ahead", chapterBox(10) == 0 and at.drawChapterBoxListStr == "", at.drawChapterBoxListStr)
at.curChapter, at.curFloor = 10, points - 1
expect("no box before the last stage", chapterBox(10) == 0 and at.drawChapterBoxListStr == "", at.drawChapterBoxListStr)
expect("the box of the chapter before", chapterBox(9) > 0, at.drawChapterBoxListStr)
at.curFloor = points
api.pushOpen()
ask("ProtoID_PushChapterInfo")
expect("the client agrees that chapter 10 is cleared", ChapterModel.GetChapterState(10) == 1, ChapterModel.GetChapterState(10))
expect("the box after the last stage", chapterBox(10) > 0, at.drawChapterBoxListStr)
expect("only once", chapterBox(10) == 0, at.drawChapterBoxListStr)
expect("a broken id", chapterBox("x") == 0 and chapterBox(0 / 0) == 0 and chapterBox(nil) == 0, "")
at.curChapter, at.curFloor = 40, 10
UIWindManage.HideWind("WndChapterReward")

---------------------------------------------------------------- hero book, mail
local book = "ProtoID_GetHeroRollbackGift"
local function bookGift(kind, id) return ask(book, "type", kind, "baseId", id) end
before = flat({ S.misc and S.misc.book, S.bookStar })
local function noGift(what, worked, _, code)
    expect(what, worked == false and flat({ S.misc and S.misc.book, S.bookStar }) == before, tostring(code))
end
noGift("hero book: nothing named", ask(book))
noGift("hero book: a text", bookGift("a", "b"))
noGift("hero book: unknown page and hero", bookGift(9999, 99999999))
noGift("hero book: unknown hero", bookGift(ATLAS_TYPE.Hero, 99999999))
noGift("hero book: unknown page", bookGift(9999, 10001))
local stars = S.bookStar or 0
expect("hero book: a real one", (bookGift(ATLAS_TYPE.Hero, 10001)) and S.bookStar == stars + 1, S.bookStar)
expect("hero book: once", bookGift(ATLAS_TYPE.Hero, 10001) == false and S.bookStar == stars + 1, S.bookStar)

api.mail("Empty", "nothing inside", nil)
local letter = S.mail[1]
expect("a letter without a gift says so", type(letter.gift) == "table" and #letter.gift == 0, letter.gift)
ask("ProtoID_GetMailList")
letter.gift = nil                                      -- as an older save can have it
expect("mail without a gift", (ask("ProtoID_ReceiveMailGift", "mailId", letter.id)) and letter.state == 2, letter.state)
api.mail("Empty", "nothing inside", nil)
api.mail("Full", "", { { a = 203, b = 2 } })
ask("ProtoID_GetMailList")
S.mail[2].gift = nil
had = items(203)
expect("and among others", (ask("ProtoID_ReceiveAllMailGift")) and items(203) == had + 2 and S.mail[2].state == 2, items(203) - had)

---------------------------------------------------------------- the clock is set back
local banner = 10101
local func = api.cfg("BaseRecruit", banner).funcType
ask("ProtoID_DrawCard", "baseId", banner)
ask("ProtoID_MoneyExchange", "exchangeType", 1)
api.event("quickAfk")
expect("signed in", (ask("ProtoID_SignInReward")), S.signIn.no)
S.shop = {}
stock(101)[1].leftCnt = 0
S.monthCards = { c1 = { untilTime = os.time() + 20 * 86400 } }
expect("today's card gift", (ask("ProtoID_GetMonthFundGift", "id", 1)), S.monthCards.c1.day)
S.tasks.weekValue = 55
local today = os.date("%Y%m%d")
local function daily()
    ask("ProtoID_MoneyExchangeInfo") ask("ProtoID_RoleDailyTaskList") ask("ProtoID_RoleDailyTaskActivity")
    return { signed = S.signIn.no, exchange = S.misc.exchange.used[1], goods = stock(101)[1].leftCnt,
        quick = S.tasks.daily.quickAfk or 0, week = S.tasks.weekValue }
end
before = flat(daily())
for _, days in ipairs({ -1, -10, -400 }) do
    shift = days
    expect(days .. " days: nothing starts again", flat(daily()) == before, flat(daily()))
    expect(days .. " days: no second sign-in", ask("ProtoID_SignInReward") == false, S.signIn.no)
    expect(days .. " days: no second card gift", ask("ProtoID_GetMonthFundGift", "id", 1) == false, S.monthCards.c1.day)
    ask("ProtoID_DrawCard", "baseId", banner)
end
expect("the draws of the day go on counting", S.drawCount[func].day == 4 and S.drawDay == today, S.drawCount[func].day)
local _, cards = ask("ProtoID_RoleMonthFundInfo")
expect("the card shows as collected", cards.RoleMonthFundList[1].todayGet == 1, cards.RoleMonthFundList[1].todayGet)
shift = 0
expect("back to today: still nothing", flat(daily()) == before and ask("ProtoID_SignInReward") == false, flat(daily()))
shift = 8
local later = daily()
expect("a week later everything starts again", later.exchange == 0 and later.goods ~= 0 and later.quick == 0 and later.week == 0, flat(later))
expect("and pays again", (ask("ProtoID_SignInReward")) and (ask("ProtoID_GetMonthFundGift", "id", 1)), S.signIn.no)
shift = 0

-- the weekly missions run from Monday to Sunday like the other weekly pages, over New Year too
local function pointsOn(year, month, day)
    shift = math.floor((realTime({ year = year, month = month, day = day, hour = 12 }) - realTime()) / 86400 + 0.5)
    return daily().week
end
S.tasks.week = ""
pointsOn(2026, 12, 28)
S.tasks.weekValue = 300
expect("Thursday, New Year and Sunday are one week", pointsOn(2026, 12, 31) == 300 and pointsOn(2027, 1, 1) == 300
    and pointsOn(2027, 1, 3) == 300, S.tasks.weekValue)
expect("Monday starts the next", pointsOn(2027, 1, 4) == 0, S.tasks.weekValue)
shift = 0

---------------------------------------------------------------- Double Benefit runs out while playing
S.monthCards = { c1 = { untilTime = os.time() + 20 * 86400 }, c3 = { untilTime = os.time() + 60 } }
ask("ProtoID_Tick")
local pushed = 0
local function listen() pushed = pushed + 1 end
Event.AddListener("ProtoID_RoleMonthFundInfo", listen)
ask("ProtoID_Tick")
expect("nothing new: nothing is sent", pushed == 0, pushed)
S.monthCards.c3.untilTime = os.time() - 1
ask("ProtoID_Tick")
expect("the end of Double Benefit is sent", pushed == 1, pushed)
ask("ProtoID_Tick")
expect("once", pushed == 1, pushed)
Event.RemoveListener("ProtoID_RoleMonthFundInfo", listen)

---------------------------------------------------------------- a save with little more than heroes in it
local path = require("Offline/Save").path
local function start(text)
    for _, extra in ipairs({ ".tmp", ".bak", ".bad" }) do os.remove(path .. extra) end
    local f = io.open(path, "wb") f:write(text) f:close()
    Server.Init()
    S = Server.Data()
    return (ask("ProtoID_EnterGame", "os", 2))
end
frames(40)
expect("a save with one hero enters the game", start('{["heroes"]={[250]={["id"]=250,["baseId"]=10001,["star"]=' .. api.cfg("BaseHero", 10001).star .. ',["lv"]=7}}}'), "")
expect("the hero is kept", S.heroes[250] and S.heroes[250].lv == 7, S.heroes[250] and S.heroes[250].lv)
local new = api.addHero(10002)
expect("a new hero takes the next number", new and new.id == 251 and S.heroes[250].baseId == 10001, new and new.id)
for _, protocol in ipairs({ "ProtoID_GetHeroList", "ProtoID_ItemList", "ProtoID_RoleFormation", "ProtoID_PushChapterInfo",
    "ProtoID_InitDrawCardInfo", "ProtoID_ChapterReward", "ProtoID_ChapterQuickly", "ProtoID_RoleDailyTaskList" }) do
    local fine, _, code = ask(protocol)
    expect("sparse save: " .. protocol, fine, code)
end
expect("sparse save: a draw", (ask("ProtoID_DrawCard", "baseId", banner)), S.drawCount[func] and S.drawCount[func].total)
frames(40)
Server.Init()
S = Server.Data()
expect("what was filled in is saved", S.formations and S.chapter.curChapter == 1 and S.heroes[251] ~= nil, S.nextHeroId)
expect("half a chapter record", start('{["heroes"]={},["roleName"]="Half",["roleLevel"]=33,["nextHeroId"]=500,["chapter"]={["curChapter"]=3}}')
    and S.chapter.curChapter == 3 and S.chapter.curFloor == 0 and S.chapter.drawChapterBoxListStr == "", S.chapter.curFloor)
expect("what is there stays", S.roleName == "Half" and S.roleLevel == 33 and S.nextHeroId == 500, S.nextHeroId)
expect("no heroes: numbers start at 100", start('{["heroes"]={}}') and S.nextHeroId == 100, S.nextHeroId)
report("hardening")
