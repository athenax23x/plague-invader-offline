dofile("crawl.lua")
login(function(S) S.chapter.curChapter, S.chapter.curFloor, S.roleLevel = 40, 10, 120 end)
crawl({ "WndMainUI", "ComHeroMain", "ComCityMain", "ComWorldMain", "ComRiskMain", "ComCarrierMain" }, tonumber(arg[1]) or 2000, arg[3] == "direct")
crawlReport(tonumber(arg[2]) or 0)
